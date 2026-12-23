extends Control
## The main character's week laid out as a small local paper, drawn in code
## (D-058): first what they did and whom they know, then the money at home.
## Everything on it is counted from the event log (facts) and from
## sim/reports/week_summary.gd; only the phrasing is the view's, and how
## people stand is said in words, not numbers. The masthead names the area's
## street and says the paper is the game's own (D-035, P-043).
## Presentation only.

const Look := preload("res://view/look.gd")
const Describe := preload("res://view/describe.gd")
const People := preload("res://view/people.gd")
const HudArt := preload("res://view/hud_art.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const WeekSummary := preload("res://sim/reports/week_summary.gd")

const PAPER: Color = Color("#F6EEDB")
const RULE: Color = Color("#3B2F2A")
const INK: Color = Look.INK
const INK_SOFT: Color = Look.INK_SOFT
const PAGE_SIZE: Vector2 = Vector2(640, 452)
const MARGIN: float = 18.0
const GUTTER: float = 18.0
const COLUMN_TOP: float = 156.0
const COLUMN_BOTTOM: float = 412.0
const PEOPLE_SHOWN: int = 5
const NUMBER_WORDS: Array[String] = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]

var _sim: RefCounted
var _facts: Dictionary = {}
var _summary: Dictionary = {}
var _bold: FontVariation
var _italic: FontVariation


func setup(sim: RefCounted, first_day: int) -> void:
	_sim = sim
	_facts = facts(sim, first_day)
	_summary = WeekSummary.summarize(sim.state, sim.state.player_household_id(), first_day, first_day + 6)
	custom_minimum_size = PAGE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_bold = Look.bold()
	_italic = FontVariation.new()
	_italic.base_font = get_theme_default_font()
	_italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)


## What the main character did in the week beginning on first_day, counted
## from the event log: {talks, met, seen, days_worked, days_off, meals_with_family,
## pastimes, shopped, guests, helped}. met and seen hold person IDs in the
## order they came up; seen is everyone talked with outside the family.
static func facts(sim: RefCounted, first_day: int) -> Dictionary:
	var me: String = sim.state.main_character_id
	var made: Dictionary = {
		"first_day": first_day, "talks": 0, "met": [], "seen": [], "days_worked": 0, "days_off": 0,
		"meals_with_family": 0, "pastimes": 0, "shopped": 0, "guests": [], "helped": 0,
	}
	var worked: Dictionary = {}
	for event: Dictionary in sim.state.event_log:
		if int(event["day"]) < first_day or int(event["day"]) > first_day + 6:
			continue
		match event["type"]:
			"conversation":
				if event["a"] != me and event["b"] != me:
					continue
				var other: String = event["b"] if event["a"] == me else event["a"]
				if People.is_family(sim, other):
					continue
				made["talks"] += 1
				if event["first_meeting"]:
					made["met"].append(other)
				if not (made["seen"] as Array).has(other):
					made["seen"].append(other)
			"main_did":
				match event["what"]:
					"work": worked[event["day"]] = true
					"pastime": made["pastimes"] += 1
					"eat": made["meals_with_family"] += 0 if (event["with_ids"] as Array).is_empty() else 1
			"missed_work": made["days_off"] += 1 if event["person_id"] == me else 0
			"shopping": made["shopped"] += 1 if event["person_id"] == me else 0
			"visit_hosted":
				if (event["host_ids"] as Array).has(me):
					made["guests"].append(event["guest_id"])
			"helped_neighbor": made["helped"] += 1 if event["person_id"] == me else 0
	made["days_worked"] = worked.size()
	return made


