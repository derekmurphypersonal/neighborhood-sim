extends RefCounted
## Household money that follows what people do.
##
##   Wages      Each day a person actually spends enough time at work earns
##              their household that day's wage, paid out on Friday.
##   Rent       Due every Monday. A household pays what it can; the rest is
##              carried forward as rent owed.
##   Bills      Where the scenario asks for them ("household_bills"), Mondays
##              bring heating, dearer in the cold months, and the first Monday
##              of a month clothes and things for the house. Unpaid heating is
##              not carried forward: the home is chilly that week.
##   Groceries  Meals come out of the pantry. When it runs low, an adult goes
##              to the store and buys what the household can afford.
##   Shortfall  A household that cannot cover rent or groceries is short of
##              money; with an empty pantry, meals are thin ones.
##
## Money never goes below zero and every amount is whole cents. All prices,
## wages and rents are invented for play (tuning and scenario data).

const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Life := preload("res://sim/systems/life.gd")

const RENT_WEEKDAY: int = 1    # Monday
const PAYDAY_WEEKDAY: int = 5  # Friday


## Day-level work, run at the start of every day at every level of detail.
static func on_day_start(sim: RefCounted) -> void:
	_settle_attendance(sim)
	if sim.clock.weekday() == RENT_WEEKDAY:
		_collect_rent(sim)
		if sim.world["scenario"].get("household_bills", false):
			_collect_bills(sim)
	if sim.clock.weekday() == PAYDAY_WEEKDAY:
		_pay_out(sim)


## Called every minute for each person at close detail.
static func track(person: Dictionary) -> void:
	var action: Dictionary = person["action"]
	if not action.is_empty() and action["started"] and action["kind"] == "work":
		person["worked_minutes_today"] += 1


## Credits yesterday's wage to each person who worked enough of the day.
static func _settle_attendance(sim: RefCounted) -> void:
	var yesterday: int = sim.clock.day_index - 1
	var followed: bool = yesterday > sim.state.last_abstract_day
	for person_id: String in sim.state.sorted_person_ids():
		var person: Dictionary = sim.state.people[person_id]
		if person["daily_wage_cents"] > 0 and followed:
			var household: Dictionary = sim.state.households[person["household_id"]]
			if person["worked_minutes_today"] >= int(sim.tuning["work_attendance_minutes"]):
				household["wages_due_cents"] += person["daily_wage_cents"]
			elif not _is_workday(sim, person, SimDate.weekday(yesterday)) or _moving_in(sim, person, yesterday):
				pass
			elif Life.excused(sim, person, yesterday) == "holiday":
				household["wages_due_cents"] += person["daily_wage_cents"]
			elif Life.excused(sim, person, yesterday) == "":
				sim.state.log_event(sim.clock.day_index, 0, "missed_work", 2, {
					"person_id": person_id, "household_id": person["household_id"], "lost_cents": person["daily_wage_cents"],
				})
		person["worked_minutes_today"] = 0


## The main character's first day is for moving in: no pay, but no work missed.
static func _moving_in(sim: RefCounted, person: Dictionary, day: int) -> bool:
	return person["id"] == sim.state.main_character_id and sim.state.day_off.get("reason", "") == "moving_in" \
			and int(sim.state.day_off["day"]) == day


static func _is_workday(sim: RefCounted, person: Dictionary, weekday_number: int) -> bool:
	var plan: Dictionary = sim.world["schedules"][person["schedule_id"]]["days"][SimDate.day_kind(weekday_number)]
	return plan.has("away") and plan["away"]["kind"] == "work"


static func _collect_rent(sim: RefCounted) -> void:
	for household_id: String in sim.state.sorted_household_ids():
		var household: Dictionary = sim.state.households[household_id]
		var due: int = household["weekly_rent_cents"] + household["rent_owed_cents"]
		if due <= 0:
			continue
		var paid: int = mini(household["funds_cents"], due)
		household["funds_cents"] -= paid
		household["rent_owed_cents"] = due - paid
		sim.state.log_event(sim.clock.day_index, 0, "rent_paid", 2 if paid < due else 1, {
			"household_id": household_id, "paid_cents": paid, "short_cents": due - paid,
		})
		if paid < due:
			_short(sim, household_id, "rent")


# --- Bills (P-061) -------------------------------------------------------------

static func heating_cents(tuning: Dictionary, month: int) -> int:
	if month >= 11 or month <= 3:
		return int(tuning["heating_cold_cents"])
	return int(tuning["heating_warm_cents"]) if month >= 6 and month <= 8 else int(tuning["heating_mild_cents"])


