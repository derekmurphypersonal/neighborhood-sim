extends RefCounted
## Plain-language descriptions of what people are doing and of events.
## Presentation only.

const SimDate := preload("res://sim/clock/sim_date.gd")
const Records := preload("res://sim/state/records.gd")
const WeekSummary := preload("res://sim/reports/week_summary.gd")
const History := preload("res://sim/systems/history.gd")
const Weather := preload("res://sim/systems/weather.gd")
const Confidences := preload("res://sim/systems/confidences.gd")
const StreetEvents := preload("res://sim/systems/street_events.gd")
const FamilyLife := preload("res://sim/systems/family_life.gd")
const LifeWords := preload("res://view/life_words.gd")
const Pastimes := preload("res://sim/systems/pastimes.gd")
const GoingsOn := preload("res://sim/systems/goings_on.gd")


static func given_name(sim: RefCounted, person_id: String) -> String:
	return sim.state.people[person_id]["given_name"]


## What a person is doing, as a short phrase starting with a capital.
static func activity(sim: RefCounted, person: Dictionary) -> String:
	if person["id"] == sim.state.main_character_id:
		return own_activity(sim, person)
	var action: Dictionary = person["action"]
	if action.is_empty():
		return "Deciding what to do"
	var kind: String = action["kind"]
	if not action["started"]:
		match kind:
			"work": return "Leaving for work"
			"school": return "Leaving for school"
			"call_on": return "Going to talk to " + given_name(sim, action["other_id"])
			"visit": return "Going to call on a neighbor"
			"sit_out": return "Going to sit out with " + given_name(sim, action["other_id"]) if action["other_id"] != "" else "Stepping outside"
			"play": return "Going to play with " + given_name(sim, action["other_id"]) if action["other_id"] != "" else "Going out to play"
			"go_to", "walk_to": return "Out walking"
			"gather": return "Going to " + str(StreetEvents.now(sim).get("name", "the gathering"))
			"potter": return "Stepping outside"
			"attend": return "Going to see what's happening"
			"eat": return "Going home for a meal"
			"be_inside": return "Going to " + _place_name(sim, action["place_id"])
			"shop": return "Going to the store for groceries"
			"bring_meals": return "Carrying %d meals to the %s" % [int(action.get("meals", 0)), _household_at(sim, action["place_id"])]
			"be_guest": return "Going over to the " + _household_at(sim, action["place_id"])
		return "Heading home"
	if kind == "attend":
		var incident: Dictionary = GoingsOn.incident(sim.world, action["what"])
		var one: Dictionary = GoingsOn.now(sim)
		return str(incident.get("doing", "Looking on")) if person["id"] == one.get("a", "") or person["id"] == one.get("b", "") else "Looking on"
	if str(action.get("what", "")) != "":
		var busy: String = str(Pastimes.record(sim, action["what"]).get("doing", ""))
		if busy != "":
			return busy
	match kind:
		"sleep": return "Asleep"
		"potter": return "Busy out in front"
		"eat": return "Having a meal"
		"work": return "At work in " + _place_name(sim, action["place_id"]) if person["workplace_id"] != "" else "Away at work"
		"be_inside": return "In " + _place_name(sim, action["place_id"])
		"shop": return "Buying groceries"
		"school": return "Away at school"
		"be_home": return "At home"
		"pastime": return "Enjoying a pastime at home"
		"together": return "Round the radio with the family"
		"gather": return "At " + str(StreetEvents.now(sim).get("name", "the gathering"))
		"play": return "Playing outside"
		"play_together": return "Playing with " + given_name(sim, action["other_id"])
		"sit_out": return "Sitting out with " + given_name(sim, action["other_id"]) if action["other_id"] != "" else "Sitting out front"
		"visit": return "Calling at a neighbor's door"
		"go_to", "walk_to": return "Standing outside"
		"wait": return "Taking a moment"
		"bring_meals": return "At the door of the " + _household_at(sim, action["place_id"])
		"be_guest": return "Visiting the " + _household_at(sim, action["place_id"])
		"call_on": return "Looking for " + given_name(sim, action["other_id"])
		"talk": return "Talking with " + given_name(sim, action["other_id"])
	return kind


