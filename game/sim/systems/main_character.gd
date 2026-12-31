extends RefCounted
## The one person the player plays (D-071, P-049; docs/MAIN_CHARACTER.md §4).
##
## An order to the main character acts at once: it replaces what they were
## doing, and a conversation is settled for the time it had. Left alone they
## stay where the player put them and see only to what is pressing: bed at
## bedtime, work, a guest who is due, a meal when hungry. They never wander,
## visit or shop on their own.
##
## The rest of the family are asked, not ordered (ask), and carry it out as
## residents do everything else (behavior.gd).
##
## On a street without a main character nothing here runs.

const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Footpaths := preload("res://sim/world/footpaths.gd")
const Behavior := preload("res://sim/systems/behavior.gd")
const Economy := preload("res://sim/systems/economy.gd")
const Social := preload("res://sim/systems/social.gd")
const Visits := preload("res://sim/systems/visits.gd")
const Life := preload("res://sim/systems/life.gd")
const HouseholdThings := preload("res://sim/systems/household_things.gd")
const StreetEvents := preload("res://sim/systems/street_events.gd")
const FamilyLife := preload("res://sim/systems/family_life.gd")
const Confidences := preload("res://sim/systems/confidences.gd")
const HouseCalls := preload("res://sim/systems/house_calls.gd")
const GoingsOn := preload("res://sim/systems/goings_on.gd")

const APPROACHES: Array[String] = ["chat", "ask", "joke"]
const REQUESTS: Array[String] = ["groceries", "come_home", "go_out"]
## Activities that give way when it is time to leave for work.
const YIELDS_TO_WORK: Array[String] = ["wait", "walk_to", "go_to", "be_inside", "be_in", "be_home", "pastime", "sleep"]
## What is logged about the main character, by the kind of action begun.
const DEEDS: Dictionary = {
	"eat": "eat", "sleep": "sleep", "pastime": "pastime", "work": "work", "be_inside": "look_around", "walk_to": "walk", "go_to": "walk",
}


static func is_main(sim: RefCounted, person: Dictionary) -> bool:
	return sim.state.main_character_id != "" and person["id"] == sim.state.main_character_id


## True while time is passed over and the main character sees to themselves,
## except on a day they have taken off.
static func living_on(sim: RefCounted) -> bool:
	return sim.state.living_on and not _is_off(sim)


## Away at work, until the shift ends or the player takes the rest of it off.
static func at_work(person: Dictionary) -> bool:
	return person["at"] == Records.AT_OFFMAP and person["action"].get("kind", "") == "work" and person["action"]["started"]


## Gives a game without a main character one: the first adult of the player's
## household (or its first member, if there is no adult). For a street without
## one and for saves made before there was one, so that the screen
## has one person to follow. The log says when, for their story to start from.
## Changes nothing when there is one already. Returns their ID.
static func adopt(sim: RefCounted) -> String:
	if sim.state.main_character_id != "":
		return sim.state.main_character_id
	var household: Dictionary = sim.state.households[sim.state.player_household_id()]
	var chosen: String = household["member_ids"][0]
	for member_id: String in household["member_ids"]:
		if sim.state.people[member_id]["role"] == "self":
			chosen = member_id
			break
		if SimDate.age_on(sim.state.people[chosen]["birth_day"], sim.clock.day_index) < int(sim.tuning["adult_min_age"]):
			chosen = member_id
	sim.state.main_character_id = chosen
	# Orders used to wait in a line; the main character's act at once.
	sim.state.people[chosen]["orders"] = []
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "moved_in", 2, {
		"person_id": chosen, "household_id": household["id"], "place_id": household["home_id"],
	})
	return chosen


# --- Orders --------------------------------------------------------------------

