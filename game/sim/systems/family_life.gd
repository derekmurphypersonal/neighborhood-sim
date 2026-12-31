extends RefCounted
## The main character's own family of an evening (P-066;
## docs/MAIN_CHARACTER.md §4): what is told over supper, sitting together
## round the radio, and the small things a child or partner asks. What it
## remembers is in WorldState.family; on a street without a main character,
## or for someone living alone, nothing here runs. The words are invented
## (data/fiction/life/family_talk.json and requests.json).

const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Behavior := preload("res://sim/systems/behavior.gd")
const History := preload("res://sim/systems/history.gd")
const Life := preload("res://sim/systems/life.gd")


static func fresh(today: int) -> Dictionary:
	return {"supper_day": -1, "evening_day": -1, "heard": {}, "request_day": today, "request_due": 0}


static func _remember(sim: RefCounted) -> Dictionary:
	if sim.state.family.is_empty():
		sim.state.family = fresh(sim.clock.day_index)
	return sim.state.family


static func _home(sim: RefCounted) -> String:
	return sim.state.households[sim.state.player_household_id()]["home_id"]


## The rest of the family who are at home and awake.
static func about(sim: RefCounted) -> Array:
	var home: String = _home(sim)
	return sim.state.households[sim.state.player_household_id()]["member_ids"].filter(func(id: String) -> bool:
		var person: Dictionary = sim.state.people[id]
		return id != sim.state.main_character_id and person["at"] == Records.AT_INSIDE and person["place_id"] == home \
				and not (person["action"].get("kind", "") == "sleep" and person["action"]["started"]))


# --- Over supper -----------------------------------------------------------------

## The main character has finished a meal: if it was supper, with company,
## somebody has something to tell.
static func after_meal(sim: RefCounted, person: Dictionary) -> void:
	if person["id"] != sim.state.main_character_id or sim.state.life.is_empty() or person["place_id"] != _home(sim) \
			or sim.clock.minute_of_day < int(sim.tuning["supper_from_minute"]):
		return
	var present: Array = about(sim)
	if present.is_empty() or int(_remember(sim)["supper_day"]) == sim.clock.day_index:
		return
	sim.state.family["supper_day"] = sim.clock.day_index
	var generator: RandomNumberGenerator = sim.rng.stream("family")
	var month: int = SimDate.from_day_index(sim.clock.day_index)["month"]
	var fitting: Array = []
	for line: Dictionary in sim.world["life"]["suppers"]:
		if (not line["months"].is_empty() and not line["months"].has(month)) \
				or sim.clock.day_index - int(sim.state.family["heard"].get(line["id"], -1000)) < int(sim.tuning["supper_again_days"]):
			continue
		var tellers: Array = present.filter(func(id: String) -> bool: return _can_tell(sim, id, line))
		if not tellers.is_empty():
			fitting.append([line["id"], tellers[generator.randi_range(0, tellers.size() - 1)]])
	if fitting.is_empty():
		return
	var chosen: Array = fitting[generator.randi_range(0, fitting.size() - 1)]
	sim.state.family["heard"][chosen[0]] = sim.clock.day_index
	_draw_closer(sim, present, int(sim.tuning["supper_regard"]))
	var needs: Dictionary = person["needs"]
	needs["company"] = mini(int(needs["company"]) + int(sim.tuning["supper_company"]), Records.NEED_MAX)
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "supper", 1, {
		"person_id": person["id"], "other_id": chosen[1], "line_id": chosen[0], "with_ids": present,
	})


static func _can_tell(sim: RefCounted, person_id: String, line: Dictionary) -> bool:
	var person: Dictionary = sim.state.people[person_id]
	var age: int = SimDate.age_on(person["birth_day"], sim.clock.day_index)
	if age < 4 or (line["school_day"] and not Behavior.plan_today(sim, person).has("away")):
		return false
	match str(line["needs"]):
		"school_child": return age <= 17 and person["schedule_id"] == sim.world["jobs"][Life.PUPIL]["schedule_id"]
		"child": return age <= 12
		"worker": return int(person["daily_wage_cents"]) > 0 and int(person["worked_minutes_today"]) > 0
		"partner": return sim.state.life["partners"].get(sim.state.main_character_id, "") == person_id
	return true


