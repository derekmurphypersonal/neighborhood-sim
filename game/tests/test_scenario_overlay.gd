extends "res://tests/test_case.gd"
## How a scenario uses a researched area (P-038, P-039): only the records
## valid on its start date, and fictional institutions of its own laid over
## buildings whose business the record does not document. Reads the
## Maynard St. area on purpose: the tests are about that data's dates.

const Area := preload("res://sim/world/area.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const DataFiles := preload("res://sim/io/data_files.gd")

const AREA_PATH: String = "historical/areas/maynard_street"
const SPRING_1950: String = "1950-04-03"


func _record(valid: Dictionary) -> Dictionary:
	return {"id": "r", "valid": valid}


func test_validity_rule() -> void:
	check(WorldLoader.valid_on({"id": "r"}, SPRING_1950), "a record without dates is always there")
	check(WorldLoader.valid_on(_record({"from": "1950-01-01", "from_precision": "before_start", "to": null}), "") , "no date keeps everything")
	check(WorldLoader.valid_on(_record({"from": "1950-01-01", "from_precision": "before_start", "to": null}), SPRING_1950), "open-ended from before the start")
	check(not WorldLoader.valid_on(_record({"from": "1952-06-01", "from_precision": "exact", "to": null}), SPRING_1950), "not yet built")
	check(WorldLoader.valid_on(_record({"from": "1952-06-01", "from_precision": "exact", "to": null}), "1952-06-01"), "there from its first day")
	check(not WorldLoader.valid_on(_record({"from": "1950-01-01", "from_precision": "exact", "to": "1950-04-03", "to_precision": "exact"}), SPRING_1950), "gone on its end date")
	check(WorldLoader.valid_on(_record({"from": "1950-01-01", "from_precision": "exact", "to": "1950-04-04", "to_precision": "exact"}), SPRING_1950), "there the day before its end")
	check(not WorldLoader.valid_on(_record({"from": "1951-03-01", "from_precision": "between_sources", "to": null}), "1958-01-01"), "a start between two sources counts as not yet begun")
	check(WorldLoader.valid_on(_record({"from": "1950-01-01", "from_precision": "before_start", "to": "1951-03-01", "to_precision": "between_sources"}), "1958-01-01"), "an end between two sources counts as not yet ended")


func test_spring_1950_has_the_vacant_lots_and_not_no_63() -> void:
	var loaded: Dictionary = WorldLoader.load_area(AREA_PATH, SPRING_1950)
	check_eq(loaded["errors"], [], "loads cleanly on the start date")
	var area: Area = loaded["area"]
	check(not area.buildings.has("bd_maynard_s03_s04_dwelling_63"), "No. 63 is not yet on the map")
	check(not area.lots.has("pc_maynard_s03_s04_1957"), "nor its 1957 lot")
	check(area.lots.has("pc_maynard_s03") and area.lots.has("pc_maynard_s04"), "the two vacant lots are there")
	check(area.buildings.has("bd_maynard_n06_garage"), "the garage on the lot marked \"A1\" is there")
	check_eq(area.buildings.size(), 24, "24 of the 25 buildings")
	var everything: Area = WorldLoader.load_area(AREA_PATH)["area"]
	check_eq(everything.buildings.size(), 25, "without a date, every record loads")


func test_building_facts_are_kept_for_the_page() -> void:
	var area: Area = WorldLoader.load_area(AREA_PATH, SPRING_1950)["area"]
	var house: Dictionary = area.buildings["bd_maynard_s08_dwelling"]
	check(house["half_story"], "a 1\u00bd-story house keeps its half story")
	check_eq(house["stories"], 1, "whole stories as stored")
	check_eq(house["stories_as_printed"], "1\u00bd", "and as printed")
	check_eq(house["construction"], "frame", "construction")
	check_eq(house["roof"], "composition", "roof")
	check(house["field_provenance"].has("footprint"), "field-level provenance is kept")
	check_eq(house["field_provenance"]["valid"]["status"], "hypothesis", "presence in 1950 is a hypothesis")


func _scenario_doc(records: Array) -> Dictionary:
	return {"layer": "fiction", "records": records}


func _store_record(building_id: String, hours: Variant) -> Dictionary:
	return {"id": "test_in", "type": "institution", "building_id": building_id, "name": "Test store", "kind": "store",
		"hours": hours, "provenance": {"status": "fictional"}}


func test_a_scenario_adds_a_fictional_institution() -> void:
	var area: Area = WorldLoader.load_area(AREA_PATH, SPRING_1950)["area"]
	check(area.institutions.is_empty(), "the historical area documents no institution")
	var world: Dictionary = {"errors": []}
	var hours: Dictionary = {"weekday": [480, 1080], "saturday": [480, 1020], "sunday": null}
	WorldLoader._add_scenario_institutions(_scenario_doc([_store_record("bd_oliver_178_store", hours)]), area, world)
	check_eq(world["errors"], [], "accepted")
	check(area.is_institution("bd_oliver_178_store"), "the store is now enterable")
	check_eq(area.institutions["bd_oliver_178_store"]["provenance"]["status"], "fictional", "and its record is fiction")
	check_eq(area.institution_of_kind("store"), "bd_oliver_178_store", "found by kind")
	check_eq(area.buildings["bd_oliver_178_store"]["provenance"]["status"], "verified", "the building record itself is unchanged")
	WorldLoader._add_scenario_institutions(_scenario_doc([_store_record("bd_oliver_178_store", hours)]), area, world)
	check_eq(world["errors"].size(), 1, "a second institution in the same building is refused")


func test_bad_scenario_institutions_are_reported() -> void:
	var area: Area = WorldLoader.load_area(AREA_PATH, SPRING_1950)["area"]
	var world: Dictionary = {"errors": []}
	var hours: Dictionary = {"weekday": [480, 1080], "saturday": null, "sunday": null}
	WorldLoader._add_scenario_institutions(_scenario_doc([_store_record("bd_nowhere", hours)]), area, world)
	check_eq(world["errors"].size(), 1, "unknown building")
	WorldLoader._add_scenario_institutions(_scenario_doc([_store_record("bd_oliver_178_store", {"weekday": [1080, 480], "saturday": null, "sunday": null})]), area, world)
	check_eq(world["errors"].size(), 2, "hours that close before they open")
	WorldLoader._add_scenario_institutions(_scenario_doc([_store_record("bd_oliver_178_store", {"weekday": [480, 1080]})]), area, world)
	check_eq(world["errors"].size(), 3, "a missing kind of day")
	check(area.institutions.is_empty(), "nothing bad was added")


func _plans() -> Dictionary:
	var plans: Dictionary = {}
	var doc: Dictionary = DataFiles.read_json(DataFiles.data_root().path_join("fiction/interiors/floor_plans.json"))
	for record: Dictionary in doc["records"]:
		plans[record["id"]] = record
	return plans


func test_floor_plans_fit_the_measured_footprints() -> void:
	var plans: Dictionary = _plans()
	var area: Area = WorldLoader.load_area(AREA_PATH, SPRING_1950)["area"]
	for plan_id: String in ["fp_house_20x22_front_ymax", "fp_house_20x22_front_ymin", "fp_house_24x28_front_ymax", "fp_store_32x21_front_xmax"]:
		check(plans.has(plan_id), "%s exists" % plan_id)
		check_eq(plans[plan_id]["provenance"]["status"], "fictional", "%s is fictional" % plan_id)
	var dwellings: int = 0
	for building_id: String in area.sorted_building_ids():
		if area.buildings[building_id]["building_type"] != "dwelling":
			continue
		dwellings += 1
		var footprint: Array = area.buildings[building_id]["footprint"]
		check(WorldLoader._plan_fits(plans["fp_house_20x22_front_ymax"], footprint), "the small plan fits %s" % building_id)
		check(WorldLoader._plan_fits(plans["fp_house_20x22_front_ymin"], footprint), "and turned about, too (%s)" % building_id)
	check_eq(dwellings, 15, "fifteen dwellings in spring 1950")
	check(WorldLoader._plan_fits(plans["fp_house_24x28_front_ymax"], area.buildings["bd_maynard_n05_dwelling"]["footprint"]), "the larger plan fits 60 Maynard St.")
	check(WorldLoader._plan_fits(plans["fp_store_32x21_front_xmax"], area.buildings["bd_oliver_178_store"]["footprint"]), "the store plan fits the store")
	check(not WorldLoader._plan_fits(plans["fp_small_house_30x40"], area.buildings["bd_maynard_n05_dwelling"]["footprint"]), "the fixture's 30 by 40 ft plan does not")
