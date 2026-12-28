extends RefCounted
## What the main character might do next (P-052; docs/MAIN_CHARACTER.md §5):
## a chapter for the first week, then a few light suggestions each day.
##
## Like every report this only reads (D-054): the event log and the state say
## what has been done, the area and the clock what can be done now. Nothing
## is stored, failed or rewarded. The words and the order of the steps are
## invented and live in data/fiction/story/.
##
## A step is offered from its day on and stays until it is done, but not for
## ever: the chapter closes a few days after its week, or when the player has
## passed over a stretch of days (P-064). A step that
## does not suit the family (nobody to eat with, no job) is never offered.

const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Economy := preload("res://sim/systems/economy.gd")

const SHOWN: int = 3
const CHAPTER_DAYS: int = 7
## How long after its week the chapter still waits for steps not done.
const GRACE_DAYS: int = 3
const EVENING_MINUTE: int = 18 * 60
const DINNER_MINUTE: int = 13 * 60
const NUMBER_WORDS: Array[String] = ["nobody", "one", "two", "three"]


## {chapter, day_title, steps, next_id}. chapter is the chapter's title; steps
## holds one to three of {id, title, why, how, done, can_do_now,
## target: {kind, id}}, those done today first; next_id is the one to do
## next. target.kind is "person", "building" or "room" (a room at home).
## Without a main character everything is empty.
static func current(state: RefCounted, world: Dictionary, clock: RefCounted) -> Dictionary:
	var me: Dictionary = state.main_character()
	if me.is_empty():
		return {"chapter": "", "day_title": "", "steps": [], "next_id": ""}
	var facts: Dictionary = _facts(state, world, clock, me)
	var chapter: Dictionary = world["story"]["chapter"]
	var day: int = clock.day_index - int(facts["start_day"]) + 1
	var done_today: Array = []  # [absolute minute, step]
	var open: Array = []
	var ahead: bool = false
	var midnight: int = clock.day_index * SimDate.MINUTES_PER_DAY
	var closed: bool = facts["skipped"] or day > CHAPTER_DAYS + GRACE_DAYS
	for step: Dictionary in world["story"]["steps"]:
		if closed or not _suits(facts, step):
			continue
		var done_at: int = _done_at(facts, step["done"], 0)
		if int(step["day"]) > day:
			ahead = ahead or done_at < 0
		elif done_at < 0:
			open.append(step)
		elif done_at >= midnight:
			done_today.append([done_at, step])
	var in_chapter: bool = ahead or not open.is_empty() or not done_today.is_empty()
	if open.is_empty():
		# The day's steps are done: something light, judged from when the last
		# of them was, so that nothing is offered as done already.
		for entry: Array in done_today:
			facts["since"] = maxi(int(facts["since"]), int(entry[0]) + 1)
		for suggestion: Dictionary in _suggestions(facts):
			var done_at: int = _done_at(facts, suggestion["done"], facts["since"])
			if done_at < 0:
				open.append(suggestion)
			else:
				done_today.append([done_at, suggestion])
		if open.is_empty():
			open.append(world["story"]["free_time"])

	var steps: Array = []
	done_today.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry: Array in done_today.slice(maxi(done_today.size() - maxi(SHOWN - open.size(), 1), 0)):
		steps.append(_shown(facts, entry[1], true))
	var next_id: String = ""
	for step: Dictionary in open.slice(0, SHOWN - steps.size()):
		steps.append(_shown(facts, step, false))
	# Next is the first that can be done now, wherever it stands in the list.
	for step: Dictionary in open:
		var shown: Dictionary = _shown(facts, step, false)
		if shown["can_do_now"]:
			next_id = step["id"]
			if not steps.any(func(s: Dictionary) -> bool: return s["id"] == next_id):
				steps[steps.size() - 1] = shown
			break
	if next_id == "" and not open.is_empty():
		next_id = open[0]["id"]

	var day_title: String = str(chapter["after"]["day_title"])
	if in_chapter:
		day_title = chapter["day_titles"][day - 1] if day <= CHAPTER_DAYS else chapter["carry_on_title"]
	return {
		"chapter": chapter["title"] if in_chapter else chapter["after"]["title"],
		"day_title": day_title.format({"weekday": SimDate.weekday_name(clock.day_index)}),
		"steps": steps, "next_id": next_id,
	}


