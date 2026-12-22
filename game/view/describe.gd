extends RefCounted
## Plain-language descriptions of what people are doing and of events.
## Presentation only.

const SimDate := preload("res://sim/clock/sim_date.gd")
const Records := preload("res://sim/state/records.gd")
const WeekSummary := preload("res://sim/reports/week_summary.gd")


static func given_name(sim: RefCounted, person_id: String) -> String:
	return sim.state.people[person_id]["given_name"]


## What a person is doing, as a short phrase starting with a capital.
static func activity(sim: RefCounted, person: Dictionary) -> String:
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
			"go_to", "walk_to": return "Walking where you sent them"
			"eat": return "Going home for a meal"
			"be_inside": return "Going to " + _place_name(sim, action["place_id"])
			"shop": return "Going shopping at " + _place_name(sim, action["place_id"])
			"bring_meals": return "Carrying %d meals to the %s" % [int(action.get("meals", 0)), _household_at(sim, action["place_id"])]
			"be_guest": return "Going over to the " + _household_at(sim, action["place_id"])
		return "Heading home"
	match kind:
		"sleep": return "Asleep"
		"eat": return "Having a meal"
		"work": return "At work in " + _place_name(sim, action["place_id"]) if person["workplace_id"] != "" else "Away at work"
		"be_inside": return "In " + _place_name(sim, action["place_id"])
		"shop": return "Shopping in " + _place_name(sim, action["place_id"])
		"school": return "Away at school"
		"be_home": return "At home"
		"pastime": return "Enjoying a pastime at home"
		"play": return "Playing outside"
		"play_together": return "Playing with " + given_name(sim, action["other_id"])
		"sit_out": return "Sitting out with " + given_name(sim, action["other_id"]) if action["other_id"] != "" else "Sitting out front"
		"visit": return "Calling at a neighbor's door"
		"go_to", "walk_to": return "Waiting where you sent them"
		"wait": return "Taking a moment"
		"bring_meals": return "At the door of the " + _household_at(sim, action["place_id"])
		"be_guest": return "Visiting the " + _household_at(sim, action["place_id"])
		"call_on": return "Looking for " + given_name(sim, action["other_id"])
		"talk": return "Talking with " + given_name(sim, action["other_id"])
	return kind


static func _place_name(sim: RefCounted, building_id: String) -> String:
	if sim.area.institutions.has(building_id):
		return "the " + sim.area.institutions[building_id]["name"]
	return "the " + str(sim.area.buildings[building_id]["label"]) if sim.area.buildings.has(building_id) else "work"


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


static func _household(sim: RefCounted, entry: Dictionary) -> String:
	return sim.state.households[entry["household_id"]]["name"]


## An amount of money in whole cents, as dollars and cents.
static func money(cents: int) -> String:
	@warning_ignore("integer_division")
	return "$%d.%02d" % [cents / 100, cents % 100]


static func event_time(event: Dictionary) -> String:
	@warning_ignore("integer_division")
	return "%s %02d:%02d" % [SimDate.weekday_name(event["day"]).left(3), event["minute"] / 60, event["minute"] % 60]


static func event(sim: RefCounted, entry: Dictionary) -> String:
	return _event(sim, entry, [], false)


## The same sentence as event(), in BBCode for the feed: names of the
## player's household (player_ids) in bold teal, regard changes green or red
## with a bold sign, so they read without the colour too. With chevrons, each
## change is preceded by CHEVRON_UP or CHEVRON_DOWN (outside any tag), for the
## caller to replace with a small drawn arrow.
static func event_rich(sim: RefCounted, entry: Dictionary, player_ids: Array, chevrons: bool = false) -> String:
	var text: String = _event(sim, entry, player_ids, true)
	if not chevrons:
		text = text.replace(CHEVRON_UP, "").replace(CHEVRON_DOWN, "")
	return text


## Markers in event_rich's text where a regard change went up or down.
const CHEVRON_UP: String = "\u0001"
const CHEVRON_DOWN: String = "\u0002"


