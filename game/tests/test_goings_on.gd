extends "res://tests/test_case.gd"
## What goes on from day to day: incidents, surprises, little stories and
## pastimes (D-128, P-074).

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const GoingsOn := preload("res://sim/systems/goings_on.gd")
const Pastimes := preload("res://sim/systems/pastimes.gd")
const Life := preload("res://sim/systems/life.gd")
const Choices := preload("res://view/action_choices.gd")
const Describe := preload("res://view/describe.gd")
const LifeWords := preload("res://view/life_words.gd")

const SCENARIO: String = "maynard_street_spring_1950"
const ME: String = "mn_p_02"


func _on(month: int, day: int, minute: int = 0) -> Simulation:
	var sim: Simulation = Simulation.new_game(WorldLoader.load_world(SCENARIO), 1950, SimDate.to_day_index(1950, month, day), 0)
	sim.advance_minutes(minute)
	return sim


## Plans one incident for this very minute and lets it begin.
func _begin(sim: Simulation, incident_id: String) -> Dictionary:
	sim.state.goings["today"] = [{"id": incident_id, "at": sim.clock.minute_of_day, "stage": "later", "a": "", "b": "", "crowd": [], "place_id": "", "x": 0, "y": 0, "ends": -1, "joined": 0, "settled": 0}]
	for wait: int in 60:
		sim.tick()
		if not GoingsOn.now(sim).is_empty():
			break
	return GoingsOn.now(sim)


func _answer(sim: Simulation, option: int = 0) -> void:
	sim.give_order(ME, {"kind": "decide", "option": sim.state.life["choice"]["options"][option]})


## Whether a question still has a place where a name should be.
func _has_gaps(asked: Dictionary) -> bool:
	return (str(asked["title"]) + str(asked["text"]) + str(asked["answers"])).contains("{")


func _events(sim: Simulation, type: String) -> Array:
	return sim.state.event_log.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func test_no_two_weeks_are_alike() -> void:
	var seen: Array = []
	for master_seed: int in [1, 2]:
		var sim: Simulation = Simulation.new_game(WorldLoader.load_world(SCENARIO), master_seed)
		var kinds: Dictionary = {}
		for day: int in 7:
			sim.advance_minutes(1440)
			if not sim.state.life["choice"].is_empty():
				_answer(sim, -1)
		for event: Dictionary in _events(sim, "incident"):
			kinds[event["incident_id"]] = true
			check(not Describe.event(sim, event).contains("{"), "told in full: %s" % Describe.event(sim, event))
		check(kinds.size() >= 6, "a good many things in a week: %d" % kinds.size())
		for event: Dictionary in _events(sim, "incident_over"):
			check(not Describe.event(sim, event).contains("{"), "and how each ended: %s" % Describe.event(sim, event))
		seen.append(kinds.keys())
	check(seen[0] != seen[1], "and another game has others")


func test_an_incident_runs_its_course_without_you() -> void:
	var sim: Simulation = _on(5, 6, 1000)
	var one: Dictionary = _begin(sim, "inc_fence_row")
	check(not one.is_empty(), "two neighbors have words")
	var a: String = one["a"]
	var b: String = one["b"]
	sim.advance_minutes(12)
	check_eq(Describe.activity(sim, sim.state.people[a]), "Having words", "they are seen to")
	var before: int = sim.state.regard(a, b)
	sim.advance_minutes(30)
	check(GoingsOn.now(sim).is_empty(), "it blows over")
	check(sim.state.regard(a, b) < before, "with some harm done")
	check(sim.state.people.values().all(func(p: Dictionary) -> bool: return p["action"].get("kind", "") != "attend"), "and everyone goes about their day")
	check_eq(_events(sim, "incident_over").size() >= 1, true, "it is in the news")


