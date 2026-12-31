extends RefCounted
## What happens in people's lives (docs/YEAR.md §3): illness, work, courting,
## weddings, babies, moving away and moving in, and small everyday things.
##
## Neighbors' lives take their own course. Anything big in the player's
## family waits as a choice (WorldState.life["choice"]) until the player
## answers, or until midnight, when it settles the quiet way. Nobody dies.
##
## Runs once a day, on streets whose scenario asks for it ("life_events").
## Everything it remembers is in WorldState.life, so where that is empty
## nothing here runs. All chances are invented (data/tuning/life.json).
##
## People who move away stay on record, so that the log can still name them;
## WorldState.sorted_person_ids() and sorted_household_ids() leave them out.

const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const History := preload("res://sim/systems/history.gd")
const Weather := preload("res://sim/systems/weather.gd")
const HouseholdThings := preload("res://sim/systems/household_things.gd")
const Social := preload("res://sim/systems/social.gd")
const GoingsOn := preload("res://sim/systems/goings_on.gd")

const SATURDAY: int = 6
## The player's household grows no larger than this by marriage or birth.
const MOST_AT_HOME: int = 8
## Occupations whose timetables life events use (data/fiction/jobs.json).
const NO_WORK: String = "job_none"
const PUPIL: String = "job_school"
const LITTLE: String = "job_little"
const FIRST_JOB: String = "job_factory"


## The kinds of choice there are to put to the player.
const CHOICES: Array[String] = ["happening", "ill", "better_job", "short_hours", "baby", "court", "marry", "thing", "name_baby"]


## What there is to remember when nothing has happened yet.
static func fresh(today: int) -> Dictionary:
	return {
		"since": today, "partners": {}, "ill": {}, "looking": {}, "courting": {},
		"expecting": {}, "vacant": [], "leaving": {}, "gone_people": {}, "gone_households": {},
		"choice": {}, "last_choice_day": today, "asked": {}, "arrived": [], "next_id": 1,
	}


## Sets up what a street's life events need to remember.
static func begin(sim: RefCounted) -> void:
	if not sim.world["scenario"].get("life_events", false) or not sim.state.life.is_empty():
		return
	var partners: Dictionary = {}
	for source: Dictionary in sim.world["persons"]:
		if str(source.get("partner_id", "")) != "" and sim.state.people.has(source["id"]):
			partners[source["id"]] = source["partner_id"]
	# A family the player made says who is who by role instead.
	var family: Array = sim.state.households[sim.state.player_household_id()]["member_ids"]
	for roles: Array in [["self", "spouse"], ["parent", "parent"]]:
		var pair: Array = family.filter(func(id: String) -> bool: return roles.has(sim.state.people[id]["role"]))
		if pair.size() == 2 and not partners.has(pair[0]) and not partners.has(pair[1]):
			partners[pair[0]] = pair[1]
			partners[pair[1]] = pair[0]
	sim.state.life = fresh(sim.clock.day_index)
	sim.state.life["partners"] = partners
	# Two neighbor couples are already looking forward to a baby.
	var generator: RandomNumberGenerator = sim.rng.stream("life")
	for count: int in 2:
		var mothers: Array[String] = _could_expect(sim, false)
		if not mothers.is_empty():
			var mother: String = _pick(generator, mothers)
			sim.state.life["expecting"][mother] = {
				"other_id": partners[mother], "due": sim.clock.day_index + generator.randi_range(50, 130),
			}


# --- Asked by other systems -----------------------------------------------------

static func is_ill(sim: RefCounted, person_id: String) -> bool:
	return sim.state.life.get("ill", {}).has(person_id)


static func is_resting(sim: RefCounted, person_id: String) -> bool:
	return is_ill(sim, person_id) and int(sim.state.life["ill"][person_id]["resting"]) == 1


static func any_ill(sim: RefCounted, household: Dictionary) -> bool:
	for member_id: String in household["member_ids"]:
		if is_ill(sim, member_id):
			return true
	return false


## Today's timetable for a person, without the work or school that a holiday,
## the summer or an illness takes away.
static func plan_on_the_day(sim: RefCounted, person: Dictionary, plan: Dictionary) -> Dictionary:
	if not plan.has("away") or not _is_free(sim, person, plan["away"]["kind"], sim.clock.day_index):
		return plan
	var free: Dictionary = plan.duplicate()
	free.erase("away")
	return free


static func _is_free(sim: RefCounted, person: Dictionary, kind: String, day: int) -> bool:
	if sim.state.life.get("ill", {}).get(person["id"], {}).get("resting", 0) == 1:
		return true
	var today: Dictionary = History.info(sim, day)
	if kind == "school":
		return today["off"] or today["summer"]
	return today["off"] and person["workplace_id"] == ""  # the store stays open


## Whether someone who did not work on a past day had a holiday, which is paid
## as a day worked, or was ill, which is neither paid nor held against them:
## "holiday", "ill" or "".
static func excused(sim: RefCounted, person: Dictionary, day: int) -> String:
	if sim.state.life.get("ill", {}).get(person["id"], {}).get("resting", 0) == 1:
		return "ill"
	return "holiday" if History.info(sim, day)["off"] and person["workplace_id"] == "" else ""


# --- Once a day -------------------------------------------------------------------

static func on_day_start(sim: RefCounted) -> void:
	var life: Dictionary = sim.state.life
	if life.is_empty():
		return
	var generator: RandomNumberGenerator = sim.rng.stream("life")
	if not life["choice"].is_empty():
		decide(sim, life["choice"]["default"])
	_recover(sim)
	_births(sim, generator)
	_weddings(sim)
	_departures(sim)
	_arrivals(sim, generator)
	_job_hunting(sim, generator)
	_school_year(sim)
	if sim.clock.day_index < int(life["since"]) + int(sim.tuning["life_quiet_days"]):
		return
	_new_things(sim, generator)
	if life["choice"].is_empty():
		_ask_family(sim, generator)


