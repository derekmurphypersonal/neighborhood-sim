extends "res://tests/test_case.gd"
## Going in: other people's homes and the store, seen from inside (D-126, P-072).

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const HouseCalls := preload("res://sim/systems/house_calls.gd")
const Choices := preload("res://view/action_choices.gd")
const Describe := preload("res://view/describe.gd")
const HomeView := preload("res://view/home_view.gd")

const SCENARIO: String = "maynard_street_spring_1950"
const ME: String = "mn_p_02"


## A Saturday morning, and a house where somebody grown is at home and up.
func _start() -> Simulation:
	var sim: Simulation = Simulation.new_game(WorldLoader.load_world(SCENARIO), 1950, SimDate.to_day_index(1950, 5, 6), 0)
	sim.advance_minutes(600)
	return sim


func _host(sim: Simulation) -> String:
	for id: String in sim.state.sorted_person_ids():
		var person: Dictionary = sim.state.people[id]
		var home: String = sim.state.households[person["household_id"]]["home_id"]
		if HouseCalls.is_someones(sim, home) and HouseCalls.hosts(sim, home).has(id) and SimDate.age_on(person["birth_day"], sim.clock.day_index) >= 30:
			return id
	return ""


## Having had to do with someone is having met them (WorldState.have_met).
func _meet(sim: Simulation, id: String, regard: int) -> void:
	sim.state.add_regard(id, ME, regard)
	sim.state.add_regard(ME, id, regard)


func test_you_are_asked_in_by_those_you_know() -> void:
	var sim: Simulation = _start()
	var host: String = _host(sim)
	var home: String = sim.state.households[sim.state.people[host]["household_id"]]["home_id"]
	var order: Dictionary = {"kind": "go_in", "place_id": home}
	check(sim.order_refusal(ME, order).contains("knows you"), "not by strangers: %s" % sim.order_refusal(ME, order))
	_meet(sim, host, 20)
	check_eq(sim.order_refusal(ME, order), "", "once met, you are")
	check(Choices.menu_for(sim, "building", home)["choices"].any(func(c: Dictionary) -> bool: return c["id"] == "go_in" and c["reason"] == ""), "the house offers it")
	sim.give_order(ME, order)
	sim.advance_minutes(20)
	var me: Dictionary = sim.state.main_character()
	check_eq([me["at"], me["place_id"]], [Records.AT_INSIDE, home], "and there you are")
	check_eq(Choices.inside(sim), home, "it can be seen from inside")
	check(Choices.nearby(sim).get("order", {}).get("kind", "") != "shop", "the one key does not offer groceries in there")
	check(Describe.own_activity(sim, me).begins_with("Visiting"), "you are visiting")
	var told: Array = sim.state.event_log.filter(func(e: Dictionary) -> bool: return e["type"] == "called_in")
	check(told.size() == 1 and Describe.event(sim, told[0]).contains("asked you in"), "someone asked you in")
	# The rooms.
	var kitchen: String = sim.area.room_of_kind(home, "kitchen")
	check_eq(sim.order_refusal(ME, {"kind": "stand_in", "room_id": kitchen}), "", "the kitchen is open to you")
	check(sim.order_refusal(ME, {"kind": "stand_in", "room_id": sim.area.room_of_kind(home, "bedroom")}).contains("bedroom"), "their bedroom is not")
	var menu: Dictionary = Choices.menu_for(sim, "room", kitchen)
	check(menu["line"] != "" and menu["choices"][0]["id"] == "have_cup", "there is something to see, and a cup to be had")
	var before: int = sim.state.regard(HouseCalls.welcomed_by(sim, home)[0], ME)
	check_eq(sim.give_order(ME, {"kind": "have_cup"}), "", "you sit down")
	check(sim.state.regard(HouseCalls.welcomed_by(sim, home)[0], ME) > before, "and they like you the better for it")
	check(sim.order_refusal(ME, {"kind": "have_cup"}) != "", "once a day")
	var text: String = SaveGame.to_text(sim)
	check_eq((SaveGame.restore(text, WorldLoader.load_world(SCENARIO))["simulation"] as Simulation).state_hash(), sim.state_hash(), "a call is saved exactly")
	check_eq(sim.give_order(ME, {"kind": "step_out"}), "", "and you can leave")
	check_eq(sim.state.main_character()["at"], Records.AT_OUTSIDE, "by the door")


func test_you_are_not_asked_in_by_those_who_dislike_you_or_at_night() -> void:
	var sim: Simulation = _start()
	var host: String = _host(sim)
	var home: String = sim.state.households[sim.state.people[host]["household_id"]]["home_id"]
	_meet(sim, host, -30)
	check(sim.order_refusal(ME, {"kind": "go_in", "place_id": home}).contains("better terms"), "not by someone cross with you")
	_meet(sim, host, 60)
	check_eq(sim.order_refusal(ME, {"kind": "go_in", "place_id": home}), "", "by a friend, yes")
	sim.give_order(ME, {"kind": "go_in", "place_id": home})
	sim.advance_minutes(1290 - sim.clock.minute_of_day)
	check(sim.state.main_character()["place_id"] != home or sim.state.main_character()["at"] != Records.AT_INSIDE, "nobody stays into the night")
	check(sim.order_refusal(ME, {"kind": "go_in", "place_id": home}) != "", "nor calls then")


func test_the_store_is_seen_from_inside() -> void:
	var sim: Simulation = _start()
	var store: String = sim.area.institution_of_kind("store")
	sim.give_order(ME, {"kind": "enter", "place_id": store})
	sim.advance_minutes(20)
	check_eq(Choices.inside(sim), store, "you're in the store")
	var shop: String = sim.area.room_of_kind(store, "shop")
	check(Choices.menu_for(sim, "room", shop)["choices"].any(func(c: Dictionary) -> bool: return c["id"] == "shop"), "groceries are sold there")
	check(sim.order_refusal(ME, {"kind": "stand_in", "room_id": sim.area.room_of_kind(store, "stockroom")}) != "", "the stockroom is not for customers")
	check(Choices.menu_for(sim, "door", store)["choices"].any(func(c: Dictionary) -> bool: return c["id"] == "step_outside"), "the door leads out")


## Every house on the street can be drawn from inside, at small and large sizes.
func test_every_inside_can_be_drawn() -> void:
	var sim: Simulation = _start()
	var insides: int = 0
	for building_id: String in sim.area.sorted_building_ids():
		if not sim.area.has_interior(building_id):
			check(sim.state.household_at(building_id) == "" or sim.area.is_institution(building_id) == false, "only homes and the store need one")
			continue
		insides += 1
		var view: HomeView = HomeView.new()
		for size: Vector2 in [Vector2(420, 320), Vector2(900, 800)]:
			view.size = size
			view.setup(sim, building_id)
			var inside: int = sim.state.people.values().filter(func(p: Dictionary) -> bool: return p["at"] == Records.AT_INSIDE and p["place_id"] == building_id).size()
			check_eq(view._people.size(), inside, "everyone in %s is shown" % building_id)
		view.free()
	check(insides >= 16, "all of them: %d" % insides)
	for household: Dictionary in sim.state.households.values():
		check(sim.area.has_interior(household["home_id"]), "the %s's home has an inside" % household["name"])