func test_you_can_take_a_hand_in_it() -> void:
	var sim: Simulation = _on(5, 6, 1000)
	var one: Dictionary = _begin(sim, "inc_fence_row")
	var a: String = one["a"]
	var b: String = one["b"]
	check_eq(sim.order_refusal(ME, {"kind": "look_in"}), "", "you may go over")
	check_eq(Choices.menu_for(sim, "incident", one["id"])["choices"][0]["id"], "look_in", "its mark offers it")
	sim.give_order(ME, {"kind": "look_in"})
	for minute: int in 25:
		sim.tick()
		if not sim.state.life["choice"].is_empty():
			break
	var asked: Dictionary = LifeWords.question(sim)
	check_eq(asked["title"], "Words over a fence", "there you are asked what you'll do")
	check(asked["text"] != "" and not _has_gaps(asked), "in full")
	var between: int = sim.state.regard(a, b)
	var of_me: int = sim.state.regard(a, ME)
	_answer(sim, 0)
	sim.advance_minutes(2)
	check(sim.state.regard(a, b) > between and sim.state.regard(a, ME) > of_me, "calming them is good for everyone")
	check(GoingsOn.now(sim).is_empty(), "and settles it")
	check(sim.order_refusal(ME, {"kind": "look_in"}) != "", "there is nothing more to see")


func test_one_thing_leads_to_another() -> void:
	var sim: Simulation = _on(5, 6, 1000)
	var one: Dictionary = _begin(sim, "inc_fence_row")
	var a: String = one["a"]
	var b: String = one["b"]
	sim.state.goings["planned"] = [{"id": "inc_made_up", "day": sim.clock.day_index + 1, "a": a, "b": b}]
	var made_up: Array = []
	for day: int in 3:
		sim.advance_minutes(1440)
		if not sim.state.life["choice"].is_empty():
			_answer(sim, -1)
	made_up = _events(sim, "incident").filter(func(e: Dictionary) -> bool: return e["incident_id"] == "inc_made_up")
	if made_up.is_empty():
		check(sim.state.goings["planned"].is_empty(), "if one of them was away it came to nothing")
	else:
		check_eq([made_up[0]["person_id"], made_up[0]["second_id"]], [a, b], "the same two make it up")


func test_every_incident_can_happen() -> void:
	# Each has a season, a weather and people it can be about.
	var sim: Simulation = _on(5, 6)
	for record: Dictionary in sim.world["life"]["incidents"]:
		for option: Dictionary in record["options"]:
			for lead: Dictionary in option.get("leads", []) + record["leads"]:
				check(not GoingsOn.incident(sim.world, lead["id"]).is_empty(), "%s leads somewhere" % record["id"])
	for name: String in ["inc_spill", "inc_mouse", "inc_wrong_change"]:
		var in_store: Simulation = _on(5, 6, 640)
		var one: Dictionary = _begin(in_store, name)
		check(not one.is_empty() and GoingsOn.is_indoors(in_store, one), "%s is in the store" % name)
		check(in_store.state.people[one["a"]]["workplace_id"] != "", "with whoever keeps it")
		in_store.give_order(ME, {"kind": "look_in"})
		for minute: int in 30:
			in_store.tick()
			if not in_store.state.life["choice"].is_empty():
				break
		check_eq(in_store.state.life["choice"].get("happening_id", ""), name, "%s: you go in and are asked" % name)


func test_saving_in_the_middle_of_it() -> void:
	var sim: Simulation = _on(5, 6, 1000)
	_begin(sim, "inc_race")
	sim.give_order(ME, {"kind": "look_in"})
	for part: int in 12:
		var other: Simulation = SaveGame.restore(SaveGame.to_text(sim), WorldLoader.load_world(SCENARIO))["simulation"]
		check_eq(other.state_hash(), sim.state_hash(), "as it was, %d" % part)
		sim.advance_minutes(5)
		other.advance_minutes(5)
		check_eq(other.state_hash(), sim.state_hash(), "and as it goes on, %d" % part)


