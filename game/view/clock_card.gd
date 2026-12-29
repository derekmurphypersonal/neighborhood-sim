extends PanelContainer
## Top left: the time, the day and the weather, with pause, play and fast. While the
## clock is stopped the play button glows softly. Presentation only.

signal speed_chosen(index: int)

const Look := preload("res://view/look.gd")
const Describe := preload("res://view/describe.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Weather := preload("res://sim/systems/weather.gd")

const DAY_STARTS: int = 6 * 60
const NIGHT_STARTS: int = 19 * 60
const TIPS: Array[String] = ["Pause  (Space)", "Play  (1)", "Fast  (2, or 3 for faster still)"]

var _sim: RefCounted
var _time: Label
var _day: Label
var _weather: Label
var _sky: Control
var _buttons: Array[Button] = []
var _speed: int = 0
var _skipping: bool = false


func setup(sim: RefCounted) -> void:
	_sim = sim
	position = Vector2(12, 12)
	add_theme_stylebox_override("panel", Look.with_shadow(Look.with_border(Look.box(Look.TEAL, 12, 12, 7), Look.TEAL_DARK, 1), 8))
	var row: HBoxContainer = Look.row(10)
	add_child(row)
	_sky = Control.new()
	_sky.custom_minimum_size = Vector2(26, 26)
	_sky.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.draw.connect(_draw_sky)
	row.add_child(_sky)
	var words: VBoxContainer = Look.column(-4)
	row.add_child(words)
	_time = Look.label("", 22, Look.PAPER, true)
	_time.custom_minimum_size = Vector2(Look.px(100), 0)
	words.add_child(_time)
	_day = Look.label("", 13, Color(Look.PAPER, 0.85))
	words.add_child(_day)
	_weather = Look.label("", 12, Color(Look.MUSTARD.lightened(0.35), 0.95))
	_weather.mouse_filter = Control.MOUSE_FILTER_PASS
	_weather.tooltip_text = "The game's own weather. It is invented, not a record of the real days."
	words.add_child(_weather)
	for index: int in 3:
		var button: Button = Look.button("", func() -> void: speed_chosen.emit(index))
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(38, 38)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.tooltip_text = TIPS[index]
		button.draw.connect(_draw_button.bind(button, index))
		row.add_child(button)
		_buttons.append(button)
	refresh(0, false)


func refresh(speed: int, skipping: bool) -> void:
	_speed = speed
	_skipping = skipping
	var minute: int = _sim.clock.minute_of_day
	_time.text = Describe.twelve_hour(minute)
	var date: Dictionary = SimDate.from_day_index(_sim.clock.day_index)
	_day.text = "%s, %d %s %d" % [SimDate.weekday_name(_sim.clock.day_index), date["day"], Describe.MONTH_NAMES[int(date["month"]) - 1], date["year"]]
	_weather.text = Describe.weather(_sim)
	_weather.visible = _weather.text != ""
	for index: int in _buttons.size():
		_buttons[index].set_pressed_no_signal(index == mini(speed, 2) and not skipping or (skipping and index == 2))
	_sky.queue_redraw()


func _process(_delta: float) -> void:
	if _speed == 0 and is_visible_in_tree():
		_buttons[1].queue_redraw()


func _draw_button(button: Button, index: int) -> void:
	var at: Vector2 = button.size / 2.0
	var ink: Color = Look.INK
	match index:
		0:
			for side: float in [-1.0, 1.0]:
				button.draw_rect(Rect2(at + Vector2(side * 4.5 - 2.0, -7), Vector2(4, 14)), ink)
		1:
			if _speed == 0:
				var glow: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 1000.0 * TAU * 0.6)
				button.draw_style_box(Look.with_border(Look.box(Color(Look.MUSTARD, 0.35 + 0.35 * glow), 6), Color(Look.MUSTARD, 0.9), 2), Rect2(Vector2.ZERO, button.size))
			_triangle(button, at + Vector2(1, 0), ink)
		2:
			for step: float in ([-6.0, 1.0] if _speed < 3 else [-9.0, -2.0, 5.0]):
				_triangle(button, at + Vector2(step, 0), ink, 0.75)


func _triangle(canvas: Control, at: Vector2, ink: Color, by: float = 1.0) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -8) * by, at + Vector2(8, 0) * by, at + Vector2(-5, 8) * by]), ink)


func _draw_sky() -> void:
	var at: Vector2 = _sky.size / 2.0
	var minute: int = _sim.clock.minute_of_day
	var rain: int = Weather.rain_now(_sim)
	var snow: int = Weather.snow_now(_sim)
	if rain + snow > 0 or Weather.cloud(_sim) >= 60:
		for part: Vector3 in [Vector3(-5, -1, 5), Vector3(1, -4, 6.5), Vector3(7, 0, 4.5)]:
			_sky.draw_circle(at + Vector2(part.x, part.y), part.z, Color("#D5DCE0"), true, -1.0, true)
		for drop: int in (3 if rain + snow > 0 else 0):
			var from: Vector2 = at + Vector2(-5 + drop * 5, 7)
			if rain > 0:
				_sky.draw_line(from, from + Vector2(-1.5, 5), Color("#9CC8E2"), 1.8, true)
			else:
				_sky.draw_circle(from + Vector2(0, 2 + drop % 2 * 2), 1.5, Color.WHITE, true, -1.0, true)
		return
	if minute < DAY_STARTS or minute >= NIGHT_STARTS:
		_sky.draw_circle(at, 9.0, Color("#F2E9C8"), true, -1.0, true)
		_sky.draw_circle(at + Vector2(4.5, -3), 7.5, Look.TEAL, true, -1.0, true)
		return
	_sky.draw_circle(at, 6.5, Look.MUSTARD.lightened(0.2), true, -1.0, true)
	for ray: int in 8:
		var out: Vector2 = Vector2.from_angle(TAU * float(ray) / 8.0)
		_sky.draw_line(at + out * 9.0, at + out * 12.0, Look.MUSTARD.lightened(0.2), 2.0, true)
