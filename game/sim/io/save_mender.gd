extends RefCounted
## Makes a saved game of any age fit the game as it is now (D-127, P-073).
##
## A save is never refused for its version. What it holds is compared with
## what the game expects today: whatever is missing gets the value a new game
## would give it, and whatever points at something that no longer exists (a
## building, an occupation, a happening) is let go in the gentlest way. What
## is not recognized, such as something a newer version wrote, is left where it
## is, so that nothing is lost by opening a save in an older game.
##
## THE RULE for anyone who adds to the state: give the new thing a default in
## the function that makes it (Records.new_..., or a system's fresh()). That
## alone is enough for old saves. Never look at a version number.
##
## A save made by this very version comes out exactly as it went in.

const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Life := preload("res://sim/systems/life.gd")
const Friends := preload("res://sim/systems/friends.gd")
const FamilyLife := preload("res://sim/systems/family_life.gd")
const HouseholdThings := preload("res://sim/systems/household_things.gd")
const GoingsOn := preload("res://sim/systems/goings_on.gd")

const PLACES: Array[String] = [Records.AT_INSIDE, Records.AT_OUTSIDE, Records.AT_OFFMAP]
## Actions that need another person.
const PAIRED: Array[String] = ["talk", "play_together"]
const LONG_AGO: int = -1000


## Mends the "simulation" part of a save in place. Returns what had to be
## done, for tests and for telling the player if ever that is wanted.
static func mend(saved: Dictionary, world: Dictionary) -> Array[String]:
	var notes: Array[String] = []
	saved["clock"] = _shaped(_dictionary(saved.get("clock")), {"day_index": int(SimDate.parse_iso(str(world["scenario"].get("start_date", "1950-01-01")))), "minute_of_day": 0})
	saved["clock"]["day_index"] = maxi(int(saved["clock"]["day_index"]), 0)
	saved["clock"]["minute_of_day"] = clampi(int(saved["clock"]["minute_of_day"]), 0, SimDate.MINUTES_PER_DAY - 1)
	saved["rng"] = _shaped(_dictionary(saved.get("rng")), {"master_seed": str(world["scenario"].get("default_seed", 1)), "streams": {}})
	var streams: Dictionary = saved["rng"]["streams"]
	for name: String in streams.keys():
		if typeof(streams[name]) != TYPE_DICTIONARY or not streams[name].has("seed") or not streams[name].has("state"):
			streams.erase(name)
	var state: Dictionary = saved["state"]
	_shaped(state, {"relationships": {}, "event_log": [], "next_event_id": 1, "last_abstract_day": -1, "invitation": {}, "main_character_id": "", "day_off": {}})
	for part: String in ["life", "greetings", "friends", "known", "family", "things", "street", "goings"]:
		if state.has(part) and typeof(state[part]) != TYPE_DICTIONARY:
			state.erase(part)
	_mend_people(state, world, notes)
	_mend_log(state)
	_mend_life(state, world, int(saved["clock"]["day_index"]), notes)
	_mend_the_rest(state, world, notes)
	for person_id: String in _sorted(state["people"]):
		_mend_doings(state, world, state["people"][person_id], notes)
	return notes


static func _dictionary(value: Variant) -> Dictionary:
	return value if typeof(value) == TYPE_DICTIONARY else {}


static func _sorted(record: Dictionary) -> Array:
	var keys: Array = record.keys()
	keys.sort()
	return keys


## Gives a record every field of a template that it lacks, or has as the
## wrong sort of thing. Fields the template does not know are kept.
static func _shaped(record: Dictionary, template: Dictionary) -> Dictionary:
	for field: String in template:
		var wanted: int = typeof(template[field])
		var has: int = typeof(record.get(field))
		# Whole numbers do for yes and no, which is how they are often saved.
		if has != wanted and not ([TYPE_BOOL, TYPE_INT].has(has) and [TYPE_BOOL, TYPE_INT].has(wanted)):
			record[field] = template[field].duplicate(true) if wanted == TYPE_DICTIONARY or wanted == TYPE_ARRAY else template[field]
	return record


# --- People and households --------------------------------------------------------

