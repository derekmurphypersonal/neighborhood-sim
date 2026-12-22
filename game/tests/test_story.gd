extends "res://tests/test_case.gd"
## The settling-in story (P-052): worked out from the log and the state,
## changing nothing, and always with something the player can follow.

const Story := preload("res://sim/reports/story.gd")
const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const DataValidator := preload("res://sim/io/data_validator.gd")
const Family := preload("res://sim/family.gd")
const Records := preload("res://sim/state/records.gd")
const Families := preload("res://tools/families.gd")
const StoryPlayer := preload("res://tools/story_player.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")

const SCENARIO: String = "maynard_street_spring_1950"
const ME: String = "mn_p_02"


func _card(simulation: Simulation) -> Dictionary:
	return Story.current(simulation.state, simulation.world, simulation.clock)


func _ids(card: Dictionary) -> Array:
	return card["steps"].map(func(step: Dictionary) -> String: return step["id"])


## Moves only the clock, for looking at a card on a later day.
func _set_day(simulation: Simulation, day: int, minute: int = 600) -> void:
	simulation.clock.day_index = SimDate.to_day_index(1950, 4, 3) + day - 1
	simulation.clock.minute_of_day = minute


func test_the_first_card() -> void:
	var simulation: Simulation = Simulation.new_game(WorldLoader.load_world(SCENARIO), 1950)
	var before: String = simulation.state_hash()
	var card: Dictionary = _card(simulation)
	check_eq(simulation.state_hash(), before, "reading the story changes nothing")
	check_eq([card["chapter"], card["day_title"]], ["Settling in", "Moving-in day"], "the chapter and the day")
	check_eq(_ids(card), ["breakfast", "step_outside", "say_hello"], "three steps")
	check_eq(card["next_id"], "breakfast", "one of them next")
	var step: Dictionary = card["steps"][0]
	check_eq([step["title"], step["done"], step["can_do_now"], step["target"]], ["Have breakfast", false, true, {"kind": "room", "id": "kitchen"}], "the step's fields")
	simulation.give_order(ME, {"kind": "eat"})
	simulation.advance_minutes(3)
	card = _card(simulation)
	check(card["steps"][0]["done"] and card["next_id"] == "step_outside", "within minutes it is ticked and the next comes up")


func test_without_a_main_character_there_is_no_story() -> void:
	var simulation: Simulation = Simulation.new_game(WorldLoader.load_world("fixture_street_spring_1950"), 1)
	check_eq(_card(simulation), {"chapter": "", "day_title": "", "steps": [], "next_id": ""}, "an empty card")


func test_steps_suit_the_family() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var families: Dictionary = Families.all(world)
	var offered: Dictionary = {}
	for label: String in families:
		var simulation: Simulation = Simulation.new_game(Family.apply(world, families[label]), 4)
		_set_day(simulation, 7)
		var facts: Dictionary = Story._facts(simulation.state, simulation.world, simulation.clock, simulation.state.main_character())
		offered[label] = (world["story"]["steps"] as Array).filter(func(s: Dictionary) -> bool: return Story._suits(facts, s)).map(func(s: Dictionary) -> String: return s["id"])
	check(offered["couple with children"].has("go_to_work") and not offered["couple with children"].has("own_time"), "work for someone with a job")
	for id: String in ["go_to_work", "ask_family", "family_talk", "family_meal"]:
		check(not offered["one person, no job"].has(id), "not \"%s\" for someone alone without a job" % id)
	check(offered["one person, no job"].has("own_time") and offered["one person, no job"].has("sunday_call"), "but steps of their own")
	check(offered["an older pair"].has("family_meal") and not offered["an older pair"].has("go_to_work"), "a meal together for two at home")


## Someone who does nothing at all still has a card they could follow, at any
## hour of any day; nothing is ever failed.
func test_an_idle_player_is_never_stuck() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var families: Dictionary = Families.all(world)
	for label: String in families:
		var simulation: Simulation = Simulation.new_game(Family.apply(world, families[label]), 4)
		var watcher: StoryPlayer = StoryPlayer.new(simulation)
		for step: int in 9 * 24 * 2:
			simulation.advance_minutes(30)
			watcher._look_at(_card(simulation))
		check_eq(watcher.troubles, [] as Array[String], "%s: every card can be followed" % label)
		_set_day(simulation, 9, 660)
		var card: Dictionary = _card(simulation)
		check_eq(card["day_title"], "Still settling in", "%s: the first steps are still there on day nine" % label)
		check(card["steps"].size() == 3 and card["next_id"] != "", "%s: with one next" % label)


## Following the card for two days: every step done, none refused. The whole
## week is played by tools/play_story.gd.
func test_the_first_days_can_be_played() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var families: Dictionary = Families.all(world)
	for label: String in families:
		var simulation: Simulation = Simulation.new_game(Family.apply(world, families[label]), 1950)
		var player: StoryPlayer = StoryPlayer.new(simulation)
		player.play(1440 + 660)
		check_eq(player.troubles, [] as Array[String], "%s: nothing the card asked for was refused" % label)
		for id: String in ["breakfast", "step_outside", "say_hello", "groceries"]:
			check(player.steps.has(id) and player.steps[id]["finished"] >= 0, "%s: \"%s\" was done" % [label, id])
		var start: int = SimDate.to_day_index(1950, 4, 3) * 1440 + 420
		check(int(player.steps["breakfast"]["finished"]) - start <= 5, "%s: the first step within a few minutes" % label)
		check(int(player.steps["say_hello"]["finished"]) - start <= 180, "%s: the first talk on the first morning" % label)


