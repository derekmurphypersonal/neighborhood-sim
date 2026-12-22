extends Control
## One resident's head and shoulders as a control, for cards and lists. It
## draws itself again when their mood or age changes. Presentation only.

const People := preload("res://view/people.gd")
const Describe := preload("res://view/describe.gd")

var _sim: RefCounted
var _id: String = ""
## A mood to show instead of their own ("happy", "fine", "low"); "" for theirs.
var _mood: String = ""
var _shown: String = ""


func setup(sim: RefCounted, person_id: String, across: float) -> void:
	_sim = sim
	_id = person_id
	custom_minimum_size = Vector2(across, across)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_mood(mood: String) -> void:
	_mood = mood
	queue_redraw()


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or _id == "" or not _sim.state.people.has(_id):
		return
	var now: String = _mood if _mood != "" else str(Describe.mood(_sim.state.people[_id])["face"])
	if now != _shown:
		_shown = now
		queue_redraw()


func _draw() -> void:
	if _id != "" and _sim.state.people.has(_id):
		var across: float = minf(size.x, size.y)
		People.portrait(self, Rect2((size - Vector2(across, across)) / 2.0, Vector2(across, across)), _sim, _id, _mood)
