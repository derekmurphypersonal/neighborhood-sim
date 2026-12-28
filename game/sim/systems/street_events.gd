extends RefCounted
## Gatherings on the street (P-068; docs/YEAR.md §3): a few times a year the
## neighbors come out together at one house, and the player may join in. All
## invented (data/fiction/life/street_events.json). WorldState.street holds
## the gathering of the day and is empty on every other.

const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const SimRng := preload("res://sim/rng/sim_rng.gd")
const Footpaths := preload("res://sim/world/footpaths.gd")
const History := preload("res://sim/systems/history.gd")
const Life := preload("res://sim/systems/life.gd")
const Weather := preload("res://sim/systems/weather.gd")

const YOUNGEST: int = 5


static func record(sim: RefCounted, event_id: String) -> Dictionary:
	for one: Dictionary in sim.world["life"]["street_events"]:
		if one["id"] == event_id:
			return one
	return {}


## The gathering on a day, or {}.
static func on_day(sim: RefCounted, day: int) -> Dictionary:
	var date: Dictionary = SimDate.from_day_index(day)
	for one: Dictionary in sim.world["life"]["street_events"]:
		var on: Dictionary = one["on"]
		if on.get("first", "") == "snow":
			if Weather.is_first_snow(sim, day):
				return one
		elif int(on["month"]) == int(date["month"]):
			@warning_ignore("integer_division")
			if int(on.get("day", 0)) == int(date["day"]) \
					or (on.has("nth") and SimDate.weekday(day) == int(on["weekday"]) and (int(date["day"]) - 1) / 7 + 1 == int(on["nth"])):
				return one
	return {}


static func on_day_start(sim: RefCounted) -> void:
	sim.state.street = {}
	if sim.state.life.is_empty() or sim.state.main_character_id == "" or sim.world["life"]["street_events"].is_empty():
		return
	var today: Dictionary = on_day(sim, sim.clock.day_index)
	if not today.is_empty():
		sim.state.street = {"event_id": today["id"], "home_id": _where(sim), "joined": 0}
		sim.state.log_event(sim.clock.day_index, 0, "street_event", 2, {"event_id": today["id"], "home_id": sim.state.street["home_id"], "eve": 0})
	var tomorrow: Dictionary = on_day(sim, sim.clock.day_index + 1)
	if not tomorrow.is_empty() and tomorrow["soon"] != "":
		sim.state.log_event(sim.clock.day_index, 0, "street_event", 1, {"event_id": tomorrow["id"], "home_id": _where(sim), "eve": 1})


## In front of the neighbors' house nearest to the player's own.
static func _where(sim: RefCounted) -> String:
	var own: String = sim.state.households[sim.state.player_household_id()]["home_id"]
	var best: String = own
	var least: int = -1
	for household_id: String in sim.state.sorted_household_ids():
		var home: String = sim.state.households[household_id]["home_id"]
		if home == own:
			continue
		var away: int = sim.area.distance_between(sim.area.front_of(own), sim.area.front_of(home))
		if least < 0 or away < least:
			best = home
			least = away
	return best


## The gathering going on this minute, or {}.
static func now(sim: RefCounted) -> Dictionary:
	if sim.state.street.is_empty():
		return {}
	var one: Dictionary = record(sim, sim.state.street["event_id"])
	return one if sim.clock.minute_of_day >= int(one["from"]) and sim.clock.minute_of_day < int(one["until"]) else {}


## Whether a resident goes along: most do, the same ones however often asked.
static func attends(sim: RefCounted, person: Dictionary) -> bool:
	if person["id"] == sim.state.main_character_id:
		return true
	return SimDate.age_on(person["birth_day"], sim.clock.day_index) >= YOUNGEST and not Life.is_ill(sim, person["id"]) \
			and not History.is_now(sim, "stay_in") \
			and posmod(SimRng.derive_seed(sim.rng.master_seed, "%s:%d:%s" % [sim.state.street["event_id"], sim.clock.day_index, person["id"]]), 100) < int(sim.tuning["street_event_percent"])


