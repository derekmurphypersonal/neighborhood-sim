extends "res://tests/test_case.gd"
## The M1-C household orders: "Bring meals to a neighbor" (D-062) and
## "Invite a neighbor over" (D-063). Fixed seeds, the fixture.

const SimDate := preload("res://sim/clock/sim_date.gd")
const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const Records := preload("res://sim/state/records.gd")
const Economy := preload("res://sim/systems/economy.gd")

const SCENARIO: String = "fixture_street_spring_1950"
const DAY: int = 1440
const HELPER: String = "fx_p_01"      # an Oneworth adult, at home by day
const NEEDY: String = "fx_hh_2"       # the Twosons
const MEALS: Dictionary = {"kind": "bring_meals", "household_id": NEEDY}


func _new() -> Simulation:
	var simulation: Simulation = Simulation.new_game(WorldLoader.load_world(SCENARIO), 1950)
	simulation.advance_minutes(3 * 60)  # Monday 09:00, everyone up
	return simulation


func _events(simulation: Simulation, type: String) -> Array:
	var found: Array = []
	for event: Dictionary in simulation.state.event_log:
		if event["type"] == type:
			found.append(event)
	return found


func _run_until(simulation: Simulation, condition: Callable, limit: int = 600) -> bool:
	for minute: int in limit:
		if condition.call():
			return true
		simulation.tick()
	return condition.call()


# --- Bring meals to a neighbor (D-062) -----------------------------------------

func test_bring_meals_is_offered_only_when_it_is_needed_and_can_be_spared() -> void:
	var simulation: Simulation = _new()
	var needy: Dictionary = simulation.state.households[NEEDY]
	var own: Dictionary = simulation.state.households["fx_hh_1"]
	needy["pantry_meals"] = 12
	check(simulation.order_refusal(HELPER, MEALS).contains("not short of food"), "a household with a day's meals or more is not offered help")
	needy["pantry_meals"] = Economy.meals_per_day(simulation, needy) - 1
	check_eq(simulation.order_refusal(HELPER, MEALS), "", "less than a day's meals: help can be brought")
	needy["pantry_meals"] = 30
	needy["last_empty_pantry_day"] = simulation.clock.day_index
	check_eq(simulation.order_refusal(HELPER, MEALS), "", "a thin meal this week: help can be brought")
	needy["last_empty_pantry_day"] = simulation.clock.day_index - 3  # the Friday before
	check(simulation.order_refusal(HELPER, MEALS) != "", "a thin meal last week does not count")
	needy["pantry_meals"] = 0
	own["pantry_meals"] = Economy.meals_per_day(simulation, own) + 5
	check(simulation.order_refusal(HELPER, MEALS).contains("cannot spare"), "your own pantry must keep a day's meals")
	own["pantry_meals"] = Economy.meals_per_day(simulation, own) + 6
	check_eq(simulation.order_refusal(HELPER, MEALS), "", "exactly a day's meals left over is enough")
	check(simulation.order_refusal("fx_p_04", MEALS).contains("grown-up"), "a child cannot be sent")
	check(simulation.order_refusal(HELPER, {"kind": "bring_meals", "household_id": "fx_hh_1"}) != "", "not to your own household")
	check(simulation.order_refusal(HELPER, {"kind": "bring_meals", "household_id": "nobody"}) != "", "not to a household that does not exist")
	check(simulation.order_refusal("fx_p_05", MEALS) != "", "only your own household takes orders")
	var before: String = simulation.state_hash()
	simulation.order_refusal(HELPER, MEALS)
	check_eq(simulation.state_hash(), before, "asking changes nothing")
	needy["pantry_meals"] = 30
	needy["last_empty_pantry_day"] = -1
	check(simulation.give_order(HELPER, MEALS) != "", "and give_order refuses what order_refusal refuses")
	check(simulation.state.people[HELPER]["orders"].is_empty(), "with nothing queued")


