extends RefCounted
## What the neighbors care about, and what the main character has learned of
## it (P-065; docs/MAIN_CHARACTER.md §4). Everyone old enough has two
## interests, a hope and a worry, all invented (data/fiction/life/
## inner_lives.json). They come out one at a time in talks that go well
## enough: interests to anyone, a hope once on friendly terms, a worry to a
## friend. What is known opens new ways to talk, and asking after a hope or a
## worry over some weeks sees it through; it always turns out well.
##
## Who cares about what follows from the game's seed and the person alone, so
## only what has been learned is kept (WorldState.known).

const SimDate := preload("res://sim/clock/sim_date.gd")
const SimRng := preload("res://sim/rng/sim_rng.gd")

const INTERESTS_EACH: int = 2
const YOUNGEST: int = 8
## How many times one asks after a hope or a worry before it is settled.
const STEPS: int = 3
const LATER: Array[String] = ["hope", "worry"]


static func _fits(sim: RefCounted, person: Dictionary, record: Dictionary) -> bool:
	var age: int = SimDate.age_on(person["birth_day"], sim.clock.day_index)
	if age < int(record["ages"][0]) or age > int(record["ages"][1]):
		return false
	match str(record["needs"]):
		"works": return int(person["daily_wage_cents"]) > 0
		"children":
			return sim.state.households[person["household_id"]]["member_ids"].any(func(id: String) -> bool:
				var other: int = SimDate.age_on(sim.state.people[id]["birth_day"], sim.clock.day_index)
				return id != person["id"] and other >= 6 and other <= 12 and age - other >= 18)
	return true


## What someone cares about, best first: a list of records of a type.
static func _cares(sim: RefCounted, person: Dictionary, type: String) -> Array:
	var fitting: Array = (sim.world["life"]["inner"][type] as Array).filter(func(record: Dictionary) -> bool: return _fits(sim, person, record))
	var rank: Dictionary = {}
	for record: Dictionary in fitting:
		rank[record["id"]] = SimRng.derive_seed(sim.rng.master_seed, "inner:%s:%s" % [person["id"], record["id"]])
	fitting.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return rank[a["id"]] < rank[b["id"]])
	return fitting


static func record(sim: RefCounted, item_id: String) -> Dictionary:
	for type: String in sim.world["life"]["inner"]:
		for one: Dictionary in sim.world["life"]["inner"][type]:
			if one["id"] == item_id:
				return one
	return {}


## What the main character knows of someone: {items: {item ID: {day last
## talked of, times}}}; {} if nothing.
static func known(sim: RefCounted, person_id: String) -> Dictionary:
	return sim.state.known.get(person_id, {})


## The known things there is more to say about: interests always, hopes and
## worries until they are settled.
static func to_talk_about(sim: RefCounted, person_id: String) -> Array:
	var found: Array = []
	var items: Dictionary = known(sim, person_id)
	for item_id: String in items:
		var one: Dictionary = record(sim, item_id)
		if not one.is_empty() and (one["type"] == "interest" or int(items[item_id]["times"]) < STEPS):
			found.append(one)
	return found


## Why something cannot be talked about now, or "".
static func refusal(sim: RefCounted, other: Dictionary, item_id: String) -> String:
	var items: Dictionary = known(sim, other["id"])
	if not items.has(item_id):
		return "You don't know that about %s." % other["given_name"]
	var one: Dictionary = record(sim, item_id)
	if one.is_empty():
		return "There's nothing more to say about that."
	if one["type"] != "interest":
		if int(items[item_id]["times"]) >= STEPS:
			return "That has turned out well."
		if sim.clock.day_index - int(items[item_id]["day"]) < int(sim.tuning["inner_gap_days"]):
			return "You spoke of that only lately. Give it a few days."
	return ""


static func is_item(approach: String) -> bool:
	return approach.contains("_")


## What talking about something adds, for the talk's change of regard: less
## when it was the subject only just now.
static func bonus(sim: RefCounted, other_id: String, item_id: String) -> int:
	var items: Dictionary = known(sim, other_id)
	if not items.has(item_id):
		return 0
	var fresh: bool = sim.clock.day_index - int(items[item_id]["day"]) >= int(sim.tuning["interest_fresh_days"]) or int(items[item_id]["times"]) == 0
	return int(sim.tuning["inner_talk_bonus"]) if fresh else 0


## A talk with the main character is over. Adds to its log entry what was
## spoken of ("about", with "step") or learned ("learned"). regard: what the
## two now think of each other, the lower way.
static func after_talk(sim: RefCounted, other: Dictionary, entry: Dictionary, regard: int) -> void:
	if SimDate.age_on(other["birth_day"], sim.clock.day_index) < YOUNGEST or entry["outcome"] == "flat":
		return
	var approach: String = entry["approach"]
	if is_item(approach):
		var item: Dictionary = sim.state.known[other["id"]][approach]
		var one: Dictionary = record(sim, approach)
		item["day"] = sim.clock.day_index
		item["times"] = int(item["times"]) + 1
		entry["about"] = approach
		entry["step"] = item["times"]
		if one["type"] != "interest" and int(item["times"]) == STEPS:
			sim.state.add_regard(other["id"], sim.state.main_character_id, int(sim.tuning["inner_settled_regard"]))
			sim.state.add_regard(sim.state.main_character_id, other["id"], int(sim.tuning["inner_settled_regard"]))
			sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "turned_out_well", 2, {
				"person_id": other["id"], "other_id": sim.state.main_character_id, "item_id": approach,
			})
		return
	# Being asked brings something out; a chat may, a joke does not.
	if approach == "joke" or approach == "" or (approach == "chat" and sim.rng.stream("inner").randi_range(1, 100) > int(sim.tuning["chat_learns_percent"])):
		return
	var item_id: String = _next_to_learn(sim, other, regard)
	if item_id == "":
		return
	if not sim.state.known.has(other["id"]):
		sim.state.known[other["id"]] = {}
	sim.state.known[other["id"]][item_id] = {"day": sim.clock.day_index, "times": 0}
	entry["learned"] = item_id


static func _next_to_learn(sim: RefCounted, other: Dictionary, regard: int) -> String:
	var items: Dictionary = known(sim, other["id"])
	var of_type: Dictionary = {"interest": 0, "hope": 0, "worry": 0}
	for item_id: String in items:
		of_type[record(sim, item_id).get("type", "interest")] += 1
	var order: Array[Array] = [["interest", 1, -100], ["hope", 1, int(sim.tuning["regard_friendly"])], ["interest", INTERESTS_EACH, -100], ["worry", 1, int(sim.tuning["regard_friend"])]]
	for want: Array in order:
		if int(of_type[want[0]]) >= int(want[1]) or regard < int(want[2]):
			continue
		for one: Dictionary in _cares(sim, other, want[0]):
			if not items.has(one["id"]):
				return one["id"]
	return ""
