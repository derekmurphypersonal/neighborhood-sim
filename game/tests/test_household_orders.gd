extends "res://tests/test_case.gd"
## The M1-C household orders: "Bring meals to a neighbor" (D-062) and
## "Invite a neighbor over" (D-063). Fixed seeds, the fixture.

const SimDate := preload("res://sim/clock/sim_date.gd")
const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const Records := preload("res://sim/state/records.gd")
const Economy := preload("res://sim/systems/economy.gd")

const SCENARIO: String = "fixture_street_spring_1950"
const DAY: int = 1440
const HELPER: String = "fx_p_01"      # an Oneworth adult, at home by day
const NEEDY: String = "fx_hh_2"       # the Twosons
const MEALS: Dictionary = {"kind": "bring_meals", "household_id": NEEDY}


func _new() -> Simulation:
	var simulation: Simulation = Simulation.new_game(WorldLoader.load_world(SCENARIO), 1950)
	simulation.advance_minutes(3 * 60)  # Monday 09:00, everyone up
	return simulation


func _events(simulation: Simulation, type: String) -> Array:
	var found: Array = []
	for event: Dictionary in simulation.state.event_log:
		if event["type"] == type:
			found.append(event)
	return found


func _run_until(simulation: Simulation, condition: Callable, limit: int = 600) -> bool:
	for minute: int in limit:
		if condition.call():
			return true
		simulation.tick()
	return condition.call()


# --- Bring meals to a neighbor (D-062) -----------------------------------------

func test_bring_meals_is_offered_only_when_it_is_needed_and_can_be_spared() -> void:
	var simulation: Simulation = _new()
	var needy: Dictionary = simulation.state.households[NEEDY]
	var own: Dictionary = simulation.state.households["fx_hh_1"]
	needy["pantry_meals"] = 12
	check(simulation.order_refusal(HELPER, MEALS).contains("not short of food"), "a household with a day's meals or more is not offered help")
	needy["pantry_meals"] = Economy.meals_per_day(simulation, needy) - 1
	check_eq(simulation.order_refusal(HELPER, MEALS), "", "less than a day's meals: help can be brought")
	needy["pantry_meals"] = 30
	needy["last_empty_pantry_day"] = simulation.clock.day_index
	check_eq(simulation.order_refusal(HELPER, MEALS), "", "a thin meal this week: help can be brought")
	needy["last_empty_pantry_day"] = simulation.clock.day_index - 3  # the Friday before
	check(simulation.order_refusal(HELPER, MEALS) != "", "a thin meal last week does not count")
	needy["pantry_meals"] = 0
	own["pantry_meals"] = Economy.meals_per_day(simulation, own) + 5
	check(simulation.order_refusal(HELPER, MEALS).contains("cannot spare"), "your own pantry must keep a day's meals")
	own["pantry_meals"] = Economy.meals_per_day(simulation, own) + 6
	check_eq(simulation.order_refusal(HELPER, MEALS), "", "exactly a day's meals left over is enough")
	check(simulation.order_refusal("fx_p_04", MEALS).contains("grown-up"), "a child cannot be sent")
	check(simulation.order_refusal(HELPER, {"kind": "bring_meals", "household_id": "fx_hh_1"}) != "", "not to your own household")
	check(simulation.order_refusal(HELPER, {"kind": "bring_meals", "household_id": "nobody"}) != "", "not to a household that does not exist")
	check(simulation.order_refusal("fx_p_05", MEALS) != "", "only your own household takes orders")
	var before: String = simulation.state_hash()
	simulation.order_refusal(HELPER, MEALS)
	check_eq(simulation.state_hash(), before, "asking changes nothing")
	needy["pantry_meals"] = 30
	needy["last_empty_pantry_day"] = -1
	check(simulation.give_order(HELPER, MEALS) != "", "and give_order refuses what order_refusal refuses")
	check(simulation.state.people[HELPER]["orders"].is_empty(), "with nothing queued")


