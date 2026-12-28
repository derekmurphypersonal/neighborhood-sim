extends Control
## The one menu for whatever is clicked: a person, a building, a room, the
## door, yourself. A small card at the click with the name, a line about them
## and big plain choices; what cannot be done is greyed with the reason
## beside it. What to offer is worked out in action_choices.gd. A click
## elsewhere, or Esc, puts it away. Presentation only.

signal chosen(choice: Dictionary)
signal closed

const Look := preload("res://view/look.gd")
const Motion := preload("res://view/motion.gd")
const Portrait := preload("res://view/portrait.gd")

const WIDTH: int = 262
const EDGE: float = 10.0
## Kept clear at the bottom of the screen for the row of buttons.
const FOOT: float = 12.0

var _sim: RefCounted
var _card: PanelContainer
var _choices: Dictionary = {}
## The choices' buttons that can be pressed, in order, and the one the keys
## are on (-1: none).
var _buttons: Array[Button] = []
var _on: int = -1
var _tween: Tween


func setup(sim: RefCounted) -> void:
	_sim = sim
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func is_open() -> bool:
	return visible


## The choices on the menu now, by ID.
func choices() -> Dictionary:
	return _choices


## by_key: opened from the keyboard, so the first choice is lit from the start.
func open(menu: Dictionary, at: Vector2, by_key: bool = false) -> void:
	_choices.clear()
	_buttons.clear()
	_on = -1
	if _card != null:
		_card.queue_free()
	_card = Look.card(10)
	add_child(_card)
	var width: float = float(Look.px(WIDTH))
	var column: VBoxContainer = Look.column(5)
	column.custom_minimum_size = Vector2(width, 0)
	_card.add_child(column)
	var head: HBoxContainer = Look.row(10)
	column.add_child(head)
	var words_width: float = width
	if menu["person_id"] != "":
		var face: Portrait = Portrait.new()
		face.setup(_sim, menu["person_id"], 46.0)
		head.add_child(face)
		words_width -= 56.0
	var words: VBoxContainer = Look.column(-2)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(words)
	words.add_child(Look.wrapped(menu["title"], 18, words_width, Look.TEAL_DARK, true))
	if menu["line"] != "":
		words.add_child(Look.wrapped(menu["line"], 12, words_width, Look.INK_SOFT))
	for choice: Dictionary in menu["choices"]:
		var button: Button = _choice_button(choice, width)
		column.add_child(button)
		_choices[choice["id"]] = choice
		if not button.disabled:
			_buttons.append(button)
	if by_key:
		move_on(1)
	visible = true
	# Wrapped words take their height only once laid out, so the card is
	# placed a frame later, unseen until then.
	modulate.a = 0.0
	var card: PanelContainer = _card
	await get_tree().process_frame
	if not visible or not is_instance_valid(card) or card != _card:
		return
	_card.size = _card.get_combined_minimum_size()
	var room: Vector2 = Look.SCREEN - _card.size - Vector2(EDGE, FOOT)
	var spot: Vector2 = at + Vector2(16, -26)
	if spot.x > room.x:
		spot.x = at.x - _card.size.x - 16.0
	_card.position = Vector2(clampf(spot.x, EDGE, maxf(room.x, EDGE)), clampf(spot.y, EDGE, maxf(room.y, EDGE))).round()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_card.pivot_offset = (at - _card.position).clamp(Vector2.ZERO, _card.size)
	Motion.open(_tween, self, _card)


## Up and down the choices, round from the last to the first.
func move_on(by: int) -> void:
	if _buttons.is_empty():
		return
	if _on >= 0:
		_buttons[_on].remove_theme_stylebox_override("normal")
	_on = posmod(_on + by, _buttons.size()) if _on >= 0 else (0 if by > 0 else _buttons.size() - 1)
	_buttons[_on].add_theme_stylebox_override("normal", Look.with_border(Look.box(Color("#F8E2A6"), 8, 10, 6), Look.MUSTARD, 2))


## Takes the choice the keys are on, or goes to the first.
func take() -> void:
	if _on < 0:
		move_on(1)
	else:
		_buttons[_on].pressed.emit()


func close() -> void:
	if not visible:
		return
	if _tween != null:
		_tween.kill()
	visible = false
	closed.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		accept_event()
		close()


## A choice as one wide button: what it is, and under it a hint, or why not.
## A Button does not grow with what is laid inside it, so its height is
## worked out from the words.
func _choice_button(choice: Dictionary, width: float) -> Button:
	var off: bool = choice["reason"] != ""
	var small: String = choice["reason"] if off else choice["hint"]
	var button: Button = Look.button("", func() -> void: _pick(choice), "ChoiceButton")
	button.disabled = off
	if off:
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var words: VBoxContainer = Look.column(-1)
	button.add_child(words)
	var inner: float = width - 24.0
	var title: Label = Look.wrapped(choice["label"], 15, inner, Color(Look.INK, 0.55) if off else Look.INK, true)
	words.add_child(title)
	if small != "":
		words.add_child(Look.wrapped(small, 12, inner, Look.CHERRY.darkened(0.1) if off else Look.INK_SOFT))
	words.position = Vector2(12, 6)
	words.size = Vector2(inner, 0)
	button.custom_minimum_size = Vector2(width, _height(choice["label"], 15, inner, true) + (_height(small, 12, inner) - 1.0 if small != "" else 0.0) + 13.0)
	return button


func _height(text: String, text_size: int, width: float, strong: bool = false) -> float:
	var font: Font = Look.bold() if strong else ThemeDB.fallback_font
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, Look.px(text_size)).y


func _pick(choice: Dictionary) -> void:
	visible = false
	closed.emit()
	chosen.emit(choice)
