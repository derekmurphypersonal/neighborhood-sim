extends Node2D
## The game's main scene. It shows the title screen, starts, saves and loads
## games, owns the simulation and advances it in step with real time, and
## runs the presentation around it: the street and HUD, menus, settings,
## sheets and pages, music and sounds, and the self-check and screenshot
## modes. All rules live in res://sim; this scene only reads state and gives
## orders (docs/ARCHITECTURE.md, section 3).
##
## It also watches for things worth pointing out (someone starting to talk,
## regard changing, payday, people leaving and returning) and tells the view
## and the audio players. None of that feeds back into the simulation.

const Simulation := preload("res://sim/simulation.gd")
const WorldLoader := preload("res://sim/io/world_loader.gd")
const Records := preload("res://sim/state/records.gd")
const WorldView := preload("res://view/world_view.gd")
const Hud := preload("res://view/hud.gd")
const Describe := preload("res://view/describe.gd")
const BuildingInfo := preload("res://sim/reports/building_info.gd")
const SaveGame := preload("res://sim/io/save_game.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const WeekSummary := preload("res://sim/reports/week_summary.gd")
const WeekGoals := preload("res://sim/reports/week_goals.gd")
const TitleScreen := preload("res://view/title_screen.gd")
const SettingsSheet := preload("res://view/settings_sheet.gd")
const ScreenFx := preload("res://view/screen_fx.gd")
const HelpSheet := preload("res://view/help_sheet.gd")
const FocusRing := preload("res://view/focus_ring.gd")
const MenuCard := preload("res://view/menu_card.gd")
const PersonPage := preload("res://view/person_page.gd")
const StoryCards := preload("res://view/story_cards.gd")
const WeekPaper := preload("res://view/week_paper.gd")

## The game New game starts. Fixture Street stays for development:
## `-- --scenario fixture_street_spring_1950` (also with --screenshot and
## --self-check).
const DEFAULT_SCENARIO: String = "maynard_street_spring_1950"
## Game minutes per real second for each speed setting.
const SPEEDS: Array[int] = [0, 1, 10, 60]
const MAX_TICKS_PER_FRAME: int = 240
## Two placeholder pieces: the waltz by day, the slower piece in the evening
## and overnight (and on the title screen). The evening piece comes in over
## 18:30 to 19:30 and goes out over 04:30 to 05:30 by the game clock; the
## change heard is never quicker than MUSIC_FADE_PER_SECOND, in real time,
## so it stays gentle at the fastest speed.
const MUSIC_FILE: String = "music_placeholder_waltz.ogg"
const MUSIC_EVENING_FILE: String = "music_placeholder_evening.ogg"
const MUSIC_VOLUME_DB: float = -14.0
const EVENING_IN_START: int = 1110
const EVENING_IN_END: int = 1170
const EVENING_OUT_START: int = 270
const EVENING_OUT_END: int = 330
const MUSIC_FADE_PER_SECOND: float = 0.25
## Short interface sounds: name, file, level. All go to the Sounds bus.
const SFX: Array[Array] = [
	["click", "ui_click.ogg", -13.0], ["hover", "ui_hover.ogg", -16.0],
	["sheet_open", "ui_sheet_open.ogg", -13.0], ["sheet_close", "ui_sheet_close.ogg", -14.0],
	["order", "ui_order.ogg", -12.0], ["door_open", "door_open.ogg", -11.0], ["door_close", "door_close.ogg", -11.0],
	["goal", "chime_goal.ogg", -9.0], ["payday", "chime_payday.ogg", -9.0],
]
## Buttons with this look also tick quietly when the pointer comes onto them.
const HOVER_SOUND_BUTTONS: String = "TitleButton"
const DOOR_GAP_MS: int = 250
const HOVER_GAP_MS: int = 70
const CHIME_VOLUME_DB: float = -9.0
const CHIME_GAP_MS: int = 450
## Outdoor ambience sits well under the music. The day bed is full from 06:30
## to 18:30; it crossfades to the night crickets over dusk (18:30 to 20:30)
## and back over dawn (04:30 to 06:30). Times are minutes after midnight.
const AMBIENCE_DAY_FILE: String = "ambience_day.ogg"
const AMBIENCE_NIGHT_FILE: String = "ambience_night.ogg"
const AMBIENCE_VOLUME_DB: float = -19.0
const DAWN_START: int = 270
const DAWN_END: int = 390
const DUSK_START: int = 1110
const DUSK_END: int = 1230
const SILENT_DB: float = -80.0
## Player settings (presentation only), kept between runs on this computer.
const SETTINGS_PATH: String = "user://settings.cfg"
const DEFAULT_SETTINGS: Dictionary = {
	"music_volume": 1.0, "sound_volume": 1.0, "fullscreen": false, "music_on": true, "sound_on": true,
	# First-time tips: whether to show them, and the ones already shown (comma-separated IDs from view/tips.gd).
	"show_tips": true, "tips_seen": "",
	# Display: street labels (world_view's LABELS_ values), the mini-map, and Large text.
	"label_mode": 0, "minimap": true, "large_text": false,
	# Stop the clock while the window is in the background.
	"pause_in_background": true,
	# Cards folded to their header in the normal view: the home cutaway and the things to try.
	"fold_interior": false, "fold_goals": false,
}
## What L says as it moves through the street label settings.
const LABEL_MODE_NAMES: Array[String] = ["Labels: everyone", "Labels: your household", "Labels: only on hover"]
## The end of the first week: a line over the week's paper inviting the
## player to keep going.
const FIRST_WEEK_LEAD: String = "The street carries on. A new week begins Monday."
const MUSIC_BUS: String = "Music"
const SOUNDS_BUS: String = "Sounds"
const WINDOW_TITLE: String = "The Neighborhood (working title)"
const MIN_WINDOW_SIZE: Vector2i = Vector2i(960, 540)
## Fades between the title and the game, in real seconds.
const FADE_OUT_SECONDS: float = 0.45
const FADE_IN_SECONDS: float = 0.7
## From this time of the evening the "night" tip may be shown (minutes after midnight).
const TIP_NIGHT_MINUTE: int = 22 * 60
## Pictures taken with F12 go here, in the per-user data folder.
const PICTURES_DIR: String = "user://screenshots"
const FLASH_SECONDS: float = 0.45
## The picture of the street kept beside the saved game (presentation only;
## the save file itself is unchanged), in pixels.
const THUMB_SIZE: Vector2i = Vector2i(320, 216)
## The in-game menu's buttons, in order (the self-check confirms them).
const MENU_BUTTONS: Array[String] = ["Resume", "Save game", "Load game", "Settings", "How to play", "Main menu"]
## The postcard view (V): the map fills the screen under a slim strip.
const POSTCARD_MAP_RECT: Rect2 = Rect2(0, 44, 1280, 676)
## Indoor activities not worth a note over the house.
const QUIET_INDOORS: Array[String] = ["At home", "Deciding what to do", "Heading home"]

## The one saved game. Where saves belong in an exported build is still an
## open question (Q-016); for now it is the per-user data folder.
var save_path: String = "user://saved_game.json"
## The scenario a new game starts (DEFAULT_SCENARIO unless --scenario names
## another). A saved game is always loaded with the scenario it records.
var scenario_id: String = DEFAULT_SCENARIO
var simulation: Simulation
var _layer: CanvasLayer
var world_view: WorldView
var hud: Hud
var speed_index: int = 1
var selected_id: String = ""
var music_on: bool = true
var sound_on: bool = true

var _pending_minutes: float = 0.0
var _screenshot_path: String = ""
var _screenshot_minutes: int = 0
var _screenshot_sheet: String = ""
var _screenshot_zoom: float = 1.0
## The feed filter to show in a screenshot ("--feed money"); "" for All.
var _screenshot_feed: String = ""
## A building to put in the middle of the map in a screenshot ("--look <id>").
var _screenshot_look: String = ""
var _music: AudioStreamPlayer
var _music_evening: AudioStreamPlayer
## How much of the evening piece is heard now, 0 to 1. Starts at 1: the title
## screen plays the evening piece.
var _music_mix: float = 1.0
## Interface sounds by name, and when each last played (for the gaps).
var _sfx: Dictionary = {}
var _sfx_last_ms: Dictionary = {}
var _chime_talk: AudioStreamPlayer
var _chime_notice: AudioStreamPlayer
var _ambience_day: AudioStreamPlayer
var _ambience_night: AudioStreamPlayer
var _last_chime_ms: int = 0
var _last_activity: Dictionary = {}
var _last_at: Dictionary = {}
var _last_funds: Dictionary = {}
var _seen_events: int = 0
## The Monday of the week now being played, for the end-of-week summary.
var _week_start: int = 0
## The week the goals were last worked out for, and each goal's status then,
## so that a goal is announced only when it becomes done during play.
var _goals_week: int = -1
var _goal_status: Dictionary = {}
## The speed to go back to when a sheet is closed.
var _speed_before_sheet: int = -1
## The day last announced with the ribbon at the top of the map.
var _banner_day: int = -1
## A new game shows its first day's ribbon once the welcome card is closed.
var _first_day_banner: bool = false

var _checking: bool = false
var _settings: Dictionary = DEFAULT_SETTINGS.duplicate()
var _fx: ScreenFx
var _title: TitleScreen
var _settings_sheet: SettingsSheet
var _help_sheet: HelpSheet
var _fader: ColorRect
var _flash: ColorRect
var _focus_ring: FocusRing
## The speed to go back to when the help sheet is closed (-1: none kept).
var _speed_before_help: int = -1
## The last thing the player asked to see on the street: [kind, id].
var _last_focus: Array = []
## True while a fade between the title and the game is running.
var _busy: bool = false
## The speed to go back to when the window comes back from the background
## (-1: the clock was not stopped for that).
var _speed_before_background: int = -1
## Whether the end-of-week paper has been shown in this run (the first one
## carries an invitation to keep going).
var _week_paper_seen: bool = false
## The street as it was when the menu was opened, for the saved game's
## picture (the menu itself would cover it by the time Save is pressed).
var _menu_snapshot: Image
## How each pair of the player's household and a neighbor stood when last
## looked at ("friends", "fallen" or ""), so a story card is shown only when
## that changes during play, never for what was already true at the start.
var _story_pairs: Dictionary = {}
## Whether the postcard view is showing (V).
var _postcard: bool = false
## The scenario's first day (-1 until first needed), for week numbers.
var _scenario_start: int = -1


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in args.size() - 1:
		if args[i] == "--screenshot":
			_screenshot_path = args[i + 1]
		if args[i] == "--show":
			_screenshot_sheet = args[i + 1]
		if args[i] == "--zoom" and args[i + 1].is_valid_float():
			_screenshot_zoom = args[i + 1].to_float()
		if args[i] == "--feed":
			_screenshot_feed = args[i + 1]
		if args[i] == "--minutes" and args[i + 1].is_valid_int():
			_screenshot_minutes = args[i + 1].to_int()
		if args[i] == "--scenario":
			scenario_id = args[i + 1]
		if args[i] == "--look":
			_screenshot_look = args[i + 1]
	_checking = args.has("--self-check")
	var trial: bool = _checking or _screenshot_path != ""
	# Screenshots in Large text; never saved (trial runs write no settings).
	if args.has("--large-text"):
		_settings["large_text"] = true

	get_window().title = WINDOW_TITLE
	get_window().min_size = MIN_WINDOW_SIZE
	# Every button made from here on, by any screen, gets the click sound.
	get_tree().node_added.connect(_on_node_added)
	_layer = CanvasLayer.new()
	add_child(_layer)
	_fx = ScreenFx.new()
	_layer.add_child(_fx)
	_build_front_layers()
	_apply_text_size()
	# The self-check and screenshots neither read nor write the player's
	# settings, so they behave the same on every computer.
	if not trial:
		_load_settings()
		_apply_window_settings()
		_apply_text_size()

	if _screenshot_path != "":
		if _screenshot_sheet == "title":
			_show_title(false)
		elif not _start_new_game():
			return
		_take_screenshot()
		return
	_setup_audio(not _checking)
	if _checking:
		sound_on = false  # the check confirms the audio loads; it does not play it
		if _start_new_game():
			_self_check()
	else:
		_show_title(true)


## The title screen and the settings sheet sit above the game; the fader
## above everything.
func _build_front_layers() -> void:
	var front: CanvasLayer = CanvasLayer.new()
	front.layer = 10
	add_child(front)
	_title = TitleScreen.new()
	_title.visible = false
	_title.new_game_requested.connect(_on_new_game)
	_title.continue_requested.connect(_on_continue)
	_title.settings_requested.connect(_open_settings)
	_title.quit_requested.connect(func() -> void: get_tree().quit())
	front.add_child(_title)
	_settings_sheet = SettingsSheet.new()
	_settings_sheet.changed.connect(_on_settings_changed)
	_settings_sheet.closed.connect(func() -> void: _sound("sheet_close"))
	front.add_child(_settings_sheet)
	_help_sheet = HelpSheet.new()
	_help_sheet.closed.connect(_on_help_closed)
	front.add_child(_help_sheet)
	_title.help_requested.connect(_open_help)

	var fade_layer: CanvasLayer = CanvasLayer.new()
	fade_layer.layer = 100
	add_child(fade_layer)
	_fader = ColorRect.new()
	_fader.color = Color(0.03, 0.03, 0.05, 0.0)
	_fader.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_fader)
	# The camera flash when a picture is saved.
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_flash)


