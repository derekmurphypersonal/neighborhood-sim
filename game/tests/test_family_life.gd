extends "res://tests/test_case.gd"
## Evenings with the family (P-066): suppers with something told, sitting
## together round the radio, and small things asked.

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const Family := preload("res://sim/family.gd")
const Families := preload("res://tools/families.gd")
const Skip := preload("res://sim/systems/skip.gd")
const FamilyLife := preload("res://sim/systems/family_life.gd")
const Describe := preload("res://view/describe.gd")
const LifeWords := preload("res://view/life_words.gd")
const Choices := preload("res://view/action_choices.gd")

const SCENARIO: String = "maynard_street_spring_1950"
const ME: String = "mn_p_02"


func _new(seed_value: int = 1950) -> Simulation:
	return Simulation.new_game(WorldLoader.load_world(SCENARIO), seed_value)


func _events(simulation: Simulation, type: String) -> Array:
	return simulation.state.event_log.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func _until(simulation: Simulation, minute: int) -> void:
	while simulation.clock.minute_of_day != minute:
		simulation.tick()


func test_supper_together_brings_something_told() -> void:
	var simulation: Simulation = _new()
	_until(simulation, 18 * 60)
	simulation.give_order(ME, {"kind": "stand_in", "room_id": "kitchen"})
	simulation.state.main_character()["needs"]["hunger"] = 40000
	var before: int = simulation.state.regard("mn_p_03", ME)
	check_eq(simulation.give_order(ME, {"kind": "eat"}), "", "supper")
	simulation.advance_minutes(45)
	var suppers: Array = _events(simulation, "supper")
	check_eq(suppers.size(), 1, "something is told")
	var line: String = Describe.event(simulation, suppers[0])
	check(line != "" and not line.contains("{"), line)
	check(simulation.state.regard("mn_p_03", ME) >= before, "and they are the closer for it")
	simulation.state.main_character()["needs"]["hunger"] = 40000
	simulation.give_order(ME, {"kind": "eat"})
	simulation.advance_minutes(45)
	check_eq(_events(simulation, "supper").size(), 1, "once an evening")


func test_suppers_differ_from_day_to_day() -> void:
	var simulation: Simulation = _new()
	for week: int in 3:
		Skip.run(simulation, "week")
	var told: Array = _events(simulation, "supper").map(func(e: Dictionary) -> String: return e["line_id"])
	var different: Dictionary = {}
	for id: String in told:
		different[id] = true
	check(told.size() >= 4, "suppers happen while time passes: %d" % told.size())
	check_eq(different.size(), told.size(), "with nothing told twice")


func test_an_evening_round_the_radio() -> void:
	var simulation: Simulation = _new()
	simulation.give_order(ME, {"kind": "stop"})
	check(simulation.order_refusal(ME, {"kind": "gather"}).contains("evening"), "not in the morning")
	_until(simulation, 19 * 60)
	simulation.give_order(ME, {"kind": "go_home"})
	simulation.advance_minutes(5)
	var about: Array = FamilyLife.about(simulation)
	check(not about.is_empty(), "somebody is home")
	simulation.state.main_character()["needs"]["fun"] = 20000
	check_eq(simulation.give_order(ME, {"kind": "gather"}), "", "everyone is called in")
	simulation.advance_minutes(10)
	for id: String in about:
		check_eq([simulation.state.people[id]["action"]["kind"], simulation.state.people[id]["spot"]], ["together", simulation.state.main_character()["spot"]], "%s sits down too" % id)
	simulation.advance_minutes(40)
	check_eq(_events(simulation, "family_evening").size(), 1, "an evening together")
	check(simulation.state.main_character()["needs"]["fun"] > 40000, "and a good one")
	check(simulation.order_refusal(ME, {"kind": "gather"}).contains("tomorrow"), "one is enough")
	check(not Describe.event(simulation, _events(simulation, "family_evening")[0]).contains("{"), "told")


func test_someone_asks_for_something_now_and_then() -> void:
	var simulation: Simulation = _new()
	var asked: int = 0
	for day: int in 24:
		_until(simulation, 17 * 60 + 5)
		simulation.give_order(ME, {"kind": "go_home"})
		for minute: int in 240:
			simulation.tick()
			var choice: Dictionary = simulation.state.life["choice"]
			if choice.is_empty():
				continue
			if str(choice["happening_id"]).begins_with("req_"):
				asked += 1
				check_eq(simulation.state.people[choice["person_id"]]["at"], "inside", "by someone at home")
				check(not str(LifeWords.question(simulation)).contains("{member}"), "worded")
			simulation.give_order(ME, {"kind": "decide", "option": choice["options"][-1]})
	check(asked >= 3 and asked <= 9, "every few days: %d" % asked)


func test_every_request_works() -> void:
	var simulation: Simulation = _new()
	for record: Dictionary in simulation.world["life"]["requests"]:
		for option: Dictionary in record["options"]:
			simulation.state.life["choice"] = {"kind": "happening", "day": 0, "person_id": "mn_p_03", "other_id": "", "options": [option["id"]], "default": option["id"], "happening_id": record["id"]}
			check(not str(LifeWords.question(simulation)).contains("{member}"), "%s is worded" % record["id"])
			check_eq(simulation.give_order(ME, {"kind": "decide", "option": option["id"]}), "", option["id"])
			check(not Describe.event(simulation, simulation.state.event_log[-1]).contains("{"), "and told")


func test_someone_living_alone_is_left_in_peace() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var simulation: Simulation = Simulation.new_game(Family.apply(world, Families.all(world)["one person, no job"]), 4)
	Skip.run(simulation, "week")
	check(_events(simulation, "supper").is_empty() and simulation.state.family.is_empty(), "no family, no family evenings")
	check(simulation.order_refusal(simulation.state.main_character_id, {"kind": "gather"}).contains("alone"), "and said so")


func test_an_evening_is_saved_exactly() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var simulation: Simulation = Simulation.new_game(world, 1950)
	_until(simulation, 19 * 60)
	simulation.give_order(ME, {"kind": "go_home"})
	simulation.advance_minutes(5)
	simulation.give_order(ME, {"kind": "gather"})
	simulation.advance_minutes(20)
	var again: Simulation = SaveGame.restore(SaveGame.to_text(simulation), world)["simulation"]
	for each: Simulation in [simulation, again]:
		each.advance_minutes(1500)
	check(not simulation.state.family.is_empty(), "there was something to save")
	check_eq(again.state_hash(), simulation.state_hash(), "and it goes on the same")