## What clothes and things for the house come to this month: a basic sum for
## each member, and more when there is money beyond the cushion. A household
## puts off what would leave it without a week's rent and food.
static func clothes_cents(sim: RefCounted, household: Dictionary) -> int:
	var tuning: Dictionary = sim.tuning
	var funds: int = household["funds_cents"]
	@warning_ignore("integer_division")
	var better: int = maxi(funds - int(tuning["clothes_cushion_cents"]), 0) * int(tuning["clothes_spare_percent"]) / 100
	var wanted: int = household["member_ids"].size() * int(tuning["clothes_cents_each"]) + better
	var kept: int = int(household["weekly_rent_cents"]) + meals_per_day(sim, household) * 7 * int(tuning["meal_price_cents"])
	return clampi(wanted, 0, maxi(funds - kept, 0))


## What bills come to in an ordinary week for a household of a size, without
## anything better: for working out what a family needs to live on.
static func usual_weekly_bills(tuning: Dictionary, size: int) -> int:
	@warning_ignore("integer_division")
	return int(tuning["heating_cold_cents"]) + size * int(tuning["clothes_cents_each"]) * 12 / 52


static func _collect_bills(sim: RefCounted) -> void:
	var date: Dictionary = SimDate.from_day_index(sim.clock.day_index)
	for household_id: String in sim.state.sorted_household_ids():
		var household: Dictionary = sim.state.households[household_id]
		var due: int = heating_cents(sim.tuning, int(date["month"]))
		var paid: int = mini(household["funds_cents"], due)
		_pay_bill(sim, household, "heating", paid, due - paid)
		if paid < due:
			_short(sim, household_id, "heating")
			for member_id: String in household["member_ids"]:
				var needs: Dictionary = sim.state.people[member_id]["needs"]
				needs["fun"] = maxi(int(needs["fun"]) - int(sim.tuning["chilly_home_fun_loss"]), 0)
		if int(date["day"]) <= 7:
			var clothes: int = clothes_cents(sim, household)
			if clothes > 0:
				_pay_bill(sim, household, "clothes", clothes, 0)


static func _pay_bill(sim: RefCounted, household: Dictionary, bill: String, paid: int, short: int) -> void:
	household["funds_cents"] -= paid
	sim.state.log_event(sim.clock.day_index, 0, "bill_paid", 1, {
		"household_id": household["id"], "bill": bill, "paid_cents": paid, "short_cents": short,
	})


static func _pay_out(sim: RefCounted) -> void:
	for household_id: String in sim.state.sorted_household_ids():
		var household: Dictionary = sim.state.households[household_id]
		var wages: int = household["wages_due_cents"]
		var other: int = household["other_weekly_income_cents"]
		if wages + other <= 0:
			continue
		household["funds_cents"] += wages + other
		household["wages_due_cents"] = 0
		sim.state.log_event(sim.clock.day_index, 0, "payday", 1, {
			"household_id": household_id, "wages_cents": wages, "other_cents": other,
		})


static func _short(sim: RefCounted, household_id: String, reason: String) -> void:
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "household_short_of_money", 2, {
		"household_id": household_id, "reason": reason,
	})


# --- Groceries ---------------------------------------------------------------

static func meals_per_day(sim: RefCounted, household: Dictionary) -> int:
	return (household["member_ids"] as Array).size() * int(sim.tuning["meals_per_person_per_day"])


## True when a household should send someone shopping.
static func pantry_is_low(sim: RefCounted, household: Dictionary) -> bool:
	return household["pantry_meals"] < meals_per_day(sim, household) * int(sim.tuning["pantry_low_days"])


## The store this person should go to now for the household's shopping, or
## "" if there is no call to go: the pantry is not low, there is no money for
## even one meal, the store is shut, someone else has already gone, or the
## person is too young.
static func shopping_errand(sim: RefCounted, person: Dictionary) -> String:
	var household: Dictionary = sim.state.households[person["household_id"]]
	if not pantry_is_low(sim, household) or household["funds_cents"] < int(sim.tuning["meal_price_cents"]):
		return ""
	if SimDate.age_on(person["birth_day"], sim.clock.day_index) < int(sim.tuning["shop_min_age"]):
		return ""
	var store: String = sim.area.institution_of_kind("store")
	if store == "" or not sim.area.is_open(store, sim.clock.weekday(), sim.clock.minute_of_day):
		return ""
	for member_id: String in household["member_ids"]:
		var action: Dictionary = sim.state.people[member_id]["action"]
		if member_id != person["id"] and not action.is_empty() and (action["kind"] == "shop" or action.get("resume", {}).get("kind", "") == "shop"):
			return ""
	return store


## A shopping trip is finished: buy what is wanted and can be afforded.
static func finish_shopping(sim: RefCounted, person: Dictionary) -> void:
	var household: Dictionary = sim.state.households[person["household_id"]]
	var price: int = int(sim.tuning["meal_price_cents"])
	var wanted: int = maxi(meals_per_day(sim, household) * int(sim.tuning["pantry_stock_days"]) - household["pantry_meals"], 0)
	@warning_ignore("integer_division")
	var bought: int = mini(wanted, household["funds_cents"] / price)
	household["funds_cents"] -= bought * price
	household["pantry_meals"] += bought
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "shopping", 1, {
		"household_id": household["id"], "person_id": person["id"],
		"meals": bought, "cost_cents": bought * price, "wanted_meals": wanted,
	})
	if bought < wanted:
		_short(sim, household["id"], "groceries")


