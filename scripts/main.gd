extends Node3D
## Ashen Hollow: world assembly, game flow, menus.

const Level = preload("res://scripts/level.gd")
const Player = preload("res://scripts/player.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Npc = preload("res://scripts/npc.gd")
const Interactable = preload("res://scripts/interactable.gd")
const CameraRig = preload("res://scripts/camera_rig.gd")
const DialogueUI = preload("res://scripts/dialogue_ui.gd")
const Hud = preload("res://scripts/hud.gd")
const Touch = preload("res://scripts/touch_controls.gd")
const PostFx = preload("res://scripts/post_fx.gd")
const Models = preload("res://scripts/models.gd")
const Story = preload("res://scripts/story.gd")
const UI = preload("res://scripts/ui_style.gd")
const Systems = preload("res://scripts/systems.gd")
const CutsceneS = preload("res://scripts/cutscene.gd")

const SPAWNS := {
	"village": {"pos": Vector3(2.0, 0.1, 10.5), "yaw": PI},
	"crypt": {"pos": Vector3(5.0, 0.1, -19.0), "yaw": 0.0},
}
const BONFIRE_POS := {
	"village": Vector3(2.0, 0.0, 8.0),
	"crypt": Vector3(6.5, 0.0, -21.5),
}

var level: Level
var player: Node3D
var cam_rig: Node3D
var hud: CanvasLayer
var dialogue: CanvasLayer
var touch: CanvasLayer
var enemies: Array = []
var boss: Node3D
var menu_layer: CanvasLayer
var menu_root: Control
var env: Environment
var in_title: bool = true
var playing: bool = false
var menu_open: bool = false
var bonfire_lights: Dictionary = {}
var crest_node: Node3D
var crest_it: Node3D
var stain_node: Node3D
var stain_it: Node3D
var chest_nodes: Dictionary = {}
var title_t: float = 0.0
var boss_fight: bool = false
var systems: Node
var _died_handled: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_environment()
	_build_world()
	player = Player.new()
	add_child(player)
	cam_rig = CameraRig.new()
	add_child(cam_rig)
	player.cam_rig = cam_rig
	hud = Hud.new()
	add_child(hud)
	dialogue = DialogueUI.new()
	add_child(dialogue)
	var fx := PostFx.new()
	add_child(fx)
	touch = Touch.new()
	add_child(touch)
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 40
	menu_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu_layer)
	systems = Systems.new()
	add_child(systems)
	systems.setup(self)
	player.systems = systems
	player.fp_changed.connect(hud.set_fp)
	player.hp_changed.connect(_on_hp)
	player.stamina_changed.connect(hud.set_stamina)
	player.prompt_changed.connect(hud.set_prompt)
	player.died.connect(_on_player_died)
	dialogue.finished.connect(_on_dialogue_finished)
	GameState.gate_unlocked.connect(_on_gate_unlocked)
	GameState.ending_chosen.connect(_on_ending)
	Inputs.device_changed.connect(func(_g): hud.update_estus())
	_spawn_world_entities()
	systems.spawn_gatherables()
	_show_title()

# ----------------------------------------------------------- environment
func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.012, 0.016)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.31, 0.36)
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.055, 0.07)
	env.fog_density = 0.022
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.62
	env.adjustment_contrast = 1.2
	env.adjustment_brightness = 0.95
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.5, 0.56, 0.72)
	moon.light_energy = 0.28
	moon.rotation_degrees = Vector3(-52, -30, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 40.0
	add_child(moon)

# ------------------------------------------------------------- world
func _build_world() -> void:
	level = Level.new(self)
	# hub courtyard
	level.add_room("hub", -3, 2, 0, 3, "floor_dirt_large")
	level.add_room("hall1", -1, 1, -3, -1, "floor_tile_large")
	level.add_room("hall2", -2, 1, -6, -4, "floor_tile_large")
	level.add_room("arena", -3, 2, -10, -7, "floor_tile_large")
	level.door("h,0,0", "gate")
	level.door("h,0,-3", "open")
	level.door("h,0,-6", "fog")
	level.build()
	_decorate_hub()
	_decorate_hall1()
	_decorate_hall2()
	_decorate_arena()
	_place_wall_torches()
	_make_bonfire("village", true)
	_make_bonfire("crypt", GameState.flag("crypt_lit"))

func _flame_at(parent: Node, pos: Vector3, scale_f: float = 1.0, light: bool = true) -> void:
	var f := Models.flame(Color(1.0, 0.7, 0.25), scale_f)
	parent.add_child(f)
	f.position = pos
	if light:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.6, 0.28)
		l.light_energy = 2.6 * scale_f
		l.omni_range = 10.0
		l.omni_attenuation = 1.2
		parent.add_child(l)
		l.position = pos + Vector3(0, 0.6, 0)