## Makes a new game from the scenario and puts it on screen. Returns false
## (and says why on screen) if the scenario cannot be loaded.
func _start_new_game() -> bool:
	var world: Dictionary = WorldLoader.load_world(scenario_id)
	if not world["errors"].is_empty():
		var message: Label = Label.new()
		message.text = "Could not load the scenario:\n" + "\n".join(world["errors"])
		_layer.add_child(message)
		set_process(false)
		return false
	_show_simulation(Simulation.new_game(world, int(world["scenario"].get("default_seed", 1))))
	speed_index = 1
	return true


func _process(delta: float) -> void:
	_mix_music(delta)
	if world_view == null:
		return
	_pending_minutes += delta * SPEEDS[speed_index]
	var ticks: int = mini(int(_pending_minutes), MAX_TICKS_PER_FRAME)
	if ticks > 0:
		_pending_minutes -= ticks
		simulation.advance_minutes(ticks)
		world_view.after_ticks()
		_watch(true)
		var week_now: int = WeekSummary.week_start(simulation.clock.day_index)
		if week_now != _week_start:
			_show_week(_week_start, "The week that was", true)
			_week_start = week_now
		if simulation.clock.day_index != _banner_day:
			_banner_day = simulation.clock.day_index
			_fx.show_day(_banner_day)
		if simulation.clock.minute_of_day >= TIP_NIGHT_MINUTE:
			_tip("night")
	# How far into the current minute we are, for smooth walking.
	world_view.minute_fraction = clampf(_pending_minutes, 0.0, 1.0) if SPEEDS[speed_index] > 0 else 1.0
	world_view.selected_id = selected_id
	world_view.queue_redraw()
	hud.refresh(selected_id, speed_index, music_on, sound_on)
	_fx.set_paused(speed_index == 0)
	_mix_ambience()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or not event is InputEventKey or event.is_echo():
		return
	var key: Key = (event as InputEventKey).keycode
	if key == KEY_F11:
		_set_fullscreen(not bool(_settings["fullscreen"]))
		return
	if key == KEY_F12:
		_save_picture()
		return
	if _settings_sheet.is_open():
		if key == KEY_ESCAPE:
			_settings_sheet.close()
		return
	if _help_sheet.is_open():
		if key in [KEY_ESCAPE, KEY_H, KEY_F1]:
			_help_sheet.close()
		return
	if (key == KEY_H or key == KEY_F1) and not _busy:
		_open_help()
		return
	if world_view == null or _busy:
		return
	match key:
		KEY_SPACE:
			speed_index = 0 if speed_index != 0 else 1
		KEY_1:
			speed_index = 1
		KEY_2:
			speed_index = 2
		KEY_3:
			speed_index = 3
		KEY_M:
			_set_music(not music_on)
		KEY_N:
			_set_sound(not sound_on)
		KEY_TAB:
			_cycle_member(-1 if (event as InputEventKey).shift_pressed else 1)
		KEY_L:
			_cycle_labels()
		KEY_V:
			if not hud.sheet_is_open():
				_set_postcard(not _postcard)
		KEY_ESCAPE:
			if hud.sheet_is_open():
				hud.close_sheet()
			elif _postcard:
				_set_postcard(false)
			else:
				_show_menu()


## Puts a simulation on screen: a new game, or one loaded from a save.
## Anything shown for an earlier simulation is removed first.
func _show_simulation(shown: Simulation) -> void:
	if world_view != null:
		world_view.queue_free()
		hud.queue_free()
	simulation = shown
	selected_id = simulation.state.main_character_id
	if selected_id == "":
		selected_id = simulation.state.households[simulation.state.player_household_id()]["member_ids"][0]
	_pending_minutes = 0.0
	_speed_before_sheet = -1
	_speed_before_background = -1
	_last_activity.clear()
	_last_at.clear()
	_last_funds.clear()
	_seen_events = 0
	_week_start = WeekSummary.week_start(simulation.clock.day_index)
	_goals_week = -1
	_goal_status.clear()
	_banner_day = simulation.clock.day_index

	world_view = WorldView.new()
	world_view.setup(simulation)
	world_view.person_clicked.connect(_on_person_clicked)
	world_view.building_clicked.connect(_on_building_clicked)
	world_view.room_clicked.connect(_on_room_clicked)
	world_view.building_info_requested.connect(_show_building)
	world_view.person_info_requested.connect(_show_person)
	world_view.person_talk_requested.connect(_on_person_talk_requested)
	world_view.person_order_requested.connect(_on_person_order_requested)
	add_child(world_view)
	# Over the street, under the panels.
	if _focus_ring != null:
		_focus_ring.queue_free()
	_focus_ring = FocusRing.new()
	_layer.add_child(_focus_ring)

	hud = Hud.new()
	hud.setup(simulation)
	hud.speed_chosen.connect(func(index: int) -> void: speed_index = index)
	hud.person_chosen.connect(_select)
	hud.order_given.connect(_give_order)
	hud.music_toggled.connect(_set_music)
	hud.sound_toggled.connect(_set_sound)
	hud.week_requested.connect(func() -> void: _show_week(_week_start, "This week so far"))
	hud.menu_requested.connect(_show_menu)
	hud.help_requested.connect(_open_help)
	hud.focus_requested.connect(_focus)
	hud.sheet_closed.connect(_on_sheet_closed)
	hud.person_info_requested.connect(_show_person)
	hud.postcard_requested.connect(func() -> void: _set_postcard(not _postcard))
	hud.fold_changed.connect(_on_fold_changed)
	hud.interior_shown_changed.connect(func(shown: bool) -> void:
		if world_view != null:
			world_view.interior_visible = shown)
	_layer.add_child(hud)
	_postcard = false
	_fx.world_view = world_view
	hud.set_folded("interior", bool(_settings["fold_interior"]), false)
	hud.set_folded("goals", bool(_settings["fold_goals"]), false)
	_apply_view_settings()
	hud.tips.tip_shown.connect(_on_tip_shown)
	_setup_tips()
	_remember_pairs()
	_watch(false)


# --- The menu: saving and loading --------------------------------------------

func _show_menu(note: String = "") -> void:
	# The street as it is, before the menu covers it, for the saved game's picture.
	if hud != null and not hud.sheet_is_open():
		_menu_snapshot = _capture_map()
	var tips: Array[String] = [
		"Back to the game  (Esc)",
		"Keep the game exactly as it is now, in one saved game that is replaced each time",
		"Go back to the saved game; anything since then is lost",
		"Sound, display (text size, street labels, mini-map) and play",
		"Controls, panels and goals  (H or F1)",
		"Leave this game for the title screen",
	]
	var calls: Array[Callable] = [hud.close_sheet, _save_game, _load_game, _open_settings, _open_help, _confirm_main_menu]
	var actions: Array = []
	for index: int in MENU_BUTTONS.size():
		actions.append([MENU_BUTTONS[index], calls[index], tips[index]])
	var card: MenuCard = MenuCard.new()
	card.setup(_week_so_far(), actions, _save_preview(), note)
	_open_sheet("Menu", "The game is paused.", [], "", card)


## A strip at the top of the menu: the day of the week, the money in and out
## so far and how many of the things to try are done, all from the week's
## reports (sim/reports), like the "This week" sheet.
func _week_so_far() -> String:
	var household_id: String = simulation.state.player_household_id()
	var first_day: int = WeekSummary.week_start(simulation.clock.day_index)
	var summary: Dictionary = WeekSummary.summarize(simulation.state, household_id, first_day, first_day + 6)
	var goals: Array = WeekGoals.evaluate(simulation.state, simulation.tuning, household_id, first_day, first_day + 6, simulation.clock.day_index)
	var done: int = 0
	for goal: Dictionary in goals:
		if goal["status"] == "done":
			done += 1
	var net: int = summary["net_cents"]
	var money: String = "even so far"
	if net != 0:
		money = "[color=%s]%s %s[/color] so far" % ["#9fd38a" if net > 0 else "#ff9c86", "up" if net > 0 else "down", Describe.money(absi(net))]
	var cells: Array[String] = [
		"[font_size=11][color=#e0a526]WEEK %d[/color][/font_size]\n[b]%s[/b], day %d of 7" % [_week_number(simulation.clock.day_index), SimDate.weekday_name(simulation.clock.day_index), simulation.clock.day_index - first_day + 1],
		"[font_size=11][color=#e0a526]MONEY THIS WEEK[/color][/font_size]\n[b]%s[/b]" % money,
		"[font_size=11][color=#e0a526]THINGS TO TRY[/color][/font_size]\n[b]%d of %d[/b] done" % [done, goals.size()],
	]
	var row: String = ""
	for cell: String in cells:
		row += "[cell bg=#2f5d62 padding=10,6,10,6]%s[/cell]" % cell
	return "[table=3]%s[/table]" % row


## Saves the game. Returns "" or the reason it could not be saved.
func _save_game() -> String:
	var problem: String = SaveGame.write_file(save_path, SaveGame.to_text(simulation))
	_scenario_start = -1
	if problem == "":
		_write_thumbnail()
	_show_menu("Game saved." if problem == "" else "The game could not be saved: %s" % problem)
	return problem


## Loads the saved game. Returns "" or the reason it could not be loaded;
## on failure the game in progress carries on untouched.
func _load_game() -> String:
	var saved: Dictionary = SaveGame.read_file(save_path)
	if not saved["ok"]:
		_show_menu("There is no saved game to load.")
		return saved["error"]
	var restored: Dictionary = SaveGame.restore(saved["text"], _world_for_save(saved["text"]))
	if not restored["ok"]:
		_show_menu("The saved game could not be loaded: %s" % restored["error"])
		return restored["error"]
	_show_simulation(restored["simulation"])
	speed_index = 0
	# The picture taken when the menu opened was of the game before loading.
	_menu_snapshot = null
	var note: String = "Game loaded."
	if not (restored["changed_data"] as Array).is_empty():
		note += " The game's data files have changed since it was saved, so it may not play out as it would have."
	_show_menu(note)
	return ""


# --- Sheets ------------------------------------------------------------------

## Opens a sheet over the game and stops the clock while it is read.
func _open_sheet(title: String, text: String, actions: Array = [], close_label: String = "Continue", content: Control = null) -> void:
	if _speed_before_sheet < 0:
		_speed_before_sheet = speed_index
	speed_index = 0
	_pending_minutes = 0.0
	if not hud.sheet_is_open():
		_sound("sheet_open")
	hud.show_sheet(title, text, actions, close_label, content)


func _on_sheet_closed() -> void:
	_sound("sheet_close")
	if _speed_before_sheet >= 0:
		speed_index = _speed_before_sheet
	_speed_before_sheet = -1
	if _first_day_banner and world_view != null:
		_first_day_banner = false
		_fx.show_day(simulation.clock.day_index, "THE WEEK BEGINS")


# --- Help, pictures and finding things on the street ------------------------

## Opens "How to play" over whatever is on screen. In a game the clock stops
## while it is read, unless a sheet under it has stopped it already.
func _open_help() -> void:
	if _help_sheet.is_open():
		return
	if hud != null and not hud.sheet_is_open() and _speed_before_help < 0:
		_speed_before_help = speed_index
		speed_index = 0
		_pending_minutes = 0.0
	_sound("sheet_open")
	var place: Dictionary = _place_words()
	_help_sheet.set_place(place.get("help_badge", ""), place.get("help_heading", ""), place.get("help_text", ""))
	_help_sheet.open()


func _on_help_closed() -> void:
	_sound("sheet_close")
	if _speed_before_help >= 0 and hud != null and not hud.sheet_is_open():
		speed_index = _speed_before_help
	_speed_before_help = -1


## Glides the camera to a person or a building and marks it for a moment.
func _focus(kind: String, id: String) -> void:
	if world_view == null:
		return
	_last_focus = [kind, id]
	if kind == "person":
		world_view.focus_on_person(id)
		_focus_ring.show_at(func() -> Dictionary: return _person_mark(id))
	elif kind == "building":
		world_view.focus_on_building(id)
		_focus_ring.show_at(func() -> Dictionary: return _building_mark(id))


## Where the focus ring goes for a person: their spot outdoors, their
## building's door indoors; {} when away from the street.
func _person_mark(person_id: String) -> Dictionary:
	if world_view == null or simulation == null:
		return {}
	var anchor: Dictionary = world_view.anchor_of(simulation.state.people[person_id])
	if anchor.is_empty():
		return {}
	return {"point": world_view.to_screen(anchor["point"]), "lift": anchor["lift"]}


func _building_mark(building_id: String) -> Dictionary:
	if world_view == null or simulation == null:
		return {}
	var anchor: Dictionary = world_view.building_anchor(building_id)
	return {"point": world_view.to_screen(anchor["point"]), "lift": anchor["lift"]}