## What the main character is doing, said to the player.
static func own_activity(sim: RefCounted, person: Dictionary) -> String:
	var action: Dictionary = person["action"]
	var kind: String = action.get("kind", "")
	var home: String = sim.state.households[person["household_id"]]["home_id"]
	var at_home: bool = person["at"] == Records.AT_INSIDE and person["place_id"] == home
	if kind != "" and not action["started"]:
		match kind:
			"work": return "On the way to work"
			"call_on": return "Going to see " + given_name(sim, action["other_id"])
			"walk_to", "go_to": return "Walking"
			"gather": return "Going to " + str(StreetEvents.now(sim).get("name", "the gathering"))
			"be_inside": return "Walking to " + _place_name(sim, action["place_id"])
			"be_in": return "Going in at the " + _household_at(sim, action["place_id"])
			"attend": return "Going to see what's happening"
			"shop": return "Going for groceries"
			"bring_meals": return "Carrying meals to the " + _household_at(sim, action["place_id"])
		if at_home:
			return {"eat": "Going to the kitchen", "sleep": "Going to bed", "pastime": "Going to the living room"}.get(kind, "Going to another room")
		return "Walking home"
	match kind:
		"sleep": return "Asleep"
		"eat": return "Having " + meal_name(sim.clock.minute_of_day)
		"work": return "At work until " + twelve_hour(int(action["ends_at"]) % SimDate.MINUTES_PER_DAY)
		"be_inside": return "Looking around " + _place_name(sim, action["place_id"])
		"attend": return "Seeing what's going on"
		"shop": return "Buying groceries"
		"pastime": return "Enjoying a pastime"
		"together": return "Round the radio with the family"
		"gather": return "At " + str(StreetEvents.now(sim).get("name", "the gathering"))
		"bring_meals": return "Handing over the meals"
		"call_on": return "Waiting for " + given_name(sim, action["other_id"])
		"talk": return "Talking with " + given_name(sim, action["other_id"])
	if at_home:
		if sim.state.invitation.get("status", "") == "visiting":
			return "At home with your guest"
		return "At home, nothing planned"
	if person["at"] == Records.AT_OFFMAP:
		return "Just back from work"
	if person["at"] == Records.AT_OUTSIDE:
		return "Standing outside"
	return "In " + _place_name(sim, person["place_id"]) if sim.area.is_institution(person["place_id"]) else "Visiting the " + _household_at(sim, person["place_id"])


## The meal of the hour, as the story calls it.
static func meal_name(minute_of_day: int) -> String:
	return "breakfast" if minute_of_day < 630 else ("lunch" if minute_of_day < 960 else "supper")


static func _place_name(sim: RefCounted, building_id: String) -> String:
	if sim.area.institutions.has(building_id):
		return "the " + str(sim.area.institutions[building_id]["kind"])
	return str(sim.area.buildings[building_id]["label"]) if sim.area.buildings.has(building_id) else "work"


## A line about the household's pending invitation (D-063), or "".
static func invitation_note(sim: RefCounted) -> String:
	var invitation: Dictionary = sim.state.invitation
	if invitation.is_empty():
		return ""
	var guest: String = given_name(sim, invitation["guest_id"])
	match invitation["status"]:
		"coming":
			return "%s is on the way over" % guest
		"visiting":
			return "%s is visiting until %s" % [guest, twelve_hour(int(invitation["ends_at"]) % SimDate.MINUTES_PER_DAY)]
	@warning_ignore("integer_division")
	var day: int = int(invitation["at"]) / SimDate.MINUTES_PER_DAY
	var when: String = "today" if day == sim.clock.day_index else ("tomorrow" if day == sim.clock.day_index + 1 else SimDate.weekday_name(day))
	return "%s is coming over at %s %s" % [guest, twelve_hour(int(invitation["at"]) % SimDate.MINUTES_PER_DAY), when]


## The name of the household living in a building ("Twoson household").
static func _household_at(sim: RefCounted, building_id: String) -> String:
	var household_id: String = sim.state.household_at(building_id)
	return sim.state.households[household_id]["name"] if household_id != "" else "neighbors"


## An amount of money in whole cents, as dollars and cents.
static func money(cents: int) -> String:
	@warning_ignore("integer_division")
	return "$%d.%02d" % [cents / 100, cents % 100]


static func event_time(event: Dictionary) -> String:
	@warning_ignore("integer_division")
	return "%s %02d:%02d" % [SimDate.weekday_name(event["day"]).left(3), event["minute"] / 60, event["minute"] % 60]


## One line about something that happened. The main character is "you" and
## their household "your household"; how a talk went is said in words.
static func event(sim: RefCounted, entry: Dictionary) -> String:
	return _event(sim, entry, false)


