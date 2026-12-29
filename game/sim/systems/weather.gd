extends RefCounted
## The game's own weather (D-116, P-070): rain, snow, how deep the snow lies
## and how wet the ground is. INVENTED: it follows from the game's seed and
## the date, and is no record of the weather anywhere. Real weather enters the
## game only as a real event with its source (history.gd), and on such a day
## this keeps out of the way.
##
## Nothing is stored in the simulation's state: each day is worked out from the
## seed (sim.weather_days keeps what has been worked out already). Depths are in
## tenths of an inch.

const SimDate := preload("res://sim/clock/sim_date.gd")
const SimRng := preload("res://sim/rng/sim_rng.gd")
const History := preload("res://sim/systems/history.gd")

const MINUTES: int = 1440
## In winter it is cold or mild for this many days together.
const SPELL_DAYS: int = 4
const LIGHT: int = 1
const STEADY: int = 2
const HEAVY: int = 3
## Minutes after rain until the ground is dry again.
const DRYING_MINUTES: int = 180
## The sky is grey this long before and after anything falls.
const CLOUD_MINUTES: int = 60
## How long it takes for rain to wet the ground through.
const SOAKING_MINUTES: int = 20


## A day's weather: {falls ("", "rain" or "snow"), from, until, strength,
## tenths (of snow, in all), melts (tenths in the day), overcast, lying (tenths
## at midnight, as the day begins)}.
static func day(sim: RefCounted, index: int) -> Dictionary:
	if sim.weather_days.has(index):
		return sim.weather_days[index]
	var plan: Dictionary = {"falls": "", "from": 0, "until": 0, "strength": 0, "tenths": 0, "melts": 0, "overcast": false, "lying": 0}
	# A street without life events has no weather.
	if not sim.state.life.is_empty():
		var before: Dictionary = {}
		if _snow_season(index):
			before = day(sim, index - 1)
			plan["lying"] = clampi(int(before["lying"]) + int(before["tenths"]) - int(before["melts"]), 0, int(sim.tuning["snow_deepest_tenths"]))
		_plan(sim, index, plan)
	sim.weather_days[index] = plan
	return plan


static func _plan(sim: RefCounted, index: int, plan: Dictionary) -> void:
	var winter: bool = _winter(index)
	var cold: bool = winter and _cold(sim, index)
	var month: int = SimDate.from_day_index(index)["month"]
	plan["overcast"] = _roll(sim, "grey", index, 100) < int(sim.tuning["overcast_percent"])
	plan["melts"] = int(sim.tuning["snow_melt_cold_tenths"]) if cold else (int(sim.tuning["snow_melt_mild_tenths"]) if winter else int(sim.tuning["snow_melt_spring_tenths"]))
	if _has_real_weather(sim, index) or not _falls(sim, index):
		return
	var summer: bool = month >= 6 and month <= 8
	if not cold and _gathering(sim, index):
		return  # the neighbors' own days stay dry
	var strength: int = [LIGHT, LIGHT, STEADY, STEADY, STEADY, HEAVY][_roll(sim, "strength", index, 6)]
	var length: int = 90 + _roll(sim, "length", index, 420)
	if summer:
		# Showers: short, and as often heavy as not.
		strength = [LIGHT, STEADY, HEAVY, HEAVY][_roll(sim, "strength", index, 4)]
		length = 30 + _roll(sim, "length", index, 120)
	var from: int = _roll(sim, "from", index, MINUTES - 60)
	if cold and is_first_snow(sim, index):
		# The winter's first comes in the night, and is worth digging.
		strength = maxi(strength, STEADY)
		from = _roll(sim, "from", index, 60)
		length = 240 + _roll(sim, "length", index, 100)
	plan["falls"] = "snow" if cold else "rain"
	plan["from"] = from
	plan["until"] = mini(from + length, MINUTES)
	plan["strength"] = strength
	if cold:
		var range_of: Array = [[5, 15], [20, 45], [50, 90]][strength - 1]
		plan["tenths"] = int(range_of[0]) + _roll(sim, "tenths", index, int(range_of[1]) - int(range_of[0]) + 1)
	else:
		plan["melts"] = int(plan["melts"]) + int(sim.tuning["snow_melt_rain_tenths"]) * int(winter)


static func _roll(sim: RefCounted, what: String, index: int, sides: int) -> int:
	return posmod(SimRng.derive_seed(sim.rng.master_seed, "weather:%s:%d" % [what, index]), sides)


static func _mmdd(index: int) -> int:
	var date: Dictionary = SimDate.from_day_index(index)
	return int(date["month"]) * 100 + int(date["day"])


## When snow may fall.
static func _winter(index: int) -> bool:
	var mmdd: int = _mmdd(index)
	return mmdd >= 1201 or mmdd <= 312


## When snow may lie: what is left at the end of winter is gone by April.
static func _snow_season(index: int) -> bool:
	var mmdd: int = _mmdd(index)
	return mmdd >= 1202 or mmdd < 401


static func _cold(sim: RefCounted, index: int) -> bool:
	@warning_ignore("integer_division")
	return _roll(sim, "cold", index / SPELL_DAYS, 100) < int(sim.tuning["cold_spell_percent"])


