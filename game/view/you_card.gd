extends PanelContainer
## Bottom left: the main character. Portrait, name, what they are doing in
## words, four small need meters that only call attention when low, and the
## household's money. A click opens the menu of what they can do.
## Presentation only.

signal clicked(at: Vector2)

const Look := preload("res://view/look.gd")
const Portrait := preload("res://view/portrait.gd")
const Describe := preload("res://view/describe.gd")
const HudArt := preload("res://view/hud_art.gd")
const Records := preload("res://sim/state/records.gd")

const PORTRAIT: float = 78.0
const WORDS_WIDTH: int = 236
## Below this a need calls attention, in percent.
const LOW_PERCENT: int = 35
const FAIR_PERCENT: int = 55
const NEED_WORDS: Dictionary = {
	"hunger": ["Food", "You're hungry. Have something to eat."],
	"rest": ["Rest", "You're tired. Time for some sleep."],
	"company": ["Company", "You could do with some company."],
	"fun": ["Fun", "You could do with some fun."],
}

var _sim: RefCounted
var _doing: Label
var _money: Label
var _meters: Control
var _advice: Label


func setup(sim: RefCounted) -> void:
	_sim = sim
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_stylebox_override("panel", Look.with_shadow(Look.with_border(Look.box(Look.PANEL, 14, 10, 8), Look.TEAL, 2), 8))
	var me: Dictionary = _sim.state.main_character()
	tooltip_text = "This is you. Click for what you can do."
	var row: HBoxContainer = Look.row(11)
	add_child(row)
	var face: Portrait = Portrait.new()
	face.setup(_sim, me["id"], PORTRAIT)
	row.add_child(face)
	var you: PanelContainer = PanelContainer.new()
	you.mouse_filter = Control.MOUSE_FILTER_IGNORE
	you.add_theme_stylebox_override("panel", Look.box(Look.TEAL, 7, 7, 0))
	you.add_child(Look.label("YOU", 10, Look.PANEL, true))
	face.add_child(you)
	you.position = Vector2(PORTRAIT / 2.0 - 18.0, PORTRAIT - 13.0)
	var words: VBoxContainer = Look.column(1)
	words.custom_minimum_size = Vector2(Look.px(WORDS_WIDTH), 0)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	var top: HBoxContainer = Look.row(8)
	words.add_child(top)
	var name_label: Label = Look.label("%s %s" % [me["given_name"], me["family_name"]], 17, Look.INK, true)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	_money = Look.label("", 14, Look.LEAF.darkened(0.15), true)
	_money.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_money)
	_doing = Look.label("", 14, Look.TEAL)
	_doing.clip_text = true
	_doing.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(_doing)
	_meters = Control.new()
	_meters.custom_minimum_size = Vector2(0, 22)
	_meters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meters.draw.connect(_draw_meters)
	words.add_child(_meters)
	_advice = Look.label("", 12, Look.CHERRY, true)
	_advice.visible = false
	words.add_child(_advice)
	refresh()


func refresh(doing: String = "") -> void:
	var me: Dictionary = _sim.state.main_character()
	_doing.text = doing if doing != "" else Describe.activity(_sim, me)
	_money.text = Describe.money(int(_sim.state.households[me["household_id"]]["funds_cents"]))
	var lowest: String = ""
	for need: String in Records.NEED_NAMES:
		if need == "rest" and me["action"].get("kind", "") == "sleep":
			continue  # being seen to
		if _percent(need) < LOW_PERCENT and (lowest == "" or _percent(need) < _percent(lowest)):
			lowest = need
	_advice.visible = lowest != ""
	if lowest != "":
		_advice.text = NEED_WORDS[lowest][1]
	_meters.queue_redraw()


func _percent(need: String) -> int:
	@warning_ignore("integer_division")
	return int(_sim.state.main_character()["needs"][need]) * 100 / Records.NEED_MAX


func _process(_delta: float) -> void:
	if _advice.visible:
		_meters.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not event.is_pressed():
		accept_event()
		clicked.emit(get_global_rect().position + Vector2(size.x, 0.0))


## An icon and a short bar for each need: quiet when all is well, cherry and
## gently pulsing when low.
func _draw_meters() -> void:
	var slot: float = _meters.size.x / float(Records.NEED_NAMES.size())
	var middle: float = _meters.size.y / 2.0 + 1.0
	for index: int in Records.NEED_NAMES.size():
		var need: String = Records.NEED_NAMES[index]
		var percent: int = _percent(need)
		var left: float = slot * float(index)
		var color: Color = Look.LEAF.lerp(Look.TEAL, 0.3)
		if percent < LOW_PERCENT:
			var beat: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 1000.0 * TAU * 0.8)
			color = Look.CHERRY
			_meters.draw_style_box(Look.box(Color(Look.CHERRY, 0.10 + 0.12 * beat), 6), Rect2(left - 1.0, middle - 10.0, slot - 5.0, 20.0))
		elif percent < FAIR_PERCENT:
			color = Look.MUSTARD.darkened(0.1)
		HudArt.need_icon(_meters, Vector2(left + 9.0, middle), need, color if percent < LOW_PERCENT else Look.INK_SOFT, Look.PANEL)
		var track: Rect2 = Rect2(left + 20.0, middle - 3.0, slot - 30.0, 6.0)
		_meters.draw_style_box(Look.box(Look.PAPER_DARK, 3), track)
		var filled: float = maxf(track.size.x * float(percent) / 100.0, 6.0)
		_meters.draw_style_box(Look.box(color, 3), Rect2(track.position, Vector2(filled, track.size.y)))
