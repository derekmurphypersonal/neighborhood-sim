extends SceneTree
## Runs the first week of the scenario with nobody giving orders and reports
## how it paces: what people spend their time on, how their needs hold up,
## how often they talk, and how each household's money goes.
##
##   godot --headless --path game --script res://tools/playtest_week.gd
##   godot --headless --path game --script res://tools/playtest_week.gd -- --scripted
##   ... -- --scenario maynard_street_spring_1950 (default: the fixture)
##
## With --scripted, the week and one more day are run twice more, once
## unattended and once with a few orders a player might give (bring meals to
## the first household that needs them, from 07:00 to 21:00; invite the
## best-known neighbor over on Tuesday morning), and what changed is printed.
## The extra day is there because on the default seed nobody needs meals
## while your pantry can spare them until the second Monday morning. The
## state hash printed last is always the unattended week's.
##
## This measures the simulation. It is not a substitute for a person playing.

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const WeekSummary := preload("res://sim/reports/week_summary.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Records := preload("res://sim/state/records.gd")
const WeekGoals := preload("res://sim/reports/week_goals.gd")

## The fixture by default, so the reference hashes stay comparable; another
## scenario with "--scenario <id>".
const DEFAULT_SCENARIO: String = "fixture_street_spring_1950"
const WEEK_MINUTES: int = 7 * 1440
const SCRIPTED_MINUTES: int = 8 * 1440


func _init() -> void:
	var world: Dictionary = WorldLoader.load_world(_scenario_arg())
	if not world["errors"].is_empty():
		print("Could not load: ", world["errors"])
		quit(1)
		return
	var seed_value: int = int(world["scenario"].get("default_seed", 1))
	var simulation: Simulation = Simulation.new_game(world, seed_value)
	var area: RefCounted = simulation.area
	print("World: %s" % ("FICTIONAL development fixture (%s). Not real geography." % area.display_name if area.placeholder else area.display_name))
	print("Start: %s   seed: %d" % [simulation.clock.describe(), seed_value])
	var first_day: int = simulation.clock.day_index

	var time_on: Dictionary = {}     # person -> kind -> minutes
	var lowest: Dictionary = {}      # person -> need -> lowest value
	var low_minutes: Dictionary = {} # need -> person-minutes below a fifth of full
	var awake_minutes: int = 0
	var quiet_minutes: int = 0       # waking minutes with none of the player's household on the street or talking
	var social: Dictionary = {"calls_friendly": 0, "calls_other": 0, "sit_with_friend": 0, "seen": {}}
	var player_ids: Array = simulation.state.households[simulation.state.player_household_id()]["member_ids"]
	for need: String in Records.NEED_NAMES:
		low_minutes[need] = 0
	for person_id: String in simulation.state.sorted_person_ids():
		time_on[person_id] = {}
		lowest[person_id] = {}
		for need: String in Records.NEED_NAMES:
			lowest[person_id][need] = Records.NEED_MAX

	for minute: int in WEEK_MINUTES:
		simulation.tick()
		_note_choices(simulation, social)
		var daytime: bool = simulation.clock.minute_of_day >= 420 and simulation.clock.minute_of_day < 1320
		var player_visible: bool = false
		for person_id: String in simulation.state.sorted_person_ids():
			var person: Dictionary = simulation.state.people[person_id]
			var kind: String = "deciding" if person["action"].is_empty() else str(person["action"]["kind"])
			if not person["action"].is_empty() and not person["action"]["started"]:
				kind = "walking"
			time_on[person_id][kind] = int(time_on[person_id].get(kind, 0)) + 1
			for need: String in Records.NEED_NAMES:
				lowest[person_id][need] = mini(lowest[person_id][need], person["needs"][need])
				@warning_ignore("integer_division")
				if person["needs"][need] < Records.NEED_MAX / 5:
					low_minutes[need] += 1
			if player_ids.has(person_id) and (person["at"] == Records.AT_OUTSIDE or kind == "talk" or kind == "shop"):
				player_visible = true
		if daytime:
			awake_minutes += 1
			if not player_visible:
				quiet_minutes += 1
	print("End:   %s" % simulation.clock.describe())

	print("\nWhere the time went (hours over the week, all %d residents together):" % simulation.state.people.size())
	var totals: Dictionary = {}
	for person_id: String in time_on:
		for kind: String in time_on[person_id]:
			totals[kind] = int(totals.get(kind, 0)) + int(time_on[person_id][kind])
	var kinds: Array = totals.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return totals[a] > totals[b] if totals[a] != totals[b] else a < b)
	for kind: String in kinds:
		@warning_ignore("integer_division")
		print("  %-10s %5d h  %3d%%" % [kind, totals[kind] / 60, totals[kind] * 100 / (WEEK_MINUTES * simulation.state.people.size())])

	print("\nLowest each need fell (0 to 100), by person:")
	for person_id: String in simulation.state.sorted_person_ids():
		var parts: Array[String] = []
		for need: String in Records.NEED_NAMES:
			@warning_ignore("integer_division")
			parts.append("%s %d" % [need, lowest[person_id][need] / 1000])
		print("  %-9s %s" % [simulation.state.people[person_id]["given_name"], ", ".join(parts)])
	print("Person-hours with a need below 20:")
	for need: String in Records.NEED_NAMES:
		@warning_ignore("integer_division")
		print("  %-8s %d" % [need, low_minutes[need] / 60])

	var counts: Dictionary = {}
	var per_day: Dictionary = {}
	for event: Dictionary in simulation.state.event_log:
		counts[event["type"]] = int(counts.get(event["type"], 0)) + 1
		var day_name: String = SimDate.weekday_name(event["day"]).left(3) + (" (2)" if event["day"] >= first_day + 7 else "")
		if event["type"] == "conversation":
			per_day[day_name] = int(per_day.get(day_name, 0)) + 1
	print("\nEvents in the week: %s" % [counts])
	print("Conversations by day: %s" % [per_day])
	var regards: Array = []
	var met: int = 0
	for key: String in simulation.state.relationships:
		var record: Dictionary = simulation.state.relationships[key]
		if not record["kin"] and record["familiarity"] > 0:
			met += 1
			regards.append(record["a_to_b"])
			regards.append(record["b_to_a"])
	regards.sort()
	if not regards.is_empty():
		@warning_ignore("integer_division")
		print("Pairs of neighbors who have met: %d.  Regard: lowest %d, middle %d, highest %d" % [met, regards[0], regards[regards.size() / 2], regards[-1]])
	@warning_ignore("integer_division")
	print("Daytime (07:00 to 22:00) with none of the player's household out on the street, talking or shopping: %d%%" % (quiet_minutes * 100 / awake_minutes))

	_print_m1c(simulation, social, first_day)

	print("\nHouseholds over the week (invented amounts):")
	for household_id: String in simulation.state.sorted_household_ids():
		var household: Dictionary = simulation.state.households[household_id]
		var summary: Dictionary = WeekSummary.summarize(simulation.state, household_id, first_day, first_day + 6)
		print("  %-20s wages %5d  other %4d  rent %4d  groceries %4d (%d trips)  net %+5d  now %5d cents, %2d meals; missed %d, thin days %d, short %d" % [
			household["name"], summary["wages_cents"], summary["other_income_cents"], summary["rent_paid_cents"],
			summary["groceries_cents"], summary["shopping_trips"], summary["net_cents"], household["funds_cents"], household["pantry_meals"],
			summary["days_missed"], summary["thin_meal_days"], summary["times_short"],
		])
	var unattended_hash: String = simulation.state_hash()
	if OS.get_cmdline_user_args().has("--scripted"):
		_scripted(world, seed_value, first_day)
	print("\nState hash: %s" % unattended_hash)
	quit(0)


