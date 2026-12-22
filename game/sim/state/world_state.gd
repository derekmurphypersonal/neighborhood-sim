extends RefCounted
## Mutable simulation state (D-023): people, households, relationships and
## the life-event log. It never contains or alters area data; it refers to
## buildings by ID. Record shapes are defined in records.gd.

const Records := preload("res://sim/state/records.gd")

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


func sorted_person_ids() -> Array:
	var ids: Array = people.keys()
	ids.sort()
	return ids


func sorted_household_ids() -> Array:
	var ids: Array = households.keys()
	ids.sort()
	return ids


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
	return {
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
	for person_id: String in people:
		Records.complete_person(people[person_id])
