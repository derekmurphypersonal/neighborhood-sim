extends Node
## Everything heard: the two pieces of music, the outdoor ambience and the
## short interface sounds, their buses and volumes. Music and ambience follow
## the game's clock, which the owner passes in; nothing here is kept in a
## game. In the self-check the files are loaded and nothing is played.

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
	["goal", "chime_goal.ogg", -9.0], ["payday", "chime_payday.ogg", -9.0], ["talk", "chime_talk.ogg", -9.0], ["notice", "chime_notice.ogg", -9.0],
]
## Buttons with this look also tick quietly when the pointer comes onto them.
const HOVER_SOUND_BUTTONS: String = "TitleButton"
const DOOR_GAP_MS: int = 250
const HOVER_GAP_MS: int = 70
## The chimes, which are never closer together than CHIME_GAP_MS.
const CHIMES: Array[String] = ["goal", "payday", "talk", "notice"]
const CHIME_GAP_MS: int = 450
## Outdoor ambience sits well under the music. The day bed is full from 06:30
## to 18:30; it crossfades to the night crickets over dusk (18:30 to 20:30)
## and back over dawn (04:30 to 06:30). Times are minutes after midnight.
const AMBIENCE_DAY_FILE: String = "ambience_day.ogg"
const AMBIENCE_NIGHT_FILE: String = "ambience_night.ogg"
const AMBIENCE_VOLUME_DB: float = -19.0
## Rain takes the place of the birds and crickets while it falls; it is heard
## softly from indoors, and comes and goes over a second or two.
const AMBIENCE_RAIN_FILE: String = "ambience_rain.ogg"
const RAIN_VOLUME_DB: float = -15.0
const RAIN_FADE_PER_SECOND: float = 0.6
const DAWN_START: int = 270
const DAWN_END: int = 390
const DUSK_START: int = 1110
const DUSK_END: int = 1230
const SILENT_DB: float = -80.0
const MUSIC_BUS: String = "Music"
const SOUNDS_BUS: String = "Sounds"

var music_on: bool = true
var sound_on: bool = true
## The volumes, 0 to 1 (settings).
var music_volume: float = 1.0
var sound_volume: float = 1.0
## Set by the self-check: load everything, play nothing.
var silent: bool = false

var _music: AudioStreamPlayer
var _music_evening: AudioStreamPlayer
## How much of the evening piece is heard now, 0 to 1. Starts at 1: the title
## screen plays the evening piece.
var _music_mix: float = 1.0
## Interface sounds by name, and when each last played (for the gaps).
var _sfx: Dictionary = {}
var _sfx_last_ms: Dictionary = {}
var _ambience_day: AudioStreamPlayer
var _ambience_night: AudioStreamPlayer
var _ambience_rain: AudioStreamPlayer
## How loud the rain is heard now, 0 to 1.
var _rain: float = 0.0
var _last_chime_ms: int = 0
## The game's time of day in minutes, or -1 when no game is on screen.
var _minute: int = -1


## To be called every frame with the game's time of day, or -1 for none, and
## how hard it rains, 0 to 1.
func follow(minute_of_day: int, delta: float, rain: float = 0.0) -> void:
	_rain = move_toward(_rain, rain if minute_of_day >= 0 else 0.0, delta * RAIN_FADE_PER_SECOND)
	if _minute >= 0 and minute_of_day < 0:
		for player: AudioStreamPlayer in [_ambience_day, _ambience_night, _ambience_rain]:
			if player != null:
				player.volume_db = SILENT_DB
	_minute = minute_of_day
	_mix_music(delta)
	_mix_ambience()


## Loads every sound. Only when start_playing is true do the music and the
## ambience start; the self-check loads them without playing anything.
func setup(start_playing: bool) -> void:
	_make_bus(MUSIC_BUS)
	_make_bus(SOUNDS_BUS)
	_music = _player(MUSIC_FILE, SILENT_DB, MUSIC_BUS)
	_music_evening = _player(MUSIC_EVENING_FILE, SILENT_DB, MUSIC_BUS)
	for entry: Array in SFX:
		var effect: AudioStreamPlayer = _player(entry[1], entry[2], SOUNDS_BUS)
		if effect != null:
			_sfx[entry[0]] = effect
	_ambience_day = _player(AMBIENCE_DAY_FILE, SILENT_DB, SOUNDS_BUS)
	_ambience_night = _player(AMBIENCE_NIGHT_FILE, SILENT_DB, SOUNDS_BUS)
	_ambience_rain = _player(AMBIENCE_RAIN_FILE, SILENT_DB, SOUNDS_BUS)
	apply_volumes()
	for player: AudioStreamPlayer in [_music, _music_evening]:
		if player != null:
			(player.stream as AudioStreamOggVorbis).loop = true
			if start_playing:
				player.play()
				player.stream_paused = not music_on
	if _music == null and _music_evening == null:
		music_on = false
	_mix_music(0.0)
	for player: AudioStreamPlayer in [_ambience_day, _ambience_night, _ambience_rain]:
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


func apply_volumes() -> void:
	for entry: Array in [[MUSIC_BUS, music_volume], [SOUNDS_BUS, sound_volume]]:
		var index: int = AudioServer.get_bus_index(entry[0])
		if index == -1:
			continue
		var level: float = entry[1]
		AudioServer.set_bus_mute(index, level <= 0.0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(level, 0.001)))


