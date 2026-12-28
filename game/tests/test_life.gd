extends "res://tests/test_case.gd"
## Life events, real events and passing over time (docs/YEAR.md). On the
## Maynard St. scenario, which has both; the fixture has neither and must stay
## as it was.

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const DataValidator := preload("res://sim/io/data_validator.gd")
const Life := preload("res://sim/systems/life.gd")
const History := preload("res://sim/systems/history.gd")
const Family := preload("res://sim/family.gd")
const People := preload("res://view/people.gd")
const Economy := preload("res://sim/systems/economy.gd")
const Skip := preload("res://sim/systems/skip.gd")
const Behavior := preload("res://sim/systems/behavior.gd")
const WhileAway := preload("res://sim/reports/while_away.gd")
const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Describe := preload("res://view/describe.gd")
const LifeWords := preload("res://view/life_words.gd")
const NewsPage := preload("res://view/news_page.gd")

const SCENARIO: String = "maynard_street_spring_1950"
const FIXTURE: String = "fixture_street_spring_1950"
const ME: String = "mn_p_02"
const HUSBAND: String = "mn_p_01"
const DAUGHTER: String = "mn_p_03"
const HOME: String = "mn_hh_01"


func _new(seed_value: int = 1950) -> Simulation:
	return Simulation.new_game(WorldLoader.load_world(SCENARIO), seed_value)


func _text(simulation: Simulation) -> String:
	return JSON.stringify(simulation.to_save(), "", true)


func _days(simulation: Simulation, count: int) -> void:
	for minute: int in count * SimDate.MINUTES_PER_DAY:
		simulation.tick()


func _has_fraction(value: Variant) -> bool:
	if value is float:
		return true
	if value is Array:
		return (value as Array).any(_has_fraction)
	if value is Dictionary:
		return (value as Dictionary).values().any(_has_fraction)
	return false


func _events(simulation: Simulation, type: String) -> Array:
	return simulation.state.event_log.filter(func(event: Dictionary) -> bool: return event["type"] == type)


## Puts the clock at the start of a day without living the days between.
func _jump_to(simulation: Simulation, year: int, month: int, day: int, minute: int = 0) -> void:
	simulation.clock.day_index = SimDate.to_day_index(year, month, day)
	simulation.clock.minute_of_day = minute


# --- The fixture is untouched --------------------------------------------------

func test_the_fixture_has_no_life_events_and_no_news() -> void:
	var simulation: Simulation = Simulation.new_game(WorldLoader.load_world(FIXTURE), 1950)
	_days(simulation, 2)
	check(simulation.state.life.is_empty(), "no life state on the fixture")
	check(not simulation.to_save().has("life") and not simulation.to_save().get("state", {}).has("life"), "and nothing about it in a save")
	check_eq(_events(simulation, "news").size(), 0, "no real news on a fictional street")


# --- Passing over time -----------------------------------------------------------

func test_tomorrow_ends_as_the_main_character_gets_up() -> void:
	var simulation: Simulation = _new()
	var first: int = simulation.clock.day_index
	Skip.run(simulation, "tomorrow")
	check_eq(simulation.clock.day_index, first + 1, "the next day")
	check_eq(simulation.clock.minute_of_day, 420, "at getting-up time")
	check(not simulation.state.living_on, "the player decides again")


func test_a_skip_simulates_every_minute_and_saves_exactly_partway() -> void:
	var one: Simulation = _new()
	var skip: Dictionary = Skip.begin(one, "tomorrow")
	for minute: int in 500:
		Skip.step(one, skip)
	var saved: String = SaveGame.to_text(one)
	var restored: Dictionary = SaveGame.restore(saved, WorldLoader.load_world(SCENARIO))
	check(str(restored.get("error", "")) == "", "the save loads: %s" % restored.get("error", ""))
	var other: Simulation = restored["simulation"]
	check(other.state.living_on, "still living on")
	for minute: int in 700:
		one.tick()
		other.tick()
	check_eq(_text(other), _text(one), "both go on alike")


func test_next_event_stops_for_the_news() -> void:
	var simulation: Simulation = _new()
	var skip: Dictionary = Skip.run(simulation, "event")
	check_eq(simulation.state.event_log[skip["found"]]["type"], "news", "the first thing to happen is in the news")
	check_eq(simulation.clock.day_index, SimDate.to_day_index(1950, 4, 5), "on the day it is shown")
	var facts: Dictionary = WhileAway.facts(simulation, skip["first_event"], SimDate.to_day_index(1950, 4, 3))
	check(not facts["moments"].is_empty(), "there is something to tell of the days between")


