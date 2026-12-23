extends Control
## A question that stops the clock until it is answered: is it work today,
## or something to decide in the family (life_words.gd). It lies over the street with the choices as large buttons. Presentation
## only; play_screen.gd decides when to ask and what an answer does.

signal answered(answer: String)

const Look := preload("res://view/look.gd")
const Motion := preload("res://view/motion.gd")

const WIDTH: int = 440
const WIDTH_FOR_THREE: int = 560

var _tween: Tween


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func is_open() -> bool:
	return visible


## answers is a list of [id, label, hint] and, when an answer cannot be given,
## the reason; the first is the main one.
func ask(title: String, text: String, answers: Array) -> void:
	for child: Node in get_children():
		child.queue_free()
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.10, 0.07, 0.05, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var middle: CenterContainer = CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	var card: PanelContainer = Look.card(20)
	middle.add_child(card)
	var width: float = float(Look.px(WIDTH if answers.size() < 3 else WIDTH_FOR_THREE))
	var column: VBoxContainer = Look.column(8)
	card.add_child(column)
	column.add_child(Look.wrapped(title, 22, width, Look.TEAL_DARK, true))
	column.add_child(Look.wrapped(text, 14, width, Look.INK_SOFT))
	var row: HBoxContainer = Look.row(12)
	column.add_child(row)
	for index: int in answers.size():
		var answer: Array = answers[index]
		var side: VBoxContainer = Look.column(2)
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(side)
		var button: Button = Look.button(answer[1], func() -> void: _answer(answer[0]), "GoButton" if index == 0 else "", 17)
		button.custom_minimum_size = Vector2(0, 44)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var why: String = str(answer[3]) if answer.size() > 3 else ""
		button.disabled = why != ""
		side.add_child(button)
		var each: float = (width - 12.0 * float(answers.size() - 1)) / float(answers.size())
		var hint: Label = Look.wrapped(answer[2] if why == "" else why, 12, each, Look.INK_SOFT)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		side.add_child(hint)
	visible = true
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	modulate.a = 0.0
	_tween.tween_property(self, "modulate:a", 1.0, Motion.OPEN_SECONDS)


func _answer(answer: String) -> void:
	visible = false
	answered.emit(answer)


## Put away without an answer (when the game is loaded or left).
func close() -> void:
	visible = false
