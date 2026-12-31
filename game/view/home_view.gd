extends Control
## The inside of a building seen as an open doll's house: its rooms from the
## floor plan, furnished, with everyone who is in it doing what they are
## doing: the player's home, a neighbor's or the store (P-072). Each house has
## its own paper on the walls, its own furniture and some one thing of its own;
## a building nobody has made an inside for says so and still shows
## who is there. Presentation only: reads the simulation, changes nothing.
##
## Rooms are where the player clicks to do things, so each has a button-like
## tag with what it is for, and lights up under the pointer. All of it is
## invented (D-032) and says so on the card.
##
## It fills whatever size it is given, from about 420 by 320 up. The rooms
## keep their places in the plan but are stretched a little to fill the card,
## and the plan may be laid on its side to fit.
##
## Drawn in layers that keep what they drew: the rooms and what stands
## behind people; the people; what stands in front of them (a table, a
## quilt) and the evening; and the marks. Only the marks are drawn every frame.

## A click on a "room" (its ID), a "person" (theirs) or the front "door" (the
## building's ID), and where on the screen.
signal target_clicked(kind: String, id: String, at: Vector2)

const Simulation := preload("res://sim/simulation.gd")
const History := preload("res://sim/systems/history.gd")
const Records := preload("res://sim/state/records.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Weather := preload("res://sim/systems/weather.gd")
const FigureArt := preload("res://view/figure_art.gd")
const Describe := preload("res://view/describe.gd")
const WorldView := preload("res://view/world_view.gd")

const PAPER: Color = Color("#F3E9D2")
const TEAL: Color = Color("#2F5D62")
const TEAL_DARK: Color = Color("#22474B")
const MUSTARD: Color = Color("#E0A526")
const CHERRY: Color = Color("#B5442F")
const INK: Color = Color("#3B2F2A")
const PALE: Color = Color("#FFF3C9")
const WOOD: Color = Color("#8A5B38")
const WOOD_DARK: Color = Color("#5C3A24")
const WOOD_LIGHT: Color = Color("#B98755")
const ENAMEL: Color = Color("#F6F3E8")
const STEEL: Color = Color("#8E9196")
const TIMBER: Color = Color("#4A3528")
const LAMP: Color = Color("#FFD98A")
const EVENING: Color = Color(0.09, 0.11, 0.27)

## Wallpaper, wainscot and floor for each kind of room.
const WALLS: Dictionary = {
	"living": Color("#E9C98F"), "kitchen": Color("#CFE0C3"), "bedroom": Color("#E9C4BC"), "bedroom_spare": Color("#BFD5DF"),
	"bath": Color("#CBE0E2"), "shop": Color("#E8D6A8"), "stockroom": Color("#CDBB9C"), "back_room": Color("#D5CBB0"),
}
const QUILTS: Array[Color] = [Color("#4F78A8"), Color("#C0564A"), Color("#6D9A5B"), Color("#D79B3C"), Color("#8C6496"), Color("#4B8C8C")]
const RUGS: Array[Color] = [Color("#A8483C"), Color("#3F6C80"), Color("#7C5C8A")]
## What other people have on their walls, one set to a house.
const PAPERS: Array[Dictionary] = [
	{"living": Color("#C9D6B8"), "kitchen": Color("#F0DFA8"), "bedroom": Color("#C6CFE3"), "bedroom_spare": Color("#EBCFA9")},
	{"living": Color("#D9B7A0"), "kitchen": Color("#C5DDE0"), "bedroom": Color("#D9D2A6"), "bedroom_spare": Color("#C9DAC0")},
	{"living": Color("#B9CBD6"), "kitchen": Color("#F1D3BE"), "bedroom": Color("#DDC3D8"), "bedroom_spare": Color("#F0E2AE")},
	{"living": Color("#E8D7A2"), "kitchen": Color("#D5DBC9"), "bedroom": Color("#BFD9CF"), "bedroom_spare": Color("#D4C4E0")},
	{"living": Color("#D8C3CE"), "kitchen": Color("#D8E3B6"), "bedroom": Color("#EED2B4"), "bedroom_spare": Color("#B9D3DE")},
	{"living": Color("#CDC0A4"), "kitchen": Color("#E9C7C1"), "bedroom": Color("#C3D7E6"), "bedroom_spare": Color("#DCD9A8")},
]
const SOFAS: Array[Color] = [Color("#7A4B5E"), Color("#5E7F4E"), Color("#B06A3A"), Color("#46688F"), Color("#8C7A4A"), Color("#944A40"), Color("#5C5F78")]
const CHAIRS: Array[Color] = [Color("#4F7F86"), Color("#A8553F"), Color("#6E8C4A"), Color("#8B6BA0"), Color("#C4A24B"), Color("#59779B")]
const CURTAINS: Array[Color] = [Color("#4F7D6A"), Color("#C79A3F"), Color("#6A6FA5"), Color("#B8605A"), Color("#8FA35A"), Color("#A9779A")]
const TILES: Array[Color] = [Color("#9DBB8E"), Color("#8FB2CB"), Color("#D9B25F"), Color("#C98F9E"), Color("#A7A29A")]
const CUPBOARDS: Array[Color] = [Color("#F0D9A0"), Color("#BFD8E2"), Color("#EBC9BC"), Color("#D3D9B4"), Color("#E9E2D0")]
## The one thing a house has that others may not: beside the sofa, and on the
## floor in front.
const PIECES: Array[String] = ["clock", "books", "birdcage", "sewing", "fish", "form"]
const FLOOR_PIECES: Array[String] = ["cat", "papers", "plant", "blocks", "dog", "basket", "boots"]
## What a room is for, on its tag.
const USES: Dictionary = {"living": "relax", "kitchen": "eat", "bedroom": "sleep"}
const USES_ELSEWHERE: Dictionary = {"kitchen": "have a cup", "shop": "buy"}

const MARGIN: float = 10.0
const HEADER: float = 30.0
const WALL: float = 7.0
## How far the plan may be stretched out of its true shape to fill the card.
const MOST_STRETCH: float = 1.5
const GLIDE_MS: float = 650.0

enum {LAYER_ROOMS, LAYER_PEOPLE, LAYER_FRONT, LAYER_MARKS}

var simulation: Simulation
var building_id: String = ""

var _font: Font
var _layers: Array[Control] = []
var _c: CanvasItem              # the layer being drawn on
var _hover: Vector2 = Vector2(-1000, -1000)
var _press: Vector2 = Vector2.INF
var _pointer_kind: String = ""
var _pointer_id: String = ""
var _tag_box: StyleBoxFlat
var _pill_box: StyleBoxFlat
var _you_box: StyleBoxFlat
var _card_box: StyleBoxFlat

## A grown man's height in pixels; furniture is measured against it.
var _h: float = 60.0
## The rooms, in order: {"id", "name", "kind", "rect", "floor" (the part of
## rect below its back wall), "beds" (Rect2s), "seats" ([place, kind])}.
var _rooms: Array[Dictionary] = []
var _house: Rect2 = Rect2()
var _laid_out: Vector2 = Vector2.ZERO
var _door: Rect2 = Rect2()
var _front_room: String = ""
## The openings between rooms, as drawn.
var _gaps: Array[Rect2] = []
## Who is where: person_id -> {"at" (feet), "from", "since", "pose", "face",
## "room", "bed" (index or -1), "prop", "scale"}.
var _people: Dictionary = {}
## Everyone's place in the drawing order, back to front.
var _order: Array = []
var _subjects: Dictionary = {}
var _night: float = 0.0
## The weather seen through the windows: [rain, snow], how grey, snow lying.
var _falling: Array = [0, 0]
var _grey: float = 0.0
var _white: bool = false
var _shown_state: Array = []
var _first_look: bool = true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_card_box = _box(PAPER, TEAL, 2, 10)
	_tag_box = _box(PAPER, WOOD_DARK, 1, 7)
	_tag_box.shadow_color = Color(0.2, 0.1, 0.05, 0.30)
	_tag_box.shadow_size = 2
	_tag_box.shadow_offset = Vector2(0, 2)
	_pill_box = _box(Color(0.15, 0.13, 0.12, 0.84), Color(0, 0, 0, 0), 0, 8)
	_you_box = _box(MUSTARD, INK, 2, 9)
	for index: int in 4:
		var layer: Control = Control.new()
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.draw.connect(_paint.bind(layer, index))
		add_child(layer)
		_layers.append(layer)


static func _box(fill: Color, edge: Color, width: int, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	return box


func setup(sim: Simulation, building: String) -> void:
	simulation = sim
	building_id = building
	_font = ThemeDB.fallback_font
	_people.clear()
	_subjects.clear()
	_laid_out = Vector2.ZERO
	refresh()


## Takes up what has changed in the simulation.
func refresh() -> void:
	if simulation == null or building_id == "" or size.x < 100.0 or size.y < 100.0:
		return
	if size != _laid_out:
		_lay_out()
		_people.clear()
		_first_look = true
	_night = WorldView.night_at(simulation.clock.minute_of_day)
	_place_people()
	var state: Array = [snappedf(_night, 0.05), size, History.is_now(simulation, "lights_out")]
	_falling = [Weather.rain_now(simulation), Weather.snow_now(simulation)]
	_grey = snappedf(float(Weather.cloud(simulation)) / 100.0, 0.25)
	_white = Weather.depth(simulation) >= 5
	state.append_array([_falling, _grey, _white])
	state.append(simulation.state.things.get("owned", {}).size())
	for room: Dictionary in _rooms:
		state.append(room["beds"].size())
	for id: String in _people:
		var person: Dictionary = _people[id]
		state.append_array([id, person["room"], person["pose"], person["bed"], person["to"], person["mood"]])
	if state != _shown_state:
		_shown_state = state
		for index: int in LAYER_MARKS:
			_layers[index].queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and simulation != null:
		refresh()
	elif what == NOTIFICATION_MOUSE_EXIT:
		_hover = Vector2(-1000, -1000)


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or simulation == null:
		return
	for id: String in _people:
		if _progress(_people[id]) < 1.0 or bool(_people[id]["moving"]):
			_people[id]["moving"] = _progress(_people[id]) < 1.0
			_layers[LAYER_PEOPLE].queue_redraw()
	_layers[LAYER_MARKS].queue_redraw()


## The "Show me" guide: an arrow bounces over a "room", a "person" here or
## the "door" until clear_pointer().
func point_at(kind: String, id: String) -> void:
	_pointer_kind = kind
	_pointer_id = id


func clear_pointer() -> void:
	_pointer_kind = ""
	_pointer_id = ""


# --- Laying the rooms out ----------------------------------------------------

func _lay_out() -> void:
	_laid_out = size
	_rooms.clear()
	_house = Rect2(MARGIN, HEADER, size.x - MARGIN * 2.0, size.y - HEADER - MARGIN)
	var plan: Dictionary = simulation.area.interiors.get(building_id, {})
	if plan.is_empty():
		# No inside has been made: one bare room to show who is there.
		_rooms.append({"id": "", "name": "", "kind": "", "rect": _house})
	else:
		_fit_plan(plan["rooms"])
	var smallest: Vector2 = _house.size
	for room: Dictionary in _rooms:
		smallest = smallest.min((room["rect"] as Rect2).size)
	_h = clampf(minf(minf(_house.size.x, _house.size.y) * 0.19, minf(smallest.y * 0.60, smallest.x * 0.62)), 34.0, 150.0)
	for room: Dictionary in _rooms:
		var rect: Rect2 = room["rect"]
		var wall_high: float = minf(_h * 1.22, rect.size.y * 0.42)
		room["floor"] = Rect2(rect.position + Vector2(0, wall_high), rect.size - Vector2(0, wall_high))
		room["beds"] = [] as Array[Rect2]
	_front_room = _rooms[0]["id"]
	for room: Dictionary in _rooms:
		if room["kind"] in ["living", "shop"]:
			_front_room = room["id"]
	var front: Dictionary = _room(_front_room)
	var floor_at: Rect2 = front["floor"]
	var tall: float = (floor_at.position.y - (front["rect"] as Rect2).position.y) * 0.90
	var wide: float = tall * 0.56
	_door = Rect2(floor_at.end.x - wide - _h * 0.16, floor_at.position.y - tall, wide, tall)


## Puts the plan's rooms on the card: turned on its side if that fits better,
## the side toward the street at the bottom or on the right.
func _fit_plan(rooms: Dictionary) -> void:
	var bounds: Rect2 = Rect2()
	var front: Vector2 = Vector2.ZERO
	var first: bool = true
	for room_id: String in rooms:
		var r: Array = rooms[room_id]["rect"]
		var rect: Rect2 = Rect2(r[0], r[1], r[2], r[3])
		bounds = rect if first else bounds.merge(rect)
		first = false
		if rooms[room_id]["kind"] in ["living", "shop"]:
			front = rect.get_center()
	var upright: float = bounds.size.x / bounds.size.y
	var wanted: float = _house.size.x / _house.size.y
	var turned: bool = absf(log(1.0 / upright / wanted)) < absf(log(upright / wanted)) - 0.01
	var shape: Vector2 = Vector2(bounds.size.y, bounds.size.x) if turned else bounds.size
	var scale_by: Vector2 = _house.size / shape
	var least: float = minf(scale_by.x, scale_by.y)
	scale_by = scale_by.min(Vector2(least, least) * MOST_STRETCH)
	var middle: Vector2 = bounds.get_center()
	var flip: Vector2 = Vector2(-1.0 if front.x < middle.x - 1.0 else 1.0, -1.0 if front.y < middle.y - 1.0 else 1.0)
	var drawn: Vector2 = shape * scale_by
	_house = Rect2(_house.get_center() - drawn / 2.0, drawn)
	for room_id: String in rooms:
		var r: Array = rooms[room_id]["rect"]
		var a: Vector2 = (Vector2(r[0], r[1]) - middle) * flip
		var b: Vector2 = (Vector2(float(r[0]) + float(r[2]), float(r[1]) + float(r[3])) - middle) * flip
		if turned:
			a = Vector2(a.y, a.x)
			b = Vector2(b.y, b.x)
		var rect: Rect2 = Rect2(_house.get_center() + a * scale_by, (b - a) * scale_by).abs()
		_rooms.append({"id": room_id, "name": rooms[room_id]["name"], "kind": rooms[room_id]["kind"], "rect": rect.grow(-WALL / 2.0)})
	_rooms.sort_custom(func(one: Dictionary, two: Dictionary) -> bool: return (one["rect"] as Rect2).position.y < (two["rect"] as Rect2).position.y)


func _room(room_id: String) -> Dictionary:
	for room: Dictionary in _rooms:
		if room["id"] == room_id:
			return room
	return _rooms[0]


## The room next to another on a side of the picture ("" for none): the one
## beside it with the longest stretch of wall in common.
func room_beside(room_id: String, toward: Vector2) -> String:
	var here: Rect2 = _room(room_id if room_id != "" else _front_room)["rect"]
	var best: String = ""
	var longest: float = WALL
	for room: Dictionary in _rooms:
		var there: Rect2 = room["rect"]
		var gap: Vector2 = there.get_center() - here.get_center()
		var across: bool = absf(toward.x) > 0.0
		var between: float = 0.0
		var shared: float = 0.0
		if across:
			between = there.position.x - here.end.x if toward.x > 0.0 else here.position.x - there.end.x
			shared = minf(there.end.y, here.end.y) - maxf(there.position.y, here.position.y)
		else:
			between = there.position.y - here.end.y if toward.y > 0.0 else here.position.y - there.end.y
			shared = minf(there.end.x, here.end.x) - maxf(there.position.x, here.position.x)
		if gap.dot(toward) > 0.0 and absf(between) < WALL * 3.0 and shared > longest:
			best = room["id"]
			longest = shared
	return best


## The room the street door is in.
func front_room() -> String:
	return _front_room


func _room_of_kind(kind: String) -> Dictionary:
	for room: Dictionary in _rooms:
		if room["kind"] == kind:
			return room
	return {}


# --- Who is where --------------------------------------------------------------

func _main_id() -> String:
	return simulation.state.main_character_id


func _asleep(person: Dictionary) -> bool:
	var action: Dictionary = person["action"]
	return not action.is_empty() and action["started"] and action["kind"] == "sleep"


func _place_people() -> void:
	var here: Array[Dictionary] = []
	for id: String in simulation.state.sorted_person_ids():
		var person: Dictionary = simulation.state.people[id]
		if person["at"] == Records.AT_INSIDE and person["place_id"] == building_id:
			here.append(person)
			if not _subjects.has(id):
				_subjects[id] = FigureArt.subject(id, person["sex"], SimDate.age_on(person["birth_day"], simulation.clock.day_index), person["look"], person["given_name"], person["household_id"])
	var seated: Dictionary = {}   # room ID -> how many of each kind of place are taken
	var kept: Dictionary = {}
	var sleepers: Array[Dictionary] = []
	for person: Dictionary in here:
		if _asleep(person):
			sleepers.append(person)
	_make_beds(sleepers, kept)
	var by_room: Dictionary = {}
	for person: Dictionary in here:
		if kept.has(person["id"]):
			continue
		var room: Dictionary = _room(person["spot"] if person["spot"] != "" else _front_room)
		if not by_room.has(room["id"]):
			by_room[room["id"]] = []
		(by_room[room["id"]] as Array).append(person)
	for room_id: String in by_room:
		_seat(_room(room_id), by_room[room_id], kept)
	for id: String in kept:
		var new: Dictionary = kept[id]
		var start: Vector2 = new["to"]
		if _people.has(id):
			var old: Dictionary = _people[id]
			start = old["from"] if old["to"] == new["to"] else _feet(old)
			new["since"] = old["since"] if old["to"] == new["to"] else Time.get_ticks_msec()
		else:
			# Someone who has just come in, comes in at the front door.
			if not _first_look and new["bed"] < 0:
				start = Vector2(_door.get_center().x, _door.end.y + 4.0)
			new["since"] = Time.get_ticks_msec()
		new["from"] = start
		new["moving"] = start != new["to"]
	_people = kept
	_first_look = false


## Beds for everyone asleep, and the ones there are anyway. The main
## character and their husband or wife have the big one; the rest have beds in
## the small bedroom, or, if there is none, beside the big one.
func _make_beds(sleepers: Array[Dictionary], kept: Dictionary) -> void:
	var main_room: Dictionary = _room_of_kind("bedroom")
	if main_room.is_empty():
		return
	var spare: Dictionary = _room_of_kind("bedroom_spare")
	var first: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	for person: Dictionary in sleepers:
		if person["role"] in ["self", "spouse"] or (person["role"] == "" and first.size() < 2 and int(_subjects[person["id"]]["age"]) >= 18):
			first.append(person)
		else:
			others.append(person)
	while first.size() > 2:
		others.append(first.pop_back())
	var children: int = 0
	var grown: int = 0
	for id: String in simulation.state.households[_household()]["member_ids"] if _household() != "" else []:
		var member: Dictionary = simulation.state.people[id]
		if _is_theirs() and SimDate.age_on(member["birth_day"], simulation.clock.day_index) >= 18 and grown < 2:
			grown += 1  # they have the big bed
		elif not member["role"] in ["self", "spouse"]:
			children += 1
	var singles: int = maxi(others.size(), clampi(children, 0 if spare.is_empty() else 1, 5))
	main_room["beds"] = _beds_in(main_room, 0 if not spare.is_empty() else singles, true)
	if not spare.is_empty():
		spare["beds"] = _beds_in(spare, singles, false)
	for index: int in first.size():
		var bed: Rect2 = main_room["beds"][0]
		_put(kept, first[index], main_room, Vector2(bed.position.x + bed.size.x * (0.27 if index == 0 else 0.73), bed.position.y + _h * 0.12), "sleep", 0.0, 0)
		if first.size() == 1:
			kept[first[0]["id"]]["to"].x = bed.position.x + bed.size.x * 0.27
	for index: int in others.size():
		var room: Dictionary = main_room if spare.is_empty() else spare
		var place: int = index + (1 if spare.is_empty() else 0)
		var bed: Rect2 = room["beds"][place]
		_put(kept, others[index], room, Vector2(bed.get_center().x, bed.position.y + _h * 0.12), "sleep", 0.0, place)


func _household() -> String:
	for household_id: String in simulation.state.households:
		if simulation.state.households[household_id]["home_id"] == building_id:
			return household_id
	return ""


## Where the beds stand, heads to the back wall: a big one if asked, and so
## many single ones, narrowed until they fit.
func _beds_in(room: Dictionary, singles: int, with_big: bool) -> Array[Rect2]:
	var ground: Rect2 = room["floor"]
	var beds: Array[Rect2] = []
	var gap: float = _h * 0.14
	var long: float = minf(_h * 0.86, ground.size.y * 0.80)
	var x: float = ground.position.x + gap
	if with_big:
		beds.append(Rect2(x, ground.position.y - _h * 0.06, minf(_h * 0.92, ground.size.x * 0.6), long))
		x = beds[0].end.x + _h * 0.42
	var wide: float = minf(_h * 0.50, (ground.end.x - x) / float(maxi(singles, 1)) - gap)
	for index: int in singles:
		beds.append(Rect2(x, ground.position.y - _h * 0.06, wide, long))
		x += wide + gap
	return beds


func _put(kept: Dictionary, person: Dictionary, room: Dictionary, at: Vector2, pose: String, face: float, bed: int = -1, prop: String = "") -> void:
	var needs: Dictionary = person["needs"]
	var least: int = mini(mini(int(needs["hunger"]), int(needs["rest"])), mini(int(needs["company"]), int(needs["fun"])))
	kept[person["id"]] = {"to": at, "pose": pose, "face": face, "room": room["id"], "bed": bed, "prop": prop,
			"mood": "asleep" if pose == "sleep" else ("low" if least < Records.NEED_MAX / 5 else ("fine" if least < Records.NEED_MAX / 2 else "happy"))}


## Finds everyone awake in a room a place that suits what they are doing: at
## the table, in a chair with a book, on the rug with blocks, or standing.
func _seat(room: Dictionary, everyone: Array, kept: Dictionary) -> void:
	var people: Array = everyone
	if room["kind"] == "shop":
		# Whoever keeps the store is behind the counter.
		var counter: Rect2 = _shop_counter(room)
		var keepers: Array = everyone.filter(func(person: Dictionary) -> bool: return person["workplace_id"] == building_id)
		people = everyone.filter(func(person: Dictionary) -> bool: return person["workplace_id"] != building_id)
		for index: int in keepers.size():
			_put(kept, keepers[index], room, Vector2(lerpf(counter.position.x, counter.end.x, 0.38 + 0.3 * float(index)), counter.position.y + _h * 0.10), "stand", 0.3)
	var seats: Array[Vector2] = _seats(room)
	var rug: Array[Vector2] = _rug_places(room)
	var standing: Array[Dictionary] = []
	var used: int = 0
	var on_rug: int = 0
	for person: Dictionary in people:
		var action: Dictionary = person["action"]
		var kind: String = action["kind"] if not action.is_empty() and bool(action["started"]) else ""
		var age: int = _subjects[person["id"]]["age"]
		var sits: bool = (room["kind"] == "kitchen" and kind == "eat") or (room["kind"] == "living" and kind in ["pastime", "together", "be_home", "be_guest", "talk"])
		if room["kind"] == "living" and age < WorldView.CHILD_AGE and kind in ["pastime", "together", "be_home"] and on_rug < rug.size():
			_put(kept, person, room, rug[on_rug], "sit", 0.0, -1, "blocks" if on_rug == 0 else "")
			on_rug += 1
		elif sits and used < seats.size():
			var prop: String = ""
			if room["kind"] == "kitchen":
				prop = "meal"
			elif kind == "pastime" or str(action.get("what", "")) != "":
				prop = {"pas_read": "book", "pas_crossword": "paper", "pas_letters": "paper", "pas_sums": "paper", "pas_draw": "paper", "pas_stamps": "book",
						"": "book" if used % 2 == 0 else "paper"}.get(str(action.get("what", "")), "")
			_put(kept, person, room, seats[used], "sit", 0.0, -1, prop)
			used += 1
		else:
			standing.append(person)
	var ground: Rect2 = room["floor"]
	for index: int in standing.size():
		var y: float = ground.end.y - _h * 0.22
		if room["kind"] == "kitchen":
			# Clear of the table: by the stove.
			y = ground.position.y + _h * 0.20
		elif room["kind"] == "shop":
			# Two rows, so that a full store is not one long line.
			y = minf(ground.position.y + _h * (1.95 if index % 2 == 0 else 2.3), y)
		elif room["kind"].begins_with("bedroom"):
			y = ground.end.y - _h * 0.20
		var x: float = _free_place(room, kept)
		_put(kept, standing[index], room, Vector2(x, y), "stand", 0.4 if x < ground.get_center().x else -0.4)


## Where along a room someone can stand clear of those already placed there:
## the first good place, or the clearest there is.
func _free_place(room: Dictionary, kept: Dictionary) -> float:
	var ground: Rect2 = room["floor"]
	var best: float = ground.get_center().x
	var best_clear: float = -1.0
	for share: float in [0.62, 0.30, 0.86, 0.46, 0.12, 0.74, 0.0, 1.0]:
		var x: float = lerpf(ground.position.x + _h * 0.35, ground.end.x - _h * 0.35, share)
		var clear: float = INF
		for id: String in kept:
			if kept[id]["room"] == room["id"]:
				clear = minf(clear, absf((kept[id]["to"] as Vector2).x - x))
		if clear > maxf(_h * 0.62, 46.0):
			return x
		if clear > best_clear:
			best = x
			best_clear = clear
	return best


## The seats of a room, the best first.
func _seats(room: Dictionary) -> Array[Vector2]:
	var seats: Array[Vector2] = []
	if room["kind"] == "kitchen":
		var table: Rect2 = _table(room)
		var count: int = clampi(int(table.size.x / (_h * 0.46)), 2, 4)
		for index: int in count:
			seats.append(Vector2(lerpf(table.position.x, table.end.x, (float(index) + 0.5) / float(count)), table.position.y + _h * 0.10))
		seats.append(Vector2(table.position.x - _h * 0.20, table.end.y - _h * 0.02))
		seats.append(Vector2(table.end.x + _h * 0.20, table.end.y - _h * 0.02))
	elif room["kind"] == "living":
		var chair: Rect2 = _armchair(room)
		var sofa: Rect2 = _sofa(room)
		seats.append(Vector2(chair.get_center().x, chair.end.y))
		for index: int in 3:
			seats.append(Vector2(lerpf(sofa.position.x, sofa.end.x, (float([0, 2, 1][index]) + 0.5) / 3.0), sofa.end.y))
	return seats


func _rug_places(room: Dictionary) -> Array[Vector2]:
	var places: Array[Vector2] = []
	if room["kind"] == "living":
		var rug: Rect2 = _rug(room)
		# Far enough apart for their names.
		var step: float = maxf(_h * 0.66, 50.0)
		for place: float in [-0.5, 0.5, -1.5, 1.5]:
			places.append(Vector2(rug.get_center().x + step * place, minf(rug.get_center().y + _h * 0.22, rug.end.y)))
	return places


# --- Where the furniture stands ---------------------------------------------------

func _table(room: Dictionary) -> Rect2:
	var ground: Rect2 = room["floor"]
	var wide: float = minf(_h * 1.75, ground.size.x - _h * 0.95)
	var top: float = ground.end.y - _h * 0.52
	return Rect2(ground.get_center().x - wide / 2.0, maxf(top, ground.position.y + _h * 0.28), wide, _h * 0.40)


func _sofa(room: Dictionary) -> Rect2:
	var ground: Rect2 = room["floor"]
	var wide: float = clampf(ground.size.x * 0.40, _h * 1.05, _h * 1.55)
	return Rect2(ground.position.x + ground.size.x * 0.30, ground.position.y - _h * 0.30, wide, _h * 0.42)


func _armchair(room: Dictionary) -> Rect2:
	var ground: Rect2 = room["floor"]
	var y: float = minf(ground.position.y + _h * 0.24, ground.end.y - _h * 0.62)
	return Rect2(ground.position.x + _h * 0.20, y, _h * 0.60, _h * 0.50)


func _rug(room: Dictionary) -> Rect2:
	var ground: Rect2 = room["floor"]
	var wide: float = minf(ground.size.x * 0.66, _h * 3.2)
	var deep: float = minf((ground.size.y - _h * 0.40) * 0.58, _h * 1.35)
	var middle: float = lerpf(ground.position.y + _h * 0.30, ground.end.y, 0.56)
	return Rect2(ground.position.x + ground.size.x * 0.54 - wide / 2.0, minf(middle - deep / 2.0, ground.end.y - deep - _h * 0.08), wide, deep)


# --- Drawing -----------------------------------------------------------------

func _paint(canvas: CanvasItem, layer: int) -> void:
	if simulation == null or _rooms.is_empty():
		return
	_c = canvas
	match layer:
		LAYER_ROOMS:
			_paint_rooms()
		LAYER_PEOPLE:
			_paint_people()
		LAYER_FRONT:
			_paint_front()
		LAYER_MARKS:
			_paint_marks()


func _pick(colors: Array[Color], key: String) -> Color:
	return colors[_which(key, colors.size())]


## Which of so many this house has. Houses go through them in turn, so that no
## two side by side have the same; the player's own keeps what it always had.
func _which(key: String, count: int) -> int:
	if not _is_theirs():
		return absi((building_id + key).hash()) % count
	var index: int = simulation.area.sorted_building_ids().find(building_id)
	@warning_ignore("integer_division")
	return (index + index / count + absi(key.hash())) % count


## Whether this is a home other than the player's, with its own things in it.
func _is_theirs() -> bool:
	return building_id != _home() and not simulation.area.is_institution(building_id)


## A color of the player's own home, or the one this other house has instead.
func _own(mine: Color, theirs: Array[Color], key: String) -> Color:
	return _pick(theirs, key) if _is_theirs() else mine


func _text(at: Vector2, text: String, font_size: int, color: Color) -> void:
	_c.draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _width(text: String, font_size: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _piece(rect: Rect2, fill: Color, round_by: float = 0.0) -> void:
	var line: float = maxf(1.0, _h * 0.018)
	if round_by <= 0.0:
		_c.draw_rect(rect, fill)
		_c.draw_rect(rect, fill.darkened(0.42), false, line)
		return
	var box: StyleBoxFlat = _box(fill, fill.darkened(0.42), maxi(1, roundi(line)), roundi(round_by))
	_c.draw_style_box(box, rect)


func _soft_shadow(at: Vector2, half_width: float) -> void:
	_c.draw_colored_polygon(FigureArt._oval(at, Vector2(half_width, _h * 0.07), 20), Color(0.15, 0.08, 0.04, 0.20))


func _paint_rooms() -> void:
	_c.draw_style_box(_card_box, Rect2(Vector2.ZERO, size))
	var title: String = str(simulation.area.buildings[building_id]["label"])
	if building_id == _home():
		title = "Your home" if size.x < 480.0 else "Your home, %s" % title
	elif simulation.area.is_institution(building_id):
		title = "The %s" % simulation.area.institutions[building_id]["kind"] if size.x < 480.0 else "The %s, %s" % [simulation.area.institutions[building_id]["kind"], title]
	elif _household() != "":
		var whose: String = "The %s" % simulation.state.households[_household()]["name"]
		title = whose if size.x < 480.0 else "%s, %s" % [whose, title]
	_text(Vector2(MARGIN + 2.0, 21.0), title, 16, TEAL_DARK)
	var note: String = "Inside is invented"
	_text(Vector2(size.x - MARGIN - _width(note, 12) - 2.0, 20.0), note, 12, Color("#7A6555"))
	_c.draw_rect(_house.grow(2.0), TIMBER)
	for room: Dictionary in _rooms:
		_paint_shell(room)
		match str(room["kind"]):
			"living":
				_paint_living(room)
			"kitchen":
				_paint_kitchen(room)
			"bedroom", "bedroom_spare":
				_paint_bedroom(room)
			"bath":
				_paint_bath(room)
			"shop":
				_paint_shop(room)
			"stockroom":
				_paint_stockroom(room)
			"back_room":
				_paint_back_room(room)
	_paint_doorways()
	_paint_front_door()


func _home() -> String:
	var household_id: String = simulation.state.player_household_id()
	return simulation.state.households[household_id]["home_id"] if household_id != "" else ""


## A room's back wall and floor.
func _paint_shell(room: Dictionary) -> void:
	var rect: Rect2 = room["rect"]
	var ground: Rect2 = room["floor"]
	var kind: String = room["kind"]
	var paper: Color = WALLS.get(kind, Color("#E2D3B2"))
	if _is_theirs():
		paper = PAPERS[_which("paper", PAPERS.size())].get(kind, paper)
	var wall: Rect2 = Rect2(rect.position, Vector2(rect.size.x, ground.position.y - rect.position.y))
	_c.draw_rect(wall, paper)
	# Wallpaper: stripes, or sprigs in a bedroom.
	var step: float = _h * 0.22
	var x: float = wall.position.x + step * 0.5
	var column: int = 0
	while x < wall.end.x - 1.0:
		if kind.begins_with("bedroom"):
			var y: float = wall.position.y + step * (0.4 if column % 2 == 0 else 0.9)
			while y < wall.end.y - _h * 0.12:
				_c.draw_circle(Vector2(x, y), _h * 0.018, paper.darkened(0.20))
				_c.draw_circle(Vector2(x + _h * 0.025, y - _h * 0.02), _h * 0.014, paper.lightened(0.35))
				y += step
		elif kind != "stockroom":
			_c.draw_rect(Rect2(x, wall.position.y, step * 0.4, wall.size.y), paper.lightened(0.14))
		x += step
		column += 1
	_c.draw_rect(Rect2(wall.position, Vector2(wall.size.x, _h * 0.05)), ENAMEL)
	var skirting: float = _h * 0.09
	_c.draw_rect(Rect2(wall.position.x, wall.end.y - skirting, wall.size.x, skirting), ENAMEL)
	_c.draw_line(Vector2(wall.position.x, wall.end.y - skirting), Vector2(wall.end.x, wall.end.y - skirting), Color(INK, 0.25), 1.0)
	if kind in ["kitchen", "bath"]:
		# Checked linoleum.
		_c.draw_rect(ground, Color("#F1EAD6"))
		var tile: float = _h * 0.24
		var row: int = 0
		var y: float = ground.position.y
		while y < ground.end.y:
			var tx: float = ground.position.x + float(row % 2) * tile
			while tx < ground.end.x:
				_c.draw_rect(Rect2(tx, y, tile, tile * 0.7).intersection(ground), _own(Color("#D99A86"), TILES, "tile") if kind == "kitchen" else Color("#A9C9CF"))
				tx += tile * 2.0
			y += tile * 0.7
			row += 1
	else:
		var boards: Color = _own(Color("#C99A64"), [Color("#C99A64"), Color("#B5824F"), Color("#D3AA78"), Color("#A9764A")], "boards") if not kind in ["stockroom", "back_room"] else Color("#A98A63")
		_c.draw_rect(ground, boards)
		var plank: float = _h * 0.16
		var y: float = ground.position.y + plank
		var row: int = 0
		while y < ground.end.y:
			_c.draw_line(Vector2(ground.position.x, y), Vector2(ground.end.x, y), boards.darkened(0.16), 1.0)
			var joint: float = ground.position.x + fmod(float(row) * _h * 0.83, _h * 1.5) + _h * 0.2
			while joint < ground.end.x:
				_c.draw_line(Vector2(joint, y - plank), Vector2(joint, y), boards.darkened(0.16), 1.0)
				joint += _h * 1.5
			y += plank
			row += 1
	# The wall's shadow on the floor.
	_c.draw_rect(Rect2(ground.position, Vector2(ground.size.x, _h * 0.07)), Color(0.2, 0.1, 0.05, 0.16))


## A window in the back wall, with the sky as it is now and curtains.
func _paint_window(room: Dictionary, x: float, curtain: Color, furthest: float = INF) -> void:
	var rect: Rect2 = room["rect"]
	# Not behind the room's tag, if there is a place to the right of it.
	var clear: float = _tag_rect(room).end.x + _h * 0.36
	if clear > x and clear < furthest:
		x = clear
	var wall: float = (room["floor"] as Rect2).position.y - rect.position.y
	var pane: Rect2 = Rect2(x - _h * 0.22, rect.position.y + wall * 0.17, _h * 0.44, wall * 0.50)
	_c.draw_rect(pane.grow(_h * 0.04), ENAMEL)
	_c.draw_rect(pane.grow(_h * 0.04), Color(INK, 0.35), false, 1.0)
	_c.draw_rect(pane, Color("#A9D3E8").lerp(Color("#A3ADB8"), _grey).lerp(Color("#1B2447"), _night))
	if _night < 0.5:
		_c.draw_rect(Rect2(pane.position + Vector2(0, pane.size.y * 0.7), Vector2(pane.size.x, pane.size.y * 0.3)), (Color("#EDF1F6") if _white else Color("#8DB46E")).lerp(Color("#1C2B33"), _night))
	elif _grey < 0.5:
		_c.draw_circle(pane.position + pane.size * Vector2(0.72, 0.28), _h * 0.035, Color("#F6EFC9"))
	# Rain on the glass, or snow going by.
	for mark: int in (16 if int(_falling[0]) + int(_falling[1]) > 0 else 0):
		var on_pane: Vector2 = pane.position + pane.size * Vector2(0.06 + 0.88 * float(mark * 37 % 17) / 16.0, 0.06 + 0.76 * float(mark * 23 % 19) / 18.0)
		if int(_falling[0]) > 0:
			_c.draw_line(on_pane, on_pane + Vector2(-_h * 0.008, _h * 0.05), Color(0.95, 0.98, 1.0, 0.65), maxf(1.0, _h * 0.009), true)
		else:
			_c.draw_circle(on_pane, maxf(0.9, _h * 0.009), Color(1, 1, 1, 0.9))
	_c.draw_line(Vector2(x, pane.position.y), Vector2(x, pane.end.y), ENAMEL, maxf(1.5, _h * 0.03))
	_c.draw_line(Vector2(pane.position.x, pane.get_center().y), Vector2(pane.end.x, pane.get_center().y), ENAMEL, maxf(1.5, _h * 0.03))
	for side: float in [-1.0, 1.0]:
		var edge: float = x + side * _h * 0.30
		_c.draw_colored_polygon(PackedVector2Array([Vector2(edge, pane.position.y - _h * 0.05), Vector2(x + side * _h * 0.10, pane.position.y - _h * 0.05),
				Vector2(x + side * _h * 0.20, pane.end.y * 0.6 + pane.position.y * 0.4), Vector2(x + side * _h * 0.17, pane.end.y + _h * 0.05), Vector2(edge, pane.end.y + _h * 0.05)]), curtain)
	_c.draw_line(Vector2(x - _h * 0.34, pane.position.y - _h * 0.05), Vector2(x + _h * 0.34, pane.position.y - _h * 0.05), WOOD_DARK, maxf(1.5, _h * 0.03))


func _paint_picture(at: Vector2, half: Vector2, inside: Color) -> void:
	_piece(Rect2(at - half, half * 2.0), WOOD_LIGHT)
	_c.draw_rect(Rect2(at - half * 0.78, half * 1.56), inside)
	_c.draw_colored_polygon(PackedVector2Array([at + half * Vector2(-0.78, 0.78), at + half * Vector2(-0.2, -0.1), at + half * Vector2(0.15, 0.35), at + half * Vector2(0.4, 0.05), at + half * Vector2(0.78, 0.78)]), inside.darkened(0.35))


func _wall_at(room: Dictionary, share: float) -> float:
	var rect: Rect2 = room["rect"]
	return lerpf(rect.position.y, (room["floor"] as Rect2).position.y, share)


func _paint_living(room: Dictionary) -> void:
	var ground: Rect2 = room["floor"]
	var sofa: Rect2 = _sofa(room)
	var chair: Rect2 = _armchair(room)
	var rug: Rect2 = _rug(room)
	var weave: Color = Color("#3F6C8A") if _has("rug") else _pick(RUGS, "rug")
	var curtain: Color = _own(Color("#B5533F"), CURTAINS, "curtain")
	_paint_picture(Vector2(sofa.get_center().x, _wall_at(room, 0.32)), Vector2(_h * 0.24, _h * 0.15), Color("#BFD8D2"))
	_paint_window(room, ground.position.x + ground.size.x * 0.14 + _h * 0.1, curtain, sofa.get_center().x - _h * 0.60)
	# A rug with a border and fringe.
	for index: int in int(rug.size.y / (_h * 0.07)):
		var y: float = rug.position.y + (float(index) + 0.5) * _h * 0.07
		_c.draw_line(Vector2(rug.position.x - _h * 0.05, y), Vector2(rug.end.x + _h * 0.05, y), PAPER.darkened(0.1), 1.5)
	_c.draw_rect(rug, weave)
	_c.draw_rect(rug.grow(-_h * 0.06), PAPER.darkened(0.05), false, maxf(1.5, _h * 0.03))
	_c.draw_rect(rug.grow(-_h * 0.13), weave.lightened(0.18))
	_c.draw_colored_polygon(FigureArt._oval(rug.get_center(), rug.size * 0.20, 4), PAPER.darkened(0.05))
	# The radio on its cabinet, between the sofa and the door.
	var radio_x: float = (sofa.end.x + _door.position.x) / 2.0
	if _door.position.x - sofa.end.x > _h * 0.62:
		var cabinet: Rect2 = Rect2(radio_x - _h * 0.21, ground.position.y - _h * 0.46, _h * 0.42, _h * 0.54)
		_soft_shadow(Vector2(radio_x, cabinet.end.y), _h * 0.25)
		_piece(cabinet, WOOD, _h * 0.10)
		_c.draw_rect(Rect2(cabinet.position + Vector2(_h * 0.07, _h * 0.22), Vector2(_h * 0.28, _h * 0.20)), Color("#D8B878"))
		for bar: int in 4:
			_c.draw_line(cabinet.position + Vector2(_h * (0.10 + 0.07 * float(bar)), _h * 0.22), cabinet.position + Vector2(_h * (0.10 + 0.07 * float(bar)), _h * 0.42), WOOD_DARK, 1.0)
		_c.draw_circle(cabinet.position + Vector2(_h * 0.21, _h * 0.12), _h * 0.06, LAMP)
		if _has("television"):
			_paint_television(Vector2(radio_x, cabinet.end.y))
	if _has("phonograph"):
		_paint_phonograph(Vector2(sofa.position.x - _h * 0.34, ground.position.y + _h * 0.08))
	if _is_theirs():
		_paint_piece(PIECES[_which("piece", PIECES.size())], Vector2(sofa.position.x - _h * 0.34, ground.position.y + _h * 0.10))
		if ground.size.y > _h * 1.5:
			_paint_floor_piece(FLOOR_PIECES[_which("floor", FLOOR_PIECES.size())], Vector2(ground.end.x - _h * 0.46, ground.end.y - _h * 0.10))
			_paint_floor_piece(FLOOR_PIECES[(_which("floor", FLOOR_PIECES.size()) + 3) % FLOOR_PIECES.size()], Vector2(ground.position.x + _h * 0.40, ground.end.y - _h * 0.10))
	elif ground.size.y > _h * 2.2:
		_paint_plant(Vector2(ground.end.x - _h * 0.46, ground.end.y - _h * 0.12))
		_paint_plant(Vector2(ground.position.x + _h * 0.46, ground.end.y - _h * 0.12))
	# The sofa.
	var cloth: Color = Color("#A8433A") if _has("sofa") else _own(Color("#4F8A86"), SOFAS, "sofa")
	_soft_shadow(Vector2(sofa.get_center().x, sofa.end.y + _h * 0.06), sofa.size.x * 0.56)
	_piece(Rect2(sofa.position - Vector2(0, _h * 0.10), Vector2(sofa.size.x, _h * 0.40)), cloth.darkened(0.12), _h * 0.10)
	_piece(Rect2(sofa.position.x, sofa.position.y + _h * 0.20, sofa.size.x, _h * 0.26), cloth, _h * 0.05)
	for seam: float in [1.0, 2.0]:
		var x: float = sofa.position.x + sofa.size.x * seam / 3.0
		_c.draw_line(Vector2(x, sofa.position.y - _h * 0.06), Vector2(x, sofa.position.y + _h * 0.34), cloth.darkened(0.3), 1.0)
	for side: float in [0.0, 1.0]:
		_piece(Rect2(sofa.position.x - _h * 0.09 + side * sofa.size.x, sofa.position.y + _h * 0.06, _h * 0.18, _h * 0.42), cloth.darkened(0.06), _h * 0.07)
	# The armchair by the window, a standing lamp beside it.
	var seat: Color = _own(Color("#C98A3E"), CHAIRS, "chair")
	_soft_shadow(Vector2(chair.get_center().x, chair.end.y + _h * 0.06), _h * 0.42)
	_piece(Rect2(chair.position.x, chair.position.y - _h * 0.24, chair.size.x, _h * 0.58), seat.darkened(0.12), _h * 0.14)
	_piece(Rect2(chair.position.x + _h * 0.05, chair.position.y + _h * 0.22, chair.size.x - _h * 0.10, _h * 0.30), seat, _h * 0.05)
	for side: float in [0.0, 1.0]:
		_piece(Rect2(chair.position.x - _h * 0.06 + side * (chair.size.x - _h * 0.06), chair.position.y + _h * 0.10, _h * 0.18, _h * 0.44), seat.darkened(0.05), _h * 0.07)
	_paint_floor_lamp(_lamp_place(room))


## The thing beside the sofa in somebody else's living room.
func _paint_piece(piece: String, feet: Vector2) -> void:
	_soft_shadow(feet, _h * 0.22)
	match piece:
		"clock":
			_piece(Rect2(feet.x - _h * 0.13, feet.y - _h * 1.02, _h * 0.26, _h * 1.02), WOOD, _h * 0.05)
			_piece(Rect2(feet.x - _h * 0.07, feet.y - _h * 0.68, _h * 0.14, _h * 0.44), WOOD_DARK)
			_c.draw_circle(feet - Vector2(0, _h * 0.86), _h * 0.09, ENAMEL, true, -1.0, true)
			_c.draw_line(feet - Vector2(0, _h * 0.86), feet - Vector2(0, _h * 0.93), INK, 1.5)
			_c.draw_line(feet - Vector2(0, _h * 0.86), feet - Vector2(-_h * 0.045, _h * 0.84), INK, 1.5)
			_c.draw_circle(feet - Vector2(0, _h * 0.32), _h * 0.045, MUSTARD, true, -1.0, true)
		"books":
			var case: Rect2 = Rect2(feet.x - _h * 0.22, feet.y - _h * 0.84, _h * 0.44, _h * 0.84)
			_piece(case, WOOD)
			for shelf: int in 3:
				var y: float = case.position.y + _h * (0.26 + 0.27 * float(shelf))
				for book: int in 6:
					var tall: float = _h * (0.15 + 0.02 * float((book * 5 + shelf) % 4))
					_c.draw_rect(Rect2(case.position.x + _h * (0.04 + 0.06 * float(book)), y - tall, _h * 0.05, tall), QUILTS[(book * 7 + shelf * 5) % QUILTS.size()])
				_c.draw_line(Vector2(case.position.x, y), Vector2(case.end.x, y), WOOD_DARK, 1.5)
		"birdcage":
			_c.draw_line(feet, feet - Vector2(0, _h * 0.52), WOOD_DARK, maxf(2.0, _h * 0.035))
			var cage: Vector2 = feet - Vector2(0, _h * 0.70)
			_c.draw_circle(cage, _h * 0.19, Color(1, 1, 1, 0.35), true, -1.0, true)
			for bar: int in 5:
				var across: float = _h * 0.19 * (float(bar) / 2.0 - 1.0) * 0.85
				var rise: float = sqrt(maxf(0.0, _h * _h * 0.0361 - across * across))
				_c.draw_line(cage + Vector2(across, -rise), cage + Vector2(across, rise), STEEL.darkened(0.2), 1.0, true)
			_c.draw_arc(cage, _h * 0.19, 0.0, TAU, 28, STEEL.darkened(0.3), 1.5, true)
			_c.draw_circle(cage + Vector2(-_h * 0.02, _h * 0.03), _h * 0.05, MUSTARD, true, -1.0, true)
			_c.draw_circle(cage + Vector2(_h * 0.03, -_h * 0.02), _h * 0.03, MUSTARD.lightened(0.2), true, -1.0, true)
		"sewing":
			_piece(Rect2(feet.x - _h * 0.24, feet.y - _h * 0.42, _h * 0.48, _h * 0.07), WOOD_LIGHT)
			for side: float in [-0.18, 0.18]:
				_c.draw_line(feet + Vector2(_h * side, -_h * 0.36), feet + Vector2(_h * side, 0), INK, maxf(1.5, _h * 0.03))
			_piece(Rect2(feet.x - _h * 0.14, feet.y - _h * 0.62, _h * 0.26, _h * 0.09), INK.lightened(0.1), _h * 0.03)
			_piece(Rect2(feet.x + _h * 0.05, feet.y - _h * 0.56, _h * 0.07, _h * 0.14), INK.lightened(0.1))
			_c.draw_circle(feet + Vector2(_h * 0.16, -_h * 0.57), _h * 0.05, STEEL, true, -1.0, true)
			_c.draw_rect(Rect2(feet.x - _h * 0.22, feet.y - _h * 0.44, _h * 0.16, _h * 0.10), CHERRY.lightened(0.2))
		"fish":
			_piece(Rect2(feet.x - _h * 0.17, feet.y - _h * 0.44, _h * 0.34, _h * 0.44), WOOD)
			var bowl: Vector2 = feet - Vector2(0, _h * 0.58)
			_c.draw_circle(bowl, _h * 0.15, Color("#A8D3E0"), true, -1.0, true)
			_c.draw_arc(bowl, _h * 0.15, 0.0, TAU, 28, Color("#5F8E9E"), 1.5, true)
			_c.draw_colored_polygon(FigureArt._oval(bowl + Vector2(-_h * 0.02, _h * 0.02), Vector2(_h * 0.05, _h * 0.028), 14), Color("#E2752E"))
			_c.draw_colored_polygon(PackedVector2Array([bowl + Vector2(_h * 0.02, _h * 0.02), bowl + Vector2(_h * 0.07, -_h * 0.01), bowl + Vector2(_h * 0.07, _h * 0.05)]), Color("#E2752E"))
		"form":
			# A dressmaker's form, with something begun on it.
			_c.draw_line(feet, feet - Vector2(0, _h * 0.40), WOOD_DARK, maxf(2.0, _h * 0.035))
			var body: PackedVector2Array = PackedVector2Array([feet + Vector2(-_h * 0.13, -_h * 0.90), feet + Vector2(_h * 0.13, -_h * 0.90), feet + Vector2(_h * 0.08, -_h * 0.66),
					feet + Vector2(_h * 0.17, -_h * 0.36), feet + Vector2(-_h * 0.17, -_h * 0.36), feet + Vector2(-_h * 0.08, -_h * 0.66)])
			_c.draw_colored_polygon(body, _pick(QUILTS, "form"))
			body.append(body[0])
			_c.draw_polyline(body, INK, 1.2, true)
			_c.draw_line(feet + Vector2(0, -_h * 0.90), feet + Vector2(0, -_h * 0.98), WOOD, maxf(2.0, _h * 0.05))


## And what lies about on the floor in front.
func _paint_floor_piece(piece: String, feet: Vector2) -> void:
	match piece:
		"plant":
			_paint_plant(feet)
		"cat":
			_soft_shadow(feet, _h * 0.18)
			var fur: Color = _pick([Color("#8A8580"), Color("#C98B4B"), Color("#3E3A3C"), Color("#E7DCC8")], "cat")
			_c.draw_colored_polygon(FigureArt._oval(feet - Vector2(0, _h * 0.06), Vector2(_h * 0.17, _h * 0.09), 22), fur)
			_c.draw_arc(feet - Vector2(0, _h * 0.04), _h * 0.15, 0.2, 2.2, 14, fur.darkened(0.18), maxf(2.0, _h * 0.04), true)
			var head: Vector2 = feet + Vector2(-_h * 0.12, -_h * 0.12)
			_c.draw_circle(head, _h * 0.065, fur.lightened(0.06), true, -1.0, true)
			for ear: float in [-1.0, 1.0]:
				_c.draw_colored_polygon(PackedVector2Array([head + Vector2(ear * _h * 0.06, -_h * 0.02), head + Vector2(ear * _h * 0.055, -_h * 0.10), head + Vector2(ear * _h * 0.01, -_h * 0.055)]), fur)
		"dog":
			_soft_shadow(feet, _h * 0.24)
			var coat: Color = _pick([Color("#9A6B42"), Color("#D9C39A"), Color("#5A4638")], "dog")
			_c.draw_colored_polygon(FigureArt._oval(feet - Vector2(0, _h * 0.08), Vector2(_h * 0.23, _h * 0.11), 22), coat)
			_c.draw_circle(feet + Vector2(_h * 0.20, -_h * 0.12), _h * 0.09, coat.lightened(0.08), true, -1.0, true)
			_c.draw_colored_polygon(FigureArt._oval(feet + Vector2(_h * 0.16, -_h * 0.11), Vector2(_h * 0.035, _h * 0.08), 14), coat.darkened(0.3))
			_c.draw_circle(feet + Vector2(_h * 0.285, -_h * 0.10), _h * 0.022, INK, true, -1.0, true)
		"papers":
			for sheet: int in 6:
				_piece(Rect2(feet.x - _h * (0.16 + 0.01 * float(sheet % 3)), feet.y - _h * (0.05 + 0.04 * float(sheet)), _h * 0.32, _h * 0.05), Color("#EFEBDD").darkened(0.05 * float(sheet % 2)))
		"blocks":
			for block: int in 6:
				var at: Vector2 = feet + Vector2(_h * (-0.16 + 0.12 * float(block % 3)), -_h * (0.11 * floorf(float(block) / 3.0)))
				_piece(Rect2(at - Vector2(0, _h * 0.11), Vector2(_h * 0.11, _h * 0.11)), QUILTS[block])
		"basket":
			_soft_shadow(feet, _h * 0.20)
			_piece(Rect2(feet.x - _h * 0.17, feet.y - _h * 0.20, _h * 0.34, _h * 0.20), WOOD_LIGHT, _h * 0.05)
			for ball: int in 3:
				_c.draw_circle(feet + Vector2(_h * (-0.10 + 0.10 * float(ball)), -_h * 0.22), _h * 0.065, QUILTS[(ball * 2 + 1) % QUILTS.size()], true, -1.0, true)
		"boots":
			for pair: int in 3:
				var at: Vector2 = feet + Vector2(_h * (-0.18 + 0.16 * float(pair)), 0)
				for side: float in [0.0, 0.065]:
					_piece(Rect2(at + Vector2(_h * side, -_h * 0.15), Vector2(_h * 0.05, _h * 0.15)), [WOOD_DARK, INK, Color("#7A3B2C")][pair])
					_piece(Rect2(at + Vector2(_h * side, -_h * 0.05), Vector2(_h * 0.085, _h * 0.05)), [WOOD_DARK, INK, Color("#7A3B2C")][pair])


## Whether the household has bought something (household_things.gd), at home.
func _has(thing: String) -> bool:
	return simulation.state.things.get("owned", {}).has("thing_" + thing) and building_id == simulation.state.households[simulation.state.player_household_id()]["home_id"]


## A small screen in a large wooden cabinet, in front of where the radio was.
func _paint_television(feet: Vector2) -> void:
	var cabinet: Rect2 = Rect2(feet.x - _h * 0.27, feet.y - _h * 0.66, _h * 0.54, _h * 0.66)
	_piece(cabinet, WOOD.darkened(0.1), _h * 0.05)
	var glass: Rect2 = Rect2(cabinet.position + Vector2(_h * 0.07, _h * 0.07), Vector2(_h * 0.40, _h * 0.30))
	_piece(glass, Color("#A9C4C2") if _night > 0.3 else Color("#55676A"), _h * 0.09)
	_c.draw_line(glass.position + Vector2(_h * 0.06, _h * 0.09), glass.position + Vector2(_h * 0.15, _h * 0.05), Color(1, 1, 1, 0.5), maxf(1.5, _h * 0.02))
	for bar: int in 5:
		var y: float = cabinet.position.y + _h * (0.43 + 0.04 * float(bar))
		_c.draw_line(Vector2(cabinet.position.x + _h * 0.09, y), Vector2(cabinet.end.x - _h * 0.18, y), WOOD_DARK, 1.0)
	for knob: int in 2:
		_c.draw_circle(Vector2(cabinet.end.x - _h * 0.10, cabinet.position.y + _h * (0.46 + 0.10 * float(knob))), _h * 0.028, LAMP)


func _paint_phonograph(feet: Vector2) -> void:
	_soft_shadow(feet, _h * 0.20)
	for side: float in [-1.0, 1.0]:
		_c.draw_line(feet + Vector2(side * _h * 0.13, -_h * 0.32), feet + Vector2(side * _h * 0.15, 0), WOOD_DARK, maxf(1.5, _h * 0.03))
	_piece(Rect2(feet + Vector2(-_h * 0.18, -_h * 0.46), Vector2(_h * 0.36, _h * 0.15)), WOOD_LIGHT, _h * 0.03)
	_c.draw_colored_polygon(FigureArt._oval(feet + Vector2(0, -_h * 0.47), Vector2(_h * 0.13, _h * 0.035), 20), INK)
	_c.draw_colored_polygon(FigureArt._oval(feet + Vector2(0, -_h * 0.47), Vector2(_h * 0.04, _h * 0.011), 12), CHERRY)
	_c.draw_line(feet + Vector2(_h * 0.15, -_h * 0.55), feet + Vector2(_h * 0.06, -_h * 0.48), STEEL, maxf(1.5, _h * 0.02))


func _paint_washer(feet: Vector2) -> void:
	var tub: Rect2 = Rect2(feet.x - _h * 0.20, feet.y - _h * 0.56, _h * 0.40, _h * 0.52)
	_soft_shadow(feet, _h * 0.26)
	_piece(tub, ENAMEL, _h * 0.10)
	_c.draw_arc(tub.get_center() + Vector2(0, _h * 0.04), _h * 0.12, 0.0, TAU, 24, STEEL, maxf(1.5, _h * 0.03), true)
	# The wringer over it.
	_c.draw_line(Vector2(tub.end.x - _h * 0.08, tub.position.y), Vector2(tub.end.x - _h * 0.08, tub.position.y - _h * 0.22), STEEL, maxf(2.0, _h * 0.03))
	for roller: int in 2:
		_piece(Rect2(tub.position.x + _h * 0.02, tub.position.y - _h * (0.22 - 0.07 * float(roller)), _h * 0.30, _h * 0.06), PAPER.darkened(0.08 * float(roller)), _h * 0.02)


func _paint_plant(at: Vector2) -> void:
	_soft_shadow(at, _h * 0.18)
	for leaf: int in 7:
		var way: Vector2 = Vector2.from_angle(-PI * (0.12 + 0.127 * float(leaf)))
		var tip: Vector2 = at + Vector2(0, -_h * 0.22) + way * _h * 0.38
		var side: Vector2 = way.orthogonal() * _h * 0.07
		_c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -_h * 0.20), at.lerp(tip, 0.62) + side - Vector2(0, _h * 0.05), tip, at.lerp(tip, 0.62) - side - Vector2(0, _h * 0.05)]),
				Color("#4F8A4B").lightened(0.14 * float(leaf % 2)))
	_c.draw_colored_polygon(PackedVector2Array([at + Vector2(-_h * 0.13, -_h * 0.24), at + Vector2(_h * 0.13, -_h * 0.24), at + Vector2(_h * 0.09, 0), at + Vector2(-_h * 0.09, 0)]), Color("#B8613F"))
	_c.draw_rect(Rect2(at + Vector2(-_h * 0.15, -_h * 0.28), Vector2(_h * 0.30, _h * 0.07)), Color("#C97350"))


