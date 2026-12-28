extends "res://tests/test_case.gd"
## Gatherings on the street, and the game's own winter weather (P-068).

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Skip := preload("res://sim/systems/skip.gd")
const StreetEvents := preload("res://sim/systems/street_events.gd")
const Weather := preload("res://sim/systems/weather.gd")
const Story := preload("res://sim/reports/story.gd")
const Choices := preload("res://view/action_choices.gd")
const Describe := preload("res://view/describe.gd")

const SCENARIO: String = "maynard_street_spring_1950"
const ME: String = "mn_p_02"


func _on(month: int, day: int, world: Dictionary = {}) -> Simulation:
	return Simulation.new_game(WorldLoader.load_world(SCENARIO) if world.is_empty() else world, 1950, SimDate.to_day_index(1950, month, day), 0)


func test_each_comes_once_a_year() -> void:
	var simulation: Simulation = _on(4, 3)
	var found: Dictionary = {}
	for day: int in 365:
		var one: Dictionary = StreetEvents.on_day(simulation, SimDate.to_day_index(1950, 4, 3) + day)
		if not one.is_empty():
			found[one["id"]] = int(found.get(one["id"], 0)) + 1
	check_eq(found.size(), simulation.world["life"]["street_events"].size(), "all of them: %s" % found)
	check(found.values().all(func(n: int) -> bool: return n == 1), "once each")
	check_eq(StreetEvents.on_day(simulation, SimDate.to_day_index(1950, 7, 15)).get("id", ""), "street_cookout", "the third Saturday of July")


func test_neighbors_come_out_and_go_home_again() -> void:
	var simulation: Simulation = _on(7, 15)
	simulation.advance_minutes(960 + 45)
	var there: Callable = func() -> int:
		return simulation.state.sorted_person_ids().filter(func(id: String) -> bool:
			return StreetEvents.is_there(simulation.state.people[id])).size()
	check(there.call() >= 15, "a good crowd: %d" % there.call())
	simulation.advance_minutes(1140 - simulation.clock.minute_of_day + 40)
	check_eq(there.call(), 0, "and then it is over")


func test_you_can_join_in() -> void:
	var simulation: Simulation = _on(7, 15)
	simulation.advance_minutes(600)
	check(simulation.order_refusal(ME, {"kind": "join"}).contains("begins"), "not before it begins")
	simulation.advance_minutes(400)
	simulation.state.main_character()["needs"]["company"] = 20000
	check_eq(simulation.give_order(ME, {"kind": "join"}), "", "along you go")
	simulation.advance_minutes(25)
	var joined: Array = simulation.state.event_log.filter(func(e: Dictionary) -> bool: return e["type"] == "joined_in")
	check_eq(joined.size(), 1, "and you are there")
	check(simulation.state.main_character()["needs"]["company"] > 55000, "in company")
	check(Describe.event(simulation, joined[0]).contains("cookout"), "told")
	var menu: Dictionary = Choices.menu_for(simulation, "building", simulation.state.street["home_id"])
	check(menu["choices"].any(func(c: Dictionary) -> bool: return c["id"] == "join"), "the house offers it")


func test_the_card_and_the_skip_know_of_it() -> void:
	var simulation: Simulation = _on(7, 1)
	simulation.state.log_event(simulation.clock.day_index, 0, "time_passed", 1, {"person_id": ME, "days": 7})
	for skip: int in 12:
		Skip.run(simulation, "event")
		if not simulation.state.life["choice"].is_empty():
			simulation.give_order(ME, {"kind": "decide", "option": simulation.state.life["choice"]["options"][-1]})
		if not simulation.state.street.is_empty():
			break
	check_eq(simulation.clock.day_index, SimDate.to_day_index(1950, 7, 15), "the next event stops on the day")
	var card: Dictionary = Story.current(simulation.state, simulation.world, simulation.clock)
	check(card["steps"].any(func(s: Dictionary) -> bool: return s["id"] == "join_in" and s["title"] == "Go along to the cookout" and not str(s["how"]).contains("{")), "and the card says so")


func test_the_weather_is_the_games_own() -> void:
	var simulation: Simulation = _on(4, 3)
	var lying: int = 0
	for day: int in 365:
		var at: int = SimDate.to_day_index(1950, 4, 3) + day
		var month: int = SimDate.from_day_index(at)["month"]
		if month >= 4 and month <= 11:
			check(not Weather.snow_lies(simulation, at) and not Weather.snows(simulation, at), "no snow out of season")
		lying += int(Weather.snow_lies(simulation, at))
		check(not Weather.snows(simulation, at) or Weather.snow_lies(simulation, at), "what falls lies")
	check(lying > 15 and lying < 80, "some of the winter: %d days" % lying)


func test_a_gathering_is_saved_exactly() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var simulation: Simulation = _on(7, 15, world)
	simulation.advance_minutes(1000)
	simulation.give_order(ME, {"kind": "join"})
	simulation.advance_minutes(10)
	var again: Simulation = SaveGame.restore(SaveGame.to_text(simulation), world)["simulation"]
	for each: Simulation in [simulation, again]:
		each.advance_minutes(900)
	check_eq(again.state_hash(), simulation.state_hash(), "in the middle of it")