# --- What has happened -----------------------------------------------------------

## Everything the rules and the wording need, gathered in one pass of the log.
static func _facts(state: RefCounted, world: Dictionary, clock: RefCounted, me: Dictionary) -> Dictionary:
	var household: Dictionary = state.households[me["household_id"]]
	var start_day: int = clock.day_index
	var skipped: bool = false
	var talks: Array = []         # with neighbors: {at, other, approach, place_id}
	var family_talks: Array = []  # absolute minutes, as in times below
	var deeds: Array = []
	var met: Dictionary = {}
	var times: Dictionary = {"asked_family": [], "shopping": [], "visit_hosted": [], "helped_neighbor": [], "joined_in": []}
	for event: Dictionary in state.event_log:
		var at: int = int(event["day"]) * SimDate.MINUTES_PER_DAY + int(event["minute"])
		match event["type"]:
			"moved_in":
				start_day = event["day"]
			"joined_in":
				times["joined_in"].append(at)
			"time_passed":
				skipped = true
			"main_did":
				deeds.append([at, event])
			"conversation":
				if event["a"] != me["id"] and event["b"] != me["id"]:
					continue
				var other_id: String = event["b"] if event["a"] == me["id"] else event["a"]
				if state.people[other_id]["household_id"] == me["household_id"]:
					family_talks.append(at)
				else:
					met[other_id] = true
					talks.append({"at": at, "other": other_id, "change": mini(event["a_change"], event["b_change"]), "approach": event.get("approach", ""), "place_id": event["place_id"]})
			"asked_family", "helped_neighbor":
				if event["person_id"] == me["id"]:
					times[event["type"]].append(at)
			"shopping":
				if event["household_id"] == household["id"] and event["meals"] > 0:
					times["shopping"].append(at)
			"visit_hosted":
				if (event["host_ids"] as Array).has(me["id"]):
					times["visit_hosted"].append(at)
	var family: Array = []
	var neighbors: Array = []     # old enough to talk with
	for person_id: String in state.sorted_person_ids():
		var person: Dictionary = state.people[person_id]
		if person_id == me["id"]:
			continue
		if person["household_id"] == me["household_id"]:
			family.append(person)
		elif not world["schedules"][person["schedule_id"]].get("housebound", false):
			neighbors.append(person)
	return {
		"state": state, "world": world, "clock": clock, "me": me, "household": household, "home": household["home_id"],
		"start_day": start_day, "skipped": skipped, "today": clock.day_index, "talks": talks, "family_talks": family_talks, "deeds": deeds, "times": times,
		"met": met, "family": family, "neighbors": neighbors, "since": clock.day_index * SimDate.MINUTES_PER_DAY,
	}


