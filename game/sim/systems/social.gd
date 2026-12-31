extends RefCounted
## Conversations and what they do to relationships.
##
## Two people can fall into conversation when they are near each other
## outdoors, or when one stands at the front of a house and the other is
## awake inside it. A conversation holds both for a while; when it ends,
## each one's regard for the other shifts and the event is logged.
##
## Children playing side by side ("play_together", D-061) are settled the
## same way: company for both while it lasts, and a "conversation" event
## marked play: true when it ends, which changes regard as a talk does.
##
## The main character chooses how to talk (P-050): a friendly chat, asking
## about the other person, or a joke. How it goes depends on the other's
## traits. Neighbors do not begin talks with them: they say hello or knock,
## and the player chooses whether to stop (P-064). While time is passed over
## the main character does fall into talk, but friendships wait: such talks
## bring nobody past a nodding acquaintance and spoil nothing.
## Anyone very hungry ends a talk and does not start one (P-051).

const Records := preload("res://sim/state/records.gd")
const Area := preload("res://sim/world/area.gd")
const History := preload("res://sim/systems/history.gd")
const Friends := preload("res://sim/systems/friends.gd")
const Confidences := preload("res://sim/systems/confidences.gd")

const TALKABLE_OUTDOORS: Array[String] = ["sit_out", "visit", "go_to", "call_on", "play", "walk_to", "wait", "gather", "potter"]
## What people may be doing inside an institution when they fall into talk.
const TALKABLE_INDOORS: Array[String] = ["be_inside", "work", "shop", "wait"]
## Actions that hold two people together and are settled as a conversation.
const TOGETHER: Array[String] = ["talk", "play_together"]
## Actions taken up again after a conversation that interrupted them.
const RESUMED_AFTER_TALK: Array[String] = ["be_inside", "work", "shop", "go_to", "gather", "attend", "potter"]
## What someone who broke off a talk to eat still goes back to first.
const RESUMED_WHEN_HUNGRY: Array[String] = ["work", "shop"]
## A guest in someone else's home does not answer their door.
const NOT_AT_THE_DOOR: Array[String] = ["sleep", "talk", "be_guest"]


static func step(sim: RefCounted) -> void:
	_finish_conversations(sim)
	_end_for_hunger(sim)
	_door_calls(sim)
	_street_meetings(sim)
	_indoor_meetings(sim)


static func _finish_conversations(sim: RefCounted) -> void:
	var now: int = sim.clock.abs_minute()
	for person_id: String in sim.state.sorted_person_ids():
		var person: Dictionary = sim.state.people[person_id]
		var action: Dictionary = person["action"]
		if action.is_empty() or not TOGETHER.has(action["kind"]) or now < action["ends_at"]:
			continue
		var other_id: String = action["other_id"]
		if person_id > other_id:
			continue  # the pair is settled once, from the lower ID
		var other: Dictionary = sim.state.people[other_id]
		_settle(sim, person, other, action["minutes"], action["kind"] == "play_together", _approach(person, other))
		for talker: Dictionary in [person, other]:
			var resume: Dictionary = talker["action"]["resume"]
			if not resume.is_empty() and resume["until"] < 0:
				resume["ends_at"] += action["minutes"]  # the talk did not count toward it
			talker["action"] = resume


static func too_hungry(sim: RefCounted, person: Dictionary) -> bool:
	return int(person["needs"]["hunger"]) < int(sim.tuning["hunger_ends_talk"])


## Nobody starves in conversation (P-051).
static func _end_for_hunger(sim: RefCounted) -> void:
	for person_id: String in sim.state.sorted_person_ids():
		var person: Dictionary = sim.state.people[person_id]
		if person["action"].get("kind", "") != "talk" or not too_hungry(sim, person):
			continue
		end_talk_early(sim, person)
		if not RESUMED_WHEN_HUNGRY.has(person["action"].get("kind", "")):
			person["action"] = {}


## Ends a talk now, settled for the minutes it had; one that has only just
## begun leaves no trace. Both take up what the talk interrupted.
static func end_talk_early(sim: RefCounted, person: Dictionary) -> void:
	var action: Dictionary = person["action"]
	var other: Dictionary = sim.state.people[action["other_id"]]
	var talked: int = maxi(sim.clock.abs_minute() - (int(action["ends_at"]) - int(action["minutes"])), 0)
	if talked > 0:
		_settle(sim, person, other, talked, false, _approach(person, other))
	for talker: Dictionary in [person, other]:
		var resume: Dictionary = talker["action"]["resume"]
		if not resume.is_empty() and resume["until"] < 0:
			resume["ends_at"] += talked
		talker["action"] = resume


