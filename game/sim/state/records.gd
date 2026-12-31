extends RefCounted
## The shape of every mutable simulation record, in one place (D-023).
##
## Records are plain dictionaries created only by the functions below, so
## each field is declared exactly once.
##
## RULE: simulation state contains no floating-point numbers. Every number
## is a whole number: money in cents, positions in inches, needs in units of
## 0..NEED_MAX, time in minutes. This is what lets a save be restored exactly
## (a JSON reader returns every number as a decimal; restoring converts them
## all back to whole numbers, which is only safe if none were fractional).

const NEED_MAX: int = 100000
const NEED_NAMES: Array[String] = ["hunger", "rest", "company", "fun"]

## Where a person is.
const AT_INSIDE: String = "inside"    # inside the building of place_id
const AT_OUTSIDE: String = "outside"  # outdoors at x, y
const AT_OFFMAP: String = "offmap"    # left the playable area


static func new_person(id: String, given_name: String, family_name: String, birth_day: int, household_id: String) -> Dictionary:
	return {
		"id": id,
		"given_name": given_name,
		"family_name": family_name,
		"birth_day": birth_day,      # day index; age is always computed from it
		"household_id": household_id,
		"schedule_id": "",
		"workplace_id": "",          # building worked in, if the job is on the map; "" if away
		"daily_wage_cents": 0,       # earned for each day actually worked
		"worked_minutes_today": 0,   # minutes at work so far today
		"traits": [],
		"sex": "",                   # female or male; drawing and pronouns only, no rule reads it (P-048)
		"look": {},                  # whole-number choices {skin, hair, hair_color, clothes}; the view draws them
		"role": "",                  # how a member of the player's family is related to the main character
		"job_id": "",                # occupation from data/fiction/jobs.json, for the player's family
		"needs": {"hunger": NEED_MAX, "rest": NEED_MAX, "company": NEED_MAX, "fun": NEED_MAX},
		"at": AT_INSIDE,
		"place_id": "",              # building when inside; "" otherwise
		"spot": "",                  # room within that building's interior, if it has one
		"x": 0,                      # inches; meaningful when outside
		"y": 0,
		"last_set_meal_day": -1,     # day index of the last fixed household meal attended
		"action": {},                # current action, or {} when deciding
		"orders": [],                # player commands waiting to be carried out
	}


## Adds the fields a person saved by an earlier version lacks.
static func complete_person(person: Dictionary) -> void:
	person.merge({"sex": "", "look": {}, "role": "", "job_id": ""})
	var action: Dictionary = person["action"]
	if not action.is_empty():
		action.merge(new_action("", "", "", ""))
		if not (action["resume"] as Dictionary).is_empty():
			action["resume"].merge(new_action("", "", "", ""))


static func new_household(id: String, household_name: String, home_id: String) -> Dictionary:
	return {
		"id": id,
		"name": household_name,
		"home_id": home_id,          # building ID in the area data
		"member_ids": [],
		"funds_cents": 0,            # money in hand; never below zero
		"weekly_rent_cents": 0,      # due each Monday
		"rent_owed_cents": 0,        # unpaid rent carried forward
		"other_weekly_income_cents": 0,  # income not from work, paid each Friday
		"wages_due_cents": 0,        # earned by days worked, paid on Friday
		"pantry_meals": 0,           # meals in the house
		"last_empty_pantry_day": -1, # day index a meal was last eaten with nothing in the pantry
		"player_controlled": false,
	}


static func relationship_key(person_a: String, person_b: String) -> String:
	return person_a + "|" + person_b if person_a < person_b else person_b + "|" + person_a


## One record per pair. "a" is the ID that sorts first.
static func new_relationship(person_a: String, person_b: String) -> Dictionary:
	var first: String = person_a if person_a < person_b else person_b
	var second: String = person_b if person_a < person_b else person_a
	return {
		"a": first,
		"b": second,
		"a_to_b": 0,                 # how a regards b, -100..100
		"b_to_a": 0,
		"familiarity": 0,            # number of conversations
		"kin": false,
		"last_talk_end": -1000000,   # absolute minute
		"history": [],               # event IDs
	}


