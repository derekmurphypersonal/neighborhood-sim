extends Control
## About one person, laid out as a page drawn in code (D-058), in the style of
## building_page.gd. Every resident is invented (CLAUDE.md rule 7), and the
## page says so with a FICTIONAL stamp.
##
## Everything on it is read from the state and the event log and nothing is
## written: relationships are read straight from the existing records (never
## through WorldState.relationship(), which would create one), and "This week"
## counts the person's conversations in the log since Monday. Presentation only.
##
## A neighbor's row can be clicked: person_chosen asks the owner to show that
## person's page instead.

signal person_chosen(person_id: String)

const Describe := preload("res://view/describe.gd")
const HudArt := preload("res://view/hud_art.gd")
const People := preload("res://view/people.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Records := preload("res://sim/state/records.gd")
const WeekSummary := preload("res://sim/reports/week_summary.gd")

const PAPER: Color = Color("#F6EEDB")
const PANEL: Color = Color("#FBF6E9")
const ROW: Color = Color("#F1E6CC")
const HOVER: Color = Color("#F3DDA0")
const RULE: Color = Color("#3B2F2A")
const INK: Color = HudArt.INK
const INK_SOFT: Color = HudArt.INK_SOFT
## The badge colour for invented content, as on the building page.
const FICTION: Color = Color("#7B4B6A")
const WORD_COLORS: Dictionary = {
	"Friend": Color("#3E7A33"), "Friendly": Color("#5E8C4A"), "Acquaintance": Color("#3B2F2A"),
	"Cool": Color("#4F6E8C"), "Unfriendly": Color("#B5442F"), "Stranger": Color("#9A8676"),
}
const NEED_LABELS: Dictionary = {"hunger": "Fed", "rest": "Rested", "company": "Company", "fun": "Fun"}
const NEED_GOOD_PERCENT: int = 60
const NEED_LOW_PERCENT: int = 30
## The regard meter's full width stands for this much regard each way.
const REGARD_SPAN: int = 40
const PAGE_SIZE: Vector2 = Vector2(576, 456)
const MARGIN: float = 16.0
const LEFT_W: float = 248.0
const GUTTER: float = 12.0
const TOP: float = 72.0
const ABOUT_H: float = 204.0
const WEEK_Y: float = 284.0
const BOTTOM: float = 446.0
const PANEL_HEAD: float = 26.0
const PAD: float = 9.0
const ROW_H: float = 22.0

var _sim: RefCounted
var _id: String = ""
var _players: bool = false
var _bold: FontVariation
var _italic: FontVariation
## Everyone this person has met outside their own family, warmest first:
## {id, word, mine, theirs, talks}.
var _neighbors: Array[Dictionary] = []
## Since Monday: conversations, minutes talking, first meetings (IDs, in order)
## and talks with each person.
var _week_talks: int = 0
var _week_minutes: int = 0
var _week_first: Array[String] = []
var _week_with: Dictionary = {}
## Where each neighbor row was drawn, for clicks: [Rect2, person ID].
var _rows: Array[Array] = []
var _hover: int = -1


func setup(sim: RefCounted, person_id: String) -> void:
	_sim = sim
	_id = person_id
	var person: Dictionary = sim.state.people[person_id]
	_players = sim.state.households[person["household_id"]]["player_controlled"]
	custom_minimum_size = PAGE_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_read_neighbors()
	_read_week()


func _ready() -> void:
	var base: Font = get_theme_default_font()
	_bold = FontVariation.new()
	_bold.base_font = base
	_bold.variation_embolden = 0.9
	_italic = FontVariation.new()
	_italic.base_font = base
	_italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)


## The people shown in the Neighbors panel, in order (for the self-check).
func neighbor_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry: Dictionary in _neighbors:
		ids.append(entry["id"])
	return ids


func week_counts() -> Dictionary:
	return {"talks": _week_talks, "minutes": _week_minutes, "first_meetings": _week_first.size()}


# --- Reading -----------------------------------------------------------------