## Notes, once per new choice, calls at a neighbor's (to a household the
## caller then counted Friendly or better, or not) and sitting out beside a
## Friend (D-060).
static func _note_choices(simulation: Simulation, social: Dictionary) -> void:
	var seen: Dictionary = social["seen"]
	for person_id: String in simulation.state.sorted_person_ids():
		var person: Dictionary = simulation.state.people[person_id]
		var action: Dictionary = person["action"]
		if action.is_empty() or (seen.has(person_id) and is_same(seen[person_id], action)):
			continue
		seen[person_id] = action
		match action["kind"]:
			"visit":
				var household_id: String = simulation.state.household_at(action["place_id"])
				var best: int = 0
				for member_id: String in simulation.state.households[household_id]["member_ids"]:
					best = maxi(best, simulation.state.mutual_regard(person_id, member_id))
				var key: String = "calls_friendly" if best >= int(simulation.tuning["regard_friendly"]) else "calls_other"
				social[key] += 1
			"sit_out":
				if action["other_id"] != "":
					social["sit_with_friend"] += 1


## The M1-C figures: conversations and play, calls, and the week's goals.
static func _print_m1c(simulation: Simulation, social: Dictionary, first_day: int) -> void:
	var talks: int = 0
	var plays: int = 0
	var play_minutes: int = 0
	var visits: int = 0
	for event: Dictionary in simulation.state.event_log:
		if event["type"] == "conversation":
			if event.get("play", false):
				plays += 1
				play_minutes += int(event["minutes"])
			else:
				talks += 1
		if event["type"] == "visit_hosted":
			visits += 1
	print("\nM1-C: conversations (not counting play) %d; children played together %d times, %d minutes" % [talks, plays, play_minutes])
	print("Calls at a neighbor's door: %s to a household the caller counted Friendly or better, %s to others" % [social["calls_friendly"], social["calls_other"]])
	print("Times someone went to sit out beside a Friend: %s" % social["sit_with_friend"])
	var household_id: String = simulation.state.player_household_id()
	var shown: Array = WeekGoals.evaluate(simulation.state, simulation.tuning, household_id, first_day, first_day + 6, simulation.clock.day_index)
	var done: Array[String] = []
	var missed: Array[String] = []
	for goal: Dictionary in shown:
		(done if goal["status"] == "done" else missed).append(goal["title"])
	print("Things to try, first week: %d of %d done. Done: %s. Not done: %s." % [done.size(), shown.size(), ", ".join(done), ", ".join(missed)])