func test_meals_are_carried_over_and_remembered() -> void:
	var simulation: Simulation = _new()
	var needy: Dictionary = simulation.state.households[NEEDY]
	var own: Dictionary = simulation.state.households["fx_hh_1"]
	needy["pantry_meals"] = 2
	var own_before: int = own["pantry_meals"]
	var regard_before: Dictionary = {}
	for member_id: String in needy["member_ids"]:
		for player_id: String in own["member_ids"]:
			regard_before[member_id + ">" + player_id] = simulation.state.regard(member_id, player_id)
	check_eq(simulation.give_order(HELPER, MEALS), "", "the order is given")
	var helper: Dictionary = simulation.state.people[HELPER]
	# Fixture Street is short: the walk takes less than a minute.
	check(_run_until(simulation, func() -> bool: return helper["action"].get("kind", "") == "bring_meals" and helper["action"]["started"]), "the helper reaches their door")
	check_eq(own["pantry_meals"], own_before - 6, "six meals left your pantry")
	check_eq(needy["pantry_meals"], 8, "and went into the neighbors' pantry on arrival")
	check_eq(int(helper["action"]["meals"]), 0, "and are no longer carried")
	var helped: Array = _events(simulation, "helped_neighbor")
	check_eq(helped.size(), 1, "a helped_neighbor event is logged")
	if helped.size() == 1:
		check_eq(helped[0]["person_id"], HELPER, "naming the helper")
		check_eq(helped[0]["helped_household_id"], NEEDY, "and the household")
		check_eq(helped[0]["meals"], 6, "and the meals")
	for member_id: String in needy["member_ids"]:
		for player_id: String in own["member_ids"]:
			var gain: int = simulation.state.regard(member_id, player_id) - int(regard_before[member_id + ">" + player_id])
			check_eq(gain, 8 if player_id == HELPER else 4, "%s thinks better of %s" % [member_id, player_id])
	simulation.advance_minutes(60)
	check_eq(_events(simulation, "helped_neighbor").size(), 1, "and only once")


func test_meals_are_not_taken_if_no_longer_needed() -> void:
	var simulation: Simulation = _new()
	var needy: Dictionary = simulation.state.households[NEEDY]
	var own: Dictionary = simulation.state.households["fx_hh_1"]
	needy["pantry_meals"] = 0
	check_eq(simulation.give_order(HELPER, MEALS), "", "the order is given")
	needy["pantry_meals"] = 20  # someone went shopping before the helper set off
	var own_before: int = own["pantry_meals"]
	simulation.advance_minutes(5)
	var failed: Array = _events(simulation, "order_failed")
	check_eq(failed.size(), 1, "the order fails")
	if failed.size() == 1:
		check_eq(failed[0]["reason"], "meals", "because the meals are not needed now")
	check_eq(own["pantry_meals"], own_before, "and nothing leaves your pantry")
	check_eq(_events(simulation, "helped_neighbor").size(), 0, "nobody is helped")


func test_meals_set_off_with_and_are_lost_if_the_errand_is_dropped() -> void:
	var simulation: Simulation = _new()
	var needy: Dictionary = simulation.state.households[NEEDY]
	var own: Dictionary = simulation.state.households["fx_hh_1"]
	needy["pantry_meals"] = 1
	var helper: Dictionary = simulation.state.people[HELPER]
	var carry: Dictionary = Records.new_action("bring_meals", "player", Records.AT_OUTSIDE, needy["home_id"])
	var own_before: int = own["pantry_meals"]
	Economy.pack_meals(simulation, helper, carry)
	check_eq(own["pantry_meals"], own_before - 6, "the meals leave the pantry when the helper sets off")
	check_eq(int(carry["meals"]), 6, "and are carried")
	helper["action"] = {}  # the errand is dropped on the way
	simulation.advance_minutes(30)
	check_eq(own["pantry_meals"] <= own_before - 6, true, "and nothing comes back: the meals are lost")
	check_eq(_events(simulation, "helped_neighbor").size(), 0, "nobody is helped")


# --- Invite a neighbor over (D-063) ---------------------------------------------

const HOST: String = "fx_p_01"
const GUEST: String = "fx_p_08"   # Proxy Threeley, at home by day
const INVITE: Dictionary = {"kind": "invite", "other_id": GUEST}