## The way the main character chose to talk, whichever of the two they are.
static func _approach(person: Dictionary, other: Dictionary) -> String:
	return person["action"]["approach"] + other["action"]["approach"]


static func _settle(sim: RefCounted, person: Dictionary, other: Dictionary, minutes: int, play: bool = false, approach: String = "", invited: bool = false) -> void:
	var generator: RandomNumberGenerator = sim.rng.stream("social")
	var record: Dictionary = sim.state.relationship(person["id"], other["id"])
	var first: Dictionary = person if record["a"] == person["id"] else other
	var second: Dictionary = other if record["a"] == person["id"] else person
	var a_change: int = _change(sim, generator, first, second, record["kin"])
	var b_change: int = _change(sim, generator, second, first, record["kin"])
	var main_id: String = sim.state.main_character_id
	var outcome: String = ""
	if main_id == first["id"] or main_id == second["id"]:
		var them: Dictionary = second if main_id == first["id"] else first
		var change: int = b_change if main_id == first["id"] else a_change
		if approach != "":
			# Both come away feeling as the talk went (P-050).
			change += approach_bonus(sim, approach, them)
			if record["kin"]:
				change = maxi(change, -1)
			change = _shortened(sim, change, minutes)
			a_change = change
			b_change = change
		outcome = "well" if change >= int(sim.tuning["talk_went_well"]) else ("fine" if change > 0 else "flat")
	elif minutes < int(sim.tuning["talk_min_minutes"]) and not play:
		a_change = _shortened(sim, a_change, minutes)
		b_change = _shortened(sim, b_change, minutes)
	if outcome != "" and sim.state.living_on and not invited and not record["kin"]:
		a_change = _while_away(sim, record["a_to_b"], a_change)
		b_change = _while_away(sim, record["b_to_a"], b_change)
	record["a_to_b"] = clampi(record["a_to_b"] + a_change, -100, 100)
	record["b_to_a"] = clampi(record["b_to_a"] + b_change, -100, 100)
	record["familiarity"] += 1
	record["last_talk_end"] = sim.clock.abs_minute()
	var event_id: int = sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "conversation", 1, {
		"a": record["a"], "b": record["b"], "minutes": minutes,
		"a_change": a_change, "b_change": b_change,
		"first_meeting": record["familiarity"] == 1 and not record["kin"],
		# True when the two were children playing side by side (D-061).
		"play": play,
		# How the main character talked, and how it went for the other person:
		# well, fine or flat (P-050). "" when they were not in it.
		"approach": approach, "outcome": outcome,
		# Set when the two talked inside an institution; "" otherwise.
		"place_id": person["place_id"] if (
			person["at"] == Records.AT_INSIDE and other["at"] == Records.AT_INSIDE
			and person["place_id"] == other["place_id"] and sim.area.is_institution(person["place_id"])
		) else "",
	})
	record["history"].append(event_id)
	# What the other cares about, spoken of or learned (confidences.gd).
	if outcome != "" and minutes >= int(sim.tuning["talk_min_minutes"]) and not play and not record["kin"] and not sim.state.living_on:
		var other_one: Dictionary = second if main_id == first["id"] else first
		var entry: Dictionary = sim.state.event_log[-1]
		Confidences.after_talk(sim, other_one, entry, mini(record["a_to_b"], record["b_to_a"]))
		if sim.state.event_log[-1]["type"] != "conversation":
			return  # something has turned out well: that is the news
	# A friend's news of other people (friends.gd).
	if outcome != "" and not play and minutes > 0 and not sim.state.living_on:
		var told: int = Friends.news_from(sim, second if main_id == first["id"] else first)
		if told > 0:
			sim.state.event_log[-1]["told"] = told
	# What was in the news, if they spoke of it (history.gd).
	var topic: String = "" if play or minutes < 1 or sim.state.event_log[-1].has("told") else History.topic(sim, person, other)
	if topic != "":
		sim.state.event_log[-1]["topic"] = topic