## Why an order cannot be carried out now, in words for the player, or "".
static func refusal(sim: RefCounted, person_id: String, order: Dictionary) -> String:
	var state: RefCounted = sim.state
	var person: Dictionary = state.main_character()
	if person_id != person["id"]:
		if state.people.has(person_id) and state.people[person_id]["household_id"] == person["household_id"]:
			return "%s leads their own life. You can ask them for something instead." % state.people[person_id]["given_name"]
		return "You can only decide for yourself."
	var kind: String = str(order.get("kind", ""))
	if at_work(person) and not ["take_day_off", "invite", "decide", "save_for", "put_by", "take_back", "buy"].has(kind):
		return "You're at work until %s. To leave early, take the rest of the day off." % SimDate.clock_words(int(person["action"]["ends_at"]) % SimDate.MINUTES_PER_DAY)
	var home: String = _home(sim)
	match kind:
		"walk_to":
			if not _whole(order.get("x")) or not _whole(order.get("y")):
				return "There is nowhere to walk to there."
		"steer":
			if person["at"] != Records.AT_OUTSIDE:
				return "You're indoors."
			if not _whole(order.get("x")) or not _whole(order.get("y")) or not Footpaths.can_stand(sim.area, int(order["x"]), int(order["y"])):
				return "There is something in the way."
			if Vector2(person["x"], person["y"]).distance_to(Vector2(order["x"], order["y"])) > float(sim.tuning["walk_inches_per_minute"]):
				return "That is too far for a step."
		"stand_in":
			if person["at"] != Records.AT_INSIDE:
				return "You're not indoors."
			var here: String = person["place_id"]
			if not sim.area.has_interior(here) or not sim.area.interiors[here]["rooms"].has(order.get("room_id", "")):
				return "No such room here."
			if here != home:
				return private(sim, here, order["room_id"])
		"go_in":
			return HouseCalls.refusal(sim, str(order.get("place_id", "")))
		"have_cup":
			return HouseCalls.cup_refusal(sim)
		"look_in":
			return GoingsOn.join_refusal(sim)
		"step_out":
			if person["at"] != Records.AT_INSIDE:
				return "You're outside already."
		"go_home", "stop", "pastime":
			pass
		"decide":
			return Life.decide_refusal(sim, str(order.get("option", "")))
		"go_to":
			if not sim.area.buildings.has(order.get("place_id", "")):
				return "No such place."
		"enter":
			var place: String = str(order.get("place_id", ""))
			if not sim.area.is_institution(place):
				return "That is not a place you can go into."
			return _closed(sim, place)
		"shop":
			return _shop_refusal(sim)
		"use_room":
			if not sim.area.has_interior(home) or not sim.area.interiors[home]["rooms"].has(order.get("room_id", "")):
				return "No such room at home."
			match _room_kind(sim, order["room_id"]):
				"kitchen": return _eat_refusal(sim, person)
				"bedroom": return _sleep_refusal(sim, person)
		"eat":
			return _eat_refusal(sim, person)
		"sleep":
			return _sleep_refusal(sim, person)
		"talk_to":
			return _talk_refusal(sim, person, str(order.get("other_id", "")), str(order.get("approach", "chat")))
		"ask":
			return _ask_refusal(sim, person, str(order.get("other_id", "")), str(order.get("request", "")))
		"go_to_work":
			return _work_refusal(sim)
		"take_day_off":
			return _day_off_refusal(sim, person)
		"bring_meals":
			return Economy.bring_meals_refusal(sim, person, str(order.get("household_id", "")))
		"save_for", "put_by", "take_back", "buy":
			return HouseholdThings.refusal(sim, order)
		"join":
			return StreetEvents.join_refusal(sim)
		"gather":
			return FamilyLife.gather_refusal(sim, person)
		"ask_in":
			return _ask_in_refusal(sim, person, str(order.get("other_id", "")))
		"invite":
			var guest_id: String = str(order.get("other_id", ""))
			if state.people.has(guest_id) and state.people[guest_id]["household_id"] != person["household_id"] \
					and not state.have_met(person["id"], guest_id):
				return "You haven't met %s yet. Say hello first." % state.people[guest_id]["given_name"]
			return Visits.invite_refusal(sim, person, guest_id)
		_:
			return "Unknown order."
	return ""


## Carries out an order that refusal() has let through.
static func give(sim: RefCounted, order: Dictionary) -> void:
	var person: Dictionary = sim.state.main_character()
	match order["kind"]:
		"steer":
			_steer(sim, person, int(order["x"]), int(order["y"]))
			return
		"decide":
			Life.decide(sim, order["option"])
			return
		"invite":
			Visits.invite(sim, person, order["other_id"])
			return
		"save_for", "put_by", "take_back", "buy":
			HouseholdThings.give(sim, order)
			return
		"ask_in":
			# An invitation for this very minute (visits.gd); nobody holds them up.
			sim.state.people[order["other_id"]]["action"] = {}
			sim.state.invitation = Records.new_invitation(order["other_id"], person["id"], person["household_id"], sim.clock.abs_minute())
			return
		"have_cup":
			HouseCalls.have_cup(sim)
			return
		"ask":
			_ask(sim, person, sim.state.people[order["other_id"]], order["request"])
			return
		"take_day_off":
			sim.state.day_off = {"day": sim.clock.day_index, "reason": "asked"}
			if person["action"].get("kind", "") == "work":
				person["action"] = {}
			return
	_interrupt(sim, person)
	if order["kind"] == "gather":
		FamilyLife.gather(sim, person)
		return
	_turn_back(sim, person, int(order.get("walked_percent", 100)))
	var action: Dictionary = _action_for(sim, person, order)
	if action["room_kind"] == "":
		action["room_kind"] = Behavior.ROOM_FOR.get(action["kind"], "")
	person["action"] = action