## F12: saves a picture of the screen in the per-user folder, with a camera
## flash. Returns the file written, or "" if none was: the self-check and
## screenshot runs never write one.
func _save_picture() -> String:
	if _checking or _screenshot_path != "":
		return ""
	var now: Dictionary = Time.get_datetime_dict_from_system()
	var file_name: String = "neighborhood-%04d%02d%02d-%02d%02d%02d.png" % [now["year"], now["month"], now["day"], now["hour"], now["minute"], now["second"]]
	var path: String = PICTURES_DIR.path_join(file_name)
	DirAccess.make_dir_recursive_absolute(PICTURES_DIR)
	var image: Image = get_viewport().get_texture().get_image()
	if image == null or image.save_png(path) != OK:
		_say("The picture could not be saved.")
		return ""
	_flash.color.a = 0.75
	create_tween().tween_property(_flash, "color:a", 0.0, FLASH_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_sound("click")
	_say("Picture saved")
	if hud != null:
		hud.show_message("Picture saved to " + ProjectSettings.globalize_path(path))
	return path


## A short note: a toast over the street in a game, a line on the title.
func _say(text: String) -> void:
	if world_view != null:
		world_view.add_toast(text)
	else:
		_title.show_note(text)


# --- Title screen, settings and fades ----------------------------------------

## Shows the title screen. The game, if any, has already been put away.
func _show_title(fade_in: bool) -> void:
	_title.visible = true
	_title.show_note("")
	_set_title_place()
	var preview: Dictionary = _save_preview()
	_title.set_can_continue(preview["exists"], preview["text"] if preview["exists"] else "", preview["texture"])
	_title.play_intro()
	if fade_in:
		_fader.color.a = 1.0
		_fade_to(0.0, FADE_IN_SECONDS * 1.4)


## The title's subtitle and its note on what is real and what invented, for
## the game New game starts, from that scenario's data.
func _set_title_place() -> void:
	var world: Dictionary = WorldLoader.load_world(scenario_id)
	var place: Dictionary = _place_words(world)
	if place.is_empty():
		_title.set_place("", "", "", true)
		return
	_title.set_place("A week on %s" % _scenario_title(world["scenario"]), place["note"], place["tooltip"], place["fictional"])


## describe.gd's words on the place for the game on screen, or with none for
## the given world (by default the one New game would start); {} if that
## scenario cannot be loaded.
func _place_words(world: Dictionary = {}) -> Dictionary:
	if simulation != null and world.is_empty():
		return Describe.place(simulation.area, simulation.state.households[simulation.state.player_household_id()]["home_id"])
	if world.is_empty():
		world = WorldLoader.load_world(scenario_id)
	if not world["errors"].is_empty():
		return {}
	var home_id: String = ""
	for household: Dictionary in world["households"]:
		if household.get("player_controlled", false) == true:
			home_id = str(household["home_id"])
	return Describe.place(world["area"], home_id)


## A scenario's title without its bracketed remark: "Maynard Street, spring 1950".
static func _scenario_title(scenario: Dictionary) -> String:
	return str(scenario.get("title", "")).get_slice(" (", 0)


## The saved game, for the menu and the title: whether there is one, the day
## and time in the game it was saved at ("Tuesday 4 April 1950, 6:00 pm"),
## a line of detail, and its picture (null if there is none).
func _save_preview() -> Dictionary:
	var preview: Dictionary = {"exists": false, "text": "There is no saved game yet.", "detail": "Save game keeps the game as it is now.", "texture": null}
	var saved: Dictionary = SaveGame.read_file(save_path)
	if not saved["ok"]:
		return preview
	preview["exists"] = true
	var parsed: Dictionary = SaveGame.parse(saved["text"])
	if not parsed["ok"]:
		preview["text"] = "The saved game cannot be read."
		preview["detail"] = str(parsed["error"])
		return preview
	var clock: Dictionary = parsed["document"]["simulation"]["clock"]
	preview["text"] = "Week %d: %s" % [_week_number(int(clock["day_index"])), Describe.moment(int(clock["day_index"]), int(clock["minute_of_day"]))]
	preview["detail"] = "Save game replaces it; Load game goes back to it."
	preview["texture"] = _load_thumbnail()
	return preview


## The saved game's picture sits beside it: user://saved_game.png.
func _thumbnail_path() -> String:
	return save_path.get_basename() + ".png"


## The picture, if there is one at least as new as the saved game (an older
## one would show another moment).
func _load_thumbnail() -> Texture2D:
	var path: String = _thumbnail_path()
	if not FileAccess.file_exists(path) or FileAccess.get_modified_time(path) < FileAccess.get_modified_time(save_path):
		return null
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)


## A small picture of the map as last drawn, or null.
func _capture_map() -> Image:
	if world_view == null:
		return null
	var shot: Image = get_viewport().get_texture().get_image()
	if shot == null or shot.is_empty():
		return null
	# The window may be scaled from the 1280x720 layout.
	var to_pixels: Transform2D = get_viewport().get_final_transform()
	var shown: Rect2 = world_view.get_map_rect()
	var map: Rect2 = Rect2(to_pixels * shown.position, shown.size * to_pixels.get_scale())
	var area: Rect2i = Rect2i(map).intersection(Rect2i(Vector2i.ZERO, shot.get_size()))
	if area.size.x < 8 or area.size.y < 8:
		return null
	var thumb: Image = shot.get_region(area)
	thumb.resize(THUMB_SIZE.x, THUMB_SIZE.y, Image.INTERPOLATE_LANCZOS)
	return thumb


## Writes the picture beside the saved game. Never during the self-check or a
## screenshot run. Returns the file written, or "".
func _write_thumbnail() -> String:
	if _checking or _screenshot_path != "":
		return ""
	var path: String = _thumbnail_path()
	if _menu_snapshot == null or _menu_snapshot.save_png(path) != OK:
		# Better no picture than one of another moment.
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		return ""
	return path


func _fade_to(alpha: float, seconds: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_fader, "color:a", alpha, seconds).set_trans(Tween.TRANS_SINE)
	await tween.finished


func _on_new_game() -> void:
	if _busy:
		return
	_busy = true
	await _fade_to(1.0, FADE_OUT_SECONDS)
	if _start_new_game():
		_title.visible = false
		_first_day_banner = true
		_show_welcome()
	await _fade_to(0.0, FADE_IN_SECONDS)
	_busy = false


## Continue from the title: loads the saved game and starts it paused.
func _on_continue() -> void:
	if _busy:
		return
	var saved: Dictionary = SaveGame.read_file(save_path)
	if not saved["ok"]:
		_title.show_note("There is no saved game to continue.")
		return
	var restored: Dictionary = SaveGame.restore(saved["text"], _world_for_save(saved["text"]))
	if not restored["ok"]:
		_title.show_note("The saved game could not be loaded: %s" % restored["error"])
		return
	_busy = true
	await _fade_to(1.0, FADE_OUT_SECONDS)
	_show_simulation(restored["simulation"])
	speed_index = 0
	_title.visible = false
	_fx.show_day(simulation.clock.day_index, "WELCOME BACK")
	world_view.add_toast("Game loaded and paused. Press Space to carry on.")
	if not (restored["changed_data"] as Array).is_empty():
		world_view.add_toast("The game's data files have changed since it was saved, so it may not play out as it would have.")
	await _fade_to(0.0, FADE_IN_SECONDS)
	_busy = false


func _confirm_main_menu() -> void:
	_open_sheet("Leave for the main menu?", "\n".join([
		"This game will be closed and you will go back to the title screen.", "",
		"[color=#ffeb8c]Anything since you last saved will be lost.[/color] Use [b]Save game[/b] in the menu first to keep it.",
	]), [["Leave without saving", _go_to_title], ["Back to the menu", _show_menu]], "Keep playing")


func _go_to_title() -> void:
	if _busy:
		return
	_busy = true
	await _fade_to(1.0, FADE_OUT_SECONDS)
	_close_game()
	_show_title(false)
	await _fade_to(0.0, FADE_IN_SECONDS)
	_busy = false


## Puts the game away: the street and the panels go; the music carries on.
func _close_game() -> void:
	if hud != null:
		hud.close_sheet()
		hud.queue_free()
	if world_view != null:
		world_view.queue_free()
	if _focus_ring != null:
		_focus_ring.queue_free()
	_focus_ring = null
	hud = null
	world_view = null
	_fx.world_view = null
	_postcard = false
	simulation = null
	_first_day_banner = false
	_fx.set_paused(false)
	for player: AudioStreamPlayer in [_ambience_day, _ambience_night]:
		if player != null:
			player.volume_db = SILENT_DB


func _open_settings() -> void:
	if not _settings_sheet.is_open():
		_sound("sheet_open")
	_settings["music_on"] = music_on
	_settings["sound_on"] = sound_on
	_settings_sheet.open(_settings)


func _on_settings_changed(changed: Dictionary) -> void:
	var music_was_audible: bool = float(_settings["music_volume"]) > 0.0
	var sounds_were_audible: bool = float(_settings["sound_volume"]) > 0.0
	_settings["music_volume"] = changed["music_volume"]
	_settings["sound_volume"] = changed["sound_volume"]
	# Turning a volume right down is the same as switching it off, and
	# turning it back up switches it on again, so the top-bar buttons agree.
	var music_audible: bool = float(_settings["music_volume"]) > 0.0
	var sounds_audible: bool = float(_settings["sound_volume"]) > 0.0
	if music_audible != music_was_audible:
		_set_music(music_audible)
	if sounds_audible != sounds_were_audible:
		_set_sound(sounds_audible)
	_apply_volumes()
	if bool(changed["fullscreen"]) != bool(_settings["fullscreen"]):
		_set_fullscreen(bool(changed["fullscreen"]))
	if changed.has("show_tips") and bool(changed["show_tips"]) != bool(_settings["show_tips"]):
		_settings["show_tips"] = bool(changed["show_tips"])
		if _settings["show_tips"]:
			_settings["tips_seen"] = ""  # switching tips back on shows them all again
		_setup_tips()
	for key: String in ["label_mode", "minimap", "large_text", "pause_in_background"]:
		if changed.has(key):
			_settings[key] = changed[key]
	_apply_view_settings()
	_save_settings()


## Applies the display settings to the street in a game: the labels and the
## mini-map.
func _apply_view_settings() -> void:
	_apply_text_size()
	if world_view == null:
		return
	world_view.label_mode = int(_settings["label_mode"])
	world_view.minimap_visible = bool(_settings["minimap"])


## Normal or Large text for the panels and every sheet.
func _apply_text_size() -> void:
	var large: bool = bool(_settings["large_text"])
	if hud != null:
		hud.set_large_text(large)
	_settings_sheet.set_large_text(large)
	_help_sheet.set_large_text(large)


## Tab and Shift+Tab: the next or previous member of the player's household,
## and the camera goes to them.
func _cycle_member(step: int) -> void:
	var members: Array = simulation.state.households[simulation.state.player_household_id()]["member_ids"]
	if members.is_empty():
		return
	var at: int = members.find(selected_id)
	var next: int = posmod(at + step, members.size())
	if at < 0:
		next = 0 if step > 0 else members.size() - 1
	_select(members[next])
	_focus("person", members[next])


## L: everyone, your household, only on hover, and round again; kept as a setting.
func _cycle_labels() -> void:
	var mode: int = posmod(int(_settings["label_mode"]) + 1, LABEL_MODE_NAMES.size())
	_settings["label_mode"] = mode
	_apply_view_settings()
	_settings_sheet.show_label_mode(mode)
	world_view.add_toast(LABEL_MODE_NAMES[mode])
	_save_settings()


## V: the postcard view, or back to the panels. The panels glide away and
## back (hud.gd); the map widens to fill the screen as they go.
func _set_postcard(on: bool, animate: bool = true) -> void:
	if world_view == null or hud == null or on == _postcard:
		return
	_postcard = on
	hud.set_postcard(on, animate)
	world_view.set_map_rect(POSTCARD_MAP_RECT if on else WorldView.MAP_RECT, animate)


## A card folded or opened by its chevron: kept as a setting (never written
## by the self-check or screenshots).
func _on_fold_changed(panel_id: String, folded: bool) -> void:
	_settings["fold_" + panel_id] = folded
	_save_settings()


func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_FOCUS_OUT and what != NOTIFICATION_APPLICATION_FOCUS_IN:
		return
	# The self-check and screenshots run the same whatever the window does.
	if _checking or _screenshot_path != "":
		return
	_on_background(what == NOTIFICATION_APPLICATION_FOCUS_OUT)


## With "Pause in the background" on, the clock stops when the window goes
## into the background and, if it was running then, starts again on return
## (unless a sheet was opened meanwhile, which keeps its own pause).
func _on_background(away: bool) -> void:
	if away:
		if world_view == null or not bool(_settings["pause_in_background"]) or speed_index == 0 or _speed_before_background >= 0:
			return
		_speed_before_background = speed_index
		speed_index = 0
		_pending_minutes = 0.0
		world_view.add_toast("Paused while the window is in the background")
		return
	if _speed_before_background < 0:
		return
	if world_view != null and speed_index == 0 and not hud.sheet_is_open() and not _help_sheet.is_open() and not _settings_sheet.is_open():
		speed_index = _speed_before_background
	_speed_before_background = -1


func _set_fullscreen(on: bool) -> void:
	_settings["fullscreen"] = on
	_settings_sheet.show_fullscreen(on)
	_apply_window_settings()
	_save_settings()


