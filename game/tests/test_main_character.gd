extends "res://tests/test_case.gd"
## The one person the player plays (D-071, P-049 to P-051). Uses the
## Maynard St. scenario, whose player household has a main character, and the
## fixture with a family of its own.

const Family := preload("res://sim/family.gd")
const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const MainCharacter := preload("res://sim/systems/main_character.gd")
const Story := preload("res://sim/reports/story.gd")
const Records := preload("res://sim/state/records.gd")
const Footpaths := preload("res://sim/world/footpaths.gd")
const Social := preload("res://sim/systems/social.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")

const SCENARIO: String = "maynard_street_spring_1950"
const FIXTURE: String = "fixture_street_spring_1950"
const ME: String = "mn_p_02"      # Helen Dellow, mornings at an office
const HUSBAND: String = "mn_p_01"
const DAUGHTER: String = "mn_p_03"
const DAY: int = 1440


func _new(seed_value: int = 1950) -> Simulation:
	return Simulation.new_game(WorldLoader.load_world(SCENARIO), seed_value)


func _me(simulation: Simulation) -> Dictionary:
	return simulation.state.main_character()


func _events(simulation: Simulation, type: String) -> Array:
	return simulation.state.event_log.filter(func(event: Dictionary) -> bool: return event["type"] == type)


func _did(simulation: Simulation, what: String) -> int:
	return _events(simulation, "main_did").filter(func(event: Dictionary) -> bool: return event["what"] == what).size()


func _until(simulation: Simulation, condition: Callable, limit: int = 600) -> bool:
	for minute: int in limit:
		if condition.call():
			return true
		simulation.tick()
	return condition.call()


func _run_to(simulation: Simulation, day: int, minute: int) -> void:
	var target: int = (SimDate.to_day_index(1950, 4, 3) + day) * DAY + minute
	while simulation.clock.abs_minute() < target:
		simulation.tick()


func _doing(person: Dictionary) -> String:
	return person["action"]["kind"] if not person["action"].is_empty() and person["action"]["started"] else ""


# --- Who takes orders ----------------------------------------------------------

func test_only_the_main_character_takes_orders() -> void:
	var simulation: Simulation = _new()
	check_eq(simulation.state.main_character_id, ME, "Helen is the main character")
	check_eq(simulation.give_order(ME, {"kind": "go_home"}), "", "she takes an order")
	check(simulation.give_order(HUSBAND, {"kind": "go_home"}).contains("ask them"), "her husband is asked, not ordered")
	check(simulation.give_order("mn_p_05", {"kind": "go_home"}) != "", "a neighbor is neither")
	check(simulation.give_order(ME, {"kind": "dance"}) != "", "unknown orders are refused")
	check_eq(simulation.input_log.size(), 1, "only the accepted order is recorded")


func test_without_a_main_character_everything_is_as_it_was() -> void:
	var simulation: Simulation = Simulation.new_game(WorldLoader.load_world(FIXTURE), 1950)
	check_eq(simulation.state.main_character_id, "", "the fixture has none")
	check(simulation.order_refusal("fx_p_01", {"kind": "walk_to", "x": 0, "y": 0}) != "", "the new orders are not offered")
	check_eq(simulation.give_order("fx_p_02", {"kind": "go_home"}), "", "any of the household takes orders")
	check_eq(simulation.work_today(), {}, "and nobody is asked about work")
	simulation.advance_minutes(DAY)
	check_eq(_events(simulation, "main_did").size() + _events(simulation, "moved_in").size(), 0, "nothing is logged about anyone")


# --- Acting at once ---------------------------------------------------------------

