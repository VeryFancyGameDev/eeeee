extends CharacterBody3D
## The Unkindled knight: movement, rolling, stamina, blocking, light/heavy
## attack combos, two weapons, estus, lock-on and interaction.

signal hp_changed(cur: float, max_hp: float)
signal stamina_changed(cur: float, max_stamina: float)
signal died
signal fp_changed(cur: float, max_fp: float)
signal prompt_changed(text: String)

const Models = preload("res://scripts/models.gd")
enum S { FREE, ATTACK, ROLL, STAGGER, USE, DEAD, BUSY }

const RUN_SPEED := 5.4
const WALK_SPEED := 2.2
const GRAVITY := 28.0
const LOOPS := ["Idle", "Walk", "Run", "BlockIdle", "Strafe"]

var state: int = S.FREE
var hp: float = 100.0
var stamina: float = 100.0
var fp: float = 60.0
var systems: Node
var flurry_t: float = 0.0
var _skill: bool = false
var model: Node3D
var anim: AnimationPlayer
var cam_rig: Node3D
var lock_target: Node3D = null
var lock_marker: Sprite3D
var blocking: bool = false
var facing_yaw: float = 0.0

var _stam_delay: float = 0.0
var _timer: float = 0.0
var _len: float = 0.5
var _combo: int = 0
var _hit_done: bool = false
var _attack: Dictionary = {}
var _roll_dir: Vector3 = Vector3.FORWARD
var _buffer: String = ""
var _buffer_until: int = 0
var _invuln: float = 0.0
var _step_t: float = 0.0
var _heal_done: bool = false
var _interact_target: Node3D = null
var _flash_t: float = 0.0
var _mesh_list: Array = []
var _last_prompt: String = ""
var _current_anim: String = ""

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	model = Models.real("player")
	add_child(model)
	anim = Models.anim_player(model)
	Models.set_loops(anim, LOOPS)
	_mesh_list = Models.meshes(model)
	_apply_weapon()
	lock_marker = Sprite3D.new()
	lock_marker.texture = _reticle_texture()
	lock_marker.pixel_size = 0.0065
	lock_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lock_marker.shaded = false
	lock_marker.no_depth_test = true
	lock_marker.modulate = Color(1, 1, 1, 0.9)
	lock_marker.top_level = true
	lock_marker.visible = false
	add_child(lock_marker)
	GameState.stats_changed.connect(_on_stats_changed)
	refresh_stats(true)
	_play("Idle", 0.0)

func _on_stats_changed() -> void:
	_apply_weapon()
	refresh_stats(false)

func refresh_stats(full: bool) -> void:
	if full:
		hp = GameState.max_hp()
		stamina = GameState.max_stamina()
		fp = GameState.fp_max()
	hp = minf(hp, GameState.max_hp())
	hp_changed.emit(hp, GameState.max_hp())
	stamina_changed.emit(stamina, GameState.max_stamina())
	fp_changed.emit(fp, GameState.fp_max())

func _apply_weapon() -> void:
	pass  # the Paladin model carries its own sword and shield

# ----------------------------------------------------------------- helpers
func _play(name: String, blend: float = 0.15, speed: float = 1.0, force: bool = false) -> void:
	if anim == null or not anim.has_animation(name):
		return
	if _current_anim == name and not force and anim.is_playing():
		anim.speed_scale = speed
		return
	_current_anim = name
	anim.play(name, blend, speed)

func _anim_len(name: String) -> float:
	if anim and anim.has_animation(name):
		return anim.get_animation(name).length
	return 0.8

func forward() -> Vector3:
	return Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))

func _input_dir() -> Vector3:
	var v: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if v == Vector2.ZERO or cam_rig == null:
		return Vector3.ZERO
	var b: Basis = cam_rig.cam.global_transform.basis
	var d: Vector3 = b.x * v.x + b.z * v.y
	d.y = 0.0
	if d.length() > 0.001:
		d = d.normalized() * minf(v.length(), 1.0)
	return d

func _face(dir: Vector3, delta: float, rate: float = 14.0) -> void:
	if dir.length() < 0.01:
		return
	var want: float = atan2(dir.x, dir.z)
	model.rotation.y = lerp_angle(model.rotation.y, want, 1.0 - exp(-rate * delta))

func _snap_face(dir: Vector3) -> void:
	if dir.length() > 0.01:
		model.rotation.y = atan2(dir.x, dir.z)

func _enemies() -> Array:
	return get_tree().get_nodes_in_group("enemy")

func _buffer_action(a: String) -> void:
	_buffer = a
	_buffer_until = Time.get_ticks_msec() + 450