## Relationship records are only read: a record exists once two people have
## met (or, for family, from the start; family is shown in About instead).
func _read_neighbors() -> void:
	var state: RefCounted = _sim.state
	var keys: Array = state.relationships.keys()
	keys.sort()
	for key: String in keys:
		var record: Dictionary = state.relationships[key]
		if record["kin"] or (record["a"] != _id and record["b"] != _id):
			continue
		var other: String = record["b"] if record["a"] == _id else record["a"]
		if state.has_moved_away(other):
			continue
		var mine: int = record["a_to_b"] if record["a"] == _id else record["b_to_a"]
		var theirs: int = record["b_to_a"] if record["a"] == _id else record["a_to_b"]
		_neighbors.append({
			"id": other, "mine": mine, "theirs": theirs, "talks": int(record["familiarity"]),
			"word": Describe.relationship_word(_sim.tuning, true, mine, theirs),
		})
	_neighbors.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var warm_x: int = int(x["mine"]) + int(x["theirs"])
		var warm_y: int = int(y["mine"]) + int(y["theirs"])
		if warm_x != warm_y:
			return warm_x > warm_y
		return str(x["id"]) < str(y["id"]))


## This week's conversations from the event log, newest last. The log runs in
## time order, so the walk stops at the first event before Monday.
func _read_week() -> void:
	var first_day: int = WeekSummary.week_start(_sim.clock.day_index)
	var log: Array = _sim.state.event_log
	var found: Array[Dictionary] = []
	for index: int in range(log.size() - 1, -1, -1):
		var event: Dictionary = log[index]
		if int(event["day"]) < first_day:
			break
		if event["type"] == "conversation" and (event["a"] == _id or event["b"] == _id):
			found.push_front(event)
	for event: Dictionary in found:
		var other: String = event["b"] if event["a"] == _id else event["a"]
		_week_talks += 1
		_week_minutes += int(event["minutes"])
		_week_with[other] = int(_week_with.get(other, 0)) + 1
		if event["first_meeting"] and not _week_first.has(other):
			_week_first.append(other)


# --- Clicking a neighbor -----------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over: int = _row_at((event as InputEventMouseMotion).position)
		if over != _hover:
			_hover = over
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if over >= 0 else Control.CURSOR_ARROW
			tooltip_text = "" if over < 0 else "Read about %s" % Describe.given_name(_sim, _rows[over][1])
			queue_redraw()
	elif event is InputEventMouseButton:
		var click: InputEventMouseButton = event
		if click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
			var at: int = _row_at(click.position)
			if at >= 0:
				accept_event()
				person_chosen.emit(_rows[at][1])


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover >= 0:
		_hover = -1
		queue_redraw()


func _row_at(point: Vector2) -> int:
	for index: int in _rows.size():
		if (_rows[index][0] as Rect2).has_point(point):
			return index
	return -1


# --- Drawing -----------------------------------------------------------------

func _draw() -> void:
	var font: Font = get_theme_default_font()
	var width: float = size.x
	var person: Dictionary = _sim.state.people[_id]
	var household: Dictionary = _sim.state.households[person["household_id"]]
	var age: int = SimDate.age_on(person["birth_day"], _sim.clock.day_index)
	draw_rect(Rect2(Vector2(4, 4), size - Vector2(2, 2)), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(Vector2.ZERO, size - Vector2(2, 2)), PAPER)
	draw_rect(Rect2(Vector2(5, 5), size - Vector2(12, 12)), Color(RULE, 0.25), false, 1.0)

	# Heading: portrait, full name, age and household; and the fiction stamp.
	People.portrait(self, Rect2(MARGIN, 6, 50, 50), _sim, _id)
	var stamp: Rect2 = Rect2(width - MARGIN - 172, 14, 170, 32)
	draw_style_box(_pill(Color(FICTION, 0.08), FICTION, 4), stamp)
	draw_string(_bold, Vector2(stamp.position.x, stamp.position.y + 14), "FICTIONAL", HORIZONTAL_ALIGNMENT_CENTER, stamp.size.x, 11, FICTION)
	draw_string(_italic, Vector2(stamp.position.x, stamp.position.y + 27), "an invented person", HORIZONTAL_ALIGNMENT_CENTER, stamp.size.x, 10, FICTION)
	var name_x: float = MARGIN + 58.0
	var name_w: float = stamp.position.x - name_x - 10.0
	draw_string(_bold, Vector2(name_x, 32), "%s %s" % [person["given_name"], person["family_name"]], HORIZONTAL_ALIGNMENT_LEFT, name_w, 24, INK)
	var sub: String = "age %d  ·  the %s" % [age, household["name"]]
	draw_string(font, Vector2(name_x, 50), sub, HORIZONTAL_ALIGNMENT_LEFT, name_w, 12, INK_SOFT)
	if _players:
		var sub_w: float = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		if name_x + sub_w + 112.0 < stamp.position.x:
			_badge(name_x + sub_w + 108.0, 46.0, "YOUR HOUSEHOLD", HudArt.TEAL)
	draw_line(Vector2(MARGIN, 60), Vector2(width - MARGIN, 60), RULE, 2.0)
	draw_line(Vector2(MARGIN, 63), Vector2(width - MARGIN, 63), RULE, 0.8)

	var right_x: float = MARGIN + LEFT_W + GUTTER
	var right_w: float = width - MARGIN - right_x - 2.0
	_draw_about(font, Rect2(MARGIN, TOP, LEFT_W, ABOUT_H), person, household)
	_draw_week(font, Rect2(MARGIN, WEEK_Y, LEFT_W, BOTTOM - WEEK_Y))
	_draw_neighbors(font, Rect2(right_x, TOP, right_w, BOTTOM - TOP))