func _place_wall_torches() -> void:
	var n: int = 0
	for tp in level.torch_points:
		n += 1
		if n % 3 != 0:
			continue
		var pos: Vector3 = tp["pos"]
		var inward: int = tp["inward"]
		var yaw: float = 0.0 if tp["horizontal"] else 90.0
		# torch_mounted sticks out toward +z locally; flip when the room is on the -z / -x side
		var flip: float = 0.0
		if tp["horizontal"]:
			flip = 0.0 if inward > 0 else 180.0
		else:
			flip = 90.0 if inward > 0 else -90.0
		var p: Vector3 = pos + Vector3(0, 2.1, 0)
		level.place("torch_mounted", p, flip)
		var fwd := Vector3(sin(deg_to_rad(flip)), 0, cos(deg_to_rad(flip)))
		_flame_at(level.root, p + fwd * 0.55 + Vector3(0, 0.55, 0), 0.7, n % 6 == 0)

func _decorate_hub() -> void:
	var L := level
	# barrels / crates in the corners
	L.place("barrel_large", Vector3(-10.5, 0, 14.5))
	L.place("barrel_large_decorated", Vector3(-8.7, 0, 14.8), 30)
	L.place("barrel_small_stack", Vector3(-10.8, 0, 12.2), 20)
	L.place("crates_stacked", Vector3(10.0, 0, 14.0), 10)
	L.place("box_stacked", Vector3(8.0, 0, 14.6), -20)
	L.place("barrel_small", Vector3(11.0, 0, 11.8))
	L.box(Vector3(-10.0, 1, 14.0), Vector3(3.2, 2, 2.6))
	L.box(Vector3(9.4, 1, 14.0), Vector3(3.8, 2, 2.6))
	# Brannoch's forge: table, shelves, flames
	L.place("table_long_decorated_A", Vector3(10.4, 0, 3.0), 90)
	L.box(Vector3(10.4, 0.5, 3.0), Vector3(2.4, 1, 4.2))
	L.place("shelves", Vector3(11.4, 0, 7.5), 90)
	L.place("keg", Vector3(10.4, 0, 6.2))
	_flame_at(L.root, Vector3(8.6, 0.2, 5.8), 1.0, true)
	var forge := L.place("rubble_half", Vector3(8.6, 0, 5.8), 0, 0.5)
	# Isolde's chapel corner: broken pews, candles, banners
	L.place("table_long_broken", Vector3(-9.2, 0, 3.0), 90)
	L.place("chair", Vector3(-6.0, 0, 3.0), 90)
	L.place("stool", Vector3(-8.0, 0, 7.6))
	L.place("candle_triple", Vector3(-9.5, 0, 6.2))
	L.place("candle_lit", Vector3(-9.2, 0, 8.0))
	L.place("banner_triple_red", Vector3(-6.0, 0.5, 15.5), 180)
	L.place("banner_blue", Vector3(6.0, 0.5, 15.5), 180)
	L.place("banner_shield_blue", Vector3(0.0, 0.5, 15.5), 180)
	L.box(Vector3(-9.2, 0.5, 3.0), Vector3(2.4, 1, 4.2))
	# fallen pillars / rubble to break up the space
	L.place("pillar", Vector3(-4.0, 0, 13.0))
	L.place("pillar", Vector3(8.0, 0, 9.5))
	L.box(Vector3(-4.0, 2, 13.0), Vector3(1.5, 4, 1.5))
	L.box(Vector3(8.0, 2, 9.5), Vector3(1.5, 4, 1.5))
	L.place("rubble_large", Vector3(-1.0, 0, 1.4), 0, 0.5)
	L.place("coin_stack_small", Vector3(10.0, 1.0, 4.6), 20)
	# the locked crypt gate hint: barrier segments flanking the gate
	L.place("barrier_half", Vector3(-0.3, 0, 1.6), 0)

func _decorate_hall1() -> void:
	var L := level
	for p in [Vector2(-1.0, -4.0), Vector2(5.0, -4.0), Vector2(-1.0, -9.0), Vector2(5.0, -9.0)]:
		L.place("pillar_decorated", Vector3(p.x, 0, p.y))
		L.box(Vector3(p.x, 2, p.y), Vector3(1.5, 4, 1.5))
	L.place("barrel_large", Vector3(-3.0, 0, -1.5))
	L.place("crates_stacked", Vector3(7.0, 0, -1.8), 90)
	L.box(Vector3(-3.0, 1, -1.5), Vector3(1.8, 2, 1.8))
	L.box(Vector3(6.8, 1, -1.8), Vector3(2.4, 2, 2.4))
	L.place("rubble_half", Vector3(-2.5, 0, -10.0), 20)
	L.place("candle_melted", Vector3(0.0, 0, -6.4))
	_flame_at(L.root, Vector3(-1.0, 0.1, -6.5), 0.5, true)
	# treasure chest
	var ch: Node3D = L.place("chest", Vector3(6.4, 0, -10.0), 200)
	chest_nodes["chest_hall1"] = ch
	L.box(Vector3(6.4, 0.5, -10.0), Vector3(1.7, 1, 1.2))
	_add_interactable(Vector3(6.4, 0.5, -9.2), "Open chest", &"open_chest", "chest_hall1", 2.2)