## An older save, or Fixture Street, is given a main character by the screen.
func test_a_game_without_a_main_character_can_be_given_one() -> void:
	var simulation: Simulation = Simulation.new_game(WorldLoader.load_world(FIXTURE), 1950)
	simulation.advance_minutes(600)
	var members: Array = simulation.state.households[simulation.state.player_household_id()]["member_ids"]
	for member_id: String in members:
		simulation.give_order(member_id, {"kind": "go_home"})
	var chosen: String = MainCharacter.adopt(simulation)
	check_eq(simulation.state.main_character_id, chosen, "the choice is part of the game")
	check(members.has(chosen), "one of the player's own household")
	check(SimDate.age_on(simulation.state.people[chosen]["birth_day"], simulation.clock.day_index) >= 18, "an adult")
	for member_id: String in members.slice(0, members.find(chosen)):
		check(SimDate.age_on(simulation.state.people[member_id]["birth_day"], simulation.clock.day_index) < 18, "the first adult")
	check((simulation.state.people[chosen]["orders"] as Array).is_empty(), "with no old orders waiting")
	check_eq(simulation.give_order(chosen, {"kind": "stop"}), "", "who takes orders like any main character")
	check(not (Story.current(simulation.state, simulation.world, simulation.clock)["steps"] as Array).is_empty(), "and has a story to follow")
	var before: String = simulation.state_hash()
	check_eq(MainCharacter.adopt(simulation), chosen, "asked again, the answer is the same")
	check_eq(simulation.state_hash(), before, "and nothing changes")
	var restored: Dictionary = SaveGame.restore(SaveGame.to_text(simulation), WorldLoader.load_world(FIXTURE))
	check(restored["ok"], "it can be saved and loaded")
	simulation.advance_minutes(1500)
	restored["simulation"].advance_minutes(1500)
	check_eq(restored["simulation"].state_hash(), simulation.state_hash(), "and goes on exactly the same")


func test_breakfast_is_the_first_thing() -> void:
	var simulation: Simulation = _new()
	check_eq(simulation.order_refusal(ME, {"kind": "eat"}), "", "she is hungry after moving")
	simulation.give_order(ME, {"kind": "eat"})
	check_eq(_me(simulation)["action"]["kind"], "eat", "the order takes hold before the clock moves")
	simulation.tick()
	check_eq(_doing(_me(simulation)), "eat", "and she is at the table within a minute")
	check_eq(_me(simulation)["spot"], "kitchen", "in the kitchen")
	check_eq(_did(simulation, "eat"), 1, "which is logged as she sits down")
	simulation.advance_minutes(35)
	check(int(_me(simulation)["needs"]["hunger"]) > 90000, "she has had enough")
	check(simulation.order_refusal(ME, {"kind": "eat"}).contains("not hungry"), "and says so if told to eat again")


func test_an_order_replaces_the_one_before() -> void:
	var simulation: Simulation = _new()
	simulation.give_order(ME, {"kind": "shop"})
	simulation.give_order(ME, {"kind": "pastime"})
	simulation.tick()
	check_eq(_doing(_me(simulation)), "pastime", "the later order is the one carried out")
	check(_me(simulation)["orders"].is_empty(), "nothing waits in a queue")
	simulation.give_order(ME, {"kind": "stop"})
	simulation.tick()
	check_eq(_doing(_me(simulation)), "wait", "told to stop, she stands where she is")


func test_an_order_ends_a_conversation_and_settles_it() -> void:
	var simulation: Simulation = _new()
	_run_to(simulation, 0, 600)
	var other: String = _reachable(simulation)
	check_eq(simulation.give_order(ME, {"kind": "talk_to", "other_id": other, "approach": "chat"}), "", "she sets off to talk")
	check(_until(simulation, func() -> bool: return _doing(_me(simulation)) == "talk", 60), "and does")
	simulation.advance_minutes(3)
	simulation.give_order(ME, {"kind": "go_home"})
	var talks: Array = _events(simulation, "conversation").filter(func(e: Dictionary) -> bool: return e["a"] == ME or e["b"] == ME)
	check_eq(talks.size(), 1, "the talk is over at once and counted")
	check(talks[0]["minutes"] >= 2 and talks[0]["minutes"] <= 5, "for the time it had (%d)" % talks[0]["minutes"])
	check(simulation.state.people[other]["action"].get("kind", "") != "talk", "the other is free too")
	simulation.advance_minutes(10)
	check_eq(_me(simulation)["place_id"], "bd_maynard_n04_dwelling", "and she is home")
	check(simulation.order_refusal(ME, {"kind": "talk_to", "other_id": other}).contains("only just talked"), "she leaves them be for a little")


## Someone out or at home whom Helen can call on.
func _reachable(simulation: Simulation) -> String:
	for person_id: String in simulation.state.sorted_person_ids():
		var person: Dictionary = simulation.state.people[person_id]
		if person["household_id"] != "mn_hh_01" and simulation.order_refusal(ME, {"kind": "talk_to", "other_id": person_id}) == "" \
				and not Social.TOGETHER.has(person["action"].get("kind", "")):
			return person_id
	return ""


