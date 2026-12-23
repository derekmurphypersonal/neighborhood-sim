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


## {from_day, to_day, family, street, news: lists of events; talks, met: the
## main character's; income_cents, spent_cents; ahead: something
## in the news is still to come today}. first_event is where in the
## log the stretch begins.
static func facts(sim: RefCounted, first_event: int, from_day: int) -> Dictionary:
	var home: String = sim.state.player_household_id()
	var me: String = sim.state.main_character_id
	var made: Dictionary = {
		"from_day": from_day, "to_day": sim.clock.day_index, "family": [], "street": [], "news": [],
		"talks": 0, "met": [], "income_cents": 0, "spent_cents": 0, "ahead": false,
	}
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
				made["talks"] += 1
				if event["first_meeting"]:
					made["met"].append(event["b"] if event["a"] == me else event["a"])
		elif ours and type == "payday":
			made["income_cents"] += int(event["wages_cents"]) + int(event["other_cents"])
		elif ours and (type == "rent_paid" or type == "bill_paid"):
			made["spent_cents"] += int(event["paid_cents"])
		elif ours and type == "shopping":
			made["spent_cents"] += int(event["cost_cents"])
		elif LIFE.has(type):
			if ours:
				made["family"].append(event)
			elif not FAMILY_ONLY.has(type):
				made["street"].append(event)
	return made
