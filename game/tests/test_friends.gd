extends "res://tests/test_case.gd"
## Friendship is the player's (P-064): neighbors greet instead of beginning
## talks, time passed over makes no friends, friends come by, and the one key
## does what is in front of you.

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const Records := preload("res://sim/state/records.gd")
const Skip := preload("res://sim/systems/skip.gd")
const Life := preload("res://sim/systems/life.gd")
const Friends := preload("res://sim/systems/friends.gd")
const Social := preload("res://sim/systems/social.gd")
const WhileAway := preload("res://sim/reports/while_away.gd")
const Story := preload("res://sim/reports/story.gd")
const Choices := preload("res://view/action_choices.gd")
const People := preload("res://view/people.gd")
const AwayPage := preload("res://view/away_page.gd")
const TalkWords := preload("res://view/talk_words.gd")
const LifeWords := preload("res://view/life_words.gd")
const Describe := preload("res://view/describe.gd")

const SCENARIO: String = "maynard_street_spring_1950"


func _new(seed_value: int = 1950) -> Simulation:
	return Simulation.new_game(WorldLoader.load_world(SCENARIO), seed_value)


func _events(simulation: Simulation, type: String) -> Array:
	return simulation.state.event_log.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func _own_talks(simulation: Simulation) -> Array:
	var me: String = simulation.state.main_character_id
	return _events(simulation, "conversation").filter(func(e: Dictionary) -> bool: return e["a"] == me or e["b"] == me)


## A grown-up neighbor made a friend.
func _befriend(simulation: Simulation) -> String:
	var me: String = simulation.state.main_character_id
	for person_id: String in simulation.state.sorted_person_ids():
		if not People.is_family(simulation, person_id) and People.age(simulation, person_id) >= 25 and simulation.state.people[person_id]["workplace_id"] == "":
			simulation.state.add_regard(me, person_id, 40)
			simulation.state.add_regard(person_id, me, 40)
			return person_id
	return ""


## Plans a call for today and puts both where it can happen.
func _call_today(simulation: Simulation, friend_id: String) -> Dictionary:
	simulation.state.friends = {"last_day": -1000, "asked": {}, "told": 0, "errand": {
		"friend_id": friend_id, "kind": "", "favor_id": "", "stage": "later", "at": simulation.clock.minute_of_day}}
	for minute: int in 900:
		simulation.tick()
		if not _events(simulation, "friend_came").is_empty():
			break
	return simulation.state.friends["errand"]


func test_neighbors_greet_and_you_choose() -> void:
	var simulation: Simulation = _new()
	var me: String = simulation.state.main_character_id
	simulation.give_order(me, {"kind": "step_out"})
	for minute: int in 600:
		if minute % 25 == 0:
			simulation.give_order(me, {"kind": "stop"})
		simulation.tick()
	check(_own_talks(simulation).is_empty(), "nobody draws you into a talk")
	var greeted: Array = _events(simulation, "greeted")
	check(not greeted.is_empty(), "but they say hello")
	var last: Dictionary = {}
	for event: Dictionary in greeted:
		var at: int = int(event["day"]) * 1440 + int(event["minute"])
		check(at - int(last.get(event["person_id"], -100000)) >= int(simulation.tuning["talk_cooldown_minutes"]), "not over and over")
		last[event["person_id"]] = at
	check(not simulation.state.have_met(me, greeted[0]["person_id"]), "a hello is not yet a meeting")


func test_time_passed_over_makes_no_friends_and_spoils_none() -> void:
	var simulation: Simulation = _new()
	var me: String = simulation.state.main_character_id
	var friend: String = _befriend(simulation)
	var family: Array = simulation.state.households["mn_hh_01"]["member_ids"].duplicate()
	for week: int in 3:
		Skip.run(simulation, "week")
	check(_own_talks(simulation).size() > 40, "the main character saw people")
	check(People.met(simulation).size() > 5, "and met some")
	for person_id: String in People.met(simulation):
		if person_id == friend:
			check(simulation.state.regard(me, friend) >= 40 and simulation.state.regard(friend, me) >= 40, "a friend is a friend still")
		else:
			check_eq(People.standing(simulation, person_id), "Acquaintance", "%s is no more, and no less, than an acquaintance" % person_id)
	check(not family.is_empty(), "with the family as before")