# --- Walking anywhere ----------------------------------------------------------------

func test_walks_end_where_a_person_can_stand() -> void:
	var simulation: Simulation = _new()
	var area: RefCounted = simulation.area
	var points: Array = [[2400, 0], [2347, -535], [-100000, 0], [100000, 100000], [240, -1500], [-520, -1970], [0, -2136]]
	for building_id: String in area.sorted_building_ids():
		var corner: Array = area.buildings[building_id]["footprint"][0]
		var opposite: Array = area.buildings[building_id]["footprint"][2]
		points.append([(corner[0] + opposite[0]) / 2, (corner[1] + opposite[1]) / 2])
	for point: Array in points:
		var clear: Array = Footpaths.clear_point(area, point[0], point[1])
		check(clear[0] is int and clear[1] is int, "whole inches")
		check(not _in_a_building(area, Vector2(clear[0], clear[1])), "%s becomes %s, outside every building" % [point, clear])
		check(Footpaths.clamp_to_area(area, Vector2(clear[0], clear[1])).distance_to(Vector2(clear[0], clear[1])) < 2.0, "and inside the area")
	check_eq(Footpaths.clear_point(area, 2400, 0), [2400, 0], "a clear point is left alone")


func _in_a_building(area: RefCounted, at: Vector2, shrink: float = 0.0) -> bool:
	for building_id: String in area.sorted_building_ids():
		if Footpaths._around(area.buildings[building_id]["footprint"]).grow(-shrink).has_point(at):
			return true
	return false


func test_turning_partway_through_a_minute() -> void:
	var simulation: Simulation = _new()
	var me: Dictionary = _me(simulation)
	var store: String = simulation.area.institutions.keys()[0]
	simulation.give_order(ME, {"kind": "go_to", "place_id": store})
	simulation.advance_minutes(1)
	var trail: Array = simulation.trails[ME]
	var half: Array = MainCharacter.point_along(trail, 50)
	check(half != [me["x"], me["y"]], "the minute's walk has a middle")
	simulation.give_order(ME, {"kind": "stop", "walked_percent": 50})
	check_eq([me["x"], me["y"]], half, "she stops where she was seen to be")
	check(not simulation.trails.has(ME), "and that walk is over")
	simulation.give_order(ME, {"kind": "stop", "walked_percent": 10})
	check_eq([me["x"], me["y"]], half, "nothing more to turn back on")
	check(not SaveGame.contains_float(simulation.to_save()), "whole numbers only")


func test_paths_go_round_houses() -> void:
	var simulation: Simulation = _new()
	var area: RefCounted = simulation.area
	var home: String = "bd_maynard_n04_dwelling"
	var yard: Array = Footpaths.clear_point(area, 2347, -900)  # behind No. 62
	var walks: Array = [
		["", home, [], yard], [home, "", yard, []], ["", "", Footpaths.clear_point(area, 5600, 900), yard],
		[home, "bd_oliver_178_store", [], []], ["", "", [-600, 900], yard], ["", "", yard, [100, -2100]],
	]
	for walk: Array in walks:
		var path: Array = Footpaths.route(area, walk[0], walk[1], walk[2], walk[3])
		var at: Vector2 = Footpaths._point(area.door_of(home) if walk[0] != "" else walk[3])
		var through: bool = false
		for step: Array in path:
			var next: Vector2 = Vector2(step[0], step[1])
			for part: int in 101:
				through = through or _in_a_building(area, at.lerp(next, float(part) / 100.0), 3.0)
			at = next
		check(not through, "no wall is walked through on %s: %s" % [walk, path])
	simulation.give_order(ME, {"kind": "walk_to", "x": yard[0], "y": yard[1]})
	check(_until(simulation, func() -> bool: return [_me(simulation)["x"], _me(simulation)["y"]] == yard, 10), "she gets to her own back yard")
	check_eq(_did(simulation, "go_out"), 1, "going out is logged")