## The biggest thing in the main character's week, in a few words.
static func headline(sim: RefCounted, week: Dictionary) -> String:
	var name: String = sim.state.main_character()["given_name"]
	if not (week["guests"] as Array).is_empty():
		return "%s has %s over" % [name, Describe.given_name(sim, week["guests"][0])]
	if (week["met"] as Array).size() >= 2:
		return "%s meets the neighbors" % name
	if (week["met"] as Array).size() == 1:
		return "%s meets %s" % [name, Describe.given_name(sim, week["met"][0])]
	if week["helped"] > 0:
		return "%s lends a hand" % name
	if week["talks"] > 0:
		return "%s about the street" % name
	return "A quiet week for %s" % name


## What the week held, a line for each thing worth telling.
static func own_lines(sim: RefCounted, week: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var met: PackedStringArray = []
	for person_id: String in week["met"]:
		met.append(Describe.given_name(sim, person_id))
	if not met.is_empty():
		var shown: String = ", ".join(met.slice(0, 5)) + (" and %d more" % (met.size() - 5) if met.size() > 5 else "")
		lines.append("Met %s." % shown)
	if week["talks"] > 0:
		lines.append("Had %s with neighbors." % _count(week["talks"], "talk", "talks"))
	else:
		lines.append("Hasn't talked with a neighbor yet.")
	for guest_id: String in week["guests"]:
		lines.append("Had %s over for the evening." % Describe.given_name(sim, guest_id))
	if week["days_worked"] > 0:
		lines.append("Went to work on %s." % _count(week["days_worked"], "day", "days"))
	if week["days_off"] > 0:
		lines.append("Took %s off." % _count(week["days_off"], "working day", "working days"))
	if week["shopped"] > 0:
		lines.append("Did the shopping %s." % ("once" if week["shopped"] == 1 else "%s times" % _number(week["shopped"])))
	if week["meals_with_family"] > 0:
		lines.append("Sat down to %s with the family." % _count(week["meals_with_family"], "meal", "meals"))
	if week["helped"] > 0:
		lines.append("Took meals to a neighbor in need.")
	if week["pastimes"] > 0:
		lines.append("Found time for a pastime.")
	return lines


static func _number(count: int) -> String:
	return NUMBER_WORDS[count] if count < NUMBER_WORDS.size() else str(count)


static func _count(count: int, one: String, many: String) -> String:
	return "%s %s" % [_number(count), one if count == 1 else many]


func _date(day_index: int) -> String:
	var date: Dictionary = SimDate.from_day_index(day_index)
	return "%d %s %d" % [date["day"], Describe.MONTH_NAMES[int(date["month"]) - 1], date["year"]]


func _draw() -> void:
	var font: Font = get_theme_default_font()
	var width: float = size.x
	# The page, with a faint second sheet behind it.
	draw_rect(Rect2(Vector2(4, 4), size - Vector2(2, 2)), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(Vector2.ZERO, size - Vector2(2, 2)), PAPER)
	draw_rect(Rect2(Vector2(5, 5), size - Vector2(12, 12)), Color(RULE, 0.25), false, 1.0)

	# Masthead.
	var place: Dictionary = Describe.place(_sim.area, _sim.state.households[_sim.state.player_household_id()]["home_id"])
	draw_string(_bold, Vector2(0, 42), "The %s Weekly" % place["street"], HORIZONTAL_ALIGNMENT_CENTER, width, 30, INK)
	draw_line(Vector2(MARGIN, 52), Vector2(width - MARGIN, 52), RULE, 2.0)
	draw_line(Vector2(MARGIN, 55), Vector2(width - MARGIN, 55), RULE, 0.8)
	draw_string(font, Vector2(MARGIN, 71), "The week of %s" % _date(_facts["first_day"]), HORIZONTAL_ALIGNMENT_LEFT, width * 0.5, 12, INK_SOFT)
	# Always said (CLAUDE.md rule 6): the paper is the game's own, its people invented.
	draw_string(_italic, Vector2(width * 0.4, 71), place["paper_line"],
			HORIZONTAL_ALIGNMENT_RIGHT, width * 0.6 - MARGIN, 12, Look.CHERRY if place["fictional"] else Look.TEAL)
	draw_line(Vector2(MARGIN, 79), Vector2(width - MARGIN, 79), RULE, 0.8)
	draw_string(_bold, Vector2(MARGIN, 117), headline(_sim, _facts), HORIZONTAL_ALIGNMENT_CENTER, width - 2 * MARGIN, 30, INK)
	draw_line(Vector2(MARGIN, 138), Vector2(width - MARGIN, 138), RULE, 1.4)

	var column_w: float = (width - 2 * MARGIN - 2 * GUTTER) / 3.0
	var columns: Array[float] = [MARGIN, MARGIN + column_w + GUTTER, MARGIN + 2 * (column_w + GUTTER)]
	for index: int in [1, 2]:
		var x: float = columns[index] - GUTTER / 2.0
		draw_line(Vector2(x, COLUMN_TOP), Vector2(x, COLUMN_BOTTOM), Color(RULE, 0.35), 1.0)
	_draw_own_week(font, columns[0], column_w)
	_draw_people(font, columns[1], column_w)
	_draw_money(font, columns[2], column_w)

	draw_line(Vector2(MARGIN, COLUMN_BOTTOM + 6), Vector2(width - MARGIN, COLUMN_BOTTOM + 6), RULE, 0.8)
	draw_string(font, Vector2(MARGIN, COLUMN_BOTTOM + 25), _foot(), HORIZONTAL_ALIGNMENT_CENTER, width - 2 * MARGIN, 13, INK)


## The household's birthdays, or a word about the week ahead.
func _foot() -> String:
	var births: PackedStringArray = []
	for birthday: Dictionary in _summary["birthdays"]:
		births.append("%s is %d" % [Describe.given_name(_sim, birthday["person_id"]), birthday["age"]])
	if not births.is_empty():
		return "Many happy returns: " + ", ".join(births) + "."
	return "The paper comes out every Monday." if _sim.clock.day_index <= int(_facts["first_day"]) + 6 else "A new week begins today."


func _column_head(x: float, w: float, text: String) -> float:
	draw_string(_bold, Vector2(x, COLUMN_TOP + 12), text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w, 13, Look.TEAL)
	draw_line(Vector2(x, COLUMN_TOP + 18), Vector2(x + w, COLUMN_TOP + 18), Color(Look.TEAL, 0.6), 1.0)
	return COLUMN_TOP + 38.0


## Draws wrapped text and returns the baseline for what comes under it.
func _para(font: Font, x: float, y: float, w: float, text: String, font_size: int, color: Color) -> float:
	draw_multiline_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, w, font_size, -1, color)
	return y + font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, font_size).y + 5.0