func test_a_friend_comes_to_the_door_and_can_be_asked_in() -> void:
	var simulation: Simulation = _new()
	var me: String = simulation.state.main_character_id
	var friend: String = _befriend(simulation)
	var errand: Dictionary = _call_today(simulation, friend)
	var came: Array = _events(simulation, "friend_came")
	check_eq(came.size(), 1, "one call")
	if came.is_empty():
		return
	check_eq([came[0]["person_id"], came[0]["missed"], errand["stage"]], [friend, 0, "there"], "at the door, with you at home")
	check(Describe.event(simulation, came[0]).contains(simulation.state.people[friend]["given_name"]), "told by name")
	var near: Dictionary = Choices.nearby(simulation)
	check_eq([near.get("kind", ""), near.get("id", "")], ["person", friend], "the one key answers the door")
	if not simulation.state.life["choice"].is_empty():
		check(not LifeWords.question(simulation)["text"].contains("{"), "a favor names the friend")
		check_eq(simulation.give_order(me, {"kind": "decide", "option": simulation.state.life["choice"]["options"][0]}), "", "and can be granted")
	check_eq(simulation.order_refusal(me, {"kind": "ask_in", "other_id": "mn_p_01"}), "Nobody by that name is at your door.", "only who is there")
	var before: int = simulation.state.regard(friend, me)
	check_eq(simulation.give_order(me, {"kind": "ask_in", "other_id": friend}), "", "asked in")
	simulation.advance_minutes(5)
	check_eq(simulation.state.people[friend]["place_id"], Choices.home_of(simulation), "and in they come")
	simulation.advance_minutes(70)
	check_eq(_events(simulation, "visit_hosted").size(), 1, "for an hour")
	check(simulation.state.regard(friend, me) != before or before == 100, "which counts")


func test_friends_help_when_the_pantry_is_short() -> void:
	var simulation: Simulation = _new()
	var friend: String = _befriend(simulation)
	var ours: Dictionary = simulation.state.households["mn_hh_01"]
	var theirs: Dictionary = simulation.state.households[simulation.state.people[friend]["household_id"]]
	ours["pantry_meals"] = 1
	theirs["pantry_meals"] = 60
	simulation.state.people[simulation.state.main_character_id]["needs"]["hunger"] = 100000
	_call_today(simulation, friend)
	var came: Array = _events(simulation, "friend_came")
	check_eq(came.size(), 1, "a friend came")
	if not came.is_empty():
		check_eq([came[0]["reason"], came[0]["meals"]], ["meals", int(simulation.tuning["help_meals"])], "with meals")
		check(ours["pantry_meals"] >= 1, "now in your pantry")


func test_nobody_comes_without_friends() -> void:
	var simulation: Simulation = _new()
	Skip.run(simulation, "week")
	Skip.run(simulation, "week")
	check(_events(simulation, "friend_came").is_empty() and simulation.state.friends.is_empty(), "nothing and nobody")


func test_friends_come_of_their_own_accord_now_and_then() -> void:
	var simulation: Simulation = _new(7)
	_befriend(simulation)
	for day: int in 28:
		Skip.run(simulation, "tomorrow")
	var came: Array = _events(simulation, "friend_came")
	check(came.size() >= 3 and came.size() <= 14, "a few times a month: %d" % came.size())
	check(came.all(func(e: Dictionary) -> bool: return e["reason"] != "favor"), "no favors while nobody could answer")


func test_each_favor_and_each_friends_answer_works() -> void:
	var simulation: Simulation = _new()
	var me: String = simulation.state.main_character_id
	var friend: String = _befriend(simulation)
	for favor: Dictionary in simulation.world["life"]["favors"]:
		for option: Dictionary in favor["options"]:
			Life.ask_favor(simulation, friend, favor["id"])
			var asked: Dictionary = LifeWords.question(simulation)
			check(not str(asked).contains("{neighbor}"), "%s is worded" % favor["id"])
			check_eq(simulation.give_order(me, {"kind": "decide", "option": option["id"]}), "", "%s: %s" % [favor["id"], option["id"]])
			check(not Describe.event(simulation, simulation.state.event_log[-1]).contains("{"), "and told afterwards")
	var with_friend: int = 0
	for record: Dictionary in simulation.world["life"]["happenings"]:
		for option: Dictionary in record["options"]:
			if option.get("needs", "") != "friend":
				continue
			with_friend += 1
			var regard: int = simulation.state.regard(friend, me)
			Life._ask(simulation, "happening", simulation.state.households["mn_hh_01"]["member_ids"][-1], "", ["friend", record["options"][-1]["id"]], record["options"][-1]["id"], {"happening_id": record["id"], "friend_id": friend})
			check(not str(LifeWords.question(simulation)).contains("{friend}"), "the friend is named")
			simulation.give_order(me, {"kind": "decide", "option": "friend"})
			check(simulation.state.regard(friend, me) >= regard, "and glad to be asked")
	check_eq(with_friend, 3, "three answers need a friend")


func test_a_friend_passes_on_news_once() -> void:
	var simulation: Simulation = _new()
	var me: String = simulation.state.main_character_id
	var friend: String = _befriend(simulation)
	var other: String = ""
	for person_id: String in simulation.state.sorted_person_ids():
		if not People.is_family(simulation, person_id) and simulation.state.people[person_id]["household_id"] != simulation.state.people[friend]["household_id"]:
			other = person_id
	simulation.state.life["ill"][other] = {"until": simulation.clock.day_index + 4, "resting": 1}
	simulation.state.log_event(simulation.clock.day_index, 420, "fell_ill", 1, {"person_id": other, "household_id": simulation.state.people[other]["household_id"], "days": 4, "resting": 1})
	var told: int = simulation.state.event_log[-1]["id"]
	Social._settle(simulation, simulation.state.people[me], simulation.state.people[friend], 10, false, "chat")
	check_eq(simulation.state.event_log[-1].get("told", -1), told, "told")
	var words: String = TalkWords.result(simulation, simulation.state.event_log[-1], "Friend")["text"]
	check(words.contains(simulation.state.people[other]["given_name"]), "in words: %s" % words)
	Social._settle(simulation, simulation.state.people[me], simulation.state.people[friend], 10, false, "chat")
	check(not simulation.state.event_log[-1].has("told"), "and only once")