## When a rule was first met, counting only what happened from "since" on, as
## an absolute minute; -1 if it has not been.
static func _done_at(facts: Dictionary, done: Dictionary, since: int) -> int:
	var tuning: Dictionary = facts["world"]["tuning"]
	var last_day: int = (int(facts["start_day"]) + CHAPTER_DAYS - 1) * SimDate.MINUTES_PER_DAY
	match done["rule"]:
		"did", "family_meal":
			for deed: Array in facts["deeds"]:
				if deed[0] < since:
					continue
				var together: bool = deed[0] >= last_day and not (deed[1]["with_ids"] as Array).is_empty()
				if deed[1]["what"] == done["what"] and (done["rule"] == "did" or together):
					return deed[0]
			return -1
		"shopped": return _first(facts["times"]["shopping"], since)
		"asked_family": return _first(facts["times"]["asked_family"], since)
		"helped": return _first(facts["times"]["helped_neighbor"], since)
		"joined_in": return _first(facts["times"]["joined_in"], since)
		"hosted": return _first(facts["times"]["visit_hosted"], since)
		"talked_family": return _first(facts["family_talks"], since)
		"friendly":
			# When talks alone brought someone that far; the warmth itself
			# is read from how things stand now.
			if int(_best_known(facts)["regard"]) < int(tuning["regard_friendly"]):
				return -1
			var warmth: Dictionary = {}
			for talk: Dictionary in facts["talks"]:
				warmth[talk["other"]] = int(warmth.get(talk["other"], 0)) + int(talk["change"])
				if int(warmth[talk["other"]]) >= int(tuning["regard_friendly"]):
					return talk["at"]
			return 0
	# The rest are about talks with neighbors, in the order they happened.
	var met: Dictionary = {}
	for talk: Dictionary in facts["talks"]:
		var is_new: bool = not met.has(talk["other"])
		met[talk["other"]] = true
		if talk["at"] < since:
			continue
		var is_met: bool = false
		match done["rule"]:
			"talked": is_met = met.size() >= int(done["count"])
			"talked_again": is_met = not is_new
			"approach": is_met = (done["any_of"] as Array).has(talk["approach"])
			"talked_last_day": is_met = talk["at"] >= last_day
			"met_someone": is_met = is_new
			"talked_evening": is_met = int(talk["at"]) % SimDate.MINUTES_PER_DAY >= EVENING_MINUTE
			"talked_in_store": is_met = talk["place_id"] != ""
		if is_met:
			return talk["at"]
	return -1


static func _first(times: Array, since: int) -> int:
	for at: int in times:
		if at >= since:
			return at
	return -1


# --- Whom a step is for ------------------------------------------------------------

static func _suits(facts: Dictionary, step: Dictionary) -> bool:
	for need: String in step["suits"]:
		if not _has(facts, need):
			return false
	return true


static func _has(facts: Dictionary, need: String) -> bool:
	var store: String = facts["world"]["area"].institution_of_kind("store")
	match need:
		"job": return int(facts["me"]["daily_wage_cents"]) > 0
		"no_job": return int(facts["me"]["daily_wage_cents"]) == 0
		"family": return facts["family"].size() > 0
		"street_event": return not facts["state"].street.is_empty()
		"alone": return facts["family"].is_empty()
		"family_to_ask": return facts["family"].any(func(p: Dictionary) -> bool: return not _housebound(facts, p))
		"strangers":
			var met_before: Dictionary = {}
			for talk: Dictionary in facts["talks"]:
				if talk["at"] < facts["since"]:
					met_before[talk["other"]] = true
			return facts["neighbors"].any(func(p: Dictionary) -> bool: return not met_before.has(p["id"]))
		"acquaintances": return (facts["talks"] as Array).any(func(t: Dictionary) -> bool: return t["at"] < facts["since"])
		"store_day": return store != "" and facts["world"]["area"].institutions[store]["hours"].get(SimDate.day_kind(facts["clock"].weekday())) != null
		"pantry_low": return _pantry_days(facts) < int(facts["world"]["tuning"]["pantry_stock_days"]) - 1 or _first(facts["times"]["shopping"], facts["since"]) >= 0
		"someone_in_need": return _in_need(facts) != "" or _first(facts["times"]["helped_neighbor"], facts["since"]) >= 0
	return true


## The day's suggestions: three at first, chosen by the day alone, and one
## more in place of each that is done, while there are any.
static func _suggestions(facts: Dictionary) -> Array:
	var ranked: Array = (facts["world"]["story"]["suggestions"] as Array).filter(func(s: Dictionary) -> bool: return _suits(facts, s) and _is_time_for(facts, s))
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(facts, a) < _rank(facts, b))
	var chosen: Array = []
	var open: int = 0
	for suggestion: Dictionary in ranked:
		if open == SHOWN - 1 and chosen.size() >= SHOWN:
			break
		chosen.append(suggestion)
		open += 1 if _done_at(facts, suggestion["done"], facts["since"]) < 0 else 0
	return chosen