func _draw_own_week(font: Font, x: float, w: float) -> void:
	var y: float = _column_head(x, w, "%s's week" % _sim.state.main_character()["given_name"])
	for line: String in own_lines(_sim, _facts):
		if y > COLUMN_BOTTOM - 4.0:
			break
		y = _para(font, x, y, w, line, 13, INK)


func _draw_people(font: Font, x: float, w: float) -> void:
	var y: float = _column_head(x, w, "People you know") - 10.0
	var known: Array[String] = People.met(_sim)
	if known.is_empty():
		_para(font, x, y + 10.0, w, "Nobody yet. The street is full of doors to knock on.", 13, INK_SOFT)
		return
	for person_id: String in known.slice(0, PEOPLE_SHOWN):
		People.portrait(self, Rect2(x, y - 6.0, 36, 36), _sim, person_id)
		var word: String = People.standing(_sim, person_id)
		draw_string(_bold, Vector2(x + 44, y + 9), Describe.given_name(_sim, person_id), HORIZONTAL_ALIGNMENT_LEFT, w - 44, 14, INK)
		draw_string(font, Vector2(x + 44, y + 25), word, HORIZONTAL_ALIGNMENT_LEFT, w - 44, 12, Look.WORD_COLORS[word])
		y += 41.0
	if known.size() > PEOPLE_SHOWN:
		draw_string(font, Vector2(x, y + 8), "and %d more" % (known.size() - PEOPLE_SHOWN), HORIZONTAL_ALIGNMENT_LEFT, w, 12, INK_SOFT)


