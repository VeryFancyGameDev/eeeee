extends CharacterBody3D
## Skeleton enemies and the Hollow Warden boss. Data-driven by TYPES.

signal died(enemy: Node3D)
signal boss_hp_changed(cur: float, max_hp: float)
signal boss_woke

const Models = preload("res://scripts/models.gd")
const Projectile = preload("res://scripts/projectile.gd")
enum S { DORMANT, IDLE, AWAKEN, CHASE, ATTACK, RECOVER, STAGGER, DEAD }

const LOOPS := ["Idle", "Walk", "Run", "BossIdle", "BossRun", "Strafe"]

const TYPES := {
	"minion": {
		"name": "Hollow Skeleton", "model": "skeleton", "gear": ["sword"],
		"hp": 60.0, "speed": 2.4, "run": "Walk", "souls": 40, "scale": 0.92, "aggro": 11.0, "wake": 5.0,
		"stagger": 0.55, "radius": 0.5,
		"attacks": [
			{"anim": "Slash", "hit": 0.5, "dmg": 14.0, "reach": 2.0, "arc": 80.0, "speed": 1.0, "lunge": 2.0, "cd": 1.6},
			{"anim": "Backslash", "hit": 0.45, "dmg": 12.0, "reach": 2.1, "arc": 100.0, "speed": 1.0, "lunge": 1.5, "cd": 1.6},
		],
	},
	"warrior": {
		"name": "Hollow Knight", "model": "knight", "gear": ["sword", "shield"],
		"hp": 150.0, "speed": 3.2, "run": "Run", "souls": 110, "scale": 0.92, "aggro": 12.0, "wake": 6.0,
		"stagger": 0.35, "radius": 0.6, "armor": true,
		"attacks": [
			{"anim": "Slash", "hit": 0.5, "dmg": 22.0, "reach": 2.3, "arc": 80.0, "speed": 0.95, "lunge": 2.5, "cd": 1.8},
			{"anim": "Attack", "hit": 0.55, "dmg": 26.0, "reach": 2.8, "arc": 40.0, "speed": 0.95, "lunge": 5.0, "cd": 2.0},
		],
	},
	"rogue": {
		"name": "Hollow Stalker", "model": "skeleton", "gear": ["sword"],
		"hp": 80.0, "speed": 4.6, "run": "Run", "souls": 70, "scale": 0.88, "aggro": 12.0, "wake": 6.0,
		"stagger": 0.45, "radius": 0.5,
		"attacks": [
			{"anim": "Attack", "hit": 0.5, "dmg": 16.0, "reach": 2.1, "arc": 50.0, "speed": 1.3, "lunge": 4.5, "cd": 1.0},
			{"anim": "Backslash", "hit": 0.45, "dmg": 14.0, "reach": 2.1, "arc": 90.0, "speed": 1.3, "lunge": 3.0, "cd": 1.0},
		],
	},
	"mage": {
		"name": "Hollow Sorcerer", "model": "mage", "gear": [],
		"hp": 70.0, "speed": 2.6, "run": "Walk", "souls": 90, "scale": 0.88, "aggro": 16.0, "wake": 8.0,
		"stagger": 0.5, "radius": 0.5, "ranged": true,
		"attacks": [
			{"anim": "Cast1", "hit": 0.45, "dmg": 18.0, "reach": 14.0, "arc": 360.0, "speed": 1.0, "lunge": 0.0, "cd": 2.6, "ranged": true},
		],
	},
	"boss": {
		"name": "Ser Aldric Vael, the Hollow Warden", "model": "boss", "gear": [],
		"amap": {"Idle": "BossIdle", "Run": "BossRun", "Walk": "BossRun", "Impact": "BossHit", "Death": "BossDeath"},
		"hp": 900.0, "speed": 3.3, "run": "Run", "souls": 2500, "scale": 1.25, "aggro": 16.0, "wake": 14.0,
		"stagger": 0.9, "radius": 1.1, "boss": true, "poise": 7.0,
		"attacks": [
			{"anim": "BossAttack", "hit": 0.45, "dmg": 28.0, "reach": 3.8, "arc": 110.0, "speed": 1.3, "lunge": 2.0, "cd": 1.4},
			{"anim": "Slash", "hit": 0.5, "dmg": 36.0, "reach": 3.6, "arc": 80.0, "speed": 1.0, "lunge": 3.0, "cd": 1.6},
			{"anim": "Heavy", "hit": 0.5, "dmg": 30.0, "reach": 4.4, "arc": 360.0, "speed": 1.0, "lunge": 0.0, "cd": 2.0, "p2": true},
			{"anim": "BossJump", "hit": 0.62, "dmg": 42.0, "reach": 4.6, "arc": 120.0, "speed": 1.0, "lunge": 7.0, "cd": 2.2, "far": true},
		],
	},
}

