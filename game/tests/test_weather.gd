extends "res://tests/test_case.gd"
## The game's own weather (P-070): rain, snow that builds up and melts, and
## what people do about it.

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Weather := preload("res://sim/systems/weather.gd")
const StreetEvents := preload("res://sim/systems/street_events.gd")
const Describe := preload("res://view/describe.gd")
const TitleScreen := preload("res://view/title_screen.gd")

const SCENARIO: String = "maynard_street_spring_1950"

var _world: Dictionary = WorldLoader.load_world(SCENARIO)


func _at(day: int, minute: int = 0, seed_value: int = 1950) -> Simulation:
	var simulation: Simulation = Simulation.new_game(_world, seed_value, day, 0)
	if minute > 0:
		simulation.advance_minutes(minute)
	return simulation


## The first day from a date on whose weather suits, and that weather.
func _find(from: int, suits: Callable) -> int:
	var simulation: Simulation = _at(from)
	for day: int in range(from, from + 365):
		if suits.call(Weather.day(simulation, day)):
			return day
	return -1


func test_a_year_has_wet_and_dry_days() -> void:
	var start: int = SimDate.to_day_index(1950, 4, 3)
	var firsts: Dictionary = {}
	for seed_value: int in [1950, 7, 99, 12345]:
		var simulation: Simulation = _at(start, 0, seed_value)
		var rain: int = 0
		var snow: int = 0
		for day: int in range(start, start + 365):
			var plan: Dictionary = Weather.day(simulation, day)
			rain += int(plan["falls"] == "rain")
			snow += int(plan["falls"] == "snow")
			if plan["falls"] != "":
				check(int(plan["from"]) >= 0 and int(plan["from"]) < int(plan["until"]) and int(plan["until"]) <= 1440 and int(plan["strength"]) in [1, 2, 3], "whole and within the day")
			if Weather.is_first_snow(simulation, day):
				firsts[day] = true
				check(Weather.snowed_in_the_night(simulation, day), "the first snow comes in the night")
		check(rain > 50 and rain < 120, "rain now and then: %d days" % rain)
		check(snow > 8 and snow < 40, "snow in winter: %d days" % snow)
	check(firsts.size() > 1, "not always the same first snow")


func test_snow_builds_up_and_melts() -> void:
	var simulation: Simulation = _at(SimDate.to_day_index(1950, 12, 1))
	var before: int = 0
	var deepest: int = 0
	for hour: int in 24 * 130:
		var now: int = Weather.depth(simulation)
		if Weather.snow_now(simulation) == 0 and Weather.day(simulation, simulation.clock.day_index)["falls"] != "snow":
			check(now <= before, "no snow from a dry sky")
		deepest = maxi(deepest, now)
		before = now
		simulation.clock.minute_of_day += 60
		if simulation.clock.minute_of_day >= 1440:
			simulation.clock.minute_of_day = 0
			simulation.clock.day_index += 1
	check(deepest >= 40 and deepest <= int(simulation.tuning["snow_deepest_tenths"]), "inches deep at the deepest: %d tenths" % deepest)
	check_eq(before, 0, "all gone in April")
	# It grows while it falls, and midnight makes no step in it.
	var day: int = _find(SimDate.to_day_index(1950, 12, 1), func(p: Dictionary) -> bool: return p["falls"] == "snow" and int(p["tenths"]) >= 20 and int(p["until"]) < 1300)
	simulation = _at(day)
	var plan: Dictionary = Weather.day(simulation, day)
	simulation.clock.minute_of_day = plan["from"]
	var bare: int = Weather.depth(simulation)
	simulation.clock.minute_of_day = plan["until"]
	check(Weather.depth(simulation) > bare + 10, "deeper after it than before")
	simulation.clock.minute_of_day = 1439
	var late: int = Weather.depth(simulation)
	simulation.clock.day_index += 1
	simulation.clock.minute_of_day = 0
	check(absi(Weather.depth(simulation) - late) <= 1, "midnight is like any minute")


