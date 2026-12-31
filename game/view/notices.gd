extends VBoxContainer
## One-line notices at the top of the screen, under the place badge, for
## things that matter to the main character. Two at most at a time; each goes
## by itself. Presentation only.

const Look := preload("res://view/look.gd")

const SHOWN: int = 2
const SECONDS: float = 5.0
const FADE: float = 0.3
const MAX_WIDTH: float = 600.0

## Waiting to be shown.
var _queue: Array[String] = []
var _blocked: bool = false
## Everything said in this game, for the self-check.
var said: Array[String] = []


func setup() -> void:
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_left = 0
	offset_right = 0
	offset_top = 46
	offset_bottom = 46
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 5)


func say(text: String) -> void:
	said.append(text)
	if _queue.has(text) or get_children().any(func(note: Node) -> bool: return note.get_meta("text", "") == text):
		return  # once is enough
	_queue.append(text)
	while _queue.size() > SHOWN + 1:
		_queue.pop_front()


## Leaves out what was still waiting to be said: hours have been skipped.
func forget_waiting() -> void:
	_queue.clear()


## While the day's ribbon is up in the same place, notices make way.
func set_blocked(blocked: bool) -> void:
	_blocked = blocked
	visible = not blocked


func _process(_delta: float) -> void:
	if _blocked or _queue.is_empty() or get_child_count() >= SHOWN:
		return
	var text: String = _queue.pop_front()
	var note: PanelContainer = PanelContainer.new()
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box: StyleBoxFlat = Look.with_shadow(Look.with_border(Look.box(Color("#FFF6DC"), 14, 16, 5), Look.MUSTARD, 1), 5)
	note.add_theme_stylebox_override("panel", box)
	var width: float = ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.px(14)).x
	var words: Label = Look.wrapped(text, 14, minf(width + 6.0, MAX_WIDTH))
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_child(words)
	note.set_meta("text", text)
	add_child(note)
	note.modulate.a = 0.0
	var tween: Tween = note.create_tween()
	tween.tween_property(note, "modulate:a", 1.0, FADE)
	tween.tween_interval(SECONDS)
	tween.tween_property(note, "modulate:a", 0.0, FADE)
	tween.tween_callback(note.queue_free)
