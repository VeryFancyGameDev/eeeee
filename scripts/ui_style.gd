extends RefCounted
## Shared look for all UI: Cinzel font, dark panels with a muted-gold border.

const GOLD := Color(0.86, 0.72, 0.42)
const PARCHMENT := Color(0.92, 0.88, 0.80)
const BLOOD := Color(0.62, 0.08, 0.08)

static var _font: Font

static func font() -> Font:
	if _font == null:
		_font = load("res://assets/fonts/Cinzel.ttf")
	return _font

static func panel_style(alpha: float = 0.88) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.04, alpha)
	sb.border_color = Color(0.55, 0.44, 0.24, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb

static func label(text: String, size: int = 22, color: Color = PARCHMENT) -> Label:
	var l := Label.new()
	l.text = text
	style_label(l, size, color)
	return l

static func style_label(l: Control, size: int, color: Color) -> void:
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)

static func button(text: String, size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", PARCHMENT)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_focus_color", GOLD)
	b.add_theme_color_override("font_pressed_color", GOLD)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.09, 0.07, 0.06, 0.85)
	normal.set_border_width_all(1)
	normal.border_color = Color(0.35, 0.28, 0.17)
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var focus := normal.duplicate()
	focus.bg_color = Color(0.22, 0.16, 0.08, 0.95)
	focus.border_color = GOLD
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", focus)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("pressed", focus)
	return b

static func bar(fill: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size = Vector2(300, 16)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.03, 0.03, 0.85)
	bg.set_border_width_all(2)
	bg.border_color = Color(0.4, 0.33, 0.2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	p.add_theme_stylebox_override("background", bg)
	p.add_theme_stylebox_override("fill", fg)
	return p
