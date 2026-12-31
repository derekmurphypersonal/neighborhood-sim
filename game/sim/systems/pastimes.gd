extends RefCounted
## What people are at when they are "having a pastime", "at home" or out in
## front (P-074): mending a chair, hanging out washing, skipping rope. The
## choice suits their age, the season and the hour, and is seen: they stand in
## the right room or hold the right thing. It changes nothing else.
##
## Invented, in data/fiction/life/pastimes.json. Only where there are life
## events; elsewhere people do as they always did.

const SimDate := preload("res://sim/clock/sim_date.gd")
const Weather := preload("res://sim/systems/weather.gd")


static func record(sim: RefCounted, pastime_id: String) -> Dictionary:
	for one: Dictionary in sim.world["life"]["pastimes"]:
		if one["id"] == pastime_id:
			return one
	return {}


## Gives an action just chosen something particular to be. Someone going to
## sit out may find something to do there instead.
static func choose(sim: RefCounted, person: Dictionary, action: Dictionary) -> void:
	if sim.state.life.is_empty() or not ["pastime", "be_home", "sit_out", "play"].has(action["kind"]) or action["source"] == "player" or action["other_id"] != "":
		return
	var generator: RandomNumberGenerator = sim.rng.stream("pastimes")
	if action["kind"] == "sit_out" and generator.randi_range(1, 100) > int(sim.tuning["potter_percent"]):
		return
	var where: String = {"sit_out": "outdoors", "play": "play"}.get(action["kind"], "indoors")
	var age: int = SimDate.age_on(person["birth_day"], sim.clock.day_index)
	var month: int = SimDate.from_day_index(sim.clock.day_index)["month"]
	var snowy: bool = Weather.depth(sim) >= 10
	var minute: int = sim.clock.minute_of_day
	var fitting: Array = (sim.world["life"]["pastimes"] as Array).filter(func(one: Dictionary) -> bool:
		return one["where"] == where and age >= int(one["ages"][0]) and age <= int(one["ages"][1]) \
				and (one["months"].is_empty() or one["months"].has(month)) and minute >= int(one["from"]) and minute < int(one["until"]) \
				and (one["weather"] == "any" or (one["weather"] == "snow") == snowy))
	if fitting.is_empty():
		return
	var chosen: Dictionary = fitting[generator.randi_range(0, fitting.size() - 1)]
	action["what"] = chosen["id"]
	if action["kind"] == "sit_out":
		action["kind"] = "potter"
		action["minutes"] = int(chosen["minutes"])
	elif where == "indoors" and str(chosen["room"]) != "" and sim.area.room_of_kind(action["place_id"], chosen["room"]) != "":
		action["room_kind"] = chosen["room"]