func _met(simulation: Simulation, a: String, b: String, regard: int) -> void:
	var record: Dictionary = simulation.state.relationship(a, b)
	record["a_to_b"] = regard
	record["b_to_a"] = regard
	record["familiarity"] = maxi(int(record["familiarity"]), 1)


## Runs to the given minute of today (or tomorrow if it has passed).
func _run_to_minute(simulation: Simulation, minute: int) -> void:
	var steps: int = (minute - simulation.clock.minute_of_day + DAY) % DAY
	simulation.advance_minutes(steps)


func test_who_can_be_invited() -> void:
	var simulation: Simulation = _new()
	check(simulation.order_refusal(HOST, INVITE).contains("not met"), "someone not yet met cannot be invited")
	_met(simulation, HOST, GUEST, 5)
	check_eq(simulation.order_refusal(HOST, INVITE), "", "a neighbor already met can")
	_met(simulation, HOST, GUEST, -31)
	check(simulation.order_refusal(HOST, INVITE).contains("speaking"), "not below the avoidance line")
	_met(simulation, HOST, GUEST, -30)
	check_eq(simulation.order_refusal(HOST, INVITE), "", "at the line itself is still allowed")
	check(simulation.order_refusal(HOST, {"kind": "invite", "other_id": "fx_p_02"}) != "", "not someone of your own household")
	check(simulation.order_refusal(HOST, {"kind": "invite", "other_id": "fx_p_10"}).contains("too young"), "not a small child")
	check(simulation.order_refusal(HOST, {"kind": "invite", "other_id": "nobody"}) != "", "not someone who does not exist")
	_met(simulation, HOST, GUEST, 5)
	_met(simulation, HOST, "fx_p_05", 5)
	check_eq(simulation.give_order(HOST, INVITE), "", "the invitation is given")
	check(simulation.order_refusal(HOST, {"kind": "invite", "other_id": "fx_p_05"}).contains("already asked"), "one invitation at a time")
	check(simulation.state.people[HOST]["orders"].is_empty(), "nobody has to go anywhere to invite")


func test_the_visit_is_set_for_this_evening_or_tomorrow() -> void:
	var simulation: Simulation = _new()  # 09:00
	_met(simulation, HOST, GUEST, 5)
	simulation.give_order(HOST, INVITE)
	var today: int = simulation.clock.abs_minute() - simulation.clock.minute_of_day
	check_eq(int(simulation.state.invitation["at"]), today + 19 * 60, "asked at 09:00: 19:00 today")
	var invited: Array = _events(simulation, "invitation")
	check_eq(invited.size(), 1, "the invitation is logged")
	var late: Simulation = _new()
	_met(late, HOST, GUEST, 5)
	_run_to_minute(late, 17 * 60)
	late.give_order(HOST, INVITE)
	var late_today: int = late.clock.abs_minute() - late.clock.minute_of_day
	check_eq(int(late.state.invitation["at"]), late_today + DAY + 19 * 60, "asked at 17:00: 19:00 tomorrow")