static func _chance(sim: RefCounted, generator: RandomNumberGenerator, name: String) -> bool:
	return generator.randi_range(1, 1000) <= int(sim.tuning[name])


static func _pick(generator: RandomNumberGenerator, from: Array) -> Variant:
	return from[generator.randi_range(0, from.size() - 1)]


static func _sorted(record: Dictionary) -> Array:
	var keys: Array = record.keys()
	keys.sort()
	return keys


static func _log(sim: RefCounted, type: String, importance: int, person_id: String, details: Dictionary = {}) -> void:
	var entry: Dictionary = {"person_id": person_id, "household_id": sim.state.people[person_id]["household_id"]}
	entry.merge(details, true)
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, type, importance, entry)


static func _age(sim: RefCounted, person_id: String) -> int:
	return SimDate.age_on(sim.state.people[person_id]["birth_day"], sim.clock.day_index)


static func _is_family(sim: RefCounted, person_id: String) -> bool:
	return sim.state.people[person_id]["household_id"] == sim.state.player_household_id()


## Grown-up neighbors who are friends of the main character, both ways.
static func friends(sim: RefCounted) -> Array:
	var me: String = sim.state.main_character_id
	return _neighbors(sim).filter(func(id: String) -> bool:
		return sim.state.mutual_regard(me, id) >= int(sim.tuning["regard_friend"]) and _age(sim, id) >= int(sim.tuning["adult_min_age"]))


static func _neighbors(sim: RefCounted) -> Array:
	return sim.state.sorted_person_ids().filter(func(id: String) -> bool:
		return not _is_family(sim, id) and not sim.state.life["leaving"].has(sim.state.people[id]["household_id"]))


# --- Illness ----------------------------------------------------------------------

static func _recover(sim: RefCounted) -> void:
	var ill: Dictionary = sim.state.life["ill"]
	for person_id: String in _sorted(ill):
		if sim.clock.day_index >= int(ill[person_id]["until"]):
			ill.erase(person_id)
			_log(sim, "got_better", 1, person_id)


static func _fall_ill(sim: RefCounted, person_id: String, days: int, resting: bool) -> void:
	sim.state.life["ill"][person_id] = {"until": sim.clock.day_index + days, "resting": int(resting)}
	_log(sim, "fell_ill", 1, person_id, {"days": days, "resting": int(resting)})


# --- Work -------------------------------------------------------------------------

static func _has_job(sim: RefCounted, person_id: String) -> bool:
	return int(sim.state.people[person_id]["daily_wage_cents"]) > 0 and sim.state.people[person_id]["workplace_id"] == ""


static func _change_wage(sim: RefCounted, person_id: String, cents: int) -> void:
	var person: Dictionary = sim.state.people[person_id]
	person["daily_wage_cents"] = maxi(int(person["daily_wage_cents"]) + cents, 100)
	_log(sim, "better_job" if cents > 0 else "shorter_hours", 1, person_id, {"cents": absi(cents)})


static func _lose_job(sim: RefCounted, person_id: String, chose: bool) -> void:
	var person: Dictionary = sim.state.people[person_id]
	sim.state.life["looking"][person_id] = {
		"since": sim.clock.day_index, "schedule_id": person["schedule_id"],
		"wage": person["daily_wage_cents"], "job_id": person["job_id"],
	}
	person["schedule_id"] = sim.world["jobs"][NO_WORK]["schedule_id"]
	person["daily_wage_cents"] = 0
	_log(sim, "left_job" if chose else "laid_off", 2, person_id)


static func _job_hunting(sim: RefCounted, generator: RandomNumberGenerator) -> void:
	var looking: Dictionary = sim.state.life["looking"]
	for person_id: String in _sorted(looking):
		var before: Dictionary = looking[person_id]
		if sim.clock.day_index - int(before["since"]) < int(sim.tuning["job_search_min_days"]) \
				or not _chance(sim, generator, "job_search_per_mille"):
			continue
		var person: Dictionary = sim.state.people[person_id]
		person["schedule_id"] = before["schedule_id"]
		person["daily_wage_cents"] = before["wage"]
		person["job_id"] = before["job_id"]
		looking.erase(person_id)
		_log(sim, "found_work", 2, person_id)


# --- School -----------------------------------------------------------------------

static func _school_year(sim: RefCounted) -> void:
	var date: Dictionary = SimDate.from_day_index(sim.clock.day_index)
	var mmdd: int = int(date["month"]) * 100 + int(date["day"])
	var pupil: String = sim.world["jobs"][PUPIL]["schedule_id"]
	if mmdd == int(sim.tuning["school_out_mmdd"]):
		sim.state.log_event(sim.clock.day_index, 0, "school_out", 1, {})
		for person_id: String in sim.state.sorted_person_ids():
			var person: Dictionary = sim.state.people[person_id]
			if person["schedule_id"] == pupil and _age(sim, person_id) >= int(sim.tuning["school_leaves_age"]):
				person["schedule_id"] = sim.world["jobs"][FIRST_JOB]["schedule_id"]
				person["daily_wage_cents"] = int(sim.tuning["first_wage_cents"])
				person["job_id"] = FIRST_JOB if person["job_id"] != "" else ""
				_log(sim, "finished_school", 2, person_id)
	elif mmdd == int(sim.tuning["school_back_mmdd"]):
		sim.state.log_event(sim.clock.day_index, 0, "school_back", 1, {})
		for person_id: String in sim.state.sorted_person_ids():
			var person: Dictionary = sim.state.people[person_id]
			if person["schedule_id"] == sim.world["jobs"][LITTLE]["schedule_id"] and _age(sim, person_id) >= int(sim.tuning["school_starts_age"]):
				person["schedule_id"] = pupil
				person["job_id"] = PUPIL if person["job_id"] != "" else ""
				_log(sim, "started_school", 2, person_id)


