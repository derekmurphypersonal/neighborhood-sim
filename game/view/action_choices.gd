extends RefCounted
## What the action menu offers for a person, a building, a room, the door or
## yourself: a title, one line, and the choices, from what the simulation
## would allow now (order_refusal, which changes nothing). A choice that
## cannot be taken is left out unless knowing why helps; then it carries the
## reason. The wording of the choices is the story's (docs/HANDOFF.md §0).
##
## A menu is {title, line, person_id, choices}; a choice is {id, label, hint,
## reason, and one of order (given to the simulation) or then (something the
## screen does: "about", "talk", "leave")}. Presentation only.

const People := preload("res://view/people.gd")
const TalkWords := preload("res://view/talk_words.gd")
const Describe := preload("res://view/describe.gd")
const Records := preload("res://sim/state/records.gd")
const StreetEvents := preload("res://sim/systems/street_events.gd")
const Confidences := preload("res://sim/systems/confidences.gd")
const MainCharacter := preload("res://sim/systems/main_character.gd")
const GoingsOn := preload("res://sim/systems/goings_on.gd")
const LifeWords := preload("res://view/life_words.gd")

const ASKS: Array[Array] = [
	["groceries", "Get the groceries"], ["come_home", "Come home"], ["go_out", "Get some air"],
]


static func menu_for(sim: RefCounted, kind: String, id: String) -> Dictionary:
	match kind:
		"person":
			if People.is_main(sim, id):
				return _yourself(sim)
			return _family(sim, id) if People.is_family(sim, id) else _neighbor(sim, id)
		"building":
			return _building(sim, id)
		"room":
			return _room(sim, id)
		"door":
			return _door(sim)
		"incident":
			return _incident(sim)
	return {}


## The three ways of talking with someone, as a menu of their own (after
## "Call on" in a building's menu).
static func approaches(sim: RefCounted, person_id: String) -> Dictionary:
	var choices: Array[Dictionary] = _talks(sim, person_id)
	return {"title": "Call on %s" % Describe.given_name(sim, person_id), "line": _standing_line(sim, person_id), "person_id": person_id, "choices": choices}


## How near something is to be right in front of you, in inches.
const BESIDE: int = 150
const AT_A_DOOR: int = 110
const NEAR_A_GATHERING: int = 460
## What the one key does not break off.
const IN_THE_MIDDLE: Array[String] = ["talk", "sleep", "shop", "work", "eat", "call_on", "together"]


## What is in front of the main character, for the one key that does it
## (P-064): {label, order} to do it at once, {label, kind, id} for a menu to
## open, or {} when there is nothing. Nearest and most pressing first.
static func nearby(sim: RefCounted) -> Dictionary:
	var me: Dictionary = sim.state.main_character()
	var doing: Dictionary = me["action"]
	if me["at"] == Records.AT_OFFMAP or (not doing.is_empty() and (IN_THE_MIDDLE.has(doing["kind"]) or not doing["started"])):
		return {}
	if at_home(sim):
		return _nearby_at_home(sim, me)
	if me["at"] == Records.AT_INSIDE:
		if _something_in_here(sim, me):
			return {"label": "See what's going on", "order": {"kind": "look_in"}}
		var room: String = me["spot"] if me["spot"] != "" else sim.area.room_of_kind(me["place_id"], "living")
		if sim.area.has_interior(me["place_id"]) and room != "" and sim.area.interiors[me["place_id"]]["rooms"][room]["kind"] == "kitchen" and refusal(sim, {"kind": "have_cup"}) == "":
			return {"label": "Have a cup of something", "order": {"kind": "have_cup"}}
		if sim.area.is_institution(me["place_id"]) and refusal(sim, {"kind": "shop"}) == "":
			return {"label": "Buy groceries", "order": {"kind": "shop"}}
		return _someone(sim, func(other: Dictionary) -> int: return 0 if other["at"] == Records.AT_INSIDE and other["place_id"] == me["place_id"] else -1)
	var here: Array = [me["x"], me["y"]]
	if refusal(sim, {"kind": "join"}) == "" and sim.area.distance_between(here, StreetEvents.middle(sim)) <= NEAR_A_GATHERING:
		return {"label": "Join in", "order": {"kind": "join"}}
	var incident: Dictionary = GoingsOn.now(sim)
	if not incident.is_empty() and not GoingsOn.is_indoors(sim, incident) and refusal(sim, {"kind": "look_in"}) == "" \
			and sim.area.distance_between(here, [incident["x"], incident["y"]]) <= NEAR_A_GATHERING:
		return {"label": "See what's going on", "order": {"kind": "look_in"}}
	var person: Dictionary = _someone(sim, func(other: Dictionary) -> int:
		return sim.area.distance_between(here, [other["x"], other["y"]]) if other["at"] == Records.AT_OUTSIDE else -1)
	if not person.is_empty():
		return person
	var nearest: String = ""
	var least: int = AT_A_DOOR
	for building_id: String in sim.area.sorted_building_ids():
		if sim.state.household_at(building_id) == "" and not sim.area.is_institution(building_id):
			continue
		var away: int = mini(sim.area.distance_between(here, sim.area.door_of(building_id)), sim.area.distance_between(here, sim.area.front_of(building_id)))
		if away <= least:
			nearest = building_id
			least = away - 1
	if nearest == "":
		return {}
	if nearest == home_of(sim):
		return {"label": "Go in", "order": {"kind": "go_home"}}
	if sim.area.is_institution(nearest):
		var enter: Dictionary = {"kind": "enter", "place_id": nearest}
		return {"label": "Go in", "order": enter} if refusal(sim, enter) == "" else {}
	return {"label": "Knock at %s" % str(sim.area.buildings[nearest]["label"]).trim_suffix("."), "kind": "building", "id": nearest}


