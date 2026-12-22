extends PanelContainer
## Top right: the story card (sim/reports/story.gd). The day's title, the ONE
## next step large with its why and how and a "Show me" button, and the day's
## other steps small below with ticks. When a step is finished the card says
## so warmly for a moment before going on. Presentation only.

## The player wants to see where the next step is: its target.
signal show_me(target: Dictionary)
signal step_finished(title: String)

const Look := preload("res://view/look.gd")
const Motion := preload("res://view/motion.gd")

const WIDTH: int = 296
const WARM_SECONDS: float = 2.6
const WARM_WORDS: Array[String] = ["Nicely done!", "That's done!", "Well done!", "There you go!"]

var _story: Dictionary = {}
var _under_way: String = ""
var _shown: String = ""
## Step IDs seen waiting, so that only a change to done is celebrated.
var _waiting: Dictionary = {}
var _warm: Array[String] = []
var _warm_left: float = 0.0
var _warm_count: int = 0
var _tween: Tween


func setup() -> void:
	add_theme_stylebox_override("panel", Look.with_shadow(Look.with_border(Look.box(Look.PANEL, 14, 15, 11), Look.MUSTARD, 2), 8))
	# No size of its own: it is as large as what is in it, from the corner.
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_right = -12
	offset_left = -12
	offset_top = 12
	offset_bottom = 12
	_shown = ""


## story is Story.current()'s result. under_way says what the main character
## is doing about the next step already, or "": then there is nothing left to
## click. quietly: take it in without celebrating (at the start, and after
## loading).
func refresh(story: Dictionary, under_way: String = "", quietly: bool = false) -> void:
	_story = story
	_under_way = under_way
	for step: Dictionary in story["steps"]:
		if not step["done"]:
			_waiting[step["id"]] = true
		elif _waiting.has(step["id"]):
			_waiting.erase(step["id"])
			if not quietly:
				_warm.append(step["title"])
				step_finished.emit(step["title"])
	if _warm_left <= 0.0:
		_show()


func next_step() -> Dictionary:
	for step: Dictionary in _story.get("steps", []):
		if step["id"] == _story["next_id"]:
			return step
	return {}


func _process(delta: float) -> void:
	if _warm_left > 0.0:
		_warm_left -= delta
		if _warm_left <= 0.0:
			_shown = ""
			_show()
	elif not _warm.is_empty():
		_show_warm(_warm.pop_front())


func _show() -> void:
	if not _warm.is_empty() or _story.is_empty():
		return
	visible = not (_story["steps"] as Array).is_empty()
	var now: String = str([_story["day_title"], _story["next_id"], _story["steps"], _under_way])
	if now == _shown:
		return
	var is_new: bool = _shown == ""
	_shown = now
	var column: VBoxContainer = _fresh_column()
	var next: Dictionary = next_step()
	column.add_child(Look.label(str(_story["day_title"]).to_upper(), 12, Look.MUSTARD.darkened(0.35), true))
	if not next.is_empty():
		_add_next(column, next)
	var others: Array = (_story["steps"] as Array).filter(func(s: Dictionary) -> bool: return s["id"] != _story["next_id"])
	if not others.is_empty():
		var rule: HSeparator = HSeparator.new()
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(rule)
	for step: Dictionary in others:
		column.add_child(_small_step(step))
	_settle(is_new)


func _add_next(column: VBoxContainer, step: Dictionary) -> void:
	var width: float = float(Look.px(WIDTH))
	column.add_child(Look.wrapped(step["title"], 21, width, Look.TEAL_DARK, true))
	column.add_child(Look.wrapped(step["why"], 13, width, Look.INK_SOFT))
	var how: PanelContainer = PanelContainer.new()
	how.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = Look.box(Color("#F6E3B0") if step["can_do_now"] else Look.PAPER_ROW, 7, 10, 7)
	box.border_color = Look.MUSTARD if step["can_do_now"] else Look.PAPER_DARK.darkened(0.15)
	box.border_width_left = 4
	how.add_theme_stylebox_override("panel", box)
	how.add_child(Look.wrapped(step["how"] if _under_way == "" else _under_way + "...", 14, width - 24.0))
	column.add_child(how)
	var target: Dictionary = step["target"]
	if _under_way == "" and step["can_do_now"] and target.get("id", "") != "" and step["id"] != "free_time":
		var show: Button = Look.button("Show me", func() -> void: show_me.emit(target), "GoButton", 14)
		show.size_flags_horizontal = Control.SIZE_SHRINK_END
		show.tooltip_text = "Point it out"
		column.add_child(show)


func _small_step(step: Dictionary) -> HBoxContainer:
	var row: HBoxContainer = Look.row(8)
	var tick: Control = Control.new()
	tick.custom_minimum_size = Vector2(15, 15)
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tick.draw.connect(_draw_tick.bind(tick, step["done"], 15.0))
	row.add_child(tick)
	var text: Label = Look.label(step["title"], 13, Look.LEAF.darkened(0.15) if step["done"] else Look.INK_SOFT)
	text.clip_text = true
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	return row


## A finished step: a large tick, its title and a kind word.
func _show_warm(title: String) -> void:
	_warm_left = WARM_SECONDS
	var column: VBoxContainer = _fresh_column()
	var row: HBoxContainer = Look.row(12)
	column.add_child(row)
	var tick: Control = Control.new()
	tick.custom_minimum_size = Vector2(40, 40)
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tick.draw.connect(_draw_tick.bind(tick, true, 40.0))
	row.add_child(tick)
	var words: VBoxContainer = Look.column(0)
	row.add_child(words)
	words.add_child(Look.label(WARM_WORDS[_warm_count % WARM_WORDS.size()], 13, Look.LEAF.darkened(0.15), true))
	_warm_count += 1
	words.add_child(Look.wrapped(title, 19, float(Look.px(WIDTH)) - 56.0, Look.TEAL_DARK, true))
	_settle(true)
	tick.pivot_offset = Vector2(20, 20)
	tick.scale = Vector2(0.3, 0.3)
	var pop: Tween = tick.create_tween()
	pop.tween_property(tick, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fresh_column() -> VBoxContainer:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var column: VBoxContainer = Look.column(7)
	column.custom_minimum_size = Vector2(Look.px(WIDTH), 0)
	add_child(column)
	return column


## A new step settles in softly.
func _settle(softly: bool) -> void:
	if not softly:
		return
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	modulate.a = 0.4
	_tween.tween_property(self, "modulate:a", 1.0, Motion.SLIDE_SECONDS)


func _draw_tick(canvas: Control, done: bool, across: float) -> void:
	var middle: Vector2 = Vector2(across, across) / 2.0
	if not done:
		canvas.draw_arc(middle, across / 2.0 - 1.5, 0.0, TAU, 24, Look.INK_SOFT, 1.5, true)
		return
	canvas.draw_circle(middle, across / 2.0 - 0.5, Look.LEAF, true, -1.0, true)
	canvas.draw_polyline(PackedVector2Array([middle + Vector2(-0.22, 0.02) * across, middle + Vector2(-0.05, 0.2) * across, middle + Vector2(0.25, -0.17) * across]),
			Look.PANEL, across * 0.11, true)
