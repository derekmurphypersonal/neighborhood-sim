extends RefCounted
## The simulation core (D-017). No scene nodes, rendering, input or wall-clock
## time: it can be created and advanced with nothing on screen (D-029).
##
## There is one way time advances: tick(), one minute at a time. Work that
## belongs to a whole day (birthdays; crediting yesterday's wages; rent on
## Mondays and pay on Fridays) runs when a tick falls on midnight.
## advance_day_abstract() runs that same day-level code, then reckons the
## day's wages and groceries from timetables (there are no movements to go
## by), and jumps to the next midnight; it is what a long fast-forward uses.
## Because both levels share the day-level code, they agree exactly on what
## the calendar drives and on money only roughly (D-053).

const SimDate := preload("res://sim/clock/sim_date.gd")
const SimClock := preload("res://sim/clock/sim_clock.gd")
const SimRng := preload("res://sim/rng/sim_rng.gd")
const WorldState := preload("res://sim/state/world_state.gd")
const Records := preload("res://sim/state/records.gd")
const Area := preload("res://sim/world/area.gd")
const Lifecycle := preload("res://sim/systems/lifecycle.gd")
const Economy := preload("res://sim/systems/economy.gd")
const Needs := preload("res://sim/systems/needs.gd")
const Behavior := preload("res://sim/systems/behavior.gd")
const Social := preload("res://sim/systems/social.gd")
const Visits := preload("res://sim/systems/visits.gd")
const FamilyLife := preload("res://sim/systems/family_life.gd")
const HouseholdThings := preload("res://sim/systems/household_things.gd")
const StreetEvents := preload("res://sim/systems/street_events.gd")
const Friends := preload("res://sim/systems/friends.gd")
const Life := preload("res://sim/systems/life.gd")
const History := preload("res://sim/systems/history.gd")
const GoingsOn := preload("res://sim/systems/goings_on.gd")
const MainCharacter := preload("res://sim/systems/main_character.gd")

## Static world: scenario, area, schedules, tuning (see world_loader.gd).
var world: Dictionary
var area: Area
var tuning: Dictionary
var clock: SimClock
var rng: SimRng
var state: WorldState
## Every order given, with the minute it was given: the record of inputs
## that, with the seed, reproduces a run. Not part of the simulation state.
var input_log: Array = []
## Where each person walked during the latest tick: {person_id: [[x, y], ...]}.
## For drawing only. Not simulation state, never saved, never read by systems.
var trails: Dictionary = {}
## What today holds (history.gd), worked out from the data; not state.
var day_info: Dictionary = {}
## The weather of days already worked out (weather.gd), by day; not state.
var weather_days: Dictionary = {}


func _init(loaded_world: Dictionary) -> void:
	world = loaded_world
	area = loaded_world["area"]
	tuning = loaded_world["tuning"]
	clock = SimClock.new()
	rng = SimRng.new()
	state = WorldState.new()


## Starts a new game from the scenario. start_day_index and start_minute
## override the scenario's own start when given (0 or more).
static func new_game(loaded_world: Dictionary, seed_value: int, start_day_index: int = -1, start_minute: int = -1) -> RefCounted:
	var sim: RefCounted = new(loaded_world)
	var scenario: Dictionary = loaded_world["scenario"]
	sim.rng = SimRng.new(seed_value)
	var day: int = start_day_index if start_day_index >= 0 else int(SimDate.parse_iso(scenario["start_date"]))
	var minute: int = start_minute if start_minute >= 0 else int(scenario.get("start_minute", 0))
	sim.clock = SimClock.new(day, minute)
	sim.state.last_abstract_day = day - 1  # nothing before the start was followed
	sim._populate()
	Life.begin(sim)
	sim._move_in()
	# A game that starts after midnight would never see its first day's
	# birthdays (D-064). Only the birthday part runs: no wages or rent for the
	# starting day, so week one stays rent-free (D-056). At midnight the first
	# tick does the day's work itself.
	if minute > 0:
		Lifecycle.on_day_start(sim)
	return sim


