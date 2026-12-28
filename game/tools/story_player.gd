extends RefCounted
## Plays the main character by following the story's next step, through the
## same orders a player gives. Used by play_story.gd and by the story tests.
## It measures whether the steps can be done and how long they take; it is
## not a substitute for a person playing.

const Simulation := preload("res://sim/simulation.gd")
const Story := preload("res://sim/reports/story.gd")
const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")

## How long a player takes to read the card and decide.
const THINKING_MINUTES: int = 2
const TARGET_KINDS: Array[String] = ["person", "building", "room"]

var simulation: Simulation
## Step id -> {title, offered, possible, finished}: absolute minutes, -1 if not.
var steps: Dictionary = {}
var order_of_steps: Array[String] = []
## What went wrong: refusals of what the card said could be done, bad cards.
var troubles: Array[String] = []
var orders_given: int = 0
## Print each card as it comes up.
var aloud: bool = false

var _think_until: int = 0
var _told: Dictionary = {}


func _init(playing: Simulation) -> void:
	simulation = playing


func play(minutes: int) -> void:
	for minute: int in minutes:
		var card: Dictionary = Story.current(simulation.state, simulation.world, simulation.clock)
		_look_at(card)
		_act(card)
		simulation.tick()


## Notes each step as it is offered, first possible and finished, and checks
## that the card is one a player could follow.
func _look_at(card: Dictionary) -> void:
	var now: int = simulation.clock.abs_minute()
	var shown: Array = card["steps"]
	if shown.is_empty() or shown.size() > Story.SHOWN:
		_trouble("%d steps shown" % shown.size())
	var next: Array = shown.filter(func(s: Dictionary) -> bool: return s["id"] == card["next_id"])
	if next.size() != 1 and shown.any(func(s: Dictionary) -> bool: return not s["done"]):
		_trouble("no next step among %s" % str(shown.map(func(s: Dictionary) -> String: return s["id"])))
	for step: Dictionary in shown:
		var id: String = step["id"]
		if not _target_is_real(step["target"]):
			_trouble("%s points at nothing: %s" % [id, step["target"]])
		for part: String in ["title", "why", "how"]:
			if (step[part] as String).contains("{") or step[part] == "":
				_trouble("%s has unfinished words: %s" % [id, step[part]])
		if not steps.has(id):
			steps[id] = {"title": step["title"], "offered": now, "possible": -1, "finished": -1, "days": 0}
			order_of_steps.append(id)
		if step["can_do_now"] and steps[id]["possible"] < 0:
			steps[id]["possible"] = now
		if step["done"] and steps[id]["finished"] < 0:
			steps[id]["finished"] = now
			if aloud:
				print("  %s  done: %s" % [_time(now), step["title"]])
		if aloud and id == card["next_id"] and _told.get(id, "") != step["how"].left(24):
			_told[id] = step["how"].left(24)
			print("  %s  [%s, %s] %s: %s %s" % [_time(now), card["chapter"], card["day_title"], step["title"], step["why"], step["how"]])


func _target_is_real(target: Dictionary) -> bool:
	if not TARGET_KINDS.has(target.get("kind", "")):
		return false
	var home: String = simulation.state.households[simulation.state.main_character()["household_id"]]["home_id"]
	match target["kind"]:
		"person": return simulation.state.people.has(target["id"])
		"building": return simulation.area.buildings.has(target["id"])
	return simulation.area.has_interior(home) and simulation.area.interiors[home]["rooms"].has(target["id"])


## Does what the next step says, once whatever was ordered before is over.
func _act(card: Dictionary) -> void:
	var me: Dictionary = simulation.state.main_character()
	var doing: Dictionary = me["action"]
	var now: int = simulation.clock.abs_minute()
	var busy: bool = not doing.is_empty() and not ["wait", "walk_to", "go_to", "be_inside", "be_home"].has(doing["kind"])
	if doing.is_empty() or busy or not doing["started"]:
		_think_until = now + THINKING_MINUTES
		return
	if now < _think_until or card["next_id"] == "":
		return
	var step: Dictionary = (card["steps"] as Array).filter(func(s: Dictionary) -> bool: return s["id"] == card["next_id"])[0]
	if not step["can_do_now"]:
		return
	var order: Dictionary = _order_for(step, me)
	if order.is_empty():
		return
	var refusal: String = simulation.give_order(me["id"], order)
	orders_given += 1
	_think_until = now + THINKING_MINUTES
	if refusal != "":
		_trouble("%s: %s was refused: %s" % [step["id"], order, refusal])


func _order_for(step: Dictionary, me: Dictionary) -> Dictionary:
	var target: String = step["target"]["id"]
	var home: String = simulation.state.households[me["household_id"]]["home_id"]
	var at_home: bool = me["at"] == Records.AT_INSIDE and me["place_id"] == home
	match step["id"]:
		"breakfast":
			return {"kind": "eat"}
		"family_meal":
			if simulation.clock.weekday() == 0 and simulation.clock.minute_of_day < Story.DINNER_MINUTE:
				return {} if at_home else {"kind": "go_home"}
			return {"kind": "eat"}
		"step_outside":
			var front: Array = simulation.area.front_of(home)
			return {"kind": "walk_to", "x": front[0] + 120, "y": front[1]}
		"groceries", "stock_up":
			return {"kind": "shop"}
		"go_to_work":
			return {"kind": "go_to_work"} if int(simulation.work_today()["minutes_until"]) <= 5 else {}
		"own_time", "evening_in":
			return {"kind": "pastime"}
		"lend_a_hand":
			return {"kind": "bring_meals", "household_id": step["target"]["household_id"]}
		"have_someone_over", "company_over":
			if step["target"]["kind"] == "building":
				return {} if at_home else {"kind": "go_home"}
			if (simulation.state.relationships.get(Records.relationship_key(me["id"], target), {}) as Dictionary).is_empty():
				return {"kind": "talk_to", "other_id": target}
			return {"kind": "invite", "other_id": target}
		"ask_family":
			var other: Dictionary = simulation.state.people[target]
			var inside: bool = other["at"] == Records.AT_INSIDE and other["place_id"] == home
			if inside and not at_home:
				return {"kind": "go_home"}
			if not inside and (me["at"] == Records.AT_INSIDE or simulation.area.distance_between([me["x"], me["y"]], [other["x"], other["y"]]) > 300):
				return {"kind": "walk_to", "x": other["x"] + 60, "y": other["y"]}
			return {"kind": "ask", "other_id": target, "request": "go_out" if inside else "come_home"}
		"store_chat":
			for person_id: String in simulation.state.sorted_person_ids():
				if simulation.state.people[person_id]["place_id"] == target \
						and simulation.order_refusal(me["id"], {"kind": "talk_to", "other_id": person_id}) == "":
					return {"kind": "talk_to", "other_id": person_id, "approach": "chat"}
			return {"kind": "enter", "place_id": target} if me["place_id"] != target else {}
		"free_time":
			return {}
	return {"kind": "talk_to", "other_id": target, "approach": "joke" if step["id"] == "other_ways" else "chat"}


func _trouble(what: String) -> void:
	troubles.append("%s  %s" % [_time(simulation.clock.abs_minute()), what])


static func _time(at: int) -> String:
	@warning_ignore("integer_division")
	return "%s %s" % [SimDate.weekday_name(at / SimDate.MINUTES_PER_DAY).left(3), SimDate.clock_words(at % SimDate.MINUTES_PER_DAY)]
