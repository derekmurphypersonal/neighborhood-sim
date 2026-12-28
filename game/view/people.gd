extends RefCounted
## How a resident is shown, the same everywhere: who figure_art.gd is to draw,
## their mood, their relation to the main character, and how they stand with
## them. Only reads the simulation; presentation only.

const Art := preload("res://view/figure_art.gd")
const Describe := preload("res://view/describe.gd")
const LifeWords := preload("res://view/life_words.gd")
const Confidences := preload("res://sim/systems/confidences.gd")
const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")


static func age(sim: RefCounted, person_id: String) -> int:
	return SimDate.age_on(sim.state.people[person_id]["birth_day"], sim.clock.day_index)


## Whom figure_art.gd draws for a resident.
static func subject(sim: RefCounted, person_id: String) -> Dictionary:
	var person: Dictionary = sim.state.people[person_id]
	return Art.subject(person_id, person["sex"], age(sim, person_id), person["look"], person["given_name"], person["household_id"])


## Head and shoulders in a circle, with their mood on their face.
static func portrait(c: CanvasItem, rect: Rect2, sim: RefCounted, person_id: String, mood: String = "") -> void:
	var shown: String = mood if mood != "" else str(Describe.mood(sim.state.people[person_id])["face"])
	Art.portrait(c, rect, subject(sim, person_id), shown)


static func is_main(sim: RefCounted, person_id: String) -> bool:
	return person_id == sim.state.main_character_id


static func is_family(sim: RefCounted, person_id: String) -> bool:
	return sim.state.people[person_id]["household_id"] == sim.state.player_household_id()


static func have_met(sim: RefCounted, person_id: String) -> bool:
	return is_family(sim, person_id) or sim.state.have_met(sim.state.main_character_id, person_id)


## How the main character and someone stand, in a word.
static func standing(sim: RefCounted, person_id: String) -> String:
	var me: String = sim.state.main_character_id
	if not have_met(sim, person_id):
		return "Stranger"
	return Describe.relationship_word(sim.tuning, true, sim.state.regard(me, person_id), sim.state.regard(person_id, me))


## A member of the family by relation: "your husband", "your daughter"; from
## the family record, or only "your family" where it does not say.
static func relation(sim: RefCounted, person_id: String) -> String:
	var person: Dictionary = sim.state.people[person_id]
	var female: bool = person["sex"] == "female"
	match str(person["role"]):
		"spouse": return "your wife" if female else "your husband"
		"child": return "your daughter" if female else "your son"
		"parent": return "your mother" if female else "your father"
		"sibling": return "your sister" if female else "your brother"
		"relative": return "a relative"
		"friend": return "a friend who lives with you"
	return "your family"


## What someone does, in a few words after a name: "works at the store",
## "goes to school"; "" when there is nothing much to say.
static func occupation(sim: RefCounted, person_id: String) -> String:
	var person: Dictionary = sim.state.people[person_id]
	var works_at: String = str(person["workplace_id"])
	if works_at != "" and sim.area.is_institution(works_at):
		return "works at the %s" % sim.area.institutions[works_at]["kind"]
	if int(person["daily_wage_cents"]) > 0:
		return "goes out to work"
	for day: Dictionary in sim.world["schedules"][person["schedule_id"]]["days"].values():
		if day.get("away", {}).get("kind", "") == "school":
			return "goes to school"
	return ""


## Where someone is, as far as the main character could plausibly know.
static func whereabouts(sim: RefCounted, person_id: String) -> String:
	var person: Dictionary = sim.state.people[person_id]
	match str(person["at"]):
		Records.AT_OUTSIDE:
			return "Outdoors"
		Records.AT_INSIDE:
			if sim.area.is_institution(person["place_id"]):
				return "In the %s" % sim.area.institutions[person["place_id"]]["kind"]
			if person["place_id"] == sim.state.households[person["household_id"]]["home_id"]:
				return "At home"
			if person["place_id"] == sim.state.households[sim.state.player_household_id()]["home_id"]:
				return "At your house"
			return "Out visiting"
	return "Not on the street just now"


## What the main character knows someone cares about, in a few words:
## "Likes gardening and cards. Hopes for a little shop."; "" for nothing.
static func cares(sim: RefCounted, person_id: String) -> String:
	var likes: Array[String] = []
	var rest: PackedStringArray = []
	var items: Dictionary = Confidences.known(sim, person_id)
	for item_id: String in items:
		var one: Dictionary = Confidences.record(sim, item_id)
		if one.is_empty():
			continue
		var settled: bool = int(items[item_id]["times"]) >= Confidences.STEPS
		match str(one["type"]):
			"interest": likes.append(one["name"])
			"hope": rest.append("The hope of %s came true." % one["about"] if settled else "Hopes for %s." % one["about"])
			"worry": rest.append("No longer worried about %s." % one["about"] if settled else "Worries about %s." % one["about"])
	if not likes.is_empty():
		rest.insert(0, "Likes %s." % Describe.listed(likes))
	return " ".join(rest)


## Something about someone's life just now, or where they are.
static func lately(sim: RefCounted, person_id: String) -> String:
	var now: String = LifeWords.now(sim, person_id)
	return now.left(1).to_upper() + now.substr(1) if now != "" else whereabouts(sim, person_id)


## The members of the player's household, the main character first.
static func family(sim: RefCounted) -> Array[String]:
	var ids: Array[String] = []
	for member_id: String in sim.state.households[sim.state.player_household_id()]["member_ids"]:
		if is_main(sim, member_id):
			ids.push_front(member_id)
		else:
			ids.append(member_id)
	return ids


## Everyone outside the family the main character has met, warmest first.
static func met(sim: RefCounted) -> Array[String]:
	var me: String = sim.state.main_character_id
	var ids: Array[String] = []
	var warmth: Dictionary = {}
	for person_id: String in sim.state.sorted_person_ids():
		if person_id == me or is_family(sim, person_id) or not have_met(sim, person_id):
			continue
		ids.append(person_id)
		warmth[person_id] = [sim.state.mutual_regard(me, person_id), sim.state.regard(me, person_id) + sim.state.regard(person_id, me)]
	ids.sort_custom(func(a: String, b: String) -> bool: return warmth[a] > warmth[b] if warmth[a] != warmth[b] else a < b)
	return ids
