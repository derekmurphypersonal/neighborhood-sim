extends "res://tests/test_case.gd"
## What neighbors care about (P-065): who cares about what is settled by the
## seed, comes out in talks by degrees, opens ways to talk, and turns out well.

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const Social := preload("res://sim/systems/social.gd")
const Confidences := preload("res://sim/systems/confidences.gd")
const DataValidator := preload("res://sim/io/data_validator.gd")
const Choices := preload("res://view/action_choices.gd")
const People := preload("res://view/people.gd")
const TalkWords := preload("res://view/talk_words.gd")
const Describe := preload("res://view/describe.gd")

const SCENARIO: String = "maynard_street_spring_1950"
const ME: String = "mn_p_02"
const RUTH: String = "mn_p_05"


func _new(seed_value: int = 1950) -> Simulation:
	return Simulation.new_game(WorldLoader.load_world(SCENARIO), seed_value)


## A talk that went well, without walking to it. Returns its log entry.
func _talk(simulation: Simulation, other: String, approach: String) -> Dictionary:
	simulation.state.add_regard(ME, other, 0)
	var before: int = simulation.state.event_log.size()
	for attempt: int in 30:
		Social._settle(simulation, simulation.state.people[ME], simulation.state.people[other], 10, false, approach)
		for event: Dictionary in simulation.state.event_log.slice(before):
			if event["type"] == "conversation" and event["outcome"] != "flat":
				return event
		before = simulation.state.event_log.size()
	return {}


func test_everyone_old_enough_cares_about_something_that_suits_them() -> void:
	var simulation: Simulation = _new()
	var other_seed: Simulation = _new(7)
	var differ: int = 0
	for person_id: String in simulation.state.sorted_person_ids():
		var person: Dictionary = simulation.state.people[person_id]
		if People.age(simulation, person_id) < Confidences.YOUNGEST:
			continue
		for type: String in ["interest", "worry", "hope"]:
			var cares: Array = Confidences._cares(simulation, person, type)
			check(cares.size() >= (2 if type == "interest" else 1), "%s has a %s" % [person_id, type])
			check_eq(cares, Confidences._cares(simulation, person, type), "always the same")
			differ += int(not cares.is_empty() and cares[0]["id"] != Confidences._cares(other_seed, other_seed.state.people[person_id], type)[0]["id"])
	check(differ > 40, "but another game has other people in it")


func test_it_comes_out_by_degrees() -> void:
	var simulation: Simulation = _new()
	check_eq(Confidences.to_talk_about(simulation, RUTH), [], "nothing is known at first")
	var first: Dictionary = _talk(simulation, RUTH, "ask")
	check(str(first.get("learned", "")).begins_with("int_"), "an interest first")
	var told: String = TalkWords.result(simulation, first, "Acquaintance")["text"]
	check(not told.contains("{") and told.contains("Ruth"), told)
	simulation.state.relationships.values().map(func(r: Dictionary) -> void:
		if [r["a"], r["b"]].has(RUTH) and [r["a"], r["b"]].has(ME):
			r["a_to_b"] = 0
			r["b_to_a"] = 0)
	simulation.state.add_regard(ME, RUTH, 10)
	simulation.state.add_regard(RUTH, ME, 10)
	check(str(_talk(simulation, RUTH, "ask").get("learned", "")).begins_with("hop_"), "a hope once friendly")
	simulation.state.add_regard(ME, RUTH, 40)
	simulation.state.add_regard(RUTH, ME, 40)
	_talk(simulation, RUTH, "ask")
	_talk(simulation, RUTH, "ask")
	var types: Array = Confidences.to_talk_about(simulation, RUTH).map(func(one: Dictionary) -> String: return one["type"])
	types.sort()
	check_eq(types, ["hope", "interest", "interest", "worry"], "a friend knows it all")
	check(not _talk(simulation, RUTH, "ask").has("learned"), "and then there is no more to learn")
	var cares: String = People.cares(simulation, RUTH)
	check(cares.begins_with("Likes ") and cares.contains("Hopes for") and cares.contains("Worries about"), cares)