## Where the light of a room comes from in the evening.
func _lamp_place(room: Dictionary) -> Vector2:
	var ground: Rect2 = room["floor"]
	match str(room["kind"]):
		"living":
			var chair: Rect2 = _armchair(room)
			return Vector2(chair.end.x + _h * 0.16, chair.position.y - _h * 0.42)
		"kitchen":
			var table: Rect2 = _table(room)
			return Vector2(table.get_center().x, minf(table.position.y - _h * 1.0, ground.position.y - _h * 0.2))
		"bedroom":
			if not (room["beds"] as Array).is_empty():
				var bed: Rect2 = room["beds"][0]
				return Vector2(bed.end.x + _h * 0.20, ground.position.y - _h * 0.36)
	return Vector2(ground.get_center().x, (room["rect"] as Rect2).position.y + _h * 0.2)


func _paint_floor_lamp(at: Vector2) -> void:
	_c.draw_line(at, at + Vector2(0, _h * 0.92), WOOD_DARK, maxf(2.0, _h * 0.04))
	_c.draw_colored_polygon(FigureArt._oval(at + Vector2(0, _h * 0.92), Vector2(_h * 0.12, _h * 0.045), 16), WOOD_DARK)
	_paint_shade(at, _h * 0.17)


func _paint_shade(at: Vector2, wide: float) -> void:
	var shade: PackedVector2Array = PackedVector2Array([at + Vector2(-wide * 0.55, -wide * 0.9), at + Vector2(wide * 0.55, -wide * 0.9), at + Vector2(wide, wide * 0.4), at + Vector2(-wide, wide * 0.4)])
	_c.draw_colored_polygon(shade, Color("#F2DDA8"))
	shade.append(shade[0])
	_c.draw_polyline(shade, WOOD, 1.2, true)