func _decorate_hall2() -> void:
	var L := level
	for p in [Vector2(-5.0, -14.0), Vector2(5.0, -14.0), Vector2(-5.0, -19.0), Vector2(3.0, -22.0)]:
		L.place("pillar", Vector3(p.x, 0, p.y))
		L.box(Vector3(p.x, 2, p.y), Vector3(1.5, 4, 1.5))
	L.place("table_medium_broken", Vector3(-5.5, 0, -22.0), 0)
	L.box(Vector3(-5.5, 0.5, -22.0), Vector3(2.4, 1, 2.4))
	L.place("bed_floor", Vector3(7.0, 0, -17.5), 90)
	L.place("keyring_hanging", Vector3(-7.5, 2.0, -17.0), 90)
	L.place("rubble_large", Vector3(1.0, 0, -12.8), 180, 0.45)
	# Brannoch's hammer: chest in the far west corner
	var ch: Node3D = L.place("chest_gold", Vector3(-7.0, 0, -22.4), 160)
	chest_nodes["chest_hammer"] = ch
	L.box(Vector3(-7.0, 0.6, -22.4), Vector3(1.8, 1.2, 1.4))
	_add_interactable(Vector3(-6.9, 0.5, -21.6), "Open chest", &"open_chest", "chest_hammer", 2.2)

func _decorate_arena() -> void:
	var L := level
	for p in [Vector2(-9.0, -28.0), Vector2(9.0, -28.0), Vector2(-9.0, -37.0), Vector2(9.0, -37.0)]:
		L.place("pillar_decorated", Vector3(p.x, 0, p.y), 0, 1.15)
		L.box(Vector3(p.x, 2, p.y), Vector3(1.8, 4, 1.8))
		_flame_at(L.root, Vector3(p.x, 1.7, p.y + (1.2 if p.y < -30.0 else -1.2)), 0.9, true)
	# altar with the Ember Crest
	L.place("table_small", Vector3(2.0, 0, -38.4), 0, 1.3)
	L.box(Vector3(2.0, 0.7, -38.4), Vector3(2.0, 1.4, 1.6))
	L.place("banner_patternA_red", Vector3(2.0, 0.5, -39.4), 0)
	L.place("banner_patternC_green", Vector3(-4.0, 0.5, -39.4), 0)
	L.place("banner_patternB_white", Vector3(8.0, 0.5, -39.4), 0)
	crest_node = Node3D.new()
	level.root.add_child(crest_node)
	crest_node.position = Vector3(2.0, 1.75, -38.4)
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	m.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.65, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.1)
	mat.emission_energy_multiplier = 4.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat
	crest_node.add_child(m)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.2)
	l.light_energy = 2.0
	l.omni_range = 8.0
	crest_node.add_child(l)
	crest_it = _add_interactable(Vector3(2.0, 0.5, -37.2), "Take the Ember Crest", &"take_crest", null, 2.6)
	crest_node.visible = false
	crest_it.enabled = false

func _add_interactable(pos: Vector3, prompt: String, method: StringName, arg: Variant, rng: float = 2.6) -> Node3D:
	var it := Interactable.new()
	it.prompt = prompt
	it.method = method
	it.arg = arg
	it.interact_range = rng
	add_child(it)
	it.add_to_group("interactable")
	it.global_position = pos
	return it

func _make_bonfire(id: String, lit: bool) -> void:
	var p: Vector3 = BONFIRE_POS[id]
	var root := Node3D.new()
	level.root.add_child(root)
	root.position = p
	level.place("sword_shield", Vector3.ZERO, 0, 1.0, root)
	var rubble := level.place("rubble_half", Vector3(0, 0, 0), 45, 0.35, root)
	var it := _add_interactable(p + Vector3(0, 0.5, 0), "Rest at bonfire" if lit else "Kindle bonfire", &"use_bonfire", id, 3.0)
	level.box(p + Vector3(0, 0.6, 0), Vector3(1.0, 1.2, 1.0))
	var f := Models.flame(Color(1.0, 0.68, 0.22), 1.6)
	root.add_child(f)
	f.position = Vector3(0, 0.35, 0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.58, 0.25)
	l.light_energy = 4.2
	l.omni_range = 13.0
	l.omni_attenuation = 1.1
	root.add_child(l)
	l.position = Vector3(0, 1.4, 0)
	bonfire_lights[id] = {"flame": f, "light": l, "it": it}
	f.emitting = lit
	l.visible = lit
	it.set_meta("id", id)

