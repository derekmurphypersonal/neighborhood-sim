extends RefCounted
## Passing over a stretch of time (docs/YEAR.md §2). Nothing is estimated:
## every minute is simulated as at any other speed. Meanwhile the main
## character lives as residents do (WorldState.living_on), going to work,
## eating, shopping and seeing people, instead of waiting to be told.
##
## A skip always ends in the morning, as the main character gets up, and
## ends early for a choice in the family or something big for them.

const SimDate := preload("res://sim/clock/sim_date.gd")
const Behavior := preload("res://sim/systems/behavior.gd")
const History := preload("res://sim/systems/history.gd")
const Social := preload("res://sim/systems/social.gd")

const KINDS: Array[String] = ["tomorrow", "week", "event"]
## What ends any skip when it is about the player's family.
const FAMILY_MATTERS: Array[String] = ["choice", "birthday", "born", "married", "engaged", "fell_ill", "found_work", "finished_school", "started_school"]
## What else ends "until something happens".
const STREET_MATTERS: Array[String] = ["news", "born", "married", "engaged", "courting", "expecting", "new_neighbors", "leaving_soon", "moved_away", "school_out", "school_back", "street_event"]


## Starts a skip: {kind, from, target, first_event, found}. target is the
## absolute minute it ends at if nothing ends it sooner.
static func begin(sim: RefCounted, kind: String) -> Dictionary:
	sim.state.living_on = true
	sim.input_log.append({"at": sim.clock.abs_minute(), "person_id": sim.state.main_character_id, "order": {"kind": "skip", "until": kind}})
	var days: int = {"tomorrow": 1, "week": 7, "event": int(sim.tuning["skip_event_days"])}[kind]
	var first: int = sim.clock.day_index
	if kind == "tomorrow" and sim.clock.minute_of_day < _wake(sim, first):
		days = 0  # after midnight, "tomorrow morning" is this morning
	return {
		"kind": kind, "from": sim.clock.abs_minute(), "target": (first + days) * SimDate.MINUTES_PER_DAY + _wake(sim, first + days),
		"first_event": sim.state.event_log.size(), "seen": sim.state.event_log.size(), "found": -1,
	}


static func _wake(sim: RefCounted, day: int) -> int:
	return int(Behavior.plan_for(sim, sim.state.main_character(), SimDate.weekday(day))["wake"])


## Simulates one minute. Returns true when the skip is over.
static func step(sim: RefCounted, skip: Dictionary) -> bool:
	sim.tick()
	if skip["found"] < 0:
		var log: Array = sim.state.event_log
		for index: int in range(skip["seen"], log.size()):
			if ends_skip(sim, skip["kind"], log[index]):
				# Something has happened: on to the morning it is heard of.
				skip["found"] = index
				var day: int = sim.clock.day_index
				if sim.clock.minute_of_day > _wake(sim, day) or _heard_at_night(sim, log[index]):
					day += 1
				skip["target"] = mini(skip["target"], day * SimDate.MINUTES_PER_DAY + _wake(sim, day))
				break
		skip["seen"] = log.size()
	return sim.clock.abs_minute() >= int(skip["target"]) or sim.clock.is_finished()


static func ends_skip(sim: RefCounted, kind: String, event: Dictionary) -> bool:
	var home: String = sim.state.player_household_id()
	if FAMILY_MATTERS.has(event["type"]):
		for field: String in ["person_id", "other_id"]:
			if sim.state.people.get(event.get(field, ""), {}).get("household_id", "") == home:
				return true
	if event["type"] == "street_event" and int(event["eve"]) == 1:
		return false
	return kind == "event" and STREET_MATTERS.has(event["type"])


## News of the day itself, such as a score, is known only by the evening.
static func _heard_at_night(sim: RefCounted, event: Dictionary) -> bool:
	return event["type"] == "news" and History.told_from(History.event_by_id(sim.world, event["event_id"])) == History.EVENING


## The player takes over again. A long skip, given, is logged: the first
## week's story does not wait for someone who has passed it over (story.gd).
static func end(sim: RefCounted, skip: Dictionary = {}) -> void:
	sim.state.living_on = false
	if not skip.is_empty():
		@warning_ignore("integer_division")
		var days: int = (sim.clock.abs_minute() - int(skip["from"])) / SimDate.MINUTES_PER_DAY
		if days >= int(sim.tuning["story_skip_days"]):
			sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "time_passed", 1, {"person_id": sim.state.main_character_id, "days": days})
	var me: Dictionary = sim.state.main_character()
	match str(me["action"].get("kind", "")):
		"talk", "sleep", "work", "school":
			pass
		"play_together":
			Social.end_play_together(sim, me)
		_:
			me["action"] = {}


## A whole skip at once, for tests and tools.
static func run(sim: RefCounted, kind: String) -> Dictionary:
	var skip: Dictionary = begin(sim, kind)
	while not step(sim, skip):
		pass
	end(sim, skip)
	return skip