## A suggestion much like a step of the chapter waits until that step's day.
## One with "rest_days" is not made again so soon after it was last done.
static func _is_time_for(facts: Dictionary, suggestion: Dictionary) -> bool:
	if suggestion.has("rest_days"):
		var lately: int = (int(facts["today"]) - int(suggestion["rest_days"])) * SimDate.MINUTES_PER_DAY
		var last: int = _done_at(facts, suggestion["done"], lately)
		if last >= 0 and last < int(facts["since"]):
			return false
	if facts["skipped"]:
		return true
	for step: Dictionary in facts["world"]["story"]["steps"]:
		if step["id"] == suggestion.get("after", "") and _suits(facts, step):
			return int(facts["today"]) >= int(facts["start_day"]) + int(step["day"]) - 1
	return true


## Someone in need comes first; the rest in an order that changes by the day.
static func _rank(facts: Dictionary, suggestion: Dictionary) -> int:
	if suggestion["id"] == "join_in":
		return -2
	return -1 if suggestion["id"] == "lend_a_hand" else ("%d/%s" % [facts["today"], suggestion["id"]]).hash()


# --- Saying it ------------------------------------------------------------------

static func _shown(facts: Dictionary, step: Dictionary, done: bool) -> Dictionary:
	var found: Dictionary = _find(facts, step)
	var words: Dictionary = found["words"]
	var how: String = str(step["how"].get(found["how"], step["how"]["now"])).format(words)
	var can: bool = found["can"]
	var doing: Dictionary = facts["me"]["action"]
	if facts["me"]["at"] == Records.AT_OFFMAP and doing.get("kind", "") == "work" and doing["started"]:
		can = false
		how = str(facts["world"]["story"]["chapter"]["at_work"]).format({"back": SimDate.clock_words(int(doing["ends_at"]) % SimDate.MINUTES_PER_DAY)})
	return {
		"id": step["id"], "title": str(step["title"]).format(words), "why": str(step["why"]).format(words), "how": how,
		"done": done, "can_do_now": can and not done, "target": found["target"],
	}


## What a step points at now, which wording fits, whether it can be done now,
## and the words to fill in.
static func _find(facts: Dictionary, step: Dictionary) -> Dictionary:
	var area: RefCounted = facts["world"]["area"]
	var home: String = facts["home"]
	var minute: int = facts["clock"].minute_of_day
	var words: Dictionary = {
		"home": area.buildings[home]["label"], "meal": "breakfast" if minute < 630 else ("lunch" if minute < 960 else "supper"),
		"known": NUMBER_WORDS[mini(facts["met"].size(), 3)],
	}
	match step["target"]:
		"kitchen":
			var hungry: bool = int(facts["me"]["needs"]["hunger"]) < int(facts["world"]["tuning"]["main_not_hungry_above"])
			var together: bool = step["done"]["rule"] != "family_meal" or facts["family"].any(func(p: Dictionary) -> bool: return p["at"] == Records.AT_INSIDE and p["place_id"] == home and not _asleep(p))
			var key: String = "now" if hungry and together else "later"
			if step["done"]["rule"] == "family_meal" and facts["clock"].weekday() == 0 and minute < DINNER_MINUTE:
				key = "sunday"
			return _found(_room(facts, "kitchen"), key, words, key != "later")
		"living":
			return _found(_room(facts, "living"), "now", words)
		"home":
			return _found({"kind": "building", "id": home}, "now", words)
		"self":
			return _find_work(facts, words)
		"store":
			return _find_store(facts, words)
		"in_store":
			return _find_in_store(facts, words)
		"in_need":
			var needy: String = _in_need(facts)
			if needy == "":
				needy = facts["household"]["id"]
			var needy_home: String = facts["state"].households[needy]["home_id"]
			words.merge({"name": facts["state"].households[needy]["name"], "place": area.buildings[needy_home]["label"]})
			return _found({"kind": "building", "id": needy_home, "household_id": needy}, "now", words)
		"street_event":
			return _find_gathering(facts, words)
		"family", "family_to_ask":
			return _find_family(facts, step["target"] == "family_to_ask", words)
		"guest":
			return _find_guest(facts, words)
		"acquaintance":
			var known: Dictionary = _find_neighbor(facts, words, func(p: Dictionary) -> bool: return facts["met"].has(p["id"]))
			if not facts["met"].is_empty():
				return known
			var anyone: Dictionary = _find_neighbor(facts, words, Callable())
			anyone["how"] = "nobody_yet" if anyone["can"] else "later"
			return anyone
		"stranger":
			return _find_neighbor(facts, words, func(p: Dictionary) -> bool: return not facts["met"].has(p["id"]))
	var neighbor: Dictionary = _find_neighbor(facts, words, Callable())
	if step["done"]["rule"] == "talked_evening" and minute < EVENING_MINUTE:
		neighbor["how"] = "too_early"
		neighbor["can"] = false
	return neighbor