## The same line in BBCode, the names of the player's family in bold teal.
static func event_rich(sim: RefCounted, entry: Dictionary) -> String:
	return _event(sim, entry, true)


const RICH_TEAL: String = "#2F5D62"


static func _who(sim: RefCounted, person_id: String, rich: bool, starts: bool = false) -> String:
	var name: String = given_name(sim, person_id)
	if person_id == sim.state.main_character_id:
		name = "You" if starts else "you"
	if rich and sim.state.people[person_id]["household_id"] == sim.state.player_household_id():
		return "[b][color=%s]%s[/color][/b]" % [RICH_TEAL, name]
	return name


static func _house(sim: RefCounted, household_id: String) -> String:
	var household: Dictionary = sim.state.households[household_id]
	return "your household" if household["player_controlled"] else "the " + str(household["name"])


static func _capital(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


static func _talk(sim: RefCounted, entry: Dictionary, rich: bool) -> String:
	var first: String = entry["a"]
	var second: String = entry["b"]
	if second == sim.state.main_character_id:
		first = entry["b"]
		second = entry["a"]
	var went: String = ""
	var least: int = mini(entry["a_change"], entry["b_change"])
	if least >= 4:
		went = " and got on well"
	elif least < 0:
		went = ", a little stiffly"
	var did: String = "played together" if entry.get("play", false) else ("met and talked" if entry["first_meeting"] else "talked")
	var about: String = ""
	if entry.has("topic"):
		about = " about %s" % str(History.event_by_id(sim.world, entry["topic"]).get("talk", "the news"))
	return "%s and %s %s%s%s." % [_who(sim, first, rich, true), _who(sim, second, rich), did, about, went]


static func _event(sim: RefCounted, entry: Dictionary, rich: bool) -> String:
	match entry["type"]:
		"conversation":
			return _talk(sim, entry, rich)
		"birthday":
			return "%s turned %d." % [_who(sim, entry["person_id"], rich, true), entry["age"]]
		"household_short_of_money":
			if entry["reason"] == "heating":
				return "%s could not pay all of the heating: the house is chilly." % _capital(_house(sim, entry["household_id"]))
			return "%s is short of money for %s." % [_capital(_house(sim, entry["household_id"])), entry["reason"]]
		"payday":
			var other: String = "" if entry["other_cents"] == 0 else " and %s besides" % money(entry["other_cents"])
			return "Payday: %s in wages%s for %s." % [money(entry["wages_cents"]), other, _house(sim, entry["household_id"])]
		"rent_paid":
			var paid: String = "Rent day: %s paid %s" % [_house(sim, entry["household_id"]), money(entry["paid_cents"])]
			return paid + (" and still owes %s." % money(entry["short_cents"]) if entry["short_cents"] > 0 else ".")
		"bill_paid":
			var bill: String = {"heating": "Heating", "clothes": "Clothes and things for the house"}[entry["bill"]]
			return "%s: %s paid %s." % [bill, _house(sim, entry["household_id"]), money(entry["paid_cents"])]
		"shopping":
			if entry["meals"] < entry["wanted_meals"]:
				return "%s could afford only %d of %d meals at the store (%s)." % [
					_who(sim, entry["person_id"], rich, true), entry["meals"], entry["wanted_meals"], money(entry["cost_cents"]),
				]
			return "%s bought groceries: %d meals for %s." % [_who(sim, entry["person_id"], rich, true), entry["meals"], money(entry["cost_cents"])]
		"empty_pantry":
			return "The pantry is empty at %s: meals are thin." % ("your house" if _house(sim, entry["household_id"]) == "your household" else _house(sim, entry["household_id"]))
		"missed_work":
			return "%s missed a day's work and lost %s in wages." % [_who(sim, entry["person_id"], rich, true), money(entry["lost_cents"])]
		"invitation":
			return "%s asked %s over for %s %s." % [
				_who(sim, entry["person_id"], rich, true), _who(sim, entry["guest_id"], rich),
				twelve_hour(entry["visit_minute"]), "today" if entry["visit_day"] == entry["day"] else SimDate.weekday_name(entry["visit_day"]),
			]
		"invitation_declined":
			var why: String = {"away": "they are away", "asleep": "it is past their bedtime", "falling_out": "they are not on speaking terms with you"}.get(entry["reason"], "they cannot come")
			return "%s sent regrets: %s." % [_who(sim, entry["guest_id"], rich, true), why]
		"guest_arrived":
			var fed: String = " There was a meal for them." if entry["meal"] else " There was nothing in the pantry to offer."
			return "%s came over to %s.%s" % [_who(sim, entry["guest_id"], rich, true), _house(sim, entry["household_id"]).replace("your household", "your house"), fed]
		"visit_hosted":
			var hosts: Array[String] = []
			for host_id: String in entry["host_ids"]:
				hosts.append(_who(sim, host_id, rich))
			var hosted_by: String = "with " + listed(hosts) if not hosts.is_empty() else "though nobody was at home"
			return "%s spent an hour at %s, %s." % [_who(sim, entry["guest_id"], rich, true), _house(sim, entry["household_id"]).replace("your household", "your house"), hosted_by]
		"helped_neighbor":
			return "%s brought %d meals to the %s. They will remember it." % [
				_who(sim, entry["person_id"], rich, true), entry["meals"], sim.state.households[entry["helped_household_id"]]["name"],
			]
		"order_failed":
			var tried: String = _who(sim, entry["person_id"], rich, true)
			if entry.get("reason", "") == "meals":
				return "%s kept the meals: the %s no longer needed them, or your pantry could not spare them." % [
					tried, sim.state.households[entry["helped_household_id"]]["name"],
				]
			if entry.get("reason", "") == "closed":
				return "%s found %s closed." % [tried, _place_name(sim, entry["place_id"])]
			var failed: String = {"asleep": "%s missed %s, who is asleep now.", "busy": "%s didn't get to talk with %s this time."}.get(
					entry.get("reason", ""), "%s missed %s, who has left the street.")
			return failed % [tried, _who(sim, entry["other_id"], rich)]
		"moved_in":
			return "%s moved in at %s." % [_who(sim, entry["person_id"], rich, true), str(sim.area.buildings[entry["place_id"]]["label"]).trim_suffix(".")]
		"greeted":
			return "%s knocked at your door." % _who(sim, entry["person_id"], rich, true) if entry["how"] == "knock" else "%s said hello to you." % _who(sim, entry["person_id"], rich, true)
		"friend_came":
			var friend: String = _who(sim, entry["person_id"], rich, true)
			var out: String = " You were out." if int(entry["missed"]) == 1 else ""
			if entry["reason"] == "meals":
				return "%s brought you %d meals, as a friend would.%s" % [friend, entry["meals"], out]
			return "%s came by to see you.%s" % [friend, out]
		"turned_out_well":
			return str(Confidences.record(sim, entry["item_id"]).get("end", "Something turned out well for {name}.")).replace("{name}", _who(sim, entry["person_id"], rich, true))
		"street_event":
			return StreetEvents.record(sim, entry["event_id"]).get("soon" if int(entry["eve"]) == 1 else "today", "")
		"joined_in":
			return StreetEvents.record(sim, entry["event_id"]).get("joined", "")
		"supper":
			return FamilyLife.supper_line(sim, entry["line_id"]).replace("{teller}", _who(sim, entry["other_id"], rich, true))
		"family_evening":
			var together: Array[String] = []
			for member_id: String in entry["with_ids"]:
				together.append(_who(sim, member_id, rich))
			return "You spent the evening together, with %s." % listed(together) if not together.is_empty() else "You spent the evening in."
		"time_passed":
			return "%d days went by." % entry["days"]
		"asked_family":
			var favor: String = {"groceries": "to get the groceries", "come_home": "to come home", "go_out": "to get some air"}.get(entry["request"], "for something")
			return "%s asked %s %s." % [_who(sim, entry["person_id"], rich, true), _who(sim, entry["other_id"], rich), favor]
		"called_in":
			var by: String = _who(sim, entry["other_id"], rich, true) if entry["other_id"] != "" else "Someone"
			return "%s asked %s in." % [by, _who(sim, entry["person_id"], rich)]
		"had_cup":
			return "%s sat down with %s at the kitchen table, over a cup of something." % [_who(sim, entry["person_id"], rich, true), _who(sim, entry["other_id"], rich)]
		"incident":
			return LifeWords.incident(sim, entry, "seen")
		"incident_over":
			return LifeWords.incident(sim, entry, "over")
		"news":
			return "In the news: %s." % str(History.event_by_id(sim.world, entry["event_id"]).get("headline", "")).trim_suffix(".")
	return LifeWords.event(sim, entry,
			_who(sim, entry["person_id"], rich, true) if entry.has("person_id") else "",
			_who(sim, entry["other_id"], rich) if entry.get("other_id", "") != "" else "",
			_house(sim, entry["household_id"]) if entry.has("household_id") else "")


## "Walter, Carol and you"
static func listed(names: Array[String]) -> String:
	if names.size() < 2:
		return "".join(PackedStringArray(names))
	return ", ".join(PackedStringArray(names.slice(0, -1))) + " and " + names[-1]


## Whom or what a line of news is about, to show on the street: [kind, id].
static func event_target(sim: RefCounted, entry: Dictionary) -> Array:
	match entry["type"]:
		"conversation":
			return ["person", entry["b"] if entry["a"] == sim.state.main_character_id else entry["a"]]
		"news":
			return ["news", entry["event_id"]]
		"school_out", "school_back", "moved_away":
			return []
		"street_event":
			return ["building", entry["home_id"]]
		"incident", "incident_over":
			return ["building", entry["place_id"]]
		"payday", "rent_paid", "bill_paid", "put_by", "empty_pantry", "household_short_of_money", "leaving_soon", "new_neighbors":
			return ["building", sim.state.households[entry["household_id"]]["home_id"]]
		"invitation", "invitation_declined", "guest_arrived", "visit_hosted":
			return ["person", entry["guest_id"]]
		"order_failed":
			if entry.has("place_id"):
				return ["building", entry["place_id"]]
	return ["person", entry["person_id"]] if entry.has("person_id") else []


## Which small picture the feed shows beside an event.
static func event_icon(entry: Dictionary) -> String:
	match entry["type"]:
		"conversation":
			return "meet" if entry["first_meeting"] else "talk"
		"birthday":
			return "cake"
		"supper", "family_evening":
			return "plate"
		"payday":
			return "coin"
		"rent_paid", "bill_paid", "put_by":
			return "rent"
		"bought_thing":
			return "basket"
		"shopping":
			return "basket"
		"empty_pantry":
			return "plate"
		"missed_work":
			return "clock"
		"household_short_of_money":
			return "short"
		"helped_neighbor":
			return "basket"
		"invitation", "guest_arrived", "visit_hosted", "friend_came", "called_in":
			return "guest"
		"had_cup":
			return "plate"
		"incident", "incident_over", "chose":
			return "talk"
		"invitation_declined":
			return "away"
		"courting", "engaged", "married", "turned_out_well", "street_event", "joined_in":
			return "friends"
		"expecting", "born":
			return "cake"
		"fell_ill", "got_better":
			return "plate"
		"better_job", "found_work", "finished_school":
			return "coin"
		"laid_off", "left_job", "shorter_hours":
			return "short"
		"new_neighbors", "leaving_soon", "moved_away":
			return "guest"
		"news":
			return "clock"
		"order_failed":
			match entry.get("reason", ""):
				"closed": return "closed"
				"meals": return "plate"
			return "away"
	return "dot"


## How someone seems, read from their needs alone: a word and a face kind
## ("happy", "fine", "low", "asleep"). Presentation only; nothing is stored.
static func mood(person: Dictionary) -> Dictionary:
	var action: Dictionary = person["action"]
	if not action.is_empty() and action["started"] and action["kind"] == "sleep":
		return {"word": "Asleep", "face": "asleep", "need": ""}
	var lowest_name: String = ""
	var lowest: int = Records.NEED_MAX + 1
	for need_name: String in Records.NEED_NAMES:
		if int(person["needs"][need_name]) < lowest:
			lowest = person["needs"][need_name]
			lowest_name = need_name
	@warning_ignore("integer_division")
	var percent: int = lowest * 100 / Records.NEED_MAX
	if percent >= MOOD_CHEERFUL_PERCENT:
		return {"word": "Cheerful", "face": "happy", "need": ""}
	if percent >= MOOD_CONTENT_PERCENT:
		return {"word": "Content", "face": "fine", "need": ""}
	var word: String = MOOD_WORDS[lowest_name]
	if percent < MOOD_VERY_PERCENT:
		word = "Very " + word.to_lower()
	return {"word": word, "face": "low", "need": lowest_name}


const MOOD_CHEERFUL_PERCENT: int = 70
const MOOD_CONTENT_PERCENT: int = 45
const MOOD_VERY_PERCENT: int = 20
const MOOD_WORDS: Dictionary = {"hunger": "Hungry", "rest": "Tired", "company": "Lonely", "fun": "Bored"}

## A word for how two people stand, from the regard each way. The lower of
## the two decides, since a friendship needs both sides. The thresholds are
## the simulation's own (data/tuning/daily_life.json, D-060), so the words
## match what residents act on; Friend matches "Make friends" in
## sim/reports/week_goals.gd.
static func relationship_word(tuning: Dictionary, met: bool, mine: int, theirs: int) -> String:
	if not met:
		return "Stranger"
	var lower: int = mini(mine, theirs)
	if lower >= int(tuning["regard_friend"]):
		return "Friend"
	if lower >= int(tuning["regard_friendly"]):
		return "Friendly"
	if lower <= int(tuning["regard_unfriendly"]):
		return "Unfriendly"
	if lower < 0:
		return "Cool"
	return "Acquaintance"


## Which week of the game a day falls in: the week (Monday to Sunday) the
## game started in is week 1.
static func week_number(start_day: int, day_index: int) -> int:
	@warning_ignore("integer_division")
	return (WeekSummary.week_start(day_index) - WeekSummary.week_start(start_day)) / 7 + 1


const FACT_LABELS: Dictionary = {
	"building_type": "Kind of building", "stories": "Stories", "label": "Address as printed", "mapped_use": "Use on the map",
	"construction": "Construction", "roof": "Roof", "porches": "Porches (dashed)", "footprint": "Main block (measured)",
	"valid": "Standing in April 1950",
}
const DAY_KIND_LABELS: Array = [["weekday", "Weekdays"], ["saturday", "Saturday"], ["sunday", "Sunday"]]


static func clock_time(minute: int) -> String:
	@warning_ignore("integer_division")
	return "%d:%02d" % [minute / 60, minute % 60]


## "4:00 pm"
static func twelve_hour(minute_of_day: int) -> String:
	@warning_ignore("integer_division")
	var hour: int = minute_of_day / 60
	var shown: int = hour % 12
	if shown == 0:
		shown = 12
	return "%d:%02d %s" % [shown, minute_of_day % 60, "am" if hour < 12 else "pm"]


const MONTH_NAMES: Array[String] = [
	"January", "February", "March", "April", "May", "June",
	"July", "August", "September", "October", "November", "December",
]


## "Tuesday 4 April 1950"
static func long_date(day_index: int) -> String:
	var date: Dictionary = SimDate.from_day_index(day_index)
	return "%s %d %s %d" % [SimDate.weekday_name(day_index), date["day"], MONTH_NAMES[int(date["month"]) - 1], date["year"]]


## The weather now in a few words ("Heavy rain", "Snow · 4 inches lying"), or
## "" on a street without weather.
static func weather(sim: RefCounted) -> String:
	if sim.state.life.is_empty():
		return ""
	if History.is_now(sim, "stay_in"):
		return "A great storm"
	var rain: int = Weather.rain_now(sim)
	var snow: int = Weather.snow_now(sim)
	var words: String = "Cloudy" if Weather.cloud(sim) >= 60 else "Clear"
	if rain > 0:
		words = ["", "Light rain", "Rain", "Heavy rain"][rain]
	elif snow > 0:
		words = ["", "Light snow", "Snow", "Heavy snow"][snow]
	var deep: int = Weather.depth(sim)
	if deep >= 2:
		@warning_ignore("integer_division")
		words += " · " + ("a dusting" if deep < 10 else ("an inch lying" if deep < 20 else "%d inches lying" % (deep / 10)))
	return words


## "Tuesday 4 April 1950, 6:00 pm": a moment in the game, for the saved game.
static func moment(day_index: int, minute_of_day: int) -> String:
	return "%s, %s" % [long_date(day_index), twelve_hour(minute_of_day)]


## What is known about a building, as text. The parts come from
## sim/reports/building_info.gd and are kept apart here too: documented
## exterior first, then the fictional interior, then the fictional scenario.
static func building_info(sim: RefCounted, info: Dictionary) -> String:
	var lines: Array[String] = []
	var exterior: Dictionary = info["exterior"]
	if info["area_placeholder"]:
		lines.append("[color=#ffeb8c]FICTIONAL TEST BUILDING. This street is a made-up stand-in for development. It is not a real place.[/color]")
		lines.append("")
	lines.append("[b]Documented exterior[/b]")
	if exterior["documented"]:
		lines.append("  Research status: %s" % exterior["status"])
		var readings: Array = exterior.get("readings", [])
		for fact: Dictionary in (readings if not readings.is_empty() else exterior["facts"]):
			var status: String = " (%s)" % fact["status"] if fact.has("status") else ""
			lines.append("  %s: %s%s" % [FACT_LABELS.get(fact["field"], fact["field"]), fact["value"], status])
		var dated: String = dated_record(exterior.get("valid", {}))
		if dated != "":
			lines.append("  On the map: %s" % dated)
		for detail: String in exterior.get("details", []):
			lines.append("  Also mapped: %s" % detail)
		if str(exterior.get("note", "")) != "":
			lines.append("  Note: %s" % exterior["note"])
		for block: Dictionary in exterior.get("field_notes", []):
			lines.append("  %s, %s: %s" % [FACT_LABELS.get(block["field"], block["field"]), block["status"], block["text"]])
		for source: Dictionary in exterior["sources"]:
			lines.append("  Source %s, %s (finding %s)" % [source.get("source_id", "?"), source.get("locator", "?"), source.get("finding_id", "?")])
		if exterior["reasoning"] != "":
			lines.append("  Reasoning: %s" % exterior["reasoning"])
		if str(exterior.get("read", "")) != "":
			lines.append("  %s" % exterior["read"])
		if str(exterior.get("credit_line", "")) != "":
			lines.append("  Map: %s." % exterior["credit_line"])
	else:
		lines.append("  Nothing is documented about this building.")
		lines.append("")
		lines.append("[b]Placeholder exterior (invented)[/b]")
		for fact: Dictionary in exterior["facts"]:
			lines.append("  %s: %s" % [FACT_LABELS.get(fact["field"], fact["field"]), fact["value"]])
	lines.append("")
	lines.append("[b]Interior (fictional)[/b]")
	var interior: Dictionary = info["interior"]
	if interior.is_empty():
		lines.append("  No interior has been made for this building.")
	else:
		lines.append("  Invented layout \"%s\": %s." % [interior["name"], ", ".join(PackedStringArray(interior["rooms"])).to_lower()])
		lines.append("  Interiors are never taken from the historical record.")
	lines.append("")
	lines.append("[b]In this scenario (fictional)[/b]")
	var institution: Dictionary = info["institution"]
	if not institution.is_empty():
		var standing: String = "documented, %s" % institution["status"] if institution["documented"] else "invented, not a documented business"
		lines.append("  %s (%s)" % [institution["name"], standing])
		for entry: Array in DAY_KIND_LABELS:
			var hours: Variant = institution["hours"].get(entry[0])
			var open: String = "closed" if typeof(hours) != TYPE_ARRAY else "%s to %s" % [clock_time(int(hours[0])), clock_time(int(hours[1]))]
			lines.append("    %s: %s" % [entry[1], open])
	for household: Dictionary in info["households"]:
		var names: PackedStringArray = []
		for member_id: String in household["member_ids"]:
			names.append(given_name(sim, member_id))
		lines.append("  Home of the %s: %s. All residents are fictional." % [household["name"], ", ".join(names)])
	if institution.is_empty() and (info["households"] as Array).is_empty():
		lines.append("  Nobody lives or works here in this scenario.")
	return "\n".join(lines)


## When a record holds, in words, from its "valid" block (P-038): "" when it
## has none. Dates known only between two sources are given as those
## sources say, never as an invented year.
static func dated_record(valid: Dictionary) -> String:
	if valid.is_empty():
		return ""
	var parts: Array[String] = []
	match str(valid.get("from_precision", "")):
		"before_start":
			parts.append("standing when the game begins (likely, not shown by the map)")
		"between_sources":
			var bounds: Dictionary = valid.get("from_bounds", {})
			parts.append("built after %s, by %s" % [_bound(bounds, "after"), _bound(bounds, "by")])
		_:
			if valid.get("from") != null:
				parts.append("from %s" % str(valid["from"]))
	if valid.get("to") == null:
		parts.append("no end recorded")
	elif str(valid.get("to_precision", "")) == "between_sources":
		var bounds: Dictionary = valid.get("to_bounds", {})
		parts.append("gone after %s, by %s" % [_bound(bounds, "after"), _bound(bounds, "by")])
	else:
		parts.append("until %s" % str(valid["to"]))
	return "; ".join(PackedStringArray(parts))


## A bound's source, without its parenthesis ("1957 (1957 volume)" -> "1957").
static func _bound(bounds: Dictionary, key: String) -> String:
	return str(bounds.get(key, "an unknown date")).get_slice(" (", 0)


## A street name written out for headings: "Maynard St." -> "Maynard Street".
static func street_long(street_name: String) -> String:
	for entry: Array in [[" St.", " Street"], [" Av.", " Avenue"], [" Ave.", " Avenue"], [" Rd.", " Road"]]:
		if street_name.ends_with(entry[0]):
			return street_name.trim_suffix(entry[0]) + entry[1]
	return street_name


## The name of the street a building fronts (the street its front point is
## on), as in the area data; "" if the area has no street.
static func street_of(area: RefCounted, building_id: String) -> String:
	if not area.buildings.has(building_id):
		return ""
	var front: Array = area.front_of(building_id)
	var at: Vector2 = Vector2(front[0], front[1])
	var best: float = INF
	var found: String = ""
	var ids: Array = area.streets.keys()
	ids.sort()
	for street_id: String in ids:
		var line: Array = area.streets[street_id]["centerline"]
		for index: int in line.size() - 1:
			var a: Vector2 = Vector2(line[index][0], line[index][1])
			var b: Vector2 = Vector2(line[index + 1][0], line[index + 1][1])
			var distance: float = Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at)
			if distance < best:
				best = distance
				found = str(area.streets[street_id]["name"])
	return found


