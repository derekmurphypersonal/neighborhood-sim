extends RefCounted
## The game's own winter weather (P-068): when it snows and when snow lies.
## INVENTED: it follows from the game's seed and the date, and is no record of
## the weather anywhere. Real weather enters the game only as a real event
## with its source (history.gd). Nothing is stored.

const SimDate := preload("res://sim/clock/sim_date.gd")
const SimRng := preload("res://sim/rng/sim_rng.gd")

## Snow comes and goes in spells of this many days.
const SPELL_DAYS: int = 4


static func _in_winter(day: int) -> bool:
	var date: Dictionary = SimDate.from_day_index(day)
	return date["month"] == 12 or date["month"] <= 2 or (date["month"] == 3 and int(date["day"]) <= 12)


## Whether snow lies on the ground all this day.
static func snow_lies(sim: RefCounted, day: int) -> bool:
	if not _in_winter(day):
		return false
	@warning_ignore("integer_division")
	var spell: int = day / SPELL_DAYS
	return posmod(SimRng.derive_seed(sim.rng.master_seed, "snow:%d" % spell), 100) < int(sim.tuning["snow_spell_percent"])


## Whether it snows this day: as snow comes to lie, and on some days after.
static func snows(sim: RefCounted, day: int) -> bool:
	if not snow_lies(sim, day):
		return false
	return not snow_lies(sim, day - 1) or posmod(SimRng.derive_seed(sim.rng.master_seed, "flakes:%d" % day), 100) < int(sim.tuning["snow_again_percent"])


## The first day of a winter on which it snows.
static func is_first_snow(sim: RefCounted, day: int) -> bool:
	if not snows(sim, day):
		return false
	var before: int = day - 1
	while _in_winter(before):
		if snow_lies(sim, before):
			return false
		before -= 1
	return true