## An action: something a person is doing or on the way to do.
##   kind      sleep, eat, work, school, be_home, sit_out, visit, go_to,
##             call_on, talk, be_inside (inside an institution), pastime
##             (at home), play (children, outdoors), play_together
##             (two children playing side by side, D-061), bring_meals
##             (carrying meals to another household, D-062), be_guest
##             (an invited neighbor in the player's home, D-063); and for the
##             main character (P-049): walk_to (a point the player chose),
##             wait (staying put, indoors or out) and be_in (in a
##             neighbor's home, P-072); potter (busy with something out in
##             front of home) and attend (at an incident, P-074)
##   source    who chose it: schedule, need, idle, player, social, invite
##   where     AT_INSIDE, AT_OUTSIDE or AT_OFFMAP: where it is carried out
##   place_id  the building or exit it happens at
##   tx, ty    target point in inches when where is AT_OUTSIDE
##   path      remaining waypoints [[x, y], ...] while travelling
##   started   true once the person has arrived and begun
##   ends_at   absolute minute at which it finishes (set on arrival)
##   minutes   how long it lasts once started (0 if until is used)
##   until     fixed absolute end minute, or -1
static func new_action(kind: String, source: String, where: String, place_id: String) -> Dictionary:
	return {
		"kind": kind,
		"source": source,
		"where": where,
		"place_id": place_id,
		"tx": 0,
		"ty": 0,
		"path": [],
		"routed": false,
		"started": false,
		"ends_at": -1,
		"minutes": 0,
		"until": -1,
		"other_id": "",              # the other person: in a talk or play together; who is joined when sitting out or playing; the household meals are brought to
		"room_kind": "",             # kind of room it is done in, where the building has an interior
		"resume": {},                # for a conversation: the action it interrupted, to be taken up again
		"approach": "",              # how the main character talks: chat, ask or joke (P-050); "" otherwise
		"meals": 0,                  # meals being carried to a neighbor (bring_meals, D-062)
		"what": "",                  # which pastime (data/fiction/life/pastimes.json) or incident it is; "" otherwise
	}


## Every kind of action there is. An action of any other kind in a saved game
## is dropped as it loads (io/save_mender.gd).
const KINDS: Array[String] = ["sleep", "eat", "work", "school", "be_home", "sit_out", "visit", "go_to", "call_on", "talk", "be_inside", "pastime", "play",
		"play_together", "bring_meals", "be_guest", "walk_to", "wait", "shop", "gather", "together", "potter", "attend", "be_in"]


## What every log entry of a kind has besides its number, time and importance,
## for entries written before some of it was thought of.
const EVENT_FIELDS: Dictionary = {
	"conversation": {"a": "", "b": "", "minutes": 0, "a_change": 0, "b_change": 0, "first_meeting": false, "play": false, "approach": "", "outcome": "", "place_id": ""},
	"birthday": {"person_id": "", "age": 0},
	"payday": {"household_id": "", "wages_cents": 0, "other_cents": 0},
	"rent_paid": {"household_id": "", "paid_cents": 0, "short_cents": 0},
	"shopping": {"person_id": "", "household_id": "", "meals": 0, "wanted_meals": 0, "cost_cents": 0},
	"household_short_of_money": {"household_id": "", "reason": "rent"},
	"missed_work": {"person_id": "", "lost_cents": 0},
	"visit_hosted": {"person_id": "", "household_id": "", "guest_id": "", "host_ids": [], "minutes": 0},
	"friend_came": {"person_id": "", "other_id": "", "reason": "hello", "missed": 0},
	"greeted": {"person_id": "", "other_id": "", "how": "hello"},
	"fell_ill": {"person_id": "", "household_id": "", "days": 0, "resting": 1},
	"main_did": {"person_id": "", "what": "", "place_id": "", "with_ids": []},
	"chose": {"person_id": "", "household_id": "", "kind": "", "option": "", "other_id": "", "happening_id": "", "friend_id": "", "second_id": ""},
}


## The one pending invitation to the player's home (D-063); {} when none.
##   status   pending (before the hour), coming (accepted, on the way),
##            visiting (in the home until ends_at)
static func new_invitation(guest_id: String, inviter_id: String, household_id: String, at: int) -> Dictionary:
	return {
		"guest_id": guest_id,
		"inviter_id": inviter_id,      # the member who asked
		"household_id": household_id,  # the household whose home it is
		"at": at,                      # absolute minute the guest is expected
		"status": "pending",
		"ends_at": -1,                 # absolute minute the visit ends, once under way
	}