static func supper_line(sim: RefCounted, line_id: String) -> String:
	for line: Dictionary in sim.world["life"]["suppers"]:
		if line["id"] == line_id:
			return line["text"]
	return ""


static func _draw_closer(sim: RefCounted, with_ids: Array, amount: int) -> void:
	for id: String in with_ids:
		sim.state.add_regard(id, sim.state.main_character_id, amount)
		sim.state.add_regard(sim.state.main_character_id, id, amount)


# --- Round the radio ---------------------------------------------------------------

static func gather_refusal(sim: RefCounted, person: Dictionary) -> String:
	if person["at"] != Records.AT_INSIDE or person["place_id"] != _home(sim):
		return "You're not at home."
	if sim.state.households[person["household_id"]]["member_ids"].size() < 2:
		return "You live alone. Ask a neighbor in instead."
	var minute: int = sim.clock.minute_of_day
	if minute < int(sim.tuning["evening_from_minute"]) or minute > int(sim.tuning["evening_until_minute"]):
		return "The evening is the time for that, from %s." % SimDate.clock_words(int(sim.tuning["evening_from_minute"]))
	if int(sim.state.family.get("evening_day", -1)) == sim.clock.day_index:
		return "You've had your evening together. There's always tomorrow."
	return "Nobody else is at home and awake." if about(sim).is_empty() else ""


## Everyone at home comes and sits down together.
static func gather(sim: RefCounted, person: Dictionary) -> void:
	var minutes: int = int(sim.tuning["evening_minutes"])
	for id: String in [person["id"]] + about(sim):
		var member: Dictionary = sim.state.people[id]
		if id != person["id"] and ["talk", "be_guest"].has(member["action"].get("kind", "")):
			continue
		var together: Dictionary = Records.new_action("together", "player", Records.AT_INSIDE, _home(sim))
		together["room_kind"] = "living"
		together["minutes"] = minutes
		member["action"] = together


## The time together is over; logged once, for the main character.
static func after_evening(sim: RefCounted, person: Dictionary) -> void:
	if person["id"] != sim.state.main_character_id:
		return
	var present: Array = about(sim)
	_remember(sim)["evening_day"] = sim.clock.day_index
	_draw_closer(sim, present, int(sim.tuning["evening_regard"]))
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "family_evening", 1, {"person_id": person["id"], "with_ids": present})


# --- Small things asked --------------------------------------------------------------

static func on_day_start(sim: RefCounted) -> void:
	if sim.state.life.is_empty() or sim.state.main_character_id == "" or sim.state.households[sim.state.player_household_id()]["member_ids"].size() < 2:
		return
	var family: Dictionary = _remember(sim)
	family["request_due"] = int(sim.clock.day_index - int(family["request_day"]) >= int(sim.tuning["request_gap_days"]) \
			and sim.rng.stream("family").randi_range(1, 1000) <= int(sim.tuning["request_per_mille"]))


## In the evening, once the main character is at home and free, whoever wants
## something comes and asks. Never while time is passed over.
static func step(sim: RefCounted) -> void:
	if int(sim.state.family.get("request_due", 0)) == 0 or sim.state.living_on or not sim.state.life["choice"].is_empty() \
			or sim.clock.minute_of_day < int(sim.tuning["request_from_minute"]) or sim.clock.minute_of_day > int(sim.tuning["evening_until_minute"]):
		return
	var me: Dictionary = sim.state.main_character()
	if me["at"] != Records.AT_INSIDE or me["place_id"] != _home(sim) or ["sleep", "talk", "together", "eat"].has(me["action"].get("kind", "")) \
			or not sim.state.invitation.is_empty():
		return
	sim.state.family["request_due"] = 0
	if Life.ask_request(sim, sim.rng.stream("family"), about(sim)):
		sim.state.family["request_day"] = sim.clock.day_index
