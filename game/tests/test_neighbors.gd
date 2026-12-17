extends "res://tests/test_case.gd"
## M1-C "Neighbors who matter": relationships steer everyday choices (D-060)
## and a game's first day gets its birthdays (D-064). Fixed seeds, fixture.

const SimDate := preload("res://sim/clock/sim_date.gd")
const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const Records := preload("res://sim/state/records.gd")
const Behavior := preload("res://sim/systems/behavior.gd")
const Social := preload("res://sim/systems/social.gd")
const Describe := preload("res://view/describe.gd")

const SCENARIO: String = "fixture_street_spring_1950"
const DAY: int = 1440


func _new(seed_value: int = 1950) -> Simulation:
	return Simulation.new_game(WorldLoader.load_world(SCENARIO), seed_value)


## Sets both regards between two people.
func _set_regard(simulation: Simulation, a: String, b: String, regard: int) -> void:
	var record: Dictionary = simulation.state.relationship(a, b)
	record["a_to_b"] = regard
	record["b_to_a"] = regard
	record["familiarity"] = maxi(record["familiarity"], 1)


## Puts a person outdoors at a point, sitting out (started, long).
func _sit_out_at(simulation: Simulation, person_id: String, place_id: String, point: Array) -> void:
	var person: Dictionary = simulation.state.people[person_id]
	var action: Dictionary = Records.new_action("sit_out", "idle", Records.AT_OUTSIDE, place_id)
	action["routed"] = true
	action["started"] = true
	action["ends_at"] = simulation.clock.abs_minute() + 600
	action["tx"] = point[0]
	action["ty"] = point[1]
	person["action"] = action
	person["at"] = Records.AT_OUTSIDE
	person["place_id"] = ""
	person["x"] = point[0]
	person["y"] = point[1]


func test_regard_words_are_shared_tuning() -> void:
	var tuning: Dictionary = _new().tuning
	check_eq(int(tuning["regard_friend"]), 20, "Friend at 20 (D-060)")
	check_eq(int(tuning["regard_friendly"]), 8, "Friendly at 8")
	check_eq(int(tuning["regard_unfriendly"]), -10, "Unfriendly at -10")
	check_eq(Describe.relationship_word(tuning, true, 20, 25), "Friend", "the view's word uses the same threshold")
	check_eq(Describe.relationship_word(tuning, true, 19, 25), "Friendly", "one short is Friendly")
	check_eq(Describe.relationship_word(tuning, true, 8, 8), "Friendly", "8 each way is Friendly")
	check_eq(Describe.relationship_word(tuning, true, -10, 5), "Unfriendly", "-10 one way is Unfriendly")
	check_eq(Describe.relationship_word(tuning, true, -1, 5), "Cool", "below zero is Cool")
	check_eq(Describe.relationship_word(tuning, false, 0, 0), "Stranger", "not met")
	var changed: Dictionary = tuning.duplicate()
	changed["regard_friend"] = 30
	check_eq(Describe.relationship_word(changed, true, 25, 25), "Friendly", "and follows the tuning when it changes")


func test_mutual_regard_is_the_lower_side_and_creates_nothing() -> void:
	var simulation: Simulation = _new()
	var before: int = simulation.state.relationships.size()
	check_eq(simulation.state.mutual_regard("fx_p_01", "fx_p_05"), 0, "strangers stand at 0")
	check_eq(simulation.state.relationships.size(), before, "asking creates no record")
	var record: Dictionary = simulation.state.relationship("fx_p_01", "fx_p_05")
	record["a_to_b"] = 30
	record["b_to_a"] = 12
	check_eq(simulation.state.mutual_regard("fx_p_05", "fx_p_01"), 12, "the lower of the two, either way round")


