extends RefCounted
## What each person does, minute by minute: choosing an action, walking to
## where it happens, carrying it out, and giving way to something more
## pressing.
##
## Order of precedence when choosing: a player's order, then an accepted
## invitation to the player's home, then the timetable (sleep, work,
## school), then a pressing need, then idle preference. The main character
## (D-071) chooses and gives way by main_character.gd's rules instead.

const StreetEvents := preload("res://sim/systems/street_events.gd")
const FamilyLife := preload("res://sim/systems/family_life.gd")
const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Economy := preload("res://sim/systems/economy.gd")
const Social := preload("res://sim/systems/social.gd")
const MainCharacter := preload("res://sim/systems/main_character.gd")
const Life := preload("res://sim/systems/life.gd")
const History := preload("res://sim/systems/history.gd")
const Weather := preload("res://sim/systems/weather.gd")
const HouseCalls := preload("res://sim/systems/house_calls.gd")
const Pastimes := preload("res://sim/systems/pastimes.gd")
const Footpaths := preload("res://sim/world/footpaths.gd")

const MINUTES_PER_DAY: int = 1440
## The kind of room each action is carried out in, where the building has an
## interior. Actions not listed here have no particular room.
const ROOM_FOR: Dictionary = {"eat": "kitchen", "sleep": "bedroom", "be_home": "living", "pastime": "living", "together": "living"}
## What people do outdoors only when it is dry.
const FAIR_WEATHER: Array[String] = ["sit_out", "visit", "play", "potter"]
## What a person does when the player sends them to a room of a given kind.
const ACTION_IN_ROOM: Dictionary = {"kitchen": "eat", "bedroom": "sleep", "living": "pastime"}


static func step(sim: RefCounted, person: Dictionary) -> void:
	var main: bool = MainCharacter.is_main(sim, person) and not MainCharacter.living_on(sim)
	if main:
		MainCharacter.give_way(sim, person)
	else:
		_give_way(sim, person)
	if person["action"].is_empty():
		var chosen: Dictionary = MainCharacter.choose(sim, person) if main else _choose(sim, person)
		if not main:
			Pastimes.choose(sim, person, chosen)
		if chosen["room_kind"] == "":
			chosen["room_kind"] = ROOM_FOR.get(chosen["kind"], "")
		person["action"] = chosen
	var action: Dictionary = person["action"]
	if main and action["kind"] == "call_on":
		MainCharacter.pursue(sim, person, action)
	elif not action["started"]:
		_travel(sim, person, action)
	elif sim.clock.abs_minute() >= action["ends_at"]:
		match action["kind"]:
			"eat":
				Economy.finish_meal(sim, person)
				FamilyLife.after_meal(sim, person)
			"together":
				FamilyLife.after_evening(sim, person)
			"shop":
				Economy.finish_shopping(sim, person)
		person["action"] = {}


# --- Timetable ---------------------------------------------------------------

static func schedule_of(sim: RefCounted, person: Dictionary) -> Dictionary:
	return sim.world["schedules"][person["schedule_id"]]


## A person's timetable for a given weekday: {wake, bed, away?, meals?}.
static func plan_for(sim: RefCounted, person: Dictionary, weekday: int) -> Dictionary:
	return schedule_of(sim, person)["days"][SimDate.day_kind(weekday)]


static func plan_today(sim: RefCounted, person: Dictionary) -> Dictionary:
	return Life.plan_on_the_day(sim, person, plan_for(sim, person, sim.clock.weekday()))


static func is_sleep_time(plan: Dictionary, minute: int) -> bool:
	return minute >= int(plan["bed"]) or minute < int(plan["wake"])


## The away period (work or school) in force right now, or {}.
static func away_now(sim: RefCounted, plan: Dictionary) -> Dictionary:
	if not plan.has("away"):
		return {}
	var away: Dictionary = plan["away"]
	var minute: int = sim.clock.minute_of_day
	if minute >= int(away["leave"]) and minute < int(away["back"]):
		return away
	return {}


## True if a fixed household mealtime is under way and this person has not
## yet sat down to it today.
static func set_meal_due(sim: RefCounted, person: Dictionary, plan: Dictionary) -> bool:
	if person["last_set_meal_day"] == sim.clock.day_index:
		return false
	var minute: int = sim.clock.minute_of_day
	for meal: int in plan.get("meals", []):
		if minute >= meal and minute < meal + int(sim.tuning["set_meal_window_minutes"]):
			return true
	return false


