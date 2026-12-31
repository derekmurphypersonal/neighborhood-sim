extends RefCounted
## What goes on from day to day (D-128, P-074; docs/YEAR.md §3). Three things,
## all invented and all kept as data in data/fiction/life/:
##
##   incidents   a kite up a tree, a quarrel over a fence, a pram race: a few
##               each day, somewhere on the street or in the store, among
##               whoever is about. They run their course whether or not
##               anyone minds; the main character may walk over and take a
##               hand, and then it is theirs to settle. One can lead to another.
##   surprises   the small everyday choices (life.gd's happenings) turning up
##               at any hour of a day that is being played.
##   arcs        little stories told in steps some days apart, where what the
##               player answers decides which step comes next.
##
## Runs where life events do. Everything it remembers is in
## WorldState.goings. All rates are invented (data/tuning/life.json).

const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Footpaths := preload("res://sim/world/footpaths.gd")
const Behavior := preload("res://sim/systems/behavior.gd")
const History := preload("res://sim/systems/history.gd")
const Life := preload("res://sim/systems/life.gd")
const StreetEvents := preload("res://sim/systems/street_events.gd")
const Weather := preload("res://sim/systems/weather.gd")

## How long an incident waits for the right people before it comes to nothing.
const PATIENCE: int = 60
## Nobody is kept up by one.
const LATEST: int = 1260
const ROLES: Array[String] = ["child", "adult", "older", "anyone", "keeper"]
const PLACES: Array[String] = ["front", "road", "store", "in_store"]


static func fresh() -> Dictionary:
	return {"today": [], "had": {}, "planned": [], "arcs": {}, "surprise_at": -1, "last_asked": -1000000}


static func incident(world: Dictionary, incident_id: String) -> Dictionary:
	for one: Dictionary in world["life"]["incidents"]:
		if one["id"] == incident_id:
			return one
	return {}


static func arc(world: Dictionary, arc_id: String) -> Dictionary:
	for one: Dictionary in world["life"]["arcs"]:
		if one["id"] == arc_id:
			return one
	return {}


## The step of an arc a choice is about ("arc_ladder:second"), in the shape
## of a happening; {} if there is none.
static func arc_step(world: Dictionary, step_id: String) -> Dictionary:
	return arc(world, step_id.get_slice(":", 0)).get("steps", {}).get(step_id.get_slice(":", 1), {})


# --- Once a day --------------------------------------------------------------------

static func on_day_start(sim: RefCounted) -> void:
	if sim.state.life.is_empty() or sim.state.main_character_id == "" or sim.world["life"]["incidents"].is_empty():
		return
	if sim.state.goings.is_empty():
		sim.state.goings = fresh()
	var goings: Dictionary = sim.state.goings
	var generator: RandomNumberGenerator = sim.rng.stream("goings")
	for one: Dictionary in goings["today"]:
		_send_off(sim, one)
	goings["today"] = []
	# What yesterday, or last week, led to.
	for plan: Dictionary in (goings["planned"] as Array).duplicate():
		if int(plan["day"]) <= sim.clock.day_index:
			goings["planned"].erase(plan)
			_expect(sim, generator, plan["id"], plan["a"], plan["b"])
	var wanted: int = generator.randi_range(int(sim.tuning["incidents_min"]), int(sim.tuning["incidents_max"]))
	var fitting: Array = (sim.world["life"]["incidents"] as Array).filter(func(record: Dictionary) -> bool: return _in_season(sim, record))
	while goings["today"].size() < wanted and not fitting.is_empty():
		var record: Dictionary = fitting.pop_at(generator.randi_range(0, fitting.size() - 1))
		_expect(sim, generator, record["id"], "", "")
	goings["surprise_at"] = -1
	if sim.clock.day_index >= int(sim.state.life["since"]) + int(sim.tuning["surprise_quiet_days"]) and generator.randi_range(1, 1000) <= int(sim.tuning["surprise_per_mille"]):
		goings["surprise_at"] = generator.randi_range(int(sim.tuning["surprise_from_minute"]), int(sim.tuning["surprise_until_minute"]))
	_perhaps_an_arc(sim, generator)