## Calling at a neighbor's: weight 10 + best mutual regard (0..60).
func test_friends_are_called_on_far_more_than_strangers() -> void:
	var simulation: Simulation = _new()
	var caller: Dictionary = simulation.state.people["fx_p_01"]
	_set_regard(simulation, "fx_p_01", "fx_p_14", 60)  # a Fivesmith
	_set_regard(simulation, "fx_p_01", "fx_p_06", -40)  # a Twoson: counted as 0, still visited sometimes
	var generator: RandomNumberGenerator = simulation.rng.stream("behavior")
	var counts: Dictionary = {}
	for i: int in 2000:
		var visit: Dictionary = Behavior._visit(simulation, caller, generator)
		counts[visit["place_id"]] = int(counts.get(visit["place_id"], 0)) + 1
	var friend_home: String = simulation.state.households["fx_hh_5"]["home_id"]
	var friend_calls: int = counts.get(friend_home, 0)
	# Expected shares: 70 of 100 for the friends, 10 of 100 for each other household.
	check(friend_calls > 1250 and friend_calls < 1550, "the friend's home takes about 70%% of calls (%d of 2000)" % friend_calls)
	for household_id: String in ["fx_hh_2", "fx_hh_3", "fx_hh_4"]:
		var calls: int = counts.get(simulation.state.households[household_id]["home_id"], 0)
		check(calls > 120 and calls < 290, "%s is still called on now and then (%d of 2000)" % [household_id, calls])
	check(not counts.has(simulation.state.households["fx_hh_1"]["home_id"]), "nobody calls at their own home")


## Over a fixed-seed fortnight, households paired off as friends call on
## their friends' home more often than on all the others put together, where
## an even choice among the four other households would give it a quarter.
func test_friends_seek_each_other_over_a_fortnight() -> void:
	var simulation: Simulation = _new()
	var friends_of: Dictionary = {"fx_hh_1": "fx_hh_5", "fx_hh_5": "fx_hh_1", "fx_hh_2": "fx_hh_3", "fx_hh_3": "fx_hh_2"}
	for pair: Array in [["fx_hh_1", "fx_hh_5"], ["fx_hh_2", "fx_hh_3"]]:
		for a: String in simulation.state.households[pair[0]]["member_ids"]:
			for b: String in simulation.state.households[pair[1]]["member_ids"]:
				_set_regard(simulation, a, b, 60)
	var to_friends: int = 0
	var to_others: int = 0
	var seen: Dictionary = {}
	for minute: int in 14 * DAY:
		simulation.tick()
		for person_id: String in simulation.state.sorted_person_ids():
			var person: Dictionary = simulation.state.people[person_id]
			var action: Dictionary = person["action"]
			if action.is_empty() or action["kind"] != "visit" or not friends_of.has(person["household_id"]):
				continue
			if seen.has(person_id) and is_same(seen[person_id], action):
				continue
			seen[person_id] = action
			if action["place_id"] == simulation.state.households[friends_of[person["household_id"]]]["home_id"]:
				to_friends += 1
			else:
				to_others += 1
	check(to_friends + to_others >= 20, "there were calls enough to judge (%d)" % (to_friends + to_others))
	check(to_friends > to_others, "friends' homes took most calls (%d against %d to the other three households)" % [to_friends, to_others])


## Talking in the street: +1 point per 10 mutual regard (at most +6), halved below 0.
func test_street_talk_chance_follows_regard() -> void:
	var simulation: Simulation = _new()
	_set_regard(simulation, "fx_p_01", "fx_p_05", 35)
	check_eq(Social.street_talk_chance(simulation, 10, "fx_p_01", "fx_p_05"), 13, "35 mutual regard adds 3")
	_set_regard(simulation, "fx_p_01", "fx_p_05", 100)
	check_eq(Social.street_talk_chance(simulation, 10, "fx_p_01", "fx_p_05"), 16, "never more than +6")
	_set_regard(simulation, "fx_p_01", "fx_p_05", -1)
	check_eq(Social.street_talk_chance(simulation, 10, "fx_p_01", "fx_p_05"), 5, "halved below zero")
	check_eq(Social.street_talk_chance(simulation, 10, "fx_p_01", "fx_p_08"), 10, "strangers keep the usual chance")


func _street_talks(regard: int) -> int:
	var simulation: Simulation = _new(77)
	if regard != 0:
		_set_regard(simulation, "fx_p_01", "fx_p_05", regard)
	var front: Array = simulation.area.front_of("fx_bd_1")
	var talks: int = 0
	for trial: int in 1500:
		_sit_out_at(simulation, "fx_p_01", "fx_bd_1", front)
		_sit_out_at(simulation, "fx_p_05", "fx_bd_1", [int(front[0]) + 40, front[1]])
		Social._street_meetings(simulation)
		if simulation.state.people["fx_p_01"]["action"]["kind"] == "talk":
			talks += 1
	return talks


func test_a_disliked_pair_talks_less_and_friends_more() -> void:
	var disliked: int = _street_talks(-20)
	var strangers: int = _street_talks(0)
	var friends: int = _street_talks(60)
	check(disliked * 4 < strangers * 3, "a disliked pair falls into talk less often (%d against %d)" % [disliked, strangers])
	check(friends * 4 > strangers * 5, "friends fall into talk more often (%d against %d)" % [friends, strangers])
	check(_street_talks(-31) == 0, "below the avoidance line they do not talk at all")