# --- Courting and weddings ----------------------------------------------------------

## A grown-up with neither partner nor sweetheart, young enough to be courting.
static func _is_free_to_court(sim: RefCounted, person_id: String) -> bool:
	var age: int = _age(sim, person_id)
	return age >= int(sim.tuning["adult_min_age"]) and age <= int(sim.tuning["court_max_age"]) \
			and not sim.state.life["partners"].has(person_id) and _courtship_of(sim, person_id) == ""


static func _courtship_of(sim: RefCounted, person_id: String) -> String:
	for key: String in sim.state.life["courting"]:
		if sim.state.life["courting"][key]["a"] == person_id or sim.state.life["courting"][key]["b"] == person_id:
			return key
	return ""


## Pairs who could begin courting: two grown-ups of different households, near
## enough in age, on friendly terms; two women or two men if alike, otherwise
## a woman and a man. Everything after that is the same (D-112). with_family: pairs with one of the
## player's family in them (first in the pair); otherwise neighbors only.
static func _could_court(sim: RefCounted, with_family: bool, alike: bool) -> Array:
	var free: Array = sim.state.sorted_person_ids().filter(func(id: String) -> bool:
		return _is_free_to_court(sim, id) and not sim.state.life["leaving"].has(sim.state.people[id]["household_id"]))
	var pairs: Array = []
	for a: String in free:
		for b: String in free:
			var one: Dictionary = sim.state.people[a]
			var two: Dictionary = sim.state.people[b]
			if _is_family(sim, a) != with_family or _is_family(sim, b) or (not with_family and a >= b):
				continue
			if one["household_id"] == two["household_id"] or (one["sex"] == two["sex"]) != alike or one["sex"] == "" or two["sex"] == "":
				continue
			if absi(_age(sim, a) - _age(sim, b)) <= int(sim.tuning["court_age_gap"]) \
					and sim.state.mutual_regard(a, b) >= int(sim.tuning["regard_friendly"]):
				pairs.append([a, b])
	return pairs


## Which sort of courtship may begin this time (same_sex_percent).
static func _alike(sim: RefCounted, generator: RandomNumberGenerator) -> bool:
	return generator.randi_range(1, 100) <= int(sim.tuning["same_sex_percent"])


static func _begin_courting(sim: RefCounted, a: String, b: String) -> void:
	sim.state.life["courting"][Records.relationship_key(a, b)] = {"a": a, "b": b, "since": sim.clock.day_index, "wedding_day": -1}
	sim.state.add_regard(a, b, 10)
	sim.state.add_regard(b, a, 10)
	_log(sim, "courting", 2, a, {"other_id": b})


## The first Saturday after the wait.
static func _wedding_day(sim: RefCounted) -> int:
	var day: int = sim.clock.day_index + int(sim.tuning["wedding_wait_days"])
	return day + (SATURDAY - SimDate.weekday(day) + 7) % 7


static func _engage(sim: RefCounted, key: String, own_home: bool) -> void:
	var courtship: Dictionary = sim.state.life["courting"][key]
	courtship["wedding_day"] = _wedding_day(sim)
	courtship["own_home"] = int(own_home)
	_log(sim, "engaged", 2, courtship["a"], {"other_id": courtship["b"], "wedding_day": courtship["wedding_day"]})


static func _weddings(sim: RefCounted) -> void:
	var courting: Dictionary = sim.state.life["courting"]
	for key: String in _sorted(courting):
		var courtship: Dictionary = courting[key]
		if int(courtship["wedding_day"]) < 0 or sim.clock.day_index < int(courtship["wedding_day"]):
			continue
		courting.erase(key)
		var a: String = courtship["a"]
		var b: String = courtship["b"]
		sim.state.life["partners"][a] = b
		sim.state.life["partners"][b] = a
		for pair: Array in [[a, b], [b, a]]:
			sim.state.add_regard(pair[0], pair[1], 60)
		_log(sim, "married", 3, a, {"other_id": b})
		_set_up_home(sim, a, b, int(courtship.get("own_home", 0)) == 1)


## Where a couple live: a home of their own if one stands empty, or else with
## the smaller household. Someone of the player's family who stays (own_home
## false) brings their partner to live with the player; one who wants a home
## of their own, with none empty, moves away with their partner.
static func _set_up_home(sim: RefCounted, a: String, b: String, own_home: bool) -> void:
	var state: RefCounted = sim.state
	var family_one: String = a if _is_family(sim, a) else (b if _is_family(sim, b) else "")
	if family_one != "" and not own_home:
		_move_person(sim, b if family_one == a else a, state.people[family_one]["household_id"])
		return
	if not state.life["vacant"].is_empty():
		var home: Dictionary = state.life["vacant"].pop_front()
		var household_id: String = _new_household(sim, state.people[a]["family_name"], home["home_id"], 1500, 0)
		_move_person(sim, a, household_id)
		_move_person(sim, b, household_id)
		return
	if family_one != "":
		var gone: String = _new_household(sim, state.people[a]["family_name"], state.households[state.people[b]["household_id"]]["home_id"], 0, 0)
		_move_person(sim, a, gone)
		_move_person(sim, b, gone)
		_take_away(sim, gone, false)
		return
	var size_a: int = state.households[state.people[a]["household_id"]]["member_ids"].size()
	var size_b: int = state.households[state.people[b]["household_id"]]["member_ids"].size()
	if size_a <= size_b:
		_move_person(sim, b, state.people[a]["household_id"])
	else:
		_move_person(sim, a, state.people[b]["household_id"])


