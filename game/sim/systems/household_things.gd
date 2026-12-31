extends RefCounted
## Things the player's household can save up for (P-067; docs/YEAR.md §3).
## The player chooses one; each payday a third of what the household has
## beyond a week's needs is put by for it, and more can be put by, or taken back,
## at any time. Money put by is out of reach of the bills. Each thing makes
## life at home a little better for good and is seen in the house. Things and
## prices are invented (data/fiction/life/things.json).
##
## All of it is in WorldState.things; where that is empty nothing here runs.

const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Economy := preload("res://sim/systems/economy.gd")
const Life := preload("res://sim/systems/life.gd")

const FRIDAY: int = 5
const MONDAY: int = 1


static func thing(sim: RefCounted, thing_id: String) -> Dictionary:
	for one: Dictionary in sim.world["life"]["things"]:
		if one["id"] == thing_id:
			return one
	return {}


static func fresh() -> Dictionary:
	return {"owned": {}, "goal": "", "saved_cents": 0}


static func owns(state: RefCounted, thing_id: String) -> bool:
	return state.things.get("owned", {}).has(thing_id)


static func saved(state: RefCounted) -> int:
	return int(state.things.get("saved_cents", 0))


static func goal(state: RefCounted) -> String:
	return str(state.things.get("goal", ""))


static func _household(sim: RefCounted) -> Dictionary:
	return sim.state.households[sim.state.player_household_id()]


## A week's rent, food and bills: what is never put by on its own.
static func week_needs(sim: RefCounted) -> int:
	var household: Dictionary = _household(sim)
	return int(household["weekly_rent_cents"]) + Economy.meals_per_day(sim, household) * 7 * int(sim.tuning["meal_price_cents"]) \
			+ Economy.usual_weekly_bills(sim.tuning, household["member_ids"].size())


static func on_day_start(sim: RefCounted) -> void:
	if sim.state.things.is_empty():
		return
	var household: Dictionary = _household(sim)
	if sim.clock.weekday() == MONDAY:
		var month: int = SimDate.from_day_index(sim.clock.day_index)["month"]
		for thing_id: String in sim.state.things["owned"]:
			var one: Dictionary = thing(sim, thing_id)
			if (one.get("months", []) as Array).has(month):
				household["pantry_meals"] += int(one["effects"].get("meals_weekly", 0))
	if sim.clock.weekday() != FRIDAY or goal(sim.state) == "":
		return
	var price: int = thing(sim, goal(sim.state))["price_cents"]
	@warning_ignore("integer_division")
	var spare: int = maxi(int(household["funds_cents"]) - week_needs(sim), 0) * int(sim.tuning["put_by_percent"]) / 100
	_put_by(sim, mini(spare, price - saved(sim.state)))
	if saved(sim.state) >= price and sim.state.life.has("choice") and sim.state.life["choice"].is_empty():
		Life.ask_to_buy(sim, goal(sim.state))


static func _put_by(sim: RefCounted, cents: int) -> void:
	if cents <= 0:
		return
	_household(sim)["funds_cents"] -= cents
	sim.state.things["saved_cents"] = saved(sim.state) + cents
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "put_by", 1, {
		"household_id": sim.state.player_household_id(), "cents": cents, "saved_cents": saved(sim.state), "thing_id": goal(sim.state),
	})


# --- Asked by the player -----------------------------------------------------------

static func refusal(sim: RefCounted, order: Dictionary) -> String:
	if sim.world["life"]["things"].is_empty() or sim.state.life.is_empty():
		return "There is nothing to save for here."
	var one: Dictionary = thing(sim, str(order.get("thing_id", "")))
	var household: Dictionary = _household(sim)
	match str(order["kind"]):
		"save_for", "buy":
			if one.is_empty():
				return "No such thing."
			if owns(sim.state, one["id"]):
				return "You have %s already." % one["name"]
			if order["kind"] == "buy" and saved(sim.state) + int(household["funds_cents"]) < int(one["price_cents"]):
				return "There isn't enough money for that yet."
		"put_by":
			if goal(sim.state) == "":
				return "Choose something to save for first."
			var cents: int = int(order.get("cents", 0))
			if cents <= 0 or cents > int(household["funds_cents"]):
				return "There isn't that much in the house."
			if saved(sim.state) >= int(thing(sim, goal(sim.state))["price_cents"]):
				return "You have enough put by already."
		"take_back":
			if saved(sim.state) <= 0:
				return "There's nothing put by."
	return ""


static func give(sim: RefCounted, order: Dictionary) -> void:
	if sim.state.things.is_empty():
		sim.state.things = fresh()
	match str(order["kind"]):
		"save_for":
			sim.state.things["goal"] = order["thing_id"]
		"put_by":
			_put_by(sim, mini(int(order["cents"]), int(thing(sim, goal(sim.state))["price_cents"]) - saved(sim.state)))
		"take_back":
			_household(sim)["funds_cents"] += saved(sim.state)
			sim.state.things["saved_cents"] = 0
		"buy":
			buy(sim, order["thing_id"])


## Out of what was put by first, then out of the money in the house.
static func buy(sim: RefCounted, thing_id: String) -> void:
	var one: Dictionary = thing(sim, thing_id)
	var household: Dictionary = _household(sim)
	var price: int = one["price_cents"]
	var from_saved: int = mini(saved(sim.state), price)
	sim.state.things["saved_cents"] = saved(sim.state) - from_saved
	household["funds_cents"] = maxi(int(household["funds_cents"]) - (price - from_saved), 0)
	sim.state.things["owned"][thing_id] = sim.clock.day_index
	if goal(sim.state) == thing_id:
		sim.state.things["goal"] = ""
	for member_id: String in household["member_ids"]:
		var needs: Dictionary = sim.state.people[member_id]["needs"]
		needs["fun"] = mini(int(needs["fun"]) + int(one["effects"].get("family_fun", 0)), Records.NEED_MAX)
		if member_id != sim.state.main_character_id:
			sim.state.add_regard(member_id, sim.state.main_character_id, int(one["effects"].get("regard_family", 0)))
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "bought_thing", 2, {
		"person_id": sim.state.main_character_id, "household_id": household["id"], "thing_id": thing_id, "cost_cents": price,
	})


## What the things at home add for someone who lives there, in percent.
static func percent(sim: RefCounted, person: Dictionary, effect: String) -> int:
	if sim.state.things.is_empty() or person["household_id"] != sim.state.main_character()["household_id"]:
		return 0
	var sum: int = 0
	for thing_id: String in sim.state.things["owned"]:
		sum += int(thing(sim, thing_id).get("effects", {}).get(effect, 0))
	return sum