## Going along, for someone with nothing more pressing; {} when there is
## nothing on or they stay away.
static func going_along(sim: RefCounted, person: Dictionary, source: String = "idle") -> Dictionary:
	var one: Dictionary = now(sim)
	if one.is_empty() or (source == "idle" and not attends(sim, person)):
		return {}
	var action: Dictionary = Records.new_action("gather", source, Records.AT_OUTSIDE, sim.state.street["home_id"])
	var place: Array = _place_for(sim, person["id"])
	action["tx"] = place[0]
	action["ty"] = place[1]
	action["until"] = sim.clock.abs_minute() - sim.clock.minute_of_day + int(one["until"])
	return action


## The middle of the gathering: out in the roadway before the house.
static func middle(sim: RefCounted) -> Array:
	var door: Array = sim.area.door_of(sim.state.street["home_id"])
	var front: Array = sim.area.front_of(sim.state.street["home_id"])
	var out: Vector2 = Vector2(int(front[0]) - int(door[0]), int(front[1]) - int(door[1])).normalized() * float(int(sim.tuning["street_event_out_inches"]))
	return [int(front[0]) + roundi(out.x), int(front[1]) + roundi(out.y)]


## Each has their own spot in a wide ring, longer along the street.
static func _place_for(sim: RefCounted, person_id: String) -> Array:
	var ids: Array = sim.state.sorted_person_ids()
	var index: int = ids.find(person_id)
	var angle: float = TAU * float(index * 7 % ids.size()) / float(ids.size())
	var reach: float = 150.0 + 55.0 * float(index % 3)
	var centre: Array = middle(sim)
	var door: Array = sim.area.door_of(sim.state.street["home_id"])
	var out: Vector2 = Vector2(int(centre[0]) - int(door[0]), int(centre[1]) - int(door[1])).normalized()
	var spot: Vector2 = out.orthogonal() * cos(angle) * reach * 1.7 + out * sin(angle) * reach
	if person_id == sim.state.main_character_id:
		spot = out.orthogonal() * 100.0  # in the thick of it
	return Footpaths.clear_point(sim.area, int(centre[0]) + roundi(spot.x), int(centre[1]) + roundi(spot.y))


## Every minute: whether the main character has come to join in.
static func step(sim: RefCounted) -> void:
	if sim.state.street.is_empty() or int(sim.state.street["joined"]) == 1:
		return
	var one: Dictionary = now(sim)
	var me: Dictionary = sim.state.main_character()
	if one.is_empty() or me["at"] != Records.AT_OUTSIDE:
		return
	if me["action"].get("kind", "") != "gather" or not me["action"]["started"]:
		return
	sim.state.street["joined"] = 1
	var present: Array = []
	for person_id: String in sim.state.sorted_person_ids():
		var person: Dictionary = sim.state.people[person_id]
		if person_id != me["id"] and is_there(person):
			present.append(person_id)
			# A gathering skipped through is no more than a hello (P-064).
			if person["household_id"] == me["household_id"] or (sim.state.have_met(me["id"], person_id) and not sim.state.living_on):
				sim.state.add_regard(person_id, me["id"], int(one["effects"]["regard"]))
				sim.state.add_regard(me["id"], person_id, int(one["effects"]["regard"]))
	for need: String in ["fun", "company", "hunger"]:
		me["needs"][need] = mini(int(me["needs"][need]) + int(one["effects"].get(need, 0)), Records.NEED_MAX)
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "joined_in", 2, {"person_id": me["id"], "event_id": one["id"], "with_ids": present})


## Out with the others, or talking with one of them.
static func is_there(person: Dictionary) -> bool:
	var action: Dictionary = person["action"]
	if action.get("kind", "") == "talk":
		action = action["resume"]
	return action.get("kind", "") == "gather" and action["started"]


static func join_refusal(sim: RefCounted) -> String:
	if sim.state.street.is_empty():
		return "There is nothing on in the street today."
	var one: Dictionary = record(sim, sim.state.street["event_id"])
	if sim.clock.minute_of_day < int(one["from"]):
		return "It begins at %s." % SimDate.clock_words(int(one["from"]))
	if sim.clock.minute_of_day >= int(one["until"]):
		return "It's over for this year."
	return "You're there already." if sim.state.main_character()["action"].get("kind", "") == "gather" else ""
