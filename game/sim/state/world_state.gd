extends RefCounted
## Mutable simulation state (D-023): people, households, relationships and
## the life-event log. It never contains or alters area data; it refers to
## buildings by ID. Record shapes are defined in records.gd.

const Records := preload("res://sim/state/records.gd")

## Every part of the state a saved game may hold.
const PARTS: Array[String] = ["people", "households", "relationships", "event_log", "next_event_id", "last_abstract_day", "invitation", "main_character_id",
		"day_off", "life", "living_on", "greetings", "friends", "known", "family", "things", "street", "goings"]

var people: Dictionary = {}
var households: Dictionary = {}
var relationships: Dictionary = {}
var event_log: Array = []
var next_event_id: int = 1
## The last day advanced at the abstract (day-by-day) level, when nobody's
## movements were followed. -1 if none.
var last_abstract_day: int = -1
## The one pending invitation to the player's home (Records.new_invitation),
## or {} (D-063).
var invitation: Dictionary = {}
## The one person the player plays (D-071). "" on a street without a main
## character and in saves made before M1-E, where the player directs the
## members of the household as before.
var main_character_id: String = ""
## The day the main character is not going to work: {day, reason}, with
## reason "asked" (the player took it off) or "moving_in" (the first day,
## which costs nothing); {} if none (P-049).
var day_off: Dictionary = {}
## What life events have to remember (systems/life.gd): who is ill, courting,
## expecting, moving, gone, and the choice waiting for the player. {} on a
## street without them, and then not saved.
var life: Dictionary = {}
## True while time is being passed over (systems/skip.gd): the main character
## lives as the other residents do. Saved only when true.
var living_on: bool = false
## When each neighbor last greeted the main character, as an absolute minute
## (systems/social.gd). Saved only when there are any.
var greetings: Dictionary = {}
## What the main character's friends have in mind (systems/friends.gd): the
## errand of the day, when one last came, favors asked and news told. {} until
## there is a friend, and then not saved.
var friends: Dictionary = {}
## What the main character has learned that people care about, and when each
## was last spoken of (systems/confidences.gd). Saved only when there is any.
var known: Dictionary = {}
## What the main character's family has told, asked and done together of an
## evening (systems/family_life.gd). Saved only when there is any.
var family: Dictionary = {}
## What the player's household is saving for, has put by and has bought
## (systems/household_things.gd). Saved only once something was chosen.
var things: Dictionary = {}
## The gathering on the street today (systems/street_events.gd); {} on other
## days, and then not saved.
var street: Dictionary = {}
## What goes on from day to day (systems/goings_on.gd). Saved only once
## there has been something.
var goings: Dictionary = {}
## Whatever a saved game held that this version does not know, such as
## something a newer one wrote: kept, and written back (D-127).
var unknown: Dictionary = {}
## The sorted IDs, kept between changes: they are asked for many times a
## minute. Not part of the state.
var _person_ids: Array = []
var _household_ids: Array = []
var _ids_for: Array = []


## Everyone who lives on the street, in order. Those who have moved away stay
## in "people", so that the log can name them, but not here. Not to be changed
## by the caller.
func sorted_person_ids() -> Array:
	_sort_ids()
	return _person_ids


func sorted_household_ids() -> Array:
	_sort_ids()
	return _household_ids


## Nobody is ever taken out of these records, so counts show every change.
func _sort_ids() -> void:
	var gone_people: Dictionary = life.get("gone_people", {})
	var gone_households: Dictionary = life.get("gone_households", {})
	if _ids_for.size() == 4 and _ids_for[0] == people.size() and _ids_for[1] == households.size() \
			and _ids_for[2] == gone_people.size() and _ids_for[3] == gone_households.size():
		return
	_ids_for = [people.size(), households.size(), gone_people.size(), gone_households.size()]
	_person_ids = people.keys().filter(func(id: String) -> bool: return not gone_people.has(id))
	_person_ids.sort()
	_household_ids = households.keys().filter(func(id: String) -> bool: return not gone_households.has(id))
	_household_ids.sort()


func has_moved_away(person_id: String) -> bool:
	return life.get("gone_people", {}).has(person_id)


func player_household_id() -> String:
	for household_id: String in sorted_household_ids():
		if households[household_id]["player_controlled"]:
			return household_id
	return ""


