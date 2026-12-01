extends CanvasLayer
const UI = preload("res://scripts/ui_style.gd")
## Scripted camera cutscenes: letterbox bars, moving shots, captions, skippable.
## Usage:  await Cutscene.play(game, [ {from, to, look, look_to, dur, fov, text, who} ... ])
## Timing uses real time, so slow-motion (Engine.time_scale) does not stretch a shot.

signal finished

var cam: Camera3D
var bars: Array = []
var caption: Label
var who_label: Label
var hint: Label
var _shots: Array = []
var _i: int = -1
var _t0: int = 0
var _start: int = 0
var _prev_cam: Camera3D
var skipped: bool = false
var hud: CanvasLayer
var sys: Node
var _done: bool = false

static var skip_all: bool = false   # tests / accessibility

static func play(game: Node, shots: Array) -> void:
	if skip_all:
		return
	var cs: Node = (load("res://scripts/cutscene.gd") as GDScript).new()
	cs._shots = shots
	cs.hud = game.get("hud")
	cs.sys = game.get("systems")
	game.add_child(cs)
	await cs.finished
	cs.queue_free()

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for top in [true, false]:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(b)
		bars.append(b)
	who_label = UI.title_label("", 22, UI.GOLD_BRIGHT, 8)
	who_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	who_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	who_label.offset_top = -126
	who_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(who_label)
	caption = UI.label("", 26, UI.PARCHMENT)
	caption.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	caption.offset_top = -92
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(caption)
	hint = UI.label("Hold %s to skip" % Inputs.prompt("interact"), 16, UI.MUTED)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.offset_left = -220
	hint.offset_top = -34
	hint.offset_right = -24
	hint.offset_bottom = -10
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(hint)
	cam = Camera3D.new()
	cam.far = 160.0
	add_child(cam)
	_prev_cam = get_viewport().get_camera_3d()
	cam.make_current()
	if hud:
		hud.visible = false
	if sys:
		sys.set_status_visible(false)
	_start = Time.get_ticks_msec()
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(_set_bars, 0.0, 84.0, 0.5)
	_next()

func _set_bars(h: float) -> void:
	bars[0].offset_top = 0.0
	bars[0].offset_bottom = h
	bars[1].offset_bottom = 0.0
	bars[1].offset_top = -h

func _next() -> void:
	_i += 1
	if _i >= _shots.size():
		_finish()
		return
	var s: Dictionary = _shots[_i]
	_t0 = Time.get_ticks_msec()
	caption.text = s.get("text", "")
	who_label.text = String(s.get("who", "")).to_upper()
	caption.modulate.a = 0.0
	who_label.modulate.a = 0.0
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(caption, "modulate:a", 1.0, 0.5)
	tw.parallel().tween_property(who_label, "modulate:a", 1.0, 0.5)

func _process(_dt: float) -> void:
	if _done or _i < 0 or _i >= _shots.size():
		return
	var s: Dictionary = _shots[_i]
	var dur: float = s.get("dur", 3.0)
	var k: float = clampf((Time.get_ticks_msec() - _t0) / 1000.0 / dur, 0.0, 1.0)
	var e: float = k * k * (3.0 - 2.0 * k) if s.get("ease", true) else k
	var a: Vector3 = s["from"]
	var b: Vector3 = s.get("to", a)
	var la: Vector3 = s["look"]
	var lb: Vector3 = s.get("look_to", la)
	var orbit: Dictionary = s.get("orbit", {})
	if not orbit.is_empty():
		var ang: float = lerpf(orbit["a0"], orbit["a1"], e)
		var c: Vector3 = orbit["center"]
		a = c + Vector3(sin(ang) * orbit["r"], orbit["h"], cos(ang) * orbit["r"])
		la = c + Vector3(0, orbit.get("look_h", 1.5), 0)
		lb = la
		b = a
		e = 0.0
	cam.global_position = a.lerp(b, e)
	var look: Vector3 = la.lerp(lb, e)
	if not cam.global_position.is_equal_approx(look):
		cam.look_at(look, Vector3.UP)
	cam.fov = lerpf(s.get("fov", 60.0), s.get("fov_to", s.get("fov", 60.0)), e)
	if k >= 1.0:
		_next()
	# hold the interact / pause button to skip
	if Input.is_action_pressed("interact") or Input.is_action_pressed("pause"):
		if Time.get_ticks_msec() - _start > 700:
			skipped = true
			_finish()

func _finish() -> void:
	if _done:
		return
	_done = true
	Engine.time_scale = 1.0
	if _prev_cam and is_instance_valid(_prev_cam):
		_prev_cam.make_current()
	if hud:
		hud.visible = true
	if sys:
		sys.set_status_visible(true)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(_set_bars, 84.0, 0.0, 0.35)
	tw.tween_callback(func(): finished.emit())