## Whether there is an incident in the building the main character is in.
static func _something_in_here(sim: RefCounted, me: Dictionary) -> bool:
	var incident: Dictionary = GoingsOn.now(sim)
	return not incident.is_empty() and GoingsOn.is_indoors(sim, incident) and incident["place_id"] == me["place_id"] and refusal(sim, {"kind": "look_in"}) == ""


static func _nearby_at_home(sim: RefCounted, me: Dictionary) -> Dictionary:
	for person_id: String in sim.state.sorted_person_ids():
		if not People.is_family(sim, person_id) and MainCharacter.is_at_your_door(sim, person_id):
			return {"label": "Answer the door to %s" % _called(sim, person_id), "kind": "person", "id": person_id}
	var home: String = home_of(sim)
	if not sim.area.has_interior(home):
		return {}
	var living: String = sim.area.room_of_kind(home, "living")
	var room: String = me["spot"] if me["spot"] != "" else living
	for one: Array in [["kitchen", "Have %s" % Describe.meal_name(sim.clock.minute_of_day), "eat"], ["bedroom", "Lie down", "sleep"]]:
		if sim.area.interiors[home]["rooms"][room]["kind"] == one[0] and refusal(sim, {"kind": one[2]}) == "":
			return {"label": one[1], "order": {"kind": one[2]}}
	if room == living and refusal(sim, {"kind": "gather"}) == "":
		return {"label": "Gather round the radio", "order": {"kind": "gather"}}
	var person: Dictionary = _someone(sim, func(other: Dictionary) -> int:
		return 0 if other["at"] == Records.AT_INSIDE and other["place_id"] == home and (other["spot"] if other["spot"] != "" else living) == room else -1)
	if not person.is_empty() or room != living:
		return person
	return {"label": "Enjoy a pastime", "order": {"kind": "pastime"}}


## The nearest person who can be talked with. how_far gives inches, or less
## than 0 for someone who is not here.
static func _someone(sim: RefCounted, how_far: Callable) -> Dictionary:
	var nearest: String = ""
	var least: int = BESIDE
	for person_id: String in sim.state.sorted_person_ids():
		if People.is_main(sim, person_id):
			continue
		var away: int = how_far.call(sim.state.people[person_id])
		if away < 0 or away > least or refusal(sim, {"kind": "talk_to", "other_id": person_id, "approach": "chat"}) != "":
			continue
		nearest = person_id
		least = away - 1
	return {} if nearest == "" else {"label": "Talk with %s" % _called(sim, nearest), "kind": "person", "id": nearest}


static func _called(sim: RefCounted, person_id: String) -> String:
	return Describe.given_name(sim, person_id) if People.have_met(sim, person_id) else "someone new"