func _apply_window_settings() -> void:
	if _checking or _screenshot_path != "":
		return
	var want: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if _settings["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)


func _load_settings() -> void:
	var file: ConfigFile = ConfigFile.new()
	if file.load(SETTINGS_PATH) != OK:
		return
	for key: String in DEFAULT_SETTINGS:
		var value: Variant = file.get_value("settings", key, DEFAULT_SETTINGS[key])
		if typeof(value) == typeof(DEFAULT_SETTINGS[key]):
			_settings[key] = value
	_settings["music_volume"] = clampf(_settings["music_volume"], 0.0, 1.0)
	_settings["sound_volume"] = clampf(_settings["sound_volume"], 0.0, 1.0)
	_settings["label_mode"] = clampi(_settings["label_mode"], 0, LABEL_MODE_NAMES.size() - 1)
	music_on = _settings["music_on"]
	sound_on = _settings["sound_on"]


## Writes the settings to the per-user folder. Never during the self-check
## or a screenshot run, so those leave the computer untouched.
func _save_settings() -> void:
	if _checking or _screenshot_path != "":
		return
	_settings["music_on"] = music_on
	_settings["sound_on"] = sound_on
	var file: ConfigFile = ConfigFile.new()
	for key: String in _settings:
		file.set_value("settings", key, _settings[key])
	file.save(SETTINGS_PATH)


## What is known about a building: documented exterior, fictional interior
## and fictional scenario content, each in its own labelled panel of a drawn
## page (view/building_page.gd), all from the building report.
func _show_building(building_id: String) -> void:
	var info: Dictionary = BuildingInfo.describe(simulation, building_id)
	_open_sheet("About this building", Describe.building_info(simulation, info), [], "Close", hud.building_page(info, selected_id))


## About one person: a drawn page (view/person_page.gd) read from the state
## and the event log only. Opened from the person menu on the street, the
## About button on the person card, a name on a building page or another
## person's page, and a story card.
func _show_person(person_id: String) -> void:
	if simulation == null or hud == null or not simulation.state.people.has(person_id):
		return
	var given: String = Describe.given_name(simulation, person_id)
	var actions: Array = [["Find on the street", func() -> void: hud.close_sheet(); _focus("person", person_id), "Close this page and show where %s is" % given]]
	if _is_players(person_id):
		if person_id != selected_id:
			actions.append(["Select", func() -> void: hud.close_sheet(); _select(person_id), "Select %s to give orders" % given])
	elif _is_players(selected_id):
		actions.append(["Talk", func() -> void: hud.close_sheet(); _on_person_talk_requested(person_id),
				"Send %s to talk to %s" % [Describe.given_name(simulation, selected_id), given]])
		for kind: String in ["bring_meals", "invite"]:
			var order: Dictionary = _household_order(person_id, kind)
			var refusal: String = simulation.order_refusal(selected_id, order)
			actions.append([_household_order_label(person_id, kind), func() -> void: _on_person_order_requested(person_id, kind),
					refusal if refusal != "" else _household_order_hint(person_id, kind), refusal != ""])
	_open_sheet("About this person", Describe.person_info(simulation, person_id), actions, "Close", hud.person_page(person_id))


## A household order about a neighbor, for the selected member to carry out.
func _household_order(person_id: String, kind: String) -> Dictionary:
	match kind:
		"bring_meals":
			return {"kind": "bring_meals", "household_id": simulation.state.people[person_id]["household_id"]}
	return {"kind": kind, "other_id": person_id}


func _household_order_label(person_id: String, kind: String) -> String:
	match kind:
		"bring_meals":
			return "Bring %d meals" % int(simulation.tuning["help_meals"])
	return "Invite %s over" % Describe.given_name(simulation, person_id)


func _household_order_hint(person_id: String, kind: String) -> String:
	var member: String = Describe.given_name(simulation, selected_id)
	match kind:
		"bring_meals":
			return "%s carries %d meals from your pantry to the %s" % [member, int(simulation.tuning["help_meals"]),
					simulation.state.households[simulation.state.people[person_id]["household_id"]]["name"]]
	return "Ask %s over to your home for an hour at 7 pm" % Describe.given_name(simulation, person_id)


## A household order chosen from the person menu or a person page. When it
## cannot be given now, the reason is shown instead.
func _on_person_order_requested(person_id: String, kind: String) -> void:
	if simulation == null:
		return
	if not _is_players(selected_id):
		hud.show_message("Choose one of your household first.")
		return
	var order: Dictionary = _household_order(person_id, kind)
	var refusal: String = simulation.order_refusal(selected_id, order)
	if refusal != "":
		hud.show_message(refusal)
		world_view.add_toast(refusal)
		return
	hud.close_sheet()
	_give_order(selected_id, order)


## "Talk to" from the person menu: the same order as clicking a neighbor on
## the street with one of the household selected.
func _on_person_talk_requested(person_id: String) -> void:
	if simulation == null:
		return
	if not _is_players(selected_id):
		hud.show_message("Choose one of your household first.")
		return
	if _is_players(person_id):
		return
	_give_order(selected_id, {"kind": "talk_to", "other_id": person_id})


# --- Story cards -------------------------------------------------------------

## How a pair stands for the story cards: "friends" when both regards reach
## the neighbor list's Friend threshold, "fallen" when both are below zero
## (Cool or worse), otherwise "".
func _pair_standing(record: Dictionary) -> String:
	var a_to_b: int = record["a_to_b"]
	var b_to_a: int = record["b_to_a"]
	if mini(a_to_b, b_to_a) >= int(simulation.tuning["regard_friend"]):
		return "friends"
	if a_to_b < 0 and b_to_a < 0:
		return "fallen"
	return ""


## Remembers how every pair of the household and a neighbor stands now, at
## the start of a game or after loading, so nothing already true is announced.
## Relationship records are only read.
func _remember_pairs() -> void:
	_story_pairs.clear()
	for key: String in simulation.state.relationships:
		var record: Dictionary = simulation.state.relationships[key]
		if not record["kin"] and _is_players(record["a"]) != _is_players(record["b"]):
			_story_pairs[key] = _pair_standing(record)


## A card for a conversation between the household and a neighbor: their
## first meeting, and becoming friends or falling out.
func _story_for_talk(event: Dictionary) -> void:
	var a: String = event["a"]
	var b: String = event["b"]
	if _is_players(a) == _is_players(b):
		return
	var ours: String = a if _is_players(a) else b
	var other: String = b if ours == a else a
	var key: String = Records.relationship_key(a, b)
	if not simulation.state.relationships.has(key):
		return
	var now: String = _pair_standing(simulation.state.relationships[key])
	var before: String = _story_pairs.get(key, "")
	_story_pairs[key] = now
	var ids: Array[String] = [ours, other]
	var names: Array = [Describe.given_name(simulation, ours), Describe.given_name(simulation, other)]
	if event["first_meeting"]:
		_story("meet", ids, "%s meets %s" % names, other)
	if now == before:
		return
	if now == "friends":
		_story("friends", ids, "%s and %s are friends" % names, other)
		_chime(_chime_notice)
	elif now == "fallen":
		_story("fallout", ids, "%s and %s have fallen out" % names, other)
		_chime(_chime_notice)


func _story(kind: String, ids: Array[String], line: String, open_id: String) -> void:
	if hud != null:
		hud.story_cards.add(kind, ids, line, open_id)


## The member of the household a payday card shows: the first who goes out to
## work, or the first member.
func _earner(household_id: String) -> String:
	var members: Array = simulation.state.households[household_id]["member_ids"]
	for member_id: String in members:
		if str(simulation.state.people[member_id]["workplace_id"]) != "":
			return member_id
	return members[0]


# --- First-time tips ---------------------------------------------------------

## Gives the tip bubble the list of tips already seen. Screenshots show no
## tips (unless asked with "--show tip"), so pictures are the same every run.
func _setup_tips() -> void:
	if hud == null:
		return
	var quiet: bool = _screenshot_path != "" and _screenshot_sheet != "tip"
	hud.tips.setup(str(_settings["tips_seen"]).split(",", false), bool(_settings["show_tips"]) and not quiet)


## Offers a first-time tip (IDs are in view/tips.gd); it shows only once.
func _tip(tip_id: String) -> void:
	if hud != null:
		hud.tips.offer(tip_id)


## Remembers the tip as seen. _save_settings never writes during the
## self-check or a screenshot run.
func _on_tip_shown(_tip_id: String) -> void:
	_settings["tips_seen"] = ",".join(PackedStringArray(hud.tips.seen()))
	_save_settings()


## The player's household's week, made from the event log.
## At the end of the game's first week (end_of_week true) the paper also
## carries a line inviting the player to keep going. From the second week the
## paper compares the week with the one before, both from the reports.
func _show_week(first_day: int, title: String, end_of_week: bool = false) -> void:
	var lead: String = ""
	var week: int = _week_number(first_day)
	if end_of_week and week == 1 and not _week_paper_seen:
		_week_paper_seen = true
		lead = FIRST_WEEK_LEAD
	var household_id: String = simulation.state.player_household_id()
	var today: int = simulation.clock.day_index
	var summary: Dictionary = WeekSummary.summarize(simulation.state, household_id, first_day, first_day + 6)
	var goals: Array = WeekGoals.evaluate(simulation.state, simulation.tuning, household_id, first_day, first_day + 6, today)
	var last_summary: Dictionary = {}
	var comparison: Array[String] = []
	if week >= 2:
		last_summary = WeekSummary.summarize(simulation.state, household_id, first_day - 7, first_day - 1)
		var last_goals: Array = WeekGoals.evaluate(simulation.state, simulation.tuning, household_id, first_day - 7, first_day - 1, today)
		comparison = Describe.week_comparison(summary, goals, last_summary, last_goals, today <= first_day + 6)
	_open_sheet("%s: the %s" % [title, simulation.state.households[household_id]["name"]], Describe.week_summary(simulation, summary, goals),
			[], "Continue", hud.week_paper(summary, goals, lead, week, last_summary, comparison))
	_tip("week")


## Which week of the game a day falls in (the first week is week 1).
func _week_number(day_index: int) -> int:
	return Describe.week_number(_start_day(), day_index)


## The scenario's first day. With no game on screen (the title's preview of
## the saved game) the saved game's scenario is read and remembered.
func _start_day() -> int:
	if simulation != null:
		return int(SimDate.parse_iso(str(simulation.world["scenario"].get("start_date", ""))))
	if _scenario_start < 0:
		var saved: Dictionary = SaveGame.read_file(save_path)
		var world: Dictionary = _world_for_save(saved["text"]) if saved["ok"] else WorldLoader.load_world(scenario_id)
		_scenario_start = int(SimDate.parse_iso(str(world["scenario"].get("start_date", ""))))
	return _scenario_start


## The world a saved game was made in: the scenario its file records, or the
## one a new game would start if the file does not say (SaveGame.restore then
## gives the reason it cannot be loaded).
func _world_for_save(text: String) -> Dictionary:
	var parsed: Dictionary = SaveGame.parse(text)
	var saved_scenario: String = scenario_id
	if parsed["ok"]:
		saved_scenario = str(parsed["document"].get("scenario_id", scenario_id))
	var world: Dictionary = WorldLoader.load_world(saved_scenario)
	if not world["errors"].is_empty() and saved_scenario != scenario_id:
		return WorldLoader.load_world(scenario_id)
	return world


# --- Selecting and ordering --------------------------------------------------

func _select(person_id: String) -> void:
	selected_id = person_id
	if _is_players(person_id):
		_tip("select")


func _is_players(person_id: String) -> bool:
	var person: Dictionary = simulation.state.people[person_id]
	return simulation.state.households[person["household_id"]]["player_controlled"]


func _on_person_clicked(person_id: String) -> void:
	if _is_players(person_id) or not _is_players(selected_id):
		_select(person_id)
	else:
		_give_order(selected_id, {"kind": "talk_to", "other_id": person_id})


func _on_building_clicked(building_id: String) -> void:
	if not _is_players(selected_id):
		return
	var household: Dictionary = simulation.state.households[simulation.state.people[selected_id]["household_id"]]
	if building_id == household["home_id"]:
		_give_order(selected_id, {"kind": "go_home"})
	elif simulation.area.is_institution(building_id):
		_give_order(selected_id, {"kind": "enter", "place_id": building_id})
	else:
		_give_order(selected_id, {"kind": "go_to", "place_id": building_id})


func _on_room_clicked(room_id: String) -> void:
	if _is_players(selected_id):
		_give_order(selected_id, {"kind": "use_room", "room_id": room_id})


func _give_order(person_id: String, order: Dictionary) -> void:
	var refusal: String = simulation.give_order(person_id, order)
	var given_name: String = simulation.state.people[person_id]["given_name"]
	if refusal != "":
		hud.show_message(refusal)
		return
	match order["kind"]:
		"go_home":
			world_view.add_toast("You sent %s home." % given_name)
		"go_to":
			world_view.add_toast("You sent %s to %s." % [given_name, simulation.area.buildings[order["place_id"]]["label"]])
		"talk_to":
			world_view.add_toast("You asked %s to talk to %s." % [given_name, Describe.given_name(simulation, order["other_id"])])
		"use_room":
			var home: String = simulation.state.households[simulation.state.people[person_id]["household_id"]]["home_id"]
			world_view.add_toast("You sent %s to the %s." % [given_name, (simulation.area.interiors[home]["rooms"][order["room_id"]]["name"] as String).to_lower()])
		"enter":
			world_view.add_toast("You sent %s into %s." % [given_name, simulation.area.institutions[order["place_id"]]["name"]])
		"bring_meals":
			world_view.add_toast("%s will carry %d meals to the %s." % [given_name, int(simulation.tuning["help_meals"]), simulation.state.households[order["household_id"]]["name"]])
		"invite":
			world_view.add_toast("%s asked %s over: %s." % [given_name, Describe.given_name(simulation, order["other_id"]), Describe.invitation_note(simulation).to_lower()])
	hud.show_message("Order given to %s." % given_name)
	_sound("order")


# --- Noticing what happens ---------------------------------------------------

## Compares the simulation with what was last seen and points out changes.
## With announce false it only records the current state (used at start).
func _watch(announce: bool) -> void:
	var notes_allowed: bool = announce and SPEEDS[speed_index] <= 10
	for person_id: String in simulation.state.sorted_person_ids():
		var person: Dictionary = simulation.state.people[person_id]
		var text: String = Describe.activity(simulation, person)
		world_view.show_activity(person_id, text)
		var before_at: String = _last_at.get(person_id, person["at"])
		if announce and before_at != person["at"]:
			# A door for the player's own household going out or coming in.
			if notes_allowed and _is_players(person_id) and (before_at == Records.AT_INSIDE or person["at"] == Records.AT_INSIDE):
				_sound("door_close" if person["at"] == Records.AT_INSIDE else "door_open", DOOR_GAP_MS)
			if person["at"] == Records.AT_OFFMAP:
				var where: String = "work" if person["action"].get("kind", "") == "work" else "school"
				world_view.add_float([person["x"], person["y"]], 20.0, "%s left for %s" % [person["given_name"], where], WorldView.COLOR_NOTE)
			elif before_at == Records.AT_OFFMAP:
				world_view.add_float([person["x"], person["y"]], 20.0, "%s is back" % person["given_name"], WorldView.COLOR_NOTE)
		if announce and _last_activity.get(person_id, "") != text:
			var action: Dictionary = person["action"]
			var talking: bool = not action.is_empty() and action["kind"] == "talk"
			if talking and person_id < action["other_id"]:
				if _is_players(person_id) or _is_players(action["other_id"]):
					world_view.add_toast("%s and %s are talking." % [person["given_name"], Describe.given_name(simulation, action["other_id"])])
					_tip("talk")
					_chime(_chime_talk)
			if notes_allowed and person["at"] == Records.AT_INSIDE and not QUIET_INDOORS.has(text):
				world_view.add_house_note(person["place_id"], "%s: %s%s" % [person["given_name"], text.left(1).to_lower(), text.substr(1)])
		_last_activity[person_id] = text
		_last_at[person_id] = person["at"]

	var log: Array = simulation.state.event_log
	for index: int in range(_seen_events, log.size()):
		if announce:
			_announce_event(log[index])
	_seen_events = log.size()
	_check_goals(announce)

	for household_id: String in simulation.state.sorted_household_ids():
		var household: Dictionary = simulation.state.households[household_id]
		var before: int = _last_funds.get(household_id, household["funds_cents"])
		var change: int = household["funds_cents"] - before
		if announce and change != 0:
			var anchor: Dictionary = world_view.building_anchor(household["home_id"])
			var text: String = "%s$%.2f" % ["+" if change > 0 else "-", absf(change / 100.0)]
			world_view.add_float(anchor["point"], anchor["lift"], text, WorldView.COLOR_GOOD if change > 0 else WorldView.COLOR_BAD)
		_last_funds[household_id] = household["funds_cents"]


## Works out this week's things to try, shows them, and announces any that
## have just been done. Nothing is announced for a goal already done when the
## game started or was loaded, or when a new week begins.
func _check_goals(announce: bool) -> void:
	var first_day: int = WeekSummary.week_start(simulation.clock.day_index)
	var goals: Array = WeekGoals.evaluate(simulation.state, simulation.tuning, simulation.state.player_household_id(), first_day, first_day + 6, simulation.clock.day_index)
	for goal: Dictionary in goals:
		if announce and first_day == _goals_week and goal["status"] == "done" and _goal_status.get(goal["id"], "") != "done":
			world_view.add_toast("Done: %s" % goal["title"])
			_tip("goal")
			_chime(_sfx.get("goal", _chime_notice))
		_goal_status[goal["id"]] = goal["status"]
	_goals_week = first_day
	hud.show_goals(goals)


func _announce_event(event: Dictionary) -> void:
	match event["type"]:
		"conversation":
			for side: Array in [[event["a"], event["a_change"]], [event["b"], event["b_change"]]]:
				var anchor: Dictionary = world_view.anchor_of(simulation.state.people[side[0]])
				if anchor.is_empty():
					continue
				var color: Color = WorldView.COLOR_GOOD if side[1] > 0 else (WorldView.COLOR_BAD if side[1] < 0 else WorldView.COLOR_NOTE)
				world_view.add_float(anchor["point"], anchor["lift"], "%+d" % side[1], color)
			# First meetings, new friends and falling-outs with the household get a story card.
			_story_for_talk(event)
		"birthday":
			if _is_players(event["person_id"]):
				_story("cake", [str(event["person_id"])] as Array[String], "%s turns %d" % [Describe.given_name(simulation, event["person_id"]), event["age"]], event["person_id"])
			else:
				world_view.add_toast(Describe.event(simulation, event))
			_chime(_chime_notice)
		"order_failed":
			world_view.add_toast(Describe.event(simulation, event))
			_chime(_chime_notice)
		"invitation_declined", "visit_hosted":
			if _is_players(event["person_id"]):
				world_view.add_toast(Describe.event(simulation, event))
				_chime(_chime_notice)
		"guest_arrived":
			if _is_players(event["person_id"]):
				_story("guest", [str(event["guest_id"]), str(event["person_id"])] as Array[String],
						"%s comes over" % Describe.given_name(simulation, event["guest_id"]), event["guest_id"])
				_chime(_chime_notice)
		"helped_neighbor":
			var helped: Dictionary = simulation.state.households[event["helped_household_id"]]
			var thanked: Array[String] = [str(event["person_id"])]
			if not (helped["member_ids"] as Array).is_empty():
				thanked.append(str(helped["member_ids"][0]))
			_story("basket", thanked, "%s brings meals over" % Describe.given_name(simulation, event["person_id"]), event["person_id"])
			_chime(_chime_notice)
		"payday", "rent_paid", "shopping", "empty_pantry", "household_short_of_money", "missed_work":
			# Money news is announced for the player's own household only.
			if simulation.state.households[event["household_id"]]["player_controlled"]:
				if event["type"] == "payday":
					_tip("payday")
					var earner: String = _earner(event["household_id"])
					_story("coin", [earner] as Array[String], "Payday: %s in wages" % Describe.money(int(event["wages_cents"]) + int(event["other_cents"])), earner)
				else:
					world_view.add_toast(Describe.event(simulation, event))
				_chime(_sfx.get("payday", _chime_notice) if event["type"] == "payday" else _chime_notice)


# --- Sound -------------------------------------------------------------------

## Loads every sound. Only when start_playing is true do the music and the
## ambience start; the self-check loads them without playing anything.
func _setup_audio(start_playing: bool) -> void:
	_make_bus(MUSIC_BUS)
	_make_bus(SOUNDS_BUS)
	_music = _player(MUSIC_FILE, SILENT_DB, MUSIC_BUS)
	_music_evening = _player(MUSIC_EVENING_FILE, SILENT_DB, MUSIC_BUS)
	for entry: Array in SFX:
		var effect: AudioStreamPlayer = _player(entry[1], entry[2], SOUNDS_BUS)
		if effect != null:
			_sfx[entry[0]] = effect
	_chime_talk = _player("chime_talk.ogg", CHIME_VOLUME_DB, SOUNDS_BUS)
	_chime_notice = _player("chime_notice.ogg", CHIME_VOLUME_DB, SOUNDS_BUS)
	_ambience_day = _player(AMBIENCE_DAY_FILE, SILENT_DB, SOUNDS_BUS)
	_ambience_night = _player(AMBIENCE_NIGHT_FILE, SILENT_DB, SOUNDS_BUS)
	_apply_volumes()
	for player: AudioStreamPlayer in [_music, _music_evening]:
		if player != null:
			(player.stream as AudioStreamOggVorbis).loop = true
			if start_playing:
				player.play()
				player.stream_paused = not music_on
	if _music == null and _music_evening == null:
		music_on = false
	_mix_music(0.0)
	for player: AudioStreamPlayer in [_ambience_day, _ambience_night]:
		if player != null:
			(player.stream as AudioStreamOggVorbis).loop = true
			if start_playing:
				player.play()
				player.stream_paused = not sound_on
	if start_playing:
		_mix_ambience()


## Music and the other sounds each go through their own bus, so the settings
## sheet can set their volumes without touching the mix between them.
func _make_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")


func _apply_volumes() -> void:
	for entry: Array in [[MUSIC_BUS, float(_settings["music_volume"])], [SOUNDS_BUS, float(_settings["sound_volume"])]]:
		var index: int = AudioServer.get_bus_index(entry[0])
		if index == -1:
			continue
		var level: float = entry[1]
		AudioServer.set_bus_mute(index, level <= 0.0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(level, 0.001)))