func test_a_visit_in_progress_is_saved_exactly() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var simulation: Simulation = Simulation.new_game(world, 1950)
	_call_today(simulation, _befriend(simulation))
	check(not simulation.state.greetings.is_empty() and not simulation.state.friends["errand"].is_empty(), "there is something to save")
	var again: Simulation = SaveGame.restore(SaveGame.to_text(simulation), world)["simulation"]
	check_eq(again.state_hash(), simulation.state_hash(), "restored exactly")
	for each: Simulation in [simulation, again]:
		each.advance_minutes(3000)
	check_eq(again.state_hash(), simulation.state_hash(), "and it goes on the same")


func test_the_story_does_not_wait_for_ever() -> void:
	var simulation: Simulation = _new()
	Skip.run(simulation, "tomorrow")
	check_eq(Story.current(simulation.state, simulation.world, simulation.clock)["chapter"], "Settling in", "a night changes nothing")
	Skip.run(simulation, "week")
	var card: Dictionary = Story.current(simulation.state, simulation.world, simulation.clock)
	check_eq(card["chapter"], "Life on the street", "a week passed over closes the chapter")
	check(card["next_id"] != "" and not card["steps"].is_empty(), "with something to do")
	var slow: Simulation = _new()
	slow.advance_minutes(11 * 1440)
	check_eq(Story.current(slow.state, slow.world, slow.clock)["chapter"], "Life on the street", "and so do eleven days")


func test_a_guest_is_not_suggested_again_the_same_evening() -> void:
	var simulation: Simulation = _new()
	var me: String = simulation.state.main_character_id
	var friend: String = _befriend(simulation)
	simulation.advance_minutes(5 * 1440)
	simulation.state.log_event(simulation.clock.day_index - 1, 1200, "visit_hosted", 2, {"person_id": me, "household_id": "mn_hh_01", "guest_id": friend, "host_ids": [me], "minutes": 60})
	var facts: Dictionary = Story._facts(simulation.state, simulation.world, simulation.clock, simulation.state.main_character())
	var over: Dictionary = simulation.world["story"]["suggestions"].filter(func(s: Dictionary) -> bool: return s["id"] == "company_over")[0]
	check(not Story._is_time_for(facts, over), "not the day after")
	facts["today"] += 5
	facts["since"] += 5 * 1440
	check(Story._is_time_for(facts, over), "but a few days later")


func test_away_is_told_in_moments() -> void:
	var simulation: Simulation = _new()
	_befriend(simulation)
	for week: int in 4:
		var skip: Dictionary = Skip.run(simulation, "week")
		var facts: Dictionary = WhileAway.facts(simulation, skip["first_event"], simulation.clock.day_index - 7)
		check(facts["moments"].size() >= 1 and facts["moments"].size() <= 3, "one to three moments")
		var told: String = AwayPage.own_line(simulation, facts)
		check(not told.contains("times and") and not told.contains("{") and not told.contains("%"), told)
	check_eq(AwayPage.own_line(simulation, {"moments": [], "saved_cents": 20}), "One day was much like another.", "a day with nothing in it")


func test_the_one_key_finds_what_is_in_front_of_you() -> void:
	var simulation: Simulation = _new()
	var me: String = simulation.state.main_character_id
	var before: String = simulation.state_hash()
	check(not Choices.nearby(simulation).is_empty(), "at home there is always the family or a pastime")
	check_eq(simulation.state_hash(), before, "looking changes nothing")
	simulation.give_order(me, {"kind": "stand_in", "room_id": "kitchen"})
	check_eq(Choices.nearby(simulation).get("order", {}), {"kind": "eat"}, "breakfast in the kitchen")
	simulation.give_order(me, {"kind": "step_out"})
	for person_id: String in simulation.state.sorted_person_ids():
		if person_id != me and simulation.state.people[person_id]["at"] == Records.AT_OUTSIDE:
			simulation.state.people[person_id]["x"] = 90000
	check_eq(Choices.nearby(simulation).get("order", {}), {"kind": "go_home"}, "home again at your own door")
	for building_id: String in simulation.area.sorted_building_ids():
		if building_id != Choices.home_of(simulation) and simulation.state.household_at(building_id) != "":
			var front: Array = simulation.area.front_of(building_id)
			simulation.state.main_character()["x"] = front[0]
			simulation.state.main_character()["y"] = front[1]
			check_eq(Choices.nearby(simulation).get("kind", ""), "building", "%s: knock" % building_id)
	simulation.state.main_character()["x"] = 80000
	check_eq(Choices.nearby(simulation), {}, "nothing in the middle of nowhere")
