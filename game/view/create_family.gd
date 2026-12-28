extends Control
## Making the main character and their family (D-073, MAIN_CHARACTER.md §3),
## in three short steps: you, your family, moving in. It starts from the
## ready-made family and hands back one that Family.problems() accepts.
## Presentation only: it reads the loaded world, never changes it, and draws
## its own chances, so making a family uses no draw of the simulation's.

signal finished(family: Dictionary)
signal cancelled

const Family := preload("res://sim/family.gd")
const DataFiles := preload("res://sim/io/data_files.gd")
const SimDate := preload("res://sim/clock/sim_date.gd")
const Look := preload("res://view/look.gd")
const Describe := preload("res://view/describe.gd")
const Art := preload("res://view/figure_art.gd")
const TextSize := preload("res://view/text_size.gd")
const Motion := preload("res://view/motion.gd")
const WorldView := preload("res://view/world_view.gd")

const SCREEN: Vector2 = Vector2(1280, 720)
## The picture behind goes on this far past the layout, for a window of
## another shape.
const BEYOND: float = 1400.0
const PAPER: Color = Color("#F3E9D2")
const PAPER_DARK: Color = Color("#E4D3AE")
const PANEL: Color = Color("#FBF5E6")
const TEAL: Color = Color("#2F5D62")
const TEAL_DARK: Color = Color("#22474B")
const MUSTARD: Color = Color("#E0A526")
const CHERRY: Color = Color("#A83A27")
const INK: Color = Color("#3B2F2A")
const INK_SOFT: Color = Color("#6E5B4E")

const STEP_NAMES: Array[String] = ["You", "Your family", "Moving in"]
const STEP_TITLES: Array[String] = ["Who are you?", "Who lives with you?", "Moving in"]
const HOME_LABEL: String = "62 Maynard St."
const NAMES_PATH: String = "fiction/names.json"
const TRAIT_NAMES: Dictionary = {"warm": "Warm", "outgoing": "Outgoing", "homebody": "Homebody", "prickly": "Prickly"}
const TRAIT_WORDS: Dictionary = {
	"warm": "People take to you quickly.",
	"outgoing": "Likes to be out and about.",
	"homebody": "Happiest at home.",
	"prickly": "Takes a while to get to know.",
}
const TRAIT_WORDS_OTHER: Dictionary = {
	"warm": "Easy to take to.",
	"outgoing": "Likes to be out.",
	"homebody": "Happiest at home.",
	"prickly": "Slow to warm up.",
}
const ROLE_CHOICES: Array[String] = ["spouse", "child", "parent", "sibling", "relative", "friend"]
const ROLE_NAMES: Dictionary = {
	"spouse": "Partner", "child": "Child", "parent": "Parent", "sibling": "Brother or sister",
	"relative": "Other relative", "friend": "Friend",
}
## Families to start from: what each tile says. The people are made up fresh.
const STARTS: Array[String] = ["alone", "couple", "couple_children", "parent_children", "three_generations"]
const START_NAMES: Dictionary = {
	"alone": "Just me", "couple": "A couple", "couple_children": "A couple with two children",
	"parent_children": "A parent with children", "three_generations": "Three generations",
}
const START_WORDS: Dictionary = {
	"alone": "The whole house to yourself, and a street full of company.",
	"couple": "Two of you, and the rest to be decided.",
	"couple_children": "Four at the table, never quite quiet.",
	"parent_children": "A small, close household.",
	"three_generations": "Someone always knows how it used to be done.",
}
const WAVE_SECONDS: float = 1.3
const MIN_FONT: int = 9

## Where the cards lie, in the fixed 1280x720 layout.
const CARD_YOU: Rect2 = Rect2(352, 66, 904, 578)
const CARD_FAMILY: Rect2 = Rect2(24, 262, 1232, 382)
const CARD_MOVE: Rect2 = Rect2(792, 92, 440, 512)
const FOOT_Y: float = 658.0


## A button whose face is drawn by whoever makes it; it asks is_on whether it
## is the chosen one, so it can never disagree with the family.
class Pick extends Button:
	var paint: Callable
	var is_on: Callable

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		clip_contents = false

	func chosen() -> bool:
		return is_on.is_valid() and bool(is_on.call())

	func _draw() -> void:
		if paint.is_valid():
			paint.call(self)


## A plain area drawn by a callable.
class Canvas extends Control:
	var paint: Callable

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if paint.is_valid():
			paint.call(self)


var _world: Dictionary = {}
var _family: Dictionary = {}
## For each member, which parts the player has set by hand ("name", "hair"),
## so that a change of man or woman only replaces what was only offered.
var _touched: Array[Dictionary] = []
var _step: int = 0
## In step two: whose card is open (0 shows the families to start from) and
## whether a new person's relation is being chosen.
var _selected: int = 0
var _adding: bool = false
var _large: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _names: Dictionary = {"female": [], "male": [], "family": []}

var _font: Font
var _bold: FontVariation
var _page: Control
var _stage: Canvas
var _picks: Array[Pick] = []
var _notes: Array[Label] = []  # labels whose text a meta callable gives
var _job_box: Control
var _job_rect: Rect2 = Rect2()
var _job_columns: int = 2
var _job_ids: Array[String] = []
var _name_edit: LineEdit
var _family_edit: LineEdit
var _age_slider: HSlider
var _time: float = 0.0
var _wave_until: float = 0.0
var _waving: int = 0
var _tween: Tween


func _init() -> void:
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_STOP


## Keeps its own layout, in the middle of a window of another shape.
func _centre() -> void:
	position = ((get_viewport().get_visible_rect().size - SCREEN) / 2.0).max(Vector2.ZERO).round()


func _ready() -> void:
	get_viewport().size_changed.connect(_centre)
	_centre()
	_font = ThemeDB.fallback_font
	_bold = FontVariation.new()
	_bold.base_font = _font
	_bold.variation_embolden = 0.7
	if not _family.is_empty():
		_build()


## Starts afresh from the ready-made family. seed_value drives "Surprise me"
## and the people offered, through this screen's own generator.
func setup(world: Dictionary, seed_value: int) -> void:
	_world = world
	_rng.seed = seed_value
	_read_names()
	set_family(Family.default_family(world))


## Shows this family instead (a copy is edited), from the first step.
func set_family(family: Dictionary) -> void:
	_family = family.duplicate(true)
	_touched.clear()
	for member: Dictionary in _family["members"]:
		_touched.append({"name": true, "hair": true})
	_step = 0
	_selected = 0
	_adding = false
	if is_inside_tree():
		_build()


## The family as it stands, with names trimmed.
func family() -> Dictionary:
	var made: Dictionary = _family.duplicate(true)
	made["family_name"] = str(made["family_name"]).strip_edges()
	for member: Dictionary in made["members"]:
		member["given_name"] = str(member["given_name"]).strip_edges()
	return made


## Larger text, to match the setting.
func set_large_text(large: bool) -> void:
	if large == _large:
		return
	_large = large
	if is_inside_tree() and not _family.is_empty():
		_build()


func current_step() -> int:
	return _step


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	if _stage != null:
		_stage.queue_redraw()


# --- Moving between steps ------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	var key: InputEventKey = event as InputEventKey
	if key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_back()
	elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		# Enter goes on to the next step, except on a button that has yet to be
		# chosen or pressed, where it does what the button says.
		var focus: Control = get_viewport().gui_get_focus_owner()
		if focus is Pick and not (focus as Pick).chosen():
			return
		if focus is Button and not (focus is Pick):
			return
		get_viewport().set_input_as_handled()
		_next()


func _next() -> void:
	if _step == 0 and not _problems_of(0).is_empty():
		_show_problem(0)
		return
	if _step >= 1:
		for index: int in _members().size():
			if not _problems_of(index).is_empty():
				_show_problem(index)
				return
	if _step == 2:
		var made: Dictionary = family()
		if Family.problems(made, _world).is_empty():
			finished.emit(made)
		return
	_step += 1
	_selected = 0
	_adding = false
	_build()


func _back() -> void:
	if _step == 1 and _adding:
		_adding = false
		_build()
		return
	if _step == 0:
		cancelled.emit()
		return
	_step -= 1
	_selected = 0
	_adding = false
	_build()


## Takes the player to the person with something to put right, and to the
## empty name if that is what it is. The words are beside the field already.
func _show_problem(index: int) -> void:
	var wanted: int = 0 if index == 0 else 1
	if _step != wanted or _selected != index or _adding:
		_step = wanted
		_selected = index
		_adding = false
		_build()
	if str(_members()[index]["given_name"]).strip_edges() == "" and _name_edit != null:
		_name_edit.grab_focus()
	elif index == 0 and str(_family["family_name"]).strip_edges() == "" and _family_edit != null:
		_family_edit.grab_focus()
	elif _age_slider != null:
		_age_slider.grab_focus()


func _members() -> Array:
	return _family["members"]


func _me() -> Dictionary:
	return _members()[_selected]


## What Family.problems() says about one person only (for the first person,
## with the family's name). The others are left out of the question.
func _problems_of(index: int) -> Array[String]:
	var asked: Dictionary = family()
	var everyone: Array = asked["members"]
	if index == 0:
		asked["members"] = [everyone[0]]
		return Family.problems(asked, _world)
	asked["members"] = [everyone[0]]
	var known: Array[String] = Family.problems(asked, _world)
	asked["members"] = [everyone[0], everyone[index]]
	var own: Array[String] = []
	for sentence: String in Family.problems(asked, _world):
		if not known.has(sentence):
			own.append(sentence)
	return own


## The problem that belongs beside the names, or "".
func _given_problem(index: int) -> String:
	return "Please type a first name." if str(_members()[index]["given_name"]).strip_edges() == "" else ""


func _family_problem() -> String:
	return "Please type a family name." if str(_family["family_name"]).strip_edges() == "" else ""


