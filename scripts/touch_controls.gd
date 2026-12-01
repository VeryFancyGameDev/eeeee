extends CanvasLayer
## On-screen controls for Android: floating left stick, right-side camera drag,
## and action buttons. Gamepads and keyboards keep working at the same time.

var _root: Control
var _stick_id: int = -1
var _stick_origin: Vector2
var _stick_pos: Vector2
var _look_id: int = -1
var _look_last: Vector2
var _btn_touch: Dictionary = {}   # touch index -> button dict
var buttons: Array = []
var active: bool = true

func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.draw.connect(_draw_controls)
	add_child(_root)
	visible = OS.has_feature("mobile")

func set_active(on: bool) -> void:
	active = on
	if not on:
		_release_all()
	_root.queue_redraw()

func _layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var r: float = clampf(vp.y * 0.085, 44.0, 80.0)
	var cx: float = vp.x - r * 2.0
	var cy: float = vp.y - r * 2.1
	buttons = [
		{"action": "light_attack", "pos": Vector2(cx, cy), "r": r * 1.05, "label": "ATK"},
		{"action": "heavy_attack", "pos": Vector2(cx - r * 1.5, cy - r * 1.25), "r": r * 0.8, "label": "HVY"},
		{"action": "roll", "pos": Vector2(cx - r * 2.05, cy + r * 0.25), "r": r * 0.8, "label": "ROLL"},
		{"action": "interact", "pos": Vector2(cx + r * 0.1, cy - r * 2.0), "r": r * 0.8, "label": "USE"},
		{"action": "block", "pos": Vector2(vp.x * 0.5 - r * 1.2, vp.y - r * 1.0), "r": r * 0.75, "label": "BLK", "hold": true},
		{"action": "use_item", "pos": Vector2(vp.x * 0.5 + r * 1.2, vp.y - r * 1.0), "r": r * 0.75, "label": "FLASK"},
		{"action": "lock_on", "pos": Vector2(vp.x - r * 1.0, r * 2.6), "r": r * 0.6, "label": "LOCK"},
		{"action": "eat", "pos": Vector2(vp.x - r * 2.4, r * 2.6), "r": r * 0.6, "label": "EAT"},
		{"action": "skill", "pos": Vector2(vp.x - r * 3.8, r * 2.6), "r": r * 0.6, "label": "ASH"},
		{"action": "stasis", "pos": Vector2(vp.x - r * 5.2, r * 2.6), "r": r * 0.6, "label": "STASIS"},
		{"action": "pause", "pos": Vector2(vp.x * 0.5, r * 0.7), "r": r * 0.5, "label": "II"},
	]

func _send(action: String, pressed: bool, strength: float = 1.0) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	e.strength = strength
	Input.parse_input_event(e)

func _release_all() -> void:
	if _stick_id != -1:
		for a in ["move_left", "move_right", "move_forward", "move_back"]:
			_send(a, false, 0.0)
	_stick_id = -1
	_look_id = -1
	for k in _btn_touch:
		_send(_btn_touch[k]["action"], false)
	_btn_touch.clear()

func _button_at(p: Vector2) -> Dictionary:
	for b in buttons:
		if p.distance_to(b["pos"]) <= b["r"] * 1.15:
			return b
	return {}

func _input(event: InputEvent) -> void:
	if not visible or not active:
		return
	if buttons.is_empty():
		_layout()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			var b: Dictionary = _button_at(event.position)
			if not b.is_empty():
				_btn_touch[event.index] = b
				_send(b["action"], true)
			elif event.position.x < vp.x * 0.45 and _stick_id == -1:
				_stick_id = event.index
				_stick_origin = event.position
				_stick_pos = event.position
			elif event.position.x >= vp.x * 0.45 and _look_id == -1:
				_look_id = event.index
				_look_last = event.position
		else:
			if _btn_touch.has(event.index):
				_send(_btn_touch[event.index]["action"], false)
				_btn_touch.erase(event.index)
			if event.index == _stick_id:
				_stick_id = -1
				for a in ["move_left", "move_right", "move_forward", "move_back"]:
					_send(a, false, 0.0)
			if event.index == _look_id:
				_look_id = -1
		_root.queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == _stick_id:
			_stick_pos = event.position
			var v: Vector2 = (_stick_pos - _stick_origin) / 90.0
			if v.length() > 1.0:
				v = v.normalized()
				_stick_origin = _stick_pos - v * 90.0
			_send("move_left", v.x < -0.15, clampf(-v.x, 0.0, 1.0))
			_send("move_right", v.x > 0.15, clampf(v.x, 0.0, 1.0))
			_send("move_forward", v.y < -0.15, clampf(-v.y, 0.0, 1.0))
			_send("move_back", v.y > 0.15, clampf(v.y, 0.0, 1.0))
			_root.queue_redraw()
		elif event.index == _look_id:
			var d: Vector2 = event.position - _look_last
			_look_last = event.position
			var cam = get_tree().current_scene.get("cam_rig")
			if cam:
				cam.add_look(d.x * 0.006, d.y * 0.006)

func _draw_controls() -> void:
	if not active:
		return
	if buttons.is_empty():
		_layout()
	var font: Font = load("res://assets/fonts/EBGaramond.ttf")
	for b in buttons:
		var pressed: bool = false
		for k in _btn_touch:
			if _btn_touch[k] == b:
				pressed = true
		var col := Color(0.82, 0.74, 0.55, 0.8 if pressed else 0.3)
		_root.draw_circle(b["pos"], b["r"], Color(0.03, 0.03, 0.035, 0.5 if pressed else 0.32))
		_root.draw_arc(b["pos"], b["r"], 0.0, TAU, 48, col, 1.5, true)
		var fs: int = int(b["r"] * 0.36)
		var sz: Vector2 = font.get_string_size(b["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		_root.draw_string(font, b["pos"] + Vector2(-sz.x * 0.5, sz.y * 0.3), b["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.9, 0.86, 0.76, 0.75))
	if _stick_id != -1:
		_root.draw_circle(_stick_origin, 90.0, Color(0.03, 0.03, 0.035, 0.25))
		_root.draw_arc(_stick_origin, 90.0, 0.0, TAU, 64, Color(0.82, 0.74, 0.55, 0.35), 1.5, true)
		_root.draw_circle(_stick_pos, 34.0, Color(0.82, 0.74, 0.55, 0.3))