# --- Babies ------------------------------------------------------------------------

## Two women or two men adopt; the first of them by ID stands for both where
## a mother otherwise does.
static func adopts(sim: RefCounted, person_id: String) -> bool:
	var other: String = sim.state.life["partners"].get(person_id, "")
	return other != "" and sim.state.people[person_id]["sex"] != "" and sim.state.people[person_id]["sex"] == sim.state.people[other]["sex"]


static func _could_expect(sim: RefCounted, family: bool) -> Array[String]:
	var found: Array[String] = []
	var life: Dictionary = sim.state.life
	for person_id: String in _sorted(life["partners"]):
		var person: Dictionary = sim.state.people[person_id]
		if (person_id > life["partners"][person_id] if adopts(sim, person_id) else person["sex"] != "female") \
				or life["gone_people"].has(person_id) or life["expecting"].has(person_id) \
				or _is_family(sim, person_id) != family or life["leaving"].has(person["household_id"]):
			continue
		var age: int = _age(sim, person_id)
		if age < int(sim.tuning["expect_min_age"]) or age > int(sim.tuning["expect_max_age"]):
			continue
		var members: Array = sim.state.households[person["household_id"]]["member_ids"]
		var children: Array = members.filter(func(id: String) -> bool: return _age(sim, id) < int(sim.tuning["adult_min_age"]))
		if children.size() >= int(sim.tuning["expect_most_children"]) or members.size() >= MOST_AT_HOME \
				or children.any(func(id: String) -> bool: return _age(sim, id) < 1):
			continue
		found.append(person_id)
	return found


static func _expect(sim: RefCounted, mother_id: String) -> void:
	var other: String = sim.state.life["partners"][mother_id]
	sim.state.life["expecting"][mother_id] = {"other_id": other, "due": sim.clock.day_index + int(sim.tuning["expect_told_days"])}
	_log(sim, "expecting", 2, mother_id, {"other_id": other, "due_day": sim.state.life["expecting"][mother_id]["due"], "adopted": int(adopts(sim, mother_id))})


static func _births(sim: RefCounted, generator: RandomNumberGenerator) -> void:
	var life: Dictionary = sim.state.life
	for mother_id: String in _sorted(life["expecting"]):
		var due: Dictionary = life["expecting"][mother_id]
		if sim.clock.day_index < int(due["due"]):
			continue
		life["expecting"].erase(mother_id)
		var mother: Dictionary = sim.state.people[mother_id]
		var sex: String = _pick(generator, ["female", "male"])
		var household: Dictionary = sim.state.households[mother["household_id"]]
		var taken: Array = (household["member_ids"] as Array).map(func(id: String) -> String: return sim.state.people[id]["given_name"])
		var names: Array = (sim.world["life"]["baby_names"][sex] as Array).filter(func(one: String) -> bool: return not taken.has(one))
		var first: int = generator.randi_range(0, names.size() - 1)
		var baby: Dictionary = Records.new_person(_new_id(sim, "born"), names[first], mother["family_name"], sim.clock.day_index, household["id"])
		baby["schedule_id"] = sim.world["jobs"][LITTLE]["schedule_id"]
		baby["sex"] = sex
		baby["look"] = {"skin": int(mother["look"].get("skin", 0)), "hair": 1, "hair_color": int(mother["look"].get("hair_color", 0)), "clothes": generator.randi_range(0, 9)}
		var family: bool = _is_family(sim, mother_id)
		if family:
			baby["role"] = "child" if [mother_id, due["other_id"]].has(sim.state.main_character_id) else "relative"
			baby["job_id"] = LITTLE
		_settle_in(sim, baby)
		_log(sim, "born", 3, baby["id"], {"other_id": mother_id, "partner_id": due["other_id"], "adopted": int(adopts(sim, mother_id))})
		if family and life["choice"].is_empty():
			var offered: Array[String] = []
			for index: int in 3:
				offered.append(names[(first + index) % names.size()])
			_ask(sim, "name_baby", baby["id"], mother_id, offered, offered[0])


# --- Moving away and moving in --------------------------------------------------------

static func _departures(sim: RefCounted) -> void:
	var leaving: Dictionary = sim.state.life["leaving"]
	for household_id: String in _sorted(leaving):
		if sim.clock.day_index >= int(leaving[household_id]):
			leaving.erase(household_id)
			_take_away(sim, household_id, true)


## Households that may decide to move: not the storekeeper's, nor one in the
## middle of an illness, a courtship or waiting for a baby.
static func _could_leave(sim: RefCounted) -> Array[String]:
	var found: Array[String] = []
	var life: Dictionary = sim.state.life
	for household_id: String in sim.state.sorted_household_ids():
		var household: Dictionary = sim.state.households[household_id]
		var settled: bool = not household["player_controlled"] and not life["leaving"].has(household_id) and not any_ill(sim, household)
		for member_id: String in household["member_ids"]:
			settled = settled and sim.state.people[member_id]["workplace_id"] == "" and not life["expecting"].has(member_id) \
					and _courtship_of(sim, member_id) == ""
		if settled:
			found.append(household_id)
	return found