var type_name: String = "minion"
var cfg: Dictionary = {}
var model: Node3D
var anim: AnimationPlayer
var hp: float = 50.0
var max_hp: float = 50.0
var state: int = S.IDLE
var dead: bool = false
var radius: float = 0.5
var start_dormant: bool = false
var player: Node3D
var home_pos: Vector3
var home_yaw: float = 0.0
var is_boss: bool = false
var phase2: bool = false
var woke: bool = false

var _cd: float = 1.0
var _timer: float = 0.0
var _len: float = 1.0
var _atk: Dictionary = {}
var _hit_done: bool = false
var _poise: float = 0.0
var _strafe: float = 1.0
var _mesh_list: Array = []
var _flash_t: float = 0.0
var _current: String = ""
var _chain: int = 0
var _eyes_mat: StandardMaterial3D
var _collision: CollisionShape3D
var frozen_t: float = 0.0
var _store: float = 0.0
var burn_t: float = 0.0
var _burn_tick: float = 0.0
var _ice_mat: StandardMaterial3D

func setup(t: String, dormant: bool) -> void:
	type_name = t
	cfg = TYPES[t]
	start_dormant = dormant

func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	is_boss = cfg.get("boss", false)
	max_hp = cfg["hp"]
	hp = max_hp
	radius = cfg["radius"]
	_collision = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42 * cfg["scale"]
	cap.height = 1.8 * cfg["scale"]
	_collision.shape = cap
	_collision.position.y = 0.9 * cfg["scale"]
	add_child(_collision)
	model = Models.real(cfg["model"])
	model.scale = Vector3.ONE * cfg["scale"]
	add_child(model)
	anim = Models.anim_player(model)
	Models.set_loops(anim, LOOPS)
	for g in cfg["gear"]:
		Models.add_gear(model, g)
	_mesh_list = Models.meshes(model)
	if is_boss:
		_tint_boss()
	home_pos = global_position
	home_yaw = rotation.y
	model.rotation.y = home_yaw
	rotation.y = 0.0
	_reset_state()

func _tint_boss() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.05, 0.05, 0.18)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.8, 0.1, 0.05)
	m.emission_energy_multiplier = 0.35
	for mesh in _mesh_list:
		if "Eyes" in mesh.name:
			var em := StandardMaterial3D.new()
			em.albedo_color = Color(1, 0.2, 0.1)
			em.emission_enabled = true
			em.emission = Color(1, 0.15, 0.05)
			em.emission_energy_multiplier = 4.0
			mesh.material_override = em
			_eyes_mat = em
		else:
			mesh.material_overlay = m
	_mesh_list = _mesh_list.filter(func(x): return not ("Eyes" in x.name))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.25, 0.1)
	l.omni_range = 7.0
	l.light_energy = 1.2
	l.position = Vector3(0, 2.4, 0)
	add_child(l)

func _reset_state() -> void:
	frozen_t = 0.0
	burn_t = 0.0
	_store = 0.0
	if anim:
		anim.speed_scale = 1.0
	for m in _mesh_list:
		m.material_overlay = null
	dead = false
	hp = max_hp
	phase2 = false
	woke = false
	_poise = 0.0
	_chain = 0
	_cd = 1.0
	velocity = Vector3.ZERO
	_collision.set_deferred("disabled", false)
	if not is_in_group("enemy"):
		add_to_group("enemy")
	visible = true
	if start_dormant:
		state = S.DORMANT
		_play("StandUp", 0.0)
		if anim:
			anim.seek(0.0, true)
			anim.pause()
	elif is_boss:
		state = S.DORMANT
		_play("Idle", 0.0)
	else:
		state = S.IDLE
		_play("Idle", 0.0)

func reset() -> void:
	global_position = home_pos
	model.rotation.y = home_yaw
	_reset_state()

# ---------------------------------------------------------------- helpers
func _play(name: String, blend: float = 0.15, speed: float = 1.0, force: bool = false) -> void:
	name = cfg.get("amap", {}).get(name, name)
	if anim == null or not anim.has_animation(name):
		return
	if _current == name and not force and anim.is_playing():
		anim.speed_scale = speed
		return
	_current = name
	anim.play(name, blend, speed)