## Loads a sound straight from the project folder, so no editor import step
## is needed. Returns null if the file is missing or unreadable.
func _player(file_name: String, volume_db: float, bus_name: String) -> AudioStreamPlayer:
	var path: String = ProjectSettings.globalize_path("res://audio/" + file_name)
	if not FileAccess.file_exists(path):
		return null
	var stream: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file(path)
	if stream == null:
		return null
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.bus = bus_name
	add_child(player)
	return player


func _set_music(on: bool) -> void:
	music_on = on and (_music != null or _music_evening != null)
	if music_on and float(_settings["music_volume"]) <= 0.0:
		# Switching on music that was turned right down brings it back up.
		_settings["music_volume"] = 0.5
		_apply_volumes()
	for player: AudioStreamPlayer in [_music, _music_evening]:
		if player != null:
			player.stream_paused = not music_on
			if music_on and not player.playing:
				player.play()
	_save_settings()


## One toggle covers the chimes and the ambience; the music has its own.
func _set_sound(on: bool) -> void:
	sound_on = on
	if on and float(_settings["sound_volume"]) <= 0.0:
		_settings["sound_volume"] = 0.5
		_apply_volumes()
	for player: AudioStreamPlayer in [_ambience_day, _ambience_night]:
		if player != null:
			player.stream_paused = not on
			if on and not player.playing:
				player.play()
	_mix_ambience()
	_save_settings()


## How much of the day bed (rather than the night crickets) to hear at a time
## of day given in minutes after midnight: 1 by day, 0 by night, a straight
## ramp through dawn and dusk.
static func day_share(minute_of_day: int) -> float:
	if minute_of_day < DAWN_START or minute_of_day >= DUSK_END:
		return 0.0
	if minute_of_day < DAWN_END:
		return float(minute_of_day - DAWN_START) / float(DAWN_END - DAWN_START)
	if minute_of_day < DUSK_START:
		return 1.0
	return 1.0 - float(minute_of_day - DUSK_START) / float(DUSK_END - DUSK_START)


## Sets the two ambience levels from the simulation clock (never wall-clock
## time). An equal-power crossfade keeps the overall level steady at dusk.
func _mix_ambience() -> void:
	if _ambience_day == null or _ambience_night == null or simulation == null:
		return
	if not sound_on:
		_ambience_day.volume_db = SILENT_DB
		_ambience_night.volume_db = SILENT_DB
		return
	var share: float = day_share(simulation.clock.minute_of_day)
	_ambience_day.volume_db = _ambience_db(sin(share * PI * 0.5))
	_ambience_night.volume_db = _ambience_db(cos(share * PI * 0.5))


static func _ambience_db(gain: float) -> float:
	if gain <= 0.001:
		return SILENT_DB
	return maxf(AMBIENCE_VOLUME_DB + linear_to_db(gain), SILENT_DB)


## How much of the evening piece (rather than the day waltz) belongs to a
## time of day given in minutes after midnight: 1 from 19:30 to 04:30, 0 from
## 05:30 to 18:30, a straight ramp between.
static func evening_share(minute_of_day: int) -> float:
	if minute_of_day >= EVENING_IN_END or minute_of_day < EVENING_OUT_START:
		return 1.0
	if minute_of_day < EVENING_OUT_END:
		return 1.0 - float(minute_of_day - EVENING_OUT_START) / float(EVENING_OUT_END - EVENING_OUT_START)
	if minute_of_day < EVENING_IN_START:
		return 0.0
	return float(minute_of_day - EVENING_IN_START) / float(EVENING_IN_END - EVENING_IN_START)