func _refresh_bonfires() -> void:
	for id in bonfire_lights:
		var lit: bool = id == "village" or GameState.flag(id + "_lit")
		bonfire_lights[id]["flame"].emitting = lit
		bonfire_lights[id]["light"].visible = lit
		bonfire_lights[id]["it"].prompt = "Rest at bonfire" if lit else "Kindle bonfire"

# ----------------------------------------------------------- entities
func _spawn_enemy(type: String, pos: Vector3, yaw: float, dormant: bool = false) -> Node3D:
	var e: Node3D = Enemy.new()
	e.setup(type, dormant)
	e.position = pos
	e.rotation.y = yaw
	add_child(e)
	e.player = player
	e.died.connect(_on_enemy_died)
	enemies.append(e)
	return e

func _spawn_world_entities() -> void:
	# NPCs
	_make_npc("maren", "Maren", "mage", Vector3(4.2, 0, 8.4), -PI * 0.6, [])
	_make_npc("brannoch", "Brannoch", "knight", Vector3(8.6, 0, 3.4), -PI * 0.5, [])
	_make_npc("isolde", "Sister Isolde", "player", Vector3(-7.4, 0, 5.6), PI * 0.6, [])
	# village: dormant dead on the outskirts
	_spawn_enemy("minion", Vector3(-9.5, 0, 12.5), 0.4, true)
	_spawn_enemy("minion", Vector3(9.5, 0, 12.0), -0.4, true)
	# first hall
	_spawn_enemy("minion", Vector3(-1.5, 0, -5.5), 0.0, true)
	_spawn_enemy("minion", Vector3(4.0, 0, -6.0), 0.0, true)
	_spawn_enemy("minion", Vector3(0.5, 0, -10.0), 0.0, true)
	_spawn_enemy("rogue", Vector3(3.0, 0, -8.5), PI, false)
	# second hall
	_spawn_enemy("warrior", Vector3(-3.0, 0, -16.0), PI, false)
	_spawn_enemy("warrior", Vector3(5.0, 0, -16.5), PI, false)
	_spawn_enemy("mage", Vector3(-4.0, 0, -21.0), 0.0, false)
	_spawn_enemy("minion", Vector3(0.0, 0, -19.5), 0.0, true)
	# boss
	if not GameState.flag("boss_dead"):
		boss = _spawn_enemy("boss", Vector3(2.0, 0, -33.0), 0.0, false)
		boss.boss_hp_changed.connect(_on_boss_hp)
		boss.boss_woke.connect(_on_boss_woke)

func _make_npc(id: String, display: String, model: String, pos: Vector3, yaw: float, keep: Array) -> void:
	var n: Node3D = Npc.new()
	n.npc_id = id
	n.display_name = display
	n.model_path = model
	n.keep = keep
	n.position = pos
	n.rotation.y = yaw
	n.player = player
	add_child(n)

# --------------------------------------------------------- game flow
func _show_title() -> void:
	in_title = true
	playing = false
	hud.set_visible_hud(false)
	touch.set_active(false)
	player.set_busy(true)
	cam_rig.target = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clear_menu()
	menu_open = true
	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(menu_root)
	# cinematic top and bottom falloff so the logo and menu read against the scene
	var top := TextureRect.new()
	top.texture = UI.vgradient(Color(0, 0, 0, 0.85), Color(0, 0, 0, 0.0))
	top.stretch_mode = TextureRect.STRETCH_SCALE
	top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 420
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(top)
	var bot := TextureRect.new()
	bot.texture = UI.vgradient(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.88))
	bot.stretch_mode = TextureRect.STRETCH_SCALE
	bot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_top = -380
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(bot)
	var title := UI.title_label("ASHEN HOLLOW", 84, UI.GOLD_BRIGHT, 16)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title.offset_top = 70
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_root.add_child(title)
	var line := UI.rule(Color(0.8, 0.7, 0.48, 0.6))
	line.set_anchors_preset(Control.PRESET_CENTER_TOP)
	line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	line.offset_top = 190
	line.offset_left = -190
	line.offset_right = 190
	menu_root.add_child(line)
	var sub := UI.label("The last flame is dying", 24, UI.MUTED)
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sub.offset_top = 202
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_root.add_child(sub)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	vb.offset_bottom = -90
	vb.add_theme_constant_override("separation", 4)
	menu_root.add_child(vb)
	var first: Button = null
	if GameState.has_save():
		var c := UI.button("Continue", 26)
		c.alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.custom_minimum_size = Vector2(300, 0)
		c.pressed.connect(_start_game.bind(true))
		vb.add_child(c)
		first = c
	var n := UI.button("New Game", 26)
	n.alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.custom_minimum_size = Vector2(300, 0)
	n.pressed.connect(_start_game.bind(false))
	vb.add_child(n)
	if first == null:
		first = n
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		var q := UI.button("Quit", 26)
		q.alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.custom_minimum_size = Vector2(300, 0)
		q.pressed.connect(func(): get_tree().quit())
		vb.add_child(q)
	var hint := UI.label("Keyboard & mouse   ·   Gamepad   ·   Touch", 16, Color(0.5, 0.47, 0.42))
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.offset_bottom = -34
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_root.add_child(hint)
	first.grab_focus()
	var sp: Dictionary = SPAWNS["village"]
	player.respawn(sp["pos"], sp["yaw"])
	player.set_busy(true)
	title_t = 0.0