func test_sitting_out_with_a_friend() -> void:
	var simulation: Simulation = _new()
	var friend_home: String = simulation.state.households["fx_hh_2"]["home_id"]
	var friend_front: Array = simulation.area.front_of(friend_home)
	_sit_out_at(simulation, "fx_p_05", friend_home, friend_front)
	simulation.state.people["fx_p_05"]["action"]["place_id"] = friend_home
	var person: Dictionary = simulation.state.people["fx_p_01"]
	var home: String = simulation.state.households["fx_hh_1"]["home_id"]
	var generator: RandomNumberGenerator = simulation.rng.stream("behavior")
	var with_friend: int = 0
	for i: int in 1000:
		if Behavior._sit_out(simulation, person, home, "idle", generator)["place_id"] == friend_home:
			with_friend += 1
	check_eq(with_friend, 0, "an acquaintance sitting out is not joined")
	_set_regard(simulation, "fx_p_01", "fx_p_05", 25)
	var sample: Dictionary = {}
	for i: int in 1000:
		var action: Dictionary = Behavior._sit_out(simulation, person, home, "idle", generator)
		if action["place_id"] == friend_home:
			with_friend += 1
			sample = action
	check(with_friend > 240 and with_friend < 360, "a Friend sitting out is joined about 30%% of the time (%d of 1000)" % with_friend)
	check_eq(sample.get("other_id", ""), "fx_p_05", "sitting out with that Friend")
	check(Records.AT_OUTSIDE == sample.get("where", ""), "outdoors")
	simulation.state.people["fx_p_05"]["action"]["place_id"] = home  # sitting out somewhere other than at home
	with_friend = 0
	for i: int in 300:
		if Behavior._sit_out(simulation, person, home, "idle", generator)["other_id"] != "":
			with_friend += 1
	check_eq(with_friend, 0, "only a Friend outdoors at their own home is joined")


## D-064: a birthday on the day a game starts is logged; wages and rent are not run.
func test_a_birthday_on_the_first_day_is_logged() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var start: String = world["scenario"]["start_date"]
	for source: Dictionary in world["persons"]:
		if source["id"] == "fx_p_03":
			source["birth_date"] = "1941" + start.substr(4)
	var simulation: Simulation = Simulation.new_game(world, 1950)
	check(simulation.clock.minute_of_day > 0, "the scenario starts after midnight")
	var birthdays: Array = []
	for event: Dictionary in simulation.state.event_log:
		if event["type"] == "birthday":
			birthdays.append(event)
	check_eq(birthdays.size(), 1, "the starting day's birthday is logged at new game")
	if birthdays.size() == 1:
		check_eq(birthdays[0]["person_id"], "fx_p_03", "for the right person")
		check_eq(birthdays[0]["day"], simulation.clock.day_index, "on the starting day")
	for event: Dictionary in simulation.state.event_log:
		check(event["type"] == "birthday", "nothing but birthdays at new game (found %s)" % event["type"])
	simulation.advance_minutes(DAY)
	var count: int = 0
	for event: Dictionary in simulation.state.event_log:
		if event["type"] == "birthday" and event["person_id"] == "fx_p_03":
			count += 1
	check_eq(count, 1, "and only once")


func test_the_fixture_has_no_first_day_birthday_and_week_one_no_rent() -> void:
	var simulation: Simulation = _new()
	check_eq(simulation.state.event_log.size(), 0, "the fixture starts with an empty log")
	simulation.advance_minutes(7 * DAY - simulation.clock.minute_of_day - 1)  # to Sunday 23:59
	for event: Dictionary in simulation.state.event_log:
		check(event["type"] != "rent_paid", "no rent in week one (D-056)")


func test_a_midnight_start_does_not_count_birthdays_twice() -> void:
	var simulation: Simulation = Simulation.new_game(WorldLoader.load_world(SCENARIO), 1950, 0, 0)
	simulation.advance_minutes(1)
	var count: int = 0
	for event: Dictionary in simulation.state.event_log:
		if event["type"] == "birthday":
			count += 1
	check_eq(count, 1, "one birthday on 1 January 1950 (fx_p_05), logged once")


# --- Children of friendly households play together (D-061) -------------------