## Someone steered by hand is simply where their step took them. All the while
## they are out walking, as after a walk to that spot; how fast they go is the
## screen's affair, as it is for how a walk is seen.
static func _steer(sim: RefCounted, person: Dictionary, x: int, y: int) -> void:
	var action: Dictionary = person["action"]
	if action.get("kind", "") != "walk_to" or not action["started"]:
		_interrupt(sim, person)
		action = Records.new_action("walk_to", "player", Records.AT_OUTSIDE, "")
		action["routed"] = true
		action["started"] = true
		action["minutes"] = int(sim.tuning["order_stay_minutes"])
		person["action"] = action
		_did(sim, person, "walk", "")
	action["ends_at"] = sim.clock.abs_minute() + int(action["minutes"])
	action["tx"] = x
	action["ty"] = y
	person["x"] = x
	person["y"] = y
	sim.trails.erase(person["id"])


static func _interrupt(sim: RefCounted, person: Dictionary) -> void:
	if person["action"].get("kind", "") == "talk":
		Social.end_talk_early(sim, person)
	person["action"] = {}
	person["orders"] = []
	if person["at"] == Records.AT_OFFMAP:
		person["at"] = Records.AT_OUTSIDE  # just back from work, at the exit


## A minute's walk is simulated all at once but seen as it goes. An order given
## partway through says how much of it had been seen ("walked_percent", 0 to
## 100), and the person turns there rather than where the minute would have
## ended.
static func _turn_back(sim: RefCounted, person: Dictionary, percent: int) -> void:
	var trail: Array = sim.trails.get(person["id"], [])
	if percent >= 100 or trail.size() < 2 or person["at"] != Records.AT_OUTSIDE:
		return
	if int(trail[-1][0]) != int(person["x"]) or int(trail[-1][1]) != int(person["y"]):
		return
	var at: Array = point_along(trail, percent)
	person["x"] = at[0]
	person["y"] = at[1]
	sim.trails.erase(person["id"])


## The point a whole percentage of the way along a line of points.
static func point_along(trail: Array, percent: int) -> Array:
	var total: float = trail_length(trail)
	var left: float = total * float(clampi(percent, 0, 100)) / 100.0
	for index: int in range(1, trail.size()):
		var from: Vector2 = Vector2(trail[index - 1][0], trail[index - 1][1])
		var to: Vector2 = Vector2(trail[index][0], trail[index][1])
		var length: float = from.distance_to(to)
		if length > 0.0 and left <= length:
			var at: Vector2 = from.lerp(to, left / length)
			return [roundi(at.x), roundi(at.y)]
		left -= length
	return [int(trail[-1][0]), int(trail[-1][1])]


static func trail_length(trail: Array) -> float:
	var total: float = 0.0
	for index: int in range(1, trail.size()):
		total += Vector2(trail[index - 1][0], trail[index - 1][1]).distance_to(Vector2(trail[index][0], trail[index][1]))
	return total


