extends Control
## Small tips shown the first time something happens: one bubble at a time
## above the row of buttons, dismissed with its own. Each tip shows once. This node only keeps the list of tips already
## seen and tells its owner when one is shown (tip_shown); main.gd decides
## whether that list is kept between runs. Presentation only.

signal tip_shown(tip_id: String)

const HudArt := preload("res://view/hud_art.gd")
const Look := preload("res://view/look.gd")

## What each tip says: only what the story does not teach by doing. The keys
## are the moments play_screen.gd watches for.
const TIPS: Dictionary = {
	"look": "Walk with the arrow keys, and press E to talk, go in or do what is in front of you. Drag to look around; pinch or scroll to come closer.",
	"talk": "People differ. Some love a joke, some like to be asked about themselves. What you learn about someone gives you more to talk about next time.",
	"hello": "Neighbors say hello as you pass. Stop and talk if you like: friends are made by what you do, not by waiting.",
	"payday": "Wages come in on Friday for the days worked, and the rent and any bills go out on Monday.",
	"mark": "A \"!\" means something is going on. Click it to go and see, and perhaps take a hand in it. Or leave them to it: it will end by itself.",
	"inside": "This is what it's like inside. Click a room to see what you can do there, the people to talk with them, and the door to go out.",
	"night": "You go to bed by yourself when it's late. Once you're asleep, press \"Skip ahead\".",
}
## The bubble's lower right corner, from the screen's: above the row of buttons.
const FROM_CORNER: Vector2 = Vector2(12, 64)
const TEXT_WIDTH: float = 250.0
const FADE_SECONDS: float = 0.25
## A tip goes by itself after this long, in real seconds.
const SHOW_SECONDS: float = 14.0

var _enabled: bool = true
var _seen: Array[String] = []
var _queue: Array[String] = []
var _current: String = ""
var _blocked: bool = false
var _shown_for: float = 0.0
var _card: PanelContainer
var _text: Label
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = PanelContainer.new()
	_card.visible = false
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color("#FFF6DC")
	box.border_color = HudArt.MUSTARD
	box.set_border_width_all(2)
	box.border_width_left = 6
	box.set_corner_radius_all(9)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 7
	box.content_margin_bottom = 8
	box.shadow_color = Color(0.12, 0.08, 0.05, 0.32)
	box.shadow_size = 7
	box.shadow_offset = Vector2(0, 2)
	_card.add_theme_stylebox_override("panel", box)
	add_child(_card)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_card.add_child(row)
	var bulb: Control = Control.new()
	bulb.custom_minimum_size = Vector2(22, 26)
	bulb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bulb.draw.connect(func() -> void: HudArt.bulb(bulb, Vector2(11, 12), 8.0))
	row.add_child(bulb)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	row.add_child(column)
	var caption: Label = Label.new()
	caption.text = "TIP"
	caption.add_theme_font_size_override("font_size", 10)
	caption.add_theme_color_override("font_color", HudArt.MUSTARD.darkened(0.3))
	column.add_child(caption)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	_text.add_theme_font_size_override("font_size", Look.px(13))
	_text.add_theme_color_override("font_color", HudArt.INK)
	column.add_child(_text)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	var got_it: Button = Button.new()
	got_it.text = "Got it"
	got_it.theme_type_variation = "RowButton"
	got_it.focus_mode = Control.FOCUS_NONE
	got_it.tooltip_text = "Close this tip. Each tip is shown once; \"Show tips\" in Settings turns them off or brings them back."
	got_it.pressed.connect(dismiss)
	buttons.add_child(got_it)


## Starts with these tips already seen. With enabled false nothing is shown.
func setup(seen_ids: Array, enabled: bool) -> void:
	_seen.clear()
	for id: Variant in seen_ids:
		if TIPS.has(str(id)) and not _seen.has(str(id)):
			_seen.append(str(id))
	_queue.clear()
	_enabled = enabled
	if not enabled or _seen.has(_current):
		_hide_now()


## Asks for a tip to be shown. Returns true if it will be (now or after the
## one on screen); false if it has been seen, is unknown, or tips are off.
func offer(tip_id: String) -> bool:
	if not _enabled or not TIPS.has(tip_id) or _seen.has(tip_id) or _queue.has(tip_id) or tip_id == _current:
		return false
	_queue.append(tip_id)
	return true


## The tips shown so far, for the owner to keep.
func seen() -> Array[String]:
	return _seen.duplicate()


func is_on() -> bool:
	return _enabled


func showing() -> String:
	return _current


## While blocked (a sheet is open over the game) no tip appears; one already
## showing waits underneath.
func set_blocked(blocked: bool) -> void:
	_blocked = blocked


func dismiss() -> void:
	if _current == "":
		return
	_current = ""
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_card, "modulate:a", 0.0, FADE_SECONDS * 0.6)
	_tween.tween_callback(func() -> void: _card.visible = _current != "")


func _hide_now() -> void:
	_current = ""
	if _tween != null:
		_tween.kill()
	_card.visible = false


func _process(delta: float) -> void:
	if _current != "":
		_shown_for += delta
		if _shown_for > SHOW_SECONDS and not _blocked:
			dismiss()
		return
	if _queue.is_empty() or _blocked or not _enabled:
		return
	_show(_queue.pop_front())


func _show(tip_id: String) -> void:
	_current = tip_id
	_shown_for = 0.0
	_seen.append(tip_id)
	_text.text = TIPS[tip_id]
	_card.visible = true
	_card.reset_size()
	_card.size = _card.get_combined_minimum_size()
	var rest: Vector2 = Look.screen - FROM_CORNER - _card.size
	if _tween != null:
		_tween.kill()
	_card.modulate.a = 0.0
	_card.position = rest + Vector2(0.0, -10.0)
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_card, "modulate:a", 1.0, FADE_SECONDS)
	_tween.tween_property(_card, "position", rest, FADE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tip_shown.emit(tip_id)
