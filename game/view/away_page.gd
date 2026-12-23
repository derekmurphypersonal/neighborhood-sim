extends PanelContainer
## "While you were away": what happened in a stretch of time passed over, in
## the family, on the street and in the wider world, from
## sim/reports/while_away.gd. Real events are marked as such. A click on one
## opens it. Presentation only.

signal news_chosen(event_id: String)

const Look := preload("res://view/look.gd")
const Describe := preload("res://view/describe.gd")
const HudArt := preload("res://view/hud_art.gd")
const History := preload("res://sim/systems/history.gd")

const WIDTH: int = 640
const MOST_LINES: int = 7


func setup(sim: RefCounted, facts: Dictionary) -> void:
	var width: float = float(Look.px(WIDTH))
	add_theme_stylebox_override("panel", Look.box(Color("#F6EEDB"), 4, 20, 14))
	var column: VBoxContainer = Look.column(5)
	column.custom_minimum_size = Vector2(width, 0)
	add_child(column)
	column.add_child(Look.label("%s  to  %s" % [Describe.long_date(facts["from_day"]), Describe.long_date(facts["to_day"])], 14, Look.INK_SOFT))
	_part(column, sim, "Your family", facts["family"], width)
	column.add_child(Look.wrapped(own_line(sim, facts), 14, width, Look.INK))
	_part(column, sim, "On the street", facts["street"], width)
	if facts["street"].is_empty():
		column.add_child(Look.wrapped("A quiet time for the neighbors.", 14, width, Look.INK_SOFT))
	if facts["ahead"]:
		column.add_child(Look.wrapped("Today is a day people will remember. See what it brings.", 14, width, Look.CHERRY, true))
	if not facts["news"].is_empty():
		column.add_child(_head("In the news  (real history)"))
		for entry: Dictionary in (facts["news"] as Array).slice(-MOST_LINES):
			var event: Dictionary = History.event_by_id(sim.world, entry["event_id"])
			var button: Button = Look.button(event["headline"], func() -> void: news_chosen.emit(event["id"]), "ChoiceButton", 14)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.tooltip_text = "Read about it"
			column.add_child(button)


static func own_line(sim: RefCounted, facts: Dictionary) -> String:
	var parts: Array[String] = ["You talked with people %d times" % facts["talks"] if facts["talks"] != 1 else "You talked with someone once"]
	if not facts["met"].is_empty():
		var names: PackedStringArray = []
		for person_id: String in facts["met"]:
			names.append(Describe.given_name(sim, person_id))
		parts[0] += " and met %s" % ", ".join(names.slice(0, 5)) + (" and others" if names.size() > 5 else "")
	parts.append("%s came in, and %s went on rent, food and bills" % [Describe.money(facts["income_cents"]), Describe.money(facts["spent_cents"])])
	return ". ".join(PackedStringArray(parts)) + "."


func _head(text: String) -> Label:
	var made: Label = Look.label(text.to_upper(), 13, Look.TEAL, true)
	made.custom_minimum_size = Vector2(0, 26)
	made.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return made


func _part(column: VBoxContainer, sim: RefCounted, title: String, events: Array, width: float) -> void:
	column.add_child(_head(title))
	for event: Dictionary in events.slice(-MOST_LINES):
		var row: HBoxContainer = Look.row(8)
		column.add_child(row)
		var icon: Control = Control.new()
		icon.custom_minimum_size = Vector2(18, 18)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.draw.connect(func() -> void: HudArt.event_icon(icon, Vector2(9, 10), Describe.event_icon(event), 8.0))
		row.add_child(icon)
		row.add_child(Look.wrapped(Describe.event(sim, event), 14, width - 26.0, Look.INK))
	if events.size() > MOST_LINES:
		column.add_child(Look.label("and %d more in News" % (events.size() - MOST_LINES), 12, Look.INK_SOFT))