## A meal is finished: it comes out of the pantry. With nothing in the
## pantry the meal is a thin one and does little for hunger.
static func finish_meal(sim: RefCounted, person: Dictionary) -> void:
	var household: Dictionary = sim.state.households[person["household_id"]]
	if household["pantry_meals"] > 0:
		household["pantry_meals"] -= 1
		return
	person["needs"]["hunger"] = mini(person["needs"]["hunger"], int(sim.tuning["hunger_after_thin_meal"]))
	if household["last_empty_pantry_day"] != sim.clock.day_index:
		household["last_empty_pantry_day"] = sim.clock.day_index
		sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "empty_pantry", 2, {
			"household_id": household["id"],
		})


# --- Bringing meals to a neighbor (D-062) -----------------------------------

## The first day (Monday) of the week a day falls in.
static func week_start(day: int) -> int:
	return day - (SimDate.weekday(day) + 6) % 7


## True when a household could do with meals brought to it: its pantry holds
## less than one day's meals, it has had a thin meal this week, or someone in
## it is ill.
static func needs_meals(sim: RefCounted, household: Dictionary) -> bool:
	return household["pantry_meals"] < meals_per_day(sim, household) \
			or household["last_empty_pantry_day"] >= week_start(sim.clock.day_index) \
			or Life.any_ill(sim, household)


## Why this person cannot carry meals to that household now, or "" if they
## can: an adult of the player's household, another household that needs
## them, and enough in their own pantry to keep a day's meals afterwards.
static func bring_meals_refusal(sim: RefCounted, person: Dictionary, household_id: String) -> String:
	if not sim.state.households.has(household_id) or household_id == person["household_id"]:
		return "Choose another household to bring meals to."
	if SimDate.age_on(person["birth_day"], sim.clock.day_index) < int(sim.tuning["adult_min_age"]):
		return "Only a grown-up can carry meals to a neighbor."
	var target: Dictionary = sim.state.households[household_id]
	if not needs_meals(sim, target):
		return "The %s is not short of food." % target["name"]
	var own: Dictionary = sim.state.households[person["household_id"]]
	var meals: int = int(sim.tuning["help_meals"])
	if own["pantry_meals"] - meals < meals_per_day(sim, own):
		return "Your pantry cannot spare %d meals and keep a day's food (%d in it)." % [meals, own["pantry_meals"]]
	return ""


## The meals come out of the pantry as the helper sets off.
static func pack_meals(sim: RefCounted, person: Dictionary, action: Dictionary) -> void:
	var own: Dictionary = sim.state.households[person["household_id"]]
	var meals: int = int(sim.tuning["help_meals"])
	own["pantry_meals"] -= meals
	action["meals"] = meals


## The helper has reached the door: the meals go into that household's
## pantry, and its members think better of the helper and their household.
static func deliver_meals(sim: RefCounted, person: Dictionary, action: Dictionary) -> void:
	# Named in the action; one saved before M1-E has only the house.
	var household_id: String = action["other_id"] if action["other_id"] != "" else sim.state.household_at(action["place_id"])
	if household_id == "" or int(action["meals"]) <= 0:
		return
	var target: Dictionary = sim.state.households[household_id]
	target["pantry_meals"] += int(action["meals"])
	var helpers: Array = sim.state.households[person["household_id"]]["member_ids"]
	for member_id: String in target["member_ids"]:
		for helper_id: String in helpers:
			var amount: int = int(sim.tuning["help_regard_helper"]) if helper_id == person["id"] else int(sim.tuning["help_regard_household"])
			sim.state.add_regard(member_id, helper_id, amount)
	sim.state.log_event(sim.clock.day_index, sim.clock.minute_of_day, "helped_neighbor", 2, {
		"person_id": person["id"], "household_id": person["household_id"],
		"helped_household_id": household_id, "meals": int(action["meals"]),
	})
	action["meals"] = 0


# --- The abstract level ------------------------------------------------------

## One day at the abstract level, when nobody's movements are followed:
## everyone due at work is taken to have worked, and each household spends
## a day's worth of groceries, as far as its money goes.
static func abstract_day(sim: RefCounted) -> void:
	for person_id: String in sim.state.sorted_person_ids():
		var person: Dictionary = sim.state.people[person_id]
		if person["daily_wage_cents"] > 0 and _is_workday(sim, person, sim.clock.weekday()):
			sim.state.households[person["household_id"]]["wages_due_cents"] += person["daily_wage_cents"]
		person["worked_minutes_today"] = 0
	for household_id: String in sim.state.sorted_household_ids():
		var household: Dictionary = sim.state.households[household_id]
		var cost: int = meals_per_day(sim, household) * int(sim.tuning["meal_price_cents"])
		household["funds_cents"] -= mini(household["funds_cents"], cost)
	sim.state.last_abstract_day = sim.clock.day_index