static func refusal(sim: RefCounted, order: Dictionary) -> String:
	return sim.order_refusal(sim.state.main_character_id, order)


# --- People ------------------------------------------------------------------

static func _yourself(sim: RefCounted) -> Dictionary:
	var me: Dictionary = sim.state.main_character()
	var choices: Array[Dictionary] = []
	var away: bool = me["at"] == Records.AT_OFFMAP
	if not away:
		_add(sim, choices, "join", "Go to %s" % str(StreetEvents.now(sim).get("name", "the street")), "", {"kind": "join"})
		if not at_home(sim):
			_add(sim, choices, "go_home", "Go home", "", {"kind": "go_home"})
		_add(sim, choices, "eat", "Eat", "Have %s in the kitchen" % Describe.meal_name(sim.clock.minute_of_day), {"kind": "eat"})
		if not me["action"].is_empty() and me["action"]["kind"] != "wait":
			_add(sim, choices, "stop", "Stop", "Leave off what you're doing", {"kind": "stop"})
	_add_work(sim, choices)
	choices.append(_choice("about", "About you", "Your needs in numbers, and everyone you know", "about"))
	return {"title": "You, %s" % me["given_name"], "line": Describe.activity(sim, me), "person_id": me["id"], "choices": choices}


static func _add_work(sim: RefCounted, choices: Array[Dictionary]) -> void:
	var work: Dictionary = sim.work_today()
	if work.is_empty() or work["day_off"]:
		return
	if work["at_work"]:
		_add(sim, choices, "leave_early", "Take the rest of the day off", "You leave now, and may lose the day's pay", {"kind": "take_day_off"})
		return
	_add(sim, choices, "go_to_work", "Go to work", "", {"kind": "go_to_work"})
	_add(sim, choices, "day_off", "Take today off", "You lose the day's pay, %s" % Describe.money(int(sim.state.main_character()["daily_wage_cents"])), {"kind": "take_day_off"})


static func _family(sim: RefCounted, person_id: String) -> Dictionary:
	var choices: Array[Dictionary] = _talks(sim, person_id)
	choices.append_array(asks(sim, person_id))
	choices.append(_about(sim, person_id))
	return {
		"title": Describe.given_name(sim, person_id), "person_id": person_id, "choices": choices,
		"line": "%s · %s" % [_capital(People.relation(sim, person_id)), _lower(Describe.activity(sim, sim.state.people[person_id]))],
	}


## What a member of the family can be asked now. If nothing, one greyed line
## saying why, unless talking is refused for the same reason.
static func asks(sim: RefCounted, person_id: String) -> Array[Dictionary]:
	var able: Array[Dictionary] = []
	var reasons: Array[String] = []
	for entry: Array in ASKS:
		var order: Dictionary = {"kind": "ask", "other_id": person_id, "request": entry[0]}
		var why: String = refusal(sim, order)
		if why == "":
			var made: Dictionary = _choice("ask_" + str(entry[0]), entry[1], "Ask %s to" % Describe.given_name(sim, person_id))
			made["order"] = order
			able.append(made)
		else:
			reasons.append(why)
	if able.is_empty() and not reasons.is_empty() and reasons.count(reasons[0]) == reasons.size() \
			and reasons[0] != refusal(sim, {"kind": "talk_to", "other_id": person_id, "approach": "chat"}):
		var greyed: Dictionary = _choice("ask", "Ask for something", "")
		greyed["reason"] = reasons[0]
		able.append(greyed)
	return able


static func _neighbor(sim: RefCounted, person_id: String) -> Dictionary:
	var choices: Array[Dictionary] = []
	if MainCharacter.is_at_your_door(sim, person_id):
		_add(sim, choices, "ask_in", "Ask them in", "To sit down with you for an hour", {"kind": "ask_in", "other_id": person_id})
	choices.append_array(_talks(sim, person_id))
	if People.have_met(sim, person_id):
		var hour: int = int(sim.tuning["invite_minute"])
		var day: String = "this evening" if sim.clock.minute_of_day < int(sim.tuning["invite_same_day_before_minute"]) else "tomorrow evening"
		_add(sim, choices, "invite", "Invite over", "To your house at %s %s, for an hour" % [Describe.twelve_hour(hour), day], {"kind": "invite", "other_id": person_id}, true)
	_add_meals(sim, choices, sim.state.people[person_id]["household_id"])
	choices.append(_about(sim, person_id))
	return {"title": Describe.given_name(sim, person_id), "line": _standing_line(sim, person_id), "person_id": person_id, "choices": choices}


