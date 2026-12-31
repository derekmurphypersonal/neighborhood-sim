extends RefCounted
## What the main character's friends do of their own accord (P-064;
## docs/MAIN_CHARACTER.md §4): every few days one of them walks over and
## knocks, to say hello, to ask a favor, or with meals when the family is ill
## or short of food; and a friend passes on news of other people.
##
## A friend is a grown-up neighbor on Friend terms both ways. That comes only
## from what the player does (social.gd), so where there are no friends
## nothing here runs. All it remembers is in WorldState.friends. The favors
## are invented (data/fiction/life/favors.json) and are answered like any
## other choice (life.gd).

const Records := preload("res://sim/state/records.gd")
const Behavior := preload("res://sim/systems/behavior.gd")
const Economy := preload("res://sim/systems/economy.gd")
const History := preload("res://sim/systems/history.gd")
const Life := preload("res://sim/systems/life.gd")

## What a friend thinks worth telling: turns in other people's lives.
const WORTH_TELLING: Array[String] = ["fell_ill", "laid_off", "found_work", "courting", "engaged", "expecting", "leaving_soon"]
## What a friend is in the middle of and will not leave for a visit.
const BUSY: Array[String] = ["talk", "play_together", "be_guest", "work", "shop", "school", "bring_meals", "eat"]


## Decides whether a friend will come by today, who, and about when.
static func on_day_start(sim: RefCounted) -> void:
	var friends: Dictionary = sim.state.friends
	if not friends.is_empty():
		friends["errand"] = {}  # yesterday's, if it came to nothing
	if sim.state.life.is_empty():
		return
	var close: Array = Life.friends(sim)
	if close.is_empty():
		return
	_remember(sim)
	friends = sim.state.friends
	var generator: RandomNumberGenerator = sim.rng.stream("friends")
	if sim.clock.day_index - int(friends["last_day"]) < int(sim.tuning["friend_gap_days"]) \
			or generator.randi_range(1, 1000) > int(sim.tuning["friend_per_mille"]):
		return
	friends["errand"] = {
		"friend_id": close[generator.randi_range(0, close.size() - 1)], "kind": "", "favor_id": "", "stage": "later",
		"at": generator.randi_range(int(sim.tuning["friend_from_minute"]), int(sim.tuning["friend_until_minute"]) - 60),
	}


static func fresh() -> Dictionary:
	return {"last_day": -1000, "errand": {}, "asked": {}, "told": 0}


static func _remember(sim: RefCounted) -> void:
	if sim.state.friends.is_empty():
		sim.state.friends = fresh()


## Every minute: sets a friend off when both are free, and sees them to the door.
static func step(sim: RefCounted) -> void:
	var errand: Dictionary = sim.state.friends.get("errand", {})
	if errand.is_empty():
		return
	var friend: Dictionary = sim.state.people[errand["friend_id"]]
	match errand["stage"]:
		"later":
			if sim.clock.minute_of_day >= int(sim.tuning["friend_until_minute"]) or not Life.friends(sim).has(friend["id"]):
				sim.state.friends["errand"] = {}
			elif sim.clock.minute_of_day >= int(errand["at"]) and _at_home_and_free(sim) and _can_come(sim, friend):
				_set_off(sim, errand, friend)
		"coming":
			if friend["action"].get("kind", "") != "visit":
				sim.state.friends["errand"] = {}  # called away on the way over
			elif friend["action"]["started"]:
				_at_the_door(sim, errand, friend)
		"there":
			if friend["action"].get("kind", "") != "visit":
				sim.state.friends["errand"] = {}


## True for a friend who has come to see the main character and nobody else.
static func waits_for_you(sim: RefCounted, person_id: String) -> bool:
	var errand: Dictionary = sim.state.friends.get("errand", {})
	return not sim.state.living_on and errand.get("friend_id", "") == person_id and errand.get("stage", "") != "later"


static func _home(sim: RefCounted) -> String:
	return sim.state.households[sim.state.player_household_id()]["home_id"]


static func _is_home(sim: RefCounted) -> bool:
	var me: Dictionary = sim.state.main_character()
	return me["at"] == Records.AT_INSIDE and me["place_id"] == _home(sim)


static func _at_home_and_free(sim: RefCounted) -> bool:
	var doing: String = sim.state.main_character()["action"].get("kind", "")
	return _is_home(sim) and doing != "sleep" and doing != "talk" and sim.state.invitation.is_empty() \
			and sim.state.life["choice"].is_empty()


