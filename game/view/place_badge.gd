extends PanelContainer
## The small badge at the top of the screen, in every view, saying what the
## place is and what in it is invented (CLAUDE.md rules 6 and 9, D-035,
## P-043). Its words come from the area data through describe.gd's place().

const Look := preload("res://view/look.gd")

var _lines: Array[String] = []


func setup(place: Dictionary) -> void:
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_left = 0
	offset_right = 0
	offset_top = 6
	offset_bottom = 6
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = place["tooltip"]
	var fill: Color = Look.CHERRY if place["fictional"] else Look.TEAL_DARK
	add_theme_stylebox_override("panel", Look.with_border(Look.box(Color(fill, 0.92), 9, 10, 2), Color(Look.PAPER, 0.8), 1))
	var column: VBoxContainer = Look.column(-3)
	add_child(column)
	for line: String in place["badge"]:
		var label: Label = Look.label(line, 11 if _lines.is_empty() else 10, Look.PAPER, _lines.is_empty())
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		_lines.append(line)


func lines() -> Array[String]:
	return _lines


## Whether the whole badge can be seen: on screen and not faded or hidden.
func on_screen() -> bool:
	return is_visible_in_tree() and modulate.a > 0.99 and Rect2(Vector2.ZERO, Look.SCREEN).encloses(get_global_rect())
