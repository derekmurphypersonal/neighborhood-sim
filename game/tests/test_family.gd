extends "res://tests/test_case.gd"
## The family the player creates (D-073, P-048).

const Family := preload("res://sim/family.gd")
const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const DataValidator := preload("res://sim/io/data_validator.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")

const SCENARIO: String = "maynard_street_spring_1950"


func _world() -> Dictionary:
	return WorldLoader.load_world(SCENARIO)


func _member(given_name: String, role: String, age: int, job_id: String = "", traits: Array = []) -> Dictionary:
	return {"given_name": given_name, "role": role, "sex": "male", "age": age, "job_id": job_id, "traits": traits,
		"look": {"skin": 5, "hair": 7, "hair_color": 6, "clothes": 9}}


func _alone() -> Dictionary:
	return {"family_name": " Quist ", "members": [_member("Abel", "self", 70, "job_none", ["warm"])]}


func test_the_default_family_is_sound() -> void:
	var world: Dictionary = _world()
	check_eq(world["errors"], [], "the scenario loads")
	var family: Dictionary = Family.default_family(world)
	check_eq(Family.problems(family, world), [] as Array[String], "the ready-made family has no problems")
	check_eq(family["family_name"], "Dellow", "the Dellows")
	check_eq(family["members"][0]["role"], "self", "the main character comes first")
	check_eq(family["members"].size(), 4, "four of them")
	var made: Dictionary = Family.apply(world, family)
	check_eq(Family.default_family(made), family, "applying it and reading it back gives the same family")


func test_the_family_lives_at_no_62_and_the_corlands_at_no_60() -> void:
	var simulation: Simulation = Simulation.new_game(_world(), 1)
	var home: String = simulation.state.households[simulation.state.player_household_id()]["home_id"]
	check_eq(simulation.area.buildings[home]["label"], "62 Maynard St.", "the player's home (D-072)")
	check(simulation.area.has_interior(home) and simulation.area.room_of_kind(home, "bedroom_spare") != "", "with a floor plan of its own")
	check_eq(simulation.state.households["mn_hh_04"]["home_id"], "bd_maynard_n05_dwelling", "the Corlands are next door")
	check_eq(simulation.state.main_character()["given_name"], "Helen", "the scenario names its main character")


func test_everyone_on_the_street_has_a_sex_and_a_look() -> void:
	for person: Dictionary in _world()["persons"]:
		check(Family.SEXES.has(person.get("sex")), "%s has a sex" % person["given_name"])
		for part: String in Family.LOOK_COUNTS:
			var value: Variant = person.get("look", {}).get(part)
			check(value is int and value >= 0 and value < Family.LOOK_COUNTS[part], "%s has %s" % [person["given_name"], part])


func test_applying_leaves_the_world_alone() -> void:
	var world: Dictionary = _world()
	var before: String = JSON.stringify([world["households"], world["persons"], world["scenario"]])
	var made: Dictionary = Family.apply(world, _alone())
	Simulation.new_game(made, 1).advance_minutes(60)
	check_eq(JSON.stringify([world["households"], world["persons"], world["scenario"]]), before, "the shared world is as it was")
	check_eq(made["errors"], [], "and the copy is fit to play")
	check_eq(made["persons"].size(), world["persons"].size() - 3, "one person in place of four")


func test_a_family_of_one_can_live() -> void:
	var simulation: Simulation = Simulation.new_game(Family.apply(_world(), _alone()), 1950)
	var state: RefCounted = simulation.state
	var household: Dictionary = state.households[state.player_household_id()]
	check_eq(household["name"], "Quist household", "the name, trimmed")
	check_eq(household["member_ids"], [state.main_character_id], "just the one")
	check(household["other_weekly_income_cents"] > household["weekly_rent_cents"], "with nobody earning there is a little money")
	simulation.advance_minutes(3 * 1440)
	check(state.main_character()["needs"]["hunger"] > 0, "and three days pass well enough")
	check(not SaveGame.contains_float(simulation.to_save()), "whole numbers only")


func test_ages_are_exact_and_no_birthday_is_near() -> void:
	var world: Dictionary = _world()
	var start: int = SimDate.to_day_index(1950, 4, 3)
	for age: int in range(0, 96):
		for index: int in 6:
			var born: int = Family._birth_day(start, age, index)
			var right: bool = SimDate.age_on(born, start) == age and born < start
			for day: int in range(start - 7, start + 8):
				right = right and not SimDate.is_birthday(born, day)
			if not right:
				check(false, "age %d in place %d is wrong" % [age, index])
	var family: Dictionary = Family.default_family(world)
	var simulation: Simulation = Simulation.new_game(Family.apply(world, family), 1)
	for index: int in family["members"].size():
		var person: Dictionary = simulation.state.people["mn_hh_01_m%d" % (index + 1)]
		check_eq(SimDate.age_on(person["birth_day"], start), family["members"][index]["age"], "%s is the age chosen" % person["given_name"])