# --- Giving way --------------------------------------------------------------

## Drops a low-priority action when the timetable or the player calls.
static func _give_way(sim: RefCounted, person: Dictionary) -> void:
	var action: Dictionary = person["action"]
	if action.is_empty() or action["kind"] == "talk":
		return
	# A neighbor who has accepted an invitation sets off once any talk is over (D-063).
	var invitation: Dictionary = sim.state.invitation
	if not invitation.is_empty() and invitation["status"] == "coming" and invitation["guest_id"] == person["id"] \
			and action["kind"] != "be_guest":
		if action["kind"] == "play_together":
			Social.end_play_together(sim, person)
		else:
			person["action"] = {}
		return
	# Children playing together stop when rain, the timetable or the player
	# calls one of them in; both are settled for the time they had (D-061).
	if action["kind"] == "play_together":
		var timetable: Dictionary = plan_today(sim, person)
		if not person["orders"].is_empty() or is_sleep_time(timetable, sim.clock.minute_of_day) \
				or not away_now(sim, timetable).is_empty() or set_meal_due(sim, person, timetable) or Weather.keeps_in(sim):
			Social.end_play_together(sim, person)
		return
	# Visitors leave an institution when it closes; staff finish their shift.
	if action["where"] == Records.AT_INSIDE and action["kind"] != "work" and sim.area.is_institution(action["place_id"]) \
			and not sim.area.is_open(action["place_id"], sim.clock.weekday(), sim.clock.minute_of_day):
		person["action"] = {}
		return
	if not person["orders"].is_empty() and action["source"] != "player" and person["at"] != Records.AT_OFFMAP:
		person["action"] = {}
		return
	# Rain sends in whoever is out for no reason but their own (P-070).
	if FAIR_WEATHER.has(action["kind"]) and (action["source"] == "need" or action["source"] == "idle") and Weather.keeps_in(sim):
		person["action"] = {}
		return
	# Everybody else is out on the street: leave what can be left.
	if not sim.state.street.is_empty() and action["kind"] != "gather" and (action["source"] == "need" or action["source"] == "idle") \
			and not (action["started"] and (action["kind"] == "eat" or action["kind"] == "sleep")) and not StreetEvents.going_along(sim, person).is_empty():
		person["action"] = {}
		return
	if action["source"] == "need" or action["source"] == "idle" or action["source"] == "errand":
		var plan: Dictionary = plan_today(sim, person)
		if is_sleep_time(plan, sim.clock.minute_of_day) or not away_now(sim, plan).is_empty() \
				or (action["kind"] != "gather" and set_meal_due(sim, person, plan)):
			# Finish a meal already started; otherwise the timetable wins.
			if not (action["kind"] == "eat" and action["started"]):
				person["action"] = {}


# --- Choosing ----------------------------------------------------------------

