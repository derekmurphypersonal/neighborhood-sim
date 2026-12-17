extends Control
## Story cards: small cards that slide in at the top right of the map for
## moments in the player's household's week (a first meeting, new friends, a
## falling-out, a birthday, payday). Two small portraits (or a portrait and a
## picture) and one line. They do not stop the game, go by themselves after
## a few seconds, and at most three show at once; a click asks for the
## person's page (card_clicked). main.gd decides what is worth a card, from
## the event log and relationships only. Presentation only: nothing is stored.

signal card_clicked(person_id: String)

const HudArt := preload("res://view/hud_art.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const WorldView := preload("res://view/world_view.gd")
const Describe := preload("res://view/describe.gd")

## How long a card stays, in real seconds (not while the pointer is on it or
## while a sheet covers the screen).
const SHOW_SECONDS: float = 5.0
const SLIDE_SECONDS: float = 0.28
const FADE_SECONDS: float = 0.45
const MAX_CARDS: int = 3
const CARD_SIZE: Vector2 = Vector2(270, 54)
const GAP: float = 6.0
## The cards' right edge: inside the map's right edge, beside the side panel.
const RIGHT_X: float = 894.0
## The top of the stack when no tip bubble is showing (just inside the map,
## below the fictional-street badge).
const TOP_Y: float = 80.0
const KICKERS: Dictionary = {
	"meet": "FIRST MEETING", "friends": "NEW FRIENDS", "fallout": "A FALLING-OUT",
	"cake": "BIRTHDAY", "coin": "PAYDAY", "basket": "A HELPING HAND", "guest": "A GUEST AT HOME",
}
const PORTRAIT: float = 36.0
const PAPER: Color = Color("#FFF8E6")

var _sim: RefCounted
## Each: {kind, ids, line, open_id, age, node}.
var _cards: Array[Dictionary] = []
var _top: float = TOP_Y
var _blocked: bool = false
var _font: Font
var _bold: FontVariation
## Every card ever added in this run, for the self-check.
var shown_total: int = 0


func setup(sim: RefCounted) -> void:
	_sim = sim
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_font = get_theme_default_font()
	_bold = FontVariation.new()
	_bold.base_font = _font
	_bold.variation_embolden = 0.8


## Where the stack starts: below the tip bubble when one is showing.
func set_top(y: float) -> void:
	_top = y


## Stops the cards ageing while a sheet covers the screen.
func set_blocked(blocked: bool) -> void:
	_blocked = blocked


func count() -> int:
	return _cards.size()


## kind is one of KICKERS' keys; ids are one or two people (shown left to
## right); open_id is whose page a click opens.
func add(kind: String, ids: Array[String], line: String, open_id: String) -> void:
	var node: Control = Control.new()
	node.size = CARD_SIZE
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.tooltip_text = "Click to read about %s" % Describe.given_name(_sim, open_id)
	var card: Dictionary = {"kind": kind, "ids": ids, "line": line, "open_id": open_id, "age": 0.0, "node": node, "hover": false}
	node.draw.connect(func() -> void: _draw_card(node, card))
	node.mouse_entered.connect(func() -> void: card["hover"] = true; node.queue_redraw())
	node.mouse_exited.connect(func() -> void: card["hover"] = false; node.queue_redraw())
	node.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not event.is_pressed():
			node.accept_event()
			card_clicked.emit(open_id)
			_remove(card))
	add_child(node)
	_cards.append(card)
	shown_total += 1
	while _cards.size() > MAX_CARDS:
		_remove(_cards[0])
	_place()


## Clicks the newest card, as a player would (for the self-check).
func click_newest() -> bool:
	if _cards.is_empty():
		return false
	var card: Dictionary = _cards[_cards.size() - 1]
	card_clicked.emit(card["open_id"])
	_remove(card)
	return true


func clear() -> void:
	while not _cards.is_empty():
		_remove(_cards[0])


func _remove(card: Dictionary) -> void:
	_cards.erase(card)
	(card["node"] as Control).queue_free()


