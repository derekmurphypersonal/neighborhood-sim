extends SceneTree
## Validates every file under data/ against the provenance and layer rules,
## and checks that each scenario, and each researched area, loads.
##
##   godot --headless --path game --script res://tools/validate_data.gd

const DataValidator := preload("res://sim/io/data_validator.gd")
const DataFiles := preload("res://sim/io/data_files.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")

const HISTORICAL_AREAS_DIR: String = "historical/areas"


func _init() -> void:
	var errors: Array[String] = DataValidator.validate_repository()
	for path: String in DataFiles.list_files(DataFiles.data_root().path_join(WorldLoader.SCENARIO_DIR), "json"):
		for error: String in WorldLoader.load_world(path.get_file().get_basename())["errors"]:
			errors.append("%s: %s" % [path.get_file(), error])
	var areas_dir: String = DataFiles.data_root().path_join(HISTORICAL_AREAS_DIR)
	for area_name: String in DirAccess.get_directories_at(areas_dir):
		for error: String in WorldLoader.load_area(HISTORICAL_AREAS_DIR.path_join(area_name))["errors"]:
			errors.append("%s: %s" % [area_name, error])
	for error: String in errors:
		print("ERROR  " + error)
	print("Data validation: %d error(s)." % errors.size())
	quit(0 if errors.is_empty() else 1)