## Makes every adult pair of two households stand at the given regard.
func _households_at(simulation: Simulation, household_a: String, household_b: String, regard: int) -> void:
	for a: String in simulation.state.households[household_a]["member_ids"]:
		for b: String in simulation.state.households[household_b]["member_ids"]:
			if Behavior.is_adult(simulation, simulation.state.people[a]) and Behavior.is_adult(simulation, simulation.state.people[b]):
				_set_regard(simulation, a, b, regard)


## Puts a child out front of their own home, playing.
func _playing_at_home(simulation: Simulation, person_id: String) -> void:
	var person: Dictionary = simulation.state.people[person_id]
	var home: String = simulation.state.households[person["household_id"]]["home_id"]
	_sit_out_at(simulation, person_id, home, simulation.area.front_of(home))
	person["action"]["kind"] = "play"
	person["action"]["place_id"] = home


## Runs to Saturday 10:00 of the first week: no school, children about.
func _to_saturday_morning(simulation: Simulation) -> void:
	simulation.advance_minutes(5 * DAY + 10 * 60 - simulation.clock.minute_of_day)


func _play_events(simulation: Simulation) -> Array:
	var found: Array = []
	for event: Dictionary in simulation.state.event_log:
		if event["type"] == "conversation" and event.get("play", false):
			found.append(event)
	return found


func test_households_standing_counts_adults_only() -> void:
	var simulation: Simulation = _new()
	check_eq(Behavior.households_standing(simulation, "fx_hh_1", "fx_hh_5"), 0, "households whose adults have not met stand at 0")
	_set_regard(simulation, "fx_p_03", "fx_p_17", 50)  # two children
	check_eq(Behavior.households_standing(simulation, "fx_hh_1", "fx_hh_5"), 0, "children's friendships do not count")
	_set_regard(simulation, "fx_p_01", "fx_p_14", 9)
	_set_regard(simulation, "fx_p_02", "fx_p_13", -5)
	check_eq(Behavior.households_standing(simulation, "fx_hh_1", "fx_hh_5"), 9, "the best adult pair decides")


func test_a_child_joins_a_friendly_households_child() -> void:
	var simulation: Simulation = _new()
	_to_saturday_morning(simulation)
	var joiner: Dictionary = simulation.state.people["fx_p_03"]  # an Oneworth child
	var home: String = simulation.state.households["fx_hh_1"]["home_id"]
	_playing_at_home(simulation, "fx_p_17")  # a Fivesmith child
	var friend_home: String = simulation.state.households["fx_hh_5"]["home_id"]
	var generator: RandomNumberGenerator = simulation.rng.stream("behavior")
	var joined: int = 0
	for i: int in 500:
		if Behavior._amusement(simulation, joiner, home, generator)["place_id"] == friend_home:
			joined += 1
	check_eq(joined, 0, "a child of a household that is not Friendly is not joined")
	_households_at(simulation, "fx_hh_1", "fx_hh_5", 8)
	var sample: Dictionary = {}
	for i: int in 1000:
		var play: Dictionary = Behavior._amusement(simulation, joiner, home, generator)
		if play["place_id"] == friend_home:
			joined += 1
			sample = play
	check(joined > 540 and joined < 660, "with the households Friendly, about 60%% go and join (%d of 1000)" % joined)
	check_eq(sample.get("kind", ""), "play", "to play")
	check_eq(sample.get("other_id", ""), "fx_p_17", "beside that child")
	_households_at(simulation, "fx_hh_1", "fx_hh_5", 0)
	_set_regard(simulation, "fx_p_03", "fx_p_17", 20)
	joined = 0
	for i: int in 300:
		if Behavior._amusement(simulation, joiner, home, generator)["place_id"] == friend_home:
			joined += 1
	check(joined > 100, "a child they count as a Friend is joined too (%d of 300)" % joined)