static func _falls(sim: RefCounted, index: int) -> bool:
	var month: int = SimDate.from_day_index(index)["month"]
	var share: String = "wet_winter_percent" if _winter(index) else ("wet_summer_percent" if month >= 6 and month <= 8 else "wet_day_percent")
	return _roll(sim, "falls", index, 100) < int(sim.tuning[share])


## A real event with weather or a sky of its own.
static func _has_real_weather(sim: RefCounted, index: int) -> bool:
	return not (History.info(sim, index)["spans"] as Dictionary).is_empty()


## A gathering with a date of its own (the first snow has none).
static func _gathering(sim: RefCounted, index: int) -> bool:
	return sim.world["life"]["street_events"].any(func(one: Dictionary) -> bool: return falls_on(one["on"], index))


## Whether a dated gathering's "on" means this day.
static func falls_on(on: Dictionary, index: int) -> bool:
	var date: Dictionary = SimDate.from_day_index(index)
	if int(on.get("month", 0)) != int(date["month"]):
		return false
	@warning_ignore("integer_division")
	return int(on.get("day", 0)) == int(date["day"]) \
			or (on.has("nth") and SimDate.weekday(index) == int(on["weekday"]) and (int(date["day"]) - 1) / 7 + 1 == int(on["nth"]))


# --- By the day --------------------------------------------------------------

static func snows(sim: RefCounted, index: int) -> bool:
	return day(sim, index)["falls"] == "snow"


static func rains(sim: RefCounted, index: int) -> bool:
	return day(sim, index)["falls"] == "rain"


## Whether snow lies on the ground at any time this day.
static func snow_lies(sim: RefCounted, index: int) -> bool:
	return int(day(sim, index)["lying"]) > 0 or snows(sim, index)


## Whether people wake to new snow that needs clearing.
static func snowed_in_the_night(sim: RefCounted, index: int) -> bool:
	var plan: Dictionary = day(sim, index)
	return plan["falls"] == "snow" and int(plan["until"]) <= 540 and int(plan["tenths"]) >= 10


## The first day of a winter on which it snows.
static func is_first_snow(sim: RefCounted, index: int) -> bool:
	if sim.state.life.is_empty():
		return false
	var snowy: Callable = func(at: int) -> bool:
		return _winter(at) and _cold(sim, at) and _falls(sim, at) and not _has_real_weather(sim, at)
	if not snowy.call(index):
		return false
	var before: int = index - 1
	while _winter(before):
		if snowy.call(before):
			return false
		before -= 1
	return true


# --- This minute --------------------------------------------------------------

static func today(sim: RefCounted) -> Dictionary:
	return day(sim, sim.clock.day_index)


## How hard something falls now: 0, or LIGHT to HEAVY.
static func _falling(sim: RefCounted, what: String) -> int:
	var plan: Dictionary = today(sim)
	var minute: int = sim.clock.minute_of_day
	return int(plan["strength"]) if plan["falls"] == what and minute >= int(plan["from"]) and minute < int(plan["until"]) else 0


static func rain_now(sim: RefCounted) -> int:
	return _falling(sim, "rain")


static func snow_now(sim: RefCounted) -> int:
	return _falling(sim, "snow")


## Snow on the ground now, in tenths of an inch: it grows as snow falls and
## goes slowly all day.
static func depth(sim: RefCounted) -> int:
	var plan: Dictionary = today(sim)
	var minute: int = sim.clock.minute_of_day
	var fallen: int = 0
	if plan["falls"] == "snow" and minute > int(plan["from"]):
		@warning_ignore("integer_division")
		fallen = int(plan["tenths"]) * mini(minute - int(plan["from"]), int(plan["until"]) - int(plan["from"])) / (int(plan["until"]) - int(plan["from"]))
	@warning_ignore("integer_division")
	return clampi(int(plan["lying"]) + fallen - int(plan["melts"]) * minute / MINUTES, 0, int(sim.tuning["snow_deepest_tenths"]))


## How wet the ground is, 0 to 100: it soaks in minutes and dries in hours.
static func wetness(sim: RefCounted) -> int:
	var now: int = sim.clock.minute_of_day
	var most: int = 0
	for back: int in 2:
		var plan: Dictionary = day(sim, sim.clock.day_index - back)
		var minute: int = now + back * MINUTES
		if plan["falls"] != "rain" or minute < int(plan["from"]):
			continue
		@warning_ignore("integer_division")
		var soaked: int = mini(100, 100 * (mini(minute, int(plan["until"])) - int(plan["from"])) / SOAKING_MINUTES)
		@warning_ignore("integer_division")
		most = maxi(most, soaked - 100 * maxi(minute - int(plan["until"]), 0) / DRYING_MINUTES)
	return most


## How grey the sky is, 0 to 100.
static func cloud(sim: RefCounted) -> int:
	var plan: Dictionary = today(sim)
	var least: int = 60 if plan["overcast"] else 0
	if plan["falls"] == "":
		return least
	var minute: int = sim.clock.minute_of_day
	var away: int = maxi(maxi(int(plan["from"]) - minute, minute - int(plan["until"])), 0)
	@warning_ignore("integer_division")
	return maxi(least, 100 - 100 * mini(away, CLOUD_MINUTES) / CLOUD_MINUTES)


## Whether people with nowhere to be stay in, or go in: any rain, and heavy snow.
static func keeps_in(sim: RefCounted) -> bool:
	return rain_now(sim) > 0 or snow_now(sim) == HEAVY
