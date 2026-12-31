extends "res://tests/test_case.gd"
## Saved games of any age load and play on (D-127, P-073). The files in
## tests/saves/ were written by the game as it was on the day in their names.
## Add one from the game as it is now at each release; never change one.

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const Describe := preload("res://view/describe.gd")
const SavedGame := preload("res://view/saved_game.gd")

const FOLDER: String = "res://tests/saves"
const MAYNARD: String = "maynard_street_spring_1950"


func _names() -> Array[String]:
	var found: Array[String] = []
	for file_name: String in DirAccess.get_files_at(FOLDER):
		if file_name.ends_with(".json.gz"):
			found.append(file_name)
	found.sort()
	return found


func _text(file_name: String) -> String:
	return FileAccess.get_file_as_bytes(FOLDER.path_join(file_name)).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()


var _worlds: Dictionary = {}
var _last: Dictionary = {}


func _world_of(document: Dictionary) -> Dictionary:
	var id: String = document["scenario_id"]
	if not _worlds.has(id):
		_worlds[id] = WorldLoader.load_world(id)
	return _worlds[id]


## The newest of them, afresh each time.
func _latest() -> Dictionary:
	if _last.is_empty():
		_last = SaveGame.parse(_text(_names()[-1]))["document"]
	return _last.duplicate(true)


## Loads a save and lives on in it for a while; everything in it can be told.
func _plays_on(document: Dictionary, minutes: int, name: String) -> Simulation:
	var restored: Dictionary = SaveGame.restore(JSON.stringify(document), _world_of(document))
	check(restored["ok"], "%s loads (%s)" % [name, restored["error"]])
	if not restored["ok"]:
		return null
	var sim: Simulation = restored["simulation"]
	var start: int = sim.clock.abs_minute()
	sim.advance_minutes(minutes)
	check_eq(sim.clock.abs_minute(), start + minutes, "%s goes on" % name)
	for entry: Dictionary in sim.state.event_log:
		if Describe.event(sim, entry) == "" and not ["main_did", "eclipse"].has(entry["type"]):
			check(false, "%s: cannot tell of %s" % [name, entry["type"]])
	for person: Dictionary in sim.state.people.values():
		Describe.activity(sim, person)
	check(not SaveGame.contains_float(sim.to_save()), "%s still holds only whole numbers" % name)
	var again: Dictionary = SaveGame.restore(SaveGame.to_text(sim), _world_of(document))
	check(again["ok"] and (again["simulation"] as Simulation).state_hash() == sim.state_hash(), "%s saves and loads exactly from then on" % name)
	return sim


func test_every_save_there_has_been_loads_and_plays_on() -> void:
	check(_names().size() >= 10, "there are old saves to try")
	for file_name: String in _names():
		var document: Dictionary = SaveGame.parse(_text(file_name))["document"]
		var people: int = document["simulation"]["state"]["people"].size()
		var funds: Dictionary = {}
		for household_id: String in document["simulation"]["state"]["households"]:
			funds[household_id] = document["simulation"]["state"]["households"][household_id]["funds_cents"]
		var restored: Dictionary = SaveGame.restore(_text(file_name), _world_of(document))
		check(restored["ok"], "%s loads" % file_name)
		var sim: Simulation = restored["simulation"]
		check_eq(sim.state.people.size(), people, "%s: nobody is lost" % file_name)
		check_eq(restored["mended"], [] as Array[String], "%s: nothing had to be let go" % file_name)
		for household_id: String in funds:
			check_eq(sim.state.households[household_id]["funds_cents"], funds[household_id], "%s: nor any money" % file_name)
		_plays_on(document, 2 * 1440, file_name)


func test_a_save_of_this_version_comes_out_as_it_went_in() -> void:
	var world: Dictionary = WorldLoader.load_world(MAYNARD)
	var sim: Simulation = Simulation.new_game(world, 7)
	for part: int in 8:
		sim.advance_minutes(1700)
		var restored: Dictionary = SaveGame.restore(SaveGame.to_text(sim), WorldLoader.load_world(MAYNARD))
		check_eq((restored["simulation"] as Simulation).state_hash(), sim.state_hash(), "nothing is changed by mending, part %d" % part)
		check_eq(restored["mended"], [] as Array[String], "and nothing is let go")


func test_the_version_written_in_a_save_does_not_matter() -> void:
	for version: Variant in [0, 2, 999, "later", null]:
		var document: Dictionary = _latest()
		document["format_version"] = version
		_plays_on(document, 60, "a save of format %s" % str(version))
	var bare: Dictionary = _latest()
	for part: String in ["format_version", "engine_version", "fingerprints"]:
		bare.erase(part)
	_plays_on(bare, 60, "a save that does not say what wrote it")