## Moves the music toward the piece that suits the game clock (the evening
## piece when no game is on screen), a little each frame, with an equal-power
## crossfade. The clock sets the target; delta only limits how fast it is heard.
func _mix_music(delta: float) -> void:
	if _music == null and _music_evening == null:
		return
	var target: float = 1.0 if simulation == null else evening_share(simulation.clock.minute_of_day)
	_music_mix = move_toward(_music_mix, target, delta * MUSIC_FADE_PER_SECOND)
	# With only one piece present it plays at full level all day.
	var evening_gain: float = sin(_music_mix * PI * 0.5) if _music != null else 1.0
	var day_gain: float = cos(_music_mix * PI * 0.5) if _music_evening != null else 1.0
	if _music != null:
		_music.volume_db = _level_db(MUSIC_VOLUME_DB, day_gain)
	if _music_evening != null:
		_music_evening.volume_db = _level_db(MUSIC_VOLUME_DB, evening_gain)


static func _level_db(full_db: float, gain: float) -> float:
	if gain <= 0.001:
		return SILENT_DB
	return maxf(full_db + linear_to_db(gain), SILENT_DB)


## Plays a short interface sound by name, unless sounds are off. With a gap,
## the same sound is not repeated sooner than that. Nothing plays in the
## self-check.
func _sound(sound: String, gap_ms: int = 0) -> void:
	var player: AudioStreamPlayer = _sfx.get(sound)
	if player == null or not sound_on or _checking:
		return
	var now: int = Time.get_ticks_msec()
	if gap_ms > 0 and now - int(_sfx_last_ms.get(sound, -gap_ms)) < gap_ms:
		return
	_sfx_last_ms[sound] = now
	player.play()


## Called for every node that enters the tree: gives each button the click
## sound, and the main (title) buttons a quiet tick on hover. Catching them
## here covers buttons made later by any screen.
func _on_node_added(node: Node) -> void:
	if not node is BaseButton or node.has_meta("ui_sound"):
		return
	var button: BaseButton = node as BaseButton
	button.set_meta("ui_sound", true)
	button.pressed.connect(func() -> void: _sound("click"))
	if button.theme_type_variation == HOVER_SOUND_BUTTONS:
		button.mouse_entered.connect(func() -> void:
			if not button.disabled:
				_sound("hover", HOVER_GAP_MS))


func _chime(player: AudioStreamPlayer) -> void:
	var now: int = Time.get_ticks_msec()
	if player == null or not sound_on or _checking or now - _last_chime_ms < CHIME_GAP_MS:
		return
	_last_chime_ms = now
	player.play()


## Development aid: exercises the scene without a person and reports.
##   godot --headless --path game -- --self-check
## Runs a day and a half of game time through the same path as play (so the
## view is told about every bubble, notice and float), gives one order,
## checks the audio files loaded, and exits with code 0 only if all is well.
func _self_check() -> void:
	set_process(false)
	var problems: Array[String] = []
	var sounds: Array[Array] = [["day music", _music], ["evening music", _music_evening], ["talk chime", _chime_talk],
			["notice chime", _chime_notice], ["day ambience", _ambience_day], ["night ambience", _ambience_night]]
	for effect: Array in SFX:
		sounds.append(["%s sound (%s)" % [effect[0], effect[1]], _sfx.get(effect[0])])
	for entry: Array in sounds:
		var player: AudioStreamPlayer = entry[1]
		if player == null or player.stream == null or player.stream.get_length() <= 0.0:
			problems.append("%s did not load" % entry[0])
		else:
			print("SELF-CHECK  %s loaded, %.2f seconds, on the %s bus" % [entry[0], player.stream.get_length(), player.bus])
			if player.bus != (MUSIC_BUS if (entry[0] as String).ends_with("music") else SOUNDS_BUS):
				problems.append("%s is on the wrong bus" % entry[0])
	for entry: Array in [["day music", _music], ["evening music", _music_evening], ["day ambience", _ambience_day], ["night ambience", _ambience_night]]:
		var looped: AudioStreamPlayer = entry[1]
		if looped != null and not (looped.stream as AudioStreamOggVorbis).loop:
			problems.append("%s is not set to loop" % entry[0])
	for entry: Array in [[0, 0.0], [300, 0.25], [720, 1.0], [1170, 0.5], [1260, 0.0]]:
		if not is_equal_approx(day_share(entry[0]), entry[1]):
			problems.append("ambience mix at minute %d is %.2f, expected %.2f" % [entry[0], day_share(entry[0]), entry[1]])
	print("SELF-CHECK  ambience follows the clock: day share %.2f at noon, %.2f at 19:30, %.2f at midnight" \
			% [day_share(720), day_share(1170), day_share(0)])
	for entry: Array in [[0, 1.0], [285, 0.75], [330, 0.0], [720, 0.0], [1140, 0.5], [1170, 1.0], [1380, 1.0]]:
		if not is_equal_approx(evening_share(entry[0]), entry[1]):
			problems.append("music mix at minute %d is %.2f, expected %.2f" % [entry[0], evening_share(entry[0]), entry[1]])
	print("SELF-CHECK  music follows the clock: evening share %.2f at noon, %.2f at 19:00, %.2f at midnight" \
			% [evening_share(720), evening_share(1140), evening_share(0)])
	_note_anything_playing(problems, "at the start of the check")
	var refusal: String = simulation.give_order(selected_id, {"kind": "go_home"})
	if refusal != "":
		problems.append("an order to the player's household was refused: " + refusal)
	var before: String = simulation.clock.describe()
	for step: int in 2160:
		simulation.advance_minutes(1)
		world_view.after_ticks()
		_watch(true)
		if step % 60 == 0:
			world_view.queue_redraw()
			hud.refresh(selected_id, speed_index, music_on, sound_on)
			await get_tree().process_frame
	print("SELF-CHECK  ran from %s to %s" % [before, simulation.clock.describe()])
	print("SELF-CHECK  %d events in the log; %d people have a bubble" % [simulation.state.event_log.size(), _last_activity.size()])
	if simulation.state.event_log.is_empty():
		problems.append("nothing happened in a day and a half")
	for building_id: String in simulation.area.sorted_building_ids():
		_show_building(building_id)
	hud.close_sheet()
	_check_people_and_stories(problems)
	_show_week(_week_start, "This week so far")
	if not hud.sheet_is_open():
		problems.append("the week summary did not open")
	hud.close_sheet()
	# Save and load through the menu's own path, into a scratch folder.
	save_path = OS.get_temp_dir().path_join("neighborhood_selfcheck_%d" % OS.get_process_id()).path_join("saved_game.json")
	var saved_hash: String = simulation.state_hash()
	var user_thumb: String = ProjectSettings.globalize_path("user://saved_game.png")
	var user_thumb_time: int = FileAccess.get_modified_time(user_thumb) if FileAccess.file_exists(user_thumb) else -1
	hud.close_sheet()
	_show_menu()
	var menu: MenuCard = hud.sheet_page() as MenuCard
	if menu == null or menu.button_labels() != MENU_BUTTONS:
		problems.append("the menu card does not have the buttons %s" % str(MENU_BUTTONS))
	else:
		print("SELF-CHECK  the menu card has %s" % ", ".join(PackedStringArray(MENU_BUTTONS)))
	var picture: Image = _capture_map()
	if picture == null or picture.get_size() != THUMB_SIZE:
		problems.append("the map could not be pictured for the saved game")
	var save_problem: String = _save_game()
	if save_problem != "":
		problems.append("saving from the menu failed: " + save_problem)
	if FileAccess.file_exists(_thumbnail_path()):
		problems.append("the self-check wrote a picture beside its saved game")
	var preview: Dictionary = _save_preview()
	if not preview["exists"] or not (preview["text"] as String).contains(SimDate.weekday_name(simulation.clock.day_index)) or preview["texture"] != null:
		problems.append("the saved game's preview is wrong: %s" % str(preview))
	else:
		print("SELF-CHECK  saved game preview reads \"%s\" with no picture written" % preview["text"])
	simulation.advance_minutes(120)
	# A saved game loads with the scenario it records, whatever New game
	# would start: here New game is pointed at no scenario at all.
	var new_game_scenario: String = scenario_id
	scenario_id = "(none)"
	var load_problem: String = _load_game()
	scenario_id = new_game_scenario
	if load_problem != "":
		problems.append("loading from the menu failed: " + load_problem)
	elif simulation.state_hash() != saved_hash:
		problems.append("the loaded game is not the game that was saved")
	else:
		print("SELF-CHECK  saved and loaded through the menu, with the save's own scenario (%s); the state is identical" % simulation.world["scenario"]["id"])
	if hud.story_cards.count() != 0:
		problems.append("a loaded game showed story cards for what was already true")
	var thumb_time: int = FileAccess.get_modified_time(user_thumb) if FileAccess.file_exists(user_thumb) else -1
	if thumb_time != user_thumb_time:
		problems.append("the self-check wrote user://saved_game.png")
	else:
		print("SELF-CHECK  no saved-game picture was written")
	hud.close_sheet()
	DirAccess.remove_absolute(save_path)
	DirAccess.remove_absolute(save_path.get_base_dir())
	if _last_activity.size() != simulation.state.people.size():  # one per resident
		problems.append("not everyone has an activity bubble")
	_check_place_words(problems)
	_check_help_and_focus(problems)
	await _check_postcard_and_folds(problems)
	await _check_front_screens(problems)
	_check_weeks(problems)
	_note_anything_playing(problems, "by the end of the check")
	if problems.is_empty():
		print("SELF-CHECK  no sound played: none of the %d players was ever started" % _audio_players().size())
	for problem: String in problems:
		print("SELF-CHECK  PROBLEM: " + problem)
	print("SELF-CHECK  %s" % ("passed" if problems.is_empty() else "FAILED"))
	get_tree().quit(0 if problems.is_empty() else 1)


## Part of the self-check: the person page opens for a neighbor and for one of
## the household, from the street's person menu and from the panel, lists
## only people met (warmest first) and counts the week as the log does, and
## reading it changes nothing in the simulation. A story card shows, opens the
## page with a click, and a loaded game announces nothing already true.
func _check_people_and_stories(problems: Array[String]) -> void:
	var hash_before: String = simulation.state_hash()
	var records_before: int = simulation.state.relationships.size()
	var members: Array = simulation.state.households[simulation.state.player_household_id()]["member_ids"]
	var neighbor: String = ""
	var best: int = -1
	for person_id: String in simulation.state.sorted_person_ids():
		if _is_players(person_id):
			continue
		var met: int = 0
		for key: String in simulation.state.relationships:
			if (key as String).split("|").has(person_id):
				met += 1
		if met > best:
			best = met
			neighbor = person_id
	var member: String = members[members.size() - 1]
	if not world_view.person_info_requested.is_connected(_show_person) or not world_view.person_talk_requested.is_connected(_on_person_talk_requested):
		problems.append("the street's person menu is not connected to the person page and Talk")
	# The household orders in the person menu (D-062, D-063): offered for a
	# neighbor, greyed with the simulation's own reason, and a refused one
	# changes nothing when chosen.
	if not world_view.person_order_requested.is_connected(_on_person_order_requested):
		problems.append("the person menu's household orders are not connected")
	var menu_viewer: String = selected_id
	if _is_players(menu_viewer):
		world_view.selected_id = menu_viewer
		world_view.open_person_menu(neighbor)
		var rows: Dictionary = {}
		for item: Array in world_view.person_menu_items():
			rows[item[0]] = item
		world_view.close_person_menu()
		var meals_reason: String = simulation.order_refusal(menu_viewer, _household_order(neighbor, "bring_meals"))
		var invite_reason: String = simulation.order_refusal(menu_viewer, _household_order(neighbor, "invite"))
		if not rows.has("meals") or not rows.has("invite"):
			problems.append("the person menu has no Bring meals or Invite row for a neighbor")
		elif str(rows["meals"][2]) != meals_reason or str(rows["invite"][2]) != invite_reason:
			problems.append("the person menu's greyed reasons differ from the simulation's")
		else:
			var hash_before_menu: String = simulation.state_hash()
			if meals_reason != "":
				_on_person_order_requested(neighbor, "bring_meals")
			if simulation.state_hash() != hash_before_menu:
				problems.append("choosing a greyed Bring meals row changed the game")
			else:
				print("SELF-CHECK  person menu offers \"%s\" (%s) and \"%s\" (%s)" % [rows["meals"][1], "greyed: " + meals_reason if meals_reason != "" else "available",
						rows["invite"][1], "greyed: " + invite_reason if invite_reason != "" else "available"])
	for entry: Array in [["neighbor", neighbor, func() -> void: world_view.person_info_requested.emit(neighbor)],
			["household member", member, func() -> void: hud.person_info_requested.emit(member)]]:
		(entry[2] as Callable).call()
		var page: PersonPage = hud.sheet_page() as PersonPage
		if page == null:
			problems.append("the person page did not open for a %s" % entry[0])
			continue
		var person_id: String = entry[1]
		var listed: Array[String] = page.neighbor_ids()
		var warmth: int = 1000000
		var ordered: bool = true
		for other: String in listed:
			var key: String = Records.relationship_key(person_id, other)
			var record: Dictionary = simulation.state.relationships.get(key, {})
			if record.is_empty() or record["kin"]:
				problems.append("the person page lists %s, whom %s has not met" % [other, person_id])
				break
			var both: int = simulation.state.regard(person_id, other) + simulation.state.regard(other, person_id)
			ordered = ordered and both <= warmth
			warmth = both
		if not ordered:
			problems.append("the person page's neighbors are not warmest first")
		var talks: int = 0
		var minutes: int = 0
		var first_day: int = WeekSummary.week_start(simulation.clock.day_index)
		for event: Dictionary in simulation.state.event_log:
			if event["type"] == "conversation" and int(event["day"]) >= first_day and (event["a"] == person_id or event["b"] == person_id):
				talks += 1
				minutes += int(event["minutes"])
		var counts: Dictionary = page.week_counts()
		if counts["talks"] != talks or counts["minutes"] != minutes:
			problems.append("the person page counts %s, the log %d talks and %d minutes" % [str(counts), talks, minutes])
		else:
			print("SELF-CHECK  person page for a %s (%s): %d met, %d talks, %d minutes this week" % [
				entry[0], Describe.given_name(simulation, person_id), listed.size(), talks, minutes,
			])
		hud.close_sheet()
	if simulation.state_hash() != hash_before or simulation.state.relationships.size() != records_before:
		problems.append("opening person pages changed the simulation")
	else:
		print("SELF-CHECK  the person pages changed nothing in the simulation")

	# Story cards: some were shown in the day and a half just played; one more
	# is added here and clicked, which opens the person page.
	var during_play: int = hud.story_cards.shown_total
	_story("meet", [members[0], neighbor] as Array[String], "%s meets %s" % [Describe.given_name(simulation, members[0]), Describe.given_name(simulation, neighbor)], neighbor)
	if hud.story_cards.count() < 1:
		problems.append("a story card did not show")
	elif not hud.story_cards.click_newest() or not hud.sheet_page() is PersonPage:
		problems.append("clicking a story card did not open the person page")
	else:
		print("SELF-CHECK  %d story cards during play; a card opened %s's page when clicked" % [during_play, Describe.given_name(simulation, neighbor)])
	hud.close_sheet()
	for extra: int in 5:
		_story("friends", [members[0], neighbor] as Array[String], "test", neighbor)
	if hud.story_cards.count() > StoryCards.MAX_CARDS:
		problems.append("more than %d story cards showed at once" % StoryCards.MAX_CARDS)
	hud.story_cards.clear()