## The same week with a few orders, and what they changed.
func _scripted(world: Dictionary, seed_value: int, first_day: int) -> void:
	var unattended: Simulation = Simulation.new_game(world, seed_value)
	unattended.advance_minutes(SCRIPTED_MINUTES)
	var simulation: Simulation = Simulation.new_game(world, seed_value)
	var household_id: String = simulation.state.player_household_id()
	var members: Array = simulation.state.households[household_id]["member_ids"]
	var start: int = simulation.clock.abs_minute()
	var social: Dictionary = {"calls_friendly": 0, "calls_other": 0, "sit_with_friend": 0, "seen": {}}
	var helped_household: String = ""
	var invited: String = ""
	var helper: String = members[0]
	var before_help: Dictionary = {}
	var before_visit: Dictionary = {}
	var log_seen: int = 0
	print("\n--- Scripted: the week and a day (to Tuesday 06:00), %s giving the orders ---" % simulation.state.people[helper]["given_name"])
	for minute: int in SCRIPTED_MINUTES:
		# Bring meals to the first household that needs them (07:00 to 21:00).
		if helped_household == "" and simulation.clock.minute_of_day >= 420 and simulation.clock.minute_of_day < 1260:
			for other_id: String in simulation.state.sorted_household_ids():
				if simulation.order_refusal(helper, {"kind": "bring_meals", "household_id": other_id}) == "":
					before_help = _regards_toward(simulation, other_id, members)
					simulation.give_order(helper, {"kind": "bring_meals", "household_id": other_id})
					helped_household = other_id
					print("  %s: ordered %s to bring meals to the %s (your pantry %d meals)" % [
						simulation.clock.describe(), simulation.state.people[helper]["given_name"],
						simulation.state.households[other_id]["name"], simulation.state.households[household_id]["pantry_meals"]])
					break
		# Tuesday 09:00: invite the neighbor the helper knows best.
		if invited == "" and simulation.clock.abs_minute() - start == 1440 + 180:
			invited = _best_known(simulation, helper)
			var refusal: String = simulation.give_order(helper, {"kind": "invite", "other_id": invited})
			print("  %s: %s invited %s over%s" % [simulation.clock.describe(), simulation.state.people[helper]["given_name"],
					simulation.state.people[invited]["given_name"], "" if refusal == "" else " (refused: %s)" % refusal])
		if invited != "" and simulation.state.invitation.get("status", "") == "pending":
			before_visit = _mutual_with(simulation, invited, members)
		simulation.tick()
		_note_choices(simulation, social)
		while log_seen < simulation.state.event_log.size():
			var event: Dictionary = simulation.state.event_log[log_seen]
			log_seen += 1
			if not ["helped_neighbor", "invitation", "invitation_declined", "guest_arrived", "visit_hosted"].has(event["type"]):
				continue
			@warning_ignore("integer_division")
			print("  %s %02d:%02d %s %s" % [SimDate.weekday_name(event["day"]).left(3), event["minute"] / 60, event["minute"] % 60, event["type"], _details(event)])
			if event["type"] == "helped_neighbor":
				var after: Dictionary = _regards_toward(simulation, helped_household, members)
				print("    regard of the %s toward your household, just before -> just after:" % simulation.state.households[helped_household]["name"])
				for key: String in after:
					print("      %-22s %3d -> %3d" % [key, before_help.get(key, 0), after[key]])
			if event["type"] == "visit_hosted":
				var after_visit: Dictionary = _mutual_with(simulation, invited, members)
				print("    mutual regard with %s, before the visit -> after:" % simulation.state.people[invited]["given_name"])
				for key: String in after_visit:
					print("      %-9s %3d -> %3d" % [key, before_visit.get(key, 0), after_visit[key]])
	if helped_household == "":
		print("  No household needed meals while your pantry could spare them.")
	var own: Dictionary = simulation.state.households[household_id]
	var own_before: Dictionary = unattended.state.households[household_id]
	print("  Your pantry at the end: %d meals (unattended %d); money %d cents (unattended %d)" % [own["pantry_meals"], own_before["pantry_meals"], own["funds_cents"], own_before["funds_cents"]])
	print("  Unattended over the same eight days, for comparison:")
	_print_m1c(unattended, {"calls_friendly": "-", "calls_other": "-", "sit_with_friend": "-"}, first_day)
	print("  Scripted:")
	_print_m1c(simulation, social, first_day)
	print("Scripted state hash: %s" % simulation.state_hash())