func test_the_ground_gets_wet_and_dries() -> void:
	var day: int = _find(SimDate.to_day_index(1950, 5, 1), func(p: Dictionary) -> bool: return p["falls"] == "rain" and int(p["from"]) > 300 and int(p["until"]) < 1200)
	var simulation: Simulation = _at(day)
	var plan: Dictionary = Weather.day(simulation, day)
	for point: Array in [[int(plan["from"]) - 1, 0, 0], [int(plan["from"]) + 25, 100, 100], [int(plan["until"]) + 90, 40, 60], [int(plan["until"]) + 185, 0, 0]]:
		simulation.clock.minute_of_day = point[0]
		check(Weather.wetness(simulation) >= int(point[1]) and Weather.wetness(simulation) <= int(point[2]), "at %d: %d" % [point[0], Weather.wetness(simulation)])
	simulation.clock.minute_of_day = plan["from"]
	check(Describe.weather(simulation).to_lower().contains("rain"), "and the clock card says so: " + Describe.weather(simulation))


func test_people_come_in_from_the_rain() -> void:
	var day: int = _find(SimDate.to_day_index(1950, 6, 1), func(p: Dictionary) -> bool: return p["falls"] == "rain" and int(p["from"]) > 660 and int(p["from"]) < 1080 and int(p["until"]) - int(p["from"]) > 40)
	var simulation: Simulation = _at(day)
	var plan: Dictionary = Weather.day(simulation, day)
	var out: Callable = func() -> int:
		return simulation.state.people.values().filter(func(p: Dictionary) -> bool:
			return p["id"] != simulation.state.main_character_id and (p["action"].get("kind", "") in ["sit_out", "play", "play_together", "visit"])).size()
	var most: int = 0
	while simulation.clock.minute_of_day < int(plan["from"]):
		simulation.tick()
		most = maxi(most, out.call())
	check(most >= 3, "people out while it is dry: %d" % most)
	simulation.advance_minutes(30)
	check_eq(out.call(), 0, "and in when it rains")
	check(simulation.state.people.values().any(func(p: Dictionary) -> bool: return p["at"] == "inside"), "at home")


func test_the_real_and_the_invented_keep_apart() -> void:
	var simulation: Simulation = _at(SimDate.to_day_index(1950, 4, 3))
	for event: Dictionary in _world["timeline"]:
		if event["date_precision"] == "exact" and event["effects"].any(func(e: Dictionary) -> bool: return e["kind"] != "day_off"):
			check_eq(Weather.day(simulation, event["day"])["falls"], "", "nothing invented falls on the day of %s" % event["id"])
	for day: int in 365:
		var at: int = simulation.clock.day_index + day
		var one: Dictionary = StreetEvents.on_day(simulation, at)
		if not one.is_empty():
			check(not Weather.rains(simulation, at), "%s is dry" % one["id"])
	var fixture: Simulation = Simulation.new_game(WorldLoader.load_world("fixture_street_spring_1950"), 1950)
	for day: int in 300:
		check_eq(Weather.day(fixture, fixture.clock.day_index + day)["falls"], "", "none on Fixture Street")
	check_eq(Describe.weather(fixture), "", "nor any word of it")


func test_weather_is_worked_out_not_saved() -> void:
	var day: int = _find(SimDate.to_day_index(1950, 12, 10), func(p: Dictionary) -> bool: return p["falls"] == "snow" and int(p["from"]) < 800 and int(p["until"]) > 500)
	var simulation: Simulation = _at(day, 650)
	var again: Simulation = SaveGame.restore(SaveGame.to_text(simulation), _world)["simulation"]
	check_eq(Weather.depth(again), Weather.depth(simulation), "as deep after loading")
	for each: Simulation in [simulation, again]:
		each.advance_minutes(1500)
	check_eq(again.state_hash(), simulation.state_hash(), "and all goes on the same")


## The title picture (D-116): a post beside a gap used to come and go as the
## view swayed, because which posts are left out hung on how a sum rounded.
func test_title_fence_posts_do_not_flicker() -> void:
	var gap: float = 3.0 * TitleScreen.FENCE_STEP
	for frame: int in 60 * 60:
		var time: float = float(frame) / 60.0
		var posts: Array[float] = TitleScreen.fence_posts((sin(time * 0.07) * 10.0 + sin(time * 0.031 + 1.3) * 4.0) * TitleScreen.KERB_PARALLAX)
		var steady: bool = posts[0] <= gap + TitleScreen.FENCE_STEP and posts[-1] >= 1280.0 - gap - TitleScreen.FENCE_STEP
		for index: int in range(1, posts.size()):
			var step: float = posts[index] - posts[index - 1]
			steady = steady and (absf(step - TitleScreen.FENCE_STEP) < 0.01 or absf(step - gap - TitleScreen.FENCE_STEP) < 0.01)
		if not steady:
			check(false, "the fence changes at %.2f s" % time)
			return
	check(true, "the same fence for a minute")