const RICH_TEAL: String = "#2F5D62"
const RICH_GOOD: String = "#3E7A33"
const RICH_BAD: String = "#B5442F"
const RICH_EVEN: String = "#7A6658"


static func _who(sim: RefCounted, person_id: String, player_ids: Array, rich: bool) -> String:
	var name: String = given_name(sim, person_id)
	if rich and player_ids.has(person_id):
		return "[b][color=%s]%s[/color][/b]" % [RICH_TEAL, name]
	return name


static func _house(sim: RefCounted, entry: Dictionary, player_ids: Array, rich: bool) -> String:
	var name: String = _household(sim, entry)
	if rich and sim.state.households[entry["household_id"]]["player_controlled"]:
		return "[b][color=%s]%s[/color][/b]" % [RICH_TEAL, name]
	return name


static func _change(amount: int, rich: bool) -> String:
	if not rich:
		return "%+d" % amount
	var color: String = RICH_GOOD if amount > 0 else (RICH_BAD if amount < 0 else RICH_EVEN)
	# A true minus sign, as wide as the plus, and both in bold.
	var sign: String = "+" if amount > 0 else ("\u2212" if amount < 0 else "\u00b1")
	var mark: String = CHEVRON_UP if amount > 0 else (CHEVRON_DOWN if amount < 0 else "")
	return "%s[color=%s][b]%s%d[/b][/color]" % [mark, color, sign, absi(amount)]


static func _event(sim: RefCounted, entry: Dictionary, players: Array, rich: bool) -> String:
	match entry["type"]:
		"conversation":
			var first: String = " (their first meeting)" if entry["first_meeting"] else ""
			var did: String = "played together" if entry.get("play", false) else "talked"
			return "%s and %s %s for %d minutes%s. Regard: %s %s, %s %s." % [
				_who(sim, entry["a"], players, rich), _who(sim, entry["b"], players, rich), did, entry["minutes"], first,
				given_name(sim, entry["a"]), _change(entry["a_change"], rich), given_name(sim, entry["b"]), _change(entry["b_change"], rich),
			]
		"birthday":
			return "%s turned %d." % [_who(sim, entry["person_id"], players, rich), entry["age"]]
		"household_short_of_money":
			return "The %s is short of money for %s." % [_house(sim, entry, players, rich), entry["reason"]]
		"payday":
			var other: String = "" if entry["other_cents"] == 0 else " and %s other income" % money(entry["other_cents"])
			return "Payday: the %s received %s in wages%s." % [_house(sim, entry, players, rich), money(entry["wages_cents"]), other]
		"rent_paid":
			if entry["short_cents"] > 0:
				return "Rent day: the %s paid %s and still owes %s." % [_house(sim, entry, players, rich), money(entry["paid_cents"]), money(entry["short_cents"])]
			return "Rent day: the %s paid %s." % [_house(sim, entry, players, rich), money(entry["paid_cents"])]
		"shopping":
			if entry["meals"] < entry["wanted_meals"]:
				return "%s could afford only %d of %d meals at the store (%s)." % [
					_who(sim, entry["person_id"], players, rich), entry["meals"], entry["wanted_meals"], money(entry["cost_cents"]),
				]
			return "%s bought %d meals for the %s (%s)." % [
				_who(sim, entry["person_id"], players, rich), entry["meals"], _house(sim, entry, players, rich), money(entry["cost_cents"]),
			]
		"empty_pantry":
			return "The %s has nothing in the pantry: meals are thin." % _house(sim, entry, players, rich)
		"missed_work":
			return "%s missed a day's work and lost %s in wages." % [_who(sim, entry["person_id"], players, rich), money(entry["lost_cents"])]
		"invitation":
			return "%s asked %s over for %s %s." % [
				_who(sim, entry["person_id"], players, rich), _who(sim, entry["guest_id"], players, rich),
				twelve_hour(entry["visit_minute"]), "today" if entry["visit_day"] == entry["day"] else SimDate.weekday_name(entry["visit_day"]),
			]
		"invitation_declined":
			var why: String = {"away": "they are away", "asleep": "it is past their bedtime", "falling_out": "they are not on speaking terms"}.get(entry["reason"], "they cannot come")
			return "%s sent regrets to the %s: %s." % [_who(sim, entry["guest_id"], players, rich), _house(sim, entry, players, rich), why]
		"guest_arrived":
			var fed: String = " and was given a meal" if entry["meal"] else " (there was nothing in the pantry to offer)"
			return "%s came over to the %s%s." % [_who(sim, entry["guest_id"], players, rich), _house(sim, entry, players, rich), fed]
		"visit_hosted":
			var hosts: Array[String] = []
			for host_id: String in entry["host_ids"]:
				hosts.append(given_name(sim, host_id))
			var hosted_by: String = "with " + ", ".join(PackedStringArray(hosts)) if not hosts.is_empty() else "though nobody was at home"
			return "%s spent an hour at the %s, %s." % [_who(sim, entry["guest_id"], players, rich), _house(sim, entry, players, rich), hosted_by]
		"helped_neighbor":
			return "%s brought %d meals to the %s. They will remember it." % [
				_who(sim, entry["person_id"], players, rich), entry["meals"], sim.state.households[entry["helped_household_id"]]["name"],
			]
		"order_failed":
			if entry.get("reason", "") == "meals":
				return "%s did not take the meals to the %s: they were no longer needed, or your pantry could not spare them." % [
					_who(sim, entry["person_id"], players, rich), sim.state.households[entry["helped_household_id"]]["name"],
				]
			if entry.get("reason", "") == "closed":
				return "%s found %s closed." % [_who(sim, entry["person_id"], players, rich), _place_name(sim, entry["place_id"])]
			var failed: String = {"asleep": "%s could not talk with %s, who is asleep.", "busy": "%s could not get to talk with %s this time."}.get(
					entry.get("reason", ""), "%s could not find %s: away from the street.")
			return failed % [_who(sim, entry["person_id"], players, rich), _who(sim, entry["other_id"], players, rich)]
		"moved_in":
			return "%s moved in at %s." % [_who(sim, entry["person_id"], players, rich), sim.area.buildings[entry["place_id"]]["label"]]
		"asked_family":
			var favor: String = {"groceries": "to get the groceries", "come_home": "to come home", "go_out": "to go out for some air"}.get(entry["request"], "for something")
			return "%s asked %s %s." % [_who(sim, entry["person_id"], players, rich), _who(sim, entry["other_id"], players, rich), favor]
	return str(entry["type"])


