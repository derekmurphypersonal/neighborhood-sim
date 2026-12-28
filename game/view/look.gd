extends RefCounted
## How the interface looks (D-058): the palette, the one theme every screen
## uses, and small makers for labels, buttons and boxes, so that cards and
## panels look alike. Presentation only.

const PAPER: Color = Color("#F3E9D2")
const PAPER_DARK: Color = Color("#E4D3AE")
const PAPER_ROW: Color = Color("#EADDC0")
const PANEL: Color = Color("#FBF5E6")
const TEAL: Color = Color("#2F5D62")
const TEAL_DARK: Color = Color("#22474B")
const MUSTARD: Color = Color("#E0A526")
const CHERRY: Color = Color("#B5442F")
const INK: Color = Color("#3B2F2A")
const INK_SOFT: Color = Color("#6E5B4E")
const LEAF: Color = Color("#4F7D3D")
const SHADOW: Color = Color(0.12, 0.08, 0.05, 0.30)
## The least the layout is given, and what it is designed for; the window is
## scaled from it. A window of another shape has more room one way
## (project.godot, stretch aspect "expand"): "screen" is what there is now.
const SCREEN: Vector2 = Vector2(1280, 720)
static var screen: Vector2 = SCREEN
## How far a camera housing at the middle of the top edge reaches down into
## the window (some laptops, in full screen); usually 0.
static var notch: float = 0.0
## How a relationship's word is coloured, wherever it is shown.
const WORD_COLORS: Dictionary = {
	"Friend": Color("#3E7A33"), "Friendly": Color("#4F7D3D"), "Acquaintance": Color("#3B2F2A"),
	"Cool": Color("#4F6E8C"), "Unfriendly": Color("#B5442F"), "Stranger": Color("#8A7565"),
}

const TextSize := preload("res://view/text_size.gd")

## Large text (a setting). The cards of the play screen are made anew when it
## changes, and ask px() for their sizes.
static var large_text: bool = false
static var _bold: FontVariation


## Notes how much room there is. Whoever fills the screen calls this when the
## window changes, and lays itself out anew.
static func measure(viewport: Viewport) -> void:
	screen = viewport.get_visible_rect().size.max(SCREEN).round()
	notch = 0.0
	var window: Window = viewport.get_window()
	if window == null or not [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN].has(window.mode):
		return
	var reach: float = 0.0
	for cutout: Rect2 in DisplayServer.get_display_cutouts():
		reach = maxf(reach, cutout.end.y - float(window.position.y))
	if reach > 0.0 and reach < float(window.size.y) * 0.1:
		notch = reach / maxf(viewport.get_final_transform().get_scale().y, 0.1)


static func px(size: int) -> int:
	return roundi(float(size) * TextSize.factor(large_text))


## The interface font, a little heavier.
static func bold() -> FontVariation:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.7
	return _bold


# --- Small makers --------------------------------------------------------------

static func label(text: String, size: int, color: Color = INK, strong: bool = false) -> Label:
	var made: Label = Label.new()
	made.text = text
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_font_size_override("font_size", px(size))
	made.add_theme_color_override("font_color", color)
	if strong:
		made.add_theme_font_override("font", bold())
	return made


## A label that wraps at a width (wrapped text needs one, or its height is
## worked out for no width at all).
static func wrapped(text: String, size: int, width: float, color: Color = INK, strong: bool = false) -> Label:
	var made: Label = label(text, size, color, strong)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size = Vector2(width, 0)
	made.add_theme_constant_override("line_spacing", 0)
	return made


static func button(text: String, on_press: Callable, kind: String = "", size: int = 14) -> Button:
	var made: Button = Button.new()
	made.text = text
	if kind != "":
		made.theme_type_variation = kind
	made.focus_mode = Control.FOCUS_NONE
	made.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	made.add_theme_font_size_override("font_size", px(size))
	made.pressed.connect(on_press)
	return made


static func column(separation: int = 4) -> VBoxContainer:
	var made: VBoxContainer = VBoxContainer.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_constant_override("separation", separation)
	return made


static func row(separation: int = 6) -> HBoxContainer:
	var made: HBoxContainer = HBoxContainer.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_constant_override("separation", separation)
	return made


## Room between things in a row, taking what is left.
static func filler() -> Control:
	var made: Control = Control.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


## A card of the play screen: paper, a thin edge and a soft shadow.
static func card(margin: int = 12) -> PanelContainer:
	var made: PanelContainer = PanelContainer.new()
	made.mouse_filter = Control.MOUSE_FILTER_STOP
	made.add_theme_stylebox_override("panel", with_shadow(with_border(box(PANEL, 12, margin, margin - 2), Color(INK, 0.22), 1), 8))
	return made


