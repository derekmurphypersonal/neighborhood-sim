extends "res://tests/test_case.gd"
## Saving up for something for the house (P-067).

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const Skip := preload("res://sim/systems/skip.gd")
const HouseholdThings := preload("res://sim/systems/household_things.gd")
const LifeWords := preload("res://view/life_words.gd")
const Describe := preload("res://view/describe.gd")

const SCENARIO: String = "maynard_street_spring_1950"
const ME: String = "mn_p_02"


func _new() -> Simulation:
	return Simulation.new_game(WorldLoader.load_world(SCENARIO), 1950)


func _money(simulation: Simulation) -> int:
	return simulation.state.households["mn_hh_01"]["funds_cents"]


func test_choosing_and_putting_by() -> void:
	var simulation: Simulation = _new()
	check(simulation.order_refusal(ME, {"kind": "put_by", "cents": 500}).contains("Choose"), "for what?")
	check_eq(simulation.give_order(ME, {"kind": "save_for", "thing_id": "thing_rug"}), "", "a rug")
	var before: int = _money(simulation)
	check_eq(simulation.give_order(ME, {"kind": "put_by", "cents": 500}), "", "five dollars")
	check_eq([before - _money(simulation), HouseholdThings.saved(simulation.state)], [500, 500], "moved, not lost")
	check(simulation.order_refusal(ME, {"kind": "put_by", "cents": 99999}).contains("isn't"), "no more than there is")
	check_eq(simulation.give_order(ME, {"kind": "take_back"}), "", "and back again")
	check_eq([_money(simulation), HouseholdThings.saved(simulation.state)], [before, 0], "all of it")
	check(simulation.order_refusal(ME, {"kind": "buy", "thing_id": "thing_television"}).contains("enough"), "a television is out of reach")


func test_paydays_fill_the_jar_and_then_the_game_asks() -> void:
	var simulation: Simulation = _new()
	simulation.give_order(ME, {"kind": "save_for", "thing_id": "thing_phonograph"})
	for week: int in 20:
		Skip.run(simulation, "week")
		check(_money(simulation) >= 0, "never into debt")
		if simulation.state.life["choice"].get("kind", "") == "thing":
			break
	var asked: Dictionary = LifeWords.question(simulation)
	check(str(asked.get("text", "")).contains("phonograph"), "enough, and asked")
	check_eq(simulation.give_order(ME, {"kind": "decide", "option": "buy"}), "", "bought")
	check(HouseholdThings.owns(simulation.state, "thing_phonograph"), "and in the house")
	check_eq([HouseholdThings.goal(simulation.state), HouseholdThings.saved(simulation.state)], ["", 0], "with the jar empty")
	check(Describe.event(simulation, simulation.state.event_log.filter(func(e: Dictionary) -> bool: return e["type"] == "bought_thing")[0]).contains("phonograph"), "told")
	check(simulation.order_refusal(ME, {"kind": "save_for", "thing_id": "thing_phonograph"}).contains("already"), "one is enough")


func test_things_make_home_better() -> void:
	var gained: Array[int] = []
	for owned: bool in [false, true]:
		var simulation: Simulation = _new()
		if owned:
			simulation.state.households["mn_hh_01"]["funds_cents"] = 60000
			for id: String in ["thing_television", "thing_washer", "thing_garden"]:
				check_eq(simulation.give_order(ME, {"kind": "buy", "thing_id": id}), "", "bought outright")
		simulation.state.main_character()["needs"]["fun"] = 10000
		simulation.give_order(ME, {"kind": "pastime"})
		var rest: int = simulation.state.main_character()["needs"]["rest"]
		simulation.advance_minutes(20)
		gained.append(int(simulation.state.main_character()["needs"]["fun"]))
		gained.append(rest - int(simulation.state.main_character()["needs"]["rest"]))
	check(gained[2] > gained[0], "more fun")
	check(gained[3] < gained[1], "less tiring")
	check_eq(HouseholdThings.percent(_new(), _new().state.people["mn_p_10"], "home_fun_percent"), 0, "for nobody else")


func test_a_flower_bed_feeds_you_in_summer() -> void:
	var simulation: Simulation = _new()
	simulation.give_order(ME, {"kind": "buy", "thing_id": "thing_garden"})
	simulation.clock.day_index += 90  # early July
	while simulation.clock.weekday() != 1:
		simulation.clock.day_index += 1
	var before: int = simulation.state.households["mn_hh_01"]["pantry_meals"]
	HouseholdThings.on_day_start(simulation)
	check_eq(simulation.state.households["mn_hh_01"]["pantry_meals"], before + 3, "three meals a week")


func test_saving_up_is_saved() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var simulation: Simulation = Simulation.new_game(world, 1950)
	simulation.give_order(ME, {"kind": "save_for", "thing_id": "thing_sofa"})
	simulation.give_order(ME, {"kind": "put_by", "cents": 500})
	simulation.advance_minutes(700)
	var again: Simulation = SaveGame.restore(SaveGame.to_text(simulation), world)["simulation"]
	for each: Simulation in [simulation, again]:
		each.advance_minutes(7000)
	check_eq(again.state_hash(), simulation.state_hash(), "exactly, over a payday")
