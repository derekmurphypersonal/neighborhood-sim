extends "res://tests/test_case.gd"
## The researched Maynard Street area (D-039, D-069) loads through the same
## loader as the fixture, with the same record shapes. Data tests read real
## historical data on purpose: they are about that data.

const Area := preload("res://sim/world/area.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const DataFiles := preload("res://sim/io/data_files.gd")

const AREA_PATH: String = "historical/areas/maynard_street"


func _load() -> Dictionary:
	return WorldLoader.load_area(AREA_PATH)


func test_area_loads_without_errors() -> void:
	var loaded: Dictionary = _load()
	check_eq(loaded["errors"], [], "no loading errors")
	var area: Area = loaded["area"]
	check(not area.placeholder, "a researched area is not marked as a stand-in")
	check(area.display_name != "", "the area has a name")
	check_eq(area.streets.size(), 2, "the street and its cross street")
	check(area.exits.size() >= 1, "residents have a way off the map")
	check_eq(loaded["fingerprints"].size(), DataFiles.list_files(DataFiles.data_root().path_join(AREA_PATH), "json").size(), "every file is read and fingerprinted")


func test_every_building_has_a_lot_and_a_door() -> void:
	var area: Area = _load()["area"]
	check(area.buildings.size() > 0, "there are buildings")
	for building_id: String in area.sorted_building_ids():
		var building: Dictionary = area.buildings[building_id]
		check(area.lots.has(building["lot_id"]), "%s stands on a known lot" % building_id)
		var door: Array = area.door_of(building_id)
		var front: Array = area.front_of(building_id)
		check(door.size() == 2 and front.size() == 2, "%s gets a derived door and front" % building_id)
		check(door[0] is int and door[1] is int and front[0] is int and front[1] is int, "%s door and front are whole inches" % building_id)
		var centre: Vector2 = Vector2.ZERO
		var outline: PackedVector2Array = PackedVector2Array()
		for point: Array in building["footprint"]:
			centre += Vector2(point[0], point[1]) / float(building["footprint"].size())
		for point: Array in area.lots[building["lot_id"]]["boundary"]:
			outline.append(Vector2(point[0], point[1]))
		check(Geometry2D.is_point_in_polygon(centre, outline), "%s sits on its own lot" % building_id)


func test_fractional_feet_survive_loading() -> void:
	# The data is in feet to a tenth; loading must turn it into inches
	# without first rounding it to whole feet.
	var doc: Dictionary = DataFiles.read_json(DataFiles.data_root().path_join(AREA_PATH).path_join("buildings.json"))
	var area: Area = _load()["area"]
	var checked: int = 0
	for record: Dictionary in doc["records"]:
		var feet: Array = record["footprint"][0]
		var inches: Array = area.buildings[record["id"]]["footprint"][0]
		check_eq(inches, [roundi(float(feet[0]) * 12.0), roundi(float(feet[1]) * 12.0)], "%s corner in inches" % record["id"])
		checked += 1
	check(checked > 0, "buildings were compared")


func test_no_fixture_names_appear() -> void:
	for path: String in DataFiles.list_files(DataFiles.data_root().path_join(AREA_PATH), "json"):
		var text: String = DataFiles.read_text(path).to_lower()
		check(not text.contains("fixture"), "%s does not mention the fixture" % path.get_file())
		check(not text.contains("\"fx_"), "%s uses no fixture IDs" % path.get_file())


func test_historical_records_declare_their_layer_and_frame() -> void:
	var area_doc: Dictionary = DataFiles.read_json(DataFiles.data_root().path_join(AREA_PATH).path_join("area.json"))
	var area_records: Array = area_doc["records"].filter(func(r: Dictionary) -> bool: return r.get("type", "") == "area")
	check_eq(area_records.size(), 1, "one area record")
	var reference: Dictionary = area_records[0].get("coordinate_reference", {})
	for key: String in ["units", "origin", "x_axis", "y_axis", "scale"]:
		check(str(reference.get(key, "")) != "", "the coordinate reference states its %s" % key)
	for path: String in DataFiles.list_files(DataFiles.data_root().path_join(AREA_PATH), "json"):
		check_eq(DataFiles.read_json(path).get("layer", ""), "historical", "%s is historical-layer data" % path.get_file())
