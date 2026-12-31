extends RefCounted
## Real events reaching the street (docs/YEAR.md §4). The dated records are
## historical data and never change (D-023); this only looks up what a day
## holds, logs the news of it, and says how play responds.
##
## How play responds ("effects") is a reading, not history: each is marked a
## hypothesis in the data.
##   day_off     work away from the street and school are off
##   stay_in     neighbors keep indoors between two times
##   lights_out  no electric light between two times (drawn by the view)
##   dim_sky     a darkened sky between two times (drawn by the view)

const SimDate := preload("res://sim/clock/sim_date.gd")


## What a day holds: {day, off, summer, spans: {kind: [from, to]}}. Worked out
## once a day from the data and the date; not simulation state.
static func info(sim: RefCounted, day: int) -> Dictionary:
	if sim.day_info.has("day") and int(sim.day_info["day"]) == day:
		return sim.day_info
	var found: Dictionary = {"day": day, "off": false, "summer": false, "spans": {}}
	for event: Dictionary in sim.world.get("timeline", []):
		if event["day"] != day or event["date_precision"] != "exact":
			continue
		for effect: Dictionary in event["effects"]:
			if effect["kind"] == "day_off":
				found["off"] = true
			else:
				found["spans"][effect["kind"]] = [int(effect["from_minute"]), int(effect["to_minute"])]
	if not sim.state.life.is_empty():
		var date: Dictionary = SimDate.from_day_index(day)
		var mmdd: int = int(date["month"]) * 100 + int(date["day"])
		found["summer"] = mmdd >= int(sim.tuning["school_out_mmdd"]) and mmdd < int(sim.tuning["school_back_mmdd"])
	if day == sim.clock.day_index:
		sim.day_info = found
	return found


## Whether an effect with times is under way now.
static func is_now(sim: RefCounted, kind: String) -> bool:
	var spans: Dictionary = info(sim, sim.clock.day_index)["spans"]
	return spans.has(kind) and sim.clock.minute_of_day >= int(spans[kind][0]) and sim.clock.minute_of_day < int(spans[kind][1])


static func event_by_id(world: Dictionary, event_id: String) -> Dictionary:
	for event: Dictionary in world.get("timeline", []):
		if event["id"] == event_id:
			return event
	return {}


static func on_day_start(sim: RefCounted) -> void:
	for event: Dictionary in sim.world.get("timeline", []):
		if event["shown_day"] == sim.clock.day_index:
			sim.state.log_event(sim.clock.day_index, 0, "news", 2, {"event_id": event["id"]})


## What two people talking may bring up: a recent event, or "". News is not
## talked about before it has happened.
static func topic(sim: RefCounted, person: Dictionary, other: Dictionary) -> String:
	var recent: Array[String] = []
	for event: Dictionary in sim.world.get("timeline", []):
		var since: int = sim.clock.day_index - int(event["shown_day"])
		if since < 0:
			break
		if since > int(event["talk_days"]) or (since == 0 and not _known_by(event, sim.clock.minute_of_day)):
			continue
		recent.append(event["id"])
	if recent.is_empty():
		return ""
	for one: Dictionary in [person, other]:
		if SimDate.age_on(one["birth_day"], sim.clock.day_index) < int(sim.tuning["topic_min_age"]):
			return ""
	var generator: RandomNumberGenerator = sim.rng.stream("history")
	if generator.randi_range(1, 100) > int(sim.tuning["topic_percent"]):
		return ""
	return recent[generator.randi_range(0, recent.size() - 1)]


## On the day itself an event is talked of from the evening, or once an effect
## people would notice has begun; a holiday all day.
static func _known_by(event: Dictionary, minute: int) -> bool:
	if event["holiday"] or event["day"] != event["shown_day"]:
		return true
	for effect: Dictionary in event["effects"]:
		if effect.has("from_minute"):
			return minute >= int(effect["from_minute"])
	return minute >= EVENING


const EVENING: int = 18 * 60


## When an event can be told on screen that day: a morning paper would not
## know the afternoon's score.
static func told_from(event: Dictionary) -> int:
	if event["holiday"] or event["day"] != event["shown_day"]:
		return 0
	for effect: Dictionary in event["effects"]:
		if effect["kind"] == "lights_out":
			return int(effect["to_minute"])  # nobody could read it before
		if effect.has("from_minute"):
			return int(effect["from_minute"])
	return EVENING