## Which small picture the feed shows beside an event.
static func event_icon(entry: Dictionary) -> String:
	match entry["type"]:
		"conversation":
			return "meet" if entry["first_meeting"] else "talk"
		"birthday":
			return "cake"
		"payday":
			return "coin"
		"rent_paid":
			return "rent"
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
		"invitation", "guest_arrived", "visit_hosted":
			return "guest"
		"invitation_declined":
			return "away"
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


## The week paper's headline: the biggest thing in the week's summary, in a
## few words. Every case reads only the summary and the goals (and, from the
## second week, last week's summary); when nothing stands out it says so.
## Each case has a few wordings, picked by the week's first day, so the paper
## does not repeat itself week after week but a week always reads the same.
static func week_headline(sim: RefCounted, summary: Dictionary, goals: Array, last_summary: Dictionary = {}) -> String:
	var week: int = int(summary["first_day"])
	for birthday: Dictionary in summary["birthdays"]:
		return _pick(HEADLINES_BIRTHDAY, week) % given_name(sim, birthday["person_id"])
	var met_now: Dictionary = {}
	for pair: Array in summary["first_meetings"]:
		met_now[pair[0] + "|" + pair[1]] = true
	var best: Dictionary = {}
	var best_warmth: int = 0
	for pair: Dictionary in summary["neighbors"]:
		var warmth: int = mini(pair["member_change"], pair["other_change"])
		if warmth > best_warmth:
			best_warmth = warmth
			best = pair
	if summary["rent_short_cents"] > 0:
		return _pick(HEADLINES_RENT_SHORT, week)
	if not best.is_empty() and best_warmth >= HEADLINE_WARMTH:
		var names: String = "%s and %s" % [given_name(sim, best["member_id"]), given_name(sim, best["other_id"])]
		if met_now.has(best["member_id"] + "|" + best["other_id"]):
			return _pick(HEADLINES_HIT_IT_OFF, week) % names
		return _pick(HEADLINES_CLOSER, week) % names
	if summary["thin_meal_days"] > 0:
		return _pick(HEADLINES_LEAN, week)
	if (summary["first_meetings"] as Array).size() >= HEADLINE_MEETINGS:
		return _pick(HEADLINES_MEETINGS, week) % (summary["first_meetings"] as Array).size()
	var done: int = goals_done(goals)
	if not goals.is_empty() and done == goals.size():
		return _pick(HEADLINES_ALL_DONE, week)
	if not last_summary.is_empty():
		var talks: int = summary["conversations"]
		var talks_before: int = last_summary["conversations"]
		if talks >= talks_before + HEADLINE_TALK_SWING:
			return _pick(HEADLINES_BUSIER, week)
		if talks + HEADLINE_TALK_SWING <= talks_before:
			return _pick(HEADLINES_QUIETER, week)
	return _pick(HEADLINES_QUIET, week)


