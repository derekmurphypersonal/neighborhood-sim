extends Control
## A large sheet over the middle of the screen for something to read or do
## in peace: a page about a person or a building, the week's paper, the menu.
## The clock stands still meanwhile. The rest of the screen is dimmed; a
## click there, Esc or the last button closes it. Presentation only.

signal closed

const Look := preload("res://view/look.gd")
const Motion := preload("res://view/motion.gd")
const TextSize := preload("res://view/text_size.gd")

## Kept clear at the top, where the place badge is.
const TOP: float = 44.0

var _title: Label
var _card: PanelContainer
var _content: VBoxContainer
var _buttons: HBoxContainer
var _dim: ColorRect
var _open: bool = false
var _tween: Tween


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_dim = ColorRect.new()
	_dim.color = Color(0.10, 0.07, 0.05, 0.55)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(_dim)
	_card = PanelContainer.new()
	_card.theme_type_variation = "Sheet"
	add_child(_card)
	var column: VBoxContainer = Look.column(9)
	_card.add_child(column)
	_title = Look.label("", 21, Look.MUSTARD)
	column.add_child(_title)
	column.add_child(HSeparator.new())
	_content = Look.column(0)
	column.add_child(_content)
	_buttons = Look.row(10)
	_buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(_buttons)


## actions is a list of [label, Callable, tooltip]; a button to close the
## sheet is added last, unless close_label is "".
func open(title: String, content: Control, actions: Array = [], close_label: String = "Close") -> void:
	_title.text = title
	for holder: Container in [_content, _buttons]:
		for child: Node in holder.get_children():
			holder.remove_child(child)
			child.queue_free()
	_content.add_child(content)
	if Look.large_text:
		TextSize.scale_overrides(content, TextSize.factor(true))
	for action: Array in actions:
		var button: Button = Look.button(action[0], action[1])
		button.tooltip_text = action[2]
		_buttons.add_child(button)
	if close_label != "":
		var last: Button = Look.button(close_label, close)
		last.tooltip_text = "Esc"
		_buttons.add_child(last)
	_buttons.visible = _buttons.get_child_count() > 0
	var was_open: bool = _open
	_open = true
	visible = true
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	if _tween != null:
		_tween.kill()
	modulate.a = 1.0 if was_open else 0.0
	_place()
	# Wrapped words take their height only once laid out.
	await get_tree().process_frame
	if not _open:
		return
	_place()
	_tween = create_tween()
	if was_open:
		Motion.swap(_tween, _card)
	else:
		Motion.open(_tween, self, _card)


## The window has changed.
func fit() -> void:
	if _open:
		_place()


func _place() -> void:
	_card.size = Vector2.ZERO
	_card.size = _card.get_combined_minimum_size()
	var room: float = Look.screen.y - TOP
	_card.position = Vector2((Look.screen.x - _card.size.x) / 2.0, TOP + maxf((room - _card.size.y) / 2.0 - 8.0, 0.0)).round()
	_card.pivot_offset = _card.size / 2.0


func close() -> void:
	if not _open:
		return
	_open = false
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	Motion.close(_tween, self)
	closed.emit()


func is_open() -> bool:
	return _open


## What is on the open sheet, or null.
func page() -> Control:
	return _content.get_child(0) as Control if _open and _content.get_child_count() > 0 else null


func card_rect() -> Rect2:
	return _card.get_global_rect()