func test_a_family_choice_ends_a_skip() -> void:
	var simulation: Simulation = _new()
	check(Skip.ends_skip(simulation, "week", {"type": "choice", "person_id": DAUGHTER}), "the family's")
	check(not Skip.ends_skip(simulation, "week", {"type": "born", "person_id": "mn_p_09"}), "a neighbor's does not end a week")
	check(Skip.ends_skip(simulation, "event", {"type": "born", "person_id": "mn_p_09"}), "but is something happening")


# --- Choices -------------------------------------------------------------------------

func test_a_choice_waits_and_settles_by_itself() -> void:
	var simulation: Simulation = _new()
	Life._ask(simulation, "better_job", HUSBAND, "", ["take", "stay"], "stay")
	var wage: int = simulation.state.people[HUSBAND]["daily_wage_cents"]
	check(simulation.order_refusal(ME, {"kind": "decide", "option": "nonsense"}) != "", "only the choices there are")
	_days(simulation, 1)
	check(simulation.state.life["choice"].is_empty(), "settled by the next day")
	check_eq(simulation.state.people[HUSBAND]["daily_wage_cents"], wage, "nothing changed unasked")


func test_a_better_job_pays_more() -> void:
	var simulation: Simulation = _new()
	var wage: int = simulation.state.people[HUSBAND]["daily_wage_cents"]
	Life._ask(simulation, "better_job", HUSBAND, "", ["take", "stay"], "stay")
	Life.decide(simulation, "take")
	check_eq(simulation.state.people[HUSBAND]["daily_wage_cents"], wage + int(simulation.tuning["raise_cents"]), "the raise")


func test_nothing_can_be_bought_without_the_money() -> void:
	var simulation: Simulation = _new()
	simulation.state.households[HOME]["funds_cents"] = 0
	for record: Dictionary in simulation.world["life"]["happenings"]:
		for option: Dictionary in record["options"]:
			Life._ask(simulation, "happening", DAUGHTER, HUSBAND, ["x", option["id"]], "x", {"happening_id": record["id"]})
			var costs: bool = int(option["effects"].get("money", 0)) < 0
			check_eq(Life.decide_refusal(simulation, option["id"]) != "", costs, "%s: %s" % [record["id"], option["id"]])


func test_every_happening_can_be_declined_for_free_and_is_worded() -> void:
	var simulation: Simulation = _new()
	for record: Dictionary in simulation.world["life"]["happenings"]:
		var last: Dictionary = record["options"][-1]
		check(int(last["effects"].get("money", 0)) >= 0, "%s: the answer given for you costs nothing" % record["id"])
		for option: Dictionary in record["options"]:
			var choice: Dictionary = {"happening_id": record["id"], "person_id": DAUGHTER, "other_id": "mn_p_09"}
			for text: String in [record["text"], option["label"], option["hint"], option["after"]]:
				check(not LifeWords.fill(simulation, choice, text).contains("{"), "%s: every name is filled in" % record["id"])


func test_every_kind_of_choice_has_words_for_its_answers() -> void:
	var simulation: Simulation = _new()
	for asked: Array in [
		["ill", ME, "", ["rest", "carry_on"]], ["better_job", HUSBAND, "", ["take", "stay"]], ["short_hours", ME, "", ["accept", "leave"]],
		["baby", ME, HUSBAND, ["yes", "not_now"]], ["court", DAUGHTER, "mn_p_09", ["yes", "no"]], ["marry", DAUGHTER, "mn_p_09", ["yes", "own_home", "wait"]],
		["name_baby", DAUGHTER, ME, ["Ann", "Ruth"]],
	]:
		Life._ask(simulation, asked[0], asked[1], asked[2], asked[3], asked[3][0])
		var question: Dictionary = LifeWords.question(simulation)
		check(question["title"] != "" and question["text"] != "", "%s is put in words" % asked[0])
		for answer: Array in question["answers"]:
			check(asked[0] == "name_baby" or answer[1] != answer[0], "%s: %s is worded" % [asked[0], answer[0]])


