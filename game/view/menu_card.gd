extends VBoxContainer
## The in-game menu as a card for the sheet: the week so far, a column of
## large buttons (Resume, Save game, Load game, Settings, How to play, Main
## menu) and a preview of the saved game: a small picture of the street taken
## when it was saved, and the day and time in the game. With no picture, the
## preview is just the text. Presentation only.

const HudArt := preload("res://view/hud_art.gd")

const PAPER: Color = Color("#F3E9D2")
const BUTTON_SIZE: Vector2 = Vector2(232, 44)
const PREVIEW_WIDTH: float = 310.0
const THUMB_SIZE: Vector2 = Vector2(290, 196)

var _buttons: Array[Button] = []


## week is BBCode for the strip at the top; actions are [label, Callable,
## tooltip], the first drawn as the main one; preview is {"text", "detail",
## "texture" (Texture2D or null)}; note, if any, is a line under it all.
func setup(week: String, actions: Array, preview: Dictionary, note: String) -> void:
	add_theme_constant_override("separation", 14)
	var strip: RichTextLabel = RichTextLabel.new()
	strip.bbcode_enabled = true
	strip.fit_content = true
	strip.scroll_active = false
	# Without wrapping, the strip's height is known before it is laid out.
	strip.autowrap_mode = TextServer.AUTOWRAP_OFF
	strip.add_theme_color_override("default_color", PAPER)
	strip.add_theme_font_size_override("normal_font_size", 14)
	strip.add_theme_font_size_override("bold_font_size", 15)
	strip.text = week
	add_child(strip)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	add_child(row)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	row.add_child(column)
	for index: int in actions.size():
		var action: Array = actions[index]
		var button: Button = Button.new()
		button.theme_type_variation = "BigButtonPrimary" if index == 0 else "BigButton"
		button.text = action[0]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = BUTTON_SIZE
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if action.size() > 2:
			button.tooltip_text = action[2]
		button.pressed.connect(action[1])
		column.add_child(button)
		_buttons.append(button)
	row.add_child(_preview(preview))

	if note != "":
		var line: Label = Label.new()
		line.text = note
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.custom_minimum_size = Vector2(560, 0)
		line.add_theme_font_size_override("font_size", 14)
		line.add_theme_color_override("font_color", Color("#FFEB8C"))
		add_child(line)


func button_labels() -> Array[String]:
	var labels: Array[String] = []
	for button: Button in _buttons:
		labels.append(button.text)
	return labels


## The saved game: a caption, the picture if there is one, then the day and
## time it was saved at.
func _preview(preview: Dictionary) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(PREVIEW_WIDTH, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = PAPER
	box.border_color = HudArt.MUSTARD
	box.set_border_width_all(1)
	box.set_corner_radius_all(9)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 8
	box.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	card.add_child(column)
	var caption: Label = Label.new()
	caption.text = "SAVED GAME"
	caption.add_theme_font_size_override("font_size", 11)
	caption.add_theme_color_override("font_color", HudArt.TEAL)
	column.add_child(caption)
	var texture: Texture2D = preview.get("texture")
	if texture != null:
		var frame: PanelContainer = PanelContainer.new()
		var edge: StyleBoxFlat = StyleBoxFlat.new()
		edge.bg_color = HudArt.INK
		edge.set_content_margin_all(2)
		edge.set_corner_radius_all(3)
		frame.add_theme_stylebox_override("panel", edge)
		var picture: TextureRect = TextureRect.new()
		picture.texture = texture
		picture.custom_minimum_size = THUMB_SIZE
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.add_child(picture)
		column.add_child(frame)
	var text: Label = Label.new()
	text.text = preview.get("text", "")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size = Vector2(PREVIEW_WIDTH - 20.0, 0)
	text.add_theme_font_size_override("font_size", 15)
	text.add_theme_color_override("font_color", HudArt.INK)
	column.add_child(text)
	var detail: String = preview.get("detail", "")
	if detail != "":
		var small: Label = Label.new()
		small.text = detail
		small.autowrap_mode = TextServer.AUTOWRAP_WORD
		small.custom_minimum_size = Vector2(PREVIEW_WIDTH - 20.0, 0)
		small.add_theme_font_size_override("font_size", 12)
		small.add_theme_color_override("font_color", HudArt.INK_SOFT)
		column.add_child(small)
	return card