func test_meals_are_carried_over_and_remembered() -> void:
	var simulation: Simulation = _new()
	var needy: Dictionary = simulation.state.households[NEEDY]
	var own: Dictionary = simulation.state.households["fx_hh_1"]
	needy["pantry_meals"] = 2
	var own_before: int = own["pantry_meals"]
	var regard_before: Dictionary = {}
	for member_id: String in needy["member_ids"]:
		for player_id: String in own["member_ids"]:
			regard_before[member_id + ">" + player_id] = simulation.state.regard(member_id, player_id)
	check_eq(simulation.give_order(HELPER, MEALS), "", "the order is given")
	var helper: Dictionary = simulation.state.people[HELPER]
	# Fixture Street is short: the walk takes less than a minute.
	check(_run_until(simulation, func() -> bool: return helper["action"].get("kind", "") == "bring_meals" and helper["action"]["started"]), "the helper reaches their door")
	check_eq(own["pantry_meals"], own_before - 6, "six meals left your pantry")
	check_eq(needy["pantry_meals"], 8, "and went into the neighbors' pantry on arrival")
	check_eq(int(helper["action"]["meals"]), 0, "and are no longer carried")
	var helped: Array = _events(simulation, "helped_neighbor")
	check_eq(helped.size(), 1, "a helped_neighbor event is logged")
	if helped.size() == 1:
		check_eq(helped[0]["person_id"], HELPER, "naming the helper")
		check_eq(helped[0]["helped_household_id"], NEEDY, "and the household")
		check_eq(helped[0]["meals"], 6, "and the meals")
	for member_id: String in needy["member_ids"]:
		for player_id: String in own["member_ids"]:
			var gain: int = simulation.state.regard(member_id, player_id) - int(regard_before[member_id + ">" + player_id])
			check_eq(gain, 8 if player_id == HELPER else 4, "%s thinks better of %s" % [member_id, player_id])
	simulation.advance_minutes(60)
	check_eq(_events(simulation, "helped_neighbor").size(), 1, "and only once")


func test_meals_are_not_taken_if_no_longer_needed() -> void:
	var simulation: Simulation = _new()
	var needy: Dictionary = simulation.state.households[NEEDY]
	var own: Dictionary = simulation.state.households["fx_hh_1"]
	needy["pantry_meals"] = 0
	check_eq(simulation.give_order(HELPER, MEALS), "", "the order is given")
	needy["pantry_meals"] = 20  # someone went shopping before the helper set off
	var own_before: int = own["pantry_meals"]
	simulation.advance_minutes(5)
	var failed: Array = _events(simulation, "order_failed")
	check_eq(failed.size(), 1, "the order fails")
	if failed.size() == 1:
		check_eq(failed[0]["reason"], "meals", "because the meals are not needed now")
	check_eq(own["pantry_meals"], own_before, "and nothing leaves your pantry")
	check_eq(_events(simulation, "helped_neighbor").size(), 0, "nobody is helped")


func test_meals_set_off_with_and_are_lost_if_the_errand_is_dropped() -> void:
	var simulation: Simulation = _new()
	var needy: Dictionary = simulation.state.households[NEEDY]
	var own: Dictionary = simulation.state.households["fx_hh_1"]
	needy["pantry_meals"] = 1
	var helper: Dictionary = simulation.state.people[HELPER]
	var carry: Dictionary = Records.new_action("bring_meals", "player", Records.AT_OUTSIDE, needy["home_id"])
	var own_before: int = own["pantry_meals"]
	Economy.pack_meals(simulation, helper, carry)
	check_eq(own["pantry_meals"], own_before - 6, "the meals leave the pantry when the helper sets off")
	check_eq(int(carry["meals"]), 6, "and are carried")
	helper["action"] = {}  # the errand is dropped on the way
	simulation.advance_minutes(30)
	check_eq(own["pantry_meals"] <= own_before - 6, true, "and nothing comes back: the meals are lost")
	check_eq(_events(simulation, "helped_neighbor").size(), 0, "nobody is helped")