static func _in_season(sim: RefCounted, record: Dictionary) -> bool:
	if record.get("only_after", false) or sim.clock.day_index - int(sim.state.goings["had"].get(record["id"], -1000)) < int(sim.tuning["incident_again_days"]):
		return false
	var month: int = SimDate.from_day_index(sim.clock.day_index)["month"]
	if not record["months"].is_empty() and not record["months"].has(month):
		return false
	match str(record["weather"]):
		"snow": return Weather.snow_lies(sim, sim.clock.day_index)
		"rain": return Weather.rains(sim, sim.clock.day_index)
	return true


static func _expect(sim: RefCounted, generator: RandomNumberGenerator, incident_id: String, a: String, b: String) -> void:
	var record: Dictionary = incident(sim.world, incident_id)
	if record.is_empty():
		return
	sim.state.goings["today"].append({
		"id": incident_id, "at": generator.randi_range(int(record["from"]), int(record["until"])), "stage": "later",
		"a": a, "b": b, "crowd": [], "place_id": "", "x": 0, "y": 0, "ends": -1, "joined": 0, "settled": 0,
	})


# --- Every minute --------------------------------------------------------------------

static func step(sim: RefCounted) -> void:
	var goings: Dictionary = sim.state.goings
	if goings.is_empty():
		return
	var minute: int = sim.clock.minute_of_day
	for one: Dictionary in (goings["today"] as Array).duplicate():
		if one["stage"] == "later":
			if minute >= int(one["at"]) and not _begin(sim, one) and minute >= int(one["at"]) + PATIENCE:
				goings["today"].erase(one)
		else:
			_go_on(sim, one)
	_ask_what_is_due(sim)


## The incident going on now, or {}. One at a time.
static func now(sim: RefCounted) -> Dictionary:
	for one: Dictionary in sim.state.goings.get("today", []):
		if one["stage"] == "on":
			return one
	return {}


## The incident someone is in the middle of, or {}.
static func of(sim: RefCounted, person_id: String) -> Dictionary:
	var one: Dictionary = now(sim)
	if one.is_empty() or not (one["a"] == person_id or one["b"] == person_id or (one["crowd"] as Array).has(person_id) or person_id == sim.state.main_character_id):
		return {}
	return one


static func _begin(sim: RefCounted, one: Dictionary) -> bool:
	var record: Dictionary = incident(sim.world, one["id"])
	if record.is_empty() or not now(sim).is_empty() or not StreetEvents.now(sim).is_empty() or not _weather_suits(sim, record):
		return false
	var end: int = sim.clock.minute_of_day + int(record["minutes"])
	if end > LATEST:
		return false
	var generator: RandomNumberGenerator = sim.rng.stream("goings")
	var a: String = _cast(sim, generator, record["who"][0], end, one["a"], [])
	if a == "":
		return false
	var b: String = ""
	if record["who"].size() > 1:
		b = _cast(sim, generator, record["who"][1], end, one["b"], [sim.state.people[a]["household_id"]])
		if b == "":
			return false
	var at: Array = _place(sim, record, a)
	one.merge({"stage": "on", "a": a, "b": b, "place_id": at[0], "x": at[1], "y": at[2], "ends": sim.clock.abs_minute() + int(record["minutes"])}, true)
	sim.state.goings["had"][one["id"]] = sim.clock.day_index
	for person_id: String in [a, b]:
		if person_id != "" and sim.state.people[person_id]["workplace_id"] == "":
			_send_to(sim, one, sim.state.people[person_id], record)
	# Whoever has nothing better to do comes to look.
	var idle: Array = sim.state.sorted_person_ids().filter(func(id: String) -> bool:
		return id != a and id != b and _is_free(sim, id, end) and sim.state.people[id]["household_id"] != sim.state.player_household_id())
	while one["crowd"].size() < int(record["crowd"]) and not idle.is_empty():
		var person_id: String = idle.pop_at(generator.randi_range(0, idle.size() - 1))
		one["crowd"].append(person_id)
		_send_to(sim, one, sim.state.people[person_id], record)
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "incident", 1, {"person_id": a, "second_id": b, "incident_id": one["id"], "place_id": one["place_id"]})
	return true


