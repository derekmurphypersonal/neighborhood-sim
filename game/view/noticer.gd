extends RefCounted
## Which events are worth a one-line notice: those that matter to the main
## character and their household. What happens to other people is only in the
## News panel. Presentation only: it reads the event log.

const Describe := preload("res://view/describe.gd")
const People := preload("res://view/people.gd")
const LifeWords := preload("res://view/life_words.gd")
const GoingsOn := preload("res://sim/systems/goings_on.gd")
const Records := preload("res://sim/state/records.gd")

## How near an incident has to be to be noticed from outdoors, in inches.
const IN_SIGHT: int = 2600

## Money matters of the player's own household.
const HOUSEHOLD: Array[String] = ["put_by", "bought_thing", "payday", "rent_paid", "bill_paid", "shopping", "empty_pantry", "household_short_of_money"]
## Turns in someone's life (sim/systems/life.gd).
const LIFE: Array[String] = ["fell_ill", "got_better", "better_job", "shorter_hours", "laid_off", "left_job", "found_work", "courting", "engaged", "married",
		"expecting", "born", "leaving_soon", "moved_away", "finished_school", "started_school"]
## Said only when the main character is the one it is about.
const OWN: Array[String] = ["order_failed", "invitation", "invitation_declined", "guest_arrived", "helped_neighbor", "missed_work", "asked_family"]


## The line to say about an event, or "".
static func line(sim: RefCounted, event: Dictionary) -> String:
	var type: String = event["type"]
	if HOUSEHOLD.has(type) and event["household_id"] == sim.state.player_household_id():
		return Describe.event(sim, event)
	if type == "birthday" and People.is_family(sim, event["person_id"]):
		return "Happy birthday! " + Describe.event(sim, event)
	if type == "visit_hosted" and event["household_id"] == sim.state.player_household_id():
		return Describe.event(sim, event)
	if type == "friend_came" or (type == "greeted" and event["how"] == "knock"):
		if type == "greeted" and not People.have_met(sim, event["person_id"]):
			return "Someone is knocking at your door."
		if type == "friend_came" and int(event["missed"]) == 0:
			var name: String = Describe.given_name(sim, event["person_id"])
			return "%s is at the door, with %d meals for you." % [name, event["meals"]] if event["reason"] == "meals" else "%s is at the door." % name
		return Describe.event(sim, event)
	if type == "joined_in" or type == "street_event" or type == "supper" or type == "family_evening":
		return Describe.event(sim, event)
	if type == "called_in":
		var note: String = LifeWords.room_note(sim, event["place_id"], sim.area.room_of_kind(event["place_id"], "living")) if sim.area.has_interior(event["place_id"]) else ""
		return (Describe.event(sim, event) + " " + note).strip_edges()
	if type == "had_cup":
		return Describe.event(sim, event)
	if type == "incident":
		return Describe.event(sim, event) if _sees(sim, event) else ""
	if type == "chose":
		return Describe.event(sim, event)
	if LIFE.has(type):
		# The family's news, and that of people the main character knows.
		for field: String in ["person_id", "other_id"]:
			if sim.state.people.has(event.get(field, "")) and People.have_met(sim, event[field]):
				return Describe.event(sim, event)
		if type == "leaving_soon" or type == "moved_away":
			for member_id: String in sim.state.households[event["household_id"]]["member_ids"]:
				if People.have_met(sim, member_id):
					return Describe.event(sim, event)
	if type == "new_neighbors" or type == "school_out" or type == "school_back":
		return Describe.event(sim, event)
	if OWN.has(type) and event.get("person_id", "") == sim.state.main_character_id:
		if type == "asked_family":
			var name: String = Describe.given_name(sim, event["other_id"])
			return str({"groceries": "%s is off to get the groceries.", "come_home": "%s is coming home.", "go_out": "%s is going out for some air."}.get(event["request"], "%s will see to it.")) % name
		return Describe.event(sim, event)
	return ""


## Whether the main character is where they would see an incident begin: out
## on the street near it, or in the same building.
static func _sees(sim: RefCounted, event: Dictionary) -> bool:
	var me: Dictionary = sim.state.main_character()
	var one: Dictionary = GoingsOn.now(sim)
	if me.is_empty() or one.is_empty() or one["id"] != event["incident_id"]:
		return false
	if GoingsOn.is_indoors(sim, one):
		return me["at"] == Records.AT_INSIDE and me["place_id"] == one["place_id"]
	return me["at"] == Records.AT_OUTSIDE and sim.area.distance_between([me["x"], me["y"]], [one["x"], one["y"]]) <= IN_SIGHT


static func is_conversation_of(event: Dictionary, person_id: String) -> bool:
	return event["type"] == "conversation" and (event["a"] == person_id or event["b"] == person_id)