static func _pick(wordings: Array[String], week_first_day: int) -> String:
	return wordings[posmod(("week %d" % week_first_day).hash(), wordings.size())]


static func goals_done(goals: Array) -> int:
	var done: int = 0
	for goal: Dictionary in goals:
		if goal["status"] == "done":
			done += 1
	return done


## A line or two comparing a week with the one before, for the paper from the
## second week on. Both summaries come from sim/reports/week_summary.gd and
## both goal lists from sim/reports/week_goals.gd; so_far is true while the
## week is still being played (its numbers are then set beside the whole of
## last week, and money, which comes in on Friday, is left out).
static func week_comparison(summary: Dictionary, goals: Array, last_summary: Dictionary, last_goals: Array, so_far: bool) -> Array[String]:
	var talks: int = summary["conversations"]
	var before: int = last_summary["conversations"]
	var talk_line: String = ""
	if so_far:
		talk_line = "So far: %d %s with the neighbors (%d in all last week)" % [talks, "talk" if talks == 1 else "talks", before]
	elif talks > before:
		talk_line = "More talks with the neighbors: %d, against %d" % [talks, before]
	elif talks < before:
		talk_line = "Fewer talks with the neighbors: %d, against %d" % [talks, before]
	else:
		talk_line = "As many talks with the neighbors as last week: %d" % talks
	var lines: Array[String] = []
	lines.append("%s; %d of %d things to try done (%d of %d last week)." % [
		talk_line, goals_done(goals), goals.size(), goals_done(last_goals), last_goals.size(),
	])
	var net: int = summary["net_cents"]
	var net_before: int = last_summary["net_cents"]
	var then: String = "%s %s" % ["up" if net_before >= 0 else "down", money(absi(net_before))]
	if so_far:
		lines.append("Last week ended %s." % then)
	elif net == net_before:
		lines.append("Money came out as it did last week: %s." % then)
	else:
		lines.append("Money did %s: %s %s, after %s." % ["better" if net > net_before else "worse", "up" if net >= 0 else "down", money(absi(net)), then])
	return lines