func _talk(simulation: Simulation, other: String, day: int, change: int, approach: String = "", place_id: String = "") -> void:
	simulation.state.log_event(SimDate.to_day_index(1950, 4, 3) + day - 1, 600, "conversation", 1, {
		"a": ME, "b": other, "minutes": 10, "a_change": change, "b_change": change, "first_meeting": false, "place_id": place_id, "approach": approach, "outcome": "well"})
	simulation.state.add_regard(ME, other, change)
	simulation.state.add_regard(other, ME, change)


func _did(simulation: Simulation, what: String, day: int, with_ids: Array = []) -> void:
	simulation.state.log_event(SimDate.to_day_index(1950, 4, 3) + day - 1, 600, "main_did", 1, {"person_id": ME, "what": what, "place_id": "", "with_ids": with_ids})


func test_each_rule_is_ticked_by_what_it_asks() -> void:
	var simulation: Simulation = Simulation.new_game(WorldLoader.load_world(SCENARIO), 1950)
	_set_day(simulation, 7, 700)
	var done: Callable = func(id: String) -> bool:
		var facts: Dictionary = Story._facts(simulation.state, simulation.world, simulation.clock, simulation.state.main_character())
		for step: Dictionary in simulation.world["story"]["steps"]:
			if step["id"] == id:
				return Story._done_at(facts, step["done"], 0) >= 0
		return false
	for step: Dictionary in simulation.world["story"]["steps"]:
		check(not done.call(step["id"]), "%s is not done at the start" % step["id"])
	_talk(simulation, "mn_p_10", 1, 4, "chat")
	check(done.call("say_hello") and not done.call("see_again") and not done.call("three_names"), "one talk is a hello")
	_talk(simulation, "mn_p_10", 2, 4, "joke")
	check(done.call("see_again") and done.call("other_ways") and done.call("friendlier"), "a second, with a joke, brings two people closer")
	_talk(simulation, "mn_p_07", 2, 1)
	_talk(simulation, "mn_p_08", 2, 1)
	check(done.call("three_names"), "three people met")
	_did(simulation, "eat", 3, ["mn_p_01"])
	check(done.call("breakfast") and not done.call("family_meal"), "a meal on Wednesday is only a meal")
	_did(simulation, "eat", 7, [])
	check(not done.call("family_meal"), "nor is one eaten alone on Sunday")
	_did(simulation, "eat", 7, ["mn_p_01"])
	check(done.call("family_meal"), "with the family it is")
	_talk(simulation, "mn_p_03", 4, 1)
	check(done.call("family_talk") and not done.call("have_someone_over"), "talk at home")
	simulation.state.log_event(simulation.clock.day_index, 1200, "visit_hosted", 2, {"person_id": ME, "household_id": "mn_hh_01", "guest_id": "mn_p_10", "host_ids": ["mn_p_01"], "minutes": 60})
	check(not done.call("have_someone_over"), "a guest you were not at home for does not count")


func test_after_the_chapter_come_suggestions() -> void:
	var simulation: Simulation = Simulation.new_game(WorldLoader.load_world(SCENARIO), 1950)
	for what: String in ["eat", "go_out", "work", "pastime"]:
		_did(simulation, what, 1)
	for other: String in ["mn_p_10", "mn_p_07", "mn_p_08"]:
		_talk(simulation, other, 1, 5, "ask")
		_talk(simulation, other, 2, 5, "ask")
	_talk(simulation, "mn_p_03", 2, 1)
	_did(simulation, "eat", 7, ["mn_p_01"])
	var day: int = simulation.clock.day_index
	simulation.state.log_event(day, 700, "shopping", 1, {"household_id": "mn_hh_01", "person_id": ME, "meals": 5, "cost_cents": 110, "wanted_meals": 5})
	simulation.state.log_event(day, 700, "asked_family", 1, {"person_id": ME, "other_id": "mn_p_03", "request": "go_out"})
	simulation.state.log_event(day, 1200, "visit_hosted", 2, {"person_id": ME, "household_id": "mn_hh_01", "guest_id": "mn_p_10", "host_ids": [ME], "minutes": 60})
	simulation.advance_minutes(180)
	for later: int in range(8, 20):
		_set_day(simulation, later)
		var card: Dictionary = _card(simulation)
		check_eq(card["chapter"], "Life on the street", "the chapter is over")
		check(card["steps"].size() >= 2 and card["steps"].size() <= 3 and card["next_id"] != "", "two or three suggestions, one next")
		check_eq(_ids(_card(simulation)), _ids(card), "the same all day")
		check(card["steps"].all(func(step: Dictionary) -> bool: return not step["done"]), "none of them done already")


func test_story_data_is_validated() -> void:
	var register: Dictionary = {"all": {}, "tertiary": {}, "findings": {}}
	var step: Dictionary = {"id": "s", "type": "step", "day": 1, "suits": [], "done": {"rule": "did"}, "target": "home", "title": "T", "why": "W", "how": {"now": "H"}, "provenance": {"status": "fictional"}}
	check_eq(DataValidator.validate_document({"layer": "fiction", "records": [step]}, "fiction", "t", register), [] as Array[String], "a sound step")
	for change: Array in [["title", ""], ["how", {}], ["done", {}], ["day", 9], ["suits", null], ["target", null]]:
		var bad: Dictionary = step.duplicate(true)
		bad[change[0]] = change[1]
		check(DataValidator.validate_document({"layer": "fiction", "records": [bad]}, "fiction", "t", register).size() == 1, "%s = %s is reported" % change)