func _alen(name: String) -> float:
	name = cfg.get("amap", {}).get(name, name)
	if anim and anim.has_animation(name):
		return anim.get_animation(name).length
	return 1.0

func forward() -> Vector3:
	return Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))

func _to_player() -> Vector3:
	var d: Vector3 = player.global_position - global_position
	d.y = 0.0
	return d

func _face(dir: Vector3, delta: float, rate: float = 8.0) -> void:
	if dir.length() < 0.01:
		return
	model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-rate * delta))

func wake() -> void:
	if state != S.DORMANT:
		return
	woke = true
	state = S.AWAKEN
	_timer = 0.0
	if is_boss:
		_len = 4.6
		_play("Yell", 0.2, 1.0, true)
		boss_woke.emit()
		return
	var a: String = "StandUp"
	_len = _alen(a) / 1.2
	_play(a, 0.1, 1.2, true)
	Sfx.play_at("creak", global_position, -4.0)

# ------------------------------------------------------------------ combat
func take_hit(dmg: float, attacker: Node3D, poise_dmg: float) -> void:
	if dead:
		return
	if frozen_t > 0.0:
		_store += dmg
		Sfx.play_at("hit", global_position, 0.0)
		Models.spark(get_tree().current_scene, global_position + Vector3(0, 1.1 * cfg["scale"], 0), Color(0.6, 0.85, 1.0), 10, 3.0)
		return
	if state == S.DORMANT:
		wake()
	if attacker and attacker.has_method("add_fp"):
		var to_att: Vector3 = attacker.global_position - global_position
		to_att.y = 0.0
		if state == S.STAGGER or (is_boss and _poise <= 0.0 and state == S.RECOVER):
			dmg *= 1.7 if is_boss else 2.3
			GameState.toast.emit("Critical hit")
		elif to_att.length() > 0.1 and forward().dot(to_att.normalized()) < -0.35:
			dmg *= 1.5
			GameState.toast.emit("Backstab")
	hp -= dmg
	Sfx.play_at("hit", global_position, 2.0)
	Models.spark(get_tree().current_scene, global_position + Vector3(0, 1.1 * cfg["scale"], 0), Color(1, 0.8, 0.5), 16, 4.5)
	Models.hit_flash(_mesh_list, 1.0)
	_flash_t = 0.08
	if is_boss:
		boss_hp_changed.emit(maxf(hp, 0.0), max_hp)
		if not phase2 and hp < max_hp * 0.5 and hp > 0.0:
			_enter_phase2()
	if hp <= 0.0:
		_die()
		return
	var interrupt: bool = false
	if is_boss:
		_poise += poise_dmg
		if _poise >= cfg["poise"] and state != S.AWAKEN:
			_poise = 0.0
			interrupt = true
	elif cfg.get("armor", false) and state == S.ATTACK and _timer / _len > 0.35:
		interrupt = false
	else:
		interrupt = state != S.AWAKEN
	if interrupt:
		state = S.STAGGER
		_timer = 0.0
		_len = cfg["stagger"]
		_play("Impact", 0.05, 1.0, true)
		velocity = -forward() * 2.0

func freeze(t: float) -> void:
	if dead or state == S.DORMANT:
		return
	frozen_t = t
	_store = 0.0
	if anim:
		anim.speed_scale = 0.0
	if _ice_mat == null:
		_ice_mat = StandardMaterial3D.new()
		_ice_mat.albedo_color = Color(0.5, 0.8, 1.0, 0.35)
		_ice_mat.emission_enabled = true
		_ice_mat.emission = Color(0.3, 0.6, 1.0)
		_ice_mat.emission_energy_multiplier = 1.4
		_ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for m in _mesh_list:
		m.material_overlay = _ice_mat

func _unfreeze() -> void:
	frozen_t = 0.0
	if anim:
		anim.speed_scale = 1.0
	for m in _mesh_list:
		m.material_overlay = null
	if _store > 0.0 and not dead:
		var burst: float = _store * 1.5
		_store = 0.0
		Sfx.play_at("boom", global_position, 2.0)
		Models.spark(get_tree().current_scene, global_position + Vector3(0, 1.2, 0), Color(0.6, 0.85, 1.0), 40, 6.0)
		var pl = get_tree().get_first_node_in_group("player")
		take_hit(burst, pl if pl else null, 8.0)