static func _weather_suits(sim: RefCounted, record: Dictionary) -> bool:
	match str(record["weather"]):
		"rain": return Weather.rain_now(sim) > 0
		"snow": return Weather.depth(sim) >= 10 and not Weather.keeps_in(sim)
		"any": return not History.is_now(sim, "stay_in")
	return not Weather.keeps_in(sim) and Weather.depth(sim) < 10 and not History.is_now(sim, "stay_in")


static func _age(sim: RefCounted, person_id: String) -> int:
	return SimDate.age_on(sim.state.people[person_id]["birth_day"], sim.clock.day_index)


## Someone for a part, who is about and has the time; "" if there is nobody.
## The one asked for by name, if any, or nobody.
static func _cast(sim: RefCounted, generator: RandomNumberGenerator, role: String, end: int, named: String, not_from: Array) -> String:
	if role == "keeper":
		for person_id: String in sim.state.sorted_person_ids():
			var action: Dictionary = sim.state.people[person_id]["action"]
			if sim.state.people[person_id]["workplace_id"] != "" and action.get("kind", "") == "work" and action["started"]:
				return person_id
		return ""
	var fits: Array = ([named] if named != "" else sim.state.sorted_person_ids()).filter(func(id: String) -> bool:
		var person: Dictionary = sim.state.people[id]
		if sim.state.has_moved_away(id) or id == sim.state.main_character_id or not_from.has(person["household_id"]) or not _is_free(sim, id, end):
			return false
		if person["household_id"] == sim.state.player_household_id() and role != "child":
			return false
		var age: int = _age(sim, id)
		match role:
			"child": return age >= 5 and age <= 13
			"adult": return age >= 18
			"older": return age >= 50
		return age >= 8)
	return "" if fits.is_empty() else str(fits[generator.randi_range(0, fits.size() - 1)])


static func _is_free(sim: RefCounted, person_id: String, end: int) -> bool:
	var person: Dictionary = sim.state.people[person_id]
	var action: Dictionary = person["action"]
	if person_id == sim.state.main_character_id or person["at"] == Records.AT_OFFMAP or person["workplace_id"] != "" or not person["orders"].is_empty() \
			or Life.is_ill(sim, person_id) or _age(sim, person_id) < 5 or sim.world["schedules"][person["schedule_id"]].get("housebound", false):
		return false
	if not action.is_empty() and (not ["idle", "need"].has(action["source"]) or ["eat", "sleep"].has(action["kind"])):
		return false
	if sim.state.invitation.get("guest_id", "") == person_id:
		return false
	var plan: Dictionary = Behavior.plan_today(sim, person)
	var minute: int = sim.clock.minute_of_day
	return not Behavior.is_sleep_time(plan, minute) and not Behavior.is_sleep_time(plan, end) \
			and (not plan.has("away") or end < int(plan["away"]["leave"]) or minute >= int(plan["away"]["back"]))


## Where it happens: [building, x, y].
static func _place(sim: RefCounted, record: Dictionary, a: String) -> Array:
	var store: String = sim.area.institution_of_kind("store")
	var building: String = sim.state.households[sim.state.people[a]["household_id"]]["home_id"]
	if ["store", "in_store"].has(record["where"]) and store != "":
		building = store
	var door: Array = sim.area.door_of(building)
	var front: Array = sim.area.front_of(building)
	var out: Vector2 = Vector2(int(front[0]) - int(door[0]), int(front[1]) - int(door[1])).normalized()
	var reach: float = float(int(sim.tuning["street_event_out_inches"])) if record["where"] == "road" else (60.0 if record["where"] == "front" else 0.0)
	var at: Array = Footpaths.clear_point(sim.area, int(front[0]) + roundi(out.x * reach), int(front[1]) + roundi(out.y * reach))
	return [building, at[0], at[1]]


static func is_indoors(sim: RefCounted, one: Dictionary) -> bool:
	return incident(sim.world, one["id"]).get("where", "") == "in_store"


