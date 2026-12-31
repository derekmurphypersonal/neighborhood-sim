extends RefCounted
## The words for life events and for the choices they bring (docs/YEAR.md
## §3). What each answer does is the simulation's (sim/systems/life.gd); the
## everyday happenings are worded in their data. Presentation only.

const Describe := preload("res://view/describe.gd")
const People := preload("res://view/people.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const HouseholdThings := preload("res://sim/systems/household_things.gd")
const Life := preload("res://sim/systems/life.gd")
const GoingsOn := preload("res://sim/systems/goings_on.gd")


## {title, text, answers: [[id, label, hint, reason]]} for the waiting
## choice, or {}. reason is why an answer cannot be given, or "".
static func question(sim: RefCounted) -> Dictionary:
	var choice: Dictionary = sim.state.life.get("choice", {})
	if choice.is_empty():
		return {}
	var made: Dictionary = _worded(sim, choice)
	var answers: Array = []
	for option: String in choice["options"]:
		var words: Array = made["answers"].get(option, [option, ""])
		answers.append([option, words[0], words[1], Life.decide_refusal(sim, option)])
	made["answers"] = answers
	return made


static func _worded(sim: RefCounted, choice: Dictionary) -> Dictionary:
	var me: bool = choice["person_id"] == sim.state.main_character_id
	var who: String = Describe.given_name(sim, choice["person_id"])
	var other: String = Describe.given_name(sim, choice["other_id"]) if choice["other_id"] != "" else ""
	var more: String = Describe.money(int(sim.tuning["raise_cents"]))
	var less: String = Describe.money(int(sim.tuning["short_hours_cents"]))
	match choice["kind"]:
		"happening":
			var record: Dictionary = Life.happening(sim, choice)
			var answers: Dictionary = {}
			for option: Dictionary in record["options"]:
				answers[option["id"]] = [fill(sim, choice, option["label"]), fill(sim, choice, option["hint"])]
			return {"title": fill(sim, choice, record["title"]), "text": fill(sim, choice, record["text"]), "answers": answers}
		"ill":
			return {"title": "%s unwell" % ("You're" if me else who + " is"),
				"text": "%s woken up with a fever. It will pass, sooner with rest." % ("You've" if me else who + " has"), "answers": {
					"rest": ["Stay home and rest", "Better in a few days, but no pay for days missed"],
					"carry_on": ["Carry on as usual", "It will take longer to shake off"]}}
		"better_job":
			return {"title": "A better place", "text": "%s been offered better-paid work, with the same hours." % ("You've" if me else who + " has"), "answers": {
				"take": ["Take it", "%s more for each day worked" % more], "stay": ["Stay put", "Better the job you know"]}}
		"short_hours":
			return {"title": "Trouble at work", "text": "Work is slow. %s can stay on for less pay, or leave and look for something else." % ("You" if me else who), "answers": {
				"accept": ["Stay for less pay", "%s less for each day worked" % less], "leave": ["Leave and look for work", "No wage until something turns up, a few weeks perhaps"]}}
		"baby":
			var partner: String = Describe.given_name(sim, sim.state.life["partners"][sim.state.main_character_id])
			return {"title": "You two have been talking", "text": "You and %s have been wondering about %s a baby." % [partner, "adopting" if Life.adopts(sim, choice["person_id"]) else "having"], "answers": {
				"yes": ["Yes, let's", "A baby in about five months, by the game's calendar"], "not_now": ["Not just now", "There's time to think again"]}}
		"court":
			return {"title": "%s would like to see more of %s" % [other, "you" if me else who],
				"text": "%s has asked %s out walking on Sunday." % [other, "you" if me else who], "answers": {
					"yes": ["Say yes", "Who knows?"], "no": ["Say no, kindly", "%s will be a little hurt" % other]}}
		"marry":
			return {"title": "A proposal", "text": "%s and %s have been courting for a while now. %s has proposed." % ["You" if me else who, other, other], "answers": {
				"yes": ["Yes!" if me else "Give your blessing", "%s will come to live with you" % other],
				"own_home": ["Wish them a home of their own", "%s will move out after the wedding" % who],
				"wait": ["Wait a while", "They can ask again"]}}
		"thing":
			var one: Dictionary = HouseholdThings.thing(sim, choice["thing_id"])
			return {"title": "Enough put by", "text": "You've saved enough for %s. %s" % [one["name"], one["why"]], "answers": {
				"buy": ["Buy it", "Costs %s, all of it put by" % Describe.money(int(one["price_cents"]))], "wait": ["Not just yet", "The money keeps"]}}
		"name_baby":
			var girl: bool = sim.state.people[choice["person_id"]]["sex"] == "female"
			var names: Dictionary = {}
			for option: String in choice["options"]:
				names[option] = [option, ""]
			if Life.adopts(sim, choice["other_id"]):
				var both: Array[String] = [Describe.given_name(sim, choice["other_id"]), Describe.given_name(sim, sim.state.life["partners"][choice["other_id"]])]
				for at: int in 2:
					if [choice["other_id"], sim.state.life["partners"][choice["other_id"]]][at] == sim.state.main_character_id:
						both = ["You", both[1 - at]]
				return {"title": "She's here!" if girl else "He's here!", "text": "%s and %s have adopted a baby %s. What will you call %s?" % [
					both[0], both[1], "girl" if girl else "boy", "her" if girl else "him"], "answers": names}
			return {"title": "It's a %s!" % ("girl" if girl else "boy"), "text": "%s had a baby %s. What will you call %s?" % [
				"You've" if choice["other_id"] == sim.state.main_character_id else other + " has", "girl" if girl else "boy", "her" if girl else "him"], "answers": names}
	return {"title": "Something to decide", "text": "", "answers": {}}


## The words of a happening with the residents' names put in.
static func fill(sim: RefCounted, choice: Dictionary, text: String) -> String:
	var me: String = sim.state.main_character_id
	var neighbor: String = Describe.given_name(sim, choice["other_id"]) if choice["other_id"] != "" else ""
	var child: String = Describe.given_name(sim, choice["person_id"]) if choice["person_id"] != me else ""
	var friend: String = Describe.given_name(sim, choice["friend_id"]) if choice.get("friend_id", "") != "" else ""
	var second: String = Describe.given_name(sim, choice["second_id"]) if choice.get("second_id", "") != "" else "Someone"
	return text.replace("{second}", second).replace("{neighbor}", neighbor).replace("{child}", child).replace("{member}", child).replace("{friend}", friend)


## An incident as it is seen, or as it ended by itself.
static func incident(sim: RefCounted, entry: Dictionary, which: String) -> String:
	var record: Dictionary = GoingsOn.incident(sim.world, entry["incident_id"])
	if record.is_empty():
		return "Something went on along the street."
	var text: String = record["seen"] if which == "seen" else record["alone"]["text"]
	var second: String = Describe.given_name(sim, entry["second_id"]) if entry["second_id"] != "" else "Someone"
	return text.replace("{neighbor}", Describe.given_name(sim, entry["person_id"])).replace("{second}", second)


## The incident going on now, as it is seen.
static func seen(sim: RefCounted, one: Dictionary) -> String:
	return incident(sim, {"incident_id": one["id"], "person_id": one["a"], "second_id": one["b"]}, "seen")


## Something to notice in a room: the same all week.
static func room_note(sim: RefCounted, building_id: String, room_id: String) -> String:
	var kind: String = sim.area.interiors[building_id]["rooms"][room_id]["kind"]
	var lines: Array = sim.world["life"]["room_notes"].get(kind, [])
	@warning_ignore("integer_division")
	return "" if lines.is_empty() else str(lines[absi((building_id + room_id + str(sim.clock.day_index / 7)).hash()) % lines.size()])


## How an everyday happening turned out.
static func after(sim: RefCounted, event: Dictionary) -> String:
	if event["kind"] == "name_baby":
		return "The baby's name is %s." % event["option"]
	var record: Dictionary = Life.happening(sim, event)
	return fill(sim, event, str(Life.happening_option(record, event["option"]).get("after", "")))


## Something about a person's life just now, for lists and menus: "ill at
## home", "engaged to Leo"; "" when there is nothing.
static func now(sim: RefCounted, person_id: String) -> String:
	var life: Dictionary = sim.state.life
	if life.is_empty():
		return ""
	if Life.is_ill(sim, person_id):
		return "ill at home" if int(life["ill"][person_id]["resting"]) == 1 else "not feeling well"
	if life["leaving"].has(sim.state.people[person_id]["household_id"]):
		return "moving away on %s" % SimDate.weekday_name(int(life["leaving"][sim.state.people[person_id]["household_id"]]))
	for key: String in life["courting"]:
		var pair: Dictionary = life["courting"][key]
		if pair["a"] == person_id or pair["b"] == person_id:
			var other: String = Describe.given_name(sim, pair["b"] if pair["a"] == person_id else pair["a"])
			return ("engaged to %s" if int(pair["wedding_day"]) >= 0 else "courting %s") % other
	for mother_id: String in life["expecting"]:
		if mother_id == person_id or life["expecting"][mother_id]["other_id"] == person_id:
			return ("adopting a baby in %s" if Life.adopts(sim, mother_id) else "expecting a baby in %s") % Describe.MONTH_NAMES[int(SimDate.from_day_index(int(life["expecting"][mother_id]["due"]))["month"]) - 1]
	return "looking for work" if life["looking"].has(person_id) else ""


## One line about a life event.
static func event(sim: RefCounted, entry: Dictionary, who: String, other: String, house: String) -> String:
	var you: bool = who.contains("You")
	var home: String = str(sim.state.households[entry["household_id"]]["name"]) if entry.has("household_id") else ""
	match entry["type"]:
		"fell_ill": return "%s fell ill." % who if int(entry["resting"]) == 1 else "%s %s ill, but carried on." % [who, "were" if you else "was"]
		"got_better": return "%s %s well again." % [who, "are" if you else "is"]
		"better_job": return "%s took a better-paid job." % who
		"shorter_hours": return "%s took a cut in pay to keep a job." % who
		"laid_off": return "%s lost a job and is looking for work." % who
		"left_job": return "%s left a job to look for something better." % who
		"found_work": return "%s found work again." % who
		"courting": return "%s and %s are courting." % [who, other]
		"engaged": return "%s and %s are engaged. The wedding is on %s." % [who, other, _day(int(entry["wedding_day"]))]
		"married": return "%s and %s were married." % [who, other]
		"expecting": return "%s and %s are %s a baby in %s." % [who, other, "adopting" if entry.get("adopted", 0) == 1 else "expecting", Describe.MONTH_NAMES[int(SimDate.from_day_index(int(entry["due_day"]))["month"]) - 1]]
		"born":
			if entry.get("adopted", 0) == 1:
				var me: String = sim.state.main_character_id
				return "%s was adopted by %s and %s." % [who, other, "you" if entry["partner_id"] == me else Describe.given_name(sim, entry["partner_id"])]
			return "%s was born to %s." % [who, other]
		"leaving_soon": return "The %s is moving away on %s." % [home, _day(int(entry["leaving_day"]))]
		"moved_away": return "The %s has moved away." % home
		"new_neighbors": return "New neighbors: the %s moved in at %s." % [home, str(sim.area.buildings[sim.state.households[entry["household_id"]]["home_id"]]["label"]).trim_suffix(".")]
		"finished_school": return "%s finished school and started work." % who
		"started_school": return "%s started school." % who
		"school_out": return "School is out for the summer."
		"school_back": return "School begins again."
		"put_by": return "Put %s by for %s: %s of %s." % [Describe.money(int(entry["cents"])), HouseholdThings.thing(sim, entry["thing_id"]).get("name", "later"), Describe.money(int(entry["saved_cents"])), Describe.money(int(HouseholdThings.thing(sim, entry["thing_id"]).get("price_cents", 0)))]
		"bought_thing": return str(HouseholdThings.thing(sim, entry["thing_id"]).get("after", "Something new came for the house."))
		"choice": return "There was something to decide at %s." % house
		"chose": return after(sim, entry)
	return ""


static func _day(day_index: int) -> String:
	var date: Dictionary = SimDate.from_day_index(day_index)
	return "%s, %s %d" % [SimDate.weekday_name(day_index), Describe.MONTH_NAMES[int(date["month"]) - 1], date["day"]]