static func _mend_people(state: Dictionary, world: Dictionary, notes: Array[String]) -> void:
	var area: RefCounted = world["area"]
	var people: Dictionary = state["people"]
	var households: Dictionary = state["households"]
	for household_id: String in _sorted(households):
		if typeof(households[household_id]) != TYPE_DICTIONARY:
			households.erase(household_id)
			continue
		var household: Dictionary = _shaped(households[household_id], Records.new_household(household_id, "Household", ""))
		household["member_ids"] = (household["member_ids"] as Array).filter(func(id: Variant) -> bool: return people.has(id))
	for household_id: String in _sorted(households):
		var household: Dictionary = households[household_id]
		if not area.buildings.has(household["home_id"]):
			household["home_id"] = _a_home(households, area)
			notes.append("%s lives at %s now" % [household_id, household["home_id"]])
	for person_id: String in _sorted(people):
		if typeof(people[person_id]) != TYPE_DICTIONARY:
			people.erase(person_id)
			continue
		var person: Dictionary = _shaped(people[person_id], Records.new_person(person_id, "Someone", "", 0, ""))
		_shaped(person["needs"], {"hunger": Records.NEED_MAX, "rest": Records.NEED_MAX, "company": Records.NEED_MAX, "fun": Records.NEED_MAX})
		for need: String in Records.NEED_NAMES:
			person["needs"][need] = clampi(int(person["needs"][need]), 0, Records.NEED_MAX)
		if not households.has(person["household_id"]):
			person["household_id"] = _sorted(households)[0]
			notes.append("%s has a household again" % person_id)
		var members: Array = households[person["household_id"]]["member_ids"]
		if not members.has(person_id):
			members.append(person_id)
			members.sort()
		if person["job_id"] != "" and not world["jobs"].has(person["job_id"]):
			person["job_id"] = ""
		if not world["schedules"].has(person["schedule_id"]):
			person["schedule_id"] = _a_timetable(world, person)
			notes.append("%s keeps other hours" % person_id)
		if person["workplace_id"] != "" and not area.is_institution(person["workplace_id"]):
			person["workplace_id"] = ""
		_mend_place(person, households[person["household_id"]]["home_id"], area)
	for household_id: String in households:
		# Nobody in two households at once.
		households[household_id]["member_ids"] = (households[household_id]["member_ids"] as Array).filter(func(id: String) -> bool:
			return people.has(id) and people[id]["household_id"] == household_id)
	if not households.values().any(func(household: Dictionary) -> bool: return bool(household["player_controlled"])):
		var mine: String = str(people.get(state["main_character_id"], {}).get("household_id", _sorted(households)[0]))
		households[mine]["player_controlled"] = true
	if state["main_character_id"] != "" and not people.has(state["main_character_id"]):
		state["main_character_id"] = ""  # the view gives such a game one (main_character.gd, adopt)
	var relationships: Dictionary = state["relationships"]
	for key: String in relationships.keys():
		var record: Dictionary = _dictionary(relationships[key])
		if not people.has(record.get("a", "")) or not people.has(record.get("b", "")):
			relationships.erase(key)
			continue
		_shaped(record, Records.new_relationship(record["a"], record["b"]))


static func _a_home(households: Dictionary, area: RefCounted) -> String:
	var any: String = ""
	var taken: Array = households.values().map(func(household: Dictionary) -> String: return household["home_id"])
	for building_id: String in area.sorted_building_ids():
		if area.is_institution(building_id) or str(area.buildings[building_id].get("building_type", "")) == "garage":
			continue
		if not taken.has(building_id):
			return building_id
		any = building_id
	return any if any != "" else area.sorted_building_ids()[0]


## The timetable of their occupation, or that of someone with none; school or
## the nursery for a child is left to the next September.
static func _a_timetable(world: Dictionary, person: Dictionary) -> String:
	for job_id: String in [person["job_id"], Life.NO_WORK]:
		var timetable: String = str(_dictionary(world["jobs"].get(job_id, {})).get("schedule_id", ""))
		if world["schedules"].has(timetable):
			return timetable
	return _sorted(world["schedules"])[0]


static func _mend_place(person: Dictionary, home: String, area: RefCounted) -> void:
	if not PLACES.has(person["at"]) or (person["at"] == Records.AT_INSIDE and not area.buildings.has(person["place_id"])):
		person["at"] = Records.AT_INSIDE
		person["place_id"] = home
		person["spot"] = ""
		person["action"] = {}
		var door: Array = area.door_of(home)
		person["x"] = door[0]
		person["y"] = door[1]
	if person["spot"] != "" and not (area.has_interior(person["place_id"]) and area.interiors[person["place_id"]]["rooms"].has(person["spot"])):
		person["spot"] = ""


# --- What people are doing ------------------------------------------------------------

static func _mend_doings(state: Dictionary, world: Dictionary, person: Dictionary, notes: Array[String]) -> void:
	person["orders"] = (person["orders"] as Array).filter(func(order: Variant) -> bool:
		return typeof(order) == TYPE_DICTIONARY and _order_holds(state, world, order))
	if person["action"].is_empty():
		return
	if not _action_holds(state, world, person["action"]):
		notes.append("%s has stopped what they were doing" % person["id"])
		person["action"] = {}
		return
	var action: Dictionary = person["action"]
	if not action["resume"].is_empty() and not _action_holds(state, world, action["resume"]):
		action["resume"] = {}


