extends Control
## Elden Ring-style diamond of quick slots, drawn with vector glyphs (no icon art needed):
## left = off-hand, right = weapon, bottom = ash flask (with count), top = reserved.

const UI = preload("res://scripts/ui_style.gd")

const R := 30.0

func _init() -> void:
	custom_minimum_size = Vector2(170, 170)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _slot(c: Vector2, active: bool) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -R), c + Vector2(R, 0), c + Vector2(0, R), c + Vector2(-R, 0)])
	draw_colored_polygon(pts, Color(0.02, 0.02, 0.025, 0.66))
	var line := Color(0.72, 0.64, 0.46, 0.85) if active else Color(0.5, 0.46, 0.36, 0.45)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, line, 1.2, true)

func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.5)
	var d: float = R * 1.18
	var w: Dictionary = GameState.weapon()
	var has_shield: bool = w["shield"]
	_slot(c + Vector2(-d, 0), has_shield)
	_slot(c + Vector2(d, 0), true)
	_slot(c + Vector2(0, d), GameState.estus > 0)
	_slot(c + Vector2(0, -d), false)
	# weapon glyph (right)
	var wc: Vector2 = c + Vector2(d, 0)
	var big: bool = GameState.weapon_idx == 1
	var len: float = 20.0 if big else 16.0
	var col := Color(0.88, 0.85, 0.78, 0.95)
	draw_line(wc + Vector2(-len * 0.55, len * 0.55), wc + Vector2(len * 0.55, -len * 0.55), col, 2.6 if big else 2.0, true)
	var perp := Vector2(0.707, 0.707)
	var gp: Vector2 = wc + Vector2(-len * 0.28, len * 0.28)
	draw_line(gp - perp * 5.5, gp + perp * 5.5, col, 2.0, true)
	draw_line(wc + Vector2(-len * 0.55, len * 0.55), wc + Vector2(-len * 0.75, len * 0.75), col, 3.0, true)
	# shield glyph (left)
	var sc: Vector2 = c + Vector2(-d, 0)
	if has_shield:
		var sh := PackedVector2Array([sc + Vector2(-9, -10), sc + Vector2(9, -10), sc + Vector2(9, 2), sc + Vector2(0, 12), sc + Vector2(-9, 2)])
		draw_colored_polygon(sh, Color(0.55, 0.52, 0.47, 0.9))
		var sh2 := sh.duplicate()
		sh2.append(sh[0])
		draw_polyline(sh2, Color(0.9, 0.86, 0.75, 0.9), 1.2, true)
	else:
		draw_line(sc + Vector2(-7, 0), sc + Vector2(7, 0), Color(0.5, 0.47, 0.4, 0.5), 1.2)
	# flask glyph (bottom)
	var fc: Vector2 = c + Vector2(0, d)
	var fcol := Color(0.95, 0.72, 0.3, 0.95) if GameState.estus > 0 else Color(0.5, 0.42, 0.3, 0.6)
	draw_rect(Rect2(fc + Vector2(-2.5, -13), Vector2(5, 7)), Color(0.75, 0.72, 0.65, 0.9))
	draw_circle(fc + Vector2(0, 2), 8.5, fcol)
	draw_arc(fc + Vector2(0, 2), 8.5, 0, TAU, 20, Color(1, 0.95, 0.8, 0.8), 1.0, true)
	# count
	var f: Font = UI.body_font()
	var txt: String = str(GameState.estus)
	draw_string(f, fc + Vector2(11, 25), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.95, 0.9, 0.78, 0.95))
