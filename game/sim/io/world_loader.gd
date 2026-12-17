extends RefCounted
## Builds everything a simulation needs from a scenario (D-020, D-034).
##
## A scenario is fictional data saying where and when a game starts and who
## lives there. It names an area (streets and buildings), which may be a
## placeholder or a researched one; this loader treats both alike.
##
## Returns a "world" dictionary:
##   scenario      the scenario's header record
##   area          Area (static)
##   schedules     {id: schedule record}
##   tuning        {id: value}
##   households    starting household records from the scenario
##   persons       starting person records from the scenario
##   fingerprints  {path: sha256} of every data file read
##   errors        problems found; the world is unusable if not empty

const DataFiles := preload("res://sim/io/data_files.gd")
const Area := preload("res://sim/world/area.gd")
const SaveGame := preload("res://sim/io/save_game.gd")

const SCENARIO_DIR: String = "fiction/scenarios"
const SCHEDULES_PATH: String = "fiction/schedules.json"
const INTERIORS_DIR: String = "fiction/interiors"
const TUNING_DIR: String = "tuning"


## Loads an area on its own, the same way load_world does (D-039): for
## checking area data without a scenario. Returns {area, fingerprints, errors}.
static func load_area(area_path: String) -> Dictionary:
	var result: Dictionary = {"area": null, "fingerprints": {}, "errors": []}
	result["area"] = _load_area(DataFiles.data_root(), area_path, result)
	return result


static func load_world(scenario_id: String) -> Dictionary:
	var world: Dictionary = {
		"scenario": {}, "area": null, "schedules": {}, "tuning": {},
		"households": [], "persons": [], "fingerprints": {}, "errors": [],
	}
	var root: String = DataFiles.data_root()

	var scenario_doc: Variant = _read(root, SCENARIO_DIR.path_join(scenario_id + ".json"), world)
	if scenario_doc == null:
		return world
	for record: Dictionary in scenario_doc["records"]:
		match record.get("type", ""):
			"scenario":
				world["scenario"] = record
			"household":
				world["households"].append(record)
			"person":
				world["persons"].append(record)
	if world["scenario"].is_empty():
		world["errors"].append("Scenario %s has no scenario record." % scenario_id)
		return world

	var area: Area = _load_area(root, world["scenario"]["area"], world)
	world["area"] = area

	_assign_interiors(root, scenario_doc, area, world)

	var schedule_doc: Variant = _read(root, SCHEDULES_PATH, world)
	if schedule_doc != null:
		for record: Dictionary in schedule_doc["records"]:
			world["schedules"][record["id"]] = record
	for path: String in DataFiles.list_files(root.path_join(TUNING_DIR), "json"):
		var doc: Variant = _read(root, path.trim_prefix(root + "/"), world)
		if doc != null:
			for record: Dictionary in doc["records"]:
				world["tuning"][record["id"]] = record["value"]

	_check_references(world)
	return world


## Reads every file of an area directory into an Area. Problems go into
## sink["errors"] and each file read into sink["fingerprints"].
static func _load_area(root: String, area_path: String, sink: Dictionary) -> Area:
	var area: Area = Area.new()
	area.id = area_path
	var area_files: Array[String] = DataFiles.list_files(root.path_join(area_path), "json")
	if area_files.is_empty():
		sink["errors"].append("Area %s has no data files." % area_path)
	for path: String in area_files:
		# Area geometry is authored in feet and may be fractional; it becomes
		# whole inches in Area, so it is not rounded here.
		var doc: Variant = _read(root, path.trim_prefix(root + "/"), sink, false)
		if doc == null:
			continue
		# An area file that declares itself fictional is a stand-in, not real geography.
		if doc.get("fictional", false) == true:
			area.placeholder = true
		if doc.has("notice"):
			area.notice = doc["notice"]
		if doc.has("area_name"):
			area.display_name = doc["area_name"]
		for record: Dictionary in doc["records"]:
			area.add_record(record)
	area.finish()
	_check_area(area, sink["errors"])
	return area