# ------------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if state == S.DEAD or state == S.BUSY or GameState.in_dialogue or get_tree().paused:
		return
	if event.is_action_pressed("light_attack"):
		_buffer_action("light")
	elif event.is_action_pressed("heavy_attack"):
		_buffer_action("heavy")
	elif event.is_action_pressed("roll"):
		_buffer_action("roll")
	elif event.is_action_pressed("use_item"):
		_buffer_action("item")
	elif event.is_action_pressed("lock_on"):
		_toggle_lock()
	elif event.is_action_pressed("eat") and state == S.FREE:
		systems.quick_eat()
	elif event.is_action_pressed("skill"):
		_buffer_action("skill")
	elif event.is_action_pressed("stasis") and (state == S.FREE or state == S.ATTACK):
		systems.try_stasis(self)
	elif event.is_action_pressed("interact") and _interact_target and state == S.FREE:
		_interact_target.interact(self)

# ----------------------------------------------------------------- lock-on
func _toggle_lock() -> void:
	if lock_target:
		lock_target = null
		return
	var best: Node3D = null
	var best_score: float = 1e9
	var fwd: Vector3 = -cam_rig.cam.global_transform.basis.z if cam_rig else forward()
	fwd.y = 0.0
	fwd = fwd.normalized()
	for e in _enemies():
		if e.dead or e.state == e.S.DORMANT:
			continue
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		var d: float = to.length()
		if d > 16.0 or d < 0.1:
			continue
		var ang: float = acos(clampf(fwd.dot(to / d), -1.0, 1.0))
		var score: float = d + ang * 5.0
		if ang < 1.6 and score < best_score:
			best_score = score
			best = e
	lock_target = best

func _update_lock() -> void:
	if lock_target and (not is_instance_valid(lock_target) or lock_target.dead \
			or lock_target.global_position.distance_to(global_position) > 24.0):
		lock_target = null
	lock_marker.visible = lock_target != null
	if lock_target:
		lock_marker.global_position = lock_target.global_position + Vector3(0, 1.9 * lock_target.model.scale.y, 0)

# ----------------------------------------------------------------- actions
func _start_attack(heavy: bool) -> void:
	if stamina <= 0.5:
		return
	var w: Dictionary = GameState.weapon()
	var cost: float = w["stam"] * (1.7 if heavy else 1.0)
	if flurry_t > 0.0:
		cost = 0.0
	stamina = maxf(0.0, stamina - cost)
	_stam_delay = 1.0
	var name: String
	var mult: float = 1.0
	if heavy:
		name = w["heavy"]
		mult = w["heavy_mult"]
	else:
		var lights: Array = w["light"]
		name = lights[_combo % lights.size()]
		mult = 1.0 + 0.12 * _combo
	if flurry_t > 0.0:
		mult *= 1.6
	_attack = {"anim": name, "mult": mult, "heavy": heavy}
	state = S.ATTACK
	_timer = 0.0
	_hit_done = false
	var speed: float = w["speed"] * (0.85 if heavy else 1.0) * (1.8 if flurry_t > 0.0 else 1.0)
	_len = _anim_len(name) / speed
	_play(name, 0.06, speed, true)
	var dir: Vector3 = _input_dir()
	if lock_target and is_instance_valid(lock_target):
		dir = lock_target.global_position - global_position
		dir.y = 0.0
	_snap_face(dir.normalized() if dir.length() > 0.01 else forward())
	velocity.x = forward().x * (4.0 if heavy else 2.8)
	velocity.z = forward().z * (4.0 if heavy else 2.8)
	get_tree().create_timer(_len * 0.22).timeout.connect(func(): Sfx.play("swing_heavy" if heavy else "swing", -3.0))
	stamina_changed.emit(stamina, GameState.max_stamina())

func _do_attack_hit() -> void:
	var w: Dictionary = GameState.weapon()
	var dmg: float = w["dmg"] * _attack["mult"] * GameState.damage_mult()
	var reach: float = w["reach"] + (0.4 if _attack["heavy"] else 0.0)
	var arc: float = deg_to_rad(180.0) if (_attack["anim"].ends_with("Spin") or _attack.get("skill", false)) else deg_to_rad(75.0)
	if _attack.get("skill", false):
		reach += 1.0
	var landed: bool = false
	for e in _enemies():
		if e.dead:
			continue
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		var d: float = to.length()
		if d > reach + e.radius:
			continue
		if d > 0.3 and acos(clampf(forward().dot(to / d), -1.0, 1.0)) > arc:
			continue
		e.take_hit(dmg, self, w["poise"] * (1.6 if _attack["heavy"] else 1.0) * (3.0 if _attack.get("skill", false) else 1.0))
		systems.on_hit_landed(e)
		landed = true
	if landed:
		add_fp(8.0 if _attack.get("skill", false) else 4.0)
	if landed and cam_rig:
		cam_rig.add_shake(0.04 if _attack["heavy"] else 0.02)