## Leaves out, one at a time, everything a save could lack.
func test_whatever_is_missing_is_filled_in() -> void:
	for part: String in ["clock", "rng"]:
		var document: Dictionary = _latest()
		document["simulation"].erase(part)
		_plays_on(document, 200, "a save without its %s" % part)
	for part: String in _latest()["simulation"]["state"]:
		if ["people", "households"].has(part):
			continue
		var document: Dictionary = _latest()
		document["simulation"]["state"].erase(part)
		_plays_on(document, 200, "a save without %s" % part)
	for part: String in ["life", "friends", "family", "things", "street", "goings"]:
		for field: String in _latest()["simulation"]["state"].get(part, {}):
			var document: Dictionary = _latest()
			document["simulation"]["state"][part].erase(field)
			_plays_on(document, 60, "a save without %s.%s" % [part, field])


func test_whatever_people_and_households_lack_is_filled_in() -> void:
	for group: String in ["people", "households", "relationships"]:
		var fields: Array = _latest()["simulation"]["state"][group].values()[0].keys()
		for field: String in fields:
			var document: Dictionary = _latest()
			for record: Dictionary in document["simulation"]["state"][group].values():
				record.erase(field)
			_plays_on(document, 60, "a save whose %s have no %s" % [group, field])


func test_what_a_newer_game_wrote_is_kept() -> void:
	var document: Dictionary = _latest()
	var state: Dictionary = document["simulation"]["state"]
	state["pets"] = {"a_dog": {"name": "Rex"}}
	var someone: String = state["people"].keys()[0]
	state["people"][someone]["hat"] = "a green one"
	state["people"][someone]["action"] = {"kind": "fly_a_balloon", "where": "inside"}
	state["event_log"].append({"id": 999999, "day": 1, "minute": 1, "importance": 1, "type": "eclipse", "person_id": someone})
	var sim: Simulation = _plays_on(document, 200, "a save from a newer game")
	check_eq(sim.to_save()["state"]["pets"], {"a_dog": {"name": "Rex"}}, "a part this game does not know is kept")
	check_eq(sim.state.people[someone]["hat"], "a green one", "and so is a field")


func test_what_is_no_longer_in_the_game_is_let_go() -> void:
	var document: Dictionary = _latest()
	var state: Dictionary = document["simulation"]["state"]
	var ids: Array = state["people"].keys()
	var me: String = state["main_character_id"]
	var home: String = state["people"][me]["household_id"]
	state["people"][ids[2]]["job_id"] = "job_lamplighter"
	state["people"][ids[2]]["schedule_id"] = "sch_lamplighter"
	state["people"][ids[3]]["place_id"] = "a_house_pulled_down"
	state["people"][ids[3]]["at"] = "inside"
	for household_id: String in state["households"]:
		if household_id != home:
			state["households"][household_id]["home_id"] = "a_house_pulled_down"
			break
	state["life"]["choice"] = {"kind": "happening", "day": 1, "person_id": me, "other_id": "", "options": ["a", "b"], "default": "b", "happening_id": "hap_forgotten"}
	state["things"] = {"owned": ["thing_forgotten"], "goal": "thing_forgotten", "saved_cents": 500, "since": 0}
	var before: int = state["households"][home]["funds_cents"]
	var restored: Dictionary = SaveGame.restore(JSON.stringify(document), _world_of(document))
	check(restored["ok"] and not (restored["mended"] as Array).is_empty(), "it loads, and says what was let go")
	check_eq((restored["simulation"] as Simulation).state.households[home]["funds_cents"], before + 500, "money put by for something gone is given back")
	check_eq((restored["simulation"] as Simulation).state.life["choice"], {}, "a question that is gone is not asked")
	_plays_on(document, 1500, "a save with things that are gone")


func test_a_scenario_may_be_renamed() -> void:
	var document: Dictionary = _latest()
	document["scenario_id"] = "what_it_was_called_before"
	var restored: Dictionary = SaveGame.restore(JSON.stringify(document), WorldLoader.load_world(MAYNARD))
	check(restored["ok"], "the same street under another name")


func test_the_save_before_is_kept_and_used_if_the_last_is_spoiled() -> void:
	var folder: String = OS.get_cache_dir().path_join("neighborhood_old_saves_%d" % OS.get_process_id())
	var saved: SavedGame = SavedGame.new()
	saved.path = folder.path_join("saved_game.json")
	saved.keeps_picture = false
	saved.fallback_scenario = MAYNARD
	var sim: Simulation = Simulation.new_game(WorldLoader.load_world(MAYNARD), 3)
	check_eq(saved.write(sim, null), "", "a game is saved")
	var first: String = sim.state_hash()
	sim.advance_minutes(30)
	check_eq(saved.write(sim, null), "", "and saved again")
	check_eq((saved.read()["simulation"] as Simulation).state_hash(), sim.state_hash(), "the last is what loads")
	var file: FileAccess = FileAccess.open(saved.path, FileAccess.WRITE)
	file.store_string("{\"half a sa")
	file.close()
	var restored: Dictionary = saved.read()
	check(restored["ok"], "a spoiled save does not lose the game")
	check_eq((restored["simulation"] as Simulation).state_hash(), first, "the one before it loads")
	check(saved.preview()["exists"] and not str(saved.preview()["text"]).contains("cannot"), "and the title says whose it is")
	for file_name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file_name))
	DirAccess.remove_absolute(folder)