static func _action_for(sim: RefCounted, person: Dictionary, order: Dictionary) -> Dictionary:
	var home: String = _home(sim)
	var now: int = sim.clock.abs_minute()
	var kind: String = order["kind"]
	if kind == "use_room":
		var room: String = _room_kind(sim, order["room_id"])
		if room == "kitchen":
			kind = "eat"
		elif room == "bedroom":
			kind = "sleep"
	match kind:
		"join":
			return StreetEvents.going_along(sim, person, "player")
		"look_in":
			return GoingsOn.going_over(sim, person)
		"go_in":
			return HouseCalls.going_in(sim, order["place_id"])
		"walk_to":
			var walk: Dictionary = Records.new_action("walk_to", "player", Records.AT_OUTSIDE, "")
			var goal: Array = Footpaths.clear_point(sim.area, int(order["x"]), int(order["y"]))
			walk["tx"] = goal[0]
			walk["ty"] = goal[1]
			walk["minutes"] = int(sim.tuning["order_stay_minutes"])
			return walk
		"stand_in":
			person["spot"] = order["room_id"]
			return _wait(sim, person, "player", int(sim.tuning["order_stay_minutes"]))
		"step_out":
			var door: Array = sim.area.door_of(person["place_id"])
			Behavior.step_outside(sim, person)
			var step: Array = Footpaths.clear_point(sim.area, int(door[0]), int(door[1]))
			person["x"] = step[0]
			person["y"] = step[1]
			return _wait(sim, person, "player", int(sim.tuning["order_stay_minutes"]))
		"stop":
			return _wait(sim, person, "player", int(sim.tuning["order_stay_minutes"]))
		"shop":
			var shop: Dictionary = Records.new_action("shop", "player", Records.AT_INSIDE, sim.area.institution_of_kind("store"))
			shop["minutes"] = int(sim.tuning["shop_minutes"])
			return shop
		"eat":
			var eat: Dictionary = Records.new_action("eat", "player", Records.AT_INSIDE, home)
			eat["minutes"] = int(sim.tuning["meal_minutes"])
			return eat
		"sleep":
			if Behavior.is_sleep_time(Behavior.plan_today(sim, person), sim.clock.minute_of_day):
				return Behavior.night_sleep(sim, person, "player")
			var nap: Dictionary = Records.new_action("sleep", "player", Records.AT_INSIDE, home)
			nap["minutes"] = int(sim.tuning["nap_minutes"])
			return nap
		"pastime":
			var pastime: Dictionary = Records.new_action("pastime", "player", Records.AT_INSIDE, home)
			pastime["minutes"] = int(sim.tuning["order_stay_minutes"])
			return pastime
		"go_to_work":
			sim.state.day_off = {}
			return Behavior.leave_for(sim, person, _work_hours(sim, person), "player")
		"talk_to":
			var call: Dictionary = Records.new_action("call_on", "player", Records.AT_OUTSIDE, "")
			call["other_id"] = order["other_id"]
			call["approach"] = str(order.get("approach", "chat"))
			call["until"] = now + int(sim.tuning["main_call_minutes"])
			return call
	return Behavior.from_order(sim, person, order, home)


# --- Refusals ------------------------------------------------------------------

static func _eat_refusal(_sim: RefCounted, person: Dictionary) -> String:
	if person["action"].get("kind", "") == "eat":
		return "You're having a meal already."
	if int(person["needs"]["hunger"]) >= int(_sim.tuning["main_not_hungry_above"]):
		return "You're not hungry just now."
	return ""


static func _sleep_refusal(sim: RefCounted, person: Dictionary) -> String:
	if person["action"].get("kind", "") == "sleep" and person["action"]["started"]:
		return "You're asleep already."
	if not Behavior.is_sleep_time(Behavior.plan_today(sim, person), sim.clock.minute_of_day) \
			and int(person["needs"]["rest"]) >= int(sim.tuning["main_not_tired_above"]):
		return "You're not tired yet."
	return ""


static func _closed(sim: RefCounted, place: String) -> String:
	if sim.area.is_open(place, sim.clock.weekday(), sim.clock.minute_of_day):
		return ""
	return "It's closed now. " + sim.area.opening_words(place, sim.clock.weekday(), sim.clock.minute_of_day)


static func _shop_refusal(sim: RefCounted) -> String:
	var store: String = sim.area.institution_of_kind("store")
	if store == "":
		return "There is no store here."
	var household: Dictionary = sim.state.households[sim.state.main_character()["household_id"]]
	var closed: String = _closed(sim, store)
	if closed != "":
		return closed
	if household["pantry_meals"] >= Economy.meals_per_day(sim, household) * int(sim.tuning["pantry_stock_days"]):
		return "Your pantry is full. There's nothing you need today."
	if household["funds_cents"] < int(sim.tuning["meal_price_cents"]):
		return "There isn't enough money for groceries. Money comes in on Friday."
	return ""


static func _talk_refusal(sim: RefCounted, person: Dictionary, other_id: String, approach: String) -> String:
	if not sim.state.people.has(other_id) or other_id == person["id"]:
		return "No such person to talk to."
	if sim.state.has_moved_away(other_id):
		return "%s has moved away." % sim.state.people[other_id]["given_name"]
	var other: Dictionary = sim.state.people[other_id]
	if Confidences.is_item(approach):
		var untold: String = Confidences.refusal(sim, other, approach)
		if untold != "":
			return untold
	elif not APPROACHES.has(approach):
		return "Choose a friendly chat, asking about them, or a joke."
	var given: String = other["given_name"]
	var talk: Dictionary = person["action"]
	if talk.get("kind", "") == "talk" and talk["other_id"] == other_id:
		return "You're talking with %s already." % given
	if _starving(sim, person):
		return "You're too hungry to talk. Have something to eat first."
	var out_of_reach: String = _out_of_reach(sim, person, other)
	if out_of_reach != "":
		return out_of_reach
	var key: String = Records.relationship_key(person["id"], other_id)
	if other["household_id"] != person["household_id"] and sim.state.relationships.has(key) \
			and sim.clock.abs_minute() - int(sim.state.relationships[key]["last_talk_end"]) < int(sim.tuning["main_talk_again_minutes"]):
		return "You've only just talked with %s. Give it a little while." % given
	return ""