func add_fp(n: float) -> void:
	fp = clampf(fp + n, 0.0, GameState.fp_max())
	fp_changed.emit(fp, GameState.fp_max())

## Ash of War: a leaping, wide, poise-breaking cleave (costs FP).
func _start_skill() -> void:
	var cost: float = 25.0
	if fp < cost:
		GameState.toast.emit("Not enough FP")
		return
	fp -= cost
	fp_changed.emit(fp, GameState.fp_max())
	var w: Dictionary = GameState.weapon()
	_attack = {"anim": "Heavy", "mult": 2.6, "heavy": true, "skill": true}
	state = S.ATTACK
	_timer = 0.0
	_hit_done = false
	var speed: float = 1.15
	_len = _anim_len("Heavy") / speed
	_play("Heavy", 0.05, speed, true)
	var dir: Vector3 = _input_dir()
	if lock_target and is_instance_valid(lock_target):
		dir = lock_target.global_position - global_position
		dir.y = 0.0
	_snap_face(dir.normalized() if dir.length() > 0.01 else forward())
	velocity.x = forward().x * 9.0
	velocity.z = forward().z * 9.0
	Sfx.play("swing_heavy", 0.0)
	Models.spark(get_tree().current_scene, global_position + Vector3(0, 0.3, 0), Color(1.0, 0.8, 0.4), 24, 3.0)

func _start_roll() -> void:
	if stamina <= 0.5:
		return
	stamina = maxf(0.0, stamina - 17.0)
	_stam_delay = 0.8
	var d: Vector3 = _input_dir()
	_roll_dir = d.normalized() if d.length() > 0.1 else forward()
	_snap_face(_roll_dir)
	state = S.ROLL
	_timer = 0.0
	_len = 0.62
	_play("Roll", 0.05, _anim_len("Roll") / _len, true)
	Sfx.play("roll", -2.0)
	stamina_changed.emit(stamina, GameState.max_stamina())

func _start_item() -> void:
	if GameState.estus <= 0:
		GameState.toast.emit("No flasks left")
		return
	state = S.USE
	_timer = 0.0
	_len = 1.1
	_heal_done = false
	_play("Drink", 0.1, _anim_len("Drink") / _len, true)

func hurt(amount: float, from: Vector3, can_block: bool = true) -> bool:
	if state == S.DEAD or state == S.BUSY:
		return false
	if state == S.ROLL and _timer > 0.04 and _timer < 0.42:
		if _timer < 0.30 and flurry_t <= 0.0 and (from - global_position).length() < 3.6:
			_flurry_rush()
		return false
	if _invuln > 0.0:
		return false
	var to_att: Vector3 = from - global_position
	to_att.y = 0.0
	if blocking and can_block and to_att.length() > 0.05 and forward().dot(to_att.normalized()) > 0.05:
		var shield: bool = GameState.weapon()["shield"]
		var red: float = 0.88 if shield else 0.6
		stamina -= amount * (0.55 if shield else 0.85)
		hp -= amount * (1.0 - red)
		Sfx.play("block", 0.0)
		Models.spark(get_tree().current_scene, global_position + Vector3(0, 1.2, 0) + forward() * 0.5, Color(1, 0.9, 0.6), 10, 3.0)
		_invuln = 0.15
		if cam_rig:
			cam_rig.add_shake(0.02)
		if stamina <= 0.0:
			stamina = 0.0
			_stagger(0.9)
		stamina_changed.emit(stamina, GameState.max_stamina())
		_check_dead()
		hp_changed.emit(hp, GameState.max_hp())
		return true
	amount /= GameState.buff_mult("def")
	hp -= amount
	_invuln = 0.35
	Sfx.play("hurt", 0.0)
	Models.hit_flash(_mesh_list, 1.0)
	_flash_t = 0.1
	if cam_rig:
		cam_rig.add_shake(0.06)
	hp_changed.emit(hp, GameState.max_hp())
	if not _check_dead():
		_stagger(0.5)
	return true