func _draw_money(font: Font, x: float, w: float) -> void:
	var y: float = _column_head(x, w, "Money at home")
	var bills: int = _summary["heating_cents"] + _summary["clothes_cents"]
	var income: int = _summary["wages_cents"] + _summary["other_income_cents"]
	if income + int(_summary["rent_paid_cents"]) + int(_summary["groceries_cents"]) + bills == 0:
		_para(font, x, y, w, "Nothing in or out yet. Wages come on Friday.", 13, INK_SOFT)
		return
	var bars: Array = [
		["In", income, Look.LEAF], ["Rent", _summary["rent_paid_cents"], Look.CHERRY],
		["Food", _summary["groceries_cents"], Look.MUSTARD],
	]
	if bills > 0:
		bars.append(["Bills", bills, Look.TEAL])
	var largest: int = 1
	for bar: Array in bars:
		largest = maxi(largest, bar[1])
	var chart_h: float = 62.0
	y += 4.0
	var base: float = y + chart_h
	var slot: float = w / float(bars.size())
	draw_line(Vector2(x, base), Vector2(x + w, base), INK_SOFT, 1.0)
	for index: int in bars.size():
		var bar: Array = bars[index]
		var h: float = chart_h * float(bar[1]) / float(largest)
		var bx: float = x + slot * index + slot * 0.22
		var bw: float = slot * 0.56
		draw_rect(Rect2(bx, base - h, bw, h), bar[2])
		draw_rect(Rect2(bx, base - h, bw, h), Color(bar[2] as Color).darkened(0.35), false, 1.0)
		draw_string(font, Vector2(x + slot * index, base - h - 4), Describe.money(bar[1]), HORIZONTAL_ALIGNMENT_CENTER, slot, 11, INK)
		draw_string(font, Vector2(x + slot * index, base + 13), bar[0], HORIZONTAL_ALIGNMENT_CENTER, slot, 12, INK_SOFT)
	y = base + 32.0
	var net: int = _summary["net_cents"]
	var net_color: Color = Look.LEAF.darkened(0.2) if net >= 0 else Look.CHERRY
	draw_string(_bold, Vector2(x, y), "%s %s over the week" % ["Up" if net >= 0 else "Down", Describe.money(absi(net))],
			HORIZONTAL_ALIGNMENT_LEFT, w, 13, net_color)
	y += 20.0
	var notes: Array[String] = []
	notes.append("%d meals bought in %d %s." % [_summary["meals_bought"], _summary["shopping_trips"], "trip" if _summary["shopping_trips"] == 1 else "trips"])
	if _summary["clothes_cents"] > 0:
		notes.append("Clothes and things for the house: %s." % Describe.money(_summary["clothes_cents"]))
	if _summary["rent_short_cents"] > 0:
		notes.append("Rent still owed: %s." % Describe.money(_summary["rent_short_cents"]))
	if _summary["days_missed"] > 0:
		notes.append("%d %s of work missed." % [_summary["days_missed"], "day" if _summary["days_missed"] == 1 else "days"])
	if _summary["thin_meal_days"] > 0:
		notes.append("%d %s with an empty pantry." % [_summary["thin_meal_days"], "day" if _summary["thin_meal_days"] == 1 else "days"])
	if _summary["times_short"] > 0:
		notes.append("Short of money %d %s." % [_summary["times_short"], "time" if _summary["times_short"] == 1 else "times"])
	for note: String in notes:
		if y > COLUMN_BOTTOM - 4.0:
			break
		y = _para(font, x, y, w, note, 13, INK)