func _paint_kitchen(room: Dictionary) -> void:
	var ground: Rect2 = room["floor"]
	var base: float = ground.position.y + _h * 0.10
	var x: float = ground.end.x - _h * 0.10
	# Along the back wall from the right: the refrigerator, the stove, and a
	# counter with a sink under the window.
	var cold: Rect2 = Rect2(x - _h * 0.42, base - _h * 0.92, _h * 0.42, _h * 0.92)
	_soft_shadow(Vector2(cold.get_center().x, base), _h * 0.25)
	_piece(cold, ENAMEL, _h * 0.08)
	_c.draw_line(Vector2(cold.position.x, cold.position.y + _h * 0.28), Vector2(cold.end.x, cold.position.y + _h * 0.28), STEEL, 1.5)
	_c.draw_line(cold.position + Vector2(_h * 0.07, _h * 0.36), cold.position + Vector2(_h * 0.07, _h * 0.54), STEEL, maxf(2.0, _h * 0.04))
	x = cold.position.x - _h * 0.05
	var stove: Rect2 = Rect2(x - _h * 0.46, base - _h * 0.50, _h * 0.46, _h * 0.50)
	_soft_shadow(Vector2(stove.get_center().x, base), _h * 0.27)
	_piece(Rect2(stove.position - Vector2(0, _h * 0.16), Vector2(stove.size.x, _h * 0.18)), ENAMEL.darkened(0.06))
	_piece(stove, ENAMEL)
	_piece(Rect2(stove.position + Vector2(_h * 0.07, _h * 0.17), Vector2(_h * 0.32, _h * 0.24)), Color("#4A4A4E"))
	for knob: int in 4:
		_c.draw_circle(stove.position + Vector2(_h * (0.09 + 0.093 * float(knob)), _h * 0.08), _h * 0.024, INK)
	# A pan on it.
	_piece(Rect2(stove.position + Vector2(_h * 0.05, -_h * 0.11), Vector2(_h * 0.18, _h * 0.10)), CHERRY)
	_c.draw_line(stove.position + Vector2(-_h * 0.04, -_h * 0.08), stove.position + Vector2(_h * 0.05, -_h * 0.08), INK, 2.0)
	x = stove.position.x - _h * 0.04
	var left: float = ground.position.x + _h * 0.10
	if x - left > _h * 0.40:
		var counter: Rect2 = Rect2(left, base - _h * 0.48, x - left, _h * 0.48)
		_soft_shadow(Vector2(counter.get_center().x, base), counter.size.x * 0.52)
		_piece(counter, _own(Color("#DCE6CF"), CUPBOARDS, "cupboard"))
		_piece(Rect2(counter.position - Vector2(_h * 0.02, _h * 0.05), Vector2(counter.size.x + _h * 0.04, _h * 0.08)), WOOD_LIGHT)
		var doors: int = maxi(1, int(counter.size.x / (_h * 0.38)))
		for door: int in doors:
			var wide: float = counter.size.x / float(doors)
			_c.draw_rect(Rect2(counter.position + Vector2(wide * float(door) + _h * 0.04, _h * 0.09), Vector2(wide - _h * 0.08, _h * 0.32)), _own(Color("#DCE6CF"), CUPBOARDS, "cupboard").darkened(0.14), false, 1.5)
			_c.draw_circle(counter.position + Vector2(wide * float(door) + _h * 0.09, _h * 0.24), _h * 0.02, STEEL.darkened(0.3))
		_paint_window(room, counter.get_center().x, Color("#E7D9A6") if _night < 0.5 else Color("#C9BB88"), counter.end.x - _h * 0.30)
		_c.draw_line(Vector2(counter.get_center().x, counter.position.y - _h * 0.05), Vector2(counter.get_center().x, counter.position.y - _h * 0.19), STEEL, maxf(1.5, _h * 0.03))
		_c.draw_line(Vector2(counter.get_center().x, counter.position.y - _h * 0.18), Vector2(counter.get_center().x + _h * 0.09, counter.position.y - _h * 0.16), STEEL, maxf(1.5, _h * 0.03))
	if _has("washer"):
		_paint_washer(Vector2(left + _h * 0.24, base + _h * 0.04))
	# Chairs behind the table, and at its ends.
	var table: Rect2 = _table(room)
	var seats: Array[Vector2] = _seats(room)
	_soft_shadow(Vector2(table.get_center().x, table.end.y), table.size.x * 0.56)
	for index: int in seats.size():
		_paint_chair(seats[index])