static func _choose(sim: RefCounted, person: Dictionary) -> Dictionary:
	var minute: int = sim.clock.minute_of_day
	var household: Dictionary = sim.state.households[person["household_id"]]
	var home: String = household["home_id"]
	var schedule: Dictionary = schedule_of(sim, person)
	var plan: Dictionary = plan_today(sim, person)
	var tuning: Dictionary = sim.tuning
	var generator: RandomNumberGenerator = sim.rng.stream("behavior")

	while not person["orders"].is_empty():
		var order: Dictionary = person["orders"].pop_front()
		var ordered: Dictionary = from_order(sim, person, order, home)
		if not ordered.is_empty():
			return ordered

	var invitation: Dictionary = sim.state.invitation
	if not invitation.is_empty() and invitation["status"] == "coming" and invitation["guest_id"] == person["id"]:
		var visit: Dictionary = Records.new_action("be_guest", "invite", Records.AT_INSIDE,
				sim.state.households[invitation["household_id"]]["home_id"])
		visit["room_kind"] = "living"
		visit["minutes"] = int(tuning["invite_visit_minutes"])
		return visit

	if is_sleep_time(plan, minute):
		return night_sleep(sim, person, "schedule")

	var away: Dictionary = away_now(sim, plan)
	if not away.is_empty():
		return leave_for(sim, person, away, "schedule")

	if not sim.state.street.is_empty():
		var gathering: Dictionary = StreetEvents.going_along(sim, person)
		if not gathering.is_empty():
			return gathering

	if set_meal_due(sim, person, plan):
		person["last_set_meal_day"] = sim.clock.day_index
		var dinner: Dictionary = Records.new_action("eat", "schedule", Records.AT_INSIDE, home)
		dinner["minutes"] = int(tuning["set_meal_minutes"])
		return dinner

	var needs: Dictionary = person["needs"]
	if needs["hunger"] < int(tuning["hunger_threshold"]):
		var eat: Dictionary = Records.new_action("eat", "need", Records.AT_INSIDE, home)
		eat["minutes"] = int(tuning["meal_minutes"])
		return eat
	if needs["rest"] < int(tuning["rest_threshold"]):
		var nap: Dictionary = Records.new_action("sleep", "need", Records.AT_INSIDE, home)
		nap["minutes"] = int(tuning["nap_minutes"])
		return nap

	# The ill, and everyone in a storm, keep indoors.
	var housebound: bool = schedule.get("housebound", false) or Life.is_ill(sim, person["id"]) or History.is_now(sim, "stay_in")
	# In the rain people still shop, but do not sit out, call or play outdoors.
	var wet: bool = Weather.keeps_in(sim)
	if not housebound:
		var store: String = Economy.shopping_errand(sim, person)
		if store != "":
			var shop: Dictionary = Records.new_action("shop", "errand", Records.AT_INSIDE, store)
			shop["minutes"] = int(tuning["shop_minutes"])
			return shop

	var outgoing: bool = (person["traits"] as Array).has("outgoing")
	var homebody: bool = (person["traits"] as Array).has("homebody")

	# Of company and fun, see to whichever is lower, if it is low enough.
	var wants_company: bool = not housebound and not wet and needs["company"] < int(tuning["company_threshold"])
	var wants_fun: bool = not housebound and needs["fun"] < int(tuning["fun_threshold"])
	if wants_fun and (not wants_company or needs["fun"] <= needs["company"]):
		return _amusement(sim, person, home, generator)
	if wants_company:
		if generator.randi_range(1, 100) <= int(tuning["visit_chance_percent"]):
			var visit: Dictionary = _visit(sim, person, generator)
			if not visit.is_empty():
				return visit
		return _sit_out(sim, person, home, "need", generator)

	var outdoors_chance: int = int(tuning["idle_outdoors_percent"])
	if outgoing:
		outdoors_chance += int(tuning["trait_outdoors_shift"])
	if homebody:
		outdoors_chance -= int(tuning["trait_outdoors_shift"])
	if not housebound:
		var drop_in: Dictionary = _drop_in(sim, generator)
		if not drop_in.is_empty():
			return drop_in
	if not housebound and not wet and generator.randi_range(1, 100) <= outdoors_chance:
		return _sit_out(sim, person, home, "idle", generator)
	var be_home: Dictionary = Records.new_action("be_home", "idle", Records.AT_INSIDE, home)
	be_home["minutes"] = generator.randi_range(int(tuning["idle_min_minutes"]), int(tuning["idle_max_minutes"]))
	return be_home


## Going to bed for the night: until waking time, this morning's or tomorrow's.
static func night_sleep(sim: RefCounted, person: Dictionary, source: String) -> Dictionary:
	var home: String = sim.state.households[person["household_id"]]["home_id"]
	var sleep: Dictionary = Records.new_action("sleep", source, Records.AT_INSIDE, home)
	var minute: int = sim.clock.minute_of_day
	var day_start: int = sim.clock.abs_minute() - minute
	var plan: Dictionary = plan_today(sim, person)
	if minute < int(plan["wake"]):
		sleep["until"] = day_start + int(plan["wake"])
	else:
		# Past bedtime: sleep until tomorrow's waking time, which may differ.
		var tomorrow: Dictionary = plan_for(sim, person, (sim.clock.weekday() + 1) % 7)
		sleep["until"] = day_start + MINUTES_PER_DAY + int(tomorrow["wake"])
	return sleep


## Setting off for work or school, until the timetable's time to be back.
static func leave_for(sim: RefCounted, person: Dictionary, away: Dictionary, source: String) -> Dictionary:
	var leave: Dictionary = {}
	if person["workplace_id"] != "":
		# A job on the street itself: go to the workplace and stay for the shift.
		leave = Records.new_action(away["kind"], source, Records.AT_INSIDE, person["workplace_id"])
	else:
		var home: String = sim.state.households[person["household_id"]]["home_id"]
		leave = Records.new_action(away["kind"], source, Records.AT_OFFMAP, sim.area.nearest_exit(sim.area.front_of(home)))
	leave["until"] = sim.clock.abs_minute() - sim.clock.minute_of_day + int(away["back"])
	return leave