func _process(delta: float) -> void:
	if _cards.is_empty():
		return
	for card: Dictionary in _cards.duplicate():
		if not _blocked and not card["hover"]:
			card["age"] = float(card["age"]) + delta
		if float(card["age"]) >= SHOW_SECONDS:
			_remove(card)
		else:
			(card["node"] as Control).queue_redraw()
	_place()


## Newest at the top; each slides in from the right and fades at the end.
func _place() -> void:
	var y: float = _top
	for index: int in range(_cards.size() - 1, -1, -1):
		var card: Dictionary = _cards[index]
		var node: Control = card["node"]
		var age: float = card["age"]
		var slide: float = ease(clampf(age / SLIDE_SECONDS, 0.0, 1.0), 0.35)
		var fade: float = clampf((SHOW_SECONDS - age) / FADE_SECONDS, 0.0, 1.0)
		node.position = Vector2(RIGHT_X - CARD_SIZE.x + (1.0 - slide) * 40.0, y)
		node.modulate.a = minf(slide * 1.4, 1.0) * fade
		y += CARD_SIZE.y + GAP


func _draw_card(node: Control, card: Dictionary) -> void:
	var kind: String = card["kind"]
	var accent: Color = HudArt.event_color(kind)
	var rect: Rect2 = Rect2(Vector2.ZERO, node.size)
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = PAPER if not card["hover"] else Color("#FFF1C9")
	box.border_color = accent
	box.set_border_width_all(1)
	box.border_width_left = 5
	box.set_corner_radius_all(9)
	box.shadow_color = Color(0.12, 0.08, 0.05, 0.30)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0, 2)
	box.anti_aliasing = true
	node.draw_style_box(box, rect)

	# Two portraits, the second overlapping the first; with one person, their
	# portrait and the moment's picture.
	var ids: Array[String] = card["ids"]
	var at: Vector2 = Vector2(12, (rect.size.y - PORTRAIT) / 2.0)
	var second: Vector2 = at + Vector2(PORTRAIT * 0.62, 0)
	_portrait(node, Rect2(at, Vector2(PORTRAIT, PORTRAIT)), ids[0])
	if ids.size() > 1:
		node.draw_circle(second + Vector2(PORTRAIT, PORTRAIT) / 2.0, PORTRAIT / 2.0 + 1.5, box.bg_color)
		_portrait(node, Rect2(second, Vector2(PORTRAIT, PORTRAIT)), ids[1])
	var icon_at: Vector2 = (second if ids.size() > 1 else at) + Vector2(PORTRAIT - 4.0, PORTRAIT - 6.0)
	node.draw_circle(icon_at, 9.5, box.bg_color)
	HudArt.event_icon(node, icon_at, kind, 8.0)

	var text_x: float = second.x + PORTRAIT + 10.0
	var text_w: float = rect.size.x - text_x - 10.0
	node.draw_string(_bold, Vector2(text_x, 21), KICKERS.get(kind, ""), HORIZONTAL_ALIGNMENT_LEFT, text_w, 10, accent.darkened(0.1))
	# The line shrinks a little rather than run off the card.
	var line: String = card["line"]
	var font_size: int = 14
	while font_size > 11 and _bold.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > text_w:
		font_size -= 1
	node.draw_string(_bold, Vector2(text_x, 39), line, HORIZONTAL_ALIGNMENT_LEFT, text_w, font_size, HudArt.INK)
	# A thin line along the foot shows how long the card has left.
	var left: float = clampf(1.0 - float(card["age"]) / SHOW_SECONDS, 0.0, 1.0)
	node.draw_line(Vector2(text_x, rect.size.y - 7.0), Vector2(text_x + text_w * left, rect.size.y - 7.0), Color(accent, 0.45), 2.0)


func _portrait(node: Control, rect: Rect2, person_id: String) -> void:
	var person: Dictionary = _sim.state.people[person_id]
	var players: bool = _sim.state.households[person["household_id"]]["player_controlled"]
	var child: bool = SimDate.age_on(person["birth_day"], _sim.clock.day_index) < WorldView.CHILD_AGE
	HudArt.portrait(node, rect, person_id, players, child, Describe.mood(person)["face"])