func _paint_chair(feet: Vector2) -> void:
	var red: Color = _own(Color("#C2543F"), CHAIRS, "kitchen chair")
	var w: float = _h * 0.15
	for side: float in [-1.0, 1.0]:
		_c.draw_line(feet + Vector2(side * w, -_h * 0.62), feet + Vector2(side * w, 0), WOOD_DARK, maxf(1.5, _h * 0.035))
	_piece(Rect2(feet + Vector2(-w, -_h * 0.62), Vector2(w * 2.0, _h * 0.17)), red, _h * 0.03)
	_piece(Rect2(feet + Vector2(-w * 1.1, -_h * 0.29), Vector2(w * 2.2, _h * 0.07)), red.lightened(0.1))


func _paint_bedroom(room: Dictionary) -> void:
	var ground: Rect2 = room["floor"]
	var beds: Array = room["beds"]
	var big: bool = room["kind"] == "bedroom"
	var last: float = ground.position.x
	for index: int in beds.size():
		var bed: Rect2 = beds[index]
		last = bed.end.x
		_soft_shadow(Vector2(bed.get_center().x, bed.end.y + _h * 0.02), bed.size.x * 0.56)
		_piece(Rect2(bed.position.x - _h * 0.03, bed.position.y - _h * 0.26, bed.size.x + _h * 0.06, _h * 0.46), WOOD, _h * 0.08)
		_piece(bed, ENAMEL, _h * 0.03)
		var pillows: int = 2 if big and index == 0 else 1
		for pillow: int in pillows:
			var wide: float = bed.size.x / float(pillows)
			_piece(Rect2(bed.position.x + wide * float(pillow) + _h * 0.04, bed.position.y + _h * 0.02, wide - _h * 0.08, _h * 0.22), Color.WHITE, _h * 0.07)
	if big and not beds.is_empty():
		# A night table with a lamp, and a dresser with a glass if there is room.
		var bed: Rect2 = beds[0]
		var stand: Rect2 = Rect2(bed.end.x + _h * 0.07, ground.position.y - _h * 0.22, _h * 0.26, _h * 0.34)
		_piece(stand, WOOD)
		_c.draw_line(stand.position + Vector2(0, _h * 0.13), Vector2(stand.end.x, stand.position.y + _h * 0.13), WOOD_DARK, 1.0)
		_c.draw_line(Vector2(stand.get_center().x, stand.position.y), Vector2(stand.get_center().x, stand.position.y - _h * 0.10), WOOD_DARK, 2.0)
		_paint_shade(_lamp_place(room), _h * 0.11)
		last = maxf(last, stand.end.x)
	var spare: float = ground.end.x - last
	if spare > _h * 0.72:
		var x: float = last + spare / 2.0
		var dresser: Rect2 = Rect2(x - _h * 0.26, ground.position.y - _h * 0.30, _h * 0.52, _h * 0.42)
		if spare > _h * 1.35:
			dresser.position.x = ground.end.x - _h * 0.60
			_paint_window(room, last + (dresser.position.x - last) / 2.0, Color("#F1DDE0") if big else Color("#E4C46A"))
		_piece(dresser, WOOD_LIGHT)
		for drawer: int in 2:
			var y: float = dresser.position.y + _h * (0.06 + 0.17 * float(drawer))
			_c.draw_rect(Rect2(dresser.position.x + _h * 0.04, y, _h * 0.44, _h * 0.13), WOOD, false, 1.0)
			_c.draw_circle(Vector2(dresser.get_center().x, y + _h * 0.065), _h * 0.02, WOOD_DARK)
		if big:
			_c.draw_colored_polygon(FigureArt._oval(dresser.position + Vector2(_h * 0.26, -_h * 0.20), Vector2(_h * 0.15, _h * 0.19), 24), WOOD)
			_c.draw_colored_polygon(FigureArt._oval(dresser.position + Vector2(_h * 0.26, -_h * 0.20), Vector2(_h * 0.12, _h * 0.16), 24), Color("#D5E6EA"))
		else:
			_c.draw_circle(dresser.position + Vector2(_h * 0.15, -_h * 0.06), _h * 0.06, CHERRY)
			_piece(Rect2(dresser.position + Vector2(_h * 0.27, -_h * 0.12), Vector2(_h * 0.06, _h * 0.12)), TEAL)
			_piece(Rect2(dresser.position + Vector2(_h * 0.34, -_h * 0.14), Vector2(_h * 0.06, _h * 0.14)), MUSTARD)