func test_problems_are_named_plainly() -> void:
	var world: Dictionary = _world()
	check_eq(Family.problems({}, world).size(), 2, "nothing at all")
	var cases: Array = [
		["given_name", "", "empty"], ["given_name", "Abcdefghijklmnopqrstu", "too long"], ["sex", "", "man or woman"],
		["age", 17, "between 18 and 75"], ["age", 76, "between 18 and 75"], ["role", "child", "must be you"],
		["job_id", "job_school", "occupation"], ["job_id", "nonsense", "occupation"],
		["traits", ["warm", "prickly"], "do not go together"], ["traits", ["outgoing", "homebody"], "do not go together"],
		["traits", ["brave"], "not a trait"], ["traits", ["warm", "warm"], "different"], ["traits", ["warm", "outgoing", "homebody"], "at most 2"],
		["look", {"skin": 6, "hair": 0, "hair_color": 0, "clothes": 0}, "skin"], ["look", null, "look"],
	]
	for case: Array in cases:
		var family: Dictionary = _alone()
		family["members"][0][case[0]] = case[1]
		var found: Array[String] = Family.problems(family, world)
		check(found.any(func(line: String) -> bool: return line.contains(case[2])), "%s = %s is refused (%s)" % [case[0], case[1], found])
		check(not Family.apply(world, family)["errors"].is_empty(), "and cannot be applied")
	var family: Dictionary = _alone()
	family["members"].append_array([_member("Bo", "self", 30, "job_home"), _member("Cy", "child", 71, "job_none"), _member("Di", "parent", 60, "job_retired")])
	check_eq(Family.problems(family, world).size(), 3, "a second self, a child older than you, a parent younger")
	family = _alone()
	for index: int in 6:
		family["members"].append(_member("N%d" % index, "friend", 40, "job_home"))
	check(Family.problems(family, world).size() == 1, "seven is too many")


func test_numbers_from_a_json_reader_are_accepted() -> void:
	var world: Dictionary = _world()
	var family: Dictionary = JSON.parse_string(JSON.stringify(Family.default_family(world)))
	check_eq(Family.problems(family, world), [] as Array[String], "decimals that are whole are fine")
	check(not SaveGame.contains_float(Simulation.new_game(Family.apply(world, family), 1).to_save()), "and do not reach the state")


func test_occupations_by_age() -> void:
	var world: Dictionary = _world()
	check_eq(Family.job_choices(world, 2).size(), 1, "one thing at two")
	check_eq(Family.job_choices(world, 10)[0]["id"], "job_school", "school at ten")
	var ids: Array = Family.job_choices(world, 40).map(func(job: Dictionary) -> String: return job["id"])
	check(ids.has("job_home") and ids.has("job_none") and ids.has("job_factory") and not ids.has("job_retired"), "a grown-up's choices")
	check(Family.job_choices(world, 70).size() == ids.size() + 1, "and retirement as well at seventy")
	var family: Dictionary = _alone()
	family["members"].append(_member("Bea", "relative", 3))
	family["members"].append(_member("Cal", "relative", 12, "job_factory"))
	var persons: Array = Family.apply(world, family)["persons"]
	check_eq(persons[1]["schedule_id"], "sched_small_child", "a small child's day comes from age")
	check_eq(persons[2]["job_id"], "job_school", "and a pupil's, whatever was asked")


func test_a_created_family_is_saved_exactly() -> void:
	var world: Dictionary = _world()
	var simulation: Simulation = Simulation.new_game(Family.apply(world, _alone()), 77)
	simulation.advance_minutes(500)
	var restored: Dictionary = SaveGame.restore(SaveGame.to_text(simulation), world)
	check(restored["ok"], "the plain world is enough to load it: %s" % restored["error"])
	check_eq(restored["changed_data"], [] as Array[String], "no data is reported changed")
	var again: Simulation = restored["simulation"]
	check_eq(again.state_hash(), simulation.state_hash(), "the same state")
	simulation.advance_minutes(1500)
	again.advance_minutes(1500)
	check_eq(again.state_hash(), simulation.state_hash(), "and the same a day later")


func test_a_save_from_before_the_main_character_still_loads() -> void:
	var world: Dictionary = WorldLoader.load_world("fixture_street_spring_1950")
	var simulation: Simulation = Simulation.new_game(world, 5)
	simulation.advance_minutes(700)
	var saved: Dictionary = JSON.parse_string(SaveGame.to_text(simulation))
	var state: Dictionary = saved["simulation"]["state"]
	state.erase("main_character_id")
	state.erase("day_off")
	for person_id: String in state["people"]:
		for field: String in ["sex", "look", "role", "job_id"]:
			state["people"][person_id].erase(field)
		(state["people"][person_id]["action"] as Dictionary).erase("approach")
	var restored: Dictionary = SaveGame.restore(JSON.stringify(saved), world)
	check(restored["ok"], "it loads")
	check_eq(restored["simulation"].state.main_character_id, "", "with no main character")
	restored["simulation"].advance_minutes(600)
	simulation.advance_minutes(600)
	check_eq(restored["simulation"].state_hash(), simulation.state_hash(), "and goes on as it would have")


func test_jobs_are_validated() -> void:
	var register: Dictionary = {"all": {}, "tertiary": {}, "findings": {}}
	var job: Dictionary = {"id": "j", "type": "job", "name": "Work", "note": "Work.", "schedule_id": "s", "daily_wage_cents": 5.0,
		"min_age": 0, "max_age": 120, "choice": true, "provenance": {"status": "fictional"}}
	check_eq(DataValidator.validate_document({"layer": "fiction", "records": [job]}, "fiction", "t", register), [] as Array[String], "a sound job")
	for change: Array in [["name", ""], ["daily_wage_cents", 5.5], ["daily_wage_cents", -1], ["min_age", 3], ["choice", null], ["schedule_id", null]]:
		var bad: Dictionary = job.duplicate(true)
		bad[change[0]] = change[1]
		check(DataValidator.validate_document({"layer": "fiction", "records": [bad]}, "fiction", "t", register).size() >= 1, "%s = %s is reported" % change)