func _populate() -> void:
	for source: Dictionary in world["households"]:
		var household: Dictionary = Records.new_household(source["id"], source["name"], source["home_id"])
		household["funds_cents"] = int(source["funds_cents"])
		household["weekly_rent_cents"] = int(source["weekly_rent_cents"])
		household["other_weekly_income_cents"] = int(source["other_weekly_income_cents"])
		household["pantry_meals"] = int(source["pantry_meals"])
		household["player_controlled"] = source.get("player_controlled", false)
		state.households[household["id"]] = household
	for source: Dictionary in world["persons"]:
		var person: Dictionary = Records.new_person(
			source["id"], source["given_name"], source["family_name"],
			int(SimDate.parse_iso(source["birth_date"])), source["household_id"]
		)
		person["schedule_id"] = source["schedule_id"]
		person["workplace_id"] = source.get("workplace_id", "")
		person["daily_wage_cents"] = int(source.get("daily_wage_cents", 0))
		person["traits"] = (source.get("traits", []) as Array).duplicate()
		for field: String in ["sex", "role", "job_id"]:
			person[field] = str(source.get(field, ""))
		person["look"] = (source.get("look", {}) as Dictionary).duplicate()
		var home: String = state.households[person["household_id"]]["home_id"]
		var door: Array = area.door_of(home)
		person["place_id"] = home
		person["x"] = door[0]
		person["y"] = door[1]
		state.people[person["id"]] = person
	for person_id: String in state.sorted_person_ids():
		state.households[state.people[person_id]["household_id"]]["member_ids"].append(person_id)
	# People who live together start out knowing and liking each other.
	for household_id: String in state.sorted_household_ids():
		var members: Array = state.households[household_id]["member_ids"]
		for i: int in members.size():
			for j: int in range(i + 1, members.size()):
				var record: Dictionary = state.relationship(members[i], members[j])
				record["kin"] = true
				record["a_to_b"] = int(tuning["kin_starting_regard"])
				record["b_to_a"] = int(tuning["kin_starting_regard"])
	state.main_character_id = str(world["scenario"].get("main_character_id", ""))


## The main character's first morning (P-049): hungry after moving, with the
## day off, and an entry in the log from which their story is told.
func _move_in() -> void:
	var person: Dictionary = state.main_character()
	if person.is_empty():
		return
	person["needs"]["hunger"] = int(tuning["main_start_hunger"])
	person["needs"]["company"] = int(tuning["main_start_company"])
	state.day_off = {"day": clock.day_index, "reason": "moving_in"}
	state.log_event(clock.day_index, clock.minute_of_day, "moved_in", 2, {
		"person_id": person["id"], "household_id": person["household_id"],
		"place_id": state.households[person["household_id"]]["home_id"],
	})


# --- Advancing time ----------------------------------------------------------

## Advances the simulation by one minute at close detail.
func tick() -> void:
	if clock.is_finished():
		return
	trails.clear()
	if clock.minute_of_day == 0:
		_on_day_start()
	Visits.step(self)
	Friends.step(self)
	FamilyLife.step(self)
	StreetEvents.step(self)
	GoingsOn.step(self)
	Social.step(self)
	for person_id: String in state.sorted_person_ids():
		var person: Dictionary = state.people[person_id]
		Needs.step(self, person)
		Behavior.step(self, person)
		Economy.track(person)
	clock.advance_minutes(1)


func advance_minutes(minutes: int) -> void:
	for i: int in minutes:
		tick()


## Runs one whole day at the abstract level: day-level work only.
## Must be called at midnight.
func advance_day_abstract() -> void:
	assert(clock.minute_of_day == 0, "Abstract days start at midnight.")
	_on_day_start()
	Economy.abstract_day(self)
	clock.advance_to_next_day()


## Advances whole days abstractly until the given day or the end of 1959.
func advance_to_day_abstract(target_day_index: int) -> void:
	while clock.day_index < target_day_index and not clock.is_finished():
		advance_day_abstract()


func run_to_end_of_decade() -> void:
	advance_to_day_abstract(SimDate.LAST_DAY + 1)


func _on_day_start() -> void:
	Lifecycle.on_day_start(self)
	Economy.on_day_start(self)
	# After the day before has been settled: that depends on who was ill.
	Life.on_day_start(self)
	History.on_day_start(self)
	Friends.on_day_start(self)
	FamilyLife.on_day_start(self)
	HouseholdThings.on_day_start(self)
	StreetEvents.on_day_start(self)
	GoingsOn.on_day_start(self)


# --- Player orders -----------------------------------------------------------

