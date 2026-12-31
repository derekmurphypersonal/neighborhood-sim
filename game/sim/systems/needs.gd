extends RefCounted
## Needs: hunger, rest, company and fun rise and fall each minute according
## to what a person is doing and where. Higher is better; 0 is desperate.
##
## Each need is met by particular actions in particular places:
##   hunger   eating, at home (in the kitchen where the home has rooms)
##   rest     sleeping, at home (in the bedroom)
##   company  talking with someone from another household, wherever they meet;
##            children playing side by side; a guest at home (D-063)
##   fun      a pastime at home (in the living room); playing outdoors, for
##            children; looking around an institution; a little from talking

const Life := preload("res://sim/systems/life.gd")
const History := preload("res://sim/systems/history.gd")
const Records := preload("res://sim/state/records.gd")
const HouseholdThings := preload("res://sim/systems/household_things.gd")
const Visits := preload("res://sim/systems/visits.gd")

## What each action restores per minute: [need, tuning value] pairs.
const RESTORES: Dictionary = {
	"sleep": [["rest", "rest_gain_asleep"]],
	"eat": [["hunger", "hunger_gain_eating"]],
	"talk": [["company", "company_gain_talking"], ["fun", "fun_gain_talking"]],
	"pastime": [["fun", "fun_gain_pastime"]],
	# Out on the street with everyone (street_events.gd).
	"gather": [["company", "company_gain_talking"], ["fun", "fun_gain_talking"]],
	# The family of an evening (family_life.gd).
	"together": [["company", "company_gain_talking"], ["fun", "fun_gain_pastime"]],
	"play": [["fun", "fun_gain_play"]],
	# Children playing side by side: fun, and company as in a conversation (D-061).
	"play_together": [["company", "company_gain_talking"], ["fun", "fun_gain_play"]],
	"be_inside": [["fun", "fun_gain_browsing"]],
	# Something to do outdoors, and something to see (P-074).
	"potter": [["fun", "fun_gain_pastime"]],
	"attend": [["company", "company_gain_talking"], ["fun", "fun_gain_pastime"]],
	# In a neighbor's home (P-072).
	"be_in": [["company", "company_gain_calling"], ["fun", "fun_gain_browsing"]],
	# An invited neighbor in the player's home: as in a conversation (D-063).
	"be_guest": [["company", "company_gain_talking"], ["fun", "fun_gain_talking"]],
}


static func step(sim: RefCounted, person: Dictionary) -> void:
	var needs: Dictionary = person["needs"]
	var action: Dictionary = person["action"]
	var doing: String = action["kind"] if not action.is_empty() and action["started"] else ""
	var tuning: Dictionary = sim.tuning
	# Someone resting an illness, and everyone in a storm, is kept company and
	# amused at home, so neither falls (docs/YEAR.md §3).
	var housebound: bool = sim.world["schedules"][person["schedule_id"]].get("housebound", false) \
			or Life.is_resting(sim, person["id"]) or History.is_now(sim, "stay_in")
	var asleep: bool = doing == "sleep"

	# What falls with time.
	needs["hunger"] -= int(tuning["hunger_loss_asleep"]) if asleep else int(tuning["hunger_loss_awake"])
	if not asleep:
		@warning_ignore("integer_division")
		needs["rest"] -= int(tuning["rest_loss_awake"]) * (100 + HouseholdThings.percent(sim, person, "rest_loss_percent")) / 100
		# The very young are cared for at home and do not go looking for
		# company or amusement.
		if not housebound:
			needs["company"] -= int(tuning["company_loss_alone"])
			# Work and school are neither fun nor a drain on it.
			if doing != "work" and doing != "school":
				needs["fun"] -= int(tuning["fun_loss_awake"])

	# What the current action gives back.
	for restore: Array in RESTORES.get(doing, []):
		var gain: int = int(tuning[restore[1]])
		if restore[0] == "fun" and (doing == "pastime" or doing == "together"):
			@warning_ignore("integer_division")
			gain += gain * HouseholdThings.percent(sim, person, "home_fun_percent") / 100
		needs[restore[0]] += gain
	if person["at"] == Records.AT_OFFMAP:
		needs["company"] += int(tuning["company_gain_away"])
	# Hosts at home while a guest is there have company and fun as in a
	# conversation (D-063); the guest has it from being a guest.
	if doing != "be_guest" and doing != "talk" and Visits.in_company(sim, person):
		needs["company"] += int(tuning["company_gain_talking"])
		needs["fun"] += int(tuning["fun_gain_talking"])

	# People at work or school get a midday meal there, on the street or off it.
	if doing == "work" or doing == "school":
		needs["hunger"] = maxi(needs["hunger"], int(tuning["hunger_floor_away"]))

	for need_name: String in Records.NEED_NAMES:
		needs[need_name] = clampi(needs[need_name], 0, Records.NEED_MAX)
