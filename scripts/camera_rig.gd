extends Node3D
## Third-person camera with lock-on, mouse / right-stick / touch look and wall collision.

var target: Node3D
var cam: Camera3D
var spring: SpringArm3D
var yaw: float = 0.0
var pitch: float = -0.35
var look_sens_mouse: float = 0.0032
var look_speed_pad: float = 2.9
var shake: float = 0.0

func _ready() -> void:
	top_level = true
	spring = SpringArm3D.new()
	spring.spring_length = 5.8
	spring.margin = 0.3
	spring.collision_mask = 1
	var shape := SphereShape3D.new()
	shape.radius = 0.25
	spring.shape = shape
	add_child(spring)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.1
	cam.far = 120.0
	cam.current = true
	spring.add_child(cam)

func add_look(dx: float, dy: float) -> void:
	yaw -= dx
	pitch = clampf(pitch - dy, -1.25, 0.4)

func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not GameState.in_dialogue:
		add_look(event.relative.x * look_sens_mouse, event.relative.y * look_sens_mouse)

func _process(delta: float) -> void:
	if target == null:
		rotation = Vector3(0, yaw, 0)
		spring.rotation = Vector3(pitch, 0, 0)
		return
	var focus: Vector3 = target.global_position + Vector3(0, 1.65, 0)
	global_position = global_position.lerp(focus, 1.0 - exp(-16.0 * delta))
	var lt = target.get("lock_target")
	if is_instance_valid(lt) and not GameState.in_dialogue:
		var d: Vector3 = (lt.global_position - target.global_position)
		d.y = 0.0
		if d.length() > 0.1:
			var want: float = atan2(-d.x, -d.z)
			yaw = lerp_angle(yaw, want, 1.0 - exp(-7.0 * delta))
			pitch = lerpf(pitch, -0.3, 1.0 - exp(-5.0 * delta))
	elif not GameState.in_dialogue:
		var v: Vector2 = Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
		if v.length() > 0.0 and Inputs.using_gamepad:
			add_look(v.x * look_speed_pad * delta, v.y * look_speed_pad * delta)
		elif v.length() > 0.0:
			add_look(v.x * 2.2 * delta, v.y * 1.6 * delta)
	rotation = Vector3(0, yaw, 0)
	spring.rotation = Vector3(pitch, 0, 0)
	if shake > 0.001:
		cam.h_offset = randf_range(-shake, shake)
		cam.v_offset = randf_range(-shake, shake)
		shake = lerpf(shake, 0.0, 1.0 - exp(-9.0 * delta))
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
