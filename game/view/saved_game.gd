extends RefCounted
## The one saved game (D-055): writing and loading it, what the title and the
## menu say about it, and the small picture of the street kept beside it.
## The saving itself is sim/io/save_game.gd (D-047). Where saves belong in an
## exported build is still open (Q-016); for now it is the per-user folder.

const Simulation := preload("res://sim/simulation.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const Describe := preload("res://view/describe.gd")

## The picture's size in pixels.
const PICTURE_SIZE: Vector2i = Vector2i(320, 216)

var path: String = "user://saved_game.json"
## The scenario to try a save in when its file does not say which.
var fallback_scenario: String = ""
## False in the self-check and for screenshots: no picture is written.
var keeps_picture: bool = true


## Saves the game. Returns "" or the reason it could not be saved. picture
## is the street as it was, or null.
func write(simulation: Simulation, picture: Image) -> String:
	_keep_the_last()
	var problem: String = SaveGame.write_file(path, SaveGame.to_text(simulation))
	if problem == "" and keeps_picture:
		if picture == null or picture.save_png(picture_path()) != OK:
			# Better no picture than one of another moment.
			if FileAccess.file_exists(picture_path()):
				DirAccess.remove_absolute(picture_path())
	return problem


## The save before the last, beside it: saved_game.before.json (D-127).
func backup_path() -> String:
	return path.get_basename() + ".before.json"


## Sets aside the save about to be replaced, if it is a good one.
func _keep_the_last() -> void:
	var last: Dictionary = SaveGame.read_file(path)
	if last["ok"] and SaveGame.parse(last["text"])["ok"]:
		SaveGame.write_file(backup_path(), last["text"])


## The text of the saved game: the last one, or the one before it if the last
## cannot be read. {ok, error, text}.
func _best() -> Dictionary:
	var last: Dictionary = SaveGame.read_file(path)
	if not last["ok"] or SaveGame.parse(last["text"])["ok"]:
		return last
	var before: Dictionary = SaveGame.read_file(backup_path())
	return before if before["ok"] and SaveGame.parse(before["text"])["ok"] else last


## {ok, error, simulation, ...} (SaveGame.restore): the saved game, or why it
## cannot be loaded.
func read() -> Dictionary:
	var saved: Dictionary = _best()
	if not saved["ok"]:
		return {"ok": false, "error": "There is no saved game to load.", "simulation": null}
	var restored: Dictionary = SaveGame.restore(saved["text"], _world_for(saved["text"]))
	if not restored["ok"]:
		restored["error"] = "The saved game could not be loaded: %s" % restored["error"]
	return restored


## The saved game, for the menu and the title: whether there is one, whose it
## is and the day and time in the game, a line of detail, and its picture
## (null if there is none).
func preview() -> Dictionary:
	var shown: Dictionary = {"exists": false, "text": "There is no saved game yet.", "detail": "Save game keeps the game as it is now.", "texture": null}
	var saved: Dictionary = _best()
	if not saved["ok"]:
		return shown
	shown["exists"] = true
	var parsed: Dictionary = SaveGame.parse(saved["text"])
	if not parsed["ok"]:
		shown["text"] = "The saved game cannot be read."
		shown["detail"] = str(parsed["error"])
		return shown
	var game: Dictionary = parsed["document"]["simulation"]
	var me: Dictionary = game["state"]["people"].get(str(game["state"].get("main_character_id", "")), {})
	var whose: String = "%s %s, " % [me.get("given_name", ""), me.get("family_name", "")] if not me.is_empty() else ""
	shown["text"] = whose + Describe.moment(int(game["clock"].get("day_index", 0)), int(game["clock"].get("minute_of_day", 0)))
	shown["detail"] = "Save game replaces it; Load game goes back to it."
	shown["texture"] = _picture()
	return shown


## The picture sits beside the saved game: user://saved_game.png.
func picture_path() -> String:
	return path.get_basename() + ".png"


## The picture, if there is one at least as new as the saved game (an older
## one would show another moment).
func _picture() -> Texture2D:
	if not FileAccess.file_exists(picture_path()) or FileAccess.get_modified_time(picture_path()) < FileAccess.get_modified_time(path):
		return null
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(picture_path()))
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)


## The world a saved game was made in: the scenario its file records, or the
## fallback if the file does not say (SaveGame.restore then gives the reason
## it cannot be loaded).
func _world_for(text: String) -> Dictionary:
	var parsed: Dictionary = SaveGame.parse(text)
	var scenario: String = fallback_scenario
	if parsed["ok"]:
		scenario = str(parsed["document"].get("scenario_id", fallback_scenario))
	var world: Dictionary = WorldLoader.load_world(scenario)
	if not world["errors"].is_empty() and scenario != fallback_scenario:
		return WorldLoader.load_world(fallback_scenario)
	return world