## Answers a whole story, always the same way, and returns the steps it had.
func _story(arc_id: String, option: int) -> Array[String]:
	var sim: Simulation = _on(6, 5, 700)
	var ids: Array = sim.state.sorted_person_ids().filter(func(id: String) -> bool:
		return sim.state.people[id]["household_id"] != sim.state.player_household_id() and SimDate.age_on(sim.state.people[id]["birth_day"], sim.clock.day_index) >= 18)
	var arc: Dictionary = GoingsOn.arc(sim.world, arc_id)
	sim.state.goings["arcs"][arc_id] = {"step": arc["first"], "day": sim.clock.day_index, "since": sim.clock.day_index, "neighbor": ids[0], "second": ids[-1] if arc["two"] else ""}
	var steps: Array[String] = []
	for hour: int in 24 * 40:
		sim.advance_minutes(60)
		var choice: Dictionary = sim.state.life["choice"]
		if choice.is_empty():
			continue
		if str(choice["happening_id"]).begins_with(arc_id):
			steps.append(str(choice["happening_id"]).get_slice(":", 1))
			var asked: Dictionary = LifeWords.question(sim)
			check(not _has_gaps(asked), "%s is told in full" % choice["happening_id"])
			_answer(sim, mini(option, choice["options"].size() - 1))
			check(LifeWords.after(sim, _events(sim, "chose")[-1]) != "", "and what came of it")
			if sim.state.goings["arcs"][arc_id]["step"] == "":
				return steps
		else:
			_answer(sim, -1)
	return steps


func test_a_story_is_told_in_steps_and_ends() -> void:
	check_eq(_story("arc_ladder", 0), ["gone", "seen", "back"] as Array[String], "asking leads one way")
	check_eq(_story("arc_ladder", 1), ["gone", "back"] as Array[String], "waiting another")
	check_eq(_story("arc_speech", 0), ["asks", "hour"] as Array[String], "and some are about one person")


func test_stories_begin_once_you_know_people() -> void:
	var sim: Simulation = _on(6, 5, 700)
	for id: String in sim.state.sorted_person_ids():
		if sim.state.people[id]["household_id"] != sim.state.player_household_id():
			sim.state.add_regard(id, ME, 5)
			sim.state.add_regard(ME, id, 5)
	var begun: bool = false
	for day: int in 40:
		sim.advance_minutes(1440)
		if not sim.state.life["choice"].is_empty():
			_answer(sim, -1)
		begun = begun or not sim.state.goings["arcs"].is_empty()
	check(begun, "in forty days at least one has begun")


func test_skipping_ahead_is_not_held_up() -> void:
	var sim: Simulation = _on(6, 5, 700)
	sim.state.living_on = true
	sim.state.goings["surprise_at"] = sim.clock.minute_of_day + 5
	_begin(sim, "inc_wagon")
	check(sim.state.life["choice"].is_empty(), "nothing is asked while time is skipped")


func test_people_are_at_something() -> void:
	var sim: Simulation = _on(6, 10, 600)
	var seen: Dictionary = {}
	for part: int in 30:
		sim.advance_minutes(20)
		for person: Dictionary in sim.state.people.values():
			var action: Dictionary = person["action"]
			if action.get("what", "") == "" or action["kind"] == "attend" or not action["started"]:
				continue
			var record: Dictionary = Pastimes.record(sim, action["what"])
			var age: int = SimDate.age_on(person["birth_day"], sim.clock.day_index)
			check(age >= int(record["ages"][0]) and age <= int(record["ages"][1]), "%s suits their age" % action["what"])
			check(record["months"].is_empty() or record["months"].has(6), "and the season")
			if person["id"] != ME:
				check_eq(Describe.activity(sim, person), record["doing"], "and is what is said of them")
			seen[action["what"]] = true
	check(seen.size() >= 15, "many different things on one day: %d" % seen.size())