static func _check_area(area: Area, errors: Array) -> void:
	if area.streets.is_empty():
		errors.append("The area has no street.")
	if area.exits.is_empty():
		errors.append("The area has no exit.")
	for building_id: String in area.sorted_building_ids():
		var lot_id: String = area.buildings[building_id]["lot_id"]
		if lot_id != "" and not area.lots.has(lot_id):
			errors.append("Building %s stands on unknown lot %s." % [building_id, lot_id])


## Gives buildings the fictional interiors the scenario assigns them.
static func _assign_interiors(root: String, scenario_doc: Dictionary, area: Area, world: Dictionary) -> void:
	var plans: Dictionary = {}
	for path: String in DataFiles.list_files(root.path_join(INTERIORS_DIR), "json"):
		var doc: Variant = _read(root, path.trim_prefix(root + "/"), world)
		if doc != null:
			for record: Dictionary in doc["records"]:
				if record.get("type", "") == "floor_plan":
					plans[record["id"]] = record
	for record: Dictionary in scenario_doc["records"]:
		if record.get("type", "") != "interior_assignment":
			continue
		var building_id: String = record["building_id"]
		var plan_id: String = record["floor_plan_id"]
		if not area.buildings.has(building_id):
			world["errors"].append("An interior is assigned to unknown building %s." % building_id)
		elif not plans.has(plan_id):
			world["errors"].append("Building %s is assigned unknown floor plan %s." % [building_id, plan_id])
		elif not (plans[plan_id]["for_building_types"] as Array).has(area.buildings[building_id]["building_type"]):
			world["errors"].append("Floor plan %s is not made for a %s building (%s)." % [plan_id, area.buildings[building_id]["building_type"], building_id])
		else:
			area.set_interior(building_id, plans[plan_id])


## whole: convert every number to a whole number. Everything except area
## geometry (authored in feet, possibly fractional) is whole numbers, and a
## JSON reader returns them as decimals.
static func _read(root: String, relative_path: String, world: Dictionary, whole: bool = true) -> Variant:
	var full_path: String = root.path_join(relative_path)
	var doc: Variant = DataFiles.read_json(full_path)
	if typeof(doc) != TYPE_DICTIONARY or typeof(doc.get("records")) != TYPE_ARRAY:
		world["errors"].append("Could not read data file %s." % relative_path)
		return null
	world["fingerprints"][relative_path] = FileAccess.get_sha256(full_path)
	if whole:
		doc = SaveGame.whole_numbers(doc)
	return doc


static func _check_references(world: Dictionary) -> void:
	var area: Area = world["area"]
	var household_ids: Dictionary = {}
	var players: int = 0
	for household: Dictionary in world["households"]:
		household_ids[household["id"]] = true
		if not area.buildings.has(household["home_id"]):
			world["errors"].append("Household %s lives in unknown building %s." % [household["id"], household["home_id"]])
		if household.get("player_controlled", false):
			players += 1
		for field: String in ["funds_cents", "weekly_rent_cents", "other_weekly_income_cents", "pantry_meals"]:
			if not (household.get(field) is int) or int(household[field]) < 0:
				world["errors"].append("Household %s needs %s as a whole number, zero or more." % [household["id"], field])
	if players != 1:
		world["errors"].append("A scenario needs exactly one player household; found %d." % players)
	for person: Dictionary in world["persons"]:
		if not household_ids.has(person["household_id"]):
			world["errors"].append("Person %s belongs to unknown household %s." % [person["id"], person["household_id"]])
		if person.get("workplace_id", "") != "" and not area.buildings.has(person["workplace_id"]):
			world["errors"].append("Person %s works in unknown building %s." % [person["id"], person["workplace_id"]])
		if not (person.get("daily_wage_cents", 0) is int) or int(person.get("daily_wage_cents", 0)) < 0:
			world["errors"].append("Person %s needs daily_wage_cents as a whole number, zero or more." % person["id"])
		if not world["schedules"].has(person["schedule_id"]):
			world["errors"].append("Person %s has unknown schedule %s." % [person["id"], person["schedule_id"]])