## Any other problem of this person: about their age and relation.
func _age_problem(index: int) -> String:
	var member: Dictionary = _members()[index]
	var typed: String = member["given_name"]
	if typed.strip_edges() == "":
		# A missing name has its own words; here the sentence needs a subject.
		member["given_name"] = "This person"
	var found: Array[String] = _problems_of(index)
	member["given_name"] = typed
	for sentence: String in found:
		if not sentence.contains(" name "):
			return sentence
	return ""


# --- Laying out ------------------------------------------------------------------

func _px(size: int) -> int:
	return roundi(float(size) * TextSize.factor(_large))


func _build() -> void:
	var focus_name: String = ""
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus != null and _page != null and _page.is_ancestor_of(focus):
		focus_name = str(focus.get_meta("key", ""))
	if _page != null:
		_page.hide()
		_page.queue_free()
	_picks.clear()
	_notes.clear()
	_job_box = null
	_job_ids.clear()
	_name_edit = null
	_family_edit = null
	_age_slider = null
	theme = _make_theme()
	_page = Control.new()
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	_stage = Canvas.new()
	_stage.size = SCREEN
	_stage.paint = _paint_stage
	_page.add_child(_stage)
	_build_head()
	match _step:
		0:
			_build_you()
		1:
			_build_family()
		2:
			_build_moving_in()
	_build_foot()
	_refresh()
	queue_redraw()
	_settle_focus(focus_name)
	_page.modulate.a = 0.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_page, "modulate:a", 1.0, Motion.SWAP_SECONDS).set_trans(Tween.TRANS_SINE)


func _settle_focus(last_key: String) -> void:
	# Never left on Back, where Enter would go back again instead of on.
	var key: String = "" if last_key == "back" else last_key
	for control: Node in _page.find_children("*", "Control", true, false):
		if key != "" and str(control.get_meta("key", "")) == key and (control as Control).focus_mode == Control.FOCUS_ALL:
			(control as Control).grab_focus()
			return
	if _step == 0 or (_step == 1 and _selected > 0 and not _adding):
		if _name_edit != null:
			_name_edit.grab_focus()
			_name_edit.caret_column = _name_edit.text.length()
			return
	for control: Node in _page.find_children("*", "Control", true, false):
		if str(control.get_meta("key", "")) == "next":
			(control as Control).grab_focus()


func _make_theme() -> Theme:
	var t: Theme = Look.make_theme()
	var ring: StyleBoxFlat = StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = TEAL
	ring.set_border_width_all(2)
	ring.set_corner_radius_all(9)
	ring.set_expand_margin_all(3)
	for type_name: String in ["Button", "BigButton", "BigButtonPrimary"]:
		t.set_stylebox("focus", type_name, ring)
		for color_name: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			t.set_color(color_name, type_name, INK)
	# Picture buttons: nothing round them until pointed at or chosen; the
	# chosen one is marked by its painter.
	t.set_type_variation("PickButton", "Button")
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = Color(MUSTARD, 0.0 if state == "normal" or state == "disabled" else 0.22)
		box.set_corner_radius_all(9)
		t.set_stylebox(state, "PickButton", box)
	t.set_stylebox("focus", "PickButton", ring)
	for state: String in ["normal", "focus", "read_only"]:
		var field: StyleBoxFlat = StyleBoxFlat.new()
		field.bg_color = Color.WHITE.lerp(PAPER, 0.25)
		field.border_color = TEAL if state == "focus" else PAPER_DARK.darkened(0.25)
		field.set_border_width_all(2)
		field.set_corner_radius_all(7)
		field.content_margin_left = 10
		field.content_margin_right = 10
		field.draw_center = state != "focus"
		t.set_stylebox(state, "LineEdit", field)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_selected_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(INK_SOFT, 0.7))
	t.set_color("selection_color", "LineEdit", Color(MUSTARD, 0.45))
	t.set_font_size("font_size", "LineEdit", 17)
	var track: StyleBoxFlat = StyleBoxFlat.new()
	track.bg_color = PAPER_DARK.darkened(0.08)
	track.set_corner_radius_all(4)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	var filled: StyleBoxFlat = track.duplicate()
	filled.bg_color = TEAL
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_stylebox("focus", "HSlider", ring)
	t.set_icon("grabber", "HSlider", _knob(PAPER))
	t.set_icon("grabber_highlight", "HSlider", _knob(MUSTARD))
	return TextSize.scaled_theme(t, TextSize.factor(_large))


