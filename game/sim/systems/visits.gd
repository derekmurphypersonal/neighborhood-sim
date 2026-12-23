extends RefCounted
## A neighbor invited over to the player's home (D-063).
##
## The player invites a neighbor already met and not below the avoidance
## line. The visit is set for the evening (19:00 today if asked before 17:00,
## otherwise tomorrow); one invitation at most is pending at a time, and it
## is part of the saved state (WorldState.invitation). At the hour the guest
## either sends regrets (away at work or school, asleep by timetable, or now
## below the avoidance line) or walks over, comes in and stays an hour. The
## guest is given one meal from the player's pantry; everyone of the
## household at home has company and fun as in a conversation while the
## guest is there; when the visit ends, regard between the guest and each
## host present changes as after a long talk. Everything is logged.
##
## The invitation moves through: pending -> coming -> visiting -> (cleared).

const Records := preload("res://sim/state/records.gd")
const Behavior := preload("res://sim/systems/behavior.gd")
const Social := preload("res://sim/systems/social.gd")

const MINUTES_PER_DAY: int = 1440


## Why this member of the player's household cannot invite that person now,
## or "" if they can.
static func invite_refusal(sim: RefCounted, person: Dictionary, guest_id: String) -> String:
	if not sim.state.people.has(guest_id) or guest_id == person["id"]:
		return "No such person to invite."
	var guest: Dictionary = sim.state.people[guest_id]
	if sim.state.has_moved_away(guest_id):
		return "%s has moved away." % guest["given_name"]
	if guest["household_id"] == person["household_id"]:
		return "%s lives with you already." % guest["given_name"]
	if sim.world["schedules"][guest["schedule_id"]].get("housebound", false):
		return "%s is too young to come visiting." % guest["given_name"]
	if not sim.state.have_met(person["id"], guest_id):
		return "%s has not met %s yet." % [person["given_name"], guest["given_name"]]
	if sim.state.mutual_regard(person["id"], guest_id) < int(sim.tuning["avoid_below_regard"]):
		return "%s and %s are not on speaking terms." % [person["given_name"], guest["given_name"]]
	var pending: Dictionary = sim.state.invitation
	if not pending.is_empty():
		return "You have already asked %s over." % sim.state.people[pending["guest_id"]]["given_name"]
	return ""


## The absolute minute an invitation given now is for.
static func visit_time(sim: RefCounted) -> int:
	var today: int = sim.clock.abs_minute() - sim.clock.minute_of_day
	var day: int = today if sim.clock.minute_of_day < int(sim.tuning["invite_same_day_before_minute"]) else today + MINUTES_PER_DAY
	return day + int(sim.tuning["invite_minute"])


## Records the invitation. The caller has checked invite_refusal().
static func invite(sim: RefCounted, person: Dictionary, guest_id: String) -> void:
	var at: int = visit_time(sim)
	sim.state.invitation = Records.new_invitation(guest_id, person["id"], person["household_id"], at)
	@warning_ignore("integer_division")
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "invitation", 1, {
		"person_id": person["id"], "household_id": person["household_id"], "guest_id": guest_id,
		"visit_day": at / MINUTES_PER_DAY, "visit_minute": at % MINUTES_PER_DAY,
	})


## Called every minute at close detail, before conversations and behavior.
static func step(sim: RefCounted) -> void:
	var invitation: Dictionary = sim.state.invitation
	if invitation.is_empty():
		return
	var now: int = sim.clock.abs_minute()
	var guest: Dictionary = sim.state.people[invitation["guest_id"]]
	match invitation["status"]:
		"pending":
			if now < int(invitation["at"]):
				return
			var reason: String = _regrets(sim, invitation, guest)
			if reason != "":
				sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "invitation_declined", 1, {
					"person_id": invitation["inviter_id"], "household_id": invitation["household_id"],
					"guest_id": guest["id"], "reason": reason,
				})
				sim.state.invitation = {}
				return
			invitation["status"] = "coming"
		"coming":
			var action: Dictionary = guest["action"]
			if action.is_empty() or action["kind"] != "be_guest" or not action["started"]:
				return
			invitation["status"] = "visiting"
			invitation["ends_at"] = action["ends_at"]
			var meal: bool = _serve_meal(sim, invitation, guest)
			sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "guest_arrived", 1, {
				"person_id": invitation["inviter_id"], "household_id": invitation["household_id"],
				"guest_id": guest["id"], "meal": meal,
			})
		"visiting":
			if now >= int(invitation["ends_at"]):
				_finish(sim, invitation, guest)


## Why the guest cannot come at the hour, or "".
static func _regrets(sim: RefCounted, invitation: Dictionary, guest: Dictionary) -> String:
	var plan: Dictionary = Behavior.plan_today(sim, guest)
	if guest["at"] == Records.AT_OFFMAP or not Behavior.away_now(sim, plan).is_empty():
		return "away"
	if Behavior.is_sleep_time(plan, sim.clock.minute_of_day):
		return "asleep"
	if sim.state.mutual_regard(invitation["inviter_id"], guest["id"]) < int(sim.tuning["avoid_below_regard"]):
		return "falling_out"
	return ""


## The guest is given one meal from the player's pantry, if there is one.
static func _serve_meal(sim: RefCounted, invitation: Dictionary, guest: Dictionary) -> bool:
	var household: Dictionary = sim.state.households[invitation["household_id"]]
	if household["pantry_meals"] <= 0:
		return false
	household["pantry_meals"] -= 1
	var meal: int = int(sim.tuning["hunger_gain_eating"]) * int(sim.tuning["meal_minutes"])
	guest["needs"]["hunger"] = mini(int(guest["needs"]["hunger"]) + meal, Records.NEED_MAX)
	return true


## The household members at home and awake while the guest is there.
static func hosts_present(sim: RefCounted, invitation: Dictionary) -> Array:
	var home: String = sim.state.households[invitation["household_id"]]["home_id"]
	var present: Array = []
	for member_id: String in sim.state.households[invitation["household_id"]]["member_ids"]:
		var member: Dictionary = sim.state.people[member_id]
		var asleep: bool = not member["action"].is_empty() and member["action"]["started"] and member["action"]["kind"] == "sleep"
		if member["at"] == Records.AT_INSIDE and member["place_id"] == home and not asleep:
			present.append(member_id)
	return present


## True if this person is the guest or a host at home while a visit is under way.
static func in_company(sim: RefCounted, person: Dictionary) -> bool:
	var invitation: Dictionary = sim.state.invitation
	if invitation.is_empty() or invitation["status"] != "visiting":
		return false
	if person["id"] == invitation["guest_id"]:
		return true
	return person["household_id"] == invitation["household_id"] and hosts_present(sim, invitation).has(person["id"])


static func _finish(sim: RefCounted, invitation: Dictionary, guest: Dictionary) -> void:
	var hosts: Array = hosts_present(sim, invitation)
	var minutes: int = int(sim.tuning["invite_visit_minutes"])
	for host_id: String in hosts:
		Social.settle_visit(sim, guest, sim.state.people[host_id], minutes)
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "visit_hosted", 2, {
		"person_id": invitation["inviter_id"], "household_id": invitation["household_id"],
		"guest_id": guest["id"], "host_ids": hosts, "minutes": minutes,
	})
	sim.state.invitation = {}
