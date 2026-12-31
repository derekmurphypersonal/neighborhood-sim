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
##   jobs          {id: job record}, in the order of the file (family.gd)
##   story         {chapter, steps, suggestions, free_time}: the main character's story
##                 (reports/story.gd)
##   life          {happenings, favors, newcomers, baby_names}: what can happen to people
##                 (systems/life.gd)
##   timeline      dated real events, each with "day" and "shown_day" as day
##                 indexes, in order (systems/history.gd); [] if the scenario
##                 names no timeline
##   households    starting household records from the scenario
##   persons       starting person records from the scenario
##   fingerprints  {path: sha256} of every data file read
##   errors        problems found; the world is unusable if not empty

const DataFiles := preload("res://sim/io/data_files.gd")
const Area := preload("res://sim/world/area.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")

const SCENARIO_DIR: String = "fiction/scenarios"
const SCHEDULES_PATH: String = "fiction/schedules.json"
const JOBS_PATH: String = "fiction/jobs.json"
const STORY_DIR: String = "fiction/story"
const LIFE_DIR: String = "fiction/life"
const INTERIORS_DIR: String = "fiction/interiors"
const TUNING_DIR: String = "tuning"


## Loads an area on its own, the same way load_world does (D-039): for
## checking area data without a scenario. Returns {area, fingerprints, errors}.
## on_date ("YYYY-MM-DD"): keep only the records valid on that day (see
## valid_on); "" keeps every record, whatever its dates.
static func load_area(area_path: String, on_date: String = "") -> Dictionary:
	var result: Dictionary = {"area": null, "fingerprints": {}, "errors": []}
	result["area"] = _load_area(DataFiles.data_root(), area_path, result, on_date)
	return result


## Whether a record is part of the world on a day (P-038, Q-021). A record
## without "valid" always is. Otherwise it is from "from" (inclusive) to
## "to" (exclusive; null means it has not ended). A start known only to lie
## between two sources ("between_sources") counts as not yet begun, and an
## end known that way as not yet ended: the dates of such changes are not
## known, so a game shows the earlier state until the data dates the change.
static func valid_on(record: Dictionary, on_date: String) -> bool:
	if on_date == "" or typeof(record.get("valid")) != TYPE_DICTIONARY:
		return true
	var valid: Dictionary = record["valid"]
	if str(valid.get("from_precision", "")) == "between_sources":
		return false
	if valid.get("from") != null and on_date < str(valid["from"]):
		return false
	if valid.get("to") != null and str(valid.get("to_precision", "")) != "between_sources" and on_date >= str(valid["to"]):
		return false
	return true


