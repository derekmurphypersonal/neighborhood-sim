extends Control
## A real event of the day, as a cutting from a paper drawn in code (D-058).
## It always says that this is real history, how sure of it the record is,
## what was assumed for play, and where it comes from (CLAUDE.md rule 6).
## The wording is the game's own; no newspaper of the time is quoted.
## Presentation only.

const Look := preload("res://view/look.gd")
const Describe := preload("res://view/describe.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")

const PAPER: Color = Color("#F6EEDB")
const RULE: Color = Color("#3B2F2A")
const WIDTH: float = 560.0
const MARGIN: float = 26.0

var _event: Dictionary


func setup(event: Dictionary) -> void:
	_event = event
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var width: float = float(Look.px(int(WIDTH)))
	var inner: float = width - MARGIN * 2.0
	var column: VBoxContainer = Look.column(7)
	column.position = Vector2(MARGIN, 18)
	column.custom_minimum_size = Vector2(inner, 0)
	add_child(column)
	var top: HBoxContainer = Look.row(10)
	column.add_child(top)
	var stamp: PanelContainer = PanelContainer.new()
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_theme_stylebox_override("panel", Look.box(Look.TEAL, 5, 9, 2))
	stamp.add_child(Look.label("REAL HISTORY", 11, Look.PAPER, true))
	top.add_child(stamp)
	top.add_child(Look.label(str(event["scope"]), 13, Look.INK_SOFT))
	top.add_child(Look.filler())
	top.add_child(Look.label(_date(), 13, Look.INK_SOFT))
	column.add_child(_line(2.0))
	var head: Label = Look.wrapped(event["headline"], 29, inner, Look.INK, true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(head)
	column.add_child(_line(1.0))
	column.add_child(Look.wrapped(event["text"], 17, inner, Look.INK))
	var notes: Array[String] = []
	if event.has("shown_note"):
		notes.append(event["shown_note"])
	if event.has("field_provenance"):
		notes.append(event["field_provenance"]["effects"]["reasoning"])
	if not notes.is_empty():
		column.add_child(Look.wrapped("For the game: " + " ".join(PackedStringArray(notes)), 12, inner, Look.CHERRY.darkened(0.1)))
	column.add_child(_line(1.0))
	column.add_child(Look.wrapped("Source: %s. Status: %s." % [source_words(event), event["provenance"]["status"]], 11, inner, Look.INK_SOFT))
	custom_minimum_size = Vector2(width, 0)
	column.resized.connect(func() -> void:
		custom_minimum_size = Vector2(width, column.size.y + 36.0)
		queue_redraw())


## The sources in words a reader can look for; the register has the rest.
static func source_words(event: Dictionary) -> String:
	var words: PackedStringArray = []
	for source: Dictionary in event["provenance"]["sources"]:
		words.append("%s, %s" % [SOURCE_NAMES.get(source["source_id"], source["source_id"]), source["locator"]])
	return "; ".join(words)


## Short names for docs/research/SOURCES.md's entries.
const SOURCE_NAMES: Dictionary = {
	"S-CENSUS-HIST": "U.S. Census Bureau", "S-USPS-HIST": "U.S. Postal Service Historian", "S-SABR-GAMES": "Society for American Baseball Research",
	"S-BBREF": "Sports Reference", "S-CELTICS-GBH": "GBH News, 2025", "S-MALDEN-CITY": "City of Malden, \"The Voices of Malden\"",
	"S-ADVOCATE": "Malden Advocate, 2022", "S-MIT-TOBIN": "K. Davenport, MIT thesis, 1999", "S-SMOKE-CMOS": "K. Hamilton, CMOS Bulletin",
	"S-CRS-HOLIDAYS": "Congressional Research Service", "S-CRIMSON-1950": "The Harvard Crimson", "S-MICHDAILY-1950": "The Michigan Daily",
	"S-TRUMAN-PAPERS": "Public Papers of President Truman",
}


func _date() -> String:
	var date: Dictionary = SimDate.from_day_index(int(_event["day"]))
	var month: String = Describe.MONTH_NAMES[int(date["month"]) - 1]
	match str(_event["date_precision"]):
		"year": return str(date["year"])
		"month": return "%s %d" % [month, date["year"]]
	return "%s, %s %d, %d" % [SimDate.weekday_name(int(_event["day"])), month, date["day"], date["year"]]


func _line(thick: float) -> ColorRect:
	var rule: ColorRect = ColorRect.new()
	rule.color = Color(RULE, 0.75)
	rule.custom_minimum_size = Vector2(0, thick)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _draw() -> void:
	draw_rect(Rect2(Vector2(4, 4), size), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	draw_rect(Rect2(Vector2(5, 5), size - Vector2(10, 10)), Color(RULE, 0.25), false, 1.0)