func test_walking_stays_exact_and_inside() -> void:
	var simulation: Simulation = _new()
	simulation.give_order(ME, {"kind": "walk_to", "x": 2347.0, "y": -535.0})  # on her own house
	simulation.advance_minutes(5)
	check_eq(_me(simulation)["at"], Records.AT_OUTSIDE, "outdoors")
	check(not SaveGame.contains_float(simulation.to_save()), "whole numbers, whatever the view sent")
	check(not _in_a_building(simulation.area, Vector2(_me(simulation)["x"], _me(simulation)["y"])), "beside the house, not in it")


# --- Left alone ---------------------------------------------------------------------

func test_left_alone_she_stays_put_and_sees_to_what_presses() -> void:
	var simulation: Simulation = _new()
	simulation.give_order(ME, {"kind": "walk_to", "x": 3000, "y": 100})
	simulation.advance_minutes(5)
	var spot: Array = [_me(simulation)["x"], _me(simulation)["y"]]
	var strayed: bool = false
	while int(_me(simulation)["needs"]["hunger"]) > 41000:
		simulation.tick()
		strayed = strayed or [_me(simulation)["x"], _me(simulation)["y"]] != spot
	check(not strayed, "she stays where she was put")
	check(_until(simulation, func() -> bool: return _doing(_me(simulation)) == "eat", 60), "and goes home to eat when hungry")
	_run_to(simulation, 1, 120)
	check_eq(_doing(_me(simulation)), "sleep", "and to bed at bedtime")
	var kinds: Dictionary = {}
	while simulation.clock.day_index < SimDate.to_day_index(1950, 4, 10):
		simulation.tick()
		kinds[_me(simulation)["action"].get("kind", "")] = true
	for kind: String in ["visit", "sit_out", "shop", "call_on", "pastime"]:
		check(not kinds.has(kind), "in a week she never chose to %s" % kind)


func test_an_unattended_week_is_a_sensible_one() -> void:
	var simulation: Simulation = _new()
	var lowest: int = Records.NEED_MAX
	for minute: int in 7 * DAY:
		simulation.tick()
		lowest = mini(lowest, _me(simulation)["needs"]["hunger"])
	check(lowest > 10000, "she never starves (%d)" % lowest)
	check_eq(_did(simulation, "work"), 4, "she goes to work Tuesday to Friday")
	check_eq(_events(simulation, "missed_work").filter(func(e: Dictionary) -> bool: return e["person_id"] == ME).size(), 0, "and misses no work, moving day included")
	check(not SaveGame.contains_float(simulation.to_save()), "whole numbers only")


# --- Work ---------------------------------------------------------------------------

func test_work_is_a_choice() -> void:
	var simulation: Simulation = _new()
	check(simulation.work_today()["day_off"] and simulation.work_today()["reason"] == "moving_in", "the first day is for moving in")
	_run_to(simulation, 1, 480)
	var work: Dictionary = simulation.work_today()
	check_eq([work["leave"], work["minutes_until"], work["day_off"]], [510, 30, false], "on Tuesday she leaves in half an hour")
	check_eq(simulation.give_order(ME, {"kind": "take_day_off"}), "", "she can stay at home instead")
	check(simulation.order_refusal(ME, {"kind": "take_day_off"}) != "", "once is enough")
	_run_to(simulation, 1, 700)
	check(_me(simulation)["at"] != Records.AT_OFFMAP, "and does")
	_run_to(simulation, 2, 5)
	var missed: Array = _events(simulation, "missed_work").filter(func(e: Dictionary) -> bool: return e["person_id"] == ME)
	check(missed.size() == 1 and missed[0]["lost_cents"] == 550, "which costs the day's pay")
	check(simulation.order_refusal(ME, {"kind": "go_to_work"}).contains("8:30 am"), "it is too early to set off")
	_run_to(simulation, 2, 470)
	check_eq(simulation.give_order(ME, {"kind": "go_to_work"}), "", "she can set off early")
	simulation.advance_minutes(15)
	check_eq(_me(simulation)["at"], Records.AT_OFFMAP, "and is at work")
	check(simulation.order_refusal(ME, {"kind": "eat"}).contains("1:30 pm"), "other orders wait until she is back")
	check_eq(simulation.give_order(ME, {"kind": "take_day_off"}), "", "but she can leave early")
	check(_until(simulation, func() -> bool: return _me(simulation)["place_id"] == "bd_maynard_n04_dwelling", 15), "and comes home")
	_run_to(simulation, 5, 600)
	check(simulation.order_refusal(ME, {"kind": "go_to_work"}).contains("no work today"), "Saturday is free")