## Off to it: those it is about in the middle, the others round about.
static func _send_to(sim: RefCounted, one: Dictionary, person: Dictionary, record: Dictionary) -> void:
	var indoors: bool = record["where"] == "in_store"
	var action: Dictionary = Records.new_action("attend", "event", Records.AT_INSIDE if indoors else Records.AT_OUTSIDE, one["place_id"])
	var place: int = 0 if one["a"] == person["id"] else (1 if one["b"] == person["id"] else 2 + (one["crowd"] as Array).size())
	var spot: Vector2 = Vector2([-34, 34][place], 0) if place < 2 else Vector2.from_angle(TAU * float(place - 2) / 7.0 + 0.5) * 92.0
	var at: Array = Footpaths.clear_point(sim.area, int(one["x"]) + roundi(spot.x), int(one["y"]) + roundi(spot.y))
	action["tx"] = at[0]
	action["ty"] = at[1]
	action["until"] = one["ends"]
	action["room_kind"] = "shop" if indoors else ""
	action["what"] = one["id"]
	person["action"] = action


static func _go_on(sim: RefCounted, one: Dictionary) -> void:
	var me: Dictionary = sim.state.main_character()
	var doing: Dictionary = me["action"]
	if int(one["joined"]) == 0 and doing.get("kind", "") == "attend" and doing["started"] and doing["what"] == one["id"] and sim.state.life["choice"].is_empty():
		one["joined"] = 1
		if not sim.state.living_on:
			_ask_about(sim, one)
	if int(one["settled"]) == 1 or sim.clock.abs_minute() >= int(one["ends"]):
		_over(sim, one)


static func _ask_about(sim: RefCounted, one: Dictionary) -> void:
	var record: Dictionary = incident(sim.world, one["id"])
	var options: Array = (record["options"] as Array).map(func(option: Dictionary) -> String: return option["id"])
	var details: Dictionary = {"happening_id": one["id"], "second_id": one["b"]}
	Life.ask(sim, "happening", sim.state.main_character_id, one["a"], options, options[-1], details)
	sim.state.goings["last_asked"] = sim.clock.abs_minute()


## It is over: by itself, or because the main character has settled it.
static func _over(sim: RefCounted, one: Dictionary) -> void:
	var record: Dictionary = incident(sim.world, one["id"])
	sim.state.goings["today"].erase(one)
	if int(one["settled"]) == 0:
		var alone: Dictionary = record["alone"]
		if one["b"] != "":
			sim.state.add_regard(one["a"], one["b"], int(alone.get("between", 0)))
			sim.state.add_regard(one["b"], one["a"], int(alone.get("between", 0)))
		sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "incident_over", 1, {"person_id": one["a"], "second_id": one["b"], "incident_id": one["id"], "place_id": one["place_id"]})
		_lead_on(sim, one, record.get("leads", []))
	_send_off(sim, one)


static func _send_off(sim: RefCounted, one: Dictionary) -> void:
	for person_id: String in [one["a"], one["b"], sim.state.main_character_id] + one["crowd"]:
		if person_id == "" or not sim.state.people.has(person_id):
			continue
		var person: Dictionary = sim.state.people[person_id]
		if person["action"].get("kind", "") == "attend":
			person["action"] = {}
		elif not person["action"].get("resume", {}).is_empty() and person["action"]["resume"]["kind"] == "attend":
			person["action"]["resume"] = {}


static func _lead_on(sim: RefCounted, one: Dictionary, leads: Array) -> void:
	var generator: RandomNumberGenerator = sim.rng.stream("goings")
	for lead: Dictionary in leads:
		if generator.randi_range(1, 100) <= int(lead["percent"]):
			sim.state.goings["planned"].append({
				"id": lead["id"], "day": sim.clock.day_index + generator.randi_range(int(lead["days"][0]), int(lead["days"][1])), "a": one["a"], "b": one["b"],
			})
			return


# --- Going over to it ----------------------------------------------------------------