## Why someone cannot be talked with now however long one waited, or "".
static func _out_of_reach(sim: RefCounted, person: Dictionary, other: Dictionary) -> String:
	var given: String = other["given_name"]
	var doing: Dictionary = other["action"]
	if other["at"] == Records.AT_OFFMAP:
		return "%s is away at %s." % [given, "school" if doing.get("kind", "") == "school" else "work"]
	if doing.get("kind", "") == "sleep" and doing["started"]:
		return "%s is asleep." % given
	if doing.get("kind", "") == "be_guest":
		return "%s is your guest this evening. You're in good company already." % given
	if other["household_id"] != person["household_id"] and _housebound(sim, other):
		return "%s is too little to come and talk." % given
	if _starving(sim, other):
		return "%s is too hungry to stop and talk." % given
	if other["at"] == Records.AT_INSIDE and sim.area.is_institution(other["place_id"]) and person["place_id"] != other["place_id"] \
			and _closed(sim, other["place_id"]) != "":
		return "%s is inside, and it's closed." % given
	return ""


static func _ask_refusal(sim: RefCounted, person: Dictionary, other_id: String, request: String) -> String:
	if not sim.state.people.has(other_id) or other_id == person["id"] \
			or sim.state.people[other_id]["household_id"] != person["household_id"]:
		return "You can only ask your own family."
	if not REQUESTS.has(request):
		return "That is not something you can ask."
	var other: Dictionary = sim.state.people[other_id]
	var given: String = other["given_name"]
	if other["at"] == Records.AT_OFFMAP:
		return "%s is away at %s." % [given, "school" if other["action"].get("kind", "") == "school" else "work"]
	if other["action"].get("kind", "") == "sleep" and other["action"]["started"]:
		return "%s is asleep." % given
	if _housebound(sim, other):
		return "%s is too little to be asked." % given
	if not _near(sim, person, other):
		return "%s can't hear you from here. Go over first." % given
	var home: String = _home(sim)
	match request:
		"groceries":
			if SimDate.age_on(other["birth_day"], sim.clock.day_index) < int(sim.tuning["shop_min_age"]):
				return "%s is too young to do the shopping." % given
			for member_id: String in sim.state.households[person["household_id"]]["member_ids"]:
				var member: Dictionary = sim.state.people[member_id]
				if member_id != person["id"] and (member["action"].get("kind", "") == "shop" or member["orders"].any(func(o: Dictionary) -> bool: return o["kind"] == "shop")):
					return "%s is seeing to the groceries already." % member["given_name"]
			return _shop_refusal(sim)
		"come_home":
			if other["at"] == Records.AT_INSIDE and other["place_id"] == home:
				return "%s is at home already." % given
		"go_out":
			if other["at"] == Records.AT_OUTSIDE:
				return "%s is outside already." % given
			if Behavior.is_sleep_time(Behavior.plan_today(sim, other), sim.clock.minute_of_day + int(sim.tuning["order_stay_minutes"])):
				return "It's too late for %s to go out." % given
	return ""


## Someone standing at the front door can be asked in while you are at home.
static func _ask_in_refusal(sim: RefCounted, person: Dictionary, other_id: String) -> String:
	if not is_at_your_door(sim, other_id):
		return "Nobody by that name is at your door."
	if person["at"] != Records.AT_INSIDE or person["place_id"] != _home(sim):
		return "You're not at home."
	if not sim.state.have_met(person["id"], other_id):
		return "You haven't met %s yet. Say hello first." % sim.state.people[other_id]["given_name"]
	return Visits.invite_refusal(sim, person, other_id)


## Rooms in other people's buildings one does not walk into, in words, or "".
static func private(sim: RefCounted, building_id: String, room_id: String) -> String:
	var kind: String = sim.area.interiors[building_id]["rooms"][room_id]["kind"]
	if kind.begins_with("bedroom") or kind == "bath":
		return "That's their bedroom. You'd better not."
	if kind == "stockroom" or kind == "back_room":
		return "That's for whoever keeps the store."
	return ""