static func _sit_out(sim: RefCounted, person: Dictionary, home: String, source: String, generator: RandomNumberGenerator) -> Dictionary:
	# Sometimes go and sit out with a Friend who is sitting out at home (D-060).
	var friend: Dictionary = _friend_sitting_out(sim, person)
	if not friend.is_empty() and generator.randi_range(1, 100) <= int(sim.tuning["sit_with_friend_percent"]):
		var with_friend: Dictionary = Records.new_action("sit_out", source, Records.AT_OUTSIDE, friend["place_id"])
		with_friend["other_id"] = friend["id"]
		with_friend["tx"] = int(friend["x"]) + int(sim.tuning["sit_with_friend_offset_inches"])
		with_friend["ty"] = friend["y"]
		with_friend["minutes"] = generator.randi_range(int(sim.tuning["idle_min_minutes"]), int(sim.tuning["idle_max_minutes"]))
		return with_friend
	var action: Dictionary = Records.new_action("sit_out", source, Records.AT_OUTSIDE, home)
	var front: Array = sim.area.front_of(home)
	action["tx"] = front[0]
	action["ty"] = front[1]
	action["minutes"] = generator.randi_range(int(sim.tuning["idle_min_minutes"]), int(sim.tuning["idle_max_minutes"]))
	return action