func _clear_menu() -> void:
	if menu_root and is_instance_valid(menu_root):
		menu_root.queue_free()
	menu_root = null
	menu_open = false

func _start_game(load_save: bool) -> void:
	Sfx.play("book_open")
	if load_save and GameState.load_game():
		pass
	else:
		GameState.new_game()
		if GameState.has_save():
			DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH))
	_clear_menu()
	in_title = false
	playing = true
	get_tree().paused = false
	hud.set_visible_hud(true)
	touch.set_active(true)
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	cam_rig.target = player
	player.set_busy(false)
	_apply_world_state()
	_respawn_player(false)
	hud.update_souls()
	hud.update_estus()
	hud.update_quest()
	if not GameState.flag("intro_done"):
		GameState.set_flag("intro_done")
		player.set_busy(true)
		_pending_after_dialogue = "intro"
		_play_intro()
	_update_estus_hint()

var _pending_after_dialogue: String = ""

func _play_intro() -> void:
	await CutsceneS.play(self, [
		{"from": Vector3(-16, 11, 27), "to": Vector3(8, 7, 19), "look": Vector3(2, 1, 8), "look_to": Vector3(2, 2.5, 6), "dur": 5.5, "fov": 58.0, "fov_to": 50.0,
		 "who": "Ashen Hollow", "text": "The age of embers is ending. Only one flame still burns."},
		{"from": Vector3(7.5, 2.6, 14), "to": Vector3(4.2, 1.9, 11.0), "look": Vector3(2, 1.3, 8.2), "dur": 4.0, "fov": 50.0, "fov_to": 42.0,
		 "who": "", "text": "You wake beside the bonfire, remembering nothing but its warmth."},
	])
	if playing:
		dialogue.start_lines(Story.INTRO)

func _update_estus_hint() -> void:
	if not GameState.flag("hint_shown"):
		GameState.set_flag("hint_shown")
		var msg: String = "Move: Left Stick   Attack: RB / RT   Roll: B   Block: LB   Lock-on: R3" if Inputs.using_gamepad else "WASD move  |  J/LMB attack  |  K/RMB heavy  |  Space roll  |  Q block  |  Tab lock-on  |  R flask  |  E interact"
		if OS.has_feature("mobile"):
			msg = "Left side: move  |  Right side: look  |  Buttons: attack, roll, block, use"
		GameState.toast.emit(msg)

func _apply_world_state() -> void:
	if GameState.flag("gate_open"):
		level.open_gate()
	_refresh_bonfires()
	for key in chest_nodes:
		pass
	var done: bool = GameState.flag("boss_dead")
	if done and boss and is_instance_valid(boss) and not boss.dead:
		boss.queue_free()
	crest_node.visible = done and not GameState.flag("has_crest")
	crest_it.enabled = crest_node.visible
	_update_stain()

func _respawn_player(reset_enemies: bool) -> void:
	var sp: Dictionary = SPAWNS.get(GameState.bonfire, SPAWNS["village"])
	player.respawn(sp["pos"], sp["yaw"])
	cam_rig.yaw = sp["yaw"]
	cam_rig.pitch = -0.3
	player.lock_target = null
	if reset_enemies:
		_reset_enemies()
	level.seal_fog(false)
	boss_fight = false
	hud.hide_boss()

func _reset_enemies() -> void:
	for e in enemies:
		if is_instance_valid(e) and e != boss:
			if e.dead:
				e.add_to_group("enemy")
			e.reset()
	if boss and is_instance_valid(boss) and not GameState.flag("boss_dead"):
		boss.reset()
		level.seal_fog(false)