## A household leaves the street for good. leaves_empty: its home can be let.
static func _take_away(sim: RefCounted, household_id: String, leaves_empty: bool) -> void:
	var life: Dictionary = sim.state.life
	var household: Dictionary = sim.state.households[household_id]
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "moved_away", 2, {"household_id": household_id, "home_id": household["home_id"]})
	life["gone_households"][household_id] = sim.clock.day_index
	for member_id: String in household["member_ids"]:
		var person: Dictionary = sim.state.people[member_id]
		_set_down(sim, person)
		life["gone_people"][member_id] = sim.clock.day_index
		life["looking"].erase(member_id)
		person["at"] = Records.AT_OFFMAP
		person["place_id"] = ""
		person["spot"] = ""
		if sim.state.invitation.get("guest_id", "") == member_id:
			sim.state.invitation = {}
	if leaves_empty:
		_leave_empty(sim, household["home_id"])


static func _leave_empty(sim: RefCounted, home_id: String) -> void:
	var generator: RandomNumberGenerator = sim.rng.stream("life")
	sim.state.life["vacant"].append({
		"home_id": home_id, "since": sim.clock.day_index,
		"ready": sim.clock.day_index + generator.randi_range(int(sim.tuning["vacant_min_days"]), int(sim.tuning["vacant_max_days"])),
	})


static func _arrivals(sim: RefCounted, _generator: RandomNumberGenerator) -> void:
	var life: Dictionary = sim.state.life
	for index: int in range(life["vacant"].size() - 1, -1, -1):
		var home: Dictionary = life["vacant"][index]
		if sim.clock.day_index < int(home["ready"]):
			continue
		for group: Dictionary in sim.world["life"]["newcomers"]:
			if life["arrived"].has(group["id"]):
				continue
			life["arrived"].append(group["id"])
			life["vacant"].remove_at(index)
			_move_in(sim, group, home["home_id"])
			break


static func _move_in(sim: RefCounted, group: Dictionary, home_id: String) -> void:
	var household_id: String = _new_household(sim, "", home_id, int(group["funds_cents"]), int(group["other_weekly_income_cents"]))
	var household: Dictionary = sim.state.households[household_id]
	household["name"] = group["name"]
	var ids: Array[String] = []
	for source: Dictionary in group["persons"]:
		var person: Dictionary = Records.new_person(_new_id(sim, "came"), source["given_name"], source["family_name"],
				int(SimDate.parse_iso(source["birth_date"])), household_id)
		person["schedule_id"] = source["schedule_id"]
		person["daily_wage_cents"] = int(source["daily_wage_cents"])
		person["traits"] = (source["traits"] as Array).duplicate()
		person["sex"] = source["sex"]
		person["look"] = (source["look"] as Dictionary).duplicate()
		_settle_in(sim, person)
		ids.append(person["id"])
	for index: int in ids.size():
		var partner: int = int(group["persons"][index]["partner"])
		if partner >= 0:
			sim.state.life["partners"][ids[index]] = ids[partner]
	household["pantry_meals"] = ids.size() * int(sim.tuning["family_pantry_meals_each"])
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "new_neighbors", 2, {"household_id": household_id, "person_id": ids[0]})


static func _new_id(sim: RefCounted, prefix: String) -> String:
	var number: int = sim.state.life["next_id"]
	sim.state.life["next_id"] = number + 1
	return "%s_%04d" % [prefix, number]


static func _new_household(sim: RefCounted, family_name: String, home_id: String, funds: int, other_income: int) -> String:
	var household: Dictionary = Records.new_household(_new_id(sim, "hh_new"), "%s household" % family_name, home_id)
	household["funds_cents"] = funds
	household["weekly_rent_cents"] = int(sim.tuning["newcomer_rent_cents"])
	household["other_weekly_income_cents"] = other_income
	household["pantry_meals"] = 2 * int(sim.tuning["family_pantry_meals_each"])
	sim.state.households[household["id"]] = household
	return household["id"]


## A new person joins their household, at home, knowing and liking it.
static func _settle_in(sim: RefCounted, person: Dictionary) -> void:
	sim.state.people[person["id"]] = person
	_put_home(sim, person)
	_join(sim, person, sim.state.households[person["household_id"]])


static func _join(sim: RefCounted, person: Dictionary, household: Dictionary) -> void:
	for member_id: String in household["member_ids"]:
		var record: Dictionary = sim.state.relationship(person["id"], member_id)
		record["kin"] = true
		for field: String in ["a_to_b", "b_to_a"]:
			record[field] = maxi(int(record[field]), int(sim.tuning["kin_starting_regard"]))
	household["member_ids"].append(person["id"])
	household["member_ids"].sort()


static func _put_home(sim: RefCounted, person: Dictionary) -> void:
	var home: String = sim.state.households[person["household_id"]]["home_id"]
	var door: Array = sim.area.door_of(home)
	person["at"] = Records.AT_INSIDE
	person["place_id"] = home
	person["spot"] = ""
	person["x"] = door[0]
	person["y"] = door[1]


## Whatever they were doing is over, with nobody left talking to them.
static func _set_down(sim: RefCounted, person: Dictionary) -> void:
	match str(person["action"].get("kind", "")):
		"talk": Social.end_talk_early(sim, person)
		"play_together": Social.end_play_together(sim, person)
	person["action"] = {}
	person["orders"] = []


## Moves a person into another household. A home left with nobody can be let.
static func _move_person(sim: RefCounted, person_id: String, household_id: String) -> void:
	var person: Dictionary = sim.state.people[person_id]
	var old: Dictionary = sim.state.households[person["household_id"]]
	_set_down(sim, person)
	old["member_ids"].erase(person_id)
	person["household_id"] = household_id
	var household: Dictionary = sim.state.households[household_id]
	_join(sim, person, household)
	if household["player_controlled"]:
		person["role"] = "spouse" if sim.state.life["partners"].get(person_id, "") == sim.state.main_character_id else "relative"
	else:
		person["role"] = ""
	_put_home(sim, person)
	if old["member_ids"].is_empty():
		sim.state.life["gone_households"][old["id"]] = sim.clock.day_index
		sim.state.life["leaving"].erase(old["id"])
		_leave_empty(sim, old["home_id"])