func ignite(t: float) -> void:
	burn_t = t

func _enter_phase2() -> void:
	phase2 = true
	if _eyes_mat:
		_eyes_mat.emission_energy_multiplier = 9.0
	state = S.AWAKEN
	_timer = 0.0
	_len = 1.5
	_play("Yell", 0.1, 1.0, true)
	Sfx.play_at("boom", global_position, 4.0)
	var cam = get_tree().current_scene.get("cam_rig")
	if cam:
		cam.add_shake(0.12)
	GameState.toast.emit("The Warden's fury awakens")

func _die() -> void:
	dead = true
	state = S.DEAD
	remove_from_group("enemy")
	_collision.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	_play("Death" if is_boss or randf() < 0.5 else "Death2", 0.05, 1.0, true)
	GameState.add_souls(cfg["souls"])
	GameState.roll_drops(type_name)
	Sfx.play("coins", -2.0)
	Models.hit_flash(_mesh_list, 0.0)
	GameState.on_enemy_killed(is_boss)
	if is_boss:
		boss_hp_changed.emit(0.0, max_hp)
	died.emit(self)

func _pick_attack(dist: float) -> Dictionary:
	var options: Array = []
	for a in cfg["attacks"]:
		if a.get("p2", false) and not phase2 and dist > 2.5:
			continue
		if a.get("far", false) and dist < 4.5:
			continue
		if dist > a["reach"] + 0.6 and not a.get("far", false) and not a.get("ranged", false):
			continue
		options.append(a)
	if options.is_empty():
		return {}
	return options[randi() % options.size()]

func _begin_attack(a: Dictionary) -> void:
	_atk = a
	state = S.ATTACK
	_timer = 0.0
	_hit_done = false
	var sp: float = a["speed"] * (1.25 if phase2 else 1.0)
	_len = _alen(a["anim"]) / sp
	_play(a["anim"], 0.1, sp, true)
	var d: Vector3 = _to_player()
	if d.length() > 0.1:
		model.rotation.y = atan2(d.x, d.z)
	Sfx.play_at("swing_heavy" if is_boss else "swing", global_position, -2.0)

func _strike() -> void:
	if _atk.get("ranged", false):
		var p := Projectile.new()
		get_tree().current_scene.add_child(p)
		p.global_position = global_position + Vector3(0, 1.4, 0) + forward() * 0.8
		var tgt: Vector3 = player.global_position + Vector3(0, 1.0, 0)
		p.velocity = (tgt - p.global_position).normalized() * 9.0
		p.damage = _atk["dmg"]
		p.player = player
		Sfx.play_at("latch", global_position, 0.0)
		return
	var to: Vector3 = _to_player()
	var d: float = to.length()
	var reach: float = _atk["reach"] + 0.3
	var hit: bool = d <= reach
	if hit and _atk["arc"] < 359.0 and d > 0.3:
		hit = acos(clampf(forward().dot(to / d), -1.0, 1.0)) <= deg_to_rad(_atk["arc"] * 0.5 + 15.0)
	if hit:
		var dmg: float = _atk["dmg"] * (1.15 if phase2 else 1.0)
		if player.hurt(dmg, global_position):
			Sfx.play_at("hit_metal", player.global_position, 0.0)
	if is_boss and _atk["anim"] == "BossJump":
		var cam = get_tree().current_scene.get("cam_rig")
		if cam:
			cam.add_shake(0.08)
		Sfx.play_at("boom", global_position, 3.0)
		Models.spark(get_tree().current_scene, global_position + forward() * 3.0, Color(0.9, 0.5, 0.3), 24, 5.0)

# ------------------------------------------------------------------ update
func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 28.0 * delta
	else:
		velocity.y = -1.0
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			Models.hit_flash(_mesh_list, 0.0)
	if player == null or not is_instance_valid(player):
		move_and_slide()
		return
	if frozen_t > 0.0:
		frozen_t -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		if frozen_t <= 0.0:
			_unfreeze()
		return
	if burn_t > 0.0 and not dead:
		burn_t -= delta
		_burn_tick -= delta
		if _burn_tick <= 0.0:
			_burn_tick = 0.5
			hp -= 5.0 + max_hp * 0.01
			Models.spark(get_tree().current_scene, global_position + Vector3(0, 1.0, 0), Color(1, 0.5, 0.15), 6, 2.0)
			if is_boss:
				boss_hp_changed.emit(maxf(hp, 0.0), max_hp)
			if hp <= 0.0:
				_die()
				return
	var ph: bool = player.state == player.S.DEAD
	match state:
		S.DORMANT: _st_dormant()
		S.IDLE: _st_idle(delta, ph)
		S.AWAKEN: _st_awaken(delta)
		S.CHASE: _st_chase(delta, ph)
		S.ATTACK: _st_attack(delta)
		S.RECOVER: _st_recover(delta, ph)
		S.STAGGER: _st_stagger(delta)
		S.DEAD:
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
	move_and_slide()