## True for a neighbor who has walked up to the player's home to call.
static func is_at_your_door(sim: RefCounted, person_id: String) -> bool:
	if not sim.state.people.has(person_id):
		return false
	var person: Dictionary = sim.state.people[person_id]
	var action: Dictionary = person["action"]
	return person["at"] == Records.AT_OUTSIDE and action.get("kind", "") == "visit" and action["started"] and action["place_id"] == _home(sim)


static func _ask(sim: RefCounted, person: Dictionary, other: Dictionary, request: String) -> void:
	other["orders"] = [{"kind": {"groceries": "shop", "come_home": "go_home", "go_out": "go_out"}[request]}]
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "asked_family", 1, {
		"person_id": person["id"], "other_id": other["id"], "request": request,
	})


## In the same building, or both outdoors and not far apart.
static func _near(sim: RefCounted, person: Dictionary, other: Dictionary) -> bool:
	if person["at"] != other["at"]:
		return false
	if person["at"] == Records.AT_INSIDE:
		return person["place_id"] == other["place_id"]
	return sim.area.distance_between([person["x"], person["y"]], [other["x"], other["y"]]) <= int(sim.tuning["talk_reach_inches"])


# --- Work ----------------------------------------------------------------------

## The main character's work today: {leave, back, minutes_until, day_off,
## reason, at_work}, with leave and back in minutes after midnight and
## minutes_until negative once it is past; {} when there is none today.
static func work_today(sim: RefCounted) -> Dictionary:
	var person: Dictionary = sim.state.main_character()
	if person.is_empty():
		return {}
	var hours: Dictionary = _work_hours(sim, person)
	if hours.is_empty():
		return {}
	var off: bool = _is_off(sim)
	return {
		"leave": int(hours["leave"]), "back": int(hours["back"]),
		"minutes_until": int(hours["leave"]) - sim.clock.minute_of_day,
		"day_off": off, "reason": sim.state.day_off["reason"] if off else "",
		"at_work": at_work(person),
	}


static func _work_hours(sim: RefCounted, person: Dictionary) -> Dictionary:
	var away: Dictionary = Behavior.plan_today(sim, person).get("away", {})
	return away if away.get("kind", "") == "work" else {}


static func _is_off(sim: RefCounted) -> bool:
	return not sim.state.day_off.is_empty() and int(sim.state.day_off["day"]) == sim.clock.day_index


static func _work_due(sim: RefCounted, person: Dictionary) -> bool:
	return not _is_off(sim) and Behavior.away_now(sim, Behavior.plan_today(sim, person)).get("kind", "") == "work"


static func _no_work(sim: RefCounted) -> String:
	var person: Dictionary = sim.state.main_character()
	var hours: Dictionary = _work_hours(sim, person)
	if hours.is_empty():
		return "You don't have a job to go to." if int(person["daily_wage_cents"]) == 0 else "There's no work today."
	return "Work is over for today." if sim.clock.minute_of_day >= int(hours["back"]) else ""


static func _work_refusal(sim: RefCounted) -> String:
	var none: String = _no_work(sim)
	if none != "":
		return none
	var hours: Dictionary = _work_hours(sim, sim.state.main_character())
	if sim.clock.minute_of_day < int(hours["leave"]) - int(sim.tuning["main_work_early_minutes"]):
		return "It's too early. You leave for work at %s." % SimDate.clock_words(int(hours["leave"]))
	if sim.state.main_character()["action"].get("kind", "") == "work":
		return "You're on your way to work already."
	return ""


static func _day_off_refusal(sim: RefCounted, person: Dictionary) -> String:
	var none: String = _no_work(sim)
	if none != "":
		return none
	if _is_off(sim):
		return "You have the day off already."
	return ""


# --- Left alone ----------------------------------------------------------------

## Drops what the main character is doing when something more pressing calls.
static func give_way(sim: RefCounted, person: Dictionary) -> void:
	var action: Dictionary = person["action"]
	if action.is_empty() or action["kind"] == "talk" or action["kind"] == "work":
		return
	if action["where"] == Records.AT_INSIDE and sim.area.is_institution(action["place_id"]) \
			and not sim.area.is_open(action["place_id"], sim.clock.weekday(), sim.clock.minute_of_day):
		if not action["started"]:
			_failed(sim, person, {"place_id": action["place_id"], "reason": "closed"})
		person["action"] = {}
		return
	if action["started"] and action["where"] == Records.AT_INSIDE and HouseCalls.must_leave(sim, person):
		person["action"] = {}  # choose() sees them out
		return
	if not action["started"] or not YIELDS_TO_WORK.has(action["kind"]):
		return
	if action["kind"] == "wait" and action["source"] != "player":
		if not _pressing(sim, person).is_empty():
			person["action"] = {}
	elif _work_due(sim, person):
		# Something begun after it was time to leave is the player's choice.
		var begun: int = int(action["ends_at"]) - int(action["minutes"])
		var leave: int = sim.clock.abs_minute() - sim.clock.minute_of_day + int(_work_hours(sim, person)["leave"])
		if begun < leave:
			person["action"] = {}


