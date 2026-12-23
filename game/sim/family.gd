extends RefCounted
## The player's own family (D-073, P-048): the record the creation screen
## makes, the check that it is sound, and the step that puts it into the
## world a new game starts from. The shape of the record is written down in
## docs/MAIN_CHARACTER.md §3. members[0] is the main character.
##
## Nothing here is random and nothing alters the world it is given: apply()
## returns a copy, so the same loaded world can start any number of games.
## A saved game holds its people itself and does not need the family again.

const SimDate := preload("res://sim/clock/sim_date.gd")
const Economy := preload("res://sim/systems/economy.gd")

const MAX_MEMBERS: int = 6
const NAME_MAX_LENGTH: int = 20
const SELF_MIN_AGE: int = 18
const SELF_MAX_AGE: int = 75
const MEMBER_MAX_AGE: int = 95
const ADULT_AGE: int = 18
const MAX_TRAITS: int = 2
const ROLES: Array[String] = ["self", "spouse", "child", "parent", "sibling", "relative", "friend"]
const SEXES: Array[String] = ["female", "male"]
const TRAITS: Array[String] = ["warm", "outgoing", "homebody", "prickly"]
## Pairs of traits one person cannot have together.
const OPPOSITES: Array = [["outgoing", "homebody"], ["warm", "prickly"]]
## How many choices there are for each part of a person's look.
const LOOK_COUNTS: Dictionary = {"skin": 6, "hair": 8, "hair_color": 7, "clothes": 10}
const DEFAULT_LOOK: Dictionary = {"skin": 1, "hair": 0, "hair_color": 0, "clothes": 0}
const DAYS_PER_WEEK: int = 7


## The ready-made family: the scenario's own player household, with its main
## character first.
static func default_family(world: Dictionary) -> Dictionary:
	var household: Dictionary = _player_household(world)
	var start: int = _start_day(world)
	var people: Array = []
	for person: Dictionary in world["persons"]:
		if person["household_id"] == household["id"]:
			people.append(person)
	var main_id: String = str(world["scenario"].get("main_character_id", ""))
	if main_id == "":
		for person: Dictionary in people:
			if _age(person, start) >= SELF_MIN_AGE:
				main_id = person["id"]
				break
	var members: Array = []
	for person: Dictionary in people:
		var age: int = _age(person, start)
		var member: Dictionary = {
			"given_name": person["given_name"],
			"role": "self" if person["id"] == main_id else str(person.get("role", "relative")),
			"sex": str(person.get("sex", SEXES[0])),
			"age": age,
			"job_id": _job_of(world, person, age),
			"traits": (person.get("traits", []) as Array).duplicate(),
			"look": (person.get("look", DEFAULT_LOOK) as Dictionary).duplicate(),
		}
		if person["id"] == main_id:
			members.push_front(member)
		else:
			members.append(member)
	return {"family_name": people[0]["family_name"], "members": members}


## What is wrong with a family, in plain sentences; empty when it is ready.
static func problems(family: Dictionary, world: Dictionary) -> Array[String]:
	var found: Array[String] = []
	var name_problem: String = _name_problem(family.get("family_name"))
	if name_problem != "":
		found.append("The family name " + name_problem)
	if typeof(family.get("members")) != TYPE_ARRAY or (family["members"] as Array).is_empty():
		found.append("There is nobody in the family yet.")
		return found
	var members: Array = family["members"]
	if members.size() > MAX_MEMBERS:
		found.append("A family can have at most %d people." % MAX_MEMBERS)
	var own_age: int = -1
	for index: int in members.size():
		if typeof(members[index]) != TYPE_DICTIONARY:
			found.append("Person %d is not filled in." % (index + 1))
			continue
		var member: Dictionary = members[index]
		var who: String = _who(member, index)
		var given_problem: String = _name_problem(member.get("given_name"))
		if given_problem != "":
			found.append("%s first name %s" % ["Your" if index == 0 else "Person %d's" % (index + 1), given_problem])
		if not SEXES.has(member.get("sex")):
			found.append("Choose man or woman for %s." % who)
		_check_role_and_age(found, member, index, who, own_age)
		if index == 0 and _is_whole(member.get("age")):
			own_age = int(member["age"])
		_check_traits(found, member.get("traits", []), who)
		_check_look(found, member.get("look"), who)
		if _is_whole(member.get("age")) and int(member["age"]) >= ADULT_AGE:
			var offered: bool = false
			for job: Dictionary in job_choices(world, int(member["age"])):
				offered = offered or job["id"] == member.get("job_id")
			if not offered:
				found.append("Choose an occupation for %s." % who)
	return found