func _audio_players() -> Array[AudioStreamPlayer]:
	var players: Array[AudioStreamPlayer] = []
	for child: Node in get_children():
		if child is AudioStreamPlayer:
			players.append(child as AudioStreamPlayer)
	return players


## Part of the self-check: the badge on the street says what the area data
## says the place is (made up, or a real street with invented people), and a
## researched place's buildings show their record with a credit line.
func _check_place_words(problems: Array[String]) -> void:
	var place: Dictionary = _place_words()
	var shown: Array[String] = hud.badge_lines()
	if shown != Array(place["badge"], TYPE_STRING, "", null):
		problems.append("the place badge reads %s, the area data %s" % [str(shown), str(place["badge"])])
	else:
		print("SELF-CHECK  place badge (%s): %s" % ["made-up street" if place["fictional"] else "researched street", " / ".join(PackedStringArray(shown))])
	if place["fictional"] != simulation.area.placeholder:
		problems.append("the place words disagree with the area about whether it is made up")
	var documented: int = 0
	for building_id: String in simulation.area.sorted_building_ids():
		var info: Dictionary = BuildingInfo.describe(simulation, building_id)
		if info["exterior"]["documented"]:
			documented += 1
			if (info["exterior"]["readings"] as Array).is_empty() or str(info["exterior"]["credit_line"]) == "":
				problems.append("%s is documented but its page has no readings or no credit line" % building_id)
	if simulation.area.placeholder and documented > 0:
		problems.append("a made-up street has documented buildings")
	elif not simulation.area.placeholder and documented != simulation.area.buildings.size():
		problems.append("only %d of %d buildings on a researched street show a record" % [documented, simulation.area.buildings.size()])
	else:
		print("SELF-CHECK  %d of %d buildings show a historical record" % [documented, simulation.area.buildings.size()])


## Part of the self-check: the check must play nothing at all.
func _note_anything_playing(problems: Array[String], when: String) -> void:
	for player: AudioStreamPlayer in _audio_players():
		if player.playing or player.get_playback_position() > 0.0:
			problems.append("%s is playing %s" % [player.stream.resource_path if player.stream.resource_path != "" else str(player), when])


## Part of the self-check: clicking the newest feed line finds it on the
## street, "How to play" opens and closes with the clock stopped meanwhile,
## and F12 writes no picture during the check.
func _check_help_and_focus(problems: Array[String]) -> void:
	hud.refresh(selected_id, speed_index, music_on, sound_on)
	_last_focus = []
	if not hud.focus_feed_line(0):
		problems.append("clicking the newest feed line found nothing to show")
	elif _last_focus.is_empty() or not _focus_ring.is_showing():
		problems.append("the feed line did not move the camera and mark the place")
	else:
		print("SELF-CHECK  the newest feed line shows %s %s on the street" % _last_focus)
	speed_index = 1
	_open_help()
	if not _help_sheet.is_open() or speed_index != 0:
		problems.append("How to play did not open, or did not stop the clock")
	_help_sheet.close()
	if _help_sheet.is_open() or speed_index != 1:
		problems.append("closing How to play did not give the clock back its speed")
	else:
		print("SELF-CHECK  How to play opened and closed; the clock stopped meanwhile")
	var pictures: String = ProjectSettings.globalize_path(PICTURES_DIR)
	var before: int = DirAccess.get_files_at(pictures).size() if DirAccess.dir_exists_absolute(pictures) else 0
	var written: String = _save_picture()
	var after: int = DirAccess.get_files_at(pictures).size() if DirAccess.dir_exists_absolute(pictures) else 0
	if written != "" or after != before:
		problems.append("F12 saved a picture during the self-check")
	else:
		print("SELF-CHECK  F12 saved no picture during the check")
	_check_keys_and_background(problems)
	_check_feed(problems)


## Part of the self-check: each feed filter shows only its kind of news, and
## a folded group opens on a click and closes again.
func _check_feed(problems: Array[String]) -> void:
	hud.set_feed_filter("neighbors")
	var kinds: Array[String] = hud.feed_line_kinds()
	var more: int = kinds.find("more")
	if more < 0:
		print("SELF-CHECK  no folded lines in the Neighbors feed to open (nothing to check)")
	else:
		hud.click_feed_line(more)
		var opened: Array[String] = hud.feed_line_kinds()
		if opened.size() > more and opened[more] == "more":
			problems.append("clicking a folded feed line did not open it")
		else:
			var less: int = opened.find("less")
			if less >= 0:
				hud.click_feed_line(less)
			print("SELF-CHECK  the Neighbors feed folded similar talks, and a click opened them")
	for filter_id: String in ["money", "household"]:
		hud.set_feed_filter(filter_id)
		hud.feed_line_kinds()
	hud.set_feed_filter("all")


## Part of the self-check: Tab and Shift+Tab move through the household and
## find them on the street, L moves through the street label settings, and the
## clock stops in the background and carries on after. Keys go through the
## viewport, as a player's would.
func _check_keys_and_background(problems: Array[String]) -> void:
	var first: String = selected_id
	_press_key(KEY_TAB, false)
	var after_tab: String = selected_id
	_press_key(KEY_TAB, true)
	if after_tab == first or not _is_players(after_tab) or selected_id != first:
		problems.append("Tab and Shift+Tab did not move through the household and back")
	elif _last_focus != ["person", first]:
		problems.append("Tab did not find the selected person on the street")
	else:
		print("SELF-CHECK  Tab went from %s to %s and Shift+Tab back" % [Describe.given_name(simulation, first), Describe.given_name(simulation, after_tab)])
	var modes: Array[int] = []
	for press: int in LABEL_MODE_NAMES.size():
		_press_key(KEY_L, false)
		modes.append(world_view.label_mode)
	if modes != [WorldView.LABELS_HOUSEHOLD, WorldView.LABELS_NONE, WorldView.LABELS_ALL]:
		problems.append("L gave the label settings %s" % str(modes))
	else:
		print("SELF-CHECK  L moved the street labels through household, hover only and everyone")
	speed_index = 2
	_on_background(true)
	var paused: bool = speed_index == 0
	_on_background(false)
	_settings["pause_in_background"] = false
	_on_background(true)
	var kept_on: bool = speed_index == 2
	_on_background(false)
	_settings["pause_in_background"] = true
	if not paused or speed_index != 2 or not kept_on:
		problems.append("pausing in the background did not stop and restart the clock as set")
	else:
		print("SELF-CHECK  the clock stopped in the background and carried on at the same speed")
	speed_index = 1


func _press_key(key: Key, shift: bool) -> void:
	var press: InputEventKey = InputEventKey.new()
	press.keycode = key
	press.shift_pressed = shift
	press.pressed = true
	get_viewport().push_input(press)
	var release: InputEventKey = press.duplicate() as InputEventKey
	release.pressed = false
	get_viewport().push_input(release)


## Part of the self-check: V brings the postcard view (panels away, the map
## filling the screen, the cutaway hidden, the fictional-street badge still
## on screen) and Esc brings everything back where it was; both cards fold
## to their header and open again. None of it writes the settings file.
func _check_postcard_and_folds(problems: Array[String]) -> void:
	hud.close_sheet()
	var settings_file: String = ProjectSettings.globalize_path(SETTINGS_PATH)
	var file_before: int = FileAccess.get_modified_time(settings_file) if FileAccess.file_exists(settings_file) else -1
	var screen: Rect2 = Rect2(Vector2.ZERO, WorldView.VIEW_SIZE)
	var before: Dictionary = hud.panel_rects()
	_press_key(KEY_V, false)
	var arrived: bool = await _settle_layout(POSTCARD_MAP_RECT)
	var rects: Dictionary = hud.panel_rects()
	if not _postcard or not hud.is_postcard() or not arrived:
		problems.append("V did not bring the postcard view (map now %s)" % str(world_view.get_map_rect()))
	elif world_view.interior_visible:
		problems.append("the home cutaway still shows in the postcard view")
	elif screen.intersects(rects["side"]) or screen.intersects(rects["feed"]) or screen.intersects(rects["goals"]) or screen.intersects(rects["top"]):
		problems.append("a panel is still on screen in the postcard view: %s" % str(rects))
	elif rects["slim"].size.y > POSTCARD_MAP_RECT.position.y or not screen.encloses(rects["slim"]):
		problems.append("the postcard view's strip is not a slim bar along the top: %s" % str(rects["slim"]))
	elif not hud.badge_on_screen():
		problems.append("the place badge left the screen in the postcard view")
	else:
		print("SELF-CHECK  V: postcard view, map %s, panels away, the place badge still on screen" % str(world_view.get_map_rect()))
	_press_key(KEY_ESCAPE, false)
	arrived = await _settle_layout(WorldView.MAP_RECT)
	rects = hud.panel_rects()
	if _postcard or hud.is_postcard() or not arrived or not world_view.interior_visible:
		problems.append("Esc did not leave the postcard view")
	elif rects["side"] != before["side"] or rects["goals"] != before["goals"] or rects["feed"].position != before["feed"].position \
			or rects["top"].position != before["top"].position or not screen.encloses(rects["top"]):
		problems.append("the panels did not come back where they were: %s, before %s" % [str(rects), str(before)])
	elif not hud.badge_on_screen() or hud.sheet_page() != null:
		problems.append("the badge is off screen or a sheet opened after the postcard view")
	else:
		print("SELF-CHECK  Esc: back to the panels, each where it was")

	hud.toggle_fold("interior")
	hud.toggle_fold("goals")
	await _settle_layout(WorldView.MAP_RECT)
	var folded: Dictionary = hud.panel_rects()
	var goals_before: Rect2 = before["goals"]
	if world_view.interior_visible or not bool(_settings["fold_interior"]) or not bool(_settings["fold_goals"]):
		problems.append("folding the cards did not hide the cutaway or was not kept in the settings")
	elif folded["interior"].size.y > Hud.INTERIOR_HEAD + 0.5 or folded["goals"].size.y > goals_before.size.y / 2.0 \
			or folded["goals"].position.y >= goals_before.position.y:
		problems.append("the folded cards are not header strips: %s" % str(folded))
	else:
		print("SELF-CHECK  both cards folded to header strips (%d and %d px tall); the things to try moved up" % [folded["interior"].size.y, folded["goals"].size.y])
	hud.toggle_fold("interior")
	hud.toggle_fold("goals")
	await _settle_layout(WorldView.MAP_RECT)
	if not world_view.interior_visible or hud.panel_rects()["goals"] != goals_before or bool(_settings["fold_interior"]) or bool(_settings["fold_goals"]):
		problems.append("opening the cards again did not put them back: %s" % str(hud.panel_rects()["goals"]))
	else:
		print("SELF-CHECK  both cards opened again where they were")
	var file_after: int = FileAccess.get_modified_time(settings_file) if FileAccess.file_exists(settings_file) else -1
	if file_after != file_before:
		problems.append("the postcard view or folding wrote the settings file during the check")


