extends RefCounted
## Which events are worth a one-line notice: those that matter to the main
## character and their household. What happens to other people is only in the
## News panel. Presentation only: it reads the event log.

const Describe := preload("res://view/describe.gd")
const People := preload("res://view/people.gd")

## Money matters of the player's own household.
const HOUSEHOLD: Array[String] = ["payday", "rent_paid", "shopping", "empty_pantry", "household_short_of_money"]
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
	if OWN.has(type) and event.get("person_id", "") == sim.state.main_character_id:
		if type == "asked_family":
			var name: String = Describe.given_name(sim, event["other_id"])
			return str({"groceries": "%s is off to get the groceries.", "come_home": "%s is coming home.", "go_out": "%s is going out for some air."}.get(event["request"], "%s will see to it.")) % name
		return Describe.event(sim, event)
	return ""


static func is_conversation_of(event: Dictionary, person_id: String) -> bool:
	return event["type"] == "conversation" and (event["a"] == person_id or event["b"] == person_id)
