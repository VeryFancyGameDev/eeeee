extends Control
## Thin hairline-bordered bar with a pale "recent damage" trail, like Elden Ring's gauges.

var value: float = 100.0:
	set(v):
		value = clampf(v, 0.0, max_value)
		if value > trail:
			trail = value
		queue_redraw()
var max_value: float = 100.0:
	set(v):
		max_value = maxf(v, 1.0)
		queue_redraw()
var fill_color: Color = Color(0.62, 0.1, 0.1)
var trail_color: Color = Color(0.82, 0.6, 0.22)
var trail: float = 100.0
var trail_hold: float = 0.0
var use_trail: bool = true

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	if not use_trail:
		return
	if trail > value:
		if trail_hold > 0.0:
			trail_hold -= delta
		else:
			trail = maxf(value, trail - max_value * 0.5 * delta)
			queue_redraw()
	else:
		trail_hold = 0.45

func set_value_animated(v: float) -> void:
	if v < value:
		trail_hold = 0.45
	value = v

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	draw_rect(Rect2(0, 0, w, h), Color(0.02, 0.02, 0.025, 0.62))
	var inner := Rect2(1, 1, w - 2, h - 2)
	if use_trail and trail > value:
		draw_rect(Rect2(inner.position, Vector2(inner.size.x * trail / max_value, inner.size.y)), trail_color)
	var fw: float = inner.size.x * value / max_value
	if fw > 0.0:
		draw_rect(Rect2(inner.position, Vector2(fw, inner.size.y)), fill_color)
		# subtle top highlight + bottom shade for a lacquered, non-flat look
		draw_rect(Rect2(inner.position, Vector2(fw, maxf(1.0, inner.size.y * 0.35))), Color(1, 1, 1, 0.10))
		draw_rect(Rect2(inner.position + Vector2(0, inner.size.y * 0.65), Vector2(fw, inner.size.y * 0.35)), Color(0, 0, 0, 0.22))
	draw_rect(Rect2(0.5, 0.5, w - 1, h - 1), Color(0.6, 0.55, 0.42, 0.75), false, 1.0)