static func _pill(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box


## A filled tag ending at right_x, centred on y. Returns its width.
func _badge(right_x: float, y: float, text: String, color: Color) -> float:
	var text_w: float = _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var w: float = text_w + 14.0
	var rect: Rect2 = Rect2(right_x - w, y - 7.5, w, 15)
	draw_style_box(_pill(color, color.darkened(0.25), 7), rect)
	draw_string(_bold, Vector2(rect.position.x, y + 3.5), text, HORIZONTAL_ALIGNMENT_CENTER, w, 9, PANEL)
	return w


## A panel with a heading and a tag; returns the rectangle left for content.
func _panel(rect: Rect2, title: String, tag: String, tag_color: Color) -> Rect2:
	draw_style_box(_pill(PANEL, Color(RULE, 0.28), 5), rect)
	var badge_w: float = _badge(rect.end.x - 7.0, rect.position.y + 13.0, tag, tag_color)
	draw_string(_bold, Vector2(rect.position.x + PAD, rect.position.y + 17.0), title.to_upper(),
			HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - PAD - badge_w - 12.0, 11, HudArt.TEAL)
	draw_line(Vector2(rect.position.x + 1, rect.position.y + PANEL_HEAD - 2), Vector2(rect.end.x - 1, rect.position.y + PANEL_HEAD - 2),
			Color(tag_color, 0.55), 1.5)
	return Rect2(rect.position.x + PAD, rect.position.y + PANEL_HEAD + 4.0, rect.size.x - 2.0 * PAD, rect.size.y - PANEL_HEAD - 4.0 - PAD + 2.0)


## A label and a value on one ruled line; returns the next baseline.
func _fact(font: Font, x: float, y: float, w: float, label: String, value: String) -> float:
	draw_string(font, Vector2(x, y), label, HORIZONTAL_ALIGNMENT_LEFT, 64.0, 11, INK_SOFT)
	draw_string(_bold, Vector2(x + 64.0, y), value, HORIZONTAL_ALIGNMENT_RIGHT, w - 64.0, 11, INK)
	draw_line(Vector2(x, y + 4.0), Vector2(x + w, y + 4.0), Color(RULE, 0.12), 1.0)
	return y + 16.0


# --- About -------------------------------------------------------------------

func _draw_about(font: Font, rect: Rect2, person: Dictionary, household: Dictionary) -> void:
	var inner: Rect2 = _panel(rect, "About", "FICTIONAL", FICTION)
	var x: float = inner.position.x
	var w: float = inner.size.x
	var y: float = inner.position.y + 10.0
	var home_id: String = household["home_id"]
	var home: String = str(_sim.area.buildings[home_id]["label"]) if _sim.area.buildings.has(home_id) else "None"
	y = _fact(font, x, y, w, "Home", home)
	y = _fact(font, x, y, w, "Household", "the %s" % household["name"])
	var family: PackedStringArray = []
	for member_id: String in household["member_ids"]:
		if member_id != _id:
			family.append(Describe.given_name(_sim, member_id))
	y = _fact(font, x, y, w, "Lives with", ", ".join(family) if not family.is_empty() else "nobody")
	var traits: Array = person["traits"]
	y = _fact(font, x, y, w, "Traits", ", ".join(PackedStringArray(traits)) if not traits.is_empty() else "none marked")

	# Mood and what they are doing.
	var mood: Dictionary = Describe.mood(person)
	y += 4.0
	HudArt.face(self, Vector2(x + 7.0, y - 4.0), 7.0, mood["face"], true)
	draw_string(_bold, Vector2(x + 20.0, y), mood["word"], HORIZONTAL_ALIGNMENT_LEFT, w - 20.0, 12, HudArt.CHERRY if mood["face"] == "low" else INK)
	y += 16.0
	draw_string(font, Vector2(x, y), Describe.activity(_sim, person), HORIZONTAL_ALIGNMENT_LEFT, w, 11, HudArt.TEAL)
	y += 10.0

	# Needs, in numbers here only.
	for need_name: String in Records.NEED_NAMES:
		var level: int = person["needs"][need_name]
		@warning_ignore("integer_division")
		var percent: int = level * 100 / Records.NEED_MAX
		HudArt.need_icon(self, Vector2(x + 7.0, y + 7.0), need_name, HudArt.TEAL, PANEL)
		draw_string(font, Vector2(x + 18.0, y + 11.0), NEED_LABELS[need_name], HORIZONTAL_ALIGNMENT_LEFT, 60.0, 11, INK)
		var track: Rect2 = Rect2(x + 80.0, y + 4.0, w - 80.0 - 36.0, 7.0)
		draw_style_box(_pill(HudArt.PAPER_DARK, HudArt.PAPER_DARK.darkened(0.1), 3), track)
		var fill_color: Color = HudArt.LEAF if percent > NEED_GOOD_PERCENT else (HudArt.MUSTARD if percent >= NEED_LOW_PERCENT else HudArt.CHERRY)
		if level > 0:
			var fill: Rect2 = Rect2(track.position, Vector2(maxf(track.size.y, track.size.x * float(level) / float(Records.NEED_MAX)), track.size.y))
			draw_style_box(_pill(fill_color, fill_color.darkened(0.15), 3), fill)
		draw_string(font, Vector2(track.end.x, y + 11.0), "%d%%" % percent, HORIZONTAL_ALIGNMENT_RIGHT, 36.0, 10, INK_SOFT)
		y += 16.0


# --- This week ---------------------------------------------------------------

func _draw_week(font: Font, rect: Rect2) -> void:
	var inner: Rect2 = _panel(rect, "This week", "SINCE MONDAY", HudArt.TEAL)
	var x: float = inner.position.x
	var w: float = inner.size.x
	var y: float = inner.position.y
	var cells: Array[Array] = [["TALKS", str(_week_talks)], ["MINUTES TALKING", str(_week_minutes)], ["FIRST MEETINGS", str(_week_first.size())]]
	var cell_w: float = w / float(cells.size())
	for index: int in cells.size():
		var cx: float = x + cell_w * float(index)
		draw_string(_bold, Vector2(cx, y + 20.0), cells[index][1], HORIZONTAL_ALIGNMENT_CENTER, cell_w, 20, INK)
		draw_string(font, Vector2(cx, y + 32.0), cells[index][0], HORIZONTAL_ALIGNMENT_CENTER, cell_w, 8, INK_SOFT)
		if index > 0:
			draw_line(Vector2(cx, y + 4.0), Vector2(cx, y + 32.0), Color(RULE, 0.15), 1.0)
	y += 48.0
	var lines: Array[String] = []
	var cares: String = "" if _players else People.cares(_sim, _id)
	if cares != "":
		lines.append(cares)
	if _week_talks == 0:
		draw_string(_italic, Vector2(x, y), "No conversations yet this week.", HORIZONTAL_ALIGNMENT_LEFT, w, 11, INK_SOFT)
		if cares != "":
			draw_multiline_string(font, Vector2(x, y + 18.0), cares, HORIZONTAL_ALIGNMENT_LEFT, w, 11, 4, INK)
		return
	if not _week_first.is_empty():
		var names: PackedStringArray = []
		for other: String in _week_first:
			names.append(Describe.given_name(_sim, other))
		lines.append("Met for the first time: %s." % ", ".join(names))
	var most: String = ""
	for other: String in _week_with:
		if most == "" or int(_week_with[other]) > int(_week_with[most]) or (int(_week_with[other]) == int(_week_with[most]) and other < most):
			most = other
	lines.append("Talked most with %s (%d %s)." % [Describe.given_name(_sim, most), _week_with[most], "time" if int(_week_with[most]) == 1 else "times"])
	for line: String in lines:
		if y > inner.end.y:
			break
		var most_lines: int = 4 if line == cares else 2
		draw_multiline_string(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, w, 11, most_lines, INK)
		var used: int = roundi(font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, w, 11).y / font.get_height(11))
		y += float(clampi(used, 1, most_lines)) * font.get_height(11) + 3.0