## Whether an action, given the fields it may lack, still makes sense.
static func _action_holds(state: Dictionary, world: Dictionary, action: Dictionary) -> bool:
	_shaped(action, Records.new_action("", "idle", Records.AT_INSIDE, ""))
	if not Records.KINDS.has(action["kind"]) or not PLACES.has(action["where"]):
		return false
	if action["other_id"] != "" and not state["people"].has(action["other_id"]) and not state["households"].has(action["other_id"]):
		return false
	if PAIRED.has(action["kind"]) and not state["people"].has(action["other_id"]):
		return false
	var area: RefCounted = world["area"]
	match str(action["where"]):
		Records.AT_INSIDE:
			if not area.buildings.has(action["place_id"]):
				return false
		Records.AT_OFFMAP:
			if not area.exits.has(action["place_id"]):
				return false
		_:
			if action["place_id"] != "" and not area.buildings.has(action["place_id"]):
				return false
	if action["kind"] == "gather" and _dictionary(state.get("street")).is_empty():
		return false
	return (action["path"] as Array).all(func(point: Variant) -> bool: return typeof(point) == TYPE_ARRAY and point.size() == 2)


static func _order_holds(state: Dictionary, world: Dictionary, order: Dictionary) -> bool:
	return str(order.get("kind", "")) != "" and (not order.has("other_id") or state["people"].has(order["other_id"])) \
			and (not order.has("place_id") or world["area"].buildings.has(order["place_id"])) \
			and (not order.has("household_id") or state["households"].has(order["household_id"]))


# --- The log ----------------------------------------------------------------------------

## Every entry has its number, time and sort. Fields that came later are
## filled in by kind, so that nothing that reads the log need ask how old it is.
static func _mend_log(state: Dictionary) -> void:
	var log: Array = state["event_log"]
	var last: int = 0
	var kept: Array = []
	for entry: Variant in log:
		if typeof(entry) != TYPE_DICTIONARY or str(entry.get("type", "")) == "":
			continue
		_shaped(entry, {"id": last + 1, "day": 0, "minute": 0, "importance": 1})
		_shaped(entry, Records.EVENT_FIELDS.get(entry["type"], {}))
		if _about_nobody(state, entry):
			continue
		last = maxi(last, int(entry["id"]))
		kept.append(entry)
	state["event_log"] = kept
	state["next_event_id"] = maxi(int(state["next_event_id"]), last + 1)


## An entry about someone who is not on record cannot be told.
static func _about_nobody(state: Dictionary, entry: Dictionary) -> bool:
	for field: String in ["a", "b", "person_id", "other_id", "guest_id"]:
		if str(entry.get(field, "")) != "" and not state["people"].has(entry[field]):
			return true
	return str(entry.get("household_id", "")) != "" and not state["households"].has(entry["household_id"])


# --- Life, friends, and all that the systems remember -------------------------------------

static func _mend_life(state: Dictionary, world: Dictionary, today: int, notes: Array[String]) -> void:
	var life: Dictionary = _dictionary(state.get("life"))
	if life.is_empty():
		return
	_shaped(life, Life.fresh(today))
	var people: Dictionary = state["people"]
	for part: String in ["partners", "ill", "looking", "expecting", "gone_people"]:
		for person_id: String in life[part].keys():
			if not people.has(person_id):
				life[part].erase(person_id)
	for person_id: String in life["partners"].keys():
		if not people.has(life["partners"][person_id]):
			life["partners"].erase(person_id)
	for person_id: String in life["ill"]:
		life["ill"][person_id] = _shaped(_dictionary(life["ill"][person_id]), {"until": today + 1, "resting": 1})
	for person_id: String in life["expecting"].keys():
		var due: Dictionary = _shaped(_dictionary(life["expecting"][person_id]), {"other_id": "", "due": today + 30})
		if not people.has(due["other_id"]):
			life["expecting"].erase(person_id)
	for person_id: String in life["looking"]:
		var before: Dictionary = _shaped(_dictionary(life["looking"][person_id]), {"since": today, "schedule_id": "", "wage": 800, "job_id": ""})
		if not world["schedules"].has(before["schedule_id"]):
			before["schedule_id"] = _dictionary(world["jobs"].get(Life.FIRST_JOB, {})).get("schedule_id", people[person_id]["schedule_id"])
	for key: String in life["courting"].keys():
		var pair: Dictionary = _shaped(_dictionary(life["courting"][key]), {"a": "", "b": "", "since": today, "wedding_day": -1})
		if not people.has(pair["a"]) or not people.has(pair["b"]):
			life["courting"].erase(key)
	for part: String in ["leaving", "gone_households"]:
		for household_id: String in life[part].keys():
			if not state["households"].has(household_id):
				life[part].erase(household_id)
	life["vacant"] = (life["vacant"] as Array).filter(func(home: Variant) -> bool:
		return typeof(home) == TYPE_DICTIONARY and world["area"].buildings.has(home.get("home_id", "")) and home.has("ready"))
	if not life["choice"].is_empty() and not _choice_holds(state, world, life["choice"]):
		notes.append("a question that no longer exists is put away")
		life["choice"] = {}