## The occupations offered at an age: [{id, name, note}]. Children have one,
## which comes from their age.
static func job_choices(world: Dictionary, age: int) -> Array:
	var choices: Array = []
	for job: Dictionary in world["jobs"].values():
		if age >= int(job["min_age"]) and age <= int(job["max_age"]):
			choices.append({"id": job["id"], "name": job["name"], "note": job["note"]})
	return choices


## A copy of the world in which the player's household is this family, ready
## for Simulation.new_game(). A family with problems is not applied: the copy
## then has them in "errors", like a scenario that did not load.
static func apply(world: Dictionary, family: Dictionary) -> Dictionary:
	var made: Dictionary = world.duplicate()
	var wrong: Array[String] = problems(family, world)
	if not wrong.is_empty():
		made["errors"] = (world["errors"] as Array) + wrong
		return made
	var start: int = _start_day(world)
	var family_name: String = str(family["family_name"]).strip_edges()
	var household: Dictionary = _player_household(world).duplicate(true)
	var persons: Array = []
	var weekly_wages: int = 0
	for index: int in (family["members"] as Array).size():
		var member: Dictionary = family["members"][index]
		var age: int = int(member["age"])
		var job: Dictionary = world["jobs"][member["job_id"] if age >= ADULT_AGE else job_choices(world, age)[0]["id"]]
		var look: Dictionary = {}
		for part: String in LOOK_COUNTS:
			look[part] = int(member["look"][part])
		persons.append({
			"id": "%s_m%d" % [household["id"], index + 1], "type": "person",
			"given_name": str(member["given_name"]).strip_edges(), "family_name": family_name,
			"birth_date": SimDate.to_iso(_birth_day(start, age, index)),
			"household_id": household["id"], "schedule_id": job["schedule_id"],
			"traits": (member.get("traits", []) as Array).duplicate(),
			"daily_wage_cents": int(job["daily_wage_cents"]),
			"sex": member["sex"], "look": look, "role": member["role"], "job_id": job["id"],
			"provenance": {"status": "fictional"},
		})
		weekly_wages += int(job["daily_wage_cents"]) * _workdays(world["schedules"][job["schedule_id"]])
	for person: Dictionary in world["persons"]:
		if person["household_id"] != household["id"]:
			persons.append(person)

	var tuning: Dictionary = world["tuning"]
	var size: int = (family["members"] as Array).size()
	household["name"] = "%s household" % family_name
	household["pantry_meals"] = size * int(tuning["family_pantry_meals_each"])
	# Enough to live on: what wages do not cover of the rent, food and bills.
	var needed: int = int(household["weekly_rent_cents"]) + int(tuning["family_spare_cents"]) \
			+ size * int(tuning["meals_per_person_per_day"]) * DAYS_PER_WEEK * int(tuning["meal_price_cents"])
	if world["scenario"].get("household_bills", false):
		needed += Economy.usual_weekly_bills(tuning, size)
	household["other_weekly_income_cents"] = maxi(needed - weekly_wages, 0)
	var households: Array = []
	for other: Dictionary in world["households"]:
		households.append(household if other["id"] == household["id"] else other)

	made["households"] = households
	made["persons"] = persons
	made["scenario"] = (world["scenario"] as Dictionary).duplicate(true)
	made["scenario"]["main_character_id"] = persons[0]["id"]
	return made


# --- Checks --------------------------------------------------------------------

static func _name_problem(value: Variant) -> String:
	if typeof(value) != TYPE_STRING or str(value).strip_edges() == "":
		return "is empty."
	var text: String = str(value).strip_edges()
	if text.length() > NAME_MAX_LENGTH:
		return "is too long (%d letters at most)." % NAME_MAX_LENGTH
	for index: int in text.length():
		if text.unicode_at(index) < 32:
			return "has a character in it that cannot be shown."
	return ""


static func _who(member: Dictionary, index: int) -> String:
	if index == 0:
		return "yourself"
	var given: String = str(member.get("given_name", "")).strip_edges()
	return given if given != "" else "person %d" % (index + 1)


