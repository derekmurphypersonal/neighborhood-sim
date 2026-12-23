extends PanelContainer
## Under the clock: three ways to pass over time, and, while it passes, the
## day going by with a way to stop (docs/YEAR.md §2). Presentation only.

signal skip_chosen(kind: String)
signal stop_requested

const Look := preload("res://view/look.gd")
const Describe := preload("res://view/describe.gd")

const CHOICES: Array[Array] = [
	["tomorrow", "Tomorrow", "Go on to tomorrow morning. You live the day in between as you usually would."],
	["week", "Next week", "Go on a week. It stops early if your family needs you."],
	["event", "Next event", "Go on until something happens to your family, on the street or in the news."],
]

var _choose: HBoxContainer
var _passing: HBoxContainer
var _day: Label


func setup() -> void:
	add_theme_stylebox_override("panel", Look.with_shadow(Look.with_border(Look.box(Look.PANEL, 10, 8, 5), Color(Look.INK, 0.22), 1), 5))
	var both: VBoxContainer = Look.column(0)
	add_child(both)
	_choose = Look.row(6)
	both.add_child(_choose)
	_choose.add_child(Look.label("Skip to", 13, Look.INK_SOFT))
	for choice: Array in CHOICES:
		var button: Button = Look.button(choice[1], func() -> void: skip_chosen.emit(choice[0]), "", 13)
		button.tooltip_text = choice[2]
		_choose.add_child(button)
	_passing = Look.row(10)
	_passing.visible = false
	both.add_child(_passing)
	_day = Look.label("", 15, Look.TEAL_DARK, true)
	_day.custom_minimum_size = Vector2(Look.px(210), 0)
	_passing.add_child(_day)
	_passing.add_child(Look.button("Stop here", func() -> void: stop_requested.emit(), "GoButton", 13))


func show_passing(day_index: int) -> void:
	_choose.visible = false
	_passing.visible = true
	_day.text = Describe.long_date(day_index)


func show_choices() -> void:
	_choose.visible = true
	_passing.visible = false