# --- Illness, work, babies, moving ------------------------------------------------------

func test_resting_keeps_someone_home_and_they_recover() -> void:
	var simulation: Simulation = _new()
	Life._fall_ill(simulation, HUSBAND, 2, true)
	check(not Behavior.plan_today(simulation, simulation.state.people[HUSBAND]).has("away"), "no work today")
	_days(simulation, 3)
	check(not Life.is_ill(simulation, HUSBAND), "well again")
	check_eq(_events(simulation, "got_better").size(), 1, "and it was noted")


func test_a_household_that_leaves_is_gone_but_remembered() -> void:
	var simulation: Simulation = _new()
	var leaving: String = Life._could_leave(simulation)[0]
	var members: Array = simulation.state.households[leaving]["member_ids"].duplicate()
	var home: String = simulation.state.households[leaving]["home_id"]
	Life._take_away(simulation, leaving, true)
	check(not simulation.state.sorted_household_ids().has(leaving), "off the street")
	for member_id: String in members:
		check(not simulation.state.sorted_person_ids().has(member_id) and simulation.state.people.has(member_id), "gone, their record kept")
	_days(simulation, 1)
	for event: Dictionary in simulation.state.event_log:
		check(event["type"] == "main_did" or Describe.event(simulation, event) != "", "every event can still be told")
	simulation.clock.day_index += 40
	Life._arrivals(simulation, simulation.rng.stream("life"))
	var new_home: Array = simulation.state.sorted_household_ids().filter(func(id: String) -> bool: return simulation.state.households[id]["home_id"] == home)
	check_eq(new_home.size(), 1, "someone new moves in")
	_days(simulation, 1)


func test_a_baby_joins_the_family() -> void:
	var simulation: Simulation = _new()
	var before: int = simulation.state.households[HOME]["member_ids"].size()
	simulation.state.life["expecting"] = {ME: {"other_id": HUSBAND, "due": simulation.clock.day_index}}
	Life._births(simulation, simulation.rng.stream("life"))
	check_eq(simulation.state.households[HOME]["member_ids"].size(), before + 1, "one more at home")
	check_eq(simulation.state.life["choice"]["kind"], "name_baby", "and a name to choose")
	var name_chosen: String = simulation.state.life["choice"]["options"][1]
	var baby: String = simulation.state.life["choice"]["person_id"]
	Life.decide(simulation, name_chosen)
	check_eq(simulation.state.people[baby]["given_name"], name_chosen, "the name chosen")
	_days(simulation, 2)
	check(not _has_fraction(simulation.to_save()), "whole numbers only")


func test_nobody_dies() -> void:
	for text: String in ["life.gd", "history.gd"]:
		check(not FileAccess.get_file_as_string("res://sim/systems/" + text).contains("\"died\""), text + " has no deaths")


# --- Real events ------------------------------------------------------------------------------

func test_a_holiday_is_paid_and_the_store_stays_open() -> void:
	var simulation: Simulation = _new()
	_jump_to(simulation, 1950, 5, 30)
	var worker: Dictionary = simulation.state.people[HUSBAND]
	check(not Behavior.plan_today(simulation, worker).has("away"), "Memorial Day at home")
	check_eq(Life.excused(simulation, worker, simulation.clock.day_index), "holiday", "and not lost pay")
	_jump_to(simulation, 1950, 5, 31)
	check(Behavior.plan_today(simulation, worker).has("away"), "work the day after")


func test_the_storm_keeps_neighbors_in_and_the_blackout_has_its_hours() -> void:
	var simulation: Simulation = _new()
	_jump_to(simulation, 1950, 11, 25, 900)
	check(History.is_now(simulation, "stay_in"), "the great storm")
	_jump_to(simulation, 1950, 11, 19, 1110)
	check(History.is_now(simulation, "lights_out"), "the lights are out")
	simulation.clock.minute_of_day = 1300
	check(not History.is_now(simulation, "lights_out"), "and on again")


func test_news_is_not_talked_about_before_it_happens() -> void:
	var simulation: Simulation = _new()
	var two: Array = [simulation.state.people[ME], simulation.state.people[HUSBAND]]
	for minute: int in 400:
		check_eq(History.topic(simulation, two[0], two[1]), "", "nothing in the news on moving-in day")
	_days(simulation, 4)
	for event: Dictionary in _events(simulation, "conversation"):
		if event.has("topic"):
			check(int(event["day"]) >= int(History.event_by_id(simulation.world, event["topic"])["shown_day"]), "only once it is known")