## A round slider knob, drawn at start-up (no image files).
func _knob(color: Color) -> ImageTexture:
	var side: int = 20
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	var middle: Vector2 = Vector2(side, side) / 2.0
	for y: int in side:
		for x: int in side:
			var distance: float = Vector2(x + 0.5, y + 0.5).distance_to(middle)
			image.set_pixel(x, y, Color(TEAL_DARK if distance > side / 2.0 - 2.5 else color, clampf(side / 2.0 - distance, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


func _build_head() -> void:
	var title: Label = _label(_page, Rect2(28, 10, 460, 46), STEP_TITLES[_step], 30, INK, true)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var trail: Canvas = Canvas.new()
	trail.position = Vector2(800, 14)
	trail.size = Vector2(456, 38)
	trail.paint = _paint_trail
	_page.add_child(trail)


## The three steps along the top right: done, here, and still to come.
func _paint_trail(c: Canvas) -> void:
	var size_text: int = _px(14)
	var x: float = c.size.x
	for index: int in range(STEP_NAMES.size() - 1, -1, -1):
		var here: bool = index == _step
		var font: Font = _bold if here else _font
		var wide: float = font.get_string_size(STEP_NAMES[index], HORIZONTAL_ALIGNMENT_LEFT, -1, size_text).x
		x -= wide
		c.draw_string(font, Vector2(x, 19.0 + size_text * 0.36), STEP_NAMES[index], HORIZONTAL_ALIGNMENT_LEFT, -1, size_text, INK if index <= _step else INK_SOFT)
		var dot: Vector2 = Vector2(x - 14.0, 19.0)
		c.draw_circle(dot, 8.0, TEAL if index < _step else (MUSTARD if here else PAPER), true, -1.0, true)
		c.draw_arc(dot, 8.0, 0.0, TAU, 24, TEAL_DARK if index <= _step else INK_SOFT, 1.5, true)
		if index < _step:
			c.draw_polyline(PackedVector2Array([dot + Vector2(-3.5, 0), dot + Vector2(-1, 3), dot + Vector2(4, -3)]), PAPER, 2.0, true)
		x -= 22.0
		if index > 0:
			c.draw_line(Vector2(x - 26.0, 19.0), Vector2(x - 8.0, 19.0), Color(INK_SOFT, 0.6), 1.5)
			x -= 34.0


func _build_foot() -> void:
	var back: Button = _button("Back", Rect2(28, FOOT_Y, 120, 46), "BigButton", "back", _back)
	back.tooltip_text = "Esc"
	if _step < 2 and not _adding:
		var surprise: Button = _button("Surprise me", Rect2(162, FOOT_Y, 178, 46), "BigButton", "surprise", _surprise)
		surprise.tooltip_text = ["Make up a new person", "Make up a new family"][_step] if _selected == 0 else "Make up this person afresh"
	var next: Button = _button(["Next", "Next", "Move in"][_step], Rect2(1076, FOOT_Y, 180, 46), "BigButtonPrimary", "next", _next)
	next.tooltip_text = "Enter"
	if _step == 2:
		next.position = Vector2(CARD_MOVE.position.x + 24, CARD_MOVE.end.y - 76)
		next.size = Vector2(CARD_MOVE.size.x - 48, 54)


func _button(text: String, rect: Rect2, kind: String, key: String, on_press: Callable) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = kind
	button.text = text
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.set_meta("key", key)
	button.pressed.connect(on_press)
	_page.add_child(button)
	return button


func _label(parent: Control, rect: Rect2, text: String, size_text: int, color: Color, strong: bool = false, wrapped: bool = false) -> Label:
	var label: Label = Label.new()
	if wrapped:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_size_override("font_size", _px(size_text))
	label.add_theme_color_override("font_color", color)
	if strong:
		label.add_theme_font_override("font", _bold)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


## A label that asks for its words each time something changes.
func _live_label(rect: Rect2, words: Callable, size_text: int, color: Color) -> Label:
	var label: Label = _label(_page, rect, "", size_text, color)
	label.set_meta("words", words)
	_notes.append(label)
	return label


func _caption(at: Vector2, width: float, text: String) -> Label:
	return _label(_page, Rect2(at - Vector2(0, 4 if _large else 0), Vector2(width, 20)), text, 13, TEAL, true)


func _card(rect: Rect2) -> void:
	var card: Panel = Panel.new()
	card.position = rect.position
	card.size = rect.size
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _box(PANEL, PAPER_DARK.darkened(0.15), 1, 12, 8))
	_page.add_child(card)


static func _box(fill: Color, border: Color, width: int, radius: int, shadow: int = 0) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	if shadow > 0:
		box.shadow_color = Color(0.16, 0.11, 0.07, 0.28)
		box.shadow_size = shadow
		box.shadow_offset = Vector2(0, 2)
	return box


func _pick(rect: Rect2, key: String, tip: String, is_on: Callable, on_press: Callable, paint: Callable) -> Pick:
	var pick: Pick = Pick.new()
	pick.theme_type_variation = "PickButton"
	pick.position = rect.position
	pick.size = rect.size
	pick.tooltip_text = tip
	pick.is_on = is_on
	pick.paint = paint
	pick.set_meta("key", key)
	pick.pressed.connect(on_press)
	_page.add_child(pick)
	_picks.append(pick)
	return pick


## Brings everything on the page into line with the family.
func _refresh() -> void:
	for pick: Pick in _picks:
		pick.queue_redraw()
	if _job_box != null:
		_fill_jobs()
	for label: Label in _notes:
		label.text = str((label.get_meta("words") as Callable).call())
	if _name_edit != null and _name_edit.text != str(_me()["given_name"]):
		_name_edit.text = _me()["given_name"]
		_fit_name(_name_edit)
	if _family_edit != null and _family_edit.text != str(_family["family_name"]):
		_family_edit.text = _family["family_name"]
		_fit_name(_family_edit)
	if _age_slider != null:
		_age_slider.set_value_no_signal(float(int(_me()["age"])))


func _changed(wave: bool = true) -> void:
	if wave:
		_waving = _selected
		_wave_until = _time + WAVE_SECONDS
	_refresh()


# --- Fields shared by the main character and the family ------------------------------

func _add_name_field(rect: Rect2, given: bool) -> LineEdit:
	var edit: LineEdit = LineEdit.new()
	edit.position = rect.position
	edit.size = rect.size
	edit.max_length = Family.NAME_MAX_LENGTH
	edit.context_menu_enabled = false
	edit.select_all_on_focus = true
	edit.placeholder_text = "First name" if given else "Family name"
	edit.text = str(_me()["given_name"]) if given else str(_family["family_name"])
	edit.set_meta("key", "given" if given else "family")
	edit.text_changed.connect(_on_name_typed.bind(given))
	# Spaces round a name go as soon as the field is left.
	edit.focus_exited.connect(func() -> void:
		if edit.is_visible_in_tree():
			edit.text = edit.text.strip_edges()
			_on_name_typed(edit.text, given))
	_page.add_child(edit)
	_fit_name(edit)
	return edit


## A long name is written smaller so that all of it shows.
func _fit_name(edit: LineEdit) -> void:
	edit.add_theme_font_size_override("font_size", _fit(_font, edit.text, edit.size.x - 26.0, _px(17)))


func _on_name_typed(text: String, given: bool) -> void:
	_fit_name(_name_edit if given else _family_edit)
	if given:
		if str(_me()["given_name"]) != text:
			_touched[_selected]["name"] = true
		_me()["given_name"] = text
	else:
		_family["family_name"] = text
	for label: Label in _notes:
		label.text = str((label.get_meta("words") as Callable).call())
	for pick: Pick in _picks:
		pick.queue_redraw()


func _add_sex(rect: Rect2) -> void:
	var half: float = (rect.size.x - 6.0) / 2.0
	for index: int in 2:
		var sex: String = Family.SEXES[index]
		_pick(Rect2(rect.position + Vector2(index * (half + 6.0), 0), Vector2(half, rect.size.y)), "sex_" + sex, "",
			func() -> bool: return _me()["sex"] == sex,
			_set_sex.bind(sex),
			func(p: Pick) -> void: _paint_chip(p, _sex_word(sex, int(_me()["age"])), 14))


func _sex_word(sex: String, age: int) -> String:
	if age < Family.ADULT_AGE:
		return "Girl" if sex == "female" else "Boy"
	return "Woman" if sex == "female" else "Man"


func _set_sex(sex: String) -> void:
	var member: Dictionary = _me()
	if member["sex"] == sex:
		return
	member["sex"] = sex
	if not bool(_touched[_selected]["name"]):
		member["given_name"] = _offer_name(sex)
	if not bool(_touched[_selected]["hair"]):
		member["look"]["hair"] = _offer_hair(sex, int(member["age"]))
	_changed()


## Age: the number, a slider for getting close and - and + for getting there.
func _add_age(rect: Rect2) -> void:
	var own: bool = _selected == 0
	_age_slider = HSlider.new()
	_age_slider.min_value = Family.SELF_MIN_AGE if own else 0
	_age_slider.max_value = Family.SELF_MAX_AGE if own else Family.MEMBER_MAX_AGE
	_age_slider.step = 1
	_age_slider.position = rect.position + Vector2(76, 0)
	_age_slider.size = Vector2(rect.size.x - 76.0 - 68.0, rect.size.y)
	_age_slider.focus_mode = Control.FOCUS_ALL
	_age_slider.set_meta("key", "age")
	_age_slider.set_value_no_signal(float(int(_me()["age"])))
	_age_slider.value_changed.connect(func(value: float) -> void: _set_age(int(value)))
	var number: Label = _live_label(Rect2(rect.position, Vector2(66, rect.size.y)), func() -> String: return str(int(_me()["age"])), 22, INK)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_font_override("font", _bold)
	_page.add_child(_age_slider)
	for index: int in 2:
		var by: int = -1 if index == 0 else 1
		_pick(Rect2(rect.position + Vector2(rect.size.x - 60.0 + index * 32.0, 1), Vector2(28, rect.size.y - 2.0)), "age%d" % index,
			"A year younger" if by < 0 else "A year older", Callable(),
			func() -> void: _set_age(int(_me()["age"]) + by),
			func(p: Pick) -> void: _paint_chip(p, "–" if by < 0 else "+", 17))


func _set_age(age: int) -> void:
	var member: Dictionary = _me()
	var wanted: int = clampi(age, int(_age_slider.min_value), int(_age_slider.max_value))
	if wanted == int(member["age"]):
		return
	member["age"] = wanted
	_fit_job(member)
	_changed(false)


## Keeps the occupation if it is offered at this age, and otherwise gives the
## one that suits: school, home, retirement or the first on the list.
func _fit_job(member: Dictionary) -> void:
	var choices: Array = Family.job_choices(_world, int(member["age"]))
	for job: Dictionary in choices:
		if job["id"] == member["job_id"]:
			return
	member["job_id"] = choices[0]["id"]


func _add_skin(at: Vector2, cell: float) -> void:
	for index: int in Art.SKIN_COUNT:
		_pick(Rect2(at + Vector2(index * cell, 0), Vector2(cell - 4.0, cell - 4.0)), "skin%d" % index, Art.SKIN_WORDS[index],
			func() -> bool: return int(_me()["look"]["skin"]) == index,
			_set_look.bind("skin", index),
			func(p: Pick) -> void: _paint_swatch(p, Art.SKINS[index]))


func _add_hair_colors(at: Vector2, cell: float) -> void:
	for index: int in Art.HAIR_COLOR_COUNT:
		_pick(Rect2(at + Vector2(index * cell, 0), Vector2(cell - 4.0, cell - 4.0)), "haircolor%d" % index, Art.HAIR_COLOR_WORDS[index],
			func() -> bool: return int(_me()["look"]["hair_color"]) == index,
			_set_look.bind("hair_color", index),
			func(p: Pick) -> void: _paint_swatch(p, Art.HAIR_COLORS[index]))


func _add_hair(at: Vector2, cell: Vector2) -> void:
	for index: int in Art.HAIR_COUNT:
		_pick(Rect2(at + Vector2(index * cell.x, 0), cell - Vector2(3, 0)), "hair%d" % index, Art.HAIR_WORDS[index],
			func() -> bool: return int(_me()["look"]["hair"]) == index,
			_set_look.bind("hair", index),
			func(p: Pick) -> void:
				_paint_choice(p)
				var who: Dictionary = _subject(_me())
				who["look"]["hair"] = index
				Art.head(p, Vector2(p.size.x / 2.0, p.size.y * 0.53), minf(p.size.x * 0.31, p.size.y * 0.27), who))


func _add_clothes(at: Vector2, cell: Vector2, columns: int = 10) -> void:
	for index: int in Art.CLOTHES_COUNT:
		_pick(Rect2(at + Vector2((index % columns) * cell.x, (index / columns) * cell.y), cell - Vector2(3, 0 if columns == 10 else 3)), "clothes%d" % index, Art.CLOTHES_WORDS[index],
			func() -> bool: return int(_me()["look"]["clothes"]) == index,
			_set_look.bind("clothes", index),
			func(p: Pick) -> void:
				_paint_choice(p)
				Art.clothes_chip(p, Rect2(Vector2(4, 5), p.size - Vector2(8, 10)), _subject(_me()), index))


func _set_look(part: String, index: int) -> void:
	_me()["look"][part] = index
	if part == "hair":
		_touched[_selected]["hair"] = true
	_changed()


func _add_traits(at: Vector2, cell: Vector2, words: Dictionary) -> void:
	for index: int in Family.TRAITS.size():
		var id: String = Family.TRAITS[index]
		_pick(Rect2(at + Vector2((index % 2) * (cell.x + 6.0), (index / 2) * (cell.y + 6.0)), cell), "trait_" + id, "",
			func() -> bool: return (_me()["traits"] as Array).has(id),
			_toggle_trait.bind(id),
			func(p: Pick) -> void: _paint_worded(p, TRAIT_NAMES[id], words[id], 1))


## Traits that exclude each other swap, and a third takes the place of the
## one chosen first, so a click always does what it says.
func _toggle_trait(id: String) -> void:
	var traits: Array = _me()["traits"]
	if traits.has(id):
		traits.erase(id)
	else:
		for pair: Array in Family.OPPOSITES:
			if pair.has(id):
				traits.erase(pair[0] if pair[1] == id else pair[1])
		traits.append(id)
		while traits.size() > Family.MAX_TRAITS:
			traits.pop_front()
	_changed()


func _fill_jobs() -> void:
	var choices: Array = Family.job_choices(_world, int(_me()["age"]))
	var ids: Array[String] = []
	for job: Dictionary in choices:
		ids.append(job["id"])
	if ids == _job_ids:
		return
	_job_ids = ids
	for child: Node in _job_box.get_children():
		_picks.erase(child)
		child.queue_free()
	var rows: int = ceili(float(choices.size()) / float(_job_columns))
	var gap: float = 5.0
	var with_note: bool = _step == 0
	var tall: float = minf((_job_rect.size.y - gap * float(rows - 1)) / float(rows), 56.0 if with_note else 31.0)
	var wide: float = (_job_rect.size.x - gap * float(_job_columns - 1)) / float(_job_columns)
	for index: int in choices.size():
		var job: Dictionary = choices[index]
		var id: String = job["id"]
		var pick: Pick = _pick(Rect2(Vector2(float(index % _job_columns) * (wide + gap), float(index / _job_columns) * (tall + gap)), Vector2(wide, tall)),
			id, "" if with_note else str(job["note"]),
			func() -> bool: return _me()["job_id"] == id,
			func() -> void:
				_me()["job_id"] = id
				_changed(),
			func(p: Pick) -> void:
				if with_note:
					_paint_worded(p, job["name"], job["note"], 2)
				else:
					_paint_chip(p, job["name"], 13))
		pick.reparent(_job_box, false)


func _add_jobs(rect: Rect2, columns: int) -> void:
	_job_rect = rect
	_job_columns = columns
	_job_box = Control.new()
	_job_box.position = rect.position
	_job_box.size = rect.size
	_job_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(_job_box)


# --- Painting the choices --------------------------------------------------------------

func _paint_choice(p: Pick) -> void:
	if p.chosen():
		p.draw_style_box(_box(Color(MUSTARD, 0.35), MUSTARD.darkened(0.2), 2, 9), Rect2(Vector2.ZERO, p.size))


func _paint_swatch(p: Pick, color: Color) -> void:
	var middle: Vector2 = p.size / 2.0
	var r: float = minf(p.size.x, p.size.y) / 2.0 - 4.0
	p.draw_circle(middle, r, color, true, -1.0, true)
	p.draw_arc(middle, r, 0.0, TAU, 32, color.darkened(0.35), 1.2, true)
	if p.chosen():
		p.draw_arc(middle, r + 2.5, 0.0, TAU, 36, TEAL_DARK, 2.5, true)
		var mark: Color = Color.WHITE if color.get_luminance() < 0.55 else TEAL_DARK
		p.draw_polyline(PackedVector2Array([middle + Vector2(-0.40, 0.02) * r, middle + Vector2(-0.10, 0.34) * r, middle + Vector2(0.44, -0.32) * r]), mark, 2.5, true)


## The face of a word button: raised paper, mustard when chosen.
func _paint_plate(p: Pick) -> void:
	var on: bool = p.chosen()
	var fill: Color = MUSTARD.lightened(0.18) if on else PAPER
	if p.is_hovered() and not p.disabled:
		fill = fill.lightened(0.25)
	p.draw_style_box(_box(fill, MUSTARD.darkened(0.3) if on else PAPER_DARK.darkened(0.18), 2 if on else 1, 8), Rect2(Vector2.ZERO, p.size))


## A large tile: the chosen one keeps its paper and gains a bright edge.
func _paint_tile(p: Pick) -> void:
	var on: bool = p.chosen()
	var fill: Color = Color("#FBEBC2") if on else PAPER
	p.draw_style_box(_box(fill.lightened(0.35) if p.is_hovered() else fill, MUSTARD.darkened(0.1) if on else PAPER_DARK.darkened(0.18), 3 if on else 1, 10), Rect2(Vector2.ZERO, p.size))


func _paint_chip(p: Pick, text: String, size_text: int) -> void:
	_paint_plate(p)
	var fit: int = _fit(_font, text, p.size.x - 12.0, _px(size_text))
	p.draw_string(_font, Vector2(6, p.size.y / 2.0 + fit * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, p.size.x - 12.0, fit, INK)


## A name with a plain line or two under it.
func _paint_worded(p: Pick, title: String, words: String, lines: int) -> void:
	_paint_plate(p)
	var wide: float = p.size.x - 18.0
	var big: int = _fit(_bold, title, wide, _px(14))
	var small: int = _px(11)
	if lines == 1:
		small = _fit(_font, words, wide, _px(12))
	var used: int = 1 if lines == 1 else ceili(_font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, wide, small).y / _font.get_height(small) - 0.1)
	var leading: float = float(small) * 1.18
	var block: float = float(big) + 3.0 + leading * float(used)
	var y: float = maxf((p.size.y - block) / 2.0, 1.0) + float(big) * 0.92
	p.draw_string(_bold, Vector2(9, y), title, HORIZONTAL_ALIGNMENT_LEFT, wide, big, INK)
	var rows: Array[String] = _wrap(words, wide, small)
	for index: int in rows.size():
		p.draw_string(_font, Vector2(9, y + 2.0 + leading * float(index + 1)), rows[index], HORIZONTAL_ALIGNMENT_LEFT, -1, small, INK_SOFT)


func _wrap(text: String, wide: float, size_text: int) -> Array[String]:
	var rows: Array[String] = []
	var row: String = ""
	for word: String in text.split(" "):
		var longer: String = word if row == "" else row + " " + word
		if row != "" and _font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, size_text).x > wide:
			rows.append(row)
			row = word
		else:
			row = longer
	rows.append(row)
	return rows


## The largest size, up to wanted, at which text fits the width.
func _fit(font: Font, text: String, wide: float, wanted: int) -> int:
	var size_text: int = wanted
	while size_text > MIN_FONT and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_text).x > wide:
		size_text -= 1
	return size_text