func _paint_bath(room: Dictionary) -> void:
	var ground: Rect2 = room["floor"]
	var tub: Rect2 = Rect2(ground.position.x + _h * 0.12, ground.position.y - _h * 0.18, minf(_h * 1.0, ground.size.x * 0.6), _h * 0.38)
	_piece(tub, ENAMEL, _h * 0.14)
	_piece(Rect2(tub.position - Vector2(_h * 0.03, _h * 0.02), Vector2(tub.size.x + _h * 0.06, _h * 0.09)), Color.WHITE, _h * 0.04)


func _paint_shop(room: Dictionary) -> void:
	var ground: Rect2 = room["floor"]
	# Shelves of tins and packets along the back wall, up to the door.
	var from: float = ground.position.x + _h * 0.10
	var to: float = _door.position.x - _h * 0.12
	var top: float = (room["rect"] as Rect2).position.y + _h * 0.34
	_piece(Rect2(from, top, to - from, ground.position.y + _h * 0.06 - top), WOOD)
	var goods: Array[Color] = [CHERRY, MUSTARD, TEAL, Color("#6D9A5B"), Color("#D8CBB0"), Color("#8C6496")]
	var shelf_gap: float = _h * 0.28
	var shelf: int = 0
	var y: float = top + shelf_gap
	while y < ground.position.y + _h * 0.08:
		var x: float = from + _h * 0.05
		var item: int = shelf * 5
		while x < to - _h * 0.12:
			var tall: float = _h * (0.13 + 0.03 * float((item * 7) % 3))
			_c.draw_rect(Rect2(x, y - tall, _h * 0.10, tall), goods[(item * 5 + shelf) % goods.size()])
			_c.draw_rect(Rect2(x, y - tall * 0.65, _h * 0.10, tall * 0.28), Color(PAPER, 0.8))
			x += _h * 0.125
			item += 1
		_c.draw_line(Vector2(from, y), Vector2(to, y), WOOD_LIGHT, maxf(2.0, _h * 0.04))
		y += shelf_gap
		shelf += 1


	# Barrels and a table of vegetables, where the floor is deep enough.
	if ground.size.y > _h * 2.4:
		var stall: Rect2 = Rect2(ground.position.x + _h * 0.16, ground.end.y - _h * 0.95, _h * 1.3, _h * 0.34)
		_soft_shadow(Vector2(stall.get_center().x, stall.end.y + _h * 0.12), stall.size.x * 0.54)
		for tray: int in 3:
			var box: Rect2 = Rect2(stall.position.x + stall.size.x * float(tray) / 3.0, stall.position.y, stall.size.x / 3.0, stall.size.y)
			_piece(box, WOOD_LIGHT)
			for fruit: int in 8:
				_c.draw_circle(box.position + Vector2(_h * (0.07 + 0.09 * float(fruit % 4)), _h * (0.02 + 0.08 * floorf(float(fruit) / 4.0))), _h * 0.05, [Color("#C0453A"), Color("#7BA04F"), Color("#DE9A35")][tray], true, -1.0, true)
		for x: float in [stall.position.x + _h * 0.05, stall.end.x - _h * 0.05]:
			_c.draw_line(Vector2(x, stall.end.y), Vector2(x, stall.end.y + _h * 0.14), WOOD_DARK, 3.0)
		for barrel: int in 2:
			var at: Rect2 = Rect2(ground.end.x - _h * (0.46 + 0.44 * float(barrel)), ground.position.y + _h * 0.86, _h * 0.36, _h * 0.46)
			_soft_shadow(Vector2(at.get_center().x, at.end.y), _h * 0.22)
			_piece(at, WOOD, _h * 0.09)
			for hoop: float in [0.25, 0.72]:
				_c.draw_line(Vector2(at.position.x, at.position.y + at.size.y * hoop), Vector2(at.end.x, at.position.y + at.size.y * hoop), STEEL.darkened(0.3), 2.0)