func test_asking_after_a_worry_sees_it_through() -> void:
	var simulation: Simulation = _new()
	var item: String = Confidences._cares(simulation, simulation.state.people[RUTH], "worry")[0]["id"]
	check(simulation.order_refusal(ME, {"kind": "talk_to", "other_id": RUTH, "approach": item}) != "", "not before it is known")
	simulation.state.known[RUTH] = {item: {"day": simulation.clock.day_index, "times": 0}}
	simulation.state.relationship(ME, RUTH)
	check(Confidences.refusal(simulation, simulation.state.people[RUTH], item).contains("few days"), "nor again at once")
	for step: int in Confidences.STEPS:
		simulation.clock.day_index += 4
		check_eq(Confidences.refusal(simulation, simulation.state.people[RUTH], item), "", "after some days")
		var talk: Dictionary = _talk(simulation, RUTH, item)
		check_eq([talk["about"], talk["step"]], [item, step + 1], "step by step")
		check(not TalkWords.result(simulation, talk, "Friend")["text"].contains("{"), "each worded")
	var last: Dictionary = simulation.state.event_log[-1]
	check_eq(last["type"], "turned_out_well", "and it turns out well")
	check(Describe.event(simulation, last).contains("Ruth"), Describe.event(simulation, last))
	check(simulation.state.regard(RUTH, ME) >= 20, "which she does not forget")
	check_eq(Confidences.to_talk_about(simulation, RUTH), [], "with nothing left to ask")
	check(People.cares(simulation, RUTH).begins_with("No longer worried"), "remembered as settled")


func test_the_menu_offers_what_is_known() -> void:
	var simulation: Simulation = _new()
	simulation.advance_minutes(120)
	for person_id: String in simulation.state.sorted_person_ids():
		if People.is_family(simulation, person_id) or simulation.order_refusal(ME, {"kind": "talk_to", "other_id": person_id, "approach": "chat"}) != "":
			continue
		var item: Dictionary = Confidences._cares(simulation, simulation.state.people[person_id], "interest")[0]
		simulation.state.known[person_id] = {item["id"]: {"day": 0, "times": 0}}
		var ids: Array = Choices.menu_for(simulation, "person", person_id)["choices"].map(func(c: Dictionary) -> String: return c["id"])
		check(ids.has("talk_" + str(item["id"])), "talk about %s" % item["name"])
		check_eq(simulation.give_order(ME, {"kind": "talk_to", "other_id": person_id, "approach": item["id"]}), "", "and it can be done")
		simulation.advance_minutes(90)
		return
	check(false, "someone was about")


func test_what_is_known_is_saved() -> void:
	var world: Dictionary = WorldLoader.load_world(SCENARIO)
	var simulation: Simulation = Simulation.new_game(world, 1950)
	_talk(simulation, RUTH, "ask")
	var again: Simulation = SaveGame.restore(SaveGame.to_text(simulation), world)["simulation"]
	check(not simulation.state.known.is_empty(), "there is something to save")
	check_eq(again.state_hash(), simulation.state_hash(), "exactly")


func test_every_line_can_be_said() -> void:
	var simulation: Simulation = _new()
	for type: String in ["interest", "worry", "hope"]:
		for one: Dictionary in simulation.world["life"]["inner"][type]:
			for step: int in [1, 2, 3]:
				var words: String = TalkWords.said(simulation, {"a": ME, "b": RUTH, "about": one["id"], "step": step})
				check(words != "" and not words.contains("{"), "%s, %d" % [one["id"], step])
			check(TalkWords.doing(simulation, one["id"], "Ruth").contains("Ruth"), "and over the bar")
	var register: Dictionary = {"all": {}, "tertiary": {}, "findings": {}}
	var bad: Dictionary = {"id": "x", "type": "hope", "about": "a", "ages": [1, 2], "needs": "", "told": "t", "steps": ["one"], "end": "e", "provenance": {"status": "fictional"}}
	check_eq(DataValidator.validate_document({"layer": "fiction", "records": [bad]}, "fiction", "t", register).size(), 1, "a missing step is reported")