func _subject(member: Dictionary) -> Dictionary:
	return Art.subject("", member["sex"], int(member["age"]), member["look"])


# --- Step one: you -----------------------------------------------------------------

func _build_you() -> void:
	_selected = 0
	_card(CARD_YOU)
	var x: float = CARD_YOU.position.x + 22.0
	var y: float = CARD_YOU.position.y + 14.0
	var w: float = 420.0
	_caption(Vector2(x, y), 200, "First name")
	_caption(Vector2(x + 214, y), 200, "Family name")
	_name_edit = _add_name_field(Rect2(x, y + 22, 206, 38), true)
	_family_edit = _add_name_field(Rect2(x + 214, y + 22, 206, 38), false)
	_live_label(Rect2(x, y + 60, 210, 20), _given_problem.bind(0), 12, CHERRY)
	_live_label(Rect2(x + 214, y + 60, 210, 20), _family_problem, 12, CHERRY)
	y += 84.0
	_add_sex(Rect2(x, y + 18, 160, 36))
	_caption(Vector2(x + 192, y - 4), 200, "Age")
	_add_age(Rect2(x + 178, y + 18, 242, 36))
	y += 70.0
	_caption(Vector2(x, y), w, "Hair")
	_add_hair(Vector2(x, y + 22), Vector2(52.6, 68))
	y += 95.0
	_add_hair_colors(Vector2(x, y), 42.0)
	y += 51.0
	_caption(Vector2(x, y), w, "Skin")
	_add_skin(Vector2(x, y + 22), 42.0)
	y += 74.0
	_caption(Vector2(x, y), w, "Clothes")
	_add_clothes(Vector2(x, y + 22), Vector2(84.2, 76), 5)

	x = CARD_YOU.position.x + 466.0
	w = CARD_YOU.end.x - 22.0 - x
	y = CARD_YOU.position.y + 14.0
	_caption(Vector2(x, y), w, "What are you like?  Choose up to two.")
	_add_traits(Vector2(x, y + 22), Vector2((w - 6.0) / 2.0, 46), TRAIT_WORDS)
	y += 134.0
	_caption(Vector2(x, y), w, "What do you do?")
	_add_jobs(Rect2(x, y + 22, w, CARD_YOU.end.y - 14.0 - y - 22.0), 2)


# --- Step two: the family ------------------------------------------------------------

func _build_family() -> void:
	var count: int = _members().size()
	var slot: Vector2 = Vector2(198, 188)
	var gap: float = 8.8
	for index: int in count:
		_pick(Rect2(Vector2(24.0 + float(index) * (slot.x + gap), 64), slot), "member%d" % index, "",
			func() -> bool: return _selected == index and not _adding,
			_select.bind(index),
			_paint_member.bind(index))
	if count < Family.MAX_MEMBERS:
		_pick(Rect2(Vector2(24.0 + float(count) * (slot.x + gap), 64), slot), "add", "",
			func() -> bool: return _adding,
			func() -> void:
				_adding = true
				_build(),
			_paint_add)
	_card(CARD_FAMILY)
	if _adding:
		_build_relations()
	elif _selected == 0:
		_build_starts()
	else:
		_build_member()


func _select(index: int) -> void:
	_selected = index
	_adding = false
	_build()


func _paint_member(p: Pick, index: int) -> void:
	if index >= _members().size():
		return
	var member: Dictionary = _members()[index]
	var on: bool = p.chosen()
	var wrong: bool = not _problems_of(index).is_empty()
	var edge: Color = CHERRY if wrong else (MUSTARD.darkened(0.2) if on else PAPER_DARK.darkened(0.15))
	p.draw_style_box(_box(PANEL if on else (PAPER.lightened(0.35) if p.is_hovered() else PAPER), edge, 3 if on or wrong else 1, 12, 5), Rect2(Vector2.ZERO, p.size))
	Art.portrait(p, Rect2(p.size.x / 2.0 - 54.0, 10, 108, 108), _subject(member))
	var given: String = str(member["given_name"]).strip_edges()
	var name_size: int = _fit(_bold, given, p.size.x - 20.0, _px(18))
	p.draw_string(_bold, Vector2(10, 143), given if given != "" else "No name yet", HORIZONTAL_ALIGNMENT_CENTER, p.size.x - 20.0, name_size, INK if given != "" else CHERRY)
	var line: String = "%s, %s" % [relation_word(member["role"], member["sex"], int(member["age"])), age_words(int(member["age"]))]
	p.draw_string(_font, Vector2(8, 165), line, HORIZONTAL_ALIGNMENT_CENTER, p.size.x - 16.0, _fit(_font, line, p.size.x - 16.0, _px(13)), INK_SOFT)


