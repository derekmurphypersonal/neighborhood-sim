extends RefCounted
## Going into other people's homes (D-126, P-072). The main character may
## go in where someone they know, and who does not mind them, is at home and
## up. Inside they see who is there and what they are doing, talk, and are given
## a cup of something; when it is late, or everyone has gone out or to bed, they
## see themselves out. What the rooms look like is invented (D-032).

const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")


## Someone else's home, rather than a store or one's own.
static func is_someones(sim: RefCounted, building_id: String) -> bool:
	return sim.area.buildings.has(building_id) and not sim.area.is_institution(building_id) \
			and building_id != sim.state.households[sim.state.player_household_id()]["home_id"] and sim.state.household_at(building_id) != ""


## Those who live in a building and are in it, awake.
static func hosts(sim: RefCounted, building_id: String) -> Array:
	return sim.state.sorted_person_ids().filter(func(id: String) -> bool:
		var person: Dictionary = sim.state.people[id]
		return person["at"] == Records.AT_INSIDE and person["place_id"] == building_id and id != sim.state.main_character_id \
				and sim.state.households[person["household_id"]]["home_id"] == building_id \
				and not (person["action"].get("kind", "") == "sleep" and person["action"]["started"]))


## Who would ask the main character in, the warmest first.
static func welcomed_by(sim: RefCounted, building_id: String) -> Array:
	var me: String = sim.state.main_character_id
	var kind: Array = hosts(sim, building_id).filter(func(id: String) -> bool:
		return sim.state.have_met(me, id) and sim.state.regard(id, me) >= int(sim.tuning["ask_in_regard"]) \
				and SimDate.age_on(sim.state.people[id]["birth_day"], sim.clock.day_index) >= 8)
	kind.sort_custom(func(a: String, b: String) -> bool: return sim.state.regard(a, me) > sim.state.regard(b, me) or (sim.state.regard(a, me) == sim.state.regard(b, me) and a < b))
	return kind


static func is_calling_hour(sim: RefCounted) -> bool:
	return sim.clock.minute_of_day >= int(sim.tuning["call_from_minute"]) and sim.clock.minute_of_day < int(sim.tuning["call_until_minute"])


static func refusal(sim: RefCounted, building_id: String) -> String:
	if not is_someones(sim, building_id):
		return "That is not a home you can call at."
	var me: Dictionary = sim.state.main_character()
	if me["at"] == Records.AT_INSIDE and me["place_id"] == building_id:
		return "You're inside already."
	if not is_calling_hour(sim):
		return "It's no hour to be calling on people."
	var home: Array = hosts(sim, building_id)
	if home.is_empty():
		return "Nobody is up and about in there."
	if not welcomed_by(sim, building_id).is_empty():
		return ""
	if not home.any(func(id: String) -> bool: return sim.state.have_met(me["id"], id)):
		return "Nobody who's home knows you yet. Say hello at the door first."
	return "You wouldn't be asked in just now. Get on better terms first."


static func going_in(sim: RefCounted, building_id: String) -> Dictionary:
	var action: Dictionary = Records.new_action("be_in", "player", Records.AT_INSIDE, building_id)
	action["minutes"] = int(sim.tuning["call_minutes"])
	action["room_kind"] = "living"
	return action


## Whether the main character ought to leave the building they are in: the
## store has closed, or there is nobody up to be calling on, or it is late.
static func must_leave(sim: RefCounted, person: Dictionary) -> bool:
	if person["at"] != Records.AT_INSIDE:
		return false
	if sim.area.is_institution(person["place_id"]):
		return not sim.area.is_open(person["place_id"], sim.clock.weekday(), sim.clock.minute_of_day)
	return is_someones(sim, person["place_id"]) and (hosts(sim, person["place_id"]).is_empty() or not is_calling_hour(sim))


## The main character has come in at somebody's door.
static func arrived(sim: RefCounted, building_id: String) -> void:
	var by: Array = welcomed_by(sim, building_id)
	if by.is_empty():
		by = hosts(sim, building_id)
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "called_in", 1, {
		"person_id": sim.state.main_character_id, "other_id": "" if by.is_empty() else by[0], "place_id": building_id,
	})


# --- A cup of something --------------------------------------------------------------

static func cup_refusal(sim: RefCounted) -> String:
	var me: Dictionary = sim.state.main_character()
	if me["at"] != Records.AT_INSIDE or not is_someones(sim, me["place_id"]):
		return "You're not visiting anyone."
	if welcomed_by(sim, me["place_id"]).is_empty():
		return "There's nobody here to sit down with."
	if int(sim.state.goings.get("cups", {}).get(me["place_id"], -1)) == sim.clock.day_index:
		return "You've had a cup here today."
	return ""


## Sitting down at someone's kitchen table: good for both.
static func have_cup(sim: RefCounted) -> void:
	var me: Dictionary = sim.state.main_character()
	var building_id: String = me["place_id"]
	var host: String = welcomed_by(sim, building_id)[0]
	if not sim.state.goings.has("cups"):
		sim.state.goings["cups"] = {}
	sim.state.goings["cups"][building_id] = sim.clock.day_index
	for pair: Array in [[host, me["id"]], [me["id"], host]]:
		sim.state.add_regard(pair[0], pair[1], int(sim.tuning["cup_regard"]))
	for need: String in ["company", "fun", "hunger"]:
		me["needs"][need] = mini(int(me["needs"][need]) + int(sim.tuning["cup_%s" % need]), Records.NEED_MAX)
	me["spot"] = sim.area.room_of_kind(building_id, "kitchen")
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "had_cup", 1, {"person_id": me["id"], "other_id": host, "place_id": building_id})