static func _regards_toward(simulation: Simulation, household_id: String, members: Array) -> Dictionary:
	var found: Dictionary = {}
	for member_id: String in simulation.state.households[household_id]["member_ids"]:
		for own_id: String in members:
			found["%s -> %s" % [simulation.state.people[member_id]["given_name"], simulation.state.people[own_id]["given_name"]]] = simulation.state.regard(member_id, own_id)
	return found


static func _mutual_with(simulation: Simulation, guest_id: String, members: Array) -> Dictionary:
	var found: Dictionary = {}
	for own_id: String in members:
		found[simulation.state.people[own_id]["given_name"]] = simulation.state.mutual_regard(guest_id, own_id)
	return found


static func _best_known(simulation: Simulation, person_id: String) -> String:
	var best: String = ""
	var warmth: int = -1000
	for other_id: String in simulation.state.sorted_person_ids():
		if simulation.state.people[other_id]["household_id"] == simulation.state.people[person_id]["household_id"]:
			continue
		if simulation.state.have_met(person_id, other_id) and simulation.state.mutual_regard(person_id, other_id) > warmth:
			warmth = simulation.state.mutual_regard(person_id, other_id)
			best = other_id
	return best


static func _details(event: Dictionary) -> String:
	var copy: Dictionary = event.duplicate()
	for key: String in ["id", "day", "minute", "type", "importance"]:
		copy.erase(key)
	return str(copy)


static func _scenario_arg() -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var index: int = args.find("--scenario")
	return args[index + 1] if index >= 0 and index + 1 < args.size() else DEFAULT_SCENARIO