## Headline wordings, one list per case (see week_headline).
const HEADLINES_BIRTHDAY: Array[String] = ["Happy birthday, %s!", "Many happy returns, %s", "A birthday for %s"]
const HEADLINES_RENT_SHORT: Array[String] = ["Rent comes up short", "Short at rent time", "The rent falls short"]
const HEADLINES_HIT_IT_OFF: Array[String] = ["%s hit it off", "A fast friendship: %s", "%s get on at once"]
const HEADLINES_CLOSER: Array[String] = ["%s grow closer", "%s warm to each other", "Closer neighbors: %s"]
const HEADLINES_LEAN: Array[String] = ["A lean week in the pantry", "Thin meals this week", "The pantry runs low"]
const HEADLINES_MEETINGS: Array[String] = ["%d new acquaintances", "%d new faces to know", "Meeting the street: %d new"]
const HEADLINES_ALL_DONE: Array[String] = ["Everything tried, everything done", "Every one of them done", "A clean sweep of things to try"]
const HEADLINES_BUSIER: Array[String] = ["A busier week than the last", "More to talk about this week", "The street livens up"]
const HEADLINES_QUIETER: Array[String] = ["A quieter week than the last", "Fewer visits this week", "The street settles down"]
const HEADLINES_QUIET: Array[String] = ["A quiet week", "A calm week on the street", "Nothing much to report"]
## How many more (or fewer) talks than last week make a busier (quieter) week.
const HEADLINE_TALK_SWING: int = 3


## Which week of the game a day falls in: the week (Monday to Sunday) the
## game started in is week 1.
static func week_number(start_day: int, day_index: int) -> int:
	@warning_ignore("integer_division")
	return (WeekSummary.week_start(day_index) - WeekSummary.week_start(start_day)) / 7 + 1


## How much both sides must have warmed to each other for a pair to make
## the headline, and how many first meetings make news on their own.
const HEADLINE_WARMTH: int = 10
const HEADLINE_MEETINGS: int = 3


## A household's week as text for the summary sheet. The summary itself is
## made by sim/reports/week_summary.gd from the event log; goals, if given,
## come from sim/reports/week_goals.gd.
static func week_summary(sim: RefCounted, summary: Dictionary, goals: Array = []) -> String:
	var lines: Array[String] = []
	lines.append("%s %s to %s %s" % [
		SimDate.weekday_name(summary["first_day"]), SimDate.to_iso(summary["first_day"]),
		SimDate.weekday_name(summary["last_day"]), SimDate.to_iso(summary["last_day"]),
	])
	if not goals.is_empty():
		lines.append("")
		lines.append_array(_goals_tried(goals))
	lines.append("")
	lines.append("[b]Money[/b]")
	lines.append("  Wages paid: %s" % money(summary["wages_cents"]))
	if summary["other_income_cents"] > 0:
		lines.append("  Other income: %s" % money(summary["other_income_cents"]))
	var owed: String = "" if summary["rent_short_cents"] == 0 else "  (still owed: %s)" % money(summary["rent_short_cents"])
	lines.append("  Rent paid: %s%s" % [money(summary["rent_paid_cents"]), owed])
	lines.append("  Groceries: %s for %d meals in %d %s" % [
		money(summary["groceries_cents"]), summary["meals_bought"], summary["shopping_trips"],
		"trip" if summary["shopping_trips"] == 1 else "trips",
	])
	var net: int = summary["net_cents"]
	lines.append("  Over the week: %s%s" % ["up " if net >= 0 else "down ", money(absi(net))])
	if summary["days_missed"] > 0:
		lines.append("  Days of work missed: %d (%s in wages lost)" % [summary["days_missed"], money(summary["wages_lost_cents"])])
	if summary["thin_meal_days"] > 0:
		lines.append("  Days with nothing in the pantry: %d" % summary["thin_meal_days"])
	if summary["times_short"] > 0:
		lines.append("  Times short of money: %d" % summary["times_short"])
	lines.append("")
	lines.append("[b]Neighbors[/b]")
	lines.append("  Talks with people outside the household: %d (%d minutes)" % [summary["conversations"], summary["minutes_talking"]])
	lines.append("  First meetings: %d" % (summary["first_meetings"] as Array).size())
	lines.append("  Where regard changed most:")
	var shown: int = 0
	var ranked: Array = (summary["neighbors"] as Array).duplicate()
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var size_a: int = absi(a["member_change"]) + absi(a["other_change"])
		var size_b: int = absi(b["member_change"]) + absi(b["other_change"])
		return size_a > size_b if size_a != size_b else (a["member_id"] + a["other_id"]) < (b["member_id"] + b["other_id"]))
	for pair: Dictionary in ranked:
		if shown == 5:
			break
		shown += 1
		lines.append("    %s and %s, %d %s: %s %+d, %s %+d" % [
			given_name(sim, pair["member_id"]), given_name(sim, pair["other_id"]), pair["talks"],
			"talk" if pair["talks"] == 1 else "talks",
			given_name(sim, pair["member_id"]), pair["member_change"], given_name(sim, pair["other_id"]), pair["other_change"],
		])
	if not (summary["birthdays"] as Array).is_empty():
		lines.append("")
		lines.append("[b]Birthdays[/b]")
		for birthday: Dictionary in summary["birthdays"]:
			lines.append("  %s turned %d." % [given_name(sim, birthday["person_id"]), birthday["age"]])
	return "\n".join(lines)