static func _found(target: Dictionary, how: String, words: Dictionary, can: bool = true) -> Dictionary:
	return {"target": target, "how": how, "words": words, "can": can}


## A room at home, or the house itself where it has no floor plan.
static func _room(facts: Dictionary, kind: String) -> Dictionary:
	var room: String = facts["world"]["area"].room_of_kind(facts["home"], kind)
	return {"kind": "room", "id": room} if room != "" else {"kind": "building", "id": facts["home"]}


static func _find_work(facts: Dictionary, words: Dictionary) -> Dictionary:
	var days: Dictionary = facts["world"]["schedules"][facts["me"]["schedule_id"]]["days"]
	var minute: int = facts["clock"].minute_of_day
	var target: Dictionary = {"kind": "person", "id": facts["me"]["id"]}
	for ahead: int in 8:
		var weekday: int = (facts["clock"].weekday() + ahead) % 7
		var away: Dictionary = days[SimDate.day_kind(weekday)].get("away", {})
		var off: bool = ahead == 0 and int(facts["state"].day_off.get("day", -1)) == facts["today"]
		if away.is_empty() or off or (ahead == 0 and minute >= int(away["back"])):
			continue
		words.merge({"leave": SimDate.clock_words(int(away["leave"])), "workday": "tomorrow" if ahead == 1 else SimDate.WEEKDAY_NAMES[weekday]})
		return _found(target, "now" if ahead == 0 else "later", words, ahead == 0)
	return _found(target, "later", words, false)


static func _find_store(facts: Dictionary, words: Dictionary) -> Dictionary:
	var area: RefCounted = facts["world"]["area"]
	var store: String = area.institution_of_kind("store")
	var target: Dictionary = {"kind": "building", "id": store}
	if not area.is_open(store, facts["clock"].weekday(), facts["clock"].minute_of_day):
		words["opens"] = area.opening_words(store, facts["clock"].weekday(), facts["clock"].minute_of_day)
		return _found(target, "later", words, false)
	if _pantry_days(facts) >= int(facts["world"]["tuning"]["pantry_stock_days"]):
		return _found(target, "full", words, false)
	if int(facts["household"]["funds_cents"]) < int(facts["world"]["tuning"]["meal_price_cents"]):
		return _found(target, "no_money", words, false)
	return _found(target, "now", words)


static func _find_in_store(facts: Dictionary, words: Dictionary) -> Dictionary:
	var area: RefCounted = facts["world"]["area"]
	var store: String = area.institution_of_kind("store")
	var target: Dictionary = {"kind": "building", "id": store}
	if not area.is_open(store, facts["clock"].weekday(), facts["clock"].minute_of_day):
		words["opens"] = area.opening_words(store, facts["clock"].weekday(), facts["clock"].minute_of_day)
		return _found(target, "later", words, false)
	for person: Dictionary in facts["neighbors"]:
		if person["at"] == Records.AT_INSIDE and person["place_id"] == store and _will_talk(facts, person):
			words["name"] = person["given_name"]
			return _found(target, "now", words)
	return _found(target, "empty", words)


static func _find_family(facts: Dictionary, to_ask: bool, words: Dictionary) -> Dictionary:
	var fallback: Dictionary = {}
	for person: Dictionary in facts["family"]:
		if to_ask and _housebound(facts, person):
			continue
		if fallback.is_empty():
			fallback = person
		if person["at"] != Records.AT_OFFMAP and not _asleep(person):
			words["name"] = person["given_name"]
			var out: bool = person["at"] == Records.AT_OUTSIDE or person["place_id"] != facts["home"]
			return _found({"kind": "person", "id": person["id"]}, "outdoors" if out and to_ask else "now", words)
	words["name"] = fallback["given_name"]
	return _found({"kind": "building", "id": facts["home"]}, "later", words, false)