func test_every_real_event_says_where_it_comes_from() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	check(world["timeline"].size() >= 20, "a year of news")
	for event: Dictionary in world["timeline"]:
		for source: Dictionary in event["provenance"]["sources"]:
			check(NewsPage.SOURCE_NAMES.has(source["source_id"]), "%s: %s has a name a reader knows" % [event["id"], source["source_id"]])
		check(event["provenance"]["status"] != "verified", "%s waits for a person to read its source" % event["id"])


func test_the_validator_refuses_unsound_events() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var good: Dictionary = {}
	for event: Dictionary in world["timeline"]:
		if event["id"] == "tl_smoke_1950":
			good = event
	check_eq(DataValidator._validate_timeline_event(good, "x").size(), 0, "the record as it is")
	var early: Dictionary = good.duplicate(true)
	early["shown_on"] = "1950-09-01"
	check(DataValidator._validate_timeline_event(early, "x").size() > 0, "shown before it happened")
	var claimed: Dictionary = good.duplicate(true)
	claimed["field_provenance"]["effects"]["status"] = "probable"
	check(DataValidator._validate_timeline_event(claimed, "x").size() > 0, "an effect passed off as fact")
	check(DataValidator._validate_happening({"title": "a", "text": "b", "options": []}, "x").size() > 0, "a choice without choices")


# --- A long stretch ----------------------------------------------------------------------------

func test_weeks_with_life_events_are_reproducible_and_save_exactly() -> void:
	var runs: Array[String] = []
	var kept: String = ""
	for run: int in 2:
		var simulation: Simulation = _new(7)
		# Sooner and oftener than in play, so that much happens in a few days.
		for name: String in ["illness_per_mille", "layoff_per_mille", "raise_per_mille", "court_per_mille", "expect_per_mille", "move_per_mille", "family_choice_per_mille"]:
			simulation.tuning[name] = 700
		for change: Array in [["life_quiet_days", 0], ["move_notice_days", 1], ["vacant_min_days", 1], ["vacant_max_days", 1], ["family_choice_gap_days", 1]]:
			simulation.tuning[change[0]] = change[1]
		_days(simulation, 6)
		if run == 0:
			kept = SaveGame.to_text(simulation)
		runs.append(_text(simulation))
		check(simulation.state.event_log.any(func(e: Dictionary) -> bool: return e["type"] == "new_neighbors"), "someone moved in")
	check_eq(runs[1], runs[0], "the same seed gives the same lives")
	var restored: Simulation = SaveGame.restore(kept, WorldLoader.load_world(SCENARIO))["simulation"]
	check_eq(_text(restored), runs[0], "saved and loaded without loss")
	check(not _has_fraction(restored.to_save()), "whole numbers only")
	for event: Dictionary in restored.state.event_log:
		check(event["type"] == "main_did" or Describe.event(restored, event) != "", "%s can be told" % event["type"])


# --- Bills ----------------------------------------------------------------------------------------

func test_bills_come_on_mondays_and_only_where_asked_for() -> void:
	var simulation: Simulation = _new()
	_jump_to(simulation, 1950, 5, 1)
	var home: Dictionary = simulation.state.households[HOME]
	home["funds_cents"] = 10000
	Economy._collect_bills(simulation)
	var paid: Array = _events(simulation, "bill_paid").filter(func(e: Dictionary) -> bool: return e["household_id"] == HOME)
	check_eq(paid.map(func(e: Dictionary) -> String: return e["bill"]), ["heating", "clothes"], "both on the first Monday of a month")
	check_eq(10000 - int(home["funds_cents"]), int(paid[0]["paid_cents"]) + int(paid[1]["paid_cents"]), "and the money is gone")
	for event: Dictionary in paid:
		check(Describe.event(simulation, event) != "", "told in words")
	_jump_to(simulation, 1950, 5, 8)
	Economy._collect_bills(simulation)
	check_eq(_events(simulation, "bill_paid").filter(func(e: Dictionary) -> bool: return e["household_id"] == HOME).size(), 3, "heating alone the week after")
	check(Economy.heating_cents(simulation.tuning, 1) > Economy.heating_cents(simulation.tuning, 7), "dearer in winter")
	check(not WorldLoader.load_world(FIXTURE)["scenario"].get("household_bills", false), "none on the fixture")