## The Friend (mutual regard at the Friend level or more) from another
## household who is sitting out in front of their own home now, the warmest
## first, then by ID; {} if none. The result is {id, place_id, x, y}.
static func _friend_sitting_out(sim: RefCounted, person: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_regard: int = int(sim.tuning["regard_friend"]) - 1
	for other_id: String in sim.state.sorted_person_ids():
		var other: Dictionary = sim.state.people[other_id]
		if other["household_id"] == person["household_id"] or other["at"] != Records.AT_OUTSIDE:
			continue
		var action: Dictionary = other["action"]
		var other_home: String = sim.state.households[other["household_id"]]["home_id"]
		if action.is_empty() or action["kind"] != "sit_out" or not action["started"] or action["place_id"] != other_home:
			continue
		var mutual: int = sim.state.mutual_regard(person["id"], other_id)
		if mutual > best_regard:
			best_regard = mutual
			best = {"id": other_id, "place_id": other_home, "x": other["x"], "y": other["y"]}
	return best


## Something enjoyable: children play outdoors in the daytime; everyone else,
## and children after dark, take up a pastime at home.
static func _amusement(sim: RefCounted, person: Dictionary, home: String, generator: RandomNumberGenerator) -> Dictionary:
	var tuning: Dictionary = sim.tuning
	var minutes: int = generator.randi_range(int(tuning["pastime_min_minutes"]), int(tuning["pastime_max_minutes"]))
	var age: int = SimDate.age_on(person["birth_day"], sim.clock.day_index)
	var minute: int = sim.clock.minute_of_day
	var playtime: bool = minute >= int(tuning["play_from_minute"]) and minute < int(tuning["play_until_minute"]) \
			and not Weather.keeps_in(sim)
	if playtime and age >= int(tuning["play_min_age"]) and age <= int(tuning["play_max_age"]):
		var play: Dictionary = Records.new_action("play", "need", Records.AT_OUTSIDE, home)
		var front: Array = sim.area.front_of(home)
		play["tx"] = front[0]
		play["ty"] = front[1]
		play["minutes"] = minutes
		# Go and play beside a child of a friendly household (D-061).
		var friend: Dictionary = _child_to_play_with(sim, person)
		if not friend.is_empty() and generator.randi_range(1, 100) <= int(tuning["play_with_friend_percent"]):
			play["place_id"] = friend["place_id"]
			play["other_id"] = friend["id"]
			play["tx"] = int(friend["x"]) + int(tuning["play_beside_inches"])
			play["ty"] = friend["y"]
		return play
	var pastime: Dictionary = Records.new_action("pastime", "need", Records.AT_INSIDE, home)
	pastime["minutes"] = minutes
	return pastime


## A child from another household playing out front at their own home, on
## their own, whom this child may go and join (D-061): one whose household
## this child's household counts as Friendly or better (any pair of adults,
## one from each, at Friendly or above), or one this child counts as a
## Friend. The warmest households first, then by ID; {} if none. The result
## is {id, place_id, x, y}.
static func _child_to_play_with(sim: RefCounted, person: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_regard: int = -1000
	for other_id: String in sim.state.sorted_person_ids():
		var other: Dictionary = sim.state.people[other_id]
		if other["household_id"] == person["household_id"] or other["at"] != Records.AT_OUTSIDE:
			continue
		var action: Dictionary = other["action"]
		var other_home: String = sim.state.households[other["household_id"]]["home_id"]
		if action.is_empty() or action["kind"] != "play" or not action["started"] or action["place_id"] != other_home:
			continue
		var standing: int = households_standing(sim, person["household_id"], other["household_id"])
		var own: int = sim.state.mutual_regard(person["id"], other_id)
		if standing < int(sim.tuning["regard_friendly"]) and own < int(sim.tuning["regard_friend"]):
			continue
		var warmth: int = maxi(standing, own)
		if warmth > best_regard:
			best_regard = warmth
			best = {"id": other_id, "place_id": other_home, "x": other["x"], "y": other["y"]}
	return best


static func is_adult(sim: RefCounted, person: Dictionary) -> bool:
	return SimDate.age_on(person["birth_day"], sim.clock.day_index) >= int(sim.tuning["adult_min_age"])


## How two households stand (D-061): the best mutual regard between an adult
## of one and an adult of the other; 0 if no adults of theirs have met.
static func households_standing(sim: RefCounted, household_a: String, household_b: String) -> int:
	var best: int = 0
	var found: bool = false
	for a_id: String in sim.state.households[household_a]["member_ids"]:
		if not is_adult(sim, sim.state.people[a_id]):
			continue
		for b_id: String in sim.state.households[household_b]["member_ids"]:
			if not is_adult(sim, sim.state.people[b_id]) or not sim.state.have_met(a_id, b_id):
				continue
			var mutual: int = sim.state.mutual_regard(a_id, b_id)
			best = mutual if not found else maxi(best, mutual)
			found = true
	return best


## With time to spare, a person may drop in at an institution that is open.
static func _drop_in(sim: RefCounted, generator: RandomNumberGenerator) -> Dictionary:
	var open_now: Array = []
	var ids: Array = sim.area.institutions.keys()
	ids.sort()
	for building_id: String in ids:
		if sim.area.is_open(building_id, sim.clock.weekday(), sim.clock.minute_of_day):
			open_now.append(building_id)
	if open_now.is_empty() or generator.randi_range(1, 100) > int(sim.tuning["idle_drop_in_percent"]):
		return {}
	var target: String = open_now[generator.randi_range(0, open_now.size() - 1)]
	var action: Dictionary = Records.new_action("be_inside", "idle", Records.AT_INSIDE, target)
	action["minutes"] = generator.randi_range(int(sim.tuning["drop_in_min_minutes"]), int(sim.tuning["drop_in_max_minutes"]))
	return action


## Go and stand at the front of another household's home, hoping for a chat.
## Each household is chosen with weight base + the caller's best mutual regard
## with any of its members, counted from 0 to a limit (D-060): friends are
## called on far more often, strangers still sometimes.
static func _visit(sim: RefCounted, person: Dictionary, generator: RandomNumberGenerator) -> Dictionary:
	var homes: Array[String] = []
	var weights: Array[int] = []
	var total: int = 0
	for household_id: String in sim.state.sorted_household_ids():
		if household_id == person["household_id"]:
			continue
		var household: Dictionary = sim.state.households[household_id]
		var best: int = 0
		for member_id: String in household["member_ids"]:
			best = maxi(best, sim.state.mutual_regard(person["id"], member_id))
		var weight: int = int(sim.tuning["visit_base_weight"]) + clampi(best, 0, int(sim.tuning["visit_regard_weight_max"]))
		homes.append(household["home_id"])
		weights.append(weight)
		total += weight
	if homes.is_empty():
		return {}
	var roll: int = generator.randi_range(1, total)
	var target: String = homes[-1]
	for index: int in homes.size():
		roll -= weights[index]
		if roll <= 0:
			target = homes[index]
			break
	var action: Dictionary = Records.new_action("visit", "need", Records.AT_OUTSIDE, target)
	var front: Array = sim.area.front_of(target)
	action["tx"] = front[0]
	action["ty"] = front[1]
	action["minutes"] = int(sim.tuning["visit_wait_minutes"])
	return action


## The action an order starts, or {} (logged as order_failed) when it can no
## longer be carried out.
static func from_order(sim: RefCounted, person: Dictionary, order: Dictionary, home: String) -> Dictionary:
	match order["kind"]:
		"go_home":
			var be_home: Dictionary = Records.new_action("be_home", "player", Records.AT_INSIDE, home)
			be_home["minutes"] = int(sim.tuning["order_stay_minutes"])
			return be_home
		"go_to":
			var go: Dictionary = Records.new_action("go_to", "player", Records.AT_OUTSIDE, order["place_id"])
			var front: Array = sim.area.front_of(order["place_id"])
			go["tx"] = front[0]
			go["ty"] = front[1]
			go["minutes"] = int(sim.tuning["order_stay_minutes"])
			return go
		"go_out":
			# Asked by the main character: out in front of home for some air.
			var air: Dictionary = Records.new_action("sit_out", "player", Records.AT_OUTSIDE, home)
			var home_front: Array = sim.area.front_of(home)
			air["tx"] = home_front[0]
			air["ty"] = home_front[1]
			air["minutes"] = int(sim.tuning["order_stay_minutes"])
			return air
		"shop":
			# Asked by the main character: to the store for the groceries.
			var store: String = sim.area.institution_of_kind("store")
			if not sim.area.is_open(store, sim.clock.weekday(), sim.clock.minute_of_day):
				sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "order_failed", 1, {
					"person_id": person["id"], "place_id": store, "reason": "closed",
				})
				return {}
			var groceries: Dictionary = Records.new_action("shop", "player", Records.AT_INSIDE, store)
			groceries["minutes"] = int(sim.tuning["shop_minutes"])
			return groceries
		"enter":
			if not sim.area.is_open(order["place_id"], sim.clock.weekday(), sim.clock.minute_of_day):
				sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "order_failed", 1, {
					"person_id": person["id"], "place_id": order["place_id"], "reason": "closed",
				})
				return {}
			var inside: Dictionary = Records.new_action("be_inside", "player", Records.AT_INSIDE, order["place_id"])
			inside["minutes"] = int(sim.tuning["order_stay_minutes"])
			return inside
		"use_room":
			var kind: String = sim.area.interiors[home]["rooms"][order["room_id"]]["kind"]
			var use: Dictionary = Records.new_action(ACTION_IN_ROOM.get(kind, "be_home"), "player", Records.AT_INSIDE, home)
			use["room_kind"] = kind
			use["minutes"] = int(sim.tuning["order_stay_minutes"])
			return use
		"bring_meals":
			# Conditions may have changed since the order was given.
			if Economy.bring_meals_refusal(sim, person, order["household_id"]) != "":
				sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "order_failed", 1, {
					"person_id": person["id"], "helped_household_id": order["household_id"], "reason": "meals",
				})
				return {}
			var target_home: String = sim.state.households[order["household_id"]]["home_id"]
			var carry: Dictionary = Records.new_action("bring_meals", "player", Records.AT_OUTSIDE, target_home)
			var door_front: Array = sim.area.front_of(target_home)
			carry["other_id"] = order["household_id"]  # a house may hold two households
			carry["tx"] = door_front[0]
			carry["ty"] = door_front[1]
			carry["minutes"] = int(sim.tuning["visit_wait_minutes"])
			Economy.pack_meals(sim, person, carry)
			return carry
		"talk_to":
			var other: Dictionary = sim.state.people[order["other_id"]]
			var call: Dictionary = Records.new_action("call_on", "player", Records.AT_OUTSIDE, "")
			call["other_id"] = other["id"]
			call["minutes"] = int(sim.tuning["visit_wait_minutes"])
			if other["at"] == Records.AT_INSIDE:
				var front: Array = sim.area.front_of(other["place_id"])
				call["place_id"] = other["place_id"]
				call["tx"] = front[0]
				call["ty"] = front[1]
				return call
			if other["at"] == Records.AT_OUTSIDE:
				call["tx"] = other["x"]
				call["ty"] = other["y"]
				return call
			sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "order_failed", 1, {
				"person_id": person["id"], "other_id": other["id"], "reason": "away",
			})
	return {}