## Gives an order. Returns "" if it was accepted, or the reason it was
## refused, in words for the player.
##
## With a main character (D-071) only they take orders, and an order acts at
## once (systems/main_character.gd):
##   {"kind": "walk_to", "x": <inches>, "y": <inches>}
##   {"kind": "steer", "x": <inches>, "y": <inches>}  a step taken by hand
##   {"kind": "stand_in", "room_id": <room at home>}   {"kind": "step_out"}
##   {"kind": "go_home"}   {"kind": "stop"}
##   {"kind": "go_to", "place_id": <building>}  to its front
##   {"kind": "enter", "place_id": <institution building>}  to look around
##   {"kind": "go_in", "place_id": <someone's home>}   {"kind": "have_cup"}  once in
##   {"kind": "look_in"}   over to what is going on (goings_on.gd)
##   {"kind": "shop"}      to the store for groceries
##   {"kind": "eat"}   {"kind": "sleep"}   {"kind": "pastime"}   at home
##   {"kind": "use_room", "room_id": <room at home>}
##   {"kind": "talk_to", "other_id": <person>, "approach": "chat"|"ask"|"joke"}
##   {"kind": "ask", "other_id": <family>, "request": "groceries"|"come_home"|"go_out"}
##   {"kind": "go_to_work"}   {"kind": "take_day_off"}
##   {"kind": "bring_meals", "household_id": <household>}  (D-062)
##   {"kind": "invite", "other_id": <a neighbor already met>}  (D-063)
##   {"kind": "ask_in", "other_id": <someone at your door>}  for an hour, now
##   {"kind": "gather"}    the family together, of an evening at home
##   {"kind": "save_for"|"buy", "thing_id": <thing>}   {"kind": "put_by", "cents": n}   {"kind": "take_back"}
##   {"kind": "join"}      to the gathering on the street
##   {"kind": "decide", "option": <one of the waiting choice's options>}  (life.gd)
##
## Without one, any member of the player's household takes go_home, go_to,
## talk_to, enter, use_room, bring_meals and invite, one after another, once
## any conversation is over (D-043).
func give_order(person_id: String, order: Dictionary) -> String:
	var refusal: String = order_refusal(person_id, order)
	if refusal != "":
		return refusal
	if state.main_character_id != "":
		MainCharacter.give(self, order)
	elif order["kind"] == "invite":
		# An invitation is settled at once; nobody has to go anywhere.
		Visits.invite(self, state.people[person_id], order["other_id"])
	else:
		state.people[person_id]["orders"].append(order.duplicate())
	# Steps taken by hand come many to a minute: where they led is enough.
	if order["kind"] == "steer" and not input_log.is_empty() and input_log[-1]["at"] == clock.abs_minute() and input_log[-1]["order"]["kind"] == "steer":
		input_log.pop_back()
	input_log.append({"at": clock.abs_minute(), "person_id": person_id, "order": order.duplicate()})
	return ""


## Why an order would be refused now, or "" if it would be accepted. Changes
## nothing, so the view can grey out what cannot be ordered and say why.
func order_refusal(person_id: String, order: Dictionary) -> String:
	if state.main_character_id != "":
		return MainCharacter.refusal(self, person_id, order)
	if not state.people.has(person_id):
		return "No such person."
	var person: Dictionary = state.people[person_id]
	if not state.households[person["household_id"]]["player_controlled"]:
		return "That person is not in your household."
	if world["schedules"][person["schedule_id"]].get("housebound", false):
		return "That person is too young to be sent out."
	match order.get("kind", ""):
		"go_home":
			pass
		"go_to":
			if not area.buildings.has(order.get("place_id", "")):
				return "No such place."
		"enter":
			if not area.is_institution(order.get("place_id", "")):
				return "That is not a place you can go into."
		"use_room":
			var home: String = state.households[person["household_id"]]["home_id"]
			if not area.has_interior(home) or not area.interiors[home]["rooms"].has(order.get("room_id", "")):
				return "No such room at home."
		"talk_to":
			if not state.people.has(order.get("other_id", "")) or order["other_id"] == person_id:
				return "No such person to talk to."
		"bring_meals":
			return Economy.bring_meals_refusal(self, person, str(order.get("household_id", "")))
		"invite":
			return Visits.invite_refusal(self, person, str(order.get("other_id", "")))
		_:
			return "Unknown order."
	return ""


## The main character's work today, for asking the player before it is time
## to leave (see main_character.gd's work_today); {} if there is none.
func work_today() -> Dictionary:
	return MainCharacter.work_today(self)


# --- Saving ------------------------------------------------------------------

## The complete simulation state. Contains no floating-point numbers.
func to_save() -> Dictionary:
	return {"clock": clock.to_save(), "rng": rng.to_save(), "state": state.to_save()}


## Rebuilds a simulation from saved state and the static world it ran in.
## Low-level: "saved" is only the "simulation" part of a save document, as
## produced by to_save() and already checked by SaveGame.parse(). To load a
## save, call SaveGame.restore(), which does the checking and then calls this.
static func from_save(loaded_world: Dictionary, saved: Dictionary) -> RefCounted:
	var sim: RefCounted = new(loaded_world)
	sim.clock.load_save(saved["clock"])
	sim.rng.load_save(saved["rng"])
	sim.state.load_save(saved["state"])
	Life.begin(sim)  # for a game saved before there were life events
	if not sim.state.life.is_empty():
		MainCharacter.adopt(sim)  # and before there was a main character
	return sim


## SHA-256 of the complete state, in the same form that is written to a
## save. Two simulations agree exactly if and only if their hashes match.
func state_hash() -> String:
	return JSON.stringify(to_save(), "", true).sha256_text()