## BotW-style perfect dodge: time slows and the next strikes land faster and harder.
func _flurry_rush() -> void:
	flurry_t = 3.0
	Engine.time_scale = 0.3
	get_tree().create_timer(0.55, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	Sfx.play("bell", -2.0)
	GameState.toast.emit("Flurry Rush!")
	if cam_rig:
		cam_rig.add_shake(0.03)
	add_fp(15.0)

func _check_dead() -> bool:
	if hp <= 0.0 and state != S.DEAD:
		_die()
		return true
	return false

func _stagger(t: float) -> void:
	state = S.STAGGER
	_timer = 0.0
	_len = t
	_combo = 0
	_play("Impact", 0.05, 1.0, true)

func _die() -> void:
	state = S.DEAD
	hp = 0.0
	lock_target = null
	lock_marker.visible = false
	blocking = false
	_play("Death", 0.1, 1.0, true)
	Sfx.play("death", 2.0)
	prompt_changed.emit("")
	hp_changed.emit(0.0, GameState.max_hp())
	died.emit()

func respawn(pos: Vector3, yaw: float) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	model.rotation.y = yaw
	state = S.FREE
	_invuln = 1.0
	_combo = 0
	_buffer = ""
	refresh_stats(true)
	_play("Idle", 0.0, 1.0, true)

func set_busy(on: bool) -> void:
	if state == S.DEAD:
		return
	state = S.BUSY if on else S.FREE
	if on:
		velocity = Vector3.ZERO

func heal_full() -> void:
	hp = GameState.max_hp()
	stamina = GameState.max_stamina()
	GameState.estus = GameState.estus_max
	fp = GameState.fp_max()
	fp_changed.emit(fp, GameState.fp_max())
	hp_changed.emit(hp, GameState.max_hp())
	stamina_changed.emit(stamina, GameState.max_stamina())

# ----------------------------------------------------------------- update
func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -1.0
	if global_position.y < -25.0 and state != S.DEAD:
		hp = 0.0
		_die()
	if _invuln > 0.0:
		_invuln -= delta
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			Models.hit_flash(_mesh_list, 0.0)
	_update_lock()
	if state != S.DEAD and state != S.BUSY:
		_regen(delta)
	match state:
		S.FREE: _state_free(delta)
		S.ATTACK: _state_attack(delta)
		S.ROLL: _state_roll(delta)
		S.STAGGER: _state_stagger(delta)
		S.USE: _state_use(delta)
		S.DEAD, S.BUSY:
			velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
	move_and_slide()
	_scan_interactables()

func _regen(delta: float) -> void:
	if flurry_t > 0.0:
		flurry_t -= delta
	if fp < GameState.fp_max():
		fp = minf(GameState.fp_max(), fp + 0.6 * GameState.buff_mult("fp") * delta)
		fp_changed.emit(fp, GameState.fp_max())
	var before: float = stamina
	if _stam_delay > 0.0:
		_stam_delay -= delta
	elif not blocking:
		stamina = minf(GameState.max_stamina(), stamina + 34.0 * GameState.buff_mult("stam") * delta)
	elif blocking:
		stamina = minf(GameState.max_stamina(), stamina + 10.0 * delta)
	if absf(stamina - before) > 0.01:
		stamina_changed.emit(stamina, GameState.max_stamina())

func _consume_buffer() -> bool:
	if _buffer == "" or Time.get_ticks_msec() > _buffer_until:
		_buffer = ""
		return false
	var b: String = _buffer
	_buffer = ""
	match b:
		"light": _start_attack(false)
		"heavy": _start_attack(true)
		"roll": _start_roll()
		"item": _start_item()
		"skill": _start_skill()
	return state != S.FREE

func _state_free(delta: float) -> void:
	if GameState.in_dialogue:
		velocity.x = 0.0
		velocity.z = 0.0
		blocking = false
		_play("Idle", 0.2)
		return
	blocking = Input.is_action_pressed("block") and stamina > 0.0
	if _consume_buffer():
		return
	var dir: Vector3 = _input_dir()
	var mag: float = dir.length()
	var speed: float = RUN_SPEED if mag > 0.65 else WALK_SPEED
	if blocking:
		speed = 2.0
	var target_v: Vector3 = dir.normalized() * speed if mag > 0.05 else Vector3.ZERO
	velocity.x = move_toward(velocity.x, target_v.x, 40.0 * delta)
	velocity.z = move_toward(velocity.z, target_v.z, 40.0 * delta)
	var idle_name: String = "Idle"
	if lock_target and is_instance_valid(lock_target):
		var to: Vector3 = lock_target.global_position - global_position
		to.y = 0.0
		_face(to, delta, 12.0)
	elif mag > 0.05:
		_face(dir, delta)
	if blocking:
		_play("BlockIdle", 0.1)
	elif mag > 0.05:
		if lock_target:
			var rel: Vector3 = dir.normalized()
			var f: Vector3 = forward()
			var fwd_dot: float = f.dot(rel)
			var side: float = f.cross(rel).y
			if fwd_dot > 0.5:
				_play("Run" if speed > 3.0 else "Walk", 0.15)
			elif fwd_dot < -0.5:
				_play("Walk", 0.15)
			elif side > 0:
				_play("Strafe", 0.15)
			else:
				_play("Strafe", 0.15)
		else:
			_play("Run" if speed > 3.0 else "Walk", 0.15)
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.36 if speed > 3.0 else 0.55
			Sfx.play("step", -14.0, 0.15)
	else:
		_play(idle_name, 0.2)
	if Input.is_action_pressed("light_attack") and Inputs.touch_active and _buffer == "":
		pass

func _state_attack(delta: float) -> void:
	_timer += delta
	velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
	var hit_at: float = _len * (0.46 if _attack["heavy"] else 0.4)
	if not _hit_done and _timer >= hit_at:
		_hit_done = true
		_do_attack_hit()
	var window: float = _len * 0.55
	if _buffer != "" and Time.get_ticks_msec() <= _buffer_until and _timer >= window:
		var b: String = _buffer
		if b == "roll":
			_buffer = ""
			_start_roll()
			return
		if b == "light" and not _attack["heavy"]:
			_buffer = ""
			_combo += 1
			_start_attack(false)
			return
		if b == "heavy":
			_buffer = ""
			_combo = 0
			_start_attack(true)
			return
	if _timer >= _len:
		state = S.FREE
		_combo = 0 if _attack["heavy"] else _combo
		if _timer > _len + 0.4:
			_combo = 0

func _state_roll(delta: float) -> void:
	_timer += delta
	var t: float = _timer / _len
	var sp: float = lerpf(9.0, 3.0, t)
	velocity.x = _roll_dir.x * sp
	velocity.z = _roll_dir.z * sp
	if _timer >= _len:
		state = S.FREE
		velocity.x *= 0.2
		velocity.z *= 0.2

func _state_stagger(delta: float) -> void:
	_timer += delta
	velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	if _timer >= _len:
		state = S.FREE

func _state_use(delta: float) -> void:
	_timer += delta
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
	if not _heal_done and _timer >= _len * 0.55:
		_heal_done = true
		GameState.estus -= 1
		hp = minf(GameState.max_hp(), hp + GameState.max_hp() * 0.5)
		hp_changed.emit(hp, GameState.max_hp())
		Sfx.play("estus", 0.0)
		Models.spark(get_tree().current_scene, global_position + Vector3(0, 1.0, 0), Color(1, 0.7, 0.2), 20, 2.5)
		GameState.stats_changed.emit()
	if _timer >= _len:
		state = S.FREE

# ------------------------------------------------------------ interaction
func _scan_interactables() -> void:
	var best: Node3D = null
	var best_d: float = 1e9
	if state == S.FREE and not GameState.in_dialogue:
		for it in get_tree().get_nodes_in_group("interactable"):
			if not it.can_interact():
				continue
			var d: float = it.global_position.distance_to(global_position)
			if d < it.interact_range and d < best_d:
				best_d = d
				best = it
	if best and best.auto:
		best.interact(self)
		best = null
	_interact_target = best
	var text: String = ""
	if best:
		text = "[%s]  %s" % [Inputs.prompt("interact"), best.prompt]
	if text != _last_prompt:
		_last_prompt = text
		prompt_changed.emit(text)


static var _ret_tex: Texture2D
static func _reticle_texture() -> Texture2D:
	if _ret_tex == null:
		var n: int = 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var c := Vector2(n * 0.5 - 0.5, n * 0.5 - 0.5)
		for y in n:
			for x in n:
				var d: float = Vector2(x, y).distance_to(c)
				var a: float = 0.0
				a = maxf(a, 1.0 - clampf(absf(d - 22.0) / 1.6, 0.0, 1.0))   # outer ring
				a = maxf(a, 1.0 - clampf((d - 2.6) / 1.2, 0.0, 1.0))          # centre dot
				# four short ticks outside the ring
				var dx: float = absf(x - c.x)
				var dy: float = absf(y - c.y)
				if (dx < 1.0 and d > 25.0 and d < 30.0) or (dy < 1.0 and d > 25.0 and d < 30.0):
					a = 1.0
				img.set_pixel(x, y, Color(0.95, 0.9, 0.82, a))
		_ret_tex = ImageTexture.create_from_image(img)
	return _ret_tex
