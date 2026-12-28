extends PanelContainer
## Over the main character's card while they talk with someone: both faces,
## how they are talking, how far along it is, and "End talk"; and for a few
## moments afterwards how it went, in one sentence, with the new word for how
## the two stand when that has changed. Presentation only.

signal end_requested

const Look := preload("res://view/look.gd")
const Portrait := preload("res://view/portrait.gd")
const TalkWords := preload("res://view/talk_words.gd")
const Describe := preload("res://view/describe.gd")

const WIDTH: int = 325
const RESULT_SECONDS: float = 7.0
const READ_SECONDS: float = 3.5

var _sim: RefCounted
var _showing: String = ""  # "", "talk" or "result"
var _with: String = ""
var _left: float = 0.0
var _shown_for: float = 0.0
var _bar: Control
var _share: float = 0.0


func setup(sim: RefCounted) -> void:
	_sim = sim
	add_theme_stylebox_override("panel", Look.with_shadow(Look.with_border(Look.box(Color("#FFF9E8"), 14, 13, 10), Look.MUSTARD, 2), 8))
	visible = false


func showing() -> String:
	return _showing


## Follows the conversation, if there is one.
func refresh() -> void:
	var action: Dictionary = _sim.state.main_character()["action"]
	if action.get("kind", "") != "talk":
		if _showing == "talk":
			_clear()
		return
	# How the last one went is left up long enough to read, whoever comes next.
	if _showing == "result" and _shown_for < READ_SECONDS:
		return
	if _showing != "talk" or _with != action["other_id"]:
		_build_talk(action)
	var minutes: float = maxf(float(int(action["minutes"])), 1.0)
	_share = clampf(1.0 - float(int(action["ends_at"]) - _sim.clock.abs_minute()) / minutes, 0.0, 1.0)
	_bar.queue_redraw()


func _build_talk(action: Dictionary) -> void:
	var column: VBoxContainer = _fresh("talk", action["other_id"])
	var row: HBoxContainer = _faces("fine", "fine")
	column.add_child(row)
	var words: VBoxContainer = row.get_child(1)
	var approach: String = action["approach"]
	words.add_child(Look.wrapped(TalkWords.doing(_sim, approach, Describe.given_name(_sim, _with)), 15, _words_width(), Look.INK, true))
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 8)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(func() -> void:
		_bar.draw_style_box(Look.box(Look.PAPER_DARK, 4), Rect2(Vector2.ZERO, _bar.size))
		_bar.draw_style_box(Look.box(Look.MUSTARD, 4), Rect2(Vector2.ZERO, Vector2(maxf(_bar.size.x * _share, 8.0), _bar.size.y))))
	words.add_child(_bar)
	var end: Button = Look.button("End talk", func() -> void: end_requested.emit(), "", 12)
	end.size_flags_horizontal = Control.SIZE_SHRINK_END
	words.add_child(end)


## Says how a talk went (talk_words.gd's result).
func show_result(result: Dictionary) -> void:
	var column: VBoxContainer = _fresh("result", result["other_id"])
	# Longer words are left up longer.
	_left = RESULT_SECONDS + maxf(float(str(result["text"]).length()) - 80.0, 0.0) * 0.05
	var mine: String = "happy" if result["mood"] == "happy" else "fine"
	var row: HBoxContainer = _faces(mine, result["mood"])
	column.add_child(row)
	var words: VBoxContainer = row.get_child(1)
	words.add_child(Look.wrapped(result["text"], 15, _words_width(), Look.INK, true))
	if result["word"] != "":
		var pill: PanelContainer = PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pill.add_theme_stylebox_override("panel", Look.box(Look.WORD_COLORS[result["word"]], 9, 10, 1))
		pill.add_child(Look.label(result["word"], 13, Look.PANEL, true))
		words.add_child(pill)
	_shown_for = 0.0
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func _process(delta: float) -> void:
	if _showing == "result" and visible:
		_left -= delta
		_shown_for += delta
		if _left <= 0.0:
			_clear()


func _gui_input(event: InputEvent) -> void:
	# A click puts the result away.
	if _showing == "result" and event is InputEventMouseButton and event.is_pressed():
		accept_event()
		_clear()


func _clear() -> void:
	_showing = ""
	_with = ""
	visible = false


func _fresh(what: String, other_id: String) -> VBoxContainer:
	_showing = what
	_with = other_id
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	visible = true
	modulate.a = 1.0
	var column: VBoxContainer = Look.column(4)
	column.custom_minimum_size = Vector2(Look.px(WIDTH), 0)
	add_child(column)
	return column


func _words_width() -> float:
	return float(Look.px(WIDTH)) - 2.0 * 58.0 - 20.0


## Both faces with a column for words between them.
func _faces(mine: String, theirs: String) -> HBoxContainer:
	var row: HBoxContainer = Look.row(10)
	for person_id: String in [_sim.state.main_character_id, _with]:
		var face: Portrait = Portrait.new()
		face.setup(_sim, person_id, 58.0)
		face.set_mood(mine if person_id != _with else theirs)
		row.add_child(face)
	var words: VBoxContainer = Look.column(5)
	words.custom_minimum_size = Vector2(_words_width(), 0)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	row.move_child(words, 1)
	return row