## The week's things to try, grouped by how they went, in a few lines so the
## sheet stays short.
static func _goals_tried(goals: Array) -> Array[String]:
	var groups: Dictionary = {}
	var done: int = 0
	for goal: Dictionary in goals:
		if goal["status"] == "done":
			done += 1
		if not groups.has(goal["status"]):
			groups[goal["status"]] = []
		(groups[goal["status"]] as Array).append(goal["title"])
	var lines: Array[String] = ["[b]Things you tried[/b]: %d of %d done" % [done, goals.size()]]
	for entry: Array in GOAL_GROUPS:
		if groups.has(entry[0]):
			lines.append("  [color=%s]%s:[/color] %s" % [entry[2], entry[1], ", ".join(PackedStringArray(groups[entry[0]]))])
	return lines


const GOAL_GROUPS: Array = [
	["done", "Done", "#ffd166"], ["on_track", "On track", "#9fd3c7"],
	["open", "Not yet", "#e8dcc0"], ["missed", "Missed", "#f4a38f"],
]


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


## "Tuesday 4 April 1950, 6:00 pm": a moment in the game, for the saved game.
static func moment(day_index: int, minute_of_day: int) -> String:
	return "%s, %s" % [long_date(day_index), twelve_hour(minute_of_day)]


## A person's page as plain text, for when the drawn page is not shown. All
## of it is invented scenario content (residents are fictional).
static func person_info(sim: RefCounted, person_id: String) -> String:
	var person: Dictionary = sim.state.people[person_id]
	var household: Dictionary = sim.state.households[person["household_id"]]
	var age: int = SimDate.age_on(person["birth_day"], sim.clock.day_index)
	var traits: String = ", ".join(PackedStringArray(person["traits"])) if not (person["traits"] as Array).is_empty() else "no marked traits"
	return "\n".join([
		"[b]%s %s[/b], age %d. An invented person." % [person["given_name"], person["family_name"], age],
		"The %s. %s%s." % [household["name"], traits.left(1).to_upper(), traits.substr(1)],
		"%s; %s." % [mood(person)["word"], activity(sim, person).to_lower()],
	])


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
	words["tooltip"] = "The street, the lots and the outsides of the buildings of %s are from %s. Everyone who lives here, the households, the interiors, the opening hours and everything that happens are invented for the game. Right-click a building to see what the record says and how sure it is." % [short_name, from_full]
	words["note"] = "A real street, drawn from %s. The people are invented." % from
	words["help_badge"] = "Real street (%s); invented people" % from
	words["help_heading"] = "A real street, invented people"
	words["help_text"] = "%s, its lots and the outsides of its buildings come from %s. Everyone on it, the households, the insides of the houses and the opening hours are invented. Right-click a building to see what the record says and how sure it is." % [street, from_full]
	words["welcome"] = "%s, its lots and the outsides of its buildings are drawn from %s. Everyone who lives here, the households and the insides of the houses are invented for the game." % [street, from]
	words["paper_line"] = "The game's own paper; everyone in it is invented"
	words["building_stamp"] = ["OUTSIDE FROM %s" % from.trim_prefix("the ").to_upper(), "people and interiors invented"]
	return words
