extends "res://tests/test_case.gd"
## What the play screen works out from the simulation (M1-E, P-053): the
## choices of the action menu, how a talk is told, when the clock slows,
## skips or stops to ask, what is worth a notice, and the week's paper. No
## screen is needed; all of it only reads the simulation.

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Choices := preload("res://view/action_choices.gd")
const TalkWords := preload("res://view/talk_words.gd")
const Pace := preload("res://view/pace.gd")
const Noticer := preload("res://view/noticer.gd")
const Describe := preload("res://view/describe.gd")
const People := preload("res://view/people.gd")
const WeekPaper := preload("res://view/week_paper.gd")

const SCENARIO: String = "maynard_street_spring_1950"


func _new() -> Simulation:
	return Simulation.new_game(WorldLoader.load_world(SCENARIO), 1950)


func _choice(menu: Dictionary, id: String) -> Dictionary:
	for choice: Dictionary in menu["choices"]:
		if choice["id"] == id:
			return choice
	return {}


func _run(simulation: Simulation, pace: Pace, until: String, limit: int = 2000) -> int:
	for minute: int in limit:
		simulation.tick()
		if pace.after_minute(simulation) == until:
			return minute + 1
	return -1


func test_menus_use_the_storys_words() -> void:
	var simulation: Simulation = _new()
	var home: String = Choices.home_of(simulation)
	var kitchen: String = simulation.area.room_of_kind(home, "kitchen")
	check_eq(_choice(Choices.menu_for(simulation, "room", kitchen), "eat")["label"], "Eat", "the kitchen")
	check_eq(_choice(Choices.menu_for(simulation, "room", simulation.area.room_of_kind(home, "living")), "pastime")["label"], "Enjoy a pastime", "the living room")
	var store: Dictionary = Choices.menu_for(simulation, "building", simulation.area.institution_of_kind("store"))
	check_eq(_choice(store, "shop")["label"], "Buy groceries", "the store")
	check(str(_choice(store, "shop")["reason"]).contains("closed"), "greyed with the reason while it is shut")
	check(_choice(store, "enter").is_empty(), "and nothing to look around")
	check_eq(_choice(Choices.menu_for(simulation, "door", home), "step_outside")["label"], "Step outside", "the door")
	simulation.advance_minutes(90)
	check_eq(_choice(Choices.menu_for(simulation, "building", simulation.area.institution_of_kind("store")), "enter")["label"], "Look around", "once open")


func test_strangers_are_talked_with_and_only_then_invited() -> void:
	var simulation: Simulation = _new()
	simulation.advance_minutes(45)
	var me: String = simulation.state.main_character_id
	var found: bool = false
	for person_id: String in simulation.state.sorted_person_ids():
		if People.is_family(simulation, person_id) or simulation.order_refusal(me, {"kind": "talk_to", "other_id": person_id, "approach": "chat"}) != "":
			continue
		var menu: Dictionary = Choices.menu_for(simulation, "person", person_id)
		if People.have_met(simulation, person_id):
			continue
		found = true
		check(str(menu["line"]).begins_with("You haven't met"), "said plainly")
		for id: String in ["talk_chat", "talk_ask", "talk_joke"]:
			check_eq(_choice(menu, id).get("reason", "?"), "", "%s is offered" % id)
		check(_choice(menu, "invite").is_empty(), "a stranger cannot be invited, and it is not offered")
		var place: String = simulation.state.people[person_id]["place_id"]
		if simulation.state.people[person_id]["at"] == "inside":
			check_eq(_choice(Choices.menu_for(simulation, "building", place), "call_" + person_id)["then"], "talk", "someone at home can be called on")
	check(found, "there was a stranger about")


func test_every_choice_gives_the_simulations_reason() -> void:
	var simulation: Simulation = _new()
	for hour: int in 20:
		var before: String = simulation.state_hash()
		for person_id: String in simulation.state.sorted_person_ids():
			for choice: Dictionary in Choices.menu_for(simulation, "person", person_id)["choices"]:
				if not (choice["order"] as Dictionary).is_empty():
					check_eq(choice["reason"], simulation.order_refusal(simulation.state.main_character_id, choice["order"]), "%s for %s" % [choice["id"], person_id])
		for building_id: String in simulation.area.sorted_building_ids():
			check(not (Choices.menu_for(simulation, "building", building_id)["choices"] as Array).is_empty(), "something is offered for %s" % building_id)
		check_eq(simulation.state_hash(), before, "making menus changes nothing")
		simulation.advance_minutes(60)


func test_a_talk_is_told_without_numbers() -> void:
	var simulation: Simulation = _new()
	var me: String = simulation.state.main_character_id
	var other: String = ""
	for person_id: String in simulation.state.sorted_person_ids():
		if not People.is_family(simulation, person_id):
			other = person_id
			break
	simulation.state.relationship(me, other)
	for outcome: String in ["well", "fine", "flat"]:
		for approach: String in ["chat", "ask", "joke", ""]:
			var event: Dictionary = {"id": 7, "a": other, "b": me, "approach": approach, "outcome": outcome, "a_change": 3, "b_change": 3}
			var told: Dictionary = TalkWords.result(simulation, event, "Acquaintance")
			check(str(told["text"]).contains(simulation.state.people[other]["given_name"]), "it names them")
			check(not str(told["text"]).contains("3") and not str(told["text"]).contains("%"), "in words: %s" % told["text"])
			check_eq(told["word"], "", "no new word when nothing changed")
	var first: Dictionary = TalkWords.result(simulation, {"id": 1, "a": other, "b": me, "approach": "chat", "outcome": "fine"}, "Stranger")
	check_eq(first["word"], "Acquaintance", "a first meeting gives the new word")