## The main character's record, or {} where there is none.
func main_character() -> Dictionary:
	return people.get(main_character_id, {})


## Returns the relationship record for a pair, creating it if needed.
func relationship(person_a: String, person_b: String) -> Dictionary:
	var key: String = Records.relationship_key(person_a, person_b)
	if not relationships.has(key):
		relationships[key] = Records.new_relationship(person_a, person_b)
	return relationships[key]


## How person_a regards person_b (0 if they have never met).
func regard(person_a: String, person_b: String) -> int:
	var key: String = Records.relationship_key(person_a, person_b)
	if not relationships.has(key):
		return 0
	var record: Dictionary = relationships[key]
	return record["a_to_b"] if record["a"] == person_a else record["b_to_a"]


## The household living in a building, or "".
func household_at(home_id: String) -> String:
	for household_id: String in sorted_household_ids():
		if households[household_id]["home_id"] == home_id:
			return household_id
	return ""


## Raises (or lowers) how one person regards another, creating the record if
## the two have never met. Regard stays within -100..100.
func add_regard(from_id: String, about_id: String, amount: int) -> void:
	var record: Dictionary = relationship(from_id, about_id)
	var field: String = "a_to_b" if record["a"] == from_id else "b_to_a"
	record[field] = clampi(int(record[field]) + amount, -100, 100)


## "Mutual regard" (D-060): the lower of the two directions, 0 if the two
## have never met. Only reads; never creates a record.
func mutual_regard(person_a: String, person_b: String) -> int:
	var key: String = Records.relationship_key(person_a, person_b)
	if not relationships.has(key):
		return 0
	var record: Dictionary = relationships[key]
	return mini(record["a_to_b"], record["b_to_a"])


## True if the two have a relationship record (they have met, or live together).
func have_met(person_a: String, person_b: String) -> bool:
	return relationships.has(Records.relationship_key(person_a, person_b))


## Appends an event and returns its ID. Every event has a running number,
## a day and a minute, a type and an importance (1 routine .. 3 major).
func log_event(day: int, minute: int, type: String, importance: int, details: Dictionary) -> int:
	var event: Dictionary = {
		"id": next_event_id, "day": day, "minute": minute, "type": type, "importance": importance,
	}
	event.merge(details)
	event_log.append(event)
	next_event_id += 1
	return event["id"]


func to_save() -> Dictionary:
	var saved: Dictionary = {
		"people": people,
		"households": households,
		"relationships": relationships,
		"event_log": event_log,
		"next_event_id": next_event_id,
		"last_abstract_day": last_abstract_day,
		"invitation": invitation,
		"main_character_id": main_character_id,
		"day_off": day_off,
	}
	if not life.is_empty():
		saved["life"] = life
	if living_on:
		saved["living_on"] = 1
	if not greetings.is_empty():
		saved["greetings"] = greetings
	if not friends.is_empty():
		saved["friends"] = friends
	if not known.is_empty():
		saved["known"] = known
	if not family.is_empty():
		saved["family"] = family
	if not things.is_empty():
		saved["things"] = things
	if not street.is_empty():
		saved["street"] = street
	if not goings.is_empty():
		saved["goings"] = goings
	saved.merge(unknown)
	return saved


func load_save(data: Dictionary) -> void:
	people = data["people"]
	households = data["households"]
	relationships = data["relationships"]
	event_log = data["event_log"]
	next_event_id = int(data["next_event_id"])
	last_abstract_day = int(data["last_abstract_day"])
	# Saves made before M1-C have no invitation.
	invitation = data.get("invitation", {})
	# Saves made before M1-E have no main character and simpler people.
	main_character_id = str(data.get("main_character_id", ""))
	day_off = data.get("day_off", {})
	life = data.get("life", {})
	living_on = int(data.get("living_on", 0)) == 1
	greetings = data.get("greetings", {})
	friends = data.get("friends", {})
	known = data.get("known", {})
	family = data.get("family", {})
	things = data.get("things", {})
	street = data.get("street", {})
	goings = data.get("goings", {})
	unknown = {}
	for part: String in data:
		if not PARTS.has(part):
			unknown[part] = data[part]
	_ids_for = []
	for person_id: String in people:
		Records.complete_person(people[person_id])