static func join_refusal(sim: RefCounted) -> String:
	var one: Dictionary = now(sim)
	if one.is_empty():
		return "There is nothing to see just now."
	if sim.state.main_character()["action"].get("what", "") == one["id"]:
		return "You're there already."
	if int(one["joined"]) == 1:
		return "You've had your say."
	return ""


static func going_over(sim: RefCounted, _person: Dictionary) -> Dictionary:
	var one: Dictionary = now(sim)
	var indoors: bool = is_indoors(sim, one)
	var action: Dictionary = Records.new_action("attend", "player", Records.AT_INSIDE if indoors else Records.AT_OUTSIDE, one["place_id"])
	var at: Array = Footpaths.clear_point(sim.area, int(one["x"]), int(one["y"]) - 58)
	action["tx"] = at[0]
	action["ty"] = at[1]
	action["until"] = maxi(int(one["ends"]), sim.clock.abs_minute() + 1)
	action["room_kind"] = "shop" if indoors else ""
	action["what"] = one["id"]
	return action


# --- Surprises and arcs -----------------------------------------------------------------

## Something to answer comes only while the day is being played, to someone
## who is up, and not on the heels of the last.
static func _ask_what_is_due(sim: RefCounted) -> void:
	var goings: Dictionary = sim.state.goings
	if sim.state.living_on or not sim.state.life["choice"].is_empty() or sim.clock.minute_of_day < int(sim.tuning["surprise_from_minute"]) \
			or sim.clock.abs_minute() - int(goings["last_asked"]) < int(sim.tuning["surprise_gap_minutes"]):
		return
	var me: Dictionary = sim.state.main_character()
	if me["at"] == Records.AT_OFFMAP or ["sleep", "talk", "attend", "gather", "together"].has(me["action"].get("kind", "")):
		return
	for arc_id: String in _sorted(goings["arcs"]):
		var under_way: Dictionary = goings["arcs"][arc_id]
		if str(under_way["step"]) == "" or int(under_way["day"]) > sim.clock.day_index:
			continue
		if sim.state.has_moved_away(under_way["neighbor"]) or (under_way["second"] != "" and sim.state.has_moved_away(under_way["second"])):
			under_way["step"] = ""  # the story has left the street
			continue
		_ask_step(sim, arc_id, under_way)
		return
	if int(goings["surprise_at"]) >= 0 and sim.clock.minute_of_day >= int(goings["surprise_at"]):
		goings["surprise_at"] = -1
		if Life.surprise(sim, sim.rng.stream("goings")):
			goings["last_asked"] = sim.clock.abs_minute()


static func _sorted(record: Dictionary) -> Array:
	var keys: Array = record.keys()
	keys.sort()
	return keys


static func _ask_step(sim: RefCounted, arc_id: String, under_way: Dictionary) -> void:
	var step_id: String = "%s:%s" % [arc_id, under_way["step"]]
	var options: Array = (arc_step(sim.world, step_id).get("options", []) as Array).map(func(option: Dictionary) -> String: return option["id"])
	under_way["step"] = ""  # until it is answered
	if options.is_empty():
		return
	Life.ask(sim, "happening", sim.state.main_character_id, under_way["neighbor"], options, options[-1], {"happening_id": step_id, "second_id": under_way["second"]})
	sim.state.goings["last_asked"] = sim.clock.abs_minute()