## Text cut with an ellipsis so that it fits a width.
static func fitted(font: Font, text: String, width: float, size: int) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
		return text
	var cut: String = text
	while cut.length() > 1 and font.get_string_size(cut + "\u2026", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		cut = cut.left(-1)
	return cut.strip_edges() + "\u2026"


# --- Boxes and the theme ---------------------------------------------------------

static func box(color: Color, radius: int, margin_x: int = 0, margin_y: int = 0) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.content_margin_left = margin_x
	box.content_margin_right = margin_x
	box.content_margin_top = margin_y
	box.content_margin_bottom = margin_y
	return box


static func with_border(box: StyleBoxFlat, color: Color, width: int) -> StyleBoxFlat:
	box.border_color = color
	box.set_border_width_all(width)
	return box


static func with_shadow(box: StyleBoxFlat, size: int) -> StyleBoxFlat:
	box.shadow_color = SHADOW
	box.shadow_size = size
	box.shadow_offset = Vector2(0, 2)
	return box


static func _set_button_styles(theme_value: Theme, type_name: String, normal: Color, hover: Color, on: Color, radius: int, margin_x: int, margin_y: int) -> void:
	var edge: Color = normal.darkened(0.25)
	# Raised at rest, a little brighter under the pointer, and pushed in when
	# pressed: the lip below goes away and the text drops by a pixel.
	var rest: StyleBoxFlat = with_border(box(normal, radius, margin_x, margin_y), edge, 1)
	rest.border_width_bottom = 2
	var lit: StyleBoxFlat = with_border(box(hover.lightened(0.08), radius, margin_x, margin_y), edge.lightened(0.1), 1)
	lit.border_width_bottom = 2
	lit.shadow_color = Color(1.0, 0.95, 0.80, 0.18)
	lit.shadow_size = 3
	var down: StyleBoxFlat = with_border(box(on, radius, margin_x, margin_y), on.darkened(0.3), 1)
	down.content_margin_top = margin_y + 1
	down.content_margin_bottom = maxi(margin_y - 1, 0)
	var down_lit: StyleBoxFlat = with_border(box(on.lightened(0.12), radius, margin_x, margin_y), on.darkened(0.3), 1)
	down_lit.content_margin_top = margin_y + 1
	down_lit.content_margin_bottom = maxi(margin_y - 1, 0)
	theme_value.set_stylebox("normal", type_name, rest)
	theme_value.set_stylebox("hover", type_name, lit)
	theme_value.set_stylebox("pressed", type_name, down)
	theme_value.set_stylebox("hover_pressed", type_name, down_lit)
	theme_value.set_stylebox("disabled", type_name, box(Color(normal, 0.45), radius, margin_x, margin_y))
	theme_value.set_stylebox("focus", type_name, StyleBoxEmpty.new())


## The game's one theme, used by every screen.
static func make_theme() -> Theme:
	var t: Theme = Theme.new()
	t.default_font_size = 14

	t.set_stylebox("panel", "PanelContainer", with_shadow(with_border(box(PAPER, 10, 14, 12), PAPER_DARK.darkened(0.15), 1), 6))
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)

	_set_button_styles(t, "Button", PAPER_DARK, PAPER, MUSTARD, 6, 10, 4)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(INK, 0.45))

	# The in-game menu's large buttons; Resume is lit.
	t.set_type_variation("BigButton", "Button")
	_set_button_styles(t, "BigButton", PAPER_DARK, PAPER, MUSTARD, 9, 18, 9)
	t.set_font_size("font_size", "BigButton", 17)
	t.set_type_variation("BigButtonPrimary", "Button")
	_set_button_styles(t, "BigButtonPrimary", MUSTARD, MUSTARD.lightened(0.15), MUSTARD.darkened(0.12), 9, 18, 9)
	t.set_font_size("font_size", "BigButtonPrimary", 17)

	# Small teal buttons inside list rows.
	t.set_type_variation("RowButton", "Button")
	_set_button_styles(t, "RowButton", TEAL, TEAL.lightened(0.15), MUSTARD, 5, 10, 1)
	t.set_font_size("font_size", "RowButton", 12)
	for key: String in ["font_color", "font_hover_color", "font_hover_pressed_color"]:
		t.set_color(key, "RowButton", PAPER)

	# The play screen's one main button at a time (Show me, Go to work).
	t.set_type_variation("GoButton", "Button")
	_set_button_styles(t, "GoButton", TEAL, TEAL.lightened(0.12), TEAL_DARK, 8, 14, 5)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(key, "GoButton", PANEL)

	# The choices of the action menu: quiet paper rows that light up.
	t.set_type_variation("ChoiceButton", "Button")
	t.set_stylebox("normal", "ChoiceButton", with_border(box(PAPER, 8, 10, 6), Color(INK, 0.16), 1))
	t.set_stylebox("hover", "ChoiceButton", with_border(box(Color("#F8E2A6"), 8, 10, 6), MUSTARD, 1))
	t.set_stylebox("pressed", "ChoiceButton", with_border(box(MUSTARD, 8, 10, 6), MUSTARD.darkened(0.3), 1))
	t.set_stylebox("disabled", "ChoiceButton", box(Color(PAPER_DARK, 0.35), 8, 10, 6))
	t.set_stylebox("focus", "ChoiceButton", StyleBoxEmpty.new())

	t.set_type_variation("RowHover", "PanelContainer")
	var hover_row: StyleBoxFlat = with_border(box(Color("#F3DDA0"), 5, 8, 3), Color(MUSTARD, 0.75), 1)
	t.set_stylebox("panel", "RowHover", hover_row)

	t.set_type_variation("Badge", "PanelContainer")
	t.set_stylebox("panel", "Badge", with_shadow(with_border(box(CHERRY, 11, 12, 2), PAPER, 2), 3))

	t.set_type_variation("Sheet", "PanelContainer")
	t.set_stylebox("panel", "Sheet", with_shadow(with_border(box(TEAL_DARK, 12, 22, 18), MUSTARD, 3), 18))

	t.set_stylebox("separator", "HSeparator", box(Color(MUSTARD, 0.6), 1, 0, 1))
	t.set_constant("separation", "HSeparator", 6)

	t.set_stylebox("scroll", "VScrollBar", box(Color(PAPER_DARK, 0.6), 4, 3, 0))
	t.set_stylebox("grabber", "VScrollBar", box(Color(TEAL, 0.55), 4, 3, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(TEAL, 4, 3, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(TEAL_DARK, 4, 3, 0))

	t.set_stylebox("panel", "TooltipPanel", with_shadow(with_border(box(INK, 6, 10, 6), MUSTARD, 1), 4))
	t.set_color("font_color", "TooltipLabel", PAPER)
	t.set_font_size("font_size", "TooltipLabel", 13)
	return t

