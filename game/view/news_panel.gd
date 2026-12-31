extends "res://view/side_panel.gd"
## The News panel: what has happened on the street, newest first, by day.
## A click on a line shows where it was.

const Describe := preload("res://view/describe.gd")
const HudArt := preload("res://view/hud_art.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")

const LINES: int = 40
## Logged for the story, or said at once where it matters; not news.
const History := preload("res://sim/systems/history.gd")
const MONEY: Array[String] = ["payday", "rent_paid", "bill_paid"]
const NOT_NEWS: Array[String] = ["main_did", "order_failed", "choice", "greeted", "time_passed", "incident"]


func _title() -> String:
	return "News of the street"


func _state() -> String:
	# Someone reading further down is left in peace.
	if _shown != "" and _scroll.scroll_vertical > 8:
		return _shown
	return "news %d" % _sim.state.event_log.size()


func _fill() -> void:
	var log: Array = _sim.state.event_log
	var shown: int = 0
	var day: int = -1
	for index: int in range(log.size() - 1, -1, -1):
		var event: Dictionary = log[index]
		if NOT_NEWS.has(event["type"]) or Describe.event(_sim, event) == "":
			continue
		# What other households pay and earn is their own affair.
		if MONEY.has(event["type"]) and event["household_id"] != _sim.state.player_household_id():
			continue
		if event["type"] == "news" and int(event["day"]) == _sim.clock.day_index \
				and _sim.clock.minute_of_day < History.told_from(History.event_by_id(_sim.world, event["event_id"])):
			continue
		if int(event["day"]) != day:
			day = event["day"]
			_list.add_child(Look.label("TODAY" if day == _sim.clock.day_index else SimDate.weekday_name(day).to_upper(), 11, Look.MUSTARD.darkened(0.35), true))
		_add_line(event)
		shown += 1
		if shown == LINES:
			break
	if shown == 0:
		_note("Nothing yet. The day is young.")


func _add_line(event: Dictionary) -> void:
	var row: HBoxContainer = Look.row(8)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var target: Array = Describe.event_target(_sim, event)
	row.gui_input.connect(func(input: InputEvent) -> void:
		if not target.is_empty() and input is InputEventMouseButton and (input as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not input.is_pressed():
			row.accept_event()
			find_requested.emit(target[0], target[1]))
	_list.add_child(row)
	var icon: Control = Control.new()
	icon.custom_minimum_size = Vector2(18, 18)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void: HudArt.event_icon(icon, Vector2(9, 10), Describe.event_icon(event), 8.0))
	row.add_child(icon)
	var time: Label = Look.label(Describe.twelve_hour(event["minute"]), 12, Look.INK_SOFT)
	time.custom_minimum_size = Vector2(Look.px(56), 0)
	time.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(time)
	var words: RichTextLabel = RichTextLabel.new()
	words.bbcode_enabled = true
	words.fit_content = true
	words.scroll_active = false
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(_list_width() - 34.0 - float(Look.px(56)), 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_font_size_override("normal_font_size", Look.px(13))
	words.add_theme_font_size_override("bold_font_size", Look.px(13))
	words.add_theme_color_override("default_color", Look.INK)
	words.text = Describe.event_rich(_sim, event)
	row.add_child(words)