## The shop's counter, in front of whoever stands behind it.
func _shop_counter(room: Dictionary) -> Rect2:
	var ground: Rect2 = room["floor"]
	return Rect2(ground.position.x + _h * 0.12, ground.position.y + _h * 0.22, ground.size.x * 0.46, _h * 0.44)


func _paint_stockroom(room: Dictionary) -> void:
	var ground: Rect2 = room["floor"]
	var x: float = ground.position.x + _h * 0.14
	var index: int = 0
	while x + _h * 0.44 < ground.end.x:
		var crates: int = 2 if index % 2 == 0 else 1
		for crate: int in crates:
			var box: Rect2 = Rect2(x, ground.position.y + _h * 0.10 - _h * 0.32 * float(crate + 1), _h * 0.42, _h * 0.32)
			_piece(box, WOOD_LIGHT)
			for slat: int in 2:
				_c.draw_line(Vector2(box.position.x, box.position.y + _h * 0.106 * float(slat + 1)), Vector2(box.end.x, box.position.y + _h * 0.106 * float(slat + 1)), WOOD, 1.5)
		x += _h * 0.52
		index += 1
	var sack: Vector2 = Vector2(ground.position.x + _h * 0.40, ground.end.y - _h * 0.14)
	for bag: int in 2:
		_c.draw_colored_polygon(FigureArt._oval(sack + Vector2(_h * 0.36 * float(bag), -_h * 0.16), Vector2(_h * 0.19, _h * 0.22), 20), Color("#D9C8A0").darkened(0.08 * float(bag)))
		_c.draw_circle(sack + Vector2(_h * 0.36 * float(bag), -_h * 0.38), _h * 0.05, Color("#C4B086"))