## What a talk nobody chose changes while time is passed over: a little
## goodwill toward someone hardly known, and nothing else (P-064).
static func _while_away(sim: RefCounted, regard: int, change: int) -> int:
	return clampi(change, 0, maxi(int(sim.tuning["away_regard_cap"]) - regard, 0))


## What a way of talking adds with this person: something for each of their
## traits, or the plain amount for someone with none.
static func approach_bonus(sim: RefCounted, approach: String, them: Dictionary) -> int:
	if Confidences.is_item(approach):
		return Confidences.bonus(sim, them["id"], approach)
	if (them["traits"] as Array).is_empty():
		return int(sim.tuning["approach_%s_plain" % approach])
	var bonus: int = 0
	for trait_name: String in them["traits"]:
		bonus += int(sim.tuning["approach_%s_%s" % [approach, trait_name]])
	return bonus


## A talk broken off early counts for less, minute by minute.
static func _shortened(sim: RefCounted, change: int, minutes: int) -> int:
	var full: int = int(sim.tuning["talk_min_minutes"])
	@warning_ignore("integer_division")
	return change if minutes >= full else change * minutes / full


## How much one person's regard for the other shifts after a conversation.
static func _change(sim: RefCounted, generator: RandomNumberGenerator, from: Dictionary, about: Dictionary, kin: bool) -> int:
	var tuning: Dictionary = sim.tuning
	var change: int = generator.randi_range(int(tuning["talk_change_min"]), int(tuning["talk_change_max"]))
	if (about["traits"] as Array).has("warm"):
		change += int(tuning["trait_warm_bonus"])
	if (about["traits"] as Array).has("prickly"):
		change -= int(tuning["trait_prickly_penalty"])
	if (from["traits"] as Array).has("prickly"):
		change -= 1
	if kin:
		change = maxi(change, -1)  # family quarrels pass quickly
	return change


## The main character begins to talk with someone, in the way chosen. What
## the other was on the way to do is taken up again afterwards.
static func begin_call(sim: RefCounted, person: Dictionary, other: Dictionary, approach: String) -> void:
	var interrupted: Dictionary = other["action"]
	person["action"] = {}
	_begin(sim, person, other)
	person["action"]["approach"] = approach
	if not interrupted.is_empty() and not interrupted["started"] and interrupted["kind"] != "call_on":
		other["action"]["resume"] = interrupted


static func _begin(sim: RefCounted, person: Dictionary, other: Dictionary) -> void:
	var generator: RandomNumberGenerator = sim.rng.stream("social")
	var minutes: int = generator.randi_range(int(sim.tuning["talk_min_minutes"]), int(sim.tuning["talk_max_minutes"]))
	var ends_at: int = sim.clock.abs_minute() + minutes
	for pair: Array in [[person, other], [other, person]]:
		var talk: Dictionary = Records.new_action("talk", "social", pair[0]["at"], pair[0]["place_id"])
		talk["routed"] = true
		talk["started"] = true
		talk["minutes"] = minutes
		talk["ends_at"] = ends_at
		talk["other_id"] = pair[1]["id"]
		var interrupted: Dictionary = pair[0]["action"]
		if not interrupted.is_empty() and interrupted["started"] and (
				RESUMED_AFTER_TALK.has(interrupted["kind"]) or pair[0]["id"] == sim.state.main_character_id):
			talk["resume"] = interrupted
		pair[0]["action"] = talk


## The end of an hour's visit to the player's home (D-063): guest and host
## are settled as after a long talk, logged as a conversation.
static func settle_visit(sim: RefCounted, guest: Dictionary, host: Dictionary, minutes: int) -> void:
	_settle(sim, guest, host, minutes, false, "", true)


## A child who came to play arrives at another child's front (D-061): if the
## other is still playing there on their own, the two play side by side
## until the newcomer's playtime is up. Returns whether they did.
static func begin_play_together(sim: RefCounted, joiner: Dictionary, host: Dictionary) -> bool:
	var hosting: Dictionary = host["action"]
	var host_home: String = sim.state.households[host["household_id"]]["home_id"]
	if hosting.is_empty() or hosting["kind"] != "play" or not hosting["started"] or hosting["place_id"] != host_home \
			or host["at"] != Records.AT_OUTSIDE:
		return false
	var minutes: int = joiner["action"]["minutes"]
	var ends_at: int = sim.clock.abs_minute() + minutes
	for pair: Array in [[joiner, host], [host, joiner]]:
		var play: Dictionary = Records.new_action("play_together", "social", Records.AT_OUTSIDE, host_home)
		play["routed"] = true
		play["started"] = true
		play["minutes"] = minutes
		play["ends_at"] = ends_at
		play["other_id"] = pair[1]["id"]
		play["tx"] = pair[0]["x"]
		play["ty"] = pair[0]["y"]
		pair[0]["action"] = play
	return true