func test_work_does_not_wait_for_what_was_begun_before() -> void:
	var simulation: Simulation = _new()
	_run_to(simulation, 1, 500)
	simulation.give_order(ME, {"kind": "pastime"})
	_run_to(simulation, 1, 520)
	check_eq(_me(simulation)["at"], Records.AT_OFFMAP, "she left for work from her pastime")


func test_no_job_no_work() -> void:
	var family: Dictionary = {"family_name": "Quist", "members": [{"given_name": "Abel", "role": "self", "sex": "male", "age": 70,
		"job_id": "job_retired", "traits": [], "look": {"skin": 0, "hair": 0, "hair_color": 0, "clothes": 0}}]}
	var simulation: Simulation = Simulation.new_game(Family.apply(WorldLoader.load_world(SCENARIO), family), 3)
	check_eq(simulation.work_today(), {}, "nothing to be asked about")
	check(simulation.order_refusal("mn_hh_01_m1", {"kind": "go_to_work"}).contains("don't have a job"), "and it says why")


# --- Refusals ------------------------------------------------------------------------

func test_refusals_explain_themselves() -> void:
	var simulation: Simulation = _new()
	var cases: Array = [
		[{"kind": "shop"}, "opens at 8:00 am"], [{"kind": "enter", "place_id": "bd_oliver_178_store"}, "opens at 8:00 am"],
		[{"kind": "sleep"}, "not tired"], [{"kind": "talk_to", "other_id": "nobody"}, "No such person"],
		[{"kind": "talk_to", "other_id": "mn_p_11"}, "too little"], [{"kind": "talk_to", "other_id": "mn_p_10", "approach": "sing"}, "friendly chat"],
		[{"kind": "invite", "other_id": "mn_p_10"}, "haven't met Marion"], [{"kind": "ask", "other_id": "mn_p_10", "request": "go_out"}, "own family"],
		[{"kind": "walk_to"}, "nowhere"], [{"kind": "enter", "place_id": "bd_maynard_n05_dwelling"}, "not a place"],
	]
	simulation.tick()
	var before: String = simulation.state_hash()
	for case: Array in cases:
		var said: String = simulation.order_refusal(ME, case[0])
		check(said.contains(case[1]), "%s: %s" % [case[0], said])
	check_eq(simulation.state_hash(), before, "asking changes nothing")
	_run_to(simulation, 0, 1100)
	check(simulation.order_refusal(ME, {"kind": "shop"}).contains("8:00 am tomorrow"), "closed for the day")
	_run_to(simulation, 0, 600)
	_run_to(simulation, 5, 1100)
	check(simulation.order_refusal(ME, {"kind": "shop"}).contains("on Monday"), "and over Sunday: %s" % simulation.order_refusal(ME, {"kind": "shop"}))


func test_shopping_by_hand() -> void:
	var simulation: Simulation = _new()
	_run_to(simulation, 0, 490)
	var household: Dictionary = simulation.state.households["mn_hh_01"]
	check_eq(simulation.give_order(ME, {"kind": "shop"}), "", "the store is open")
	check(_until(simulation, func() -> bool:
		return _events(simulation, "shopping").any(func(e: Dictionary) -> bool: return e["person_id"] == ME), 60), "the groceries are bought")
	check_eq(household["pantry_meals"], 48, "four days' food for four")
	check(simulation.order_refusal(ME, {"kind": "shop"}).contains("full"), "and no more is needed")
	simulation.advance_minutes(5)
	check_eq(_me(simulation)["place_id"], "bd_oliver_178_store", "she stays in the store until told otherwise")
	_run_to(simulation, 0, 1090)
	check(_me(simulation)["place_id"] != "bd_oliver_178_store", "but not after it has closed")


# --- Talking -------------------------------------------------------------------------

