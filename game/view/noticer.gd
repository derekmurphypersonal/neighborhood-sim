extends RefCounted
## Which events are worth a one-line notice: those that matter to the main
## character and their household. What happens to other people is only in the
## News panel. Presentation only: it reads the event log.

const Describe := preload("res://view/describe.gd")
const People := preload("res://view/people.gd")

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


static func is_conversation_of(event: Dictionary, person_id: String) -> bool:
	return event["type"] == "conversation" and (event["a"] == person_id or event["b"] == person_id)