func test_the_day_does_not_slip_by() -> void:
	var simulation: Simulation = _new()
	var pace: Pace = Pace.new()
	pace.start(simulation)
	simulation.give_order(simulation.state.main_character_id, {"kind": "eat"})
	pace.choose(simulation, 3)
	check(_run(simulation, pace, "slowed", 120) > 20, "fast through breakfast, slowed after it")
	check_eq(pace.speed, 1, "to normal")
	pace.choose(simulation, 2)
	simulation.tick()
	check_eq(pace.after_minute(simulation), "", "chosen again, it runs on")
	check_eq(pace.speed, 2, "at the speed chosen")
	check(_run(simulation, pace, "slowed", 200) > 0, "but not for ever")


func test_sleep_is_skipped_and_work_asked_about_once() -> void:
	var simulation: Simulation = _new()
	var pace: Pace = Pace.new()
	pace.start(simulation)
	pace.choose(simulation, 1)
	while Pace.can_skip(simulation) != "asleep":
		simulation.tick()
		pace.after_minute(simulation)
	pace.skip(simulation)
	check(pace.skipping and pace.rate(simulation) > 60.0, "skipping runs quickly")
	check(_run(simulation, pace, "skipped") > 0, "until she is up")
	check_eq(pace.speed, 1, "back to the speed before")
	check(_run(simulation, pace, "ask_work", 200) > 0, "then she is asked about work")
	var work: Dictionary = simulation.work_today()
	check(work["minutes_until"] > 0 and work["minutes_until"] <= Pace.ASK_WORK_BEFORE, "shortly before it is time to leave")
	pace.work_asked(simulation)
	check(pace.work_question(simulation).is_empty(), "once asked, not again")
	check_eq(_run(simulation, pace, "ask_work", 600), -1, "all day long")


func test_only_what_matters_to_you_is_noticed() -> void:
	var simulation: Simulation = _new()
	simulation.advance_minutes(3 * 1440)
	var me: String = simulation.state.main_character_id
	var home: String = simulation.state.player_household_id()
	for event: Dictionary in simulation.state.event_log:
		var line: String = Noticer.line(simulation, event)
		if line == "":
			continue
		check(event.get("household_id", "") == home or event.get("person_id", "") == me or event.get("other_id", "") == me or People.is_family(simulation, event.get("person_id", me)), "about you or yours: %s" % line)
	for event: Dictionary in simulation.state.event_log:
		var told: String = Describe.event(simulation, event)
		if event["type"] == "conversation":
			check(not told.contains("+") and not told.contains("Regard"), "news without numbers: %s" % told)


func test_the_paper_counts_the_week_from_the_log() -> void:
	var simulation: Simulation = _new()
	var start: int = simulation.clock.day_index
	check(WeekPaper.headline(simulation, WeekPaper.facts(simulation, start)).begins_with("A quiet week"), "nothing yet")
	var me: String = simulation.state.main_character_id
	for minute: int in 4 * 1440:
		if minute % 60 == 30:
			for person_id: String in simulation.state.sorted_person_ids():
				if not People.is_family(simulation, person_id) and simulation.give_order(me, {"kind": "talk_to", "other_id": person_id, "approach": "chat"}) == "":
					break
		simulation.tick()
	var week: Dictionary = WeekPaper.facts(simulation, start)
	check(week["talks"] > 0 and not (week["met"] as Array).is_empty(), "talks and meetings are counted")
	check_eq((week["met"] as Array).size(), People.met(simulation).size(), "everyone known was met this week")
	check(WeekPaper.headline(simulation, week).contains(simulation.state.main_character()["given_name"]), "the headline is about her")
	check(not WeekPaper.own_lines(simulation, week).is_empty(), "with something to tell")
	check_eq(WeekPaper.facts(simulation, start + 7)["talks"], 0, "another week is another paper")


func test_you_are_seen_to_walk_and_never_wait_long() -> void:
	var simulation: Simulation = _new()
	var pace: Pace = Pace.new()
	pace.start(simulation)
	pace.choose(simulation, 1)
	var me: Dictionary = simulation.state.main_character()
	check_eq(pace.rate(simulation), 1.0, "a minute a second with nothing going on")
	simulation.give_order(me["id"], {"kind": "eat"})
	simulation.tick()
	check(pace.rate(simulation) > 3.0, "a meal goes by quicker")
	simulation.give_order(me["id"], {"kind": "enter", "place_id": simulation.area.institutions.keys()[0]})
	simulation.clock.minute_of_day = 600
	simulation.give_order(me["id"], {"kind": "enter", "place_id": simulation.area.institutions.keys()[0]})
	simulation.tick()
	check(simulation.trails.has(me["id"]), "on the way to the store")
	var slow: float = pace.rate(simulation)
	check(slow < 0.5, "walking is slow enough to watch (%.2f)" % slow)
	pace.choose(simulation, 2)
	check(pace.rate(simulation) > slow, "and quicker at fast")