# --- What comes up among the neighbors ---------------------------------------------------

static func _new_things(sim: RefCounted, generator: RandomNumberGenerator) -> void:
	var life: Dictionary = sim.state.life
	if _chance(sim, generator, "illness_per_mille"):
		var well: Array = _neighbors(sim).filter(func(id: String) -> bool:
			return not life["ill"].has(id) and sim.state.people[id]["workplace_id"] == "")
		if not well.is_empty():
			_fall_ill(sim, _pick(generator, well), _days_ill(sim, generator), true)
	for change: String in ["layoff", "raise"]:
		if not _chance(sim, generator, change + "_per_mille"):
			continue
		var workers: Array = _neighbors(sim).filter(func(id: String) -> bool: return _has_job(sim, id))
		if workers.is_empty():
			continue
		if change == "layoff":
			_lose_job(sim, _pick(generator, workers), false)
		else:
			_change_wage(sim, _pick(generator, workers), int(sim.tuning["raise_cents"]))
	if _chance(sim, generator, "court_per_mille"):
		var pairs: Array = _could_court(sim, false, _alike(sim, generator))
		if not pairs.is_empty():
			var pair: Array = _pick(generator, pairs)
			_begin_courting(sim, pair[0], pair[1])
	for key: String in _sorted(life["courting"]):
		var courtship: Dictionary = life["courting"][key]
		if not _is_family(sim, courtship["a"]) and _ready_to_marry(sim, courtship) and _chance(sim, generator, "engaged_per_mille"):
			_engage(sim, key, true)
	if _chance(sim, generator, "expect_per_mille"):
		var mothers: Array[String] = _could_expect(sim, false)
		if not mothers.is_empty():
			_expect(sim, _pick(generator, mothers))
	# One household at a time, and never when a home already stands empty.
	if _chance(sim, generator, "move_per_mille") and life["leaving"].is_empty() and life["vacant"].is_empty():
		var households: Array[String] = _could_leave(sim)
		if not households.is_empty() and life["arrived"].size() < sim.world["life"]["newcomers"].size():
			var household_id: String = _pick(generator, households)
			life["leaving"][household_id] = sim.clock.day_index + int(sim.tuning["move_notice_days"])
			sim.state.log_event(sim.clock.day_index, 0, "leaving_soon", 2, {
				"household_id": household_id, "leaving_day": life["leaving"][household_id],
			})


static func _days_ill(sim: RefCounted, generator: RandomNumberGenerator) -> int:
	return generator.randi_range(int(sim.tuning["illness_min_days"]), int(sim.tuning["illness_max_days"]))


static func _ready_to_marry(sim: RefCounted, courtship: Dictionary) -> bool:
	return int(courtship["wedding_day"]) < 0 and sim.clock.day_index - int(courtship["since"]) >= int(sim.tuning["court_min_days"])


# --- Choices for the player's family --------------------------------------------------------

## For other systems with something to put to the player.
static func ask(sim: RefCounted, kind: String, person_id: String, other_id: String, options: Array, default: String, details: Dictionary = {}) -> void:
	_ask(sim, kind, person_id, other_id, options, default, details)


## An everyday choice out of the blue (goings_on.gd). Returns whether there was one.
static func surprise(sim: RefCounted, generator: RandomNumberGenerator) -> bool:
	return _happening(sim, generator)


static func _ask(sim: RefCounted, kind: String, person_id: String, other_id: String, options: Array, default: String, details: Dictionary = {}) -> void:
	var choice: Dictionary = {
		"kind": kind, "day": sim.clock.day_index, "person_id": person_id, "other_id": other_id,
		"options": options, "default": default, "happening_id": "", "friend_id": "", "second_id": "",
	}
	choice.merge(details, true)
	sim.state.life["choice"] = choice
	sim.state.life["last_choice_day"] = sim.clock.day_index
	sim.state.life["asked"][kind] = sim.clock.day_index
	_log(sim, "choice", 3, person_id, {"kind": kind})