# --- Travelling --------------------------------------------------------------

static func _travel(sim: RefCounted, person: Dictionary, action: Dictionary) -> void:
	if not action["routed"]:
		action["routed"] = true
		var from_building: String = person["place_id"] if person["at"] == Records.AT_INSIDE else ""
		if action["where"] == Records.AT_INSIDE and from_building == action["place_id"]:
			# Already in the right building: nothing to walk.
			_arrive(sim, person, action)
			return
		if person["at"] == Records.AT_OFFMAP:
			person["at"] = Records.AT_OUTSIDE  # stepping back onto the map at the exit
		var here: Array = [person["x"], person["y"]] if from_building == "" else []
		var to_building: String = action["place_id"] if action["where"] == Records.AT_INSIDE else ""
		var to_point: Array = [action["tx"], action["ty"]]
		if action["where"] == Records.AT_OFFMAP:
			to_point = sim.area.exits[action["place_id"]]["point"]
		if MainCharacter.is_main(sim, person):
			# May stand anywhere the player clicked, so goes round buildings.
			action["path"] = Footpaths.route(sim.area, from_building, to_building, to_point, here)
		else:
			action["path"] = sim.area.route(from_building, to_building, to_point, here)
		if not action["path"].is_empty():
			step_outside(sim, person)
	if walk(sim, person, action["path"]):
		_arrive(sim, person, action)