func test_someone_who_moves_is_followed() -> void:
	var reached: int = 0
	for seed_value: int in 6:
		var simulation: Simulation = _new(seed_value)
		_run_to(simulation, 0, 560 + seed_value * 20)
		simulation.give_order(ME, {"kind": "walk_to", "x": 5600, "y": 0})
		simulation.advance_minutes(3)
		var walker: String = ""
		for person_id: String in simulation.state.sorted_person_ids():
			var person: Dictionary = simulation.state.people[person_id]
			if person["household_id"] != "mn_hh_01" and ["sit_out", "potter"].has(_doing(person)) and simulation.order_refusal(ME, {"kind": "talk_to", "other_id": person_id}) == "":
				walker = person_id
				break
		if walker == "":
			continue
		simulation.give_order(ME, {"kind": "talk_to", "other_id": walker})
		# They get up and go home before she is there.
		simulation.state.people[walker]["action"] = {}
		check(_until(simulation, func() -> bool: return _doing(_me(simulation)) == "talk", 60), "seed %d: she still reaches them" % seed_value)
		check_eq(_me(simulation)["action"].get("other_id", ""), walker, "and it is them she talks with")
		reached += 1
	check(reached >= 3, "tried with several people (%d)" % reached)


func test_someone_who_leaves_the_street_is_given_up() -> void:
	var simulation: Simulation = _new()
	simulation.advance_minutes(5)
	check_eq(simulation.give_order(ME, {"kind": "talk_to", "other_id": "mn_p_37"}), "", "James Marbeck is at home at seven")
	simulation.state.people["mn_p_37"]["at"] = Records.AT_OFFMAP
	simulation.tick()
	check_eq(_events(simulation, "order_failed").size(), 1, "gone: it is said so")
	check_eq(_events(simulation, "order_failed")[0]["reason"], "away", "and why")
	check(_doing(_me(simulation)) != "call_on", "she does not wait at an empty spot")


func test_approaches_suit_different_people() -> void:
	var simulation: Simulation = _new()
	for trait_name: String in Family.TRAITS:
		var best: String = ""
		var values: Dictionary = {}
		for approach: String in ["chat", "ask", "joke"]:
			values[approach] = Social.approach_bonus(simulation, approach, {"traits": [trait_name]})
			if best == "" or values[approach] > values[best]:
				best = approach
		check(values.values().count(values[best]) == 1, "%s people have one way they like best: %s" % [trait_name, best])
	var marion: Dictionary = simulation.state.people["mn_p_10"]
	_run_to(simulation, 0, 600)
	marion["action"] = {}
	simulation.give_order(ME, {"kind": "talk_to", "other_id": "mn_p_10", "approach": "joke"})
	check(_until(simulation, func() -> bool: return _events(simulation, "conversation").any(func(e: Dictionary) -> bool: return e["approach"] == "joke"), 120), "the talk is logged with its approach")
	for event: Dictionary in _events(simulation, "conversation"):
		var mine: bool = event["a"] == ME or event["b"] == ME
		check_eq(event["outcome"] != "", mine, "an outcome is given for the main character's talks only")
		if event["approach"] != "":
			check_eq(event["a_change"], event["b_change"], "both feel as the talk went")


func test_the_family_can_be_talked_with() -> void:
	var simulation: Simulation = _new()
	simulation.advance_minutes(2)
	check_eq(simulation.give_order(ME, {"kind": "talk_to", "other_id": DAUGHTER, "approach": "ask"}), "", "Carol is at home")
	simulation.advance_minutes(2)
	check_eq(_doing(_me(simulation)), "talk", "they talk without leaving the house")
	simulation.advance_minutes(30)
	check(_events(simulation, "conversation").any(func(e: Dictionary) -> bool: return e["a"] == ME and e["b"] == DAUGHTER), "and it is logged")


func test_very_hungry_people_stop_talking_and_eat() -> void:
	for scenario: Array in [[FIXTURE, "fx_p_01"], [SCENARIO, ME]]:
		var simulation: Simulation = Simulation.new_game(WorldLoader.load_world(scenario[0]), 1950)
		_run_to(simulation, 0, 600)
		var person: Dictionary = simulation.state.people[scenario[1]]
		var other: Dictionary = simulation.state.people["fx_p_08" if scenario[0] == FIXTURE else "mn_p_10"]
		person["needs"]["hunger"] = 13000
		Social._begin(simulation, person, other)
		person["action"]["minutes"] = 25
		person["action"]["ends_at"] = simulation.clock.abs_minute() + 25
		other["action"]["minutes"] = 25
		other["action"]["ends_at"] = person["action"]["ends_at"]
		check(_until(simulation, func() -> bool: return person["action"].get("kind", "") != "talk", 8), "the talk is over early")
		check(not Social._can_talk(simulation, person, other, true), "and no other begins")
		check(_until(simulation, func() -> bool: return _doing(person) == "eat", 10), "because there is a meal to have")