func test_playing_side_by_side_is_company_and_changes_regard() -> void:
	var simulation: Simulation = _new()
	_to_saturday_morning(simulation)
	_playing_at_home(simulation, "fx_p_17")
	var joiner: Dictionary = simulation.state.people["fx_p_03"]
	var host: Dictionary = simulation.state.people["fx_p_17"]
	var friend_home: String = simulation.state.households["fx_hh_5"]["home_id"]
	var play: Dictionary = Records.new_action("play", "need", Records.AT_OUTSIDE, friend_home)
	play["other_id"] = "fx_p_17"
	play["minutes"] = 30
	var front: Array = simulation.area.front_of(friend_home)
	play["tx"] = int(front[0]) + 48
	play["ty"] = front[1]
	joiner["action"] = play
	joiner["needs"]["company"] = 30000
	host["needs"]["company"] = 30000
	var arrived: bool = false
	for minute: int in 120:
		simulation.tick()
		if joiner["action"].get("kind", "") == "play_together":
			arrived = true
			break
	check(arrived, "the child walks over and the two play together")
	check_eq(host["action"].get("kind", ""), "play_together", "both of them")
	check_eq(host["action"].get("other_id", ""), "fx_p_03", "with each other")
	simulation.advance_minutes(10)
	check(joiner["needs"]["company"] > 30000 and host["needs"]["company"] > 30000, "playing side by side is company for both")
	simulation.advance_minutes(30)
	var events: Array = _play_events(simulation)
	check_eq(events.size(), 1, "when it ends it is logged once, as play")
	if events.size() == 1:
		check_eq(events[0]["minutes"], 30, "for the playtime the newcomer had")
		check(events[0]["first_meeting"], "their first meeting")
	var record: Dictionary = simulation.state.relationships.get(Records.relationship_key("fx_p_03", "fx_p_17"), {})
	check_eq(int(record.get("familiarity", 0)), 1, "it counts like a conversation")
	check_eq((record.get("history", []) as Array).size(), 1, "and is in their history")
	check(joiner["action"].get("kind", "") != "play_together", "and they part")


func test_playing_together_ends_when_the_timetable_calls() -> void:
	var simulation: Simulation = _new()
	simulation.advance_minutes(8 * 60 + 10 - simulation.clock.minute_of_day)  # 08:10 Monday; school at 08:15
	_playing_at_home(simulation, "fx_p_17")
	var joiner: Dictionary = simulation.state.people["fx_p_03"]
	joiner["action"] = Records.new_action("play", "need", Records.AT_OUTSIDE, "fx_bd_5")
	joiner["action"]["minutes"] = 45
	joiner["x"] = simulation.state.people["fx_p_17"]["x"]
	joiner["y"] = simulation.state.people["fx_p_17"]["y"]
	check(Social.begin_play_together(simulation, joiner, simulation.state.people["fx_p_17"]), "they start playing together")
	simulation.advance_minutes(10)
	var events: Array = _play_events(simulation)
	check_eq(events.size(), 1, "school calls them away and the play is settled")
	if events.size() == 1:
		check(int(events[0]["minutes"]) >= 4 and int(events[0]["minutes"]) <= 6, "for the minutes they had (%d)" % events[0]["minutes"])
	check(joiner["action"].get("kind", "") != "play_together" and simulation.state.people["fx_p_17"]["action"].get("kind", "") != "play_together", "neither is still playing together")
	check(not Social.begin_play_together(simulation, joiner, simulation.state.people["fx_p_17"]), "a child who is not playing at home cannot be joined")


## Left to themselves on a Saturday morning, once a child is out playing,
## children of a Friendly household who want to play go and join them.
func test_children_of_friendly_households_seek_each_other_out() -> void:
	var results: Dictionary = {}
	for friendly: bool in [false, true]:
		var simulation: Simulation = _new()
		_to_saturday_morning(simulation)
		if friendly:
			_households_at(simulation, "fx_hh_1", "fx_hh_5", 15)
		simulation.state.people["fx_p_17"]["needs"]["fun"] = 10000
		simulation.state.people["fx_p_17"]["action"] = {}
		simulation.advance_minutes(3)
		check_eq(simulation.state.people["fx_p_17"]["action"].get("kind", ""), "play", "a Fivesmith child goes out to play")
		simulation.advance_minutes(3)
		for person_id: String in ["fx_p_03", "fx_p_04"]:
			simulation.state.people[person_id]["needs"]["fun"] = 10000
			simulation.state.people[person_id]["action"] = {}
		var joined: Dictionary = {}
		for minute: int in 60:
			simulation.tick()
			for person_id: String in ["fx_p_03", "fx_p_04"]:
				var action: Dictionary = simulation.state.people[person_id]["action"]
				if action.get("kind", "") == "play_together" or action.get("other_id", "") == "fx_p_17":
					joined[person_id] = true
		results[friendly] = joined.size()
	check_eq(results[false], 0, "children of households that are not Friendly keep to their own fronts")
	check(results[true] >= 1, "with the households Friendly, the Oneworth children go to play with her (%d of 2 did)" % results[true])