## Someone indoors comes out of the door; someone outdoors stays as they are.
static func step_outside(sim: RefCounted, person: Dictionary) -> void:
	if person["at"] != Records.AT_INSIDE:
		return
	var from_building: String = person["place_id"]
	var door: Array = sim.area.door_of(from_building)
	person["at"] = Records.AT_OUTSIDE
	person["place_id"] = ""
	person["spot"] = ""
	person["x"] = door[0]
	person["y"] = door[1]
	if MainCharacter.is_main(sim, person):
		MainCharacter.log_went_out(sim, person, from_building)


## Walks one minute along a path, using it up, and says whether its end is
## reached.
static func walk(sim: RefCounted, person: Dictionary, path: Array) -> bool:
	var budget: int = int(sim.tuning["walk_inches_per_minute"])
	var trail: Array = [[person["x"], person["y"]]]
	while budget > 0 and not path.is_empty():
		var target: Array = path[0]
		var dx: int = int(target[0]) - int(person["x"])
		var dy: int = int(target[1]) - int(person["y"])
		var distance: int = int(sqrt(float(dx * dx + dy * dy)))
		if distance <= budget:
			person["x"] = int(target[0])
			person["y"] = int(target[1])
			budget -= distance
			path.pop_front()
		else:
			@warning_ignore("integer_division")
			person["x"] += dx * budget / distance
			@warning_ignore("integer_division")
			person["y"] += dy * budget / distance
			budget = 0
		trail.append([person["x"], person["y"]])
	sim.trails[person["id"]] = trail
	return path.is_empty()


static func _arrive(sim: RefCounted, person: Dictionary, action: Dictionary) -> void:
	match action["where"]:
		Records.AT_INSIDE:
			person["at"] = Records.AT_INSIDE
			person["place_id"] = action["place_id"]
			person["spot"] = sim.area.room_of_kind(action["place_id"], action["room_kind"])
		Records.AT_OFFMAP:
			person["at"] = Records.AT_OFFMAP
			person["place_id"] = ""
		_:
			person["at"] = Records.AT_OUTSIDE
			person["place_id"] = ""
	action["started"] = true
	var now: int = sim.clock.abs_minute()
	action["ends_at"] = action["until"] if action["until"] >= 0 else now + action["minutes"]
	if MainCharacter.is_main(sim, person):
		MainCharacter.log_begun(sim, person, action)
	if action["kind"] == "bring_meals":
		Economy.deliver_meals(sim, person, action)
	if action["kind"] == "be_in":
		HouseCalls.arrived(sim, action["place_id"])
	# A child come to play beside another: together if the other is still
	# playing there on their own, otherwise just playing (D-061).
	if action["kind"] == "play" and action["other_id"] != "":
		if not Social.begin_play_together(sim, person, sim.state.people[action["other_id"]]):
			action["other_id"] = ""
	# Someone returning from work or school reappears at the exit they left by.
	if action["where"] == Records.AT_OFFMAP:
		var point: Array = sim.area.exits[action["place_id"]]["point"]
		person["x"] = point[0]
		person["y"] = point[1]