func _st_dormant() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if player.state == player.S.DEAD:
		return
	if _to_player().length() < cfg["wake"]:
		wake()

func _st_idle(delta: float, player_dead: bool) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
	_play("Idle", 0.2)
	if not player_dead and _to_player().length() < cfg["aggro"]:
		state = S.CHASE

func _st_awaken(delta: float) -> void:
	_timer += delta
	velocity.x = 0.0
	velocity.z = 0.0
	if _timer >= _len:
		state = S.CHASE
		if is_boss and not phase2:
			GameState.toast.emit(cfg["name"])

func _st_chase(delta: float, player_dead: bool) -> void:
	if player_dead:
		state = S.IDLE
		return
	var to: Vector3 = _to_player()
	var d: float = to.length()
	if d > cfg["aggro"] * 2.2 and not is_boss:
		state = S.IDLE
		return
	_cd -= delta
	var spd: float = cfg["speed"] * (1.25 if phase2 else 1.0)
	var dir: Vector3 = to.normalized() if d > 0.01 else Vector3.ZERO
	_face(dir, delta, 9.0)
	if cfg.get("ranged", false):
		var want: float = 8.0
		if d < want - 2.0:
			velocity.x = -dir.x * spd
			velocity.z = -dir.z * spd
			_play("Walk", 0.2)
		elif d > want + 4.0:
			velocity.x = dir.x * spd
			velocity.z = dir.z * spd
			_play(cfg["run"], 0.2)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			_play("Idle", 0.2)
		if _cd <= 0.0 and d < 16.0:
			_cd = cfg["attacks"][0]["cd"]
			_begin_attack(cfg["attacks"][0])
		return
	var in_range: bool = d < 2.6 * cfg["scale"] + (0.8 if is_boss else 0.0)
	if _cd <= 0.0:
		var a: Dictionary = _pick_attack(d)
		if not a.is_empty():
			_begin_attack(a)
			return
	if in_range and _cd > 0.0:
		# circle the player while waiting for the cooldown
		var side: Vector3 = Vector3(-dir.z, 0, dir.x) * _strafe
		velocity.x = side.x * spd * 0.55
		velocity.z = side.z * spd * 0.55
		_play("Strafe", 0.2)
		if randf() < 0.004:
			_strafe = -_strafe
	else:
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
		_play(cfg["run"], 0.2, 1.0)

func _st_attack(delta: float) -> void:
	_timer += delta
	var hit_at: float = _len * _atk["hit"]
	var lunge: float = _atk.get("lunge", 0.0)
	var t: float = _timer / _len
	if t < _atk["hit"] and t > _atk["hit"] - 0.25 and lunge > 0.0:
		velocity.x = forward().x * lunge
		velocity.z = forward().z * lunge
	else:
		velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)
	if t < _atk["hit"] * 0.6 and not _atk.get("ranged", false):
		_face(_to_player(), delta, 4.0)
	if not _hit_done and _timer >= hit_at:
		_hit_done = true
		_strike()
	if _timer >= _len:
		_cd = _atk["cd"] * (0.65 if phase2 else 1.0)
		if is_boss and phase2 and _chain < 1 and randf() < 0.6:
			_chain += 1
			var a: Dictionary = _pick_attack(_to_player().length())
			if not a.is_empty():
				_begin_attack(a)
				return
		_chain = 0
		state = S.RECOVER
		_timer = 0.0
		_len = 0.45

func _st_recover(delta: float, player_dead: bool) -> void:
	_timer += delta
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
	_play("Idle_Combat" if anim and anim.has_animation("Idle_Combat") else "Idle", 0.2)
	if _timer >= _len:
		state = S.IDLE if player_dead else S.CHASE

func _st_stagger(delta: float) -> void:
	_timer += delta
	velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
	if _timer >= _len:
		state = S.CHASE
		_cd = maxf(_cd, 0.4)
