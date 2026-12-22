extends RefCounted
## How fast the clock runs, and when it should stop to ask or slow down
## (docs/MAIN_CHARACTER.md §6). It only watches the simulation, minute by
## minute, and changes its own speed; ticks are given by play_screen.gd.
##
## - "Skip ahead", while the main character is asleep or at work, runs quickly
##   until they are up or back or something needs the player, then goes back to
##   the speed before.
## - When the main character has run out of things to do and time runs fast,
##   it slows to normal, so that a day does not slip by.
## - Shortly before it is time to leave for work the player is asked, once a
##   working day.

const Records := preload("res://sim/state/records.gd")

## Game minutes a real second for each speed: paused, play, fast, very fast.
const RATES: Array[float] = [0.0, 1.0, 10.0, 60.0]
const SKIP_RATE: float = 120.0
## A conversation of the player's is never rushed past.
const TALK_RATE: float = 3.0
## How long before leaving time the player is asked about work, in minutes.
const ASK_WORK_BEFORE: int = 12
## Chosen by the player with nothing to do, fast time runs this many minutes.
const IDLE_FAST_MINUTES: int = 120
## Standing about where the player sent them counts as having nothing to do.
const IDLE_KINDS: Array[String] = ["wait", "walk_to", "go_to", "be_home"]

## 0 paused, 1 play, 2 fast, 3 very fast: what the clock's buttons show.
var speed: int = 0
var skipping: bool = false
var _idle_since: int = -1
var _asked_day: int = -1
var _seen_events: int = 0


func start(sim: RefCounted) -> void:
	speed = 0
	skipping = false
	_asked_day = -1
	_idle_since = sim.clock.abs_minute() if is_idle(sim) else -1
	_seen_events = sim.state.event_log.size()


## Game minutes a real second now.
func rate(sim: RefCounted) -> float:
	if skipping:
		return SKIP_RATE
	if speed > 1 and doing(sim) == "talk":
		return TALK_RATE
	return RATES[speed]


## The player chose a speed: that ends a skip, and gives time to pass even
## with nothing to do.
func choose(sim: RefCounted, index: int) -> void:
	skipping = false
	speed = clampi(index, 0, RATES.size() - 1)
	if _idle_since >= 0:
		_idle_since = sim.clock.abs_minute()


## Whether "Skip ahead" can be offered: "asleep", "at_work" or "".
static func can_skip(sim: RefCounted) -> String:
	var me: Dictionary = sim.state.main_character()
	if me.is_empty() or not me["action"].get("started", false):
		return ""
	return {"sleep": "asleep", "work": "at_work"}.get(me["action"]["kind"], "")


func skip(sim: RefCounted) -> void:
	if can_skip(sim) == "":
		return
	skipping = true
	speed = maxi(speed, 1)
	_seen_events = sim.state.event_log.size()


static func doing(sim: RefCounted) -> String:
	return str(sim.state.main_character().get("action", {}).get("kind", ""))


static func is_idle(sim: RefCounted) -> bool:
	var action: Dictionary = sim.state.main_character()["action"]
	return action.is_empty() or (IDLE_KINDS.has(action["kind"]) and action["started"])


## Whether it is time to ask about work: a working day, not yet asked, not
## yet on the way, and near the time to leave.
func work_question(sim: RefCounted) -> Dictionary:
	if _asked_day == sim.clock.day_index or doing(sim) == "work":
		return {}
	var work: Dictionary = sim.work_today()
	if work.is_empty() or work["day_off"] or work["at_work"]:
		return {}
	var left: int = work["minutes_until"]
	return work if left <= ASK_WORK_BEFORE and left > -ASK_WORK_BEFORE else {}


func work_asked(sim: RefCounted) -> void:
	_asked_day = sim.clock.day_index


## To be called after every simulated minute. Returns what the screen should
## do about it: "" (go on), "ask_work" (stop and ask), "skipped" (a skip is
## over) or "slowed" (nothing left to do, so the clock slowed down).
func after_minute(sim: RefCounted) -> String:
	if not work_question(sim).is_empty():
		skipping = false
		return "ask_work"
	if skipping and (can_skip(sim) == "" or _needs_player(sim)):
		skipping = false
		_idle_since = sim.clock.abs_minute() if is_idle(sim) else -1
		return "skipped"
	if not is_idle(sim):
		_idle_since = -1
		return ""
	var just_now: bool = _idle_since < 0
	if just_now:
		_idle_since = sim.clock.abs_minute()
	if speed > 1 and not skipping and (just_now or sim.clock.abs_minute() - _idle_since >= IDLE_FAST_MINUTES):
		speed = 1
		return "slowed"
	return ""


## Something has happened to the main character that the player should see.
func _needs_player(sim: RefCounted) -> bool:
	var me: String = sim.state.main_character_id
	var log: Array = sim.state.event_log
	var found: bool = false
	for index: int in range(_seen_events, log.size()):
		var event: Dictionary = log[index]
		match event["type"]:
			"conversation":
				found = found or event["a"] == me or event["b"] == me
			"order_failed", "guest_arrived", "invitation_declined":
				found = found or event["person_id"] == me
	_seen_events = log.size()
	return found