static func _ask_family(sim: RefCounted, generator: RandomNumberGenerator) -> void:
	var life: Dictionary = sim.state.life
	if sim.clock.day_index - int(life["last_choice_day"]) < int(sim.tuning["family_choice_gap_days"]) \
			or not _chance(sim, generator, "family_choice_per_mille"):
		return
	# A proposal long in coming is not put off by small things.
	for key: String in _sorted(life["courting"]):
		var courtship: Dictionary = life["courting"][key]
		if _is_family(sim, courtship["a"]) and _ready_to_marry(sim, courtship):
			var at_home: int = sim.state.households[sim.state.player_household_id()]["member_ids"].size()
			var options: Array[String] = ["yes", "wait"]
			if courtship["a"] != sim.state.main_character_id:
				options = ["yes", "own_home", "wait"] if at_home < MOST_AT_HOME else ["own_home", "wait"]
			_ask(sim, "marry", courtship["a"], courtship["b"], options, "wait")
			return
	if generator.randi_range(1, 100) <= int(sim.tuning["family_happening_percent"]):
		if _happening(sim, generator):
			return
	var family: Array = sim.state.households[sim.state.player_household_id()]["member_ids"]
	var workers: Array = family.filter(func(id: String) -> bool: return _has_job(sim, id))
	var kinds: Array[Array] = []
	for person_id: String in workers:
		kinds.append(["better_job", person_id, "", ["take", "stay"], "stay"])
		kinds.append(["short_hours", person_id, "", ["accept", "leave"], "accept"])
	for person_id: String in family:
		var away: bool = workers.has(person_id) or sim.state.people[person_id]["schedule_id"] == sim.world["jobs"][PUPIL]["schedule_id"]
		if away and not life["ill"].has(person_id):
			kinds.append(["ill", person_id, "", ["rest", "carry_on"], "rest"])
	for mother_id: String in _could_expect(sim, true):
		# The question is for the couple the player is one of.
		if [mother_id, life["partners"][mother_id]].has(sim.state.main_character_id):
			kinds.append(["baby", mother_id, life["partners"][mother_id], ["yes", "not_now"], "not_now"])
	for pair: Array in _could_court(sim, true, _alike(sim, generator)):
		kinds.append(["court", pair[0], pair[1], ["yes", "no"], "no"])
	kinds = kinds.filter(func(one: Array) -> bool:
		return sim.clock.day_index - int(life["asked"].get(one[0], -1000)) >= int(ASK_AGAIN.get(one[0], 30)))
	if kinds.is_empty():
		_happening(sim, generator)
		return
	var chosen: Array = _pick(generator, kinds)
	_ask(sim, chosen[0], chosen[1], chosen[2], chosen[3], chosen[4])


## How many days before the same sort of question comes again.
const ASK_AGAIN: Dictionary = {"better_job": 90, "short_hours": 120, "ill": 45, "baby": 75, "court": 40}


## One of the small everyday things, if one suits the family and the season
## and has not come up before (or, once all have, lately).
static func _happening(sim: RefCounted, generator: RandomNumberGenerator) -> bool:
	var month: int = SimDate.from_day_index(sim.clock.day_index)["month"]
	var fitting: Array = []
	for record: Dictionary in sim.world["life"]["happenings"]:
		if not record["months"].is_empty() and not record["months"].has(month):
			continue
		if sim.clock.day_index - int(sim.state.life["asked"].get(record["id"], -1000)) < 200:
			continue
		if sim.clock.minute_of_day < int(record.get("from", 0)) or sim.clock.minute_of_day >= int(record.get("until", SimDate.MINUTES_PER_DAY)):
			continue  # breakfast is not burned in the evening
		var who: Dictionary = _cast(sim, record["needs"], generator)
		if not who.is_empty():
			fitting.append([record, who])
	if fitting.is_empty():
		return false
	var chosen: Array = _pick(generator, fitting)
	# Some have an answer that only someone with a friend can give (P-064).
	var close: Array = friends(sim)
	var friend: String = "" if close.is_empty() else str(_pick(generator, close))
	var options: Array = (chosen[0]["options"] as Array).filter(func(option: Dictionary) -> bool:
		return friend != "" or option.get("needs", "") != "friend").map(func(option: Dictionary) -> String: return option["id"])
	_ask(sim, "happening", chosen[1]["person_id"], chosen[1]["other_id"], options, options[-1], {"happening_id": chosen[0]["id"], "friend_id": friend})
	sim.state.life["asked"][chosen[0]["id"]] = sim.clock.day_index
	return true


## Who a happening is about: {person_id, other_id}, or {} if it does not suit.
static func _cast(sim: RefCounted, needs: Array, generator: RandomNumberGenerator) -> Dictionary:
	var me: String = sim.state.main_character_id
	var who: Dictionary = {"person_id": me, "other_id": ""}
	for need: String in needs:
		var fits: Array = []
		match need:
			"child", "school_child":
				fits = sim.state.households[sim.state.player_household_id()]["member_ids"].filter(func(id: String) -> bool:
					return id != me and _age(sim, id) >= 5 and _age(sim, id) <= 15)
			"partner":
				var partner: String = sim.state.life["partners"].get(me, "")
				fits = [partner] if partner != "" and _is_family(sim, partner) else []
			"family":
				fits = sim.state.households[sim.state.player_household_id()]["member_ids"].filter(func(id: String) -> bool:
					return id != me and _age(sim, id) >= 8)
			"snow":
				if not Weather.snowed_in_the_night(sim, sim.clock.day_index):
					return {}
				continue
			"neighbor":
				fits = _neighbors(sim).filter(func(id: String) -> bool:
					return sim.state.have_met(me, id) and _age(sim, id) >= int(sim.tuning["adult_min_age"]))
			"job":
				fits = [me] if _has_job(sim, me) else []
		if fits.is_empty():
			return {}
		who["other_id" if need == "neighbor" else "person_id"] = _pick(generator, fits)
	return who


## A friend at the door asks a favor (friends.gd).
static func ask_favor(sim: RefCounted, friend_id: String, favor_id: String) -> void:
	var options: Array = (happening(sim, {"happening_id": favor_id})["options"] as Array).map(func(option: Dictionary) -> String: return option["id"])
	_ask(sim, "happening", sim.state.main_character_id, friend_id, options, options[-1], {"happening_id": favor_id})


## There is enough put by for what the household is saving for.
static func ask_to_buy(sim: RefCounted, thing_id: String) -> void:
	_ask(sim, "thing", sim.state.main_character_id, "", ["buy", "wait"], "wait", {"thing_id": thing_id})