## How the interface names the place and says what in it is documented and
## what is invented (CLAUDE.md rules 6 and 9, D-035), read from the area data
## alone. home_id is the player's home, whose street names the place.
##
## A stand-in area (its files declare it fictional) is called made up
## everywhere. A researched area says what its street and buildings were read
## from (its area record's mapped_from and mapped_from_full) and that the
## people, households and interiors are invented.
static func place(area: RefCounted, home_id: String) -> Dictionary:
	var street: String = street_long(street_of(area, home_id))
	if street == "":
		street = str(area.display_name)
	var words: Dictionary = {"fictional": area.placeholder, "street": street, "credit": ""}
	if area.placeholder:
		words["badge"] = ["FICTIONAL TEST STREET: not a real place"]
		words["tooltip"] = "%s is a development stand-in. It is not Linden and not a real place." % street
		words["note"] = "%s is a made-up test street, not a real place." % street
		words["help_badge"] = "%s is made up: not a real place" % street
		words["help_heading"] = "A made-up street"
		words["help_text"] = "%s is a test street for building the game: not Linden, not a real place, and everyone on it is invented." % street
		words["welcome"] = "%s is a made-up test street used while the game is being built. It is not a real place, and everyone on it is invented." % street
		words["paper_line"] = "A made-up street for testing; not a real place"
		words["building_stamp"] = ["FICTIONAL TEST BUILDING", "a made-up street; not a real place"]
		return words
	var record: Dictionary = area.area_record
	var short_name: String = str(record.get("short_name", area.display_name))
	var from: String = str(record.get("mapped_from", "the historical record"))
	var from_full: String = str(record.get("mapped_from_full", from))
	words["credit"] = str(record.get("credit_line", ""))
	words["badge"] = ["%s · as on %s" % [short_name, from], "Street and buildings from the map; residents and interiors invented"]
	words["tooltip"] = "The street, the lots and the outsides of the buildings of %s are from %s. Everyone who lives here, the households, the interiors, the opening hours and everything that happens are invented for the game. Click a building and choose \"About this house\" to see what the record says and how sure it is." % [short_name, from_full]
	words["note"] = "A real street, drawn from %s. The people are invented." % from
	words["help_badge"] = "Real street (%s); invented people" % from
	words["help_heading"] = "A real street, invented people"
	words["help_text"] = "%s, its lots and the outsides of its buildings come from %s. Everyone on it, the households, the insides of the houses and the opening hours are invented. Click a building and choose \"About this house\" to see what the record says and how sure it is." % [street, from_full]
	words["welcome"] = "%s, its lots and the outsides of its buildings are drawn from %s. Everyone who lives here, the households and the insides of the houses are invented for the game." % [street, from]
	words["paper_line"] = "The game's own paper; everyone in it is invented"
	words["building_stamp"] = ["OUTSIDE FROM %s" % from.trim_prefix("the ").to_upper(), "people and interiors invented"]
	return words