# ----------------------------------------------------------- callbacks
func _on_hp(cur: float, mx: float) -> void:
	hud.set_hp(cur, mx)

func _on_enemy_died(e: Node3D) -> void:
	if e == boss:
		boss_fight = false
		hud.hide_boss()
		level.seal_fog(false)
		hud.show_banner("HOLLOW WARDEN FELLED", UI.GOLD)
		Sfx.play("bell", 2.0)
		crest_node.visible = true
		crest_it.enabled = true
		GameState.save_game()
		Engine.time_scale = 0.35
		get_tree().create_timer(1.3, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
		await CutsceneS.play(self, [
			{"from": e.global_position + Vector3(0, 2.5, 7), "look": e.global_position + Vector3(0, 1.2, 0), "dur": 3.6, "fov": 50.0,
			 "orbit": {"center": e.global_position, "r": 7.0, "h": 2.4, "a0": 0.2, "a1": 2.2, "look_h": 1.2},
			 "who": "Hollow Warden felled", "text": "The Warden's vigil ends. Something warm stirs in the ash."},
		])
		if playing and player.state != player.S.DEAD:
			player.set_busy(true)
			dialogue.start("boss_dead")
			_pending_after_dialogue = "boss_dead"

func _on_boss_woke() -> void:
	boss_fight = true
	level.seal_fog(true)
	player.set_busy(true)
	var b: Vector3 = boss.global_position
	await CutsceneS.play(self, [
		{"from": Vector3(b.x, 3.6, b.z + 9.0), "to": Vector3(b.x, 2.5, b.z + 4.5), "look": b + Vector3(0, 2.6, 0), "dur": 2.4, "fov": 52.0, "fov_to": 38.0,
		 "who": "Ser Aldric Vael", "text": "The Hollow Warden"},
		{"from": b + Vector3(-5.5, 1.0, 4.5), "to": b + Vector3(0.8, 1.6, 5.2), "look": b + Vector3(0, 3.4, 0), "dur": 1.8, "fov": 46.0, "fov_to": 52.0,
		 "who": "", "text": ""},
	])
	if playing and player.state == player.S.BUSY and not dialogue.is_open() and not menu_open:
		player.set_busy(false)
	hud.show_boss(boss.cfg["name"], boss.hp, boss.max_hp)

func _on_boss_hp(cur: float, mx: float) -> void:
	hud.set_boss_hp(cur, mx)

func _on_player_died() -> void:
	if _died_handled:
		return
	_died_handled = true
	hud.show_died()
	hud.hide_boss()
	# drop souls
	if GameState.souls > 0:
		GameState.stain = {"souls": GameState.souls, "pos": [player.global_position.x, player.global_position.y, player.global_position.z]}
		GameState.souls = 0
		GameState.souls_changed.emit()
	await get_tree().create_timer(3.6).timeout
	if not playing:
		_died_handled = false
		return
	hud.hide_died()
	_respawn_player(true)
	_update_stain()
	_died_handled = false

func _update_stain() -> void:
	if stain_node and is_instance_valid(stain_node):
		stain_node.queue_free()
		stain_node = null
	if stain_it and is_instance_valid(stain_it):
		stain_it.queue_free()
		stain_it = null
	if GameState.stain.is_empty():
		return
	var pa: Array = GameState.stain["pos"]
	var p := Vector3(pa[0], pa[1], pa[2])
	stain_node = Node3D.new()
	add_child(stain_node)
	stain_node.global_position = p + Vector3(0, 0.1, 0)
	var f := Models.flame(Color(0.45, 0.8, 1.0), 1.0)
	stain_node.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 0.7, 1.0)
	l.omni_range = 6.0
	l.light_energy = 1.4
	stain_node.add_child(l)
	l.position = Vector3(0, 0.8, 0)
	stain_it = _add_interactable(p + Vector3(0, 0.3, 0), "Recover %d souls" % int(GameState.stain["souls"]), &"recover_stain", null, 2.4)

func _on_dialogue_finished() -> void:
	var what: String = _pending_after_dialogue
	_pending_after_dialogue = ""
	if player.state == player.S.BUSY:
		player.set_busy(false)
	hud.update_quest()
	if what == "intro":
		_update_estus_hint()

func _on_gate_unlocked() -> void:
	level.open_gate()
	Sfx.play("door", 2.0)
	if cam_rig:
		cam_rig.add_shake(0.05)