func _paint_add(p: Pick) -> void:
	var on: bool = p.chosen()
	p.draw_style_box(_box(Color(PANEL, 0.95 if on or p.is_hovered() else 0.62), MUSTARD.darkened(0.2) if on else Color(INK_SOFT, 0.0), 3 if on else 0, 12), Rect2(Vector2.ZERO, p.size))
	if not on:
		var corners: Array[Vector2] = [Vector2(4, 4), Vector2(p.size.x - 4, 4), p.size - Vector2(4, 4), Vector2(4, p.size.y - 4)]
		for index: int in 4:
			p.draw_dashed_line(corners[index], corners[(index + 1) % 4], Color(INK_SOFT, 0.7), 1.5, 7.0)
	var middle: Vector2 = Vector2(p.size.x / 2.0, 74)
	p.draw_circle(middle, 28.0, TEAL, true, -1.0, true)
	p.draw_line(middle - Vector2(12, 0), middle + Vector2(12, 0), PAPER, 4.0, true)
	p.draw_line(middle - Vector2(0, 12), middle + Vector2(0, 12), PAPER, 4.0, true)
	p.draw_string(_bold, Vector2(8, 138), "Add someone", HORIZONTAL_ALIGNMENT_CENTER, p.size.x - 16.0, _px(16), INK)


## What someone is to the player, in a word.
static func relation_word(role: String, sex: String, age: int) -> String:
	var female: bool = sex == "female"
	match role:
		"self":
			return "You"
		"spouse":
			return "Your wife" if female else "Your husband"
		"child":
			return "Your daughter" if female else "Your son"
		"parent":
			return "Your mother" if female else "Your father"
		"sibling":
			return "Your sister" if female else "Your brother"
		"relative":
			return "Your relative"
	return "Your friend" if age >= Family.ADULT_AGE else "A friend"


static func age_words(age: int) -> String:
	return "a baby" if age == 0 else str(age)


## The families to start from, each a small group picture.
func _build_starts() -> void:
	var x: float = CARD_FAMILY.position.x + 22.0
	var y: float = CARD_FAMILY.position.y + 16.0
	_caption(Vector2(x, y), 900, "Start from a household, or add people one at a time")
	var gap: float = 10.0
	var wide: float = (CARD_FAMILY.size.x - 44.0 - gap * 4.0) / 5.0
	for index: int in STARTS.size():
		var id: String = STARTS[index]
		_pick(Rect2(x + float(index) * (wide + gap), y + 32.0, wide, CARD_FAMILY.size.y - 68.0), "start_" + id, "",
			func() -> bool: return _shape_of_family() == id,
			func() -> void:
				# The one already chosen stays as the player has made it.
				if _shape_of_family() != id:
					_use_start(id),
			_paint_start.bind(id))


## Which of the ready-made shapes the family has now, or "".
func _shape_of_family() -> String:
	var roles: Array[String] = []
	for member: Dictionary in _members():
		roles.append(member["role"])
	roles.sort()
	for id: String in STARTS:
		var wanted: Array[String] = _start_roles(id)
		wanted.append("self")
		wanted.sort()
		if wanted == roles:
			return id
	return ""


func _start_roles(id: String) -> Array[String]:
	match id:
		"couple":
			return ["spouse"]
		"couple_children":
			return ["spouse", "child", "child"]
		"parent_children":
			return ["child", "child"]
		"three_generations":
			if int(_members()[0]["age"]) >= 58:
				return ["spouse", "child", "relative"]
			return ["spouse", "child", "child", "parent"]
	return []


func _paint_start(p: Pick, id: String) -> void:
	_paint_tile(p)
	var ground: float = p.size.y - 92.0
	p.draw_colored_polygon(Art._oval(Vector2(p.size.x / 2.0, ground), Vector2(p.size.x * 0.44, 12), 48), Color(WorldView.COLOR_LAWN, 0.9))
	# You as you are, with stand-ins for the people the tile would add.
	var mine: Dictionary = _subject(_members()[0])
	var skin: int = int(mine["look"]["skin"])
	var hair_color: int = int(mine["look"]["hair_color"])
	var group: Array[Dictionary] = [mine]
	var grown: bool = int(mine["age"]) >= 58
	var children: int = 0
	for role: String in _start_roles(id):
		match role:
			"spouse":
				var man: bool = mine["sex"] == "female"
				group.append(Art.subject("", "male" if man else "female", int(mine["age"]), {"skin": skin, "hair": 3 if man else 4, "hair_color": 2, "clothes": 0}))
			"parent":
				group.append(Art.subject("", "female", 68, {"skin": skin, "hair": 7, "hair_color": 6, "clothes": 4}))
			_:
				var boy: bool = children % 2 == 0
				group.append(Art.subject("", "male" if boy else "female", (7 if boy else 10) + (25 if grown and role == "child" else 0), {"skin": skin, "hair": 0 if boy else 6, "hair_color": hair_color, "clothes": 1 if boy else 6}))
				children += 1
	var count: int = group.size()
	_draw_group(p, group, Vector2(p.size.x / 2.0, ground + 2.0), [186.0, 186.0, 168.0, 148.0, 138.0][count - 1], [0.0, 68.0, 60.0, 50.0, 42.0][count - 1])
	var title: String = START_NAMES[id]
	p.draw_string(_bold, Vector2(8, ground + 34.0), title, HORIZONTAL_ALIGNMENT_CENTER, p.size.x - 16.0, _fit(_bold, title, p.size.x - 16.0, _px(15)), INK)
	var rows: Array[String] = _wrap(START_WORDS[id], p.size.x - 28.0, _px(12))
	for index: int in rows.size():
		p.draw_string(_font, Vector2(14, ground + 53.0 + float(index) * _px(12) * 1.25), rows[index], HORIZONTAL_ALIGNMENT_CENTER, p.size.x - 28.0, _px(12), INK_SOFT)


## People side by side, small ones a step in front.
func _draw_group(c: CanvasItem, group: Array[Dictionary], at: Vector2, tall: float, spacing: float, breathe: float = 0.0, waving: int = -1) -> void:
	var order: Array[int] = []
	for index: int in group.size():
		if int(group[index]["age"]) >= 13:
			order.append(index)
	for index: int in group.size():
		if int(group[index]["age"]) < 13:
			order.append(index)
	for index: int in order:
		var young: bool = int(group[index]["age"]) < 13
		var x: float = at.x + (float(index) - float(group.size() - 1) / 2.0) * spacing
		var pose: String = "wave" if index == waving else "stand"
		var phase: float = breathe * 9.0 if index == waving else (breathe * 1.8 + float(index) * 1.3 if breathe > 0.0 else 0.0)
		Art.figure(c, Vector2(x, at.y + (tall * 0.06 if young else 0.0)), tall, group[index], pose, phase)


func _use_start(id: String) -> void:
	var mine: Dictionary = _members()[0]
	_family["members"] = [mine]
	_touched = [_touched[0]]
	var children: int = 0
	for role: String in _start_roles(id):
		_append_member(role)
		if role == "child":
			children += 1
	if children == 2:
		# Brothers and sisters, one of each, a few years apart.
		var kids: Array[Dictionary] = []
		for member: Dictionary in _members():
			if member["role"] == "child":
				kids.append(member)
		kids[1]["sex"] = "male" if kids[0]["sex"] == "female" else "female"
		kids[1]["given_name"] = _offer_name(kids[1]["sex"])
		kids[1]["look"]["hair"] = _offer_hair(kids[1]["sex"], int(kids[1]["age"]))
	_changed(false)
	_build()


func _build_relations() -> void:
	var x: float = CARD_FAMILY.position.x + 22.0
	var y: float = CARD_FAMILY.position.y + 16.0
	_caption(Vector2(x, y), 900, "Who are they to you?")
	var gap: float = 10.0
	var wide: float = (CARD_FAMILY.size.x - 44.0 - gap * 5.0) / 6.0
	for index: int in ROLE_CHOICES.size():
		var role: String = ROLE_CHOICES[index]
		_pick(Rect2(x + float(index) * (wide + gap), y + 32.0, wide, CARD_FAMILY.size.y - 68.0), "role_" + role, "", Callable(),
			_add_member.bind(role),
			_paint_relation.bind(role, index))


func _paint_relation(p: Pick, role: String, index: int) -> void:
	_paint_tile(p)
	var ground: float = p.size.y - 62.0
	p.draw_colored_polygon(Art._oval(Vector2(p.size.x / 2.0, ground), Vector2(p.size.x * 0.40, 11)), Color(WorldView.COLOR_LAWN, 0.9))
	var mine: Dictionary = _subject(_members()[0])
	var plans: Array = [
		["male" if mine["sex"] == "female" else "female", 35, 3 if mine["sex"] == "female" else 4], ["male", 8, 5], ["female", 67, 7],
		["female", 30, 2], ["male", 58, 1], ["female", 34, 5],
	]
	var plan: Array = plans[index]
	var kin: bool = role == "child" or role == "parent" or role == "sibling" or role == "relative"
	var other: Dictionary = Art.subject("", plan[0], int(plan[1]), {
		"skin": mine["look"]["skin"] if kin else [1, 0, 0, 0, 0, 4][index], "hair": plan[2],
		"hair_color": [2, mine["look"]["hair_color"], 6, mine["look"]["hair_color"], 6, 1][index], "clothes": [2, 1, 4, 6, 7, 3][index],
	})
	Art.figure(p, Vector2(p.size.x / 2.0, ground + 2.0), 190.0, other)
	p.draw_string(_bold, Vector2(8, ground + 38.0), ROLE_NAMES[role], HORIZONTAL_ALIGNMENT_CENTER, p.size.x - 16.0, _fit(_bold, ROLE_NAMES[role], p.size.x - 16.0, _px(16)), INK)


func _add_member(role: String) -> void:
	_append_member(role)
	_selected = _members().size() - 1
	_adding = false
	_build()
	_changed()