static func _choice_holds(state: Dictionary, world: Dictionary, choice: Dictionary) -> bool:
	_shaped(choice, {"kind": "", "day": 0, "person_id": "", "other_id": "", "options": [], "default": "", "happening_id": "", "friend_id": "", "second_id": ""})
	for field: String in ["person_id", "other_id", "friend_id", "second_id"]:
		if choice[field] != "" and not state["people"].has(choice[field]):
			return false
	if choice["options"].is_empty() or not Life.CHOICES.has(choice["kind"]):
		return false
	if choice["kind"] == "thing":
		return (world["life"]["things"] as Array).any(func(one: Dictionary) -> bool: return one["id"] == choice.get("thing_id", ""))
	if choice["kind"] != "happening":
		return true
	var record: Dictionary = Life.worded(world, choice["happening_id"])
	var known: Array = (record.get("options", []) as Array).map(func(option: Dictionary) -> String: return option["id"])
	choice["options"] = (choice["options"] as Array).filter(func(option: String) -> bool: return known.has(option))
	if choice["options"].is_empty():
		return false
	if not choice["options"].has(choice["default"]):
		choice["default"] = choice["options"][-1]
	return true


static func _mend_the_rest(state: Dictionary, world: Dictionary, notes: Array[String]) -> void:
	var people: Dictionary = state["people"]
	var invitation: Dictionary = state["invitation"]
	if not invitation.is_empty():
		_shaped(invitation, Records.new_invitation("", "", "", 0))
		if not people.has(invitation["guest_id"]) or not people.has(invitation["inviter_id"]) or not state["households"].has(invitation["household_id"]) \
				or not ["pending", "coming", "visiting"].has(invitation["status"]):
			state["invitation"] = {}
	if not state["day_off"].is_empty():
		_shaped(state["day_off"], {"day": LONG_AGO, "reason": "asked"})
	for person_id: String in _dictionary(state.get("greetings")).keys():
		if not people.has(person_id):
			state["greetings"].erase(person_id)
	var friends: Dictionary = _dictionary(state.get("friends"))
	if not friends.is_empty():
		_shaped(friends, Friends.fresh())
		if not friends["errand"].is_empty():
			_shaped(friends["errand"], {"friend_id": "", "kind": "hello", "favor_id": "", "stage": "later", "at": 0})
			if not people.has(friends["errand"]["friend_id"]) or (friends["errand"]["favor_id"] != "" and Life.worded(world, friends["errand"]["favor_id"]).is_empty()):
				friends["errand"] = {}
	var known: Dictionary = _dictionary(state.get("known"))
	for person_id: String in known.keys():
		if not people.has(person_id) or typeof(known[person_id]) != TYPE_DICTIONARY:
			known.erase(person_id)
			continue
		for item_id: String in known[person_id]:
			known[person_id][item_id] = _shaped(_dictionary(known[person_id][item_id]), {"day": LONG_AGO, "times": 0})
	if not _dictionary(state.get("family")).is_empty():
		_shaped(state["family"], FamilyLife.fresh(0))
	var things: Dictionary = _dictionary(state.get("things"))
	if not things.is_empty():
		_shaped(things, HouseholdThings.fresh())
		if things["goal"] != "" and not (world["life"]["things"] as Array).any(func(one: Dictionary) -> bool: return one["id"] == things["goal"]):
			# What was being saved for is no longer sold: the money goes back.
			notes.append("the money put by is back in the house")
			for household: Dictionary in state["households"].values():
				if household["player_controlled"]:
					household["funds_cents"] = int(household["funds_cents"]) + int(things["saved_cents"])
					break
			things["goal"] = ""
			things["saved_cents"] = 0
	var street: Dictionary = _dictionary(state.get("street"))
	if not street.is_empty():
		_shaped(street, {"event_id": "", "home_id": "", "joined": 0})
		if not world["area"].buildings.has(street["home_id"]) \
				or not (world["life"]["street_events"] as Array).any(func(one: Dictionary) -> bool: return one["id"] == street["event_id"]):
			state.erase("street")
	if state.has("goings"):
		GoingsOn.mend(state, world)