func test_meals_reach_the_right_household_of_two() -> void:
	var simulation: Simulation = _new()
	var state: RefCounted = simulation.state
	state.households["mn_hh_01"]["pantry_meals"] = 40
	check_eq(state.households["mn_hh_06"]["home_id"], state.households["mn_hh_07"]["home_id"], "two households in one house")
	state.households["mn_hh_07"]["pantry_meals"] = 1
	check_eq(simulation.give_order(ME, {"kind": "bring_meals", "household_id": "mn_hh_07"}), "", "one of them has run short")
	check(_until(simulation, func() -> bool: return not _events(simulation, "helped_neighbor").is_empty(), 20), "the meals are brought")
	check_eq(_events(simulation, "helped_neighbor")[0]["helped_household_id"], "mn_hh_07", "to the ones who needed them")


func test_orders_the_moment_work_is_over() -> void:
	var simulation: Simulation = _new()
	_run_to(simulation, 1, 700)
	check(simulation.work_today()["at_work"], "at work on Tuesday")
	check(_until(simulation, func() -> bool: return not simulation.work_today()["at_work"], 200), "until the shift ends")
	check_eq(simulation.order_refusal(ME, {"kind": "walk_to", "x": 3000, "y": 0}), "", "and then she can be told what to do")
	simulation.give_order(ME, {"kind": "stop"})
	check_eq(_me(simulation)["at"], Records.AT_OUTSIDE, "stopping leaves her at the corner, not nowhere")


# --- Asking the family -----------------------------------------------------------------

func test_the_family_are_asked() -> void:
	var simulation: Simulation = _new()
	_run_to(simulation, 0, 965)  # 4:05 pm, the children are back
	simulation.give_order(ME, {"kind": "go_home"})
	simulation.advance_minutes(4)
	var carol: Dictionary = simulation.state.people[DAUGHTER]
	carol["at"] = Records.AT_INSIDE
	carol["place_id"] = "bd_maynard_n04_dwelling"
	carol["action"] = {}
	check(simulation.order_refusal(ME, {"kind": "ask", "other_id": DAUGHTER, "request": "groceries"}).contains("too young"), "Carol is too young to shop")
	check(simulation.order_refusal(ME, {"kind": "ask", "other_id": DAUGHTER, "request": "come_home"}).contains("at home already"), "and is at home")
	check(simulation.order_refusal(ME, {"kind": "ask", "other_id": HUSBAND, "request": "groceries"}).contains("away at work"), "Walter is at work")
	check_eq(simulation.give_order(ME, {"kind": "ask", "other_id": DAUGHTER, "request": "go_out"}), "", "she can be sent out for some air")
	check(["be_home", "wait"].has(_doing(_me(simulation))), "which does not hold the main character up")
	check(_until(simulation, func() -> bool: return carol["at"] == Records.AT_OUTSIDE, 40), "and goes")
	check(simulation.order_refusal(ME, {"kind": "ask", "other_id": DAUGHTER, "request": "come_home"}).contains("can't hear"), "too far to call in from indoors")
	check_eq(_events(simulation, "asked_family").size(), 1, "the asking is logged")
	# Saturday, with Walter at home.
	_run_to(simulation, 5, 600)
	var walter: Dictionary = simulation.state.people[HUSBAND]
	simulation.state.households["mn_hh_01"]["pantry_meals"] = 25
	walter["at"] = Records.AT_INSIDE
	walter["place_id"] = _me(simulation)["place_id"]
	walter["action"] = {}
	check_eq(simulation.give_order(ME, {"kind": "ask", "other_id": HUSBAND, "request": "groceries"}), "", "Walter can go for the groceries")
	check(simulation.order_refusal(ME, {"kind": "ask", "other_id": HUSBAND, "request": "groceries"}).contains("already"), "asked once is enough")
	check(_until(simulation, func() -> bool: return _events(simulation, "shopping").any(func(e: Dictionary) -> bool: return e["person_id"] == HUSBAND and e["day"] == simulation.clock.day_index), 90), "and does")