func _build_member() -> void:
	var index: int = _selected
	var x: float = CARD_FAMILY.position.x + 22.0
	var y: float = CARD_FAMILY.position.y + 12.0
	_caption(Vector2(x, y), 200, "First name")
	_name_edit = _add_name_field(Rect2(x, y + 21, 206, 36), true)
	_live_label(Rect2(x, y + 57, 230, 20), _given_problem.bind(index), 12, CHERRY)
	_add_sex(Rect2(x + 226, y + 21, 146, 36))
	_caption(Vector2(x + 402, y), 100, "Age")
	_add_age(Rect2(x + 388, y + 21, 240, 36))
	_live_label(Rect2(x + 226, y + 57, 800, 20), _age_problem.bind(index), 12, CHERRY)
	_caption(Vector2(x + 648, y), 300, "They are your")
	for role_index: int in ROLE_CHOICES.size():
		var role: String = ROLE_CHOICES[role_index]
		_pick(Rect2(x + 648 + float(role_index) * 91.0, y + 21, 86, 36), "relation_" + role, "",
			func() -> bool: return _me()["role"] == role,
			_set_role.bind(role),
			func(p: Pick) -> void: _paint_chip(p, _role_chip(role), 13))
	y += 80.0
	_caption(Vector2(x, y), 200, "Hair")
	_add_hair(Vector2(x, y + 20), Vector2(50, 62))
	_add_hair_colors(Vector2(x, y + 86), 38.0)
	var x2: float = x + 424.0
	_caption(Vector2(x2, y), 200, "Clothes")
	_add_clothes(Vector2(x2, y + 20), Vector2(39.5, 56))
	_caption(Vector2(x2, y + 82), 60, "Skin")
	_add_skin(Vector2(x2 + 54, y + 86), 38.0)
	var x3: float = x + 842.0
	var w3: float = CARD_FAMILY.end.x - 22.0 - x3
	_caption(Vector2(x3, y), w3, "What are they like?")
	_add_traits(Vector2(x3, y + 20), Vector2((w3 - 6.0) / 2.0, 48), TRAIT_WORDS_OTHER)
	y += 130.0
	_caption(Vector2(x, y), 130, "What they do")
	_live_label(Rect2(x + 124, y - (4 if _large else 0), 700, 20), _job_note, 13, INK_SOFT)
	_add_jobs(Rect2(x, y + 22, CARD_FAMILY.size.x - 44.0, CARD_FAMILY.end.y - 12.0 - y - 22.0), 5)
	var remove: Button = _button("Remove", Rect2(CARD_FAMILY.position.x + 330, FOOT_Y, 240, 46), "BigButton", "remove", _remove_member)
	var given: String = str(_me()["given_name"]).strip_edges()
	remove.tooltip_text = "They will not be part of the family"
	remove.add_theme_color_override("font_color", CHERRY)
	remove.text = "Remove " + (given if given != "" else "them")
	remove.clip_text = true
	remove.add_theme_font_size_override("font_size", _fit(_font, remove.text, 200.0, _px(16)))
	_name_edit.text_changed.connect(func(text: String) -> void:
		remove.text = "Remove " + (text.strip_edges() if text.strip_edges() != "" else "them")
		remove.add_theme_font_size_override("font_size", _fit(_font, remove.text, 200.0, _px(16))))


func _job_note() -> String:
	for job: Dictionary in Family.job_choices(_world, int(_me()["age"])):
		if job["id"] == _me()["job_id"]:
			return job["note"]
	return ""


func _role_chip(role: String) -> String:
	var word: String = relation_word(role, _me()["sex"], Family.ADULT_AGE).trim_prefix("Your ")
	return word


func _set_role(role: String) -> void:
	_me()["role"] = role
	_changed()


func _remove_member() -> void:
	if _selected <= 0:
		return
	_members().remove_at(_selected)
	_touched.remove_at(_selected)
	_selected = mini(_selected, _members().size() - 1)
	_build()


# --- Making people up ---------------------------------------------------------------

func _read_names() -> void:
	_names = {"female": [], "male": [], "family": []}
	var pool: Variant = DataFiles.read_json(DataFiles.data_root().path_join(NAMES_PATH))
	if typeof(pool) != TYPE_DICTIONARY:
		return
	for record: Dictionary in pool["records"]:
		for given: String in record["names"]:
			if record["part"] == "family":
				(_names["family"] as Array).append(given)
			else:
				(_names[Art.sex_for_name(given)] as Array).append(given)


func _one_of(choices: Array) -> Variant:
	return choices[_rng.randi_range(0, choices.size() - 1)]


## A first name from the game's own list that nobody in the family has.
func _offer_name(sex: String) -> String:
	var taken: Array[String] = []
	for member: Dictionary in _members():
		taken.append(str(member["given_name"]))
	var free: Array = (_names[sex] as Array).filter(func(given: String) -> bool: return not taken.has(given))
	return str(_one_of(free)) if not free.is_empty() else ("Helen" if sex == "female" else "Walter")


func _offer_hair(sex: String, age: int) -> int:
	if sex == "male":
		return int(_one_of(Art.HAIR_BOY if age < 14 else Art.HAIR_MALE))
	return int(_one_of(Art.HAIR_GIRL if age < 14 else Art.HAIR_FEMALE))


func _offer_traits() -> Array:
	var traits: Array = []
	var pair_one: Array = Family.OPPOSITES[0]
	var pair_two: Array = Family.OPPOSITES[1]
	if _rng.randf() < 0.65:
		traits.append(_one_of(pair_one))
	if _rng.randf() < 0.55:
		# More warm people than prickly ones.
		traits.append(pair_two[0] if _rng.randf() < 0.7 else pair_two[1])
	return traits


func _offer_job(age: int) -> String:
	var choices: Array = Family.job_choices(_world, age)
	if age >= 65:
		for job: Dictionary in choices:
			if job["id"] == "job_retired":
				return job["id"]
	var ids: Array = []
	for job: Dictionary in choices:
		if job["id"] != "job_retired" and job["id"] != "job_none":
			ids.append(job["id"])
	return str(_one_of(ids)) if not ids.is_empty() else str(choices[0]["id"])


func _hair_color_for(age: int, like: int) -> int:
	if age >= 62 and _rng.randf() < 0.8:
		return 6
	return like if like >= 0 and like != 6 else _rng.randi_range(0, 5)


## Someone new with sensible beginnings: an age that suits what they are to
## the player, and for blood relations a likeness.
func _make_member(role: String) -> Dictionary:
	var mine: Dictionary = _members()[0]
	var own_age: int = int(mine["age"])
	var sex: String = str(_one_of(Family.SEXES))
	var age: int = own_age
	match role:
		"spouse":
			sex = "male" if mine["sex"] == "female" else "female"
			age = clampi(own_age + _rng.randi_range(-3, 3), 18, 80)
		"child":
			var oldest: int = own_age - 24 if own_age <= 42 else own_age - 28
			for member: Dictionary in _members():
				if member["role"] == "child":
					oldest = mini(oldest, int(member["age"]) - _rng.randi_range(2, 4))
			age = clampi(oldest, 0, maxi(own_age - 18, 0))
		"parent":
			age = clampi(own_age + _rng.randi_range(23, 29), own_age + 1, 88)
		"sibling":
			age = maxi(own_age + _rng.randi_range(-5, 5), 18)
		"relative":
			age = own_age - 52 + _rng.randi_range(-2, 2) if own_age >= 58 else clampi(own_age + _rng.randi_range(14, 24), 18, 80)
		"friend":
			age = clampi(own_age + _rng.randi_range(-4, 4), 18, 80)
	var kin: bool = role == "child" or role == "parent" or role == "sibling" or role == "relative"
	var clothes: int = _rng.randi_range(0, Art.CLOTHES_COUNT - 1)
	for attempt: int in 8:
		if _members().any(func(other: Dictionary) -> bool: return int(other["look"]["clothes"]) == clothes):
			clothes = _rng.randi_range(0, Art.CLOTHES_COUNT - 1)
	return {
		"given_name": _offer_name(sex), "role": role, "sex": sex, "age": age, "job_id": _offer_job(age), "traits": _offer_traits(),
		"look": {
			"skin": int(mine["look"]["skin"]) if kin or role == "spouse" else _rng.randi_range(0, Art.SKIN_COUNT - 1),
			"hair": _offer_hair(sex, age),
			"hair_color": _hair_color_for(age, int(mine["look"]["hair_color"]) if kin else -1),
			"clothes": clothes,
		},
	}


func _append_member(role: String) -> void:
	if _members().size() >= Family.MAX_MEMBERS:
		return
	_members().append(_make_member(role))
	_touched.append({"name": false, "hair": false})


func _surprise() -> void:
	if _step == 0:
		_surprise_me()
		_changed()
	elif _selected == 0:
		_use_start(STARTS[_rng.randi_range(0, STARTS.size() - 1)])
	else:
		var role: String = _me()["role"]
		var fresh: Dictionary = _make_member(role)
		_members()[_selected] = fresh
		_touched[_selected] = {"name": false, "hair": false}
		_build()
		_changed()


## A whole new main character. The age still suits the children and parents
## already in the family, and blood relations keep their likeness.
func _surprise_me() -> void:
	var youngest: int = 21
	var oldest: int = 66
	for member: Dictionary in _members():
		if member["role"] == "child":
			youngest = maxi(youngest, mini(int(member["age"]) + 20, Family.SELF_MAX_AGE))
		elif member["role"] == "parent":
			oldest = mini(oldest, maxi(int(member["age"]) - 18, 18))
	var age: int = _rng.randi_range(mini(youngest, oldest), maxi(youngest, oldest))
	if _members().size() > 1:
		# Stay near the family's ages: a partner of 36 suggests thirties.
		age = clampi(int(_members()[0]["age"]) + _rng.randi_range(-6, 6), mini(youngest, oldest), maxi(youngest, oldest))
	var sex: String = str(_one_of(Family.SEXES))
	var skin: int = _rng.randi_range(0, Art.SKIN_COUNT - 1)
	for index: int in range(1, _members().size()):
		if ["child", "parent", "sibling", "relative"].has(_members()[index]["role"]):
			_members()[index]["look"]["skin"] = skin
	_members()[0] = {
		"given_name": _offer_name(sex), "role": "self", "sex": sex, "age": age, "job_id": _offer_job(age), "traits": _offer_traits(),
		"look": {
			"skin": skin, "hair": _offer_hair(sex, age), "hair_color": _hair_color_for(age, -1),
			"clothes": _rng.randi_range(0, Art.CLOTHES_COUNT - 1),
		},
	}
	_touched[0] = {"name": false, "hair": false}
	_family["family_name"] = str(_one_of(_names["family"])) if not (_names["family"] as Array).is_empty() else _family["family_name"]