## Loads a sound straight from the project folder, so no editor import step
## is needed; in an exported app, where only the imported one is, that. Returns
## null if the file is missing or unreadable.
func _player(file_name: String, volume_db: float, bus_name: String) -> AudioStreamPlayer:
	var path: String = ProjectSettings.globalize_path("res://audio/" + file_name)
	var stream: AudioStreamOggVorbis = null
	if OS.has_feature("template"):
		stream = load("res://audio/" + file_name) as AudioStreamOggVorbis
	elif FileAccess.file_exists(path):
		stream = AudioStreamOggVorbis.load_from_file(path)
	if stream == null:
		return null
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.bus = bus_name
	add_child(player)
	return player


func set_music(on: bool) -> void:
	music_on = on and (_music != null or _music_evening != null)
	if music_on and music_volume <= 0.0:
		# Switching on music that was turned right down brings it back up.
		music_volume = 0.5
		apply_volumes()
	for player: AudioStreamPlayer in [_music, _music_evening]:
		if player != null:
			player.stream_paused = not music_on
			if music_on and not player.playing:
				player.play()


## One toggle covers the chimes and the ambience; the music has its own.
func set_sound(on: bool) -> void:
	sound_on = on
	if on and sound_volume <= 0.0:
		sound_volume = 0.5
		apply_volumes()
	for player: AudioStreamPlayer in [_ambience_day, _ambience_night, _ambience_rain]:
		if player != null:
			player.stream_paused = not on
			if on and not player.playing:
				player.play()
	_mix_ambience()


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
	if _ambience_day == null or _ambience_night == null or _minute < 0:
		return
	if _ambience_rain != null:
		_ambience_rain.volume_db = _level_db(RAIN_VOLUME_DB, _rain) if sound_on else SILENT_DB
	if not sound_on:
		_ambience_day.volume_db = SILENT_DB
		_ambience_night.volume_db = SILENT_DB
		return
	var share: float = day_share(_minute)
	_ambience_day.volume_db = _ambience_db(sin(share * PI * 0.5) * (1.0 - 0.85 * _rain))
	_ambience_night.volume_db = _ambience_db(cos(share * PI * 0.5) * (1.0 - 0.85 * _rain))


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
	var target: float = 1.0 if _minute < 0 else evening_share(_minute)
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


## Plays a short interface sound by name, unless sounds are off. A sound with
## a gap is not repeated sooner than that. Nothing plays in the self-check.
func play(sound: String) -> void:
	var player: AudioStreamPlayer = _sfx.get(sound)
	if player == null or not sound_on or silent:
		return
	var now: int = Time.get_ticks_msec()
	if CHIMES.has(sound):
		if now - _last_chime_ms < CHIME_GAP_MS:
			return
		_last_chime_ms = now
	var gap: int = {"hover": HOVER_GAP_MS, "door_open": DOOR_GAP_MS, "door_close": DOOR_GAP_MS}.get(sound, 0)
	if gap > 0 and now - int(_sfx_last_ms.get(sound, -gap)) < gap:
		return
	_sfx_last_ms[sound] = now
	player.play()


## Called for every node that enters the tree: gives each button the click
## sound, and the main (title) buttons a quiet tick on hover. Catching them
## here covers buttons made later by any screen.
func watch_button(node: Node) -> void:
	if not node is BaseButton or node.has_meta("ui_sound"):
		return
	var button: BaseButton = node as BaseButton
	button.set_meta("ui_sound", true)
	button.pressed.connect(func() -> void: play("click"))
	if button.theme_type_variation == HOVER_SOUND_BUTTONS:
		button.mouse_entered.connect(func() -> void:
			if not button.disabled:
				play("hover"))


# --- For the self-check ---------------------------------------------------------

## What is wrong with the sounds: files that did not load, a wrong bus, a
## piece that does not loop, or a mix that does not follow the clock.
func problems() -> Array[String]:
	var found: Array[String] = []
	var all: Array[Array] = [["day music", _music], ["evening music", _music_evening], ["day ambience", _ambience_day], ["night ambience", _ambience_night], ["rain", _ambience_rain]]
	for entry: Array in all:
		if entry[1] != null and not ((entry[1] as AudioStreamPlayer).stream as AudioStreamOggVorbis).loop:
			found.append("%s is not set to loop" % entry[0])
	for effect: Array in SFX:
		all.append(["%s sound" % effect[0], _sfx.get(effect[0])])
	for entry: Array in all:
		var player: AudioStreamPlayer = entry[1]
		if player == null or player.stream == null or player.stream.get_length() <= 0.0:
			found.append("%s did not load" % entry[0])
		elif player.bus != (MUSIC_BUS if (entry[0] as String).ends_with("music") else SOUNDS_BUS):
			found.append("%s is on the wrong bus" % entry[0])
	for entry: Array in [[0, 0.0], [300, 0.25], [720, 1.0], [1170, 0.5], [1260, 0.0]]:
		if not is_equal_approx(day_share(entry[0]), entry[1]):
			found.append("ambience mix at minute %d is %.2f, expected %.2f" % [entry[0], day_share(entry[0]), entry[1]])
	for entry: Array in [[0, 1.0], [285, 0.75], [330, 0.0], [720, 0.0], [1140, 0.5], [1170, 1.0], [1380, 1.0]]:
		if not is_equal_approx(evening_share(entry[0]), entry[1]):
			found.append("music mix at minute %d is %.2f, expected %.2f" % [entry[0], evening_share(entry[0]), entry[1]])
	return found


func count() -> int:
	return get_child_count()


func anything_playing() -> bool:
	for child: Node in get_children():
		if (child as AudioStreamPlayer).playing or (child as AudioStreamPlayer).get_playback_position() > 0.0:
			return true
	return false