## Someone of the family who is about asks for something (family_life.gd).
## Returns whether there was anything to ask.
static func ask_request(sim: RefCounted, generator: RandomNumberGenerator, about: Array) -> bool:
	var month: int = SimDate.from_day_index(sim.clock.day_index)["month"]
	var fitting: Array = []
	for record: Dictionary in sim.world["life"]["requests"]:
		if (not record["months"].is_empty() and not record["months"].has(month)) \
				or sim.clock.day_index - int(sim.state.life["asked"].get(record["id"], -1000)) < int(sim.tuning["request_again_days"]):
			continue
		var who: Dictionary = _cast(sim, record["needs"], generator)
		if not who.is_empty() and about.has(who["person_id"]):
			fitting.append([record, who["person_id"]])
	if fitting.is_empty():
		return false
	var chosen: Array = _pick(generator, fitting)
	var options: Array = (chosen[0]["options"] as Array).map(func(option: Dictionary) -> String: return option["id"])
	_ask(sim, "happening", chosen[1], "", options, options[-1], {"happening_id": chosen[0]["id"]})
	sim.state.life["asked"][chosen[0]["id"]] = sim.clock.day_index
	return true


static func happening(sim: RefCounted, choice: Dictionary) -> Dictionary:
	return worded(sim.world, choice["happening_id"])


## The record that words an everyday choice, wherever it is kept; {} if none.
static func worded(world: Dictionary, record_id: String) -> Dictionary:
	if record_id.contains(":"):
		return GoingsOn.arc_step(world, record_id)
	for sort: String in ["happenings", "favors", "requests", "incidents"]:
		for record: Dictionary in world["life"][sort]:
			if record["id"] == record_id:
				return record
	return {}


static func happening_option(record: Dictionary, option: String) -> Dictionary:
	for one: Dictionary in record.get("options", []):
		if one["id"] == option:
			return one
	return {}


## Why an answer cannot be given to the choice now waiting, or "".
static func decide_refusal(sim: RefCounted, option: String) -> String:
	var choice: Dictionary = sim.state.life.get("choice", {})
	if choice.is_empty():
		return "There is nothing to decide just now."
	if not choice["options"].has(option):
		return "That is not one of the choices."
	var cost: int = -int(happening_option(happening(sim, choice), option).get("effects", {}).get("money", 0))
	if cost > int(sim.state.households[sim.state.player_household_id()]["funds_cents"]):
		return "There isn't enough money for that."
	return ""


## Carries out an answer. The choice is gone afterwards.
static func decide(sim: RefCounted, option: String) -> void:
	var life: Dictionary = sim.state.life
	var choice: Dictionary = life["choice"]
	life["choice"] = {}
	var person_id: String = choice["person_id"]
	var other_id: String = choice["other_id"]
	var generator: RandomNumberGenerator = sim.rng.stream("life")
	match choice["kind"]:
		"happening":
			var chosen: Dictionary = happening_option(happening(sim, choice), option)
			_apply(sim, choice, chosen)
			GoingsOn.after_answer(sim, choice, chosen)
		"ill":
			var days: int = _days_ill(sim, generator)
			_fall_ill(sim, person_id, days if option == "rest" else days + int(sim.tuning["illness_working_extra_days"]), option == "rest")
		"better_job":
			if option == "take":
				_change_wage(sim, person_id, int(sim.tuning["raise_cents"]))
		"short_hours":
			if option == "accept":
				_change_wage(sim, person_id, -int(sim.tuning["short_hours_cents"]))
			else:
				_lose_job(sim, person_id, true)
		"baby":
			if option == "yes" and not life["expecting"].has(person_id):
				_expect(sim, person_id)
		"court":
			if option == "yes":
				_begin_courting(sim, person_id, other_id)
			else:
				sim.state.add_regard(other_id, person_id, -4)
		"marry":
			var key: String = Records.relationship_key(person_id, other_id)
			if option != "wait" and life["courting"].has(key):
				_engage(sim, key, option == "own_home")
		"thing":
			if option == "buy" and HouseholdThings.refusal(sim, {"kind": "buy", "thing_id": choice["thing_id"]}) == "":
				HouseholdThings.buy(sim, choice["thing_id"])
		"name_baby":
			sim.state.people[person_id]["given_name"] = option
	if choice["kind"] == "happening" or choice["kind"] == "name_baby":
		_log(sim, "chose", 1, person_id, {"kind": choice["kind"], "option": option, "other_id": other_id, "happening_id": choice["happening_id"], "friend_id": choice.get("friend_id", ""), "second_id": choice.get("second_id", "")})


static func _apply(sim: RefCounted, choice: Dictionary, option: Dictionary) -> void:
	var state: RefCounted = sim.state
	var me: String = state.main_character_id
	var household: Dictionary = state.households[state.player_household_id()]
	var effects: Dictionary = option.get("effects", {})
	for effect: String in _sorted(effects):
		var amount: int = int(effects[effect])
		match effect:
			"money": household["funds_cents"] = maxi(int(household["funds_cents"]) + amount, 0)
			"meals": household["pantry_meals"] = maxi(int(household["pantry_meals"]) + amount, 0)
			"regard_other": state.add_regard(choice["person_id"], me, amount)
			"regard_neighbor":
				state.add_regard(choice["other_id"], me, amount)
				state.add_regard(me, choice["other_id"], maxi(amount, 0))
			"regard_friend":
				state.add_regard(choice["friend_id"], me, amount)
			"regard_second":
				if choice.get("second_id", "") != "":
					state.add_regard(choice["second_id"], me, amount)
					state.add_regard(me, choice["second_id"], maxi(amount, 0))
			"regard_family":
				for member_id: String in household["member_ids"]:
					if member_id != me:
						state.add_regard(member_id, me, amount)
			"fun", "company", "rest", "hunger":
				var needs: Dictionary = state.people[me]["needs"]
				needs[effect] = clampi(int(needs[effect]) + amount, 0, Records.NEED_MAX)