static func _check_role_and_age(found: Array[String], member: Dictionary, index: int, who: String, own_age: int) -> void:
	var role: String = str(member.get("role", ""))
	if index == 0 and role != "self":
		found.append("The first person must be you.")
	elif index > 0 and (role == "self" or not ROLES.has(role)):
		found.append("Choose how %s is related to you." % who)
	if not _is_whole(member.get("age")):
		found.append("Give an age for %s." % who)
		return
	var age: int = int(member["age"])
	if index == 0:
		if age < SELF_MIN_AGE or age > SELF_MAX_AGE:
			found.append("You must be between %d and %d years old." % [SELF_MIN_AGE, SELF_MAX_AGE])
		return
	if age < 0 or age > MEMBER_MAX_AGE:
		found.append("The age of %s must be between 0 and %d." % [who, MEMBER_MAX_AGE])
	elif role == "spouse" and age < ADULT_AGE:
		found.append("%s must be at least %d to be your husband or wife." % [who, ADULT_AGE])
	elif role == "child" and own_age >= 0 and age >= own_age:
		found.append("%s is your child, and must be younger than you." % who)
	elif role == "parent" and own_age >= 0 and age <= own_age:
		found.append("%s is your parent, and must be older than you." % who)


static func _check_traits(found: Array[String], traits: Variant, who: String) -> void:
	if typeof(traits) != TYPE_ARRAY:
		found.append("The traits of %s are not filled in." % who)
		return
	var seen: Dictionary = {}
	for one: Variant in traits:
		if not TRAITS.has(one):
			found.append("%s is not a trait the game knows (for %s)." % [str(one).capitalize(), who])
		seen[one] = true
	if (traits as Array).size() > MAX_TRAITS:
		found.append("Choose at most %d traits for %s." % [MAX_TRAITS, who])
	elif seen.size() < (traits as Array).size():
		found.append("Choose two different traits for %s." % who)
	for pair: Array in OPPOSITES:
		if seen.has(pair[0]) and seen.has(pair[1]):
			found.append("%s and %s do not go together (for %s)." % [str(pair[0]).capitalize(), pair[1], who])


static func _check_look(found: Array[String], look: Variant, who: String) -> void:
	if typeof(look) != TYPE_DICTIONARY:
		found.append("Choose a look for %s." % who)
		return
	for part: String in LOOK_COUNTS:
		var value: Variant = look.get(part)
		if not _is_whole(value) or int(value) < 0 or int(value) >= int(LOOK_COUNTS[part]):
			found.append("Choose %s for %s." % [{"skin": "a skin tone", "hair": "a hair style", "hair_color": "a hair colour", "clothes": "clothes"}[part], who])


## A whole number, also when a JSON reader has made a decimal of it.
static func _is_whole(value: Variant) -> bool:
	return value is int or (value is float and value == floorf(value))


# --- Working out ---------------------------------------------------------------

static func _player_household(world: Dictionary) -> Dictionary:
	for household: Dictionary in world["households"]:
		if household.get("player_controlled", false):
			return household
	return {}


static func _start_day(world: Dictionary) -> int:
	return int(SimDate.parse_iso(world["scenario"]["start_date"]))


static func _age(person: Dictionary, on_day: int) -> int:
	return SimDate.age_on(int(SimDate.parse_iso(person["birth_date"])), on_day)


## A date of birth that gives exactly this age on the starting day. The last
## birthday was 20 to 290 days before the start, spread by place in the list,
## so nobody's birthday falls on the start or in the weeks around it.
static func _birth_day(start: int, age: int, index: int) -> int:
	var last_birthday: Dictionary = SimDate.from_day_index(start - 20 - (index * 97 + age * 31) % 271)
	var day: int = mini(int(last_birthday["day"]), 28)  # there is a 28th in every month
	return SimDate.to_day_index(int(last_birthday["year"]) - age, int(last_birthday["month"]), day)


## The occupation a scenario's person has: the one written down, or else the
## one their age gives, or one with the same timetable.
static func _job_of(world: Dictionary, person: Dictionary, age: int) -> String:
	if str(person.get("job_id", "")) != "" and age >= ADULT_AGE:
		return person["job_id"]
	var choices: Array = job_choices(world, age)
	for job: Dictionary in choices:
		if world["jobs"][job["id"]]["schedule_id"] == person["schedule_id"]:
			return job["id"]
	return choices[0]["id"]


static func _workdays(schedule: Dictionary) -> int:
	var days: int = 0
	for kind: String in ["weekday", "saturday", "sunday"]:
		if schedule["days"][kind].has("away") and schedule["days"][kind]["away"]["kind"] == "work":
			days += 5 if kind == "weekday" else 1
	return days