## The three approaches, or one greyed line when there is no talking now.
static func _talks(sim: RefCounted, person_id: String) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	for entry: Array in TalkWords.APPROACHES:
		var order: Dictionary = {"kind": "talk_to", "other_id": person_id, "approach": entry[0]}
		var why: String = refusal(sim, order)
		if why != "":
			var greyed: Dictionary = _choice("talk", "Talk", "")
			greyed["reason"] = why
			return [greyed]
		var made: Dictionary = _choice("talk_" + str(entry[0]), entry[1], entry[2])
		made["order"] = order
		choices.append(made)
	# What they are known to care about.
	for item: Dictionary in Confidences.to_talk_about(sim, person_id):
		var interest: bool = item["type"] == "interest"
		_add(sim, choices, "talk_" + str(item["id"]), ("Talk about %s" % item["name"]) if interest else ("Ask about %s" % item["about"]),
				"" if interest else ("What they hope for" if item["type"] == "hope" else "What worries them"),
				{"kind": "talk_to", "other_id": person_id, "approach": item["id"]}, not interest)
	return choices


static func _standing_line(sim: RefCounted, person_id: String) -> String:
	var parts: PackedStringArray = [People.standing(sim, person_id) if People.have_met(sim, person_id) else "You haven't met"]
	if People.is_family(sim, person_id):
		parts = [_capital(People.relation(sim, person_id))]
	var work: String = People.occupation(sim, person_id)
	if work != "":
		parts.append(work)
	return " · ".join(parts)


static func _about(sim: RefCounted, person_id: String) -> Dictionary:
	return _choice("about", "About %s" % Describe.given_name(sim, person_id), "", "about")


# --- Places --------------------------------------------------------------------

static func _building(sim: RefCounted, building_id: String) -> Dictionary:
	var building: Dictionary = sim.area.buildings[building_id]
	var title: String = str(building["label"])
	var line: String = ""
	var choices: Array[Dictionary] = []
	var home: String = home_of(sim)
	var about: String = "About this house"
	var walk: Dictionary = {"kind": "go_to", "place_id": building_id}
	if building_id == home:
		line = "Your home"
		if at_home(sim):
			_add(sim, choices, "step_outside", "Step outside", "", walk)
		else:
			_add(sim, choices, "go_home", "Go home", "", {"kind": "go_home"}, true)
	elif sim.area.is_institution(building_id):
		about = "About this building"
		title = "The %s" % sim.area.institutions[building_id]["kind"]
		var open: bool = sim.area.is_open(building_id, sim.clock.weekday(), sim.clock.minute_of_day)
		line = "%s · %s" % [building["label"], "open now" if open else "closed now"]
		if sim.area.institutions[building_id]["kind"] == "store":
			_add(sim, choices, "shop", "Buy groceries", "For the family's pantry", {"kind": "shop"}, true)
		var me: Dictionary = sim.state.main_character()
		if me["at"] == Records.AT_INSIDE and me["place_id"] == building_id:
			_add(sim, choices, "step_outside", "Step outside", "", {"kind": "step_out"})
		elif open:
			_add(sim, choices, "enter", "Go in", "Look around, and see who comes in", {"kind": "enter", "place_id": building_id})
		_add_callers(sim, choices, building_id)
		_add(sim, choices, "go_to", "Walk to the front", "", walk)
	else:
		var households: Array[String] = []
		for household_id: String in sim.state.sorted_household_ids():
			if sim.state.households[household_id]["home_id"] == building_id:
				households.append(household_id)
		if households.is_empty():
			line = "Nobody lives here"
			about = "About this building"
		else:
			line = "The " + " and the ".join(PackedStringArray(households.map(func(h: String) -> String: return str(sim.state.households[h]["name"]))))
			var visitor: Dictionary = sim.state.main_character()
			if visitor["at"] == Records.AT_INSIDE and visitor["place_id"] == building_id:
				_add(sim, choices, "step_outside", "Step outside", "", {"kind": "step_out"})
			var going_in: Dictionary = {"kind": "go_in", "place_id": building_id}
			_add(sim, choices, "go_in", "Go in", "Sit with them a while", going_in, not refusal(sim, going_in).begins_with("Nobody is up") and not refusal(sim, going_in).begins_with("You're inside"))
			if _add_callers(sim, choices, building_id) == 0:
				var quiet: Dictionary = _choice("nobody", "Knock at the door", "")
				quiet["reason"] = _why_no_answer(sim, building_id)
				choices.append(quiet)
			if building_id == sim.state.street.get("home_id", ""):
				_add(sim, choices, "join", "Join in", "Everyone is out in front, for %s" % StreetEvents.record(sim, sim.state.street["event_id"])["name"], {"kind": "join"}, true)
				choices.push_front(choices.pop_back())
			for household_id: String in households:
				_add_meals(sim, choices, household_id)
		_add(sim, choices, "go_to", "Walk to the front", "", walk)
	choices.append(_choice("about", about, "", "about"))
	return {"title": title, "line": line, "person_id": "", "choices": choices}