# --- Step three: moving in --------------------------------------------------------------

func _build_moving_in() -> void:
	_card(CARD_MOVE)
	var x: float = CARD_MOVE.position.x + 28.0
	var w: float = CARD_MOVE.size.x - 56.0
	var y: float = CARD_MOVE.position.y + 20.0
	_label(_page, Rect2(x, y, w, 24), _start_date_words(), 14, TEAL, true)
	var title: Label = _label(_page, Rect2(x, y + 22, w, 42), HOME_LABEL, 30, INK, true)
	title.clip_text = true
	var story: Label = _label(_page, Rect2(x, y + 78, w, 210), opening_words(family()), 17, INK, false, true)
	story.add_theme_constant_override("line_spacing", 4)
	var honest: Label = _label(_page, Rect2(x, CARD_MOVE.end.y - 160, w, 66),
		"The street and its houses are taken from the 1951 map. The people are invented, and so are the houses' colors and details.", 12, INK_SOFT, false, true)
	honest.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM


func _start_date_words() -> String:
	var start: int = int(SimDate.parse_iso(_world["scenario"]["start_date"]))
	var day: Dictionary = SimDate.from_day_index(start)
	return "%s, %d %s %d" % [SimDate.weekday_name(start), int(day["day"]), Describe.MONTH_NAMES[int(day["month"]) - 1], int(day["year"])]


## The opening, in two or three sentences that fit who is there.
static func opening_words(made: Dictionary) -> String:
	var others: Array = (made["members"] as Array).slice(1)
	var mine: String = made["members"][0]["given_name"]
	var children: Array[String] = []
	var grown: Array[String] = []
	for member: Dictionary in others:
		if int(member["age"]) < 13 and int(member["age"]) >= 3:
			children.append(member["given_name"])
		elif int(member["age"]) >= 13:
			grown.append(member["given_name"])
	var first: String = "The last boxes are still on the walk, and the key to No. 62 is in your pocket."
	var second: String = "The house is quiet, %s, and all yours." % mine
	if children.size() >= 2:
		second = "%s and %s have already argued over the bedrooms." % [children[0], children[1]]
	elif children.size() == 1:
		second = "%s has already run through every room twice." % children[0]
	elif not grown.is_empty():
		second = "%s is looking for the kettle." % grown[0]
	elif not others.is_empty():
		second = "%s has slept through the whole thing." % others[0]["given_name"]
	return "%s %s\n\nNobody on Maynard Street knows you yet. That starts this morning." % [first, second]


# --- The picture behind --------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(-BEYOND, -BEYOND, SCREEN.x + 2.0 * BEYOND, BEYOND + 1.0), Color("#CFE3E6"))
	_gradient(0.0, SCREEN.y, Color("#CFE3E6"), Color("#F5E6C8"))
	draw_circle(Vector2(196, 150), 118.0, Color(1.0, 0.95, 0.78, 0.35), true, -1.0, true)
	draw_circle(Vector2(196, 150), 74.0, Color(1.0, 0.95, 0.78, 0.45), true, -1.0, true)
	for cloud: Array in [[120.0, 118.0, 1.0], [560.0, 40.0, 0.8], [1080.0, 92.0, 1.1]]:
		for puff: Array in [[-34.0, 4.0, 20.0], [0.0, -6.0, 28.0], [34.0, 3.0, 22.0], [58.0, 9.0, 13.0]]:
			draw_circle(Vector2(float(cloud[0]) + float(puff[0]) * float(cloud[2]), float(cloud[1]) + float(puff[1])), float(puff[2]) * float(cloud[2]), Color(1, 1, 1, 0.55), true, -1.0, true)
	if _step == 2:
		_draw_street()
		_draw_home()
		return
	# Steps one and two: a lawn and a walk to stand on, with the neighborhood
	# a pale shape behind.
	var ground: float = 560.0 if _step == 0 else 236.0
	for house: Array in [[-30.0, 150.0, 120.0], [160.0, 126.0, 96.0], [320.0, 160.0, 132.0], [700.0, 140.0, 110.0], [900.0, 160.0, 126.0], [1110.0, 150.0, 104.0]]:
		_draw_far_house(float(house[0]), ground, float(house[1]), float(house[2]))
	draw_rect(Rect2(-BEYOND, ground, SCREEN.x + 2.0 * BEYOND, SCREEN.y - ground + BEYOND), WorldView.COLOR_LAWN)
	_gradient(ground, ground + 26.0, Color(WorldView.COLOR_GRASS_DARK, 0.55), Color(WorldView.COLOR_GRASS_DARK, 0.0))
	if _step == 0:
		draw_rect(Rect2(-BEYOND, 600, SCREEN.x + 2.0 * BEYOND, 34), WorldView.COLOR_SIDEWALK)
		draw_line(Vector2(-BEYOND, 634), Vector2(SCREEN.x + BEYOND, 634), WorldView.COLOR_SIDEWALK.darkened(0.2), 2.0)


func _gradient(top: float, bottom: float, from: Color, to: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(-BEYOND, top), Vector2(SCREEN.x + BEYOND, top), Vector2(SCREEN.x + BEYOND, bottom), Vector2(-BEYOND, bottom)]), PackedColorArray([from, from, to, to]))


func _draw_far_house(x: float, ground: float, wide: float, tall: float) -> void:
	var pale: Color = Color("#D9D8C6")
	draw_rect(Rect2(x, ground - tall, wide, tall), pale)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 8, ground - tall), Vector2(x + wide / 2.0, ground - tall - wide * 0.38), Vector2(x + wide + 8, ground - tall)]), pale.darkened(0.09))
	for row: int in 2:
		for column: int in 2:
			draw_rect(Rect2(x + wide * (0.2 + 0.42 * float(column)), ground - tall + 14.0 + float(row) * maxf(46.0, tall * 0.42), wide * 0.17, 24), pale.lightened(0.35))


func _paint_stage(c: Canvas) -> void:
	var waving: bool = _time < _wave_until
	match _step:
		0:
			var who: Dictionary = _subject(_members()[0])
			var feet: Vector2 = Vector2(178, 618)
			c.draw_colored_polygon(Art._oval(feet + Vector2(6, 3), Vector2(74, 11)), Color(0.15, 0.15, 0.10, 0.20))
			Art.figure(c, feet, 468.0, who, "wave" if waving else "stand", _time * 9.0 if waving else _time * 1.8)
		2:
			var group: Array[Dictionary] = []
			for member: Dictionary in _members():
				group.append(_subject(member))
			var spacing: float = minf(98.0, 530.0 / float(group.size()))
			# Clear of the Back button however many there are.
			var middle: Vector2 = Vector2(maxf(392.0, 204.0 + spacing * float(group.size() - 1) / 2.0), 664)
			for index: int in group.size():
				c.draw_colored_polygon(Art._oval(middle + Vector2((float(index) - float(group.size() - 1) / 2.0) * spacing + 4.0, 3.0), Vector2(36, 7)), Color(0.15, 0.15, 0.10, 0.18))
			_draw_group(c, group, middle, 232.0, spacing, maxf(_time, 0.01), 0 if fmod(_time, 6.0) < 1.6 else -1)


# --- No. 62, seen from the street ------------------------------------------------------------
# As the map records it (two stories, frame, a porch at the front, and the
# width of its footprint); siding, roof, shutters and curtains are the same
# invented ones the street draws for this building.

const HOUSE_GROUND: float = 566.0
const HOUSE_LEFT: float = 212.0
const FOOT_PX: float = 14.6


func _draw_street() -> void:
	for house: Array in [[-60.0, 190.0, 190.0], [610.0, 170.0, 200.0], [820.0, 200.0, 170.0], [1060.0, 180.0, 210.0]]:
		_draw_far_house(float(house[0]), HOUSE_GROUND - 6.0, float(house[1]), float(house[2]))
	draw_rect(Rect2(-BEYOND, HOUSE_GROUND - 6.0, SCREEN.x + 2.0 * BEYOND, SCREEN.y - HOUSE_GROUND + 6.0), WorldView.COLOR_LAWN)
	_gradient(HOUSE_GROUND - 6.0, HOUSE_GROUND + 26.0, Color(WorldView.COLOR_GRASS_DARK, 0.6), Color(WorldView.COLOR_GRASS_DARK, 0.0))
	draw_rect(Rect2(-BEYOND, 642, SCREEN.x + 2.0 * BEYOND, 40), WorldView.COLOR_SIDEWALK)
	for joint: int in range(-14, 28):
		draw_line(Vector2(float(joint) * 96.0 + 20.0, 642), Vector2(float(joint) * 96.0 + 6.0, 682), WorldView.COLOR_SIDEWALK.darkened(0.12), 1.0)
	draw_rect(Rect2(-BEYOND, 682, SCREEN.x + 2.0 * BEYOND, 6), WorldView.COLOR_SIDEWALK.darkened(0.25))
	draw_rect(Rect2(-BEYOND, 688, SCREEN.x + 2.0 * BEYOND, SCREEN.y - 688.0 + BEYOND), Color("#8C8A86"))


func _home_building() -> Dictionary:
	if _world.get("area") != null:
		var buildings: Dictionary = _world["area"].buildings
		for id: String in buildings:
			if str(buildings[id].get("label", "")) == HOME_LABEL:
				return buildings[id]
	return {}


func _e(u: float, z: float) -> Vector2:
	return Vector2(HOUSE_LEFT + u * FOOT_PX, HOUSE_GROUND - z * FOOT_PX)