## Now and then a new story begins, with people the main character has met.
static func _perhaps_an_arc(sim: RefCounted, generator: RandomNumberGenerator) -> void:
	var goings: Dictionary = sim.state.goings
	var open: int = 0
	for arc_id: String in goings["arcs"]:
		open += int(goings["arcs"][arc_id]["step"] != "")
	if open >= int(sim.tuning["arcs_at_once"]) or generator.randi_range(1, 1000) > int(sim.tuning["arc_per_mille"]):
		return
	var month: int = SimDate.from_day_index(sim.clock.day_index)["month"]
	var me: String = sim.state.main_character_id
	var met: Array = sim.state.sorted_person_ids().filter(func(id: String) -> bool:
		return sim.state.people[id]["household_id"] != sim.state.player_household_id() and sim.state.have_met(me, id) and _age(sim, id) >= 18 \
				and not sim.state.life["leaving"].has(sim.state.people[id]["household_id"]))
	var fitting: Array = (sim.world["life"]["arcs"] as Array).filter(func(record: Dictionary) -> bool:
		return (record["months"].is_empty() or record["months"].has(month)) \
				and sim.clock.day_index - int(goings["arcs"].get(record["id"], {}).get("since", -1000)) >= int(sim.tuning["arc_again_days"]))
	if fitting.is_empty() or met.is_empty():
		return
	var chosen: Dictionary = fitting[generator.randi_range(0, fitting.size() - 1)]
	var neighbor: String = met[generator.randi_range(0, met.size() - 1)]
	var second: String = ""
	if chosen["two"]:
		var others: Array = met.filter(func(id: String) -> bool: return sim.state.people[id]["household_id"] != sim.state.people[neighbor]["household_id"])
		if others.is_empty():
			return
		second = others[generator.randi_range(0, others.size() - 1)]
	goings["arcs"][chosen["id"]] = {"step": chosen["first"], "day": sim.clock.day_index, "since": sim.clock.day_index, "neighbor": neighbor, "second": second}


## An answer has been given (life.gd): what it leads to.
static func after_answer(sim: RefCounted, choice: Dictionary, option: Dictionary) -> void:
	var goings: Dictionary = sim.state.goings
	if goings.is_empty():
		return
	var one: Dictionary = now(sim)
	if one.get("id", "") == choice["happening_id"]:
		one["settled"] = 1
		if one["b"] != "":
			sim.state.add_regard(one["a"], one["b"], int(option.get("between", 0)))
			sim.state.add_regard(one["b"], one["a"], int(option.get("between", 0)))
		_lead_on(sim, one, option.get("leads", []))
		return
	var under_way: Dictionary = goings["arcs"].get(str(choice["happening_id"]).get_slice(":", 0), {})
	if under_way.is_empty() or not str(choice["happening_id"]).contains(":"):
		return
	if under_way["second"] != "" and option.has("between"):
		sim.state.add_regard(under_way["neighbor"], under_way["second"], int(option["between"]))
		sim.state.add_regard(under_way["second"], under_way["neighbor"], int(option["between"]))
	if str(option.get("next", "")) != "":
		under_way["step"] = option["next"]
		under_way["day"] = sim.clock.day_index + sim.rng.stream("goings").randi_range(int(option["days"][0]), int(option["days"][1]))


# --- Saved games of another day (save_mender.gd) ---------------------------------------------

static func mend(state: Dictionary, world: Dictionary) -> void:
	var goings: Dictionary = state["goings"]
	for field: String in fresh():
		if typeof(goings.get(field)) != typeof(fresh()[field]):
			goings[field] = fresh()[field]
	var people: Dictionary = state["people"]
	goings["today"] = (goings["today"] as Array).filter(func(one: Variant) -> bool:
		return typeof(one) == TYPE_DICTIONARY and one.has_all(["id", "at", "stage", "a", "b", "crowd", "place_id", "x", "y", "ends", "joined", "settled"]) \
				and not incident(world, one["id"]).is_empty() and (one["stage"] == "later" or people.has(one["a"])) \
				and (one["b"] == "" or people.has(one["b"])) and (one["place_id"] == "" or world["area"].buildings.has(one["place_id"])))
	goings["planned"] = (goings["planned"] as Array).filter(func(plan: Variant) -> bool:
		return typeof(plan) == TYPE_DICTIONARY and plan.has_all(["id", "day", "a", "b"]) and people.has(plan["a"]) and (plan["b"] == "" or people.has(plan["b"])))
	for arc_id: String in goings["arcs"].keys():
		var under_way: Dictionary = goings["arcs"][arc_id]
		if not under_way.has_all(["step", "day", "since", "neighbor", "second"]) or not people.has(under_way["neighbor"]) \
				or (under_way["second"] != "" and not people.has(under_way["second"])):
			goings["arcs"].erase(arc_id)
		elif under_way["step"] != "" and arc_step(world, "%s:%s" % [arc_id, under_way["step"]]).is_empty():
			under_way["step"] = ""  # that story is told differently now