static func load_world(scenario_id: String) -> Dictionary:
	var world: Dictionary = {
		"scenario": {}, "area": null, "schedules": {}, "tuning": {}, "jobs": {},
		"story": {"chapter": {}, "steps": [], "suggestions": [], "free_time": {}},
		"life": {"happenings": [], "favors": [], "requests": [], "suppers": [], "things": [], "street_events": [], "incidents": [], "arcs": [], "pastimes": [], "room_notes": {}, "inner": {"interest": [], "worry": [], "hope": []}, "newcomers": [], "baby_names": {}}, "timeline": [],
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

	var area: Area = _load_area(root, world["scenario"]["area"], world, str(world["scenario"].get("start_date", "")))
	world["area"] = area

	_add_scenario_institutions(scenario_doc, area, world)
	_assign_interiors(root, scenario_doc, area, world)

	var schedule_doc: Variant = _read(root, SCHEDULES_PATH, world)
	if schedule_doc != null:
		for record: Dictionary in schedule_doc["records"]:
			world["schedules"][record["id"]] = record
	var jobs_doc: Variant = _read(root, JOBS_PATH, world)
	if jobs_doc != null:
		for record: Dictionary in jobs_doc["records"]:
			world["jobs"][record["id"]] = record
	for path: String in DataFiles.list_files(root.path_join(STORY_DIR), "json"):
		var story_doc: Variant = _read(root, path.trim_prefix(root + "/"), world)
		if story_doc != null:
			for record: Dictionary in story_doc["records"]:
				match record["type"]:
					"chapter": world["story"]["chapter"] = record
					"step": world["story"]["steps"].append(record)
					"suggestion": world["story"]["suggestions"].append(record)
					"free_time": world["story"]["free_time"] = record
	for path: String in DataFiles.list_files(root.path_join(LIFE_DIR), "json"):
		var life_doc: Variant = _read(root, path.trim_prefix(root + "/"), world)
		if life_doc != null:
			for record: Dictionary in life_doc["records"]:
				match record["type"]:
					"happening": world["life"]["happenings"].append(record)
					"interest", "worry", "hope": world["life"]["inner"][record["type"]].append(record)
					"request": world["life"]["requests"].append(record)
					"supper": world["life"]["suppers"].append(record)
					"thing": world["life"]["things"].append(record)
					"street_event": world["life"]["street_events"].append(record)
					"favor": world["life"]["favors"].append(record)
					"incident": world["life"]["incidents"].append(record)
					"arc": world["life"]["arcs"].append(record)
					"pastime": world["life"]["pastimes"].append(record)
					"room_notes": world["life"]["room_notes"][record["kind"]] = record["lines"]
					"newcomers": world["life"]["newcomers"].append(record)
					"baby_names": world["life"]["baby_names"] = record
	if str(world["scenario"].get("timeline", "")) != "":
		_load_timeline(root, world["scenario"]["timeline"], world)
	for path: String in DataFiles.list_files(root.path_join(TUNING_DIR), "json"):
		var doc: Variant = _read(root, path.trim_prefix(root + "/"), world)
		if doc != null:
			for record: Dictionary in doc["records"]:
				world["tuning"][record["id"]] = record["value"]

	_check_references(world)
	return world


## The documented events a scenario's street hears of, in order. The records
## are copied, so that the authored ones are never touched (D-023).
static func _load_timeline(root: String, timeline_path: String, world: Dictionary) -> void:
	for path: String in DataFiles.list_files(root.path_join(timeline_path), "json"):
		var doc: Variant = _read(root, path.trim_prefix(root + "/"), world)
		if doc == null:
			continue
		for record: Dictionary in doc["records"]:
			var day: Variant = SimDate.parse_iso(str(record.get("date", "")))
			var shown: Variant = SimDate.parse_iso(str(record.get("shown_on", "")))
			if day == null or shown == null:
				world["errors"].append("Timeline event %s needs a date and shown_on." % record.get("id", ""))
				continue
			var event: Dictionary = record.duplicate(true)
			event["day"] = int(day)
			event["shown_day"] = int(shown)
			world["timeline"].append(event)
	(world["timeline"] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["shown_day"] < b["shown_day"] if a["shown_day"] != b["shown_day"] else a["id"] < b["id"])


## Reads every file of an area directory into an Area. Problems go into
## sink["errors"] and each file read into sink["fingerprints"].
static func _load_area(root: String, area_path: String, sink: Dictionary, on_date: String = "") -> Area:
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
			if valid_on(record, on_date):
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


## Institutions the scenario itself adds to its area (P-039): fictional
## opening hours and kind for a building whose business the area's data
## does not document. The area's own records are left as they are (D-023);
## a scenario may not replace an institution the area documents.
static func _add_scenario_institutions(scenario_doc: Dictionary, area: Area, world: Dictionary) -> void:
	for record: Dictionary in scenario_doc["records"]:
		if record.get("type", "") != "institution":
			continue
		var building_id: String = str(record.get("building_id", ""))
		if not area.buildings.has(building_id):
			world["errors"].append("Institution %s is in unknown building %s." % [record.get("id", ""), building_id])
		elif area.institutions.has(building_id):
			world["errors"].append("Institution %s: the area already has an institution in %s." % [record.get("id", ""), building_id])
		elif str(record.get("kind", "")) == "" or not hours_are_valid(record.get("hours")):
			world["errors"].append("Institution %s needs a kind, and hours for weekday, saturday and sunday ([open, close] in minutes, or null)." % record.get("id", ""))
		else:
			area.add_record(record)


## Opening hours: for each kind of day, [open, close] in whole minutes after
## midnight with open before close, or null when closed.
static func hours_are_valid(hours: Variant) -> bool:
	if typeof(hours) != TYPE_DICTIONARY:
		return false
	for day_kind: String in ["weekday", "saturday", "sunday"]:
		if not (hours as Dictionary).has(day_kind):
			return false
		var day: Variant = hours[day_kind]
		if day == null:
			continue
		if typeof(day) != TYPE_ARRAY or (day as Array).size() != 2:
			return false
		if not (day[0] is int and day[1] is int) or int(day[0]) < 0 or int(day[1]) > 1440 or int(day[0]) >= int(day[1]):
			return false
	return true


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
		elif not _plan_fits(plans[plan_id], area.buildings[building_id]["footprint"]):
			world["errors"].append("Floor plan %s does not fit inside the footprint of %s." % [plan_id, building_id])
		else:
			area.set_interior(building_id, plans[plan_id])


## True if every room of a plan lies inside the footprint's bounding
## rectangle, measured from its low-x, low-y corner (footprints are
## rectangles, P-035). Compared in whole inches.
static func _plan_fits(plan: Dictionary, footprint: Array) -> bool:
	var low: Vector2i = Vector2i(int(footprint[0][0]), int(footprint[0][1]))
	var high: Vector2i = low
	for point: Array in footprint:
		low = Vector2i(mini(low.x, int(point[0])), mini(low.y, int(point[1])))
		high = Vector2i(maxi(high.x, int(point[0])), maxi(high.y, int(point[1])))
	for room: Dictionary in plan["rooms"]:
		var rect: Array = room["rect_ft"]
		var x0: int = roundi(float(rect[0]) * Area.INCHES_PER_FOOT)
		var y0: int = roundi(float(rect[1]) * Area.INCHES_PER_FOOT)
		var x1: int = x0 + roundi(float(rect[2]) * Area.INCHES_PER_FOOT)
		var y1: int = y0 + roundi(float(rect[3]) * Area.INCHES_PER_FOOT)
		if x0 < 0 or y0 < 0 or x1 > high.x - low.x or y1 > high.y - low.y:
			return false
	return true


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
	for job: Dictionary in world["jobs"].values():
		if not world["schedules"].has(job["schedule_id"]):
			world["errors"].append("Job %s has unknown schedule %s." % [job["id"], job["schedule_id"]])
	var partners: Dictionary = {}
	for person: Dictionary in world["persons"]:
		if str(person.get("partner_id", "")) != "":
			partners[person["id"]] = person["partner_id"]
	for person_id: String in partners:
		if partners.get(partners[person_id], "") != person_id:
			world["errors"].append("Person %s has a partner who does not have them." % person_id)
	var main_id: String = str(world["scenario"].get("main_character_id", ""))
	var main_found: bool = main_id == ""
	for person: Dictionary in world["persons"]:
		if person["id"] == main_id:
			for household: Dictionary in world["households"]:
				main_found = main_found or (household["id"] == person["household_id"] and household.get("player_controlled", false))
		if person.get("job_id", "") != "" and not world["jobs"].has(person["job_id"]):
			world["errors"].append("Person %s has unknown job %s." % [person["id"], person["job_id"]])
		if not household_ids.has(person["household_id"]):
			world["errors"].append("Person %s belongs to unknown household %s." % [person["id"], person["household_id"]])
		if person.get("workplace_id", "") != "" and not area.buildings.has(person["workplace_id"]):
			world["errors"].append("Person %s works in unknown building %s." % [person["id"], person["workplace_id"]])
		if not (person.get("daily_wage_cents", 0) is int) or int(person.get("daily_wage_cents", 0)) < 0:
			world["errors"].append("Person %s needs daily_wage_cents as a whole number, zero or more." % person["id"])
		if not world["schedules"].has(person["schedule_id"]):
			world["errors"].append("Person %s has unknown schedule %s." % [person["id"], person["schedule_id"]])
	if not main_found:
		world["errors"].append("The main character %s is not in the player's household." % main_id)