# --- Neighbors ---------------------------------------------------------------

func _draw_neighbors(font: Font, rect: Rect2) -> void:
	var inner: Rect2 = _panel(rect, "Neighbors", "FICTIONAL", FICTION)
	var x: float = inner.position.x
	var w: float = inner.size.x
	var y: float = inner.position.y
	var given: String = _sim.state.people[_id]["given_name"]
	_rows.clear()
	if _neighbors.is_empty():
		_para(font, x, y + 12.0, w, "%s has not met anyone outside the family yet." % given, 11, INK)
		return
	draw_string(font, Vector2(x, y + 8.0), "Warmest first. Regard: %s's, then theirs back." % given, HORIZONTAL_ALIGNMENT_LEFT, w, 9, INK_SOFT)
	y += 14.0
	var foot_y: float = inner.end.y - 2.0
	var room: int = int((foot_y - 12.0 - y) / ROW_H)
	var shown: int = mini(room, _neighbors.size())
	if shown < _neighbors.size():
		shown = maxi(room - 1, 0)
	for index: int in shown:
		var entry: Dictionary = _neighbors[index]
		var other_id: String = entry["id"]
		var other: Dictionary = _sim.state.people[other_id]
		var row: Rect2 = Rect2(x - 4.0, y, w + 8.0, ROW_H - 2.0)
		_rows.append([row, other_id])
		if index == _hover:
			draw_style_box(_pill(HOVER, Color(HudArt.MUSTARD, 0.75), 4), row)
		elif index % 2 == 0:
			draw_style_box(_pill(ROW, Color(ROW, 0.0), 4), row)
		var other_players: bool = _sim.state.households[other["household_id"]]["player_controlled"]
		People.portrait(self, Rect2(x, y, 20.0, 20.0), _sim, other_id)
		var mid: float = y + 14.0
		draw_string(_bold, Vector2(x + 23.0, mid), other["given_name"], HORIZONTAL_ALIGNMENT_LEFT, 70.0, 11, HudArt.TEAL if other_players else INK)
		draw_string(_bold, Vector2(x + 96.0, mid), entry["word"], HORIZONTAL_ALIGNMENT_LEFT, 74.0, 10, WORD_COLORS[entry["word"]])
		var meter: Rect2 = Rect2(x + 172.0, y + 5.0, 44.0, 9.0)
		HudArt.regard_meter(self, meter, entry["mine"], entry["theirs"], true, REGARD_SPAN)
		draw_string(font, Vector2(meter.end.x, mid), "%+d / %+d" % [entry["mine"], entry["theirs"]], HORIZONTAL_ALIGNMENT_RIGHT, x + w - meter.end.x, 10, INK)
		y += ROW_H
	var foot: String = "Click a name to read about them. All are invented."
	if shown < _neighbors.size():
		foot = "and %d more. Click a name to read about them." % (_neighbors.size() - shown)
	draw_string(_italic, Vector2(x, foot_y), foot, HORIZONTAL_ALIGNMENT_LEFT, w, 10, INK_SOFT)


func _para(font: Font, x: float, y: float, w: float, text: String, font_size: int, color: Color) -> void:
	draw_multiline_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, w, font_size, 4, color)
