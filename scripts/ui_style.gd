extends RefCounted
## Shared look, modelled on Elden Ring's restrained interface: thin hairline
## borders, desaturated gold, a serif body face, flat list menus, no bubbly shapes.

const GOLD := Color(0.80, 0.70, 0.48)
const GOLD_BRIGHT := Color(0.93, 0.84, 0.60)
const PARCHMENT := Color(0.88, 0.85, 0.78)
const MUTED := Color(0.62, 0.59, 0.53)
const LINE := Color(0.62, 0.55, 0.40, 0.55)
const BLOOD := Color(0.55, 0.07, 0.07)

static var _body: Font
static var _title: Font
static var _title_spaced: FontVariation

static func body_font() -> Font:
	if _body == null:
		_body = load("res://assets/fonts/EBGaramond.ttf")
	return _body

static func title_font() -> Font:
	if _title == null:
		_title = load("res://assets/fonts/Cinzel.ttf")
	return _title

static func spaced_title(spacing: int = 6) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = title_font()
	fv.spacing_glyph = spacing
	return fv

# kept for older callers
static func font() -> Font:
	return body_font()

## Soft drop shadow instead of a heavy cartoon outline.
static func _shadow(l: Control, strength: float = 0.8) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, strength))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 3)

static func style_label(l: Control, size: int, color: Color, use_title: bool = false, spacing: int = 0) -> void:
	var f: Font = body_font()
	if use_title:
		f = spaced_title(spacing) if spacing > 0 else title_font()
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	_shadow(l)

static func label(text: String, size: int = 22, color: Color = PARCHMENT, use_title: bool = false, spacing: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	style_label(l, size, color, use_title, spacing)
	return l

static func title_label(text: String, size: int = 30, color: Color = GOLD_BRIGHT, spacing: int = 5) -> Label:
	return label(text, size, color, true, spacing)

## A 1 px horizontal rule.
static func rule(color: Color = LINE) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func panel_style(alpha: float = 0.9) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.025, 0.025, 0.03, alpha)
	sb.border_color = Color(0.55, 0.5, 0.38, 0.5)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	return sb

## Flat, left-aligned list entry; focus = faint gold wash with a thin left rule.
static func button(text: String, size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.flat = false
	b.add_theme_font_override("font", body_font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(0.78, 0.75, 0.68))
	b.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	b.add_theme_color_override("font_focus_color", GOLD_BRIGHT)
	b.add_theme_color_override("font_pressed_color", Color(1, 0.95, 0.8))
	b.add_theme_color_override("font_disabled_color", Color(0.4, 0.38, 0.34))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.border_color = Color(0, 0, 0, 0)
	normal.border_width_left = 2
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	normal.content_margin_top = 7
	normal.content_margin_bottom = 7
	var focus := normal.duplicate()
	focus.bg_color = Color(0.78, 0.66, 0.38, 0.13)
	focus.border_color = Color(0.85, 0.74, 0.46, 0.9)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", focus)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("pressed", focus)
	b.add_theme_stylebox_override("disabled", normal)
	return b

## Vertical gradient texture (top colour -> bottom colour).
static func vgradient(top: Color, bottom: Color, h: int = 64) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, top)
	g.set_color(1, bottom)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	t.width = 4
	t.height = h
	return t

## Horizontal band that fades to nothing at top and bottom (banner backdrop).
static func band_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.78), Color(0, 0, 0, 0.78), Color(0, 0, 0, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	t.width = 4
	t.height = 128
	return t