func test_bills_never_take_the_rent_or_go_below_nothing() -> void:
	var simulation: Simulation = _new()
	_jump_to(simulation, 1950, 12, 4)
	var home: Dictionary = simulation.state.households[HOME]
	home["funds_cents"] = 300
	var fun: int = simulation.state.people[ME]["needs"]["fun"]
	Economy._collect_bills(simulation)
	check_eq(home["funds_cents"], 0, "all there was")
	check(int(simulation.state.people[ME]["needs"]["fun"]) < fun, "a chilly house")
	home["funds_cents"] = 2000
	check_eq(Economy.clothes_cents(simulation, home), 0, "clothes wait until rent and food are safe")


# --- Couples of every kind (D-112) ------------------------------------------------------------------

func test_two_women_court_marry_and_live_together_like_anyone() -> void:
	var simulation: Simulation = _new()
	simulation.tuning["court_age_gap"] = 60
	var pairs: Array = []
	for one: String in simulation.state.sorted_person_ids():
		for two: String in simulation.state.sorted_person_ids():
			if one < two:
				simulation.state.add_regard(one, two, 60)
				simulation.state.add_regard(two, one, 60)
	pairs = Life._could_court(simulation, false, true)
	check(not pairs.is_empty(), "there are pairs to be had")
	for pair: Array in pairs:
		check_eq(simulation.state.people[pair[0]]["sex"], simulation.state.people[pair[1]]["sex"], "alike")
	for pair: Array in Life._could_court(simulation, false, false):
		check(simulation.state.people[pair[0]]["sex"] != simulation.state.people[pair[1]]["sex"], "or not")
	var a: String = pairs[0][0]
	var b: String = pairs[0][1]
	Life._begin_courting(simulation, a, b)
	var key: String = Records.relationship_key(a, b)
	Life._engage(simulation, key, true)
	simulation.clock.day_index = simulation.state.life["courting"][key]["wedding_day"]
	Life._weddings(simulation)
	check_eq(simulation.state.life["partners"][a], b, "married")
	check_eq(simulation.state.people[a]["household_id"], simulation.state.people[b]["household_id"], "under one roof")
	check(Life.adopts(simulation, a), "and would adopt")
	for event: Dictionary in simulation.state.event_log:
		check(Describe.event(simulation, event) != "", "told like any other")


func test_a_couple_of_the_players_own_can_adopt() -> void:
	var simulation: Simulation = _new()
	simulation.state.people[HUSBAND]["sex"] = "female"
	simulation.state.people[HUSBAND]["birth_day"] = simulation.state.people[ME]["birth_day"]
	var able: Array[String] = Life._could_expect(simulation, true)
	check_eq(able, [HUSBAND] as Array[String], "one of the two stands for both")
	Life._ask(simulation, "baby", able[0], ME, ["yes", "not_now"], "not_now")
	check(LifeWords.question(simulation)["text"].contains("adopting"), "asked in the right words")
	Life.decide(simulation, "yes")
	check(LifeWords.now(simulation, ME).begins_with("adopting"), "and said of them")
	simulation.clock.day_index = simulation.state.life["expecting"][HUSBAND]["due"]
	Life._births(simulation, simulation.rng.stream("life"))
	var baby: String = simulation.state.life["choice"]["person_id"]
	check_eq(simulation.state.people[baby]["role"], "child", "their own child")
	check(LifeWords.question(simulation)["text"].begins_with("You and "), "theirs together")
	check(Describe.event(simulation, _events(simulation, "born")[0]).contains("was adopted by"), "and told so")


func test_a_family_may_be_made_with_two_women_or_two_men() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var family: Dictionary = Family.default_family(world)
	for member: Dictionary in family["members"]:
		if member["role"] == "spouse":
			member["sex"] = family["members"][0]["sex"]
	check_eq(Family.problems(family, world).size(), 0, "nothing against it")
	var simulation: Simulation = Simulation.new_game(Family.apply(world, family), 1950)
	var me: String = simulation.state.main_character_id
	check(simulation.state.life["partners"].has(me) and Life.adopts(simulation, me), "a couple from the start")
	check(People.relation(simulation, simulation.state.life["partners"][me]) == "your wife", "and called so")