func _quad(u0: float, z0: float, u1: float, z1: float, color: Color) -> void:
	draw_rect(Rect2(_e(u0, z1), _e(u1, z0) - _e(u0, z1)), color)


func _draw_home() -> void:
	var building: Dictionary = _home_building()
	var id: String = str(building.get("id", "home"))
	var stories: int = maxi(1, int(building.get("stories", 2)))
	var width: float = 23.0
	if building.has("footprint"):
		var low: float = INF
		var high: float = -INF
		for point: Array in building["footprint"]:
			low = minf(low, float(point[0]))
			high = maxf(high, float(point[0]))
		width = clampf((high - low) / 12.0, 16.0, 30.0)
	var wall: float = float(stories) * 10.0
	var rise: float = width * 0.38
	var siding: Color = WorldView.SIDING[absi(id.hash()) % WorldView.SIDING.size()]
	var roof: Color = WorldView.ROOFS[absi((id + "roof").hash()) % WorldView.ROOFS.size()]
	var door: Color = WorldView.DOORS[absi((id + "door").hash()) % WorldView.DOORS.size()]
	# The same draws, in the same order, as the street makes for this ID.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = (id + ":style").hash()
	var shutter: Color = WorldView.SHUTTERS[rng.randi_range(0, WorldView.SHUTTERS.size() - 1)]
	var curtain: Color = WorldView.CURTAINS[rng.randi_range(0, WorldView.CURTAINS.size() - 1)]
	var trim: Color = WorldView.COLOR_TRIM
	var door_at: float = width * 0.5

	_draw_tree(Vector2(HOUSE_LEFT - 104.0, HOUSE_GROUND + 6.0), 2.7)
	# The walk from the door to the street.
	draw_colored_polygon(PackedVector2Array([_e(door_at - 2.0, 0.0), _e(door_at + 2.0, 0.0), Vector2(_e(door_at + 3.2, 0).x, 642), Vector2(_e(door_at - 3.2, 0).x, 642)]), WorldView.COLOR_PATH)
	# Chimney, wall, gable.
	_quad(width * 0.68, wall + rise * 0.3, width * 0.68 + 2.2, wall + rise * 0.3 + 6.0, Color(0.62, 0.36, 0.30))
	_quad(width * 0.68 - 0.3, wall + rise * 0.3 + 5.5, width * 0.68 + 2.5, wall + rise * 0.3 + 6.3, Color(0.50, 0.30, 0.26))
	draw_colored_polygon(PackedVector2Array([_e(0, 0), _e(width, 0), _e(width, wall), _e(width / 2.0, wall + rise), _e(0, wall)]), siding)
	var z: float = 1.4
	while z < wall + rise - 0.5:
		var inset: float = 0.0 if z <= wall else (z - wall) / rise * width / 2.0
		draw_line(_e(inset, z), _e(width - inset, z), siding.darkened(0.09), 1.0)
		z += 0.75
	_quad(0.0, 0.0, width, 1.3, Color(0.66, 0.64, 0.60))
	for corner: float in [0.0, width - 0.6]:
		_quad(corner, 1.3, corner + 0.6, wall, trim)
	for side: float in [-1.0, 1.0]:
		var over: float = 1.8
		var eave: Vector2 = _e(width / 2.0 + side * (width / 2.0 + over), wall - over * rise / (width / 2.0))
		var ridge: Vector2 = _e(width / 2.0, wall + rise)
		draw_colored_polygon(PackedVector2Array([ridge + Vector2(0, -20), eave + Vector2(side * 9.0, -11), eave + Vector2(0, 7), ridge + Vector2(0, 4)]), roof)
		draw_line(ridge + Vector2(0, 4), eave + Vector2(0, 7), trim, 5.0, true)
		draw_line(ridge + Vector2(0, -20), eave + Vector2(side * 9.0, -11), roof.darkened(0.3), 1.5, true)
	_window(width / 2.0, 1.3, wall + rise * 0.20, wall + rise * 0.20 + 3.4, shutter, curtain, false)
	for story: int in stories:
		for at: float in ([0.2, 0.8] if story == 0 else [0.2, 0.5, 0.8]):
			_window(width * at, 1.6, float(story) * 10.0 + 3.4, float(story) * 10.0 + 7.6, shutter, curtain, story > 0)
	# The door, standing open a little on a warm hall.
	_quad(door_at - 1.8, 0.0, door_at + 1.8, 7.2, trim)
	_quad(door_at - 1.5, 0.0, door_at + 1.5, 6.9, Color("#F2C77A"))
	draw_colored_polygon(PackedVector2Array([_e(door_at - 1.5, 0.0), _e(door_at + 0.7, -0.15), _e(door_at + 0.7, 7.1), _e(door_at - 1.5, 6.9)]), door)
	draw_colored_polygon(PackedVector2Array([_e(door_at - 1.0, 3.9), _e(door_at + 0.3, 3.8), _e(door_at + 0.3, 6.3), _e(door_at - 1.0, 6.2)]), WorldView.COLOR_GLASS)
	if building.is_empty() or WorldView.has_porch(building):
		var post_color: Color = trim
		for step: int in 3:
			_quad(door_at - 2.8 - float(step) * 0.2, -0.2 - float(step) * 0.35, door_at + 2.8 + float(step) * 0.2, 0.25 - float(step) * 0.35, Color(0.74, 0.72, 0.67).darkened(0.05 * float(step)))
		draw_colored_polygon(PackedVector2Array([_e(-1.0, 8.6), _e(width + 1.0, 8.6), _e(width + 0.1, 10.4), _e(-0.1, 10.4)]), roof.lightened(0.08))
		_quad(-1.0, 8.1, width + 1.0, 8.7, trim)
		for post: float in [0.1, door_at - 3.2, door_at + 3.2, width - 0.1]:
			_quad(post - 0.28, 0.6, post + 0.28, 8.1, post_color)
		for rail: Array in [[0.1, door_at - 3.2], [door_at + 3.2, width - 0.1]]:
			_quad(float(rail[0]), 3.2, float(rail[1]), 3.55, trim)
			var baluster: float = float(rail[0]) + 0.7
			while baluster < float(rail[1]) - 0.3:
				_quad(baluster, 0.8, baluster + 0.16, 3.2, trim)
				baluster += 0.7
		_quad(-0.6, 0.2, width + 0.6, 0.9, Color(0.74, 0.72, 0.67))
	# The number by the door.
	var plate: Rect2 = Rect2(_e(door_at + 2.0, 6.1), Vector2(19, 14))
	draw_rect(plate, TEAL_DARK)
	draw_string(_bold, plate.position + Vector2(0, 11), "62", HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 11, PAPER)
	for bush: Array in [[-1.4, 1.9], [width + 1.6, 1.8], [2.2, 1.2], [width - 2.4, 1.2]]:
		draw_circle(_e(float(bush[0]), 0.6), float(bush[1]) * FOOT_PX, WorldView.COLOR_GRASS_DARK.darkened(0.12), true, -1.0, true)
		draw_circle(_e(float(bush[0]) + 0.4, 1.1), float(bush[1]) * FOOT_PX * 0.62, WorldView.COLOR_GRASS_DARK, true, -1.0, true)
	# Moving boxes, still on the walk.
	for box: Array in [[width + 3.6, 3.4, 2.6], [width + 6.6, 2.6, 2.1], [width + 4.2, 2.4, 4.5]]:
		var base: float = -2.3 if float(box[2]) < 4.0 else 0.3
		var high: float = float(box[2]) if float(box[2]) < 4.0 else 2.0
		_quad(float(box[0]), base, float(box[0]) + float(box[1]), base + high, Color("#C99A62"))
		draw_rect(Rect2(_e(float(box[0]), base + high), Vector2(float(box[1]), high) * FOOT_PX), Color("#8F6737"), false, 1.5)
		_quad(float(box[0]) + float(box[1]) * 0.42, base, float(box[0]) + float(box[1]) * 0.58, base + high, Color("#E2C48F"))


func _window(u: float, half: float, low: float, high: float, shutter: Color, curtain: Color, with_shutters: bool) -> void:
	if with_shutters:
		_quad(u - half - 1.05, low - 0.2, u - half - 0.15, high + 0.2, shutter)
		_quad(u + half + 0.15, low - 0.2, u + half + 1.05, high + 0.2, shutter)
	_quad(u - half - 0.2, low - 0.3, u + half + 0.2, high + 0.25, WorldView.COLOR_TRIM)
	_quad(u - half, low, u + half, high, WorldView.COLOR_GLASS)
	for side: float in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([_e(u + side * half, high), _e(u + side * half * 0.25, high), _e(u + side * half * 0.75, (low + high) / 2.0), _e(u + side * half * 0.68, low), _e(u + side * half, low)]), curtain)
	draw_line(_e(u, low), _e(u, high), WorldView.COLOR_TRIM, 1.5)
	draw_line(_e(u - half, (low + high) / 2.0), _e(u + half, (low + high) / 2.0), WorldView.COLOR_TRIM, 2.0)


func _draw_tree(foot: Vector2, by: float) -> void:
	draw_rect(Rect2(foot.x - 3.0 * by, foot.y - 60.0 * by, 6.0 * by, 60.0 * by), WorldView.COLOR_TRUNK)
	for blob: Array in [[0.0, -78.0, 25.0], [-17.0, -64.0, 18.0], [17.0, -66.0, 19.0], [3.0, -96.0, 18.0]]:
		draw_circle(foot + Vector2(blob[0], blob[1]) * by, float(blob[2]) * by, WorldView.COLOR_GRASS_DARK.darkened(0.08), true, -1.0, true)
	for blob: Array in [[-7.0, -86.0, 14.0], [11.0, -74.0, 11.0]]:
		draw_circle(foot + Vector2(blob[0], blob[1]) * by, float(blob[2]) * by, WorldView.COLOR_GRASS_LIGHT.darkened(0.08), true, -1.0, true)