func test_a_guest_comes_over_for_an_hour() -> void:
	var simulation: Simulation = _new()
	_met(simulation, HOST, GUEST, 5)
	var hosts: Dictionary = simulation.state.households["fx_hh_1"]
	var home: String = hosts["home_id"]
	simulation.give_order(HOST, INVITE)
	_run_to_minute(simulation, 18 * 60 + 59)
	check_eq(simulation.state.invitation.get("status", ""), "pending", "still pending at 18:59")
	var guest: Dictionary = simulation.state.people[GUEST]
	var pantry_before: int = hosts["pantry_meals"]
	guest["needs"]["hunger"] = 50000
	var regard_before: int = simulation.state.regard(GUEST, HOST)
	var familiarity_before: int = simulation.state.relationships[Records.relationship_key(GUEST, HOST)]["familiarity"]
	check(_run_until(simulation, func() -> bool: return guest["at"] == Records.AT_INSIDE and guest["place_id"] == home, 30), "at 19:00 the guest walks over and comes in")
	check_eq(guest["action"].get("kind", ""), "be_guest", "as a guest")
	check_eq(guest["spot"], "living", "into the living room")
	simulation.tick()
	check_eq(simulation.state.invitation.get("status", ""), "visiting", "the visit is under way")
	check_eq(hosts["pantry_meals"], pantry_before - 1, "the guest is given one meal from your pantry")
	check(guest["needs"]["hunger"] > 50000, "which feeds them")
	check_eq(_events(simulation, "guest_arrived").size(), 1, "the arrival is logged")
	var host: Dictionary = simulation.state.people[HOST]
	var at_home: bool = host["at"] == Records.AT_INSIDE and host["place_id"] == home
	var company_before: int = host["needs"]["company"]
	var guest_company: int = guest["needs"]["company"]
	simulation.advance_minutes(10)
	check(guest["needs"]["company"] > guest_company or guest["needs"]["company"] == Records.NEED_MAX, "the guest has company")
	if at_home and host["at"] == Records.AT_INSIDE and host["place_id"] == home and host["action"].get("kind", "") != "sleep":
		check(host["needs"]["company"] > company_before or host["needs"]["company"] == Records.NEED_MAX, "and so does the host at home")
	var ends_at: int = simulation.state.invitation["ends_at"]
	simulation.advance_minutes(ends_at - simulation.clock.abs_minute() + 1)
	check(simulation.state.invitation.is_empty(), "after an hour the visit is over")
	var hosted: Array = _events(simulation, "visit_hosted")
	check_eq(hosted.size(), 1, "and logged")
	if hosted.size() == 1:
		check_eq(hosted[0]["guest_id"], GUEST, "with the guest")
		check(not (hosted[0]["host_ids"] as Array).is_empty(), "and the hosts present (%s)" % [hosted[0]["host_ids"]])
		if (hosted[0]["host_ids"] as Array).has(HOST):
			check_eq(simulation.state.relationships[Records.relationship_key(GUEST, HOST)]["familiarity"], familiarity_before + 1, "the hour counts as a long talk")
			var long_talk: bool = false
			for event: Dictionary in _events(simulation, "conversation"):
				if [event["a"], event["b"]].has(GUEST) and [event["a"], event["b"]].has(HOST) and event["minutes"] == 60:
					long_talk = true
					check_eq(simulation.state.regard(GUEST, HOST), regard_before + int(event["b_change"] if event["b"] == GUEST else event["a_change"]), "regard is settled as after a talk")
			check(long_talk, "logged as an hour's conversation")
	check(guest["action"].get("kind", "") != "be_guest", "the guest leaves")
	simulation.advance_minutes(30)
	check(not (guest["at"] == Records.AT_INSIDE and guest["place_id"] == home), "and goes home")


func test_regrets_when_away_or_not_on_speaking_terms() -> void:
	var simulation: Simulation = _new()
	_met(simulation, HOST, "fx_p_07", 5)  # Stub Threeley works until 17:30
	_run_to_minute(simulation, 16 * 60)
	check_eq(simulation.give_order(HOST, {"kind": "invite", "other_id": "fx_p_07"}), "", "invited at 16:00 for 19:00")
	# Move the hour into his working day to see regrets for being away.
	simulation.state.invitation["at"] = simulation.clock.abs_minute() + 1
	simulation.advance_minutes(3)
	var declined: Array = _events(simulation, "invitation_declined")
	check_eq(declined.size(), 1, "a guest away at work sends regrets")
	if declined.size() == 1:
		check_eq(declined[0]["reason"], "away", "because they are away")
	check(simulation.state.invitation.is_empty(), "and the invitation is gone")
	_met(simulation, HOST, GUEST, 5)
	check_eq(simulation.give_order(HOST, INVITE), "", "another invitation can be given")
	_met(simulation, HOST, GUEST, -40)
	_run_to_minute(simulation, 19 * 60 + 2)
	declined = _events(simulation, "invitation_declined")
	check_eq(declined.size(), 2, "a guest no longer on speaking terms sends regrets")
	if declined.size() == 2:
		check_eq(declined[1]["reason"], "falling_out", "because of the falling-out")
	check_eq(_events(simulation, "guest_arrived").size(), 0, "nobody came")