## Ends two children's playing together early (the timetable or an order
## calls one of them away): settled for the minutes they had.
static func end_play_together(sim: RefCounted, person: Dictionary) -> void:
	var action: Dictionary = person["action"]
	var other: Dictionary = sim.state.people[action["other_id"]]
	var played: int = maxi(sim.clock.abs_minute() - (action["ends_at"] - action["minutes"]), 0)
	_settle(sim, person, other, played, true)
	person["action"] = {}
	if not other["action"].is_empty() and other["action"]["kind"] == "play_together" and other["action"]["other_id"] == person["id"]:
		other["action"] = {}


static func _can_talk(sim: RefCounted, person: Dictionary, other: Dictionary, ordered: bool) -> bool:
	if too_hungry(sim, person) or too_hungry(sim, other):
		return false
	var key: String = Records.relationship_key(person["id"], other["id"])
	if not sim.state.relationships.has(key):
		return true
	var record: Dictionary = sim.state.relationships[key]
	if ordered:
		return true
	if sim.clock.abs_minute() - record["last_talk_end"] < int(sim.tuning["talk_cooldown_minutes"]):
		return false
	# People who have come to dislike each other stop seeking each other out.
	return mini(record["a_to_b"], record["b_to_a"]) > int(sim.tuning["avoid_below_regard"])


## True while the main character is on the way to do what the player asked, or
## to talk with someone: nobody else holds them up.
static func _set_on_something(sim: RefCounted, person: Dictionary) -> bool:
	var action: Dictionary = person["action"]
	return person["id"] == sim.state.main_character_id and not action.is_empty() \
			and (action["kind"] == "call_on" or (action["source"] == "player" and not action["started"]))


## A neighbor who would fall into talk with the main character says hello
## instead, or knocks (P-064). Returns whether this is such a pair; the
## greeting itself is logged once in a while, not every minute.
static func _greets(sim: RefCounted, person: Dictionary, other: Dictionary, at_door: bool = false) -> bool:
	var me: String = sim.state.main_character_id
	if me == "" or sim.state.living_on or (person["id"] != me and other["id"] != me):
		return false
	var them: String = other["id"] if person["id"] == me else person["id"]
	var now: int = sim.clock.abs_minute()
	if now - int(sim.state.greetings.get(them, -1000000)) >= int(sim.tuning["talk_cooldown_minutes"]):
		sim.state.greetings[them] = now
		sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "greeted", 1, {
			"person_id": them, "other_id": me, "how": "knock" if at_door else "hello",
		})
	return true


## Someone standing at the front of a house talks with a person awake inside.
static func _door_calls(sim: RefCounted) -> void:
	for person_id: String in sim.state.sorted_person_ids():
		var person: Dictionary = sim.state.people[person_id]
		var action: Dictionary = person["action"]
		if action.is_empty() or not action["started"] or action["place_id"] == "":
			continue
		if action["kind"] != "visit" and action["kind"] != "call_on":
			continue
		if person_id == sim.state.main_character_id and action["kind"] == "call_on":
			continue  # main_character.gd sees to their calls
		if Friends.waits_for_you(sim, person_id):
			continue
		var ordered: bool = action["kind"] == "call_on"
		for other_id: String in sim.state.sorted_person_ids():
			if other_id == person_id or (ordered and other_id != action["other_id"]):
				continue
			var other: Dictionary = sim.state.people[other_id]
			if other["at"] != Records.AT_INSIDE or other["place_id"] != action["place_id"]:
				continue
			if not other["action"].is_empty() and other["action"]["started"] and NOT_AT_THE_DOOR.has(other["action"]["kind"]):
				continue
			if _set_on_something(sim, other):
				continue
			if other["household_id"] == person["household_id"] or not _can_talk(sim, person, other, ordered):
				continue
			if sim.world["schedules"][other["schedule_id"]].get("housebound", false):
				continue  # small children do not answer the door
			if _greets(sim, person, other, true):
				continue
			_begin(sim, person, other)
			break