## Waits for the panels and the map to finish moving; false if they had not
## after two seconds' worth of frames.
func _settle_layout(map_target: Rect2) -> bool:
	for frame: int in 120:
		await get_tree().process_frame
		if not hud.layout_moving() and world_view.get_map_rect().is_equal_approx(map_target):
			return true
	return false


## Part of the self-check: from the second week the paper compares the week
## with the last, both "so far" in the middle of the week and once it is
## over; the menu says which week it is. Runs the new game on into its third
## week (headless, as the reports only read the log).
func _check_weeks(problems: Array[String]) -> void:
	var start: int = _start_day()
	simulation.advance_minutes((start + 8 - simulation.clock.day_index) * 1440 + (720 - simulation.clock.minute_of_day))
	_week_start = WeekSummary.week_start(simulation.clock.day_index)
	_show_week(_week_start, "This week so far")
	var paper: WeekPaper = hud.sheet_page() as WeekPaper
	if paper == null or paper.comparison_lines().size() != 2 or not paper.comparison_lines()[0].begins_with("So far"):
		problems.append("the second week's paper, mid-week, did not compare it with the first: %s" % (str(paper.comparison_lines()) if paper != null else "no paper"))
	else:
		print("SELF-CHECK  mid-week 2 paper: %s" % " ".join(PackedStringArray(paper.comparison_lines())))
	hud.close_sheet()
	if not _week_so_far().contains("WEEK 2"):
		problems.append("the menu does not say it is week 2")
	simulation.advance_minutes((start + 14 - simulation.clock.day_index) * 1440 + (60 - simulation.clock.minute_of_day))
	_show_week(WeekSummary.week_start(simulation.clock.day_index - 1), "The week that was", true)
	paper = hud.sheet_page() as WeekPaper
	if paper == null or paper.comparison_lines().size() != 2 or paper.comparison_lines()[0].begins_with("So far"):
		problems.append("the paper at the end of week 2 did not compare it with week 1, or carried the first week's lead")
	else:
		print("SELF-CHECK  end of week 2 paper: %s" % " ".join(PackedStringArray(paper.comparison_lines())))
	hud.close_sheet()


## Part of the self-check: the settings sheet changes the volume live, the
## game can go back to the title and start again, and none of it writes the
## settings file.
func _check_front_screens(problems: Array[String]) -> void:
	var settings_file: String = ProjectSettings.globalize_path(SETTINGS_PATH)
	var file_before: int = FileAccess.get_modified_time(settings_file) if FileAccess.file_exists(settings_file) else -1
	_show_menu()
	_open_settings()
	if not _settings_sheet.is_open():
		problems.append("the settings sheet did not open")
	_settings_sheet.set_music_percent(40)
	var bus: int = AudioServer.get_bus_index(MUSIC_BUS)
	if bus == -1 or not is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.4)):
		problems.append("the music volume slider did not reach the music bus")
	elif _music == null or _music.bus != MUSIC_BUS or _chime_notice == null or _chime_notice.bus != SOUNDS_BUS:
		problems.append("the sounds are not routed through the Music and Sounds buses")
	else:
		print("SELF-CHECK  settings sheet opened; music volume 40%% is %.1f dB on the Music bus" % AudioServer.get_bus_volume_db(bus))
	_settings_sheet.choose_label_mode(WorldView.LABELS_HOUSEHOLD)
	_settings_sheet.choose_large_text(true)
	_settings_sheet.set_minimap(false)
	var labels_set: bool = world_view.label_mode == WorldView.LABELS_HOUSEHOLD
	var large_set: bool = hud.is_large_text() and not world_view.minimap_visible
	_settings_sheet.choose_label_mode(WorldView.LABELS_ALL)
	_settings_sheet.choose_large_text(false)
	_settings_sheet.set_minimap(true)
	if not labels_set or not large_set:
		problems.append("the settings sheet did not reach the street labels, the text size or the mini-map")
	elif world_view.label_mode != WorldView.LABELS_ALL or hud.is_large_text() or not world_view.minimap_visible:
		problems.append("the street labels, the text size or the mini-map did not go back")
	else:
		print("SELF-CHECK  settings switched the street labels, Large text and the mini-map, and back")
	_settings_sheet.close()
	if not hud.sheet_is_open():
		problems.append("closing the settings sheet also closed the menu under it")

	await _go_to_title()
	if world_view != null or hud != null or not _title.visible:
		problems.append("Main menu did not return to the title screen")
	elif _title.button_count() != 5:
		problems.append("the title screen has %d buttons, expected 5" % _title.button_count())
	else:
		print("SELF-CHECK  returned to the title screen; Continue is %s" % ("enabled" if FileAccess.file_exists(save_path) else "disabled (no saved game)"))
	_open_settings()
	_settings_sheet.close()
	await _on_new_game()
	if world_view == null or _title.visible or not hud.sheet_is_open():
		problems.append("New game from the title did not start a game with the welcome card")
	else:
		print("SELF-CHECK  started a new game from the title; the welcome card is open")
	hud.close_sheet()
	var file_after: int = FileAccess.get_modified_time(settings_file) if FileAccess.file_exists(settings_file) else -1
	if file_after != file_before:
		problems.append("the self-check wrote the settings file")
	else:
		print("SELF-CHECK  the settings file was not written")


## Opens the sheet asked for with "--show <name>" before a screenshot.
func _show_for_screenshot() -> void:
	match _screenshot_sheet:
		"building":
			# The player's home: on a researched street, its record.
			_show_building(simulation.state.households[simulation.state.player_household_id()]["home_id"])
		"store":
			_show_building(simulation.area.institution_of_kind("store"))
		"neighbor":
			# The first building other than the player's home that someone lives in.
			var own_home: String = simulation.state.households[simulation.state.player_household_id()]["home_id"]
			for building_id: String in simulation.area.sorted_building_ids():
				if building_id != own_home and not (BuildingInfo.describe(simulation, building_id)["households"] as Array).is_empty():
					_show_building(building_id)
					break
		"menu":
			_show_menu()
		"week":
			_show_week(WeekSummary.week_start(simulation.clock.day_index - 1), "The week that was", true)
		"welcome":
			_show_welcome()
		"settings":
			_open_settings()
		"paused":
			speed_index = 0
			_fx.set_paused(true)
		"banner":
			_fx.show_day(simulation.clock.day_index)
		"leave":
			_confirm_main_menu()
		"tip":
			_tip("select")
		"help":
			_open_help()
		"person":
			_show_person(_screenshot_neighbor())
		"member":
			_show_person(selected_id)
		"story":
			_screenshot_stories()
		"postcard":
			_set_postcard(true, false)
		"folded":
			hud.set_folded("interior", true, false)
			hud.set_folded("goals", true, false)
		"person_menu":
			_screenshot_person_menu()


## For "--show visit": the selected member invites the neighbor they know
## best, and the game runs until that neighbor has accepted (or two days
## pass); the few minutes the screenshot then plays bring them in, with the
## story card. Screenshots are never saved.
func _screenshot_visit() -> void:
	var guest: String = _screenshot_neighbor()
	var refusal: String = simulation.give_order(selected_id, {"kind": "invite", "other_id": guest})
	if refusal != "":
		push_warning("Screenshot visit: " + refusal)
		return
	for minute: int in 2 * SimDate.MINUTES_PER_DAY:
		if simulation.state.invitation.get("status", "") == "coming":
			break
		simulation.tick()
	_remember_pairs()


## For "--show person_menu": the person menu over a neighbor who is out on
## the street, preferring one whose household could do with meals.
func _screenshot_person_menu() -> void:
	var chosen: String = ""
	for person_id: String in simulation.state.sorted_person_ids():
		var person: Dictionary = simulation.state.people[person_id]
		if _is_players(person_id) or person["at"] != Records.AT_OUTSIDE:
			continue
		if chosen == "":
			chosen = person_id
		if simulation.order_refusal(selected_id, {"kind": "bring_meals", "household_id": person["household_id"]}) == "":
			chosen = person_id
			break
	if chosen != "":
		world_view.open_person_menu(chosen)


## The neighbor the selected person knows best, for screenshots of the person
## page (the first neighbor if they have met nobody).
func _screenshot_neighbor() -> String:
	var best: String = ""
	var warmth: int = -1000000
	for person_id: String in simulation.state.sorted_person_ids():
		if _is_players(person_id):
			continue
		if best == "":
			best = person_id
		var key: String = Records.relationship_key(selected_id, person_id)
		if simulation.state.relationships.has(key):
			var both: int = simulation.state.regard(selected_id, person_id) + simulation.state.regard(person_id, selected_id)
			if both > warmth:
				warmth = both
				best = person_id
	return best


## Story cards for a screenshot, from what really happened: the household's
## latest first meeting and payday in the log, and a friendship if there is
## one; otherwise a first meeting with the best-known neighbor.
func _screenshot_stories() -> void:
	var log: Array = simulation.state.event_log
	var shown: int = 0
	for index: int in range(log.size() - 1, -1, -1):
		var event: Dictionary = log[index]
		if event["type"] == "conversation" and event["first_meeting"] and _is_players(event["a"]) != _is_players(event["b"]):
			_story_pairs.erase(Records.relationship_key(event["a"], event["b"]))
			_story_for_talk(event)
			shown += 1
			break
	for key: String in simulation.state.relationships:
		var record: Dictionary = simulation.state.relationships[key]
		if not record["kin"] and _is_players(record["a"]) != _is_players(record["b"]) and _pair_standing(record) == "friends":
			var ours: String = record["a"] if _is_players(record["a"]) else record["b"]
			var other: String = record["b"] if ours == record["a"] else record["a"]
			_story("friends", [ours, other] as Array[String], "%s and %s are friends" % [Describe.given_name(simulation, ours), Describe.given_name(simulation, other)], other)
			shown += 1
			break
	if shown == 0:
		var other: String = _screenshot_neighbor()
		_story("meet", [selected_id, other] as Array[String], "%s meets %s" % [Describe.given_name(simulation, selected_id), Describe.given_name(simulation, other)], other)


## A short welcome at the start of a new game: what this is, and the controls.
func _show_welcome() -> void:
	var household: String = simulation.state.households[simulation.state.player_household_id()]["name"]
	var place: Dictionary = Describe.place(simulation.area, simulation.state.households[simulation.state.player_household_id()]["home_id"])
	var lines: Array[String] = [
		"You look after the [b]%s[/b] for one week in spring 1950, minute by minute. The neighbors live their own lives, and so does your family unless you step in." % household,
		"",
		"[color=#ffeb8c]%s[/color]" % place["welcome"],
		"",
		"[b]Playing[/b]",
		"[ul]Click someone in your household (in blue), then click a neighbor to talk, a house to visit, or a room in [i]Inside your home[/i].",
		"Right-click any building to read about it.[/ul]",
		"",
		"[b]Keys[/b]",
		"  [b]Space[/b] pause      [b]1 2 3[/b] speed      [b]Esc[/b] menu and settings",
		"  [b]M[/b] music on or off      [b]N[/b] sounds on or off      [b]F11[/b] full screen",
		"  [b]Pinch[/b], [b]scroll[/b] or [b]+ -[/b] zoom      [b]Drag[/b], [b]two fingers[/b] or [b]arrows[/b] look around",
		"  [b]F[/b] follow the selected person      [b]Tab[/b] next family member      [b]L[/b] street labels",
		"  [b]R[/b] reset the view      [b]V[/b] postcard view      [b]H[/b] how to play      [b]F12[/b] save a picture",
		"",
		"Click a line in [i]What has happened[/i] to see where it happened.",
	]
	_open_sheet("Welcome to %s" % place["street"], "\n".join(lines), [], "Start the week")


## Development aid: run some minutes, save a picture of the screen, and quit.
func _take_screenshot() -> void:
	set_process(false)
	if _screenshot_sheet == "title":
		await get_tree().create_timer(3.2).timeout  # let the title fade in
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_screenshot_path)
		get_tree().quit()
		return
	simulation.advance_minutes(maxi(_screenshot_minutes - 3, 0))
	if _screenshot_sheet == "visit":
		_screenshot_visit()
	_watch(false)
	for i: int in mini(_screenshot_minutes, 3):
		simulation.advance_minutes(1)
		world_view.after_ticks()
		_watch(true)
	world_view.minute_fraction = 1.0
	world_view.selected_id = selected_id
	world_view.set_zoom(_screenshot_zoom)
	if _screenshot_look != "":
		world_view.center_on_building(_screenshot_look)
	world_view.queue_redraw()
	hud.refresh(selected_id, speed_index, music_on, sound_on)
	if _screenshot_feed != "":
		hud.set_feed_filter(_screenshot_feed)
	_show_for_screenshot()
	await get_tree().create_timer(0.6).timeout  # let bubbles finish popping
	# A few frames of the panel's own refresh, as in play, so lists that fit
	# themselves to their room once laid out have done so.
	for frame: int in 4:
		hud.refresh(selected_id, speed_index, music_on, sound_on)
		await get_tree().process_frame
	world_view.queue_redraw()
	hud.refresh(selected_id, speed_index, music_on, sound_on)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_screenshot_path)
	get_tree().quit()