func _on_ending(which: String) -> void:
	GameState.quest_finish("flame")
	GameState.save_game()
	player.set_busy(true)
	await CutsceneS.play(self, [
		{"from": player.global_position + Vector3(2.5, 1.6, 4.0), "to": player.global_position + Vector3(8, 16, 16), "look": player.global_position + Vector3(0, 1.4, 0),
		 "look_to": player.global_position + Vector3(0, 5, -4), "dur": 6.5, "fov": 48.0, "fov_to": 62.0,
		 "who": "Ashen Hollow", "text": "Every choice leaves its ember."},
	])
	_show_epilogue(which)

func _show_epilogue(which: String) -> void:
	player.set_busy(true)
	hud.set_visible_hud(false)
	touch.set_active(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu_open = true
	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(menu_root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0, 0, 0, 0.0)
	menu_root.add_child(bg)
	var t := create_tween()
	t.tween_property(bg, "color:a", 0.93, 2.0)
	var title := UI.title_label("THE AGE OF FIRE" if which == "rekindle" else "THE AGE OF DARK", 46, UI.GOLD_BRIGHT, 12)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title.offset_top = 90
	title.modulate.a = 0.0
	menu_root.add_child(title)
	var body := UI.label(Story.EPILOGUES[which], 26, UI.PARCHMENT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(780, 0)
	body.set_anchors_preset(Control.PRESET_CENTER)
	body.grow_horizontal = Control.GROW_DIRECTION_BOTH
	body.grow_vertical = Control.GROW_DIRECTION_BOTH
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.modulate.a = 0.0
	menu_root.add_child(body)
	var b := UI.button("Return to Title", 26)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(300, 0)
	b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	b.grow_horizontal = Control.GROW_DIRECTION_BOTH
	b.grow_vertical = Control.GROW_DIRECTION_BEGIN
	b.offset_bottom = -60
	b.modulate.a = 0.0
	b.pressed.connect(func():
		_clear_menu()
		_show_title())
	menu_root.add_child(b)
	t.tween_property(title, "modulate:a", 1.0, 1.5)
	t.tween_property(body, "modulate:a", 1.0, 1.5)
	t.tween_property(b, "modulate:a", 1.0, 0.8)
	t.tween_callback(b.grab_focus)

# ----------------------------------------------------- interactions
func gather(it: Node3D, id: String) -> void:
	systems.gather(it, id)

func talk_to(_it: Node3D, npc_id: String) -> void:
	var first: String = Story.entry(npc_id, GameState)
	if first == "":
		return
	player.set_busy(true)
	dialogue.start(first)

func open_chest(it: Node3D, key: String) -> void:
	if GameState.flag(key):
		return
	GameState.set_flag(key)
	it.enabled = false
	Sfx.play("door", -4.0)
	Sfx.play("coins", 0.0)
	if key == "chest_hammer":
		GameState.set_flag("has_hammer")
		if not GameState.quest_started("hammer"):
			GameState.quest_start("hammer")
		GameState.quest_set_stage("hammer", 1)
		GameState.toast.emit("Found: Brannoch's Hammer")
	else:
		GameState.add_souls(250)
		GameState.toast.emit("Found 250 souls")
	hud.update_quest()

func take_crest(it: Node3D) -> void:
	GameState.set_flag("has_crest")
	it.enabled = false
	crest_node.visible = false
	GameState.quest_set_stage("flame", 3)
	Sfx.play("pickup", 2.0)
	hud.show_banner("EMBER CREST ACQUIRED", UI.GOLD)
	hud.update_quest()
	GameState.save_game()

func recover_stain(it: Node3D) -> void:
	if GameState.stain.is_empty():
		return
	GameState.add_souls(int(GameState.stain["souls"]))
	GameState.stain = {}
	Sfx.play("coins", 2.0)
	_update_stain()

func use_bonfire(it: Node3D) -> void:
	var id: String = it.get_meta("id")
	var lit: bool = id == "village" or GameState.flag(id + "_lit")
	if not lit:
		GameState.set_flag(id + "_lit")
		_refresh_bonfires()
		Sfx.play("bell", 0.0)
		hud.show_banner("BONFIRE LIT", UI.GOLD, 1.4)
	GameState.bonfire = id
	systems.reset_gatherables()
	player.heal_full()
	GameState.stats_changed.emit()
	_reset_enemies()
	GameState.save_game()
	_open_bonfire_menu()

func _open_bonfire_menu() -> void:
	_open_menu("Bonfire", [
		{"text": "Level Up", "call": _open_level_menu},
		{"text": "Kitchen  (cook, fuse, eat)", "call": systems.open_kitchen},
		{"text": "Quest Log", "call": _open_quest_log},
		{"text": "Leave", "call": _close_menu},
	], "Rested. Flasks restored.  Progress saved.")

func _open_level_menu() -> void:
	var cost: int = GameState.level_cost()
	var info: String = "Level %d  ->  %d     Cost: %d souls     You have: %d" % [GameState.level, GameState.level + 1, cost, GameState.souls]
	var opts: Array = []
	if GameState.souls >= cost:
		opts.append({"text": "Level Up  (+HP, +Stamina, +Damage)", "call": func():
			GameState.level_up()
			Sfx.play("bell", -4.0)
			player.refresh_stats(false)
			_close_menu()
			_open_level_menu()})
	else:
		opts.append({"text": "Not enough souls", "call": func(): pass})
	opts.append({"text": "Back", "call": func():
		_close_menu()
		_open_bonfire_menu()})
	_open_menu("Level Up", opts, info)

func _open_quest_log() -> void:
	var lines: Array = []
	for id in ["flame", "hammer", "cleanse"]:
		if GameState.quest_started(id):
			var q: Dictionary = Story.QUESTS[id]
			var status: String = "  [Complete]" if GameState.quest_done(id) else ""
			lines.append("%s%s\n   %s" % [q["title"], status, GameState.objective(id)])
	var info: String = "\n\n".join(lines) if not lines.is_empty() else "No quests yet. Speak to the people of the village."
	_open_menu("Quest Log", [{"text": "Back", "call": func():
		_close_menu()
		if _menu_return == "pause":
			_open_pause_menu()
		else:
			_open_bonfire_menu()}], info)

var _menu_return: String = "bonfire"

func _open_menu(title: String, options: Array, info: String = "") -> void:
	_clear_menu()
	menu_open = true
	_menu_return = "pause" if title == "Paused" else _menu_return
	get_tree().paused = true
	if player.state != player.S.DEAD and player.state != player.S.BUSY:
		player.set_busy(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	touch.set_active(false)
	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(menu_root)
	var dim := TextureRect.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0.88), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.18)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	gt.width = 256
	gt.height = 4
	dim.texture = gt
	dim.stretch_mode = TextureRect.STRETCH_SCALE
	dim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	menu_root.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	margin.offset_left = 64
	margin.offset_right = 64 + 520
	margin.offset_top = 56
	margin.offset_bottom = -56
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.custom_minimum_size = Vector2(520, 0)
	margin.add_child(vb)
	var t := UI.title_label(title.to_upper(), 30, UI.GOLD_BRIGHT, 6)
	vb.add_child(t)
	vb.add_child(UI.rule(Color(0.78, 0.68, 0.46, 0.7)))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	vb.add_child(gap)
	if info != "":
		var il := UI.label(info, 19, UI.MUTED)
		il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		il.custom_minimum_size = Vector2(520, 0)
		vb.add_child(il)
		var gap2 := Control.new()
		gap2.custom_minimum_size = Vector2(0, 12)
		vb.add_child(gap2)
	var first: Button = null
	for o in options:
		var b := UI.button(o["text"], 25)
		b.pressed.connect(o["call"])
		vb.add_child(b)
		if first == null:
			first = b
	if first:
		first.grab_focus()

func _close_menu() -> void:
	_clear_menu()
	get_tree().paused = false
	if playing:
		if not OS.has_feature("mobile"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		touch.set_active(true)
		if player.state == player.S.BUSY and not dialogue.is_open():
			player.set_busy(false)

func _open_pause_menu() -> void:
	_menu_return = "pause"
	_open_menu("Paused", [
		{"text": "Resume", "call": _close_menu},
		{"text": "Quest Log", "call": _open_quest_log},
		{"text": "Save and Quit to Title", "call": func():
			GameState.save_game()
			_close_menu()
			playing = false
			_reset_enemies()
			_show_title()},
	])

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var fs: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if not playing or in_title:
		return
	if event.is_action_pressed("pause") and not dialogue.is_open():
		if menu_open:
			_close_menu()
		else:
			_open_pause_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quest_log") and not menu_open and not dialogue.is_open():
		_menu_return = "pause"
		_open_quest_log()

func _process(delta: float) -> void:
	if in_title:
		title_t += delta
		var c: Vector3 = Vector3(2, 1.6, 8)
		cam_rig.global_position = c
		cam_rig.yaw = title_t * 0.12 + 0.6
		cam_rig.pitch = -0.28
		cam_rig.spring.spring_length = 9.0
		return
	cam_rig.spring.spring_length = lerpf(cam_rig.spring.spring_length, 5.8, 1.0 - exp(-4.0 * delta))
	# boss arena trigger
	if boss and is_instance_valid(boss) and not boss.dead and boss.state == boss.S.DORMANT:
		if player.global_position.z < -26.5 and player.state != player.S.DEAD:
			boss.wake()
	if boss_fight and boss and is_instance_valid(boss) and not boss.dead:
		hud.boss_bar.value = boss.hp