## People near each other outdoors may strike up a conversation.
static func _street_meetings(sim: RefCounted) -> void:
	var available: Array = []
	for person_id: String in sim.state.sorted_person_ids():
		var person: Dictionary = sim.state.people[person_id]
		var action: Dictionary = person["action"]
		if person["at"] != Records.AT_OUTSIDE or action.is_empty() or _set_on_something(sim, person) or Friends.waits_for_you(sim, person_id):
			continue
		if action["started"] and TALKABLE_OUTDOORS.has(action["kind"]):
			available.append(person)
		elif not action["started"] and (action["source"] == "need" or action["source"] == "idle"):
			available.append(person)  # walking somewhere with time to spare
	if available.size() < 2:
		return
	var generator: RandomNumberGenerator = sim.rng.stream("social")
	var reach: int = int(sim.tuning["talk_reach_inches"])
	var chance: int = int(sim.tuning["street_talk_chance_percent"])
	var busy: Dictionary = {}
	for i: int in available.size():
		var person: Dictionary = available[i]
		if busy.has(person["id"]):
			continue
		for j: int in range(i + 1, available.size()):
			var other: Dictionary = available[j]
			if busy.has(other["id"]) or other["household_id"] == person["household_id"]:
				continue
			if Area.distance_between([person["x"], person["y"]], [other["x"], other["y"]]) > reach:
				continue
			var ordered: bool = (
				(person["action"]["kind"] == "call_on" and person["action"]["other_id"] == other["id"])
				or (other["action"]["kind"] == "call_on" and other["action"]["other_id"] == person["id"])
			)
			if not _can_talk(sim, person, other, ordered):
				continue
			if not ordered and generator.randi_range(1, 100) > street_talk_chance(sim, chance, person["id"], other["id"]):
				continue
			if not ordered and _greets(sim, person, other):
				continue
			_begin(sim, person, other)
			busy[person["id"]] = true
			busy[other["id"]] = true
			break


## The chance per minute, in percent, that two people in reach outdoors start
## talking (D-060): one point more per step of mutual regard, up to a limit,
## and halved (by default) when they think poorly of each other.
static func street_talk_chance(sim: RefCounted, base: int, person_a: String, person_b: String) -> int:
	var mutual: int = sim.state.mutual_regard(person_a, person_b)
	if mutual < 0:
		@warning_ignore("integer_division")
		return base * int(sim.tuning["street_talk_dislike_percent"]) / 100
	@warning_ignore("integer_division")
	return base + mini(mutual / int(sim.tuning["street_talk_regard_step"]), int(sim.tuning["street_talk_regard_bonus_max"]))


## People inside the same institution (staff and visitors) may talk.
static func _indoor_meetings(sim: RefCounted) -> void:
	var by_building: Dictionary = {}
	for person_id: String in sim.state.sorted_person_ids():
		var person: Dictionary = sim.state.people[person_id]
		var action: Dictionary = person["action"]
		if person["at"] != Records.AT_INSIDE or action.is_empty() or not action["started"]:
			continue
		if not sim.area.is_institution(person["place_id"]) or not TALKABLE_INDOORS.has(action["kind"]):
			continue
		# No new conversations so close to closing time that they would run past it.
		if not sim.area.is_open(person["place_id"], sim.clock.weekday(), sim.clock.minute_of_day + int(sim.tuning["talk_max_minutes"])):
			continue
		if not by_building.has(person["place_id"]):
			by_building[person["place_id"]] = []
		by_building[person["place_id"]].append(person)
	var generator: RandomNumberGenerator = sim.rng.stream("social")
	var chance: int = int(sim.tuning["indoor_talk_chance_percent"])
	var buildings: Array = by_building.keys()
	buildings.sort()
	for building_id: String in buildings:
		var present: Array = by_building[building_id]
		var busy: Dictionary = {}
		for i: int in present.size():
			if busy.has(present[i]["id"]):
				continue
			for j: int in range(i + 1, present.size()):
				var person: Dictionary = present[i]
				var other: Dictionary = present[j]
				if busy.has(other["id"]) or other["household_id"] == person["household_id"]:
					continue
				if not _can_talk(sim, person, other, false) or generator.randi_range(1, 100) > chance:
					continue
				if _greets(sim, person, other):
					continue
				_begin(sim, person, other)
				busy[person["id"]] = true
				busy[other["id"]] = true
				break
