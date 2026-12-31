extends HBoxContainer
## Bottom right: Home, Family, Neighbors, News, This week, Menu. Each opens
## one tidy panel; a second press puts it away. Presentation only.

signal pressed(id: String)

const Look := preload("res://view/look.gd")

const BUTTONS: Array[Array] = [
	["home", "Home", "Your home, seen from inside"],
	["family", "Family", "Who they are, what they're doing, and what you can ask of them"],
	["neighbors", "Neighbors", "The people you've met"],
	["news", "News", "What has happened on the street"],
	["week", "This week", "Your week so far, as the paper tells it"],
	["menu", "Menu", "Save, load, settings and help  (Esc)"],
]

var _buttons: Dictionary = {}


func setup() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = -12
	offset_right = -12
	offset_top = -12
	offset_bottom = -12
	add_theme_constant_override("separation", 6)
	for entry: Array in BUTTONS:
		var button: Button = Look.button(entry[1], func() -> void: pressed.emit(entry[0]), "", 14)
		button.custom_minimum_size = Vector2(Look.px(72), 38)
		button.toggle_mode = true
		button.tooltip_text = entry[2]
		add_child(button)
		_buttons[entry[0]] = button


## Home, or, in the store or at a neighbor's, the inside of that.
func show_inside(at_home: bool) -> void:
	(_buttons["home"] as Button).text = "Home" if at_home else "Inside"
	(_buttons["home"] as Button).tooltip_text = "Your home, seen from inside" if at_home else "Where you are, seen from inside"


## Lights the button whose panel is open ("" for none).
func show_open(id: String) -> void:
	for key: String in _buttons:
		(_buttons[key] as Button).set_pressed_no_signal(key == id)