## The gathering on the street today.
static func _find_gathering(facts: Dictionary, words: Dictionary) -> Dictionary:
	var street: Dictionary = facts["state"].street
	for one: Dictionary in facts["world"]["life"]["street_events"]:
		if one["id"] == street.get("event_id", ""):
			var minute: int = facts["clock"].minute_of_day
			words.merge({"event": one["name"], "time": SimDate.clock_words(int(one["from"])), "place": facts["world"]["area"].buildings[street["home_id"]]["label"]}, true)
			var how: String = "too_early" if minute < int(one["from"]) else ("over" if minute >= int(one["until"]) else "now")
			return _found({"kind": "building", "id": street["home_id"]}, how, words, how == "now")
	return _found({"kind": "building", "id": facts["home"]}, "over", words, false)


static func _find_guest(facts: Dictionary, words: Dictionary) -> Dictionary:
	var invitation: Dictionary = facts["state"].invitation
	if not invitation.is_empty():
		@warning_ignore("integer_division")
		var day: int = int(invitation["at"]) / SimDate.MINUTES_PER_DAY
		words.merge({"guest": facts["state"].people[invitation["guest_id"]]["given_name"],
				"time": SimDate.clock_words(int(invitation["at"]) % SimDate.MINUTES_PER_DAY), "day": "this evening" if day == facts["today"] else "tomorrow evening"})
		return _found({"kind": "building", "id": facts["home"]}, "expected", words, facts["clock"].abs_minute() >= int(invitation["at"]) - 60)
	if facts["met"].is_empty():
		var anyone: Dictionary = _find_neighbor(facts, words, Callable())
		anyone["how"] = "nobody_yet" if anyone["can"] else "later"
		return anyone
	# Whoever likes the main character best among those who are about.
	var about: Dictionary = _best_known(facts, func(p: Dictionary) -> bool: return p["at"] != Records.AT_OFFMAP and not _asleep(p))
	var friend_id: String = about["id"] if about["id"] != "" else _best_known(facts)["id"]
	words["name"] = facts["state"].people[friend_id]["given_name"]
	return _found({"kind": "person", "id": friend_id}, "now" if about["id"] != "" else "away", words, about["id"] != "")


## Someone to talk with now: outdoors rather than indoors, grown-ups rather
## than children, near home rather than far, so that the choice does not
## change as the main character walks. Someone being walked to is kept.
static func _find_neighbor(facts: Dictionary, words: Dictionary, wanted: Callable) -> Dictionary:
	var area: RefCounted = facts["world"]["area"]
	var home_front: Array = area.front_of(facts["home"])
	var best: Dictionary = {}
	var best_score: int = 0
	for person: Dictionary in facts["neighbors"]:
		if wanted.is_valid() and not wanted.call(person):
			continue
		if not _will_talk(facts, person):
			continue
		var inside: bool = person["at"] == Records.AT_INSIDE
		var at: Array = area.front_of(person["place_id"]) if inside else [person["x"], person["y"]]
		var score: int = area.distance_between(home_front, at) + (100000 if inside else 0)
		if SimDate.age_on(person["birth_day"], facts["today"]) < int(facts["world"]["tuning"]["adult_min_age"]):
			score += 10000
		if person["action"].get("kind", "") == "talk":
			score += 20000
		if facts["me"]["action"].get("other_id", "") == person["id"]:
			score = -1
		if best.is_empty() or score < best_score:
			best = person
			best_score = score
	if best.is_empty():
		return _found({"kind": "building", "id": _nearest_household(facts)}, "later", words, false)
	var indoors: bool = best["at"] == Records.AT_INSIDE
	var place: String = best["place_id"] if indoors else _nearest_building(facts, best)
	words.merge({"name": best["given_name"], "place": area.institutions[place]["name"] if area.is_institution(place) else area.buildings[place]["label"]}, true)
	return _found({"kind": "person", "id": best["id"]}, "indoors" if indoors else "now", words)