## What the main character does when nothing has been asked of them.
static func choose(sim: RefCounted, person: Dictionary) -> Dictionary:
	var home: String = _home(sim)
	var pressing: Dictionary = _pressing(sim, person)
	if not pressing.is_empty():
		if pressing["kind"] == "eat" and Behavior.set_meal_due(sim, person, Behavior.plan_today(sim, person)):
			person["last_set_meal_day"] = sim.clock.day_index
		return pressing
	if person["at"] == Records.AT_OFFMAP:
		return _go_home(home)
	if HouseCalls.must_leave(sim, person):
		var out: Dictionary = Records.new_action("go_to", "idle", Records.AT_OUTSIDE, person["place_id"])
		var front: Array = sim.area.front_of(person["place_id"])
		out["tx"] = front[0]
		out["ty"] = front[1]
		out["minutes"] = 1
		return out
	return _wait(sim, person, "idle", int(sim.tuning["idle_max_minutes"]))


## The most pressing thing to see to now, or {}.
static func _pressing(sim: RefCounted, person: Dictionary) -> Dictionary:
	var home: String = _home(sim)
	var plan: Dictionary = Behavior.plan_today(sim, person)
	var at_home: bool = person["at"] == Records.AT_INSIDE and person["place_id"] == home
	if _work_due(sim, person):
		return Behavior.leave_for(sim, person, Behavior.away_now(sim, plan), "schedule")
	if Behavior.is_sleep_time(plan, sim.clock.minute_of_day):
		return Behavior.night_sleep(sim, person, "schedule")
	# Be at home for a guest who is due (D-063).
	var invitation: Dictionary = sim.state.invitation
	if not at_home and not invitation.is_empty() \
			and sim.clock.abs_minute() >= int(invitation["at"]) - int(sim.tuning["main_home_for_guest_minutes"]):
		return _go_home(home)
	if int(person["needs"]["hunger"]) < int(sim.tuning["hunger_threshold"]) or (at_home and Behavior.set_meal_due(sim, person, plan)):
		var eat: Dictionary = Records.new_action("eat", "need", Records.AT_INSIDE, home)
		eat["minutes"] = int(sim.tuning["meal_minutes"])
		return eat
	if int(person["needs"]["rest"]) < int(sim.tuning["rest_threshold"]):
		var nap: Dictionary = Records.new_action("sleep", "need", Records.AT_INSIDE, home)
		nap["minutes"] = int(sim.tuning["nap_minutes"])
		return nap
	return {}


static func _go_home(home: String) -> Dictionary:
	var action: Dictionary = Records.new_action("be_home", "schedule", Records.AT_INSIDE, home)
	action["minutes"] = 1
	return action


## Staying put, wherever that is. It has begun already: there is nowhere to go.
static func _wait(sim: RefCounted, person: Dictionary, source: String, minutes: int) -> Dictionary:
	var action: Dictionary = Records.new_action("wait", source, person["at"], person["place_id"])
	action["tx"] = person["x"]
	action["ty"] = person["y"]
	action["routed"] = true
	action["started"] = true
	action["minutes"] = minutes
	action["ends_at"] = sim.clock.abs_minute() + minutes
	return action


# --- Going to talk with someone --------------------------------------------------

