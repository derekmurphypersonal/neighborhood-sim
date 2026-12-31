extends Node2D
## The game's main scene: the way through it. The title screen, creating a
## character and family, starting, saving and loading games, the menu, the
## settings and help over whatever is on screen, full screen and pictures.
## One game on screen is a play_screen.gd; all rules live in res://sim
## (docs/ARCHITECTURE.md, section 3).
##
##   -- --scenario <id>        the game New game starts (Fixture Street stays
##                             for development: fixture_street_spring_1950)
##   -- --self-check           plays through real clicks and reports (self_check.gd)
##   -- --screenshot <file>    a picture of a moment, then quits (screenshots.gd)

const Simulation := preload("res://sim/simulation.gd")
const Family := preload("res://sim/family.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const MainCharacter := preload("res://sim/systems/main_character.gd")
const PlayScreen := preload("res://view/play_screen.gd")
const CreateFamily := preload("res://view/create_family.gd")
const TitleScreen := preload("res://view/title_screen.gd")
const SettingsSheet := preload("res://view/settings_sheet.gd")
const HelpSheet := preload("res://view/help_sheet.gd")
const MenuCard := preload("res://view/menu_card.gd")
const GameSettings := preload("res://view/game_settings.gd")
const SavedGame := preload("res://view/saved_game.gd")
const Sounds := preload("res://view/sounds.gd")
const Look := preload("res://view/look.gd")
const Describe := preload("res://view/describe.gd")
const SelfCheck := preload("res://view/self_check.gd")
const Screenshots := preload("res://view/screenshots.gd")

const DEFAULT_SCENARIO: String = "maynard_street_spring_1950"
const WINDOW_TITLE: String = "The Neighborhood (working title)"
const MIN_WINDOW_SIZE: Vector2i = Vector2i(960, 540)
## Fades between the title, the creation screen and the game, in real seconds.
const FADE_OUT_SECONDS: float = 0.45
const FADE_IN_SECONDS: float = 0.7
## Pictures taken with F12 go here, in the per-user data folder.
const PICTURES_DIR: String = "user://screenshots"
const FLASH_SECONDS: float = 0.45
## The in-game menu's buttons, in order.
const MENU_BUTTONS: Array[String] = ["Resume", "Save game", "Load game", "Settings", "How to play", "Main menu"]

## The scenario a new game starts. A saved game is always loaded with the
## scenario it records.
var scenario_id: String = DEFAULT_SCENARIO
var settings: GameSettings = GameSettings.new()
var saved_game: SavedGame = SavedGame.new()
var sounds: Sounds
## The game on screen, or null.
var screen: PlayScreen
var title: TitleScreen
var creation: CreateFamily
var settings_sheet: SettingsSheet
var help_sheet: HelpSheet
## True while a fade is running.
var busy: bool = false

var _front: CanvasLayer
var _fader: ColorRect
var _flash: ColorRect
## The street as it was when the menu was opened, for the saved game's
## picture (the menu itself would cover it by the time Save is pressed).
var _menu_picture: Image
## Whether the clock was stopped because the window went to the background.
var _in_background: bool = false


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find("--scenario")
	if at >= 0 and at + 1 < args.size():
		scenario_id = args[at + 1]
	saved_game.fallback_scenario = scenario_id
	var trial: bool = args.has("--self-check") or args.has("--screenshot")
	settings.kept = not trial
	saved_game.keeps_picture = not trial

	get_window().title = WINDOW_TITLE
	get_window().min_size = MIN_WINDOW_SIZE
	sounds = Sounds.new()
	sounds.silent = trial
	add_child(sounds)
	# Every button made from here on, by any screen, gets the click sound.
	get_tree().node_added.connect(sounds.watch_button)
	Look.measure(get_viewport())
	get_viewport().size_changed.connect(_on_window_changed)
	_build_front_layers()
	settings.load_file()
	if args.has("--large-text"):
		settings.values["large_text"] = true
	sounds.music_on = settings.values["music_on"]
	sounds.sound_on = settings.values["sound_on"]
	sounds.music_volume = settings.values["music_volume"]
	sounds.sound_volume = settings.values["sound_volume"]
	sounds.setup(not trial)
	_apply_window_mode()
	_apply_text_size()

	if args.has("--self-check"):
		var check: SelfCheck = SelfCheck.new()
		add_child(check)
		check.run(self)
	elif args.has("--screenshot"):
		var shots: Screenshots = Screenshots.new()
		add_child(shots)
		shots.run(self, args)
	else:
		show_title(true)


## The title, the settings and help sit above the game; the fader above
## everything.
func _build_front_layers() -> void:
	_front = CanvasLayer.new()
	_front.layer = 10
	add_child(_front)
	title = TitleScreen.new()
	title.visible = false
	title.new_game_requested.connect(new_game)
	title.continue_requested.connect(continue_game)
	title.settings_requested.connect(open_settings)
	title.help_requested.connect(open_help)
	title.quit_requested.connect(func() -> void: get_tree().quit())
	_front.add_child(title)
	settings_sheet = SettingsSheet.new()
	settings_sheet.changed.connect(_on_settings_changed)
	settings_sheet.closed.connect(_on_cover_closed)
	_front.add_child(settings_sheet)
	help_sheet = HelpSheet.new()
	help_sheet.closed.connect(_on_cover_closed)
	_front.add_child(help_sheet)

	var fade_layer: CanvasLayer = CanvasLayer.new()
	fade_layer.layer = 100
	add_child(fade_layer)
	_fader = _curtain(fade_layer, Color(0.03, 0.03, 0.05, 0.0))
	# The camera flash when a picture is saved.
	_flash = _curtain(fade_layer, Color(1, 1, 1, 0))


func _on_window_changed() -> void:
	Look.measure(get_viewport())
	title.fit()
	settings_sheet.fit()
	help_sheet.fit()


func _curtain(layer: CanvasLayer, color: Color) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.color = color
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	return rect


func _process(delta: float) -> void:
	sounds.follow(screen.simulation.clock.minute_of_day if screen != null else -1, delta, screen.rain_heard() if screen != null else 0.0)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or not event is InputEventKey or event.is_echo():
		return
	var key: Key = (event as InputEventKey).keycode
	match key:
		KEY_F11:
			_set_fullscreen(not bool(settings.values["fullscreen"]))
			return
		KEY_F12:
			save_picture()
			return
	if settings_sheet.is_open():
		if key == KEY_ESCAPE:
			settings_sheet.close()
		return
	if help_sheet.is_open():
		if key in [KEY_ESCAPE, KEY_H, KEY_F1]:
			help_sheet.close()
		return
	if busy or creation != null:
		return
	if key == KEY_H or key == KEY_F1:
		open_help()
		return
	if screen == null:
		return
	if screen.is_skipping():
		if key == KEY_ESCAPE or key == KEY_SPACE:
			screen.stop_skip()
		return
	match key:
		KEY_SPACE:
			screen.toggle_pause()
		KEY_1, KEY_2, KEY_3:
			screen.choose_speed(key - KEY_1 + 1)
		KEY_F:
			screen.world_view.follow_person(screen.main_id())
		KEY_M:
			sounds.set_music(not sounds.music_on)
			_keep_sound_settings()
		KEY_N:
			sounds.set_sound(not sounds.sound_on)
			_keep_sound_settings()
		KEY_ESCAPE:
			if not screen.escape():
				show_menu()


# --- Starting a game -----------------------------------------------------------

## New game from the title: create a character and family, where the scenario
## has a main character; Fixture Street starts at once.
func new_game() -> void:
	if busy:
		return
	var world: Dictionary = WorldLoader.load_world(scenario_id)
	if not world["errors"].is_empty():
		title.show_note("Could not load the scenario: " + " ".join(PackedStringArray(world["errors"])))
		return
	await _fade_through(func() -> void:
		title.visible = false
		if str(world["scenario"].get("main_character_id", "")) != "":
			_show_creation(world)
		else:
			start_game(world))


func _show_creation(world: Dictionary) -> void:
	creation = CreateFamily.new()
	creation.setup(world, int(Time.get_unix_time_from_system()) if settings.kept else 1950)
	creation.set_large_text(bool(settings.values["large_text"]))
	creation.finished.connect(func(family: Dictionary) -> void: _move_in(world, family))
	creation.cancelled.connect(func() -> void:
		if not busy:
			await _fade_through(func() -> void:
				_close_creation()
				show_title(false)))
	_front.add_child(creation)
	_front.move_child(creation, title.get_index() + 1)


func _close_creation() -> void:
	if creation != null:
		creation.queue_free()
	creation = null


func _move_in(world: Dictionary, family: Dictionary) -> void:
	if busy:
		return
	await _fade_through(func() -> void:
		_close_creation()
		start_game(Family.apply(world, family)))


## Puts a new game in this world on screen, waiting for the player. Each has
## days of its own (P-074); the self-check and the pictures have the scenario's.
func start_game(world: Dictionary) -> void:
	show_game(Simulation.new_game(world, randi_range(1, 2000000000) if settings.kept else int(world["scenario"].get("default_seed", 1))))


## Puts a simulation on screen: a new game, or one loaded from a save. One
## without a main character is given one, so that there is only one interface.
func show_game(simulation: Simulation) -> void:
	close_game()
	MainCharacter.adopt(simulation)
	screen = PlayScreen.new()
	add_child(screen)
	screen.setup(simulation)
	screen.menu_requested.connect(show_menu)
	screen.sound_wanted.connect(sounds.play)
	screen.world_view.label_mode = int(settings.values["street_labels"])
	screen.tips.setup(str(settings.values["tips_seen"]).split(",", false), bool(settings.values["show_tips"]))
	screen.tip_shown.connect(_on_tip_shown)


func close_game() -> void:
	if screen != null:
		screen.queue_free()
	screen = null
	_menu_picture = null


# --- The menu, saving and loading ------------------------------------------------

func show_menu(note: String = "") -> void:
	if not screen.sheet.is_open() and saved_game.keeps_picture:
		_menu_picture = await screen.picture(SavedGame.PICTURE_SIZE)
	var tips: Array[String] = [
		"Back to the game  (Esc)",
		"Keep the game exactly as it is now, in one saved game that is replaced each time",
		"Go back to the saved game; anything since then is lost",
		"Sound, text size and play",
		"The idea and the controls  (H or F1)",
		"Leave this game for the title screen",
	]
	var calls: Array[Callable] = [screen.sheet.close, save_game, load_game, open_settings, open_help, _confirm_main_menu]
	var actions: Array = []
	for index: int in MENU_BUTTONS.size():
		actions.append([MENU_BUTTONS[index], calls[index], tips[index]])
	var card: MenuCard = MenuCard.new()
	card.setup(actions, saved_game.preview(), note)
	screen.sheet.open("Menu", card, [], "")
	screen.buttons.show_open("menu")


## Returns "" or the reason the game could not be saved.
func save_game() -> String:
	var problem: String = saved_game.write(screen.simulation, _menu_picture)
	show_menu("Game saved." if problem == "" else "The game could not be saved: %s" % problem)
	return problem


## Returns "" or the reason the saved game could not be loaded; then the game
## in progress carries on untouched.
func load_game() -> String:
	var restored: Dictionary = saved_game.read()
	if not restored["ok"]:
		show_menu(restored["error"])
		return restored["error"]
	show_game(restored["simulation"])
	screen.welcome_back()
	return ""


## Continue from the title.
func continue_game() -> void:
	if busy:
		return
	var restored: Dictionary = saved_game.read()
	if not restored["ok"]:
		title.show_note(restored["error"])
		return
	await _fade_through(func() -> void:
		title.visible = false
		show_game(restored["simulation"])
		screen.welcome_back())


func _confirm_main_menu() -> void:
	var text: Label = Look.wrapped("This game will be closed. Anything since you last saved will be lost; Save game in the menu keeps it.", 15, 420.0, Look.PAPER)
	screen.sheet.open("Leave for the main menu?", text, [
		["Leave without saving", _go_to_title, "Back to the title screen"], ["Back to the menu", show_menu, ""],
	], "Keep playing")


func _go_to_title() -> void:
	if busy:
		return
	await _fade_through(func() -> void:
		close_game()
		show_title(false))


## Shows the title screen. The game, if any, has already been put away.
func show_title(fade_in: bool) -> void:
	title.visible = true
	title.show_note("")
	var world: Dictionary = WorldLoader.load_world(scenario_id)
	if world["errors"].is_empty():
		var place: Dictionary = _place_words(world)
		title.set_place(str(world["scenario"].get("title", "")).get_slice(" (", 0), place["note"], place["tooltip"], place["fictional"])
	else:
		title.set_place("", "", "", true)
	var preview: Dictionary = saved_game.preview()
	title.set_can_continue(preview["exists"], preview["text"] if preview["exists"] else "", preview["texture"])
	title.play_intro()
	if fade_in:
		_fader.color.a = 1.0
		_fade_to(0.0, FADE_IN_SECONDS * 1.4)


## describe.gd's words on the place a world is set in.
func _place_words(world: Dictionary) -> Dictionary:
	var home_id: String = ""
	for household: Dictionary in world["households"]:
		if household.get("player_controlled", false) == true:
			home_id = str(household["home_id"])
	return Describe.place(world["area"], home_id)


func _fade_to(alpha: float, seconds: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_fader, "color:a", alpha, seconds).set_trans(Tween.TRANS_SINE)
	await tween.finished


## Fades to dark, changes what is on screen, and fades back.
func _fade_through(change: Callable) -> void:
	busy = true
	await _fade_to(1.0, FADE_OUT_SECONDS)
	change.call()
	await _fade_to(0.0, FADE_IN_SECONDS)
	busy = false


# --- Settings and help --------------------------------------------------------------

func open_settings() -> void:
	settings.values["music_on"] = sounds.music_on
	settings.values["sound_on"] = sounds.sound_on
	sounds.play("sheet_open")
	_cover(true)
	settings_sheet.open(settings.values)


## "How to play", over whatever is on screen.
func open_help() -> void:
	if help_sheet.is_open():
		return
	var world: Dictionary = screen.simulation.world if screen != null else WorldLoader.load_world(scenario_id)
	var place: Dictionary = _place_words(world) if (world["errors"] as Array).is_empty() else {}
	help_sheet.set_place(place.get("help_badge", ""), place.get("help_heading", ""), place.get("help_text", ""))
	sounds.play("sheet_open")
	_cover(true)
	help_sheet.open()


## The clock stands still while settings or help cover the game.
func _cover(on: bool) -> void:
	if screen != null:
		screen.covered = on


func _on_cover_closed() -> void:
	sounds.play("sheet_close")
	_cover(settings_sheet.is_open() or help_sheet.is_open())


func _on_settings_changed(changed: Dictionary) -> void:
	# Turning a volume right down is the same as switching it off, and turning
	# it back up switches it on again.
	var music_was_audible: bool = sounds.music_volume > 0.0
	var sounds_were_audible: bool = sounds.sound_volume > 0.0
	sounds.music_volume = changed["music_volume"]
	sounds.sound_volume = changed["sound_volume"]
	if (sounds.music_volume > 0.0) != music_was_audible:
		sounds.set_music(sounds.music_volume > 0.0)
	if (sounds.sound_volume > 0.0) != sounds_were_audible:
		sounds.set_sound(sounds.sound_volume > 0.0)
	sounds.apply_volumes()
	if bool(changed["fullscreen"]) != bool(settings.values["fullscreen"]):
		_set_fullscreen(bool(changed["fullscreen"]))
	if bool(changed["show_tips"]) != bool(settings.values["show_tips"]):
		settings.values["show_tips"] = changed["show_tips"]
		if changed["show_tips"]:
			settings.values["tips_seen"] = ""  # switching tips back on shows them all again
		if screen != null:
			screen.tips.setup(str(settings.values["tips_seen"]).split(",", false), bool(changed["show_tips"]))
	for key: String in ["street_labels", "large_text", "pause_in_background"]:
		settings.values[key] = changed[key]
	if screen != null:
		screen.world_view.label_mode = int(settings.values["street_labels"])
	_apply_text_size()
	_keep_sound_settings()


func _keep_sound_settings() -> void:
	settings.values["music_on"] = sounds.music_on
	settings.values["sound_on"] = sounds.sound_on
	settings.values["music_volume"] = sounds.music_volume
	settings.values["sound_volume"] = sounds.sound_volume
	settings.save_file()


func _on_tip_shown(_tip_id: String) -> void:
	settings.values["tips_seen"] = ",".join(PackedStringArray(screen.tips.seen()))
	settings.save_file()


func _apply_text_size() -> void:
	var large: bool = bool(settings.values["large_text"])
	if screen != null:
		screen.set_large_text(large)
	Look.large_text = large
	settings_sheet.set_large_text(large)
	help_sheet.set_large_text(large)


func _set_fullscreen(on: bool) -> void:
	settings.values["fullscreen"] = on
	settings_sheet.show_fullscreen(on)
	_apply_window_mode()
	settings.save_file()


func _apply_window_mode() -> void:
	if not settings.kept:
		return
	var want: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if settings.values["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)


func _notification(what: int) -> void:
	# The self-check and screenshots run the same whatever the window does.
	if settings == null or not settings.kept:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		on_background(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		on_background(false)


## With "Pause in the background" on, time stands still while the window is
## not the one in use, and carries on at the same speed on return.
func on_background(away: bool) -> void:
	_in_background = away and bool(settings.values["pause_in_background"])
	if screen != null:
		screen.in_background = _in_background


## F12: saves a picture of the screen in the per-user folder, with a camera
## flash. Returns the file written, or "" if none was: the self-check and
## screenshot runs never write one.
func save_picture() -> String:
	if not settings.kept:
		return ""
	var stamp: String = Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "-")
	var path: String = PICTURES_DIR.path_join("neighborhood-%s.png" % stamp)
	DirAccess.make_dir_recursive_absolute(PICTURES_DIR)
	var image: Image = get_viewport().get_texture().get_image()
	var saved: bool = image != null and image.save_png(path) == OK
	if saved:
		_flash.color.a = 0.75
		create_tween().tween_property(_flash, "color:a", 0.0, FLASH_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		sounds.play("click")
	var note: String = "Picture saved to %s" % ProjectSettings.globalize_path(path) if saved else "The picture could not be saved."
	if screen != null:
		screen.notices.say(note)
	else:
		title.show_note(note)
	return path if saved else ""
