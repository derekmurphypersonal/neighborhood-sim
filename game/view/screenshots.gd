extends "res://view/hands.gd"
## Development aid: a picture of a moment in a new game, then quits.
##   godot --path game -- --screenshot <file> [--scenario <id>] [--minutes <n>]
##       [--show <what>] [--zoom <n>] [--look <building>] [--large-text]
## --show: title, create, home, family, neighbors, news, week, menu,
## settings, help, you, person or building (their pages).

const Choices := preload("res://view/action_choices.gd")
const People := preload("res://view/people.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")

var _args: PackedStringArray


func run(main: Node, args: PackedStringArray) -> void:
	_args = args
	var show: String = _option("--show")
	if show == "title":
		main.show_title(false)
		await seconds(3.2)
		await _finish()
		return
	var world: Dictionary = WorldLoader.load_world(main.scenario_id)
	if not world["errors"].is_empty():
		push_error("Could not load the scenario: " + " ".join(PackedStringArray(world["errors"])))
		get_tree().quit(1)
		return
	if show == "create":
		main._show_creation(world)
		await seconds(1.0)
		await _finish()
		return
	main.start_game(world)
	await frames(3)
	var minutes: int = _option("--minutes").to_int()
	if minutes > 0:
		main.screen.waiting = false
		main.screen.simulation.advance_minutes(maxi(minutes - 3, 0))
		main.screen.advance(mini(minutes, 3))
		main.screen.ask_card.close()
	if _option("--look") != "":
		main.screen.find("building", _option("--look"))
	if _option("--zoom") != "":
		main.screen.world_view.set_zoom(_option("--zoom").to_float())
	match show:
		"home", "family", "neighbors", "news":
			if main.screen.open_panel() != show:
				main.screen.press(show)
		"week", "menu":
			main.screen.press(show)
		"settings":
			main.open_settings()
		"help":
			main.open_help()
		"you":
			main.screen.open_menu("person", main.screen.main_id(), Vector2(340, 560))
		"person":
			var known: Array[String] = People.met(main.screen.simulation)
			main.screen.show_person(known[0] if not known.is_empty() else main.screen.main_id())
		"building":
			main.screen.show_building(Choices.home_of(main.screen.simulation))
	await seconds(1.2)
	await _finish()


func _option(name_of: String) -> String:
	var at: int = _args.find(name_of)
	return _args[at + 1] if at >= 0 and at + 1 < _args.size() else ""


func _finish() -> void:
	await picture(_option("--screenshot"))
	get_tree().quit()
