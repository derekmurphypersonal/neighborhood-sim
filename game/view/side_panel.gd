extends PanelContainer
## The frame the Family, Neighbors and News panels share: a card beside the
## story with a title, a way to close it and a list that scrolls. What is in
## the list is made by the panel that extends this one, and made anew only
## when what it shows has changed. Presentation only.

signal close_requested
## The player clicked someone or something in the list.
signal target_clicked(kind: String, id: String, at: Vector2)
signal find_requested(kind: String, id: String)

const Look := preload("res://view/look.gd")

const WIDTH: int = 372
const LIST_HEIGHT: float = 470.0

var _sim: RefCounted
var _list: VBoxContainer
var _scroll: ScrollContainer
var _shown: String = ""


func setup(sim: RefCounted) -> void:
	_sim = sim
	# Its lower right corner stays put, beside the story card and above the
	# row of buttons; it grows to what is in it.
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_right = -float(Look.px(296)) - 60.0
	offset_left = offset_right
	offset_bottom = -62
	offset_top = -62
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", Look.with_shadow(Look.with_border(Look.box(Look.PANEL, 14, 14, 11), Color(Look.INK, 0.22), 1), 8))
	var column: VBoxContainer = Look.column(8)
	add_child(column)
	var head: HBoxContainer = Look.row(8)
	column.add_child(head)
	head.add_child(Look.label(_title(), 19, Look.TEAL_DARK, true))
	head.add_child(Look.filler())
	var close: Button = Look.button("Close", func() -> void: close_requested.emit(), "", 12)
	close.tooltip_text = "Esc"
	head.add_child(close)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_list = Look.column(6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_list.minimum_size_changed.connect(_fit)
	refresh()


func _title() -> String:
	return ""


## What the list shows, as text: it is made anew only when this changes.
func _state() -> String:
	return ""


func _fill() -> void:
	pass


func refresh() -> void:
	var now: String = _state()
	if now == _shown and _shown != "":
		return
	_shown = now
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_fill()
	_fit()


## As tall as the list, up to a limit past which it scrolls.
func _fit() -> void:
	_scroll.custom_minimum_size = Vector2(Look.px(WIDTH), minf(_list.get_combined_minimum_size().y, LIST_HEIGHT))


## The width left for words in the list, clear of the scroll bar.
func _list_width() -> float:
	return float(Look.px(WIDTH)) - 14.0


func _note(text: String) -> void:
	_list.add_child(Look.wrapped(text, 14, _list_width(), Look.INK_SOFT))


## A row's paper; a click on it asks for the menu of whom it is about.
func _row_card(kind: String, id: String) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	var rest: StyleBoxFlat = Look.box(Look.PAPER, 9, 9, 7)
	var lit: StyleBoxFlat = Look.with_border(Look.box(Color("#F8E8BC"), 9, 9, 7), Look.MUSTARD, 1)
	card.add_theme_stylebox_override("panel", rest)
	# So that turning the wheel over a row still scrolls the list.
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.mouse_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", lit))
	card.mouse_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", rest))
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not event.is_pressed():
			card.accept_event()
			target_clicked.emit(kind, id, card.get_global_rect().position))
	_list.add_child(card)
	return card


## A label that gives way to an ellipsis rather than pushing the row wider.
static func _tight(label: Label) -> Label:
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label