# --- Saving -----------------------------------------------------------------------------

func test_saving_in_the_middle_of_orders() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var orders: Array = [{"kind": "walk_to", "x": 5000, "y": 700}, {"kind": "eat"}, {"kind": "shop"}, {"kind": "talk_to", "other_id": "mn_p_10", "approach": "ask"},
		{"kind": "stop"}, {"kind": "pastime"}]
	for order: Dictionary in orders:
		for after: int in [0, 1, 6]:
			var simulation: Simulation = Simulation.new_game(world, 8)
			_run_to(simulation, 0, 560)
			simulation.give_order(ME, order)
			simulation.advance_minutes(after)
			var again: Simulation = SaveGame.restore(SaveGame.to_text(simulation), world)["simulation"]
			simulation.advance_minutes(200)
			again.advance_minutes(200)
			check_eq(again.state_hash(), simulation.state_hash(), "%s, saved %d minutes on" % [order["kind"], after])


func test_a_day_off_is_saved() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var simulation: Simulation = Simulation.new_game(world, 8)
	_run_to(simulation, 1, 480)
	simulation.give_order(ME, {"kind": "take_day_off"})
	var again: Simulation = SaveGame.restore(SaveGame.to_text(simulation), world)["simulation"]
	simulation.advance_minutes(DAY)
	again.advance_minutes(DAY)
	check_eq(again.state_hash(), simulation.state_hash(), "the same day off after loading")


# --- Steering by hand (P-063) -----------------------------------------------------------

func test_steps_by_hand_move_at_once_and_take_no_time() -> void:
	var simulation: Simulation = _new()
	check(simulation.order_refusal(ME, {"kind": "steer", "x": 0, "y": 0}) != "", "not while indoors")
	check_eq(simulation.give_order(ME, {"kind": "stand_in", "room_id": "kitchen"}), "", "into the kitchen")
	check_eq(_me(simulation)["spot"], "kitchen", "and standing there")
	check(_doing(_me(simulation)) == "wait", "without eating")
	check_eq(simulation.give_order(ME, {"kind": "step_out"}), "", "out of the door")
	check_eq(_events(simulation, "main_did").filter(func(e: Dictionary) -> bool: return e["what"] == "go_out").size(), 1, "which the story sees")
	var minute: int = simulation.clock.abs_minute()
	var logged: int = simulation.input_log.size()
	var at: Vector2 = Vector2(_me(simulation)["x"], _me(simulation)["y"])
	var from: Vector2 = at
	for step: int in 40:
		at = Footpaths.step(simulation.area, at, Vector2(9.0, 9.0))
		check_eq(simulation.give_order(ME, {"kind": "steer", "x": roundi(at.x), "y": roundi(at.y)}), "", "a step")
	check(at.distance_to(from) > 100.0, "somewhere else")
	check_eq(_me(simulation)["x"], roundi(at.x), "at once")
	check_eq(simulation.clock.abs_minute(), minute, "in no time at all")
	check_eq(simulation.input_log.size(), logged + 1, "remembered as one walk")
	simulation.advance_minutes(3)
	check_eq(_me(simulation)["x"], roundi(at.x), "and they stay there")
	var other: Simulation = SaveGame.restore(SaveGame.to_text(simulation), WorldLoader.load_world(SCENARIO))["simulation"]
	simulation.advance_minutes(60)
	other.advance_minutes(60)
	check_eq(other.state_hash(), simulation.state_hash(), "saved exactly")


func test_steps_never_enter_a_building_or_leave_the_area() -> void:
	var area: Footpaths.Area = _new().area
	for building_id: String in area.sorted_building_ids():
		var front: Array = area.front_of(building_id)
		var at: Vector2 = Vector2(Footpaths.clear_point(area, front[0], front[1])[0], Footpaths.clear_point(area, front[0], front[1])[1])
		for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(1, 0), Vector2(0, 1)]:
			var here: Vector2 = at
			for step: int in 120:
				here = Footpaths.step(area, here, way * 30.0)
			check(Footpaths.can_stand(area, roundi(here.x), roundi(here.y)), "%s, going %s" % [building_id, way])