func _paint_back_room(room: Dictionary) -> void:
	var ground: Rect2 = room["floor"]
	_paint_window(room, ground.position.x + ground.size.x * 0.72, Color("#B9B08E"))
	var desk: Rect2 = Rect2(ground.position.x + _h * 0.2, ground.position.y - _h * 0.28, _h * 0.90, _h * 0.42)
	_paint_chair(Vector2(desk.get_center().x, desk.end.y + _h * 0.16))
	_piece(desk, WOOD)
	_piece(Rect2(desk.position + Vector2(_h * 0.14, -_h * 0.05), Vector2(_h * 0.26, _h * 0.05)), PAPER)


## Openings between rooms, so that it reads as one house: a gap in a wall
## between rooms side by side, a door in the back wall between one room and
## the one above it.
func _paint_doorways() -> void:
	_gaps.clear()
	for one: Dictionary in _rooms:
		for two: Dictionary in _rooms:
			var a: Rect2 = one["rect"]
			var b: Rect2 = two["rect"]
			if absf(b.position.x - a.end.x - WALL) < 1.5:
				var top: float = maxf((one["floor"] as Rect2).position.y, (two["floor"] as Rect2).position.y)
				var bottom: float = minf(a.end.y, b.end.y)
				if bottom - top > _h * 0.45:
					var tall: float = minf(_h * 0.62, (bottom - top) * 0.6)
					var gap: Rect2 = Rect2(a.end.x - 1.0, bottom - tall - _h * 0.05, WALL + 2.0, tall)
					_c.draw_rect(gap, Color("#C99A64"))
					_gaps.append(gap)
					_c.draw_line(gap.position, gap.position + Vector2(gap.size.x, 0), WOOD_DARK, 2.0)
					_c.draw_line(Vector2(gap.position.x, gap.end.y), gap.end, WOOD_DARK, 2.0)


func _paint_front_door() -> void:
	var rect: Rect2 = _door
	_c.draw_rect(rect.grow(_h * 0.055), ENAMEL)
	_c.draw_rect(rect.grow(_h * 0.055), Color(INK, 0.4), false, 1.0)
	_piece(rect, _own(Color("#3E7D6B"), [Color("#7A4B3A"), Color("#44617E"), Color("#8A3F35"), Color("#5B7A45"), Color("#6B5A44")], "door"))
	_c.draw_rect(Rect2(rect.position + rect.size * Vector2(0.18, 0.08), rect.size * Vector2(0.64, 0.30)), Color("#BFE0EA").lerp(Color("#27325A"), _night))
	_c.draw_line(rect.position + rect.size * Vector2(0.5, 0.08), rect.position + rect.size * Vector2(0.5, 0.38), ENAMEL, 1.5)
	_c.draw_rect(Rect2(rect.position + rect.size * Vector2(0.18, 0.50), rect.size * Vector2(0.64, 0.38)), _own(Color("#3E7D6B"), [Color("#7A4B3A"), Color("#44617E"), Color("#8A3F35"), Color("#5B7A45"), Color("#6B5A44")], "door").darkened(0.22), false, 1.5)
	_c.draw_circle(rect.position + rect.size * Vector2(0.86, 0.56), _h * 0.03, MUSTARD)
	# A mat.
	var mat: PackedVector2Array = PackedVector2Array([Vector2(rect.position.x, rect.end.y + _h * 0.06), Vector2(rect.end.x, rect.end.y + _h * 0.06),
			Vector2(rect.end.x + _h * 0.08, rect.end.y + _h * 0.24), Vector2(rect.position.x - _h * 0.08, rect.end.y + _h * 0.24)])
	_c.draw_colored_polygon(mat, Color("#9B6B43"))
	mat.append(mat[0])
	_c.draw_polyline(mat, WOOD_DARK, 1.2, true)


# --- People ------------------------------------------------------------------

func _progress(person: Dictionary) -> float:
	return clampf(float(Time.get_ticks_msec() - int(person["since"])) / GLIDE_MS, 0.0, 1.0)


func _feet(person: Dictionary) -> Vector2:
	return (person["from"] as Vector2).lerp(person["to"], smoothstep(0.0, 1.0, _progress(person)))


func _paint_people() -> void:
	_order = _people.keys()
	_order.sort_custom(func(a: String, b: String) -> bool: return _feet(_people[a]).y < _feet(_people[b]).y)
	for id: String in _order:
		var person: Dictionary = _people[id]
		var who: Dictionary = _subjects[id]
		var at: Vector2 = _feet(person)
		if _progress(person) < 1.0 and person["bed"] < 0:
			var going: float = signf((person["to"] as Vector2).x - (person["from"] as Vector2).x)
			_paint_ring(id, at)
			FigureArt.figure(_c, at, _h, who, "walk", _progress(person) * TAU * 2.0, going * 0.9, person["mood"])
			continue
		if person["bed"] >= 0:
			if id == _main_id():
				_c.draw_circle(person["to"] + Vector2(0, _h * 0.02), _h * 0.21, Color(MUSTARD, 0.55), true, -1.0, true)
			FigureArt.head(_c, person["to"] + Vector2(0, _h * 0.02), _h * 0.135, who, "asleep")
			continue
		if person["prop"] != "meal":
			_paint_ring(id, at)
		if person["prop"] == "blocks":
			for block: int in 5:
				var spot: Vector2 = at + Vector2(_h * (0.24 + 0.11 * float(block % 3)), -_h * (0.02 + 0.10 * float(block / 3)))
				_piece(Rect2(spot - Vector2(0, _h * 0.10), Vector2(_h * 0.10, _h * 0.10)), [CHERRY, MUSTARD, TEAL, Color("#6D9A5B"), Color("#D8CBB0")][block])
		FigureArt.figure(_c, at, _h, who, person["pose"], 0.0, person["face"], person["mood"])
		var tall: float = FigureArt.height_factor(who["sex"], who["age"]) * _h
		if person["prop"] == "book" or person["prop"] == "paper":
			var lap: Vector2 = at + Vector2(0, -tall * 0.44)
			var cover: Color = CHERRY if person["prop"] == "book" else Color("#EFEBDD")
			var half: float = _h * (0.12 if person["prop"] == "book" else 0.18)
			for side: float in [-1.0, 1.0]:
				var leaf: PackedVector2Array = PackedVector2Array([lap + Vector2(0, -half * 0.75), lap + Vector2(side * half, -half), lap + Vector2(side * half, half * 0.45), lap + Vector2(0, half * 0.7)])
				_c.draw_colored_polygon(leaf, cover)
				leaf.append(leaf[0])
				_c.draw_polyline(leaf, INK, 1.0, true)


## The ring at the main character's feet, as on the street.
func _paint_ring(id: String, at: Vector2) -> void:
	if id != _main_id():
		_soft_shadow(at, _h * 0.17)
		return
	_c.draw_set_transform(at, 0.0, Vector2(1.0, 0.42))
	_c.draw_circle(Vector2.ZERO, _h * 0.42, Color(1.0, 0.86, 0.40, 0.45))
	_c.draw_arc(Vector2.ZERO, _h * 0.36, 0.0, TAU, 40, Color(INK, 0.6), _h * 0.10, true)
	_c.draw_arc(Vector2.ZERO, _h * 0.36, 0.0, TAU, 40, MUSTARD.lightened(0.15), _h * 0.065, true)
	_c.draw_set_transform(Vector2.ZERO)


# --- What stands in front, and the evening -------------------------------------------

func _paint_front() -> void:
	for room: Dictionary in _rooms:
		match str(room["kind"]):
			"kitchen":
				_paint_table(room)
			"bedroom", "bedroom_spare":
				_paint_quilts(room)
			"shop":
				var counter: Rect2 = _shop_counter(room)
				_soft_shadow(Vector2(counter.get_center().x, counter.end.y), counter.size.x * 0.52)
				_piece(counter, WOOD)
				_piece(Rect2(counter.position - Vector2(_h * 0.03, _h * 0.05), Vector2(counter.size.x + _h * 0.06, _h * 0.10)), WOOD_LIGHT)
				var till: Rect2 = Rect2(counter.position.x + counter.size.x * 0.70, counter.position.y - _h * 0.30, _h * 0.30, _h * 0.26)
				_piece(till, STEEL, _h * 0.04)
				_c.draw_rect(Rect2(till.position + Vector2(_h * 0.05, _h * 0.04), Vector2(_h * 0.20, _h * 0.07)), PAPER)
	_paint_evening()


func _paint_table(room: Dictionary) -> void:
	var table: Rect2 = _table(room)
	var top: Rect2 = Rect2(table.position.x, table.position.y - _h * 0.10, table.size.x, _h * 0.26)
	for x: float in [table.position.x + _h * 0.10, table.end.x - _h * 0.10]:
		_c.draw_line(Vector2(x, top.end.y), Vector2(x, table.end.y), WOOD_DARK, maxf(2.5, _h * 0.06))
	# A checked cloth over the top, hanging a little in front.
	_piece(top, Color("#FBF6EA"), _h * 0.04)
	var fold: Rect2 = Rect2(top.position.x, top.end.y - _h * 0.02, top.size.x, _h * 0.11)
	_piece(fold, Color("#EFE3CF"))
	var check: float = _h * 0.12
	var x: float = fold.position.x
	var odd: bool = false
	while x < fold.end.x:
		if odd:
			_c.draw_rect(Rect2(x, fold.position.y, minf(check, fold.end.x - x), fold.size.y), Color(CHERRY, 0.55))
		odd = not odd
		x += check
	var eating: Array[Vector2] = []
	for id: String in _people:
		if _people[id]["room"] == room["id"] and _people[id]["prop"] == "meal" and _progress(_people[id]) >= 0.0:
			eating.append(_people[id]["to"])
	for at: Vector2 in eating:
		var plate: Vector2 = Vector2(clampf(at.x, top.position.x + _h * 0.16, top.end.x - _h * 0.16), top.position.y + _h * 0.13)
		_c.draw_colored_polygon(FigureArt._oval(plate, Vector2(_h * 0.12, _h * 0.06), 20), Color("#7FA3B8"))
		_c.draw_colored_polygon(FigureArt._oval(plate, Vector2(_h * 0.10, _h * 0.048), 20), Color.WHITE)
		_c.draw_colored_polygon(FigureArt._oval(plate - Vector2(_h * 0.02, _h * 0.008), Vector2(_h * 0.045, _h * 0.026), 12), Color("#B5773E"))
		_c.draw_colored_polygon(FigureArt._oval(plate + Vector2(_h * 0.045, 0), Vector2(_h * 0.028, _h * 0.02), 12), Color("#6D9A5B"))
	if eating.is_empty():
		# A bowl of fruit.
		var bowl: Vector2 = Vector2(top.get_center().x, top.position.y + _h * 0.06)
		for fruit: Array in [[-0.06, CHERRY], [0.06, MUSTARD], [0.0, Color("#D9762F")]]:
			_c.draw_circle(bowl + Vector2(_h * float(fruit[0]), -_h * 0.03), _h * 0.05, fruit[1], true, -1.0, true)
		_c.draw_colored_polygon(PackedVector2Array([bowl + Vector2(-_h * 0.14, 0), bowl + Vector2(_h * 0.14, 0), bowl + Vector2(_h * 0.08, _h * 0.09), bowl + Vector2(-_h * 0.08, _h * 0.09)]), Color("#7FA3B8"))


func _paint_quilts(room: Dictionary) -> void:
	var beds: Array = room["beds"]
	for index: int in beds.size():
		var bed: Rect2 = beds[index]
		var quilt: Color = QUILTS[(absi(building_id.hash()) + index + (0 if room["kind"] == "bedroom" else 2)) % QUILTS.size()]
		var cover: Rect2 = Rect2(bed.position.x - _h * 0.03, bed.position.y + _h * 0.27, bed.size.x + _h * 0.06, bed.size.y - _h * 0.25)
		_piece(cover, quilt, _h * 0.05)
		var patch: float = _h * 0.13
		var row: int = 0
		var y: float = cover.position.y + _h * 0.12
		while y + patch < cover.end.y:
			var x: float = cover.position.x + _h * 0.04 + float(row % 2) * patch
			while x + patch < cover.end.x:
				_c.draw_rect(Rect2(x, y, patch - 1.0, patch - 1.0), quilt.lightened(0.24))
				x += patch * 2.0
			y += patch
			row += 1
		_piece(Rect2(cover.position, Vector2(cover.size.x, _h * 0.09)), Color("#FBF8F0"), _h * 0.03)
		for id: String in _people:
			var person: Dictionary = _people[id]
			if person["room"] == room["id"] and person["bed"] == index:
				# The shape of someone under it.
				var lie: Vector2 = Vector2(person["to"].x, cover.position.y + _h * 0.12)
				_c.draw_colored_polygon(FigureArt._oval(lie + Vector2(0, cover.size.y * 0.36), Vector2(minf(_h * 0.15, bed.size.x * 0.36), cover.size.y * 0.36), 24), Color(quilt.lightened(0.35), 0.42))