## "Call on (name)" for everyone inside who would answer. Returns how many.
static func _add_callers(sim: RefCounted, choices: Array[Dictionary], building_id: String) -> int:
	var found: int = 0
	for person_id: String in sim.state.sorted_person_ids():
		var person: Dictionary = sim.state.people[person_id]
		if person["at"] != Records.AT_INSIDE or person["place_id"] != building_id or People.is_family(sim, person_id):
			continue
		if refusal(sim, {"kind": "talk_to", "other_id": person_id, "approach": "chat"}) != "":
			continue
		found += 1
		var made: Dictionary = _choice("call_" + person_id, "Call on %s" % person["given_name"], _standing_line(sim, person_id), "talk")
		made["person_id"] = person_id
		choices.append(made)
	return found


static func _why_no_answer(sim: RefCounted, building_id: String) -> String:
	var inside: Array[String] = []
	for person_id: String in sim.state.sorted_person_ids():
		var person: Dictionary = sim.state.people[person_id]
		if person["at"] == Records.AT_INSIDE and person["place_id"] == building_id:
			inside.append(refusal(sim, {"kind": "talk_to", "other_id": person_id, "approach": "chat"}))
	if inside.is_empty():
		return "Nobody is home just now."
	if inside.size() == 1 or inside.count(inside[0]) == inside.size():
		return inside[0]
	return "Everyone is asleep." if inside.all(func(why: String) -> bool: return why.ends_with("is asleep.")) else "Nobody there can come to the door just now."


## Bringing meals is offered when that household needs them; greyed only when
## it is your own pantry that is short.
static func _add_meals(sim: RefCounted, choices: Array[Dictionary], household_id: String) -> void:
	var order: Dictionary = {"kind": "bring_meals", "household_id": household_id}
	var why: String = refusal(sim, order)
	if why != "" and not why.begins_with("Your pantry"):
		return
	_add(sim, choices, "bring_meals", "Bring meals", "The %s has run short of food" % sim.state.households[household_id]["name"], order, true)


## A room of the store or of someone else's home, while one is in it.
static func _room_elsewhere(sim: RefCounted, building_id: String, room_id: String) -> Dictionary:
	var room: Dictionary = sim.area.interiors[building_id]["rooms"][room_id]
	var choices: Array[Dictionary] = []
	var me: Dictionary = sim.state.main_character()
	if _something_in_here(sim, me):
		_add(sim, choices, "look_in", "See what's going on", LifeWords.seen(sim, GoingsOn.now(sim)), {"kind": "look_in"})
	match str(room["kind"]):
		"shop":
			_add(sim, choices, "shop", "Buy groceries", "For the family's pantry", {"kind": "shop"}, true)
		"kitchen":
			_add(sim, choices, "have_cup", "Have a cup of something", "At the kitchen table", {"kind": "have_cup"}, true)
	_add(sim, choices, "stand_in", "Come in here", "", {"kind": "stand_in", "room_id": room_id}, true)
	return {"title": str(room["name"]), "line": LifeWords.room_note(sim, building_id, room_id), "person_id": "", "choices": choices}


