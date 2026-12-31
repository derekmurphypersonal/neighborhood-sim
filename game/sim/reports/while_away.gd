extends RefCounted
## What happened while time was passed over (docs/YEAR.md §2), from the event
## log alone. Read-only (D-054): it sorts and counts, and the view words it.

const History := preload("res://sim/systems/history.gd")

## Life events, in the family or on the street.
const LIFE: Array[String] = [
	"fell_ill", "got_better", "better_job", "shorter_hours", "laid_off", "left_job", "found_work", "courting", "engaged",
	"married", "expecting", "born", "leaving_soon", "moved_away", "new_neighbors", "finished_school", "started_school", "birthday",
	"school_out", "school_back",
]
## Too small to mention about people who are not family.
const FAMILY_ONLY: Array[String] = ["got_better", "birthday", "shorter_hours", "better_job", "started_school"]


## How often something must have happened to be worth telling.
const OFTEN: int = 3
const MOST_MOMENTS: int = 3


## {from_day, to_day, family, street, news: lists of events; moments: up to
## three things the main character would tell, best first (_moments);
## saved_cents: how much more, or less, is in the house; ahead: something
## in the news is still to come today}. first_event is where in the
## log the stretch begins.
static func facts(sim: RefCounted, first_event: int, from_day: int) -> Dictionary:
	var home: String = sim.state.player_household_id()
	var me: String = sim.state.main_character_id
	var made: Dictionary = {
		"from_day": from_day, "to_day": sim.clock.day_index, "family": [], "street": [], "news": [],
		"moments": [], "saved_cents": 0, "put_by_cents": 0, "ahead": false,
	}
	var seen: Dictionary = {"meals": [], "came": {}, "guests": {}, "talks": {}, "met": [], "together": 0, "work": 0, "incidents": []}
	for event: Dictionary in sim.state.event_log.slice(first_event):
		var type: String = event["type"]
		var ours: bool = event.get("household_id", "") == home \
				or sim.state.people.get(event.get("person_id", ""), {}).get("household_id", "") == home \
				or sim.state.people.get(event.get("other_id", ""), {}).get("household_id", "") == home
		if type == "news":
			var record: Dictionary = History.event_by_id(sim.world, event["event_id"])
			if int(event["day"]) < sim.clock.day_index or sim.clock.minute_of_day >= History.told_from(record):
				made["news"].append(event)
			else:
				made["ahead"] = true
		elif type == "conversation":
			if event["a"] == me or event["b"] == me:
				var other: String = event["b"] if event["a"] == me else event["a"]
				if sim.state.people[other]["household_id"] != home:
					seen["talks"][other] = int(seen["talks"].get(other, 0)) + 1
				if event["first_meeting"]:
					seen["met"].append(other)
		elif type == "street_event" and int(event["eve"]) == 0 and int(event["day"]) == sim.clock.day_index:
			made["street"].append(event)
		elif type == "joined_in":
			made["family"].append(event)
		elif type == "incident_over":
			seen["incidents"].append(event)
		elif type == "friend_came":
			if event["reason"] == "meals":
				seen["meals"].append(event["person_id"])
			seen["came"][event["person_id"]] = int(seen["came"].get(event["person_id"], 0)) + 1
		elif ours and type == "visit_hosted" and (event["host_ids"] as Array).has(me):
			seen["guests"][event["guest_id"]] = int(seen["guests"].get(event["guest_id"], 0)) + 1
		elif type == "main_did":
			seen["work"] += int(event["what"] == "work")
			seen["together"] += int(event["what"] == "eat" and not (event["with_ids"] as Array).is_empty())
		elif ours and type == "payday":
			made["saved_cents"] += int(event["wages_cents"]) + int(event["other_cents"])
		elif ours and (type == "rent_paid" or type == "bill_paid"):
			made["saved_cents"] -= int(event["paid_cents"])
		elif ours and type == "bought_thing":
			made["family"].append(event)
		elif ours and type == "put_by":
			made["put_by_cents"] += int(event["cents"])
		elif ours and type == "shopping":
			made["saved_cents"] -= int(event["cost_cents"])
		elif LIFE.has(type):
			if ours:
				made["family"].append(event)
			elif not FAMILY_ONLY.has(type):
				made["street"].append(event)
	# The last few of the small things that went on along the street.
	made["street"].append_array((seen["incidents"] as Array).slice(-MOST_INCIDENTS))
	made["moments"] = _moments(seen)
	return made


## {kind, person_ids, count}, best first. kind: "meals" (a friend brought
## some), "guest" (someone spent an evening), "came" (a friend came by),
## "met", "company" (whom they saw most of), "together" (family meals), "work".
static func _moments(seen: Dictionary) -> Array:
	var found: Array = []
	if not seen["meals"].is_empty():
		found.append({"kind": "meals", "person_ids": [seen["meals"][0]], "count": seen["meals"].size()})
	for kind: Array in [["guest", "guests", 1], ["came", "came", 1]]:
		var one: String = _most(seen[kind[1]])
		if one != "" and not (kind[0] == "came" and seen["meals"].has(one) and int(seen["came"][one]) == 1):
			found.append({"kind": kind[0], "person_ids": [one], "count": seen[kind[1]][one]})
	if not seen["met"].is_empty():
		found.append({"kind": "met", "person_ids": seen["met"], "count": seen["met"].size()})
	var company: String = _most(seen["talks"])
	if company != "" and int(seen["talks"][company]) >= OFTEN:
		found.append({"kind": "company", "person_ids": [company], "count": seen["talks"][company]})
	if int(seen["together"]) >= OFTEN:
		found.append({"kind": "together", "person_ids": [], "count": seen["together"]})
	if int(seen["work"]) >= OFTEN:
		found.append({"kind": "work", "person_ids": [], "count": seen["work"]})
	return found.slice(0, MOST_MOMENTS)


## How many of the incidents nobody took a hand in are told of (P-074).
const MOST_INCIDENTS: int = 3


static func _most(counts: Dictionary) -> String:
	var best: String = ""
	for person_id: String in counts:
		if best == "" or int(counts[person_id]) > int(counts[best]):
			best = person_id
	return best