## Whether a neighbor could be talked with if the player asked now.
static func _will_talk(facts: Dictionary, person: Dictionary) -> bool:
	var tuning: Dictionary = facts["world"]["tuning"]
	var area: RefCounted = facts["world"]["area"]
	if person["at"] == Records.AT_OFFMAP or _asleep(person) or person["action"].get("kind", "") == "be_guest" \
			or int(person["needs"]["hunger"]) < int(tuning["hunger_ends_talk"]):
		return false
	if person["at"] == Records.AT_INSIDE and area.is_institution(person["place_id"]) \
			and not area.is_open(person["place_id"], facts["clock"].weekday(), facts["clock"].minute_of_day):
		return false
	var record: Dictionary = facts["state"].relationships.get(Records.relationship_key(facts["me"]["id"], person["id"]), {})
	return record.is_empty() or facts["clock"].abs_minute() - int(record["last_talk_end"]) >= int(tuning["main_talk_again_minutes"])


# --- Small things -----------------------------------------------------------------

## The neighbor on the warmest terms with the main character: {id, regard}.
static func _best_known(facts: Dictionary, wanted: Callable = Callable()) -> Dictionary:
	var best: Dictionary = {"id": "", "regard": -1000}
	for other_id: String in facts["met"]:
		if wanted.is_valid() and not wanted.call(facts["state"].people[other_id]):
			continue
		var regard: int = facts["state"].mutual_regard(facts["me"]["id"], other_id)
		if regard > int(best["regard"]):
			best = {"id": other_id, "regard": regard}
	return best


static func _asleep(person: Dictionary) -> bool:
	return person["action"].get("kind", "") == "sleep" and person["action"]["started"]


static func _housebound(facts: Dictionary, person: Dictionary) -> bool:
	return facts["world"]["schedules"][person["schedule_id"]].get("housebound", false)


## Whole days of meals in the pantry.
static func _pantry_days(facts: Dictionary) -> int:
	@warning_ignore("integer_division")
	return int(facts["household"]["pantry_meals"]) / ((facts["household"]["member_ids"] as Array).size() \
			* int(facts["world"]["tuning"]["meals_per_person_per_day"]))


## A household that has run short of food, when the pantry can spare some.
static func _in_need(facts: Dictionary) -> String:
	var tuning: Dictionary = facts["world"]["tuning"]
	var own: Dictionary = facts["household"]
	var daily: int = int(tuning["meals_per_person_per_day"])
	if int(own["pantry_meals"]) - int(tuning["help_meals"]) < (own["member_ids"] as Array).size() * daily:
		return ""
	for household_id: String in facts["state"].sorted_household_ids():
		var household: Dictionary = facts["state"].households[household_id]
		if household_id != own["id"] and (int(household["pantry_meals"]) < (household["member_ids"] as Array).size() * daily \
				or int(household["last_empty_pantry_day"]) >= Economy.week_start(facts["today"])):
			return household_id
	return ""


static func _nearest_building(facts: Dictionary, person: Dictionary) -> String:
	var area: RefCounted = facts["world"]["area"]
	var best: String = ""
	var best_distance: int = 0
	for building_id: String in area.sorted_building_ids():
		if facts["state"].household_at(building_id) == "" and not area.is_institution(building_id):
			continue
		var distance: int = area.distance_between([person["x"], person["y"]], area.front_of(building_id))
		if best == "" or distance < best_distance:
			best = building_id
			best_distance = distance
	return best


static func _nearest_household(facts: Dictionary) -> String:
	var area: RefCounted = facts["world"]["area"]
	var best: String = ""
	var best_distance: int = 0
	for household_id: String in facts["state"].sorted_household_ids():
		var place: String = facts["state"].households[household_id]["home_id"]
		if place == facts["home"]:
			continue
		var distance: int = area.distance_between(area.front_of(facts["home"]), area.front_of(place))
		if best == "" or distance < best_distance:
			best = place
			best_distance = distance
	return best