## A minute of a "talk to" order: walk to where the other person is now, not
## where they were, and begin as soon as both are there and the other is
## free. Someone gone indoors is called on at the door (or inside, in the
## store or at home).
static func pursue(sim: RefCounted, person: Dictionary, action: Dictionary) -> void:
	var other: Dictionary = sim.state.people[action["other_id"]]
	var lost: String = _lost(sim, person, other, action)
	if lost != "":
		person["action"] = {}
		_failed(sim, person, {"other_id": other["id"], "reason": lost})
		return
	var enter: String = ""
	var goal: Array = []
	if other["at"] == Records.AT_OUTSIDE:
		goal = _beside(sim, person, other)
	elif other["place_id"] == _home(sim) or sim.area.is_institution(other["place_id"]) or (person["at"] == Records.AT_INSIDE and person["place_id"] == other["place_id"]):
		enter = other["place_id"]
		goal = sim.area.door_of(enter)
	else:
		goal = sim.area.front_of(other["place_id"])
	var inside: String = person["place_id"] if person["at"] == Records.AT_INSIDE else ""
	action["place_id"] = other["place_id"]
	if inside == "" or inside != enter:
		if [action["tx"], action["ty"]] != goal or not action["routed"]:
			action["routed"] = true
			action["started"] = false
			action["tx"] = goal[0]
			action["ty"] = goal[1]
			action["path"] = Footpaths.route(sim.area, inside, enter, goal, [person["x"], person["y"]])
			Behavior.step_outside(sim, person)
		if not Behavior.walk(sim, person, action["path"]):
			return
		if enter != "":
			person["at"] = Records.AT_INSIDE
			person["place_id"] = enter
			person["spot"] = sim.area.room_of_kind(enter, "living")
	action["started"] = true
	action["ends_at"] = action["until"]
	if not Social.TOGETHER.has(other["action"].get("kind", "")):
		Social.begin_call(sim, person, other, action["approach"])


## Why the other person can no longer be reached: away, asleep, closed, busy.
static func _lost(sim: RefCounted, person: Dictionary, other: Dictionary, action: Dictionary) -> String:
	if other["at"] == Records.AT_OFFMAP:
		return "away"
	if other["action"].get("kind", "") == "sleep" and other["action"]["started"]:
		return "asleep"
	if _out_of_reach(sim, person, other) != "" or _starving(sim, person) or sim.clock.abs_minute() >= int(action["until"]):
		return "busy"
	return ""


## A spot next to someone outdoors, on the side the main character comes from.
static func _beside(sim: RefCounted, person: Dictionary, other: Dictionary) -> Array:
	var there: Vector2 = Vector2(int(other["x"]), int(other["y"]))
	var gap: float = float(int(sim.tuning["sit_with_friend_offset_inches"]))
	var from: Vector2 = Vector2(int(person["x"]), int(person["y"])) - there
	if person["at"] == Records.AT_OUTSIDE and from.length() <= gap + 6.0:
		return [person["x"], person["y"]]  # near enough
	var side: Vector2 = from.normalized() if from.length() > 1.0 else Vector2.RIGHT
	return Footpaths.clear_point(sim.area, roundi(there.x + side.x * gap), roundi(there.y + side.y * gap))


# --- What is logged for the main character only ----------------------------------

## The main character has begun something: logged so that reports can tell.
static func log_begun(sim: RefCounted, person: Dictionary, action: Dictionary) -> void:
	if DEEDS.has(action["kind"]):
		_did(sim, person, DEEDS[action["kind"]], action["place_id"])


static func log_went_out(sim: RefCounted, person: Dictionary, from_building: String) -> void:
	if from_building == _home(sim):
		_did(sim, person, "go_out", from_building)


static func _did(sim: RefCounted, person: Dictionary, what: String, place_id: String) -> void:
	var family: Array = []
	for member_id: String in sim.state.households[person["household_id"]]["member_ids"]:
		var member: Dictionary = sim.state.people[member_id]
		var asleep: bool = member["action"].get("kind", "") == "sleep" and member["action"]["started"]
		if member_id != person["id"] and person["at"] == Records.AT_INSIDE and member["at"] == Records.AT_INSIDE \
				and member["place_id"] == person["place_id"] and not asleep:
			family.append(member_id)
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "main_did", 1, {
		"person_id": person["id"], "what": what, "place_id": place_id, "with_ids": family,
	})


static func _failed(sim: RefCounted, person: Dictionary, details: Dictionary) -> void:
	var event: Dictionary = {"person_id": person["id"]}
	event.merge(details)
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "order_failed", 1, event)


# --- Small things ----------------------------------------------------------------

static func _home(sim: RefCounted) -> String:
	return sim.state.households[sim.state.main_character()["household_id"]]["home_id"]


static func _room_kind(sim: RefCounted, room_id: String) -> String:
	return sim.area.interiors[_home(sim)]["rooms"][room_id]["kind"]


static func _housebound(sim: RefCounted, person: Dictionary) -> bool:
	return sim.world["schedules"][person["schedule_id"]].get("housebound", false)


static func _starving(sim: RefCounted, person: Dictionary) -> bool:
	return Social.too_hungry(sim, person)


static func _whole(value: Variant) -> bool:
	return value is int or value is float
