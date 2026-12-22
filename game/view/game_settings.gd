extends RefCounted
## The player's settings (presentation only), kept between runs on this
## computer. The self-check and screenshots neither read nor write them, so
## they behave the same everywhere.

const PATH: String = "user://settings.cfg"
const DEFAULTS: Dictionary = {
	"music_volume": 1.0, "sound_volume": 1.0, "fullscreen": false, "music_on": true, "sound_on": true,
	# First-time tips: whether to show them, and the ones already shown (comma-separated IDs from tips.gd).
	"show_tips": true, "tips_seen": "",
	# Who wears a label on the street (world_view's LABELS_ values), and Large text.
	"street_labels": 1, "large_text": false,
	# Stop the clock while the window is in the background.
	"pause_in_background": true,
}

var values: Dictionary = DEFAULTS.duplicate()
## False in the self-check and for screenshots.
var kept: bool = true


func load_file() -> void:
	var file: ConfigFile = ConfigFile.new()
	if not kept or file.load(PATH) != OK:
		return
	for key: String in DEFAULTS:
		var value: Variant = file.get_value("settings", key, DEFAULTS[key])
		if typeof(value) == typeof(DEFAULTS[key]):
			values[key] = value
	values["music_volume"] = clampf(values["music_volume"], 0.0, 1.0)
	values["sound_volume"] = clampf(values["sound_volume"], 0.0, 1.0)
	values["street_labels"] = clampi(values["street_labels"], 0, 2)


func save_file() -> void:
	if not kept:
		return
	var file: ConfigFile = ConfigFile.new()
	for key: String in values:
		file.set_value("settings", key, values[key])
	file.save(PATH)