static func _can_come(sim: RefCounted, friend: Dictionary) -> bool:
	var plan: Dictionary = Behavior.plan_today(sim, friend)
	return friend["at"] != Records.AT_OFFMAP and not (BUSY + ["sleep"]).has(friend["action"].get("kind", "")) \
			and not Behavior.is_sleep_time(plan, sim.clock.minute_of_day) and Behavior.away_now(sim, plan).is_empty() \
			and not Life.is_ill(sim, friend["id"]) and not History.is_now(sim, "stay_in")


static func _set_off(sim: RefCounted, errand: Dictionary, friend: Dictionary) -> void:
	_choose_reason(sim, errand, friend)
	errand["stage"] = "coming"
	sim.state.friends["last_day"] = sim.clock.day_index
	var visit: Dictionary = Records.new_action("visit", "social", Records.AT_OUTSIDE, _home(sim))
	var front: Array = sim.area.front_of(_home(sim))
	visit["tx"] = front[0]
	visit["ty"] = front[1]
	visit["minutes"] = int(sim.tuning["friend_wait_minutes"])
	friend["action"] = visit


## Meals when they are needed and can be spared; otherwise a favor to ask, or
## only to say hello. While time is passed over nobody could answer a favor.
static func _choose_reason(sim: RefCounted, errand: Dictionary, friend: Dictionary) -> void:
	errand["kind"] = "hello"
	var ours: Dictionary = sim.state.households[sim.state.player_household_id()]
	var theirs: Dictionary = sim.state.households[friend["household_id"]]
	var short: bool = int(ours["pantry_meals"]) < Economy.meals_per_day(sim, ours)
	if (short or Life.any_ill(sim, ours)) and int(theirs["pantry_meals"]) - int(sim.tuning["help_meals"]) >= Economy.meals_per_day(sim, theirs):
		errand["kind"] = "meals"
		return
	var generator: RandomNumberGenerator = sim.rng.stream("friends")
	if sim.state.living_on or generator.randi_range(1, 100) > int(sim.tuning["friend_favor_percent"]):
		return
	var open: Array = (sim.world["life"]["favors"] as Array).filter(func(favor: Dictionary) -> bool:
		return sim.clock.day_index - int(sim.state.friends["asked"].get(favor["id"], -1000)) >= int(sim.tuning["friend_favor_again_days"]))
	if not open.is_empty():
		errand["kind"] = "favor"
		errand["favor_id"] = open[generator.randi_range(0, open.size() - 1)]["id"]


static func _at_the_door(sim: RefCounted, errand: Dictionary, friend: Dictionary) -> void:
	errand["stage"] = "there"
	sim.state.greetings[friend["id"]] = sim.clock.abs_minute()  # they have knocked
	var home: bool = _is_home(sim)
	var event: Dictionary = {"person_id": friend["id"], "other_id": sim.state.main_character_id, "reason": errand["kind"], "missed": int(not home)}
	if errand["kind"] == "meals":
		var meals: int = int(sim.tuning["help_meals"])
		sim.state.households[friend["household_id"]]["pantry_meals"] -= meals
		sim.state.households[sim.state.player_household_id()]["pantry_meals"] += meals
		event["meals"] = meals
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "friend_came", 1, event)
	if errand["kind"] == "favor" and home and sim.state.life["choice"].is_empty():
		sim.state.friends["asked"][errand["favor_id"]] = sim.clock.day_index
		Life.ask_favor(sim, friend["id"], errand["favor_id"])


## The latest news of other people a friend can pass on in a talk, as an
## event ID; -1 if there is none. Each piece is told once, by whoever has it
## first, and only while it is recent.
static func news_from(sim: RefCounted, friend: Dictionary) -> int:
	if sim.state.life.is_empty() or not Life.friends(sim).has(friend["id"]):
		return -1
	_remember(sim)
	var log: Array = sim.state.event_log
	for index: int in range(log.size() - 1, -1, -1):
		var event: Dictionary = log[index]
		if int(event["id"]) <= int(sim.state.friends["told"]) or sim.clock.day_index - int(event["day"]) > int(sim.tuning["friend_news_days"]):
			return -1
		if not WORTH_TELLING.has(event["type"]) or _is_about(sim, event, friend):
			continue
		if event["type"] == "fell_ill" and not Life.is_ill(sim, event["person_id"]):
			continue
		sim.state.friends["told"] = event["id"]
		return event["id"]
	return -1


## Their own news, or your family's, is no news.
static func _is_about(sim: RefCounted, event: Dictionary, friend: Dictionary) -> bool:
	var households: Array = [event.get("household_id", "")]
	for field: String in ["person_id", "other_id"]:
		households.append(sim.state.people.get(event.get(field, ""), {}).get("household_id", ""))
	return households.has(friend["household_id"]) or households.has(sim.state.player_household_id())