## What is going on along the street, clicked where it is.
static func _incident(sim: RefCounted) -> Dictionary:
	var one: Dictionary = GoingsOn.now(sim)
	if one.is_empty():
		return {}
	var choices: Array[Dictionary] = []
	_add(sim, choices, "look_in", "Go and see", "You may be able to help, or not", {"kind": "look_in"}, true)
	return {"title": GoingsOn.incident(sim.world, one["id"])["title"], "line": LifeWords.seen(sim, one), "person_id": "", "choices": choices}


static func _room(sim: RefCounted, room_id: String) -> Dictionary:
	var here: String = inside(sim)
	if here != "" and here != home_of(sim) and sim.area.interiors[here]["rooms"].has(room_id):
		return _room_elsewhere(sim, here, room_id)
	var room: Dictionary = sim.area.interiors[home_of(sim)]["rooms"][room_id]
	var choices: Array[Dictionary] = []
	var line: String = "In your home"
	match str(room["kind"]):
		"kitchen":
			line = "Meals in the pantry: %d" % int(sim.state.households[sim.state.player_household_id()]["pantry_meals"])
			_add(sim, choices, "eat", "Eat", "Have %s, about half an hour" % Describe.meal_name(sim.clock.minute_of_day), {"kind": "eat"}, true)
		"bedroom":
			_add(sim, choices, "sleep", "Sleep", "Until morning, or an hour's rest by day", {"kind": "sleep"}, true)
		"living":
			if sim.state.households[sim.state.player_household_id()]["member_ids"].size() > 1:
				_add(sim, choices, "gather", "Gather round the radio", "Everyone at home, for three quarters of an hour", {"kind": "gather"}, true)
			if not sim.state.life.is_empty() and not sim.world["life"]["things"].is_empty():
				choices.append(_choice("house", "Something for the house", "What to save up for", "house"))
			_add(sim, choices, "pastime", "Enjoy a pastime", "Half an hour to yourself", {"kind": "pastime"}, true)
		_:
			_add(sim, choices, "use_room", "Go in", "", {"kind": "use_room", "room_id": room_id}, true)
	return {"title": str(room["name"]), "line": line, "person_id": "", "choices": choices}


static func _door(sim: RefCounted) -> Dictionary:
	var choices: Array[Dictionary] = []
	if at_home(sim):
		_add(sim, choices, "step_outside", "Step outside", "Out to the front of the house", {"kind": "go_to", "place_id": home_of(sim)}, true)
	else:
		_add(sim, choices, "step_outside", "Step outside", "", {"kind": "step_out"})
		_add(sim, choices, "go_home", "Go home", "", {"kind": "go_home"}, true)
	var here: String = inside(sim) if inside(sim) != "" else home_of(sim)
	return {"title": "The door" if sim.area.is_institution(here) else "The front door", "line": str(sim.area.buildings[here]["label"]), "person_id": "", "choices": choices}


# --- Small things ------------------------------------------------------------------

static func home_of(sim: RefCounted) -> String:
	return sim.state.households[sim.state.player_household_id()]["home_id"]


## The building the main character is in, if it can be seen from inside; "" otherwise.
static func inside(sim: RefCounted) -> String:
	var me: Dictionary = sim.state.main_character()
	return me["place_id"] if not me.is_empty() and me["at"] == Records.AT_INSIDE and sim.area.has_interior(me["place_id"]) else ""


static func at_home(sim: RefCounted) -> bool:
	var me: Dictionary = sim.state.main_character()
	return me["at"] == Records.AT_INSIDE and me["place_id"] == home_of(sim)


static func _choice(id: String, label: String, hint: String, then: String = "") -> Dictionary:
	return {"id": id, "label": label, "hint": hint, "reason": "", "then": then, "order": {}}


## Adds a choice that gives an order. One that would be refused is left out,
## or, when saying why helps, added greyed with the reason.
static func _add(sim: RefCounted, choices: Array[Dictionary], id: String, label: String, hint: String, order: Dictionary, say_why: bool = false) -> void:
	var why: String = refusal(sim, order)
	if why != "" and not say_why:
		return
	var made: Dictionary = _choice(id, label, hint)
	made["order"] = order
	made["reason"] = why
	choices.append(made)


static func _capital(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


static func _lower(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)