## Evening: a lamp is on where someone is up, and the other rooms are dim.
func _paint_evening() -> void:
	var dusk: float = clampf((_night - 0.1) / 0.7, 0.0, 1.0)
	if dusk <= 0.0:
		return
	var up: Dictionary = {}
	for id: String in _people:
		if _people[id]["bed"] < 0 and not History.is_now(simulation, "lights_out"):
			up[_people[id]["room"]] = true
	for gap: Rect2 in _gaps:
		_c.draw_rect(gap, Color(EVENING, 0.40 * dusk))
	for room: Dictionary in _rooms:
		var rect: Rect2 = room["rect"]
		var lit: bool = up.has(room["id"])
		_c.draw_rect(rect, Color(EVENING, (0.10 if lit else 0.40) * dusk))
		if not lit:
			continue
		var walls: PackedVector2Array = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
		var lamp: Vector2 = _lamp_place(room)
		for ring: int in 6:
			var reach: float = maxf(rect.size.x, rect.size.y) * (0.85 - 0.13 * float(ring))
			for glow: PackedVector2Array in Geometry2D.intersect_polygons(FigureArt._oval(lamp, Vector2(reach, reach), 36), walls):
				_c.draw_colored_polygon(glow, Color(1.0, 0.72, 0.30, 0.032 * dusk))
		_c.draw_circle(lamp, _h * 0.10, Color(1.0, 0.97, 0.82, 0.9 * dusk), true, -1.0, true)


# --- Marks: tags, names, the pointer -----------------------------------------------

func _paint_marks() -> void:
	var on: Array = _target_at(_hover)
	if on[0] == "room" and on[1] != "":
		var rect: Rect2 = _room(on[1])["rect"]
		_c.draw_rect(rect, Color(1.0, 0.95, 0.70, 0.16))
		_c.draw_rect(rect.grow(-2.0), MUSTARD, false, 4.0)
	elif on[0] == "door":
		_c.draw_rect(_door.grow(_h * 0.05), Color(1.0, 0.95, 0.70, 0.25))
		_c.draw_rect(_door.grow(_h * 0.05), MUSTARD, false, 4.0)
	if _rooms[0]["id"] == "":
		_paint_no_inside()
	else:
		for room: Dictionary in _rooms:
			_paint_tag(room, on[0] == "room" and on[1] == room["id"])
	_paint_door_tag(on[0] == "door")
	for id: String in _order:
		if _people.has(id):
			_paint_name(id, on[0] == "person" and on[1] == id)
	_paint_pointer()
	_paint_hover(on)


## A room's tag: its name and what it is for, made to look like a button. In
## a narrow room the words are smaller, or only the name.
func _tag(room: Dictionary) -> Dictionary:
	var rect: Rect2 = room["rect"]
	var use: String = USES.get(room["kind"], "") if building_id == _home() else str(USES_ELSEWHERE.get(room["kind"], ""))
	var letters: int = 13
	for attempt: Array in [[15 if _h > 85.0 else 13, use], [12, use], [13, ""], [12, ""], [11, ""], [10, ""]]:
		letters = attempt[0]
		use = attempt[1]
		if _tag_width(room["name"], use, letters) <= rect.size.x - 10.0:
			break
	return {"use": use, "letters": letters, "rect": Rect2(rect.position + Vector2(5, 5), Vector2(_tag_width(room["name"], use, letters), letters + 8.0))}


func _tag_width(name_text: String, use: String, letters: int) -> float:
	return _width(name_text, letters) + 14.0 + (_width(use, letters - 1) + 8.0 if use != "" else 0.0)


func _tag_rect(room: Dictionary) -> Rect2:
	return _tag(room)["rect"]


func _paint_tag(room: Dictionary, lit: bool) -> void:
	var tag: Dictionary = _tag(room)
	var rect: Rect2 = tag["rect"]
	var letters: int = tag["letters"]
	_tag_box.bg_color = MUSTARD.lightened(0.25) if lit else PAPER
	_c.draw_style_box(_tag_box, rect)
	_text(rect.position + Vector2(7, letters + 2.0), room["name"], letters, INK)
	if tag["use"] != "":
		_text(rect.position + Vector2(7.0 + _width(room["name"], letters) + 8.0, letters + 2.0), tag["use"], letters - 1, CHERRY)


func _paint_door_tag(lit: bool) -> void:
	var text: String = "Front door" if building_id == _home() else "Door"
	var wide: float = _width(text, 12) + 12.0
	var at: Vector2 = Vector2(clampf(_door.get_center().x - wide / 2.0, _house.position.x + 4.0, _house.end.x - wide - 6.0), _door.end.y + _h * 0.26)
	_tag_box.bg_color = MUSTARD.lightened(0.25) if lit else PAPER
	_c.draw_style_box(_tag_box, Rect2(at, Vector2(wide, 18)))
	_text(at + Vector2(6, 13), text, 12, INK)


func _paint_no_inside() -> void:
	var lines: Array[String] = ["No inside has been made", "for this building.", "Here now: nobody." if _people.is_empty() else "Here now:"]
	var y: float = (_rooms[0]["floor"] as Rect2).position.y + 30.0
	for line: String in lines:
		_text(Vector2(_house.position.x + 12.0, y), line, 15, INK)
		y += 20.0


## The box a person takes up, for clicking and for their name.
func _figure_rect(id: String) -> Rect2:
	var person: Dictionary = _people[id]
	var at: Vector2 = _feet(person)
	if person["bed"] >= 0:
		return Rect2(at.x - _h * 0.21, at.y - _h * 0.18, _h * 0.42, _h * 0.62)
	var who: Dictionary = _subjects[id]
	var tall: float = _h * FigureArt.height_factor(who["sex"], who["age"]) * (0.86 if person["pose"] == "sit" else 1.0)
	return Rect2(at.x - _h * 0.20, at.y - tall, _h * 0.40, tall)


func _paint_name(id: String, lit: bool) -> void:
	var person: Dictionary = _people[id]
	var name_text: String = simulation.state.people[id]["given_name"] if _knows(id) else ("Stranger" if lit else "?")
	var body: Rect2 = _figure_rect(id)
	var mine: bool = id == _main_id()
	var letters: int = (14 if mine else 12) + (2 if _h > 85.0 else 0)
	var box: Vector2 = Vector2(_width(name_text, letters) + (16.0 if mine else 12.0), float(letters) + (7.0 if mine else 5.0))
	var at: Vector2
	if mine:
		# The same gold marker as on the street, over the head.
		var tip: Vector2 = Vector2(body.get_center().x, body.position.y - 2.0)
		at = tip - Vector2(box.x / 2.0, box.y + 7.0)
		at.y = maxf(at.y, _house.position.y + 1.0)
		_c.draw_colored_polygon(PackedVector2Array([Vector2(tip.x - 8.0, at.y + box.y - 2.0), Vector2(tip.x + 8.0, at.y + box.y - 2.0), Vector2(tip.x, at.y + box.y + 8.0)]), INK)
		_c.draw_style_box(_you_box, Rect2(at, box))
		_c.draw_colored_polygon(PackedVector2Array([Vector2(tip.x - 5.5, at.y + box.y - 3.5), Vector2(tip.x + 5.5, at.y + box.y - 3.5), Vector2(tip.x, at.y + box.y + 4.0)]), MUSTARD)
		_text(at + Vector2(8, float(letters) + 1.5), name_text, letters, INK)
	else:
		at = Vector2(body.get_center().x - box.x / 2.0, body.end.y + 2.0)
		if person["bed"] >= 0:
			at.y = body.position.y + _h * 0.46
		elif person["prop"] == "meal":
			# Under the table's edge rather than on the plates.
			at.y = body.position.y - box.y - 1.0
		at.y = minf(at.y, _house.end.y - box.y - 2.0)
		_c.draw_style_box(_pill_box, Rect2(at, box))
		_text(at + Vector2(6, float(letters) + 0.5), name_text, letters, MUSTARD.lightened(0.3) if lit else Color.WHITE)
	if lit:
		_c.draw_rect(body.grow(3.0), Color(PALE, 0.9), false, 2.0)
	if person["bed"] >= 0:
		var now: float = float(Time.get_ticks_msec()) / 1000.0
		for z: int in 2:
			var t: float = fmod(now * 0.4 + 0.5 * float(z), 1.0)
			_text(Vector2(body.end.x - _h * 0.05 + _h * 0.10 * t, body.position.y + _h * 0.10 - _h * 0.25 * t), "z", roundi(_h * (0.14 + 0.06 * t)), Color(1, 1, 1, 0.9 * sin(t * PI)))


func _paint_pointer() -> void:
	var tip: Vector2 = Vector2.INF
	match _pointer_kind:
		"room":
			for room: Dictionary in _rooms:
				if room["id"] == _pointer_id:
					var rect: Rect2 = room["rect"]
					_c.draw_rect(rect.grow(-1.0), Color(PAPER, 0.85), false, 6.0)
					_c.draw_rect(rect.grow(-1.0), CHERRY, false, 3.0)
					tip = Vector2(rect.get_center().x, (room["floor"] as Rect2).position.y + _h * 0.35)
		"person":
			if _people.has(_pointer_id):
				tip = Vector2(_figure_rect(_pointer_id).get_center().x, _figure_rect(_pointer_id).position.y - (32.0 if _pointer_id == _main_id() else 4.0))
		"door", "building":
			_c.draw_rect(_door.grow(_h * 0.06), CHERRY, false, 3.0)
			tip = Vector2(_door.get_center().x, _door.position.y + _h * 0.10)
	if tip == Vector2.INF:
		return
	WorldView.draw_arrow(_c, tip - Vector2(0, 12.0 * absf(sin(float(Time.get_ticks_msec()) / 260.0))), Vector2.DOWN, clampf(_h / 70.0, 0.75, 1.2))


## By the pointer: who, and what they are doing; or what the room is for.
func _paint_hover(on: Array) -> void:
	var text: String = ""
	match str(on[0]):
		"person":
			var person: Dictionary = simulation.state.people[on[1]]
			text = "%s: %s" % [person["given_name"], _lower_first(Describe.activity(simulation, person))] if _knows(on[1]) else "Someone you haven't met"
		"door":
			text = "Click to go out"
		"room":
			var room: Dictionary = _room(on[1])
			text = "Click to choose what to do here" if USES.has(room["kind"]) and building_id == _home() else ("Click to go in there" if room["name"] != "" else "")
	if text == "":
		return
	var box: Vector2 = Vector2(_width(text, 13) + 16.0, 23.0)
	var at: Vector2 = _hover + Vector2(14, 20)
	at.x = clampf(at.x, 3.0, maxf(3.0, size.x - box.x - 3.0))
	if at.y + box.y > size.y - 3.0:
		at.y = _hover.y - box.y - 8.0
	_c.draw_style_box(_pill_box, Rect2(at.round(), box))
	_text(at.round() + Vector2(8, 16), text, 13, Color.WHITE)


func _knows(id: String) -> bool:
	var me: String = _main_id()
	return me == "" or me == id or simulation.state.people[id]["household_id"] == simulation.state.people[me]["household_id"] or simulation.state.have_met(me, id)


static func _lower_first(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)


# --- Clicks --------------------------------------------------------------------

## What is at a point: ["person"|"door"|"room", ID], or ["", ""].
func _target_at(point: Vector2) -> Array:
	var best: String = ""
	var best_distance: float = INF
	for id: String in _people:
		var body: Rect2 = _figure_rect(id).grow(maxf(4.0, _h * 0.05))
		if body.has_point(point):
			var distance: float = body.get_center().distance_to(point)
			if distance < best_distance:
				best = id
				best_distance = distance
	if best != "":
		return ["person", best]
	if _door.grow(_h * 0.08).merge(Rect2(_door.position.x, _door.end.y, _door.size.x, _h * 0.26 + 18.0)).has_point(point):
		return ["door", building_id]
	for room: Dictionary in _rooms:
		if (room["rect"] as Rect2).grow(WALL / 2.0).has_point(point) and room["id"] != "":
			return ["room", room["id"]]
	return ["", ""]


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover = (event as InputEventMouseMotion).position
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _target_at(_hover)[0] != "" else Control.CURSOR_ARROW
		return
	if not event is InputEventMouseButton:
		return
	var click: InputEventMouseButton = event
	_hover = click.position
	if not click.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	accept_event()
	if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_press = click.position
		return
	if click.button_index == MOUSE_BUTTON_LEFT and _press == Vector2.INF:
		return
	if click.button_index == MOUSE_BUTTON_RIGHT and not click.pressed:
		return
	_press = Vector2.INF
	var on: Array = _target_at(click.position)
	if on[0] != "":
		target_clicked.emit(on[0], on[1], get_global_transform() * click.position)
