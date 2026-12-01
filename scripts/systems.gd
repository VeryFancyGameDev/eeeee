extends Node
## Gameplay systems layered on the core combat: gathering + cooking (Genshin), Stasis and
## Fuse (BotW / TotK), dish buffs, and the on-screen status read-out.

const UI = preload("res://scripts/ui_style.gd")
const Models = preload("res://scripts/models.gd")

const STASIS_CD := 16.0
const GATHER := [
	["herb", Vector3(-5.5, 0, 9.5)], ["herb", Vector3(6.5, 0, 10.5)], ["herb", Vector3(-9.5, 0, 2.5)],
	["herb", Vector3(-6.5, 0, -14.0)],
	["mushroom", Vector3(-2.0, 0, -9.0)], ["mushroom", Vector3(5.0, 0, -12.0)], ["mushroom", Vector3(-5.0, 0, -19.0)],
	["pepper", Vector3(9.5, 0, 6.0)], ["pepper", Vector3(7.0, 0, -18.0)], ["pepper", Vector3(-8.0, 0, 7.0)],
]
const COLORS := {"herb": Color(0.35, 0.9, 0.4), "mushroom": Color(0.7, 0.55, 1.0), "pepper": Color(1.0, 0.45, 0.15)}

var game: Node
var stasis_cd: float = 0.0
var _nodes: Array = []   # {"it": Interactable, "vis": Node3D}
var _status_layer: CanvasLayer
var _status: Label
var _status_t: float = 0.0

func setup(g: Node) -> void:
	game = g
	_status_layer = CanvasLayer.new()
	_status_layer.layer = 11
	add_child(_status_layer)
	_status = UI.label("", 17, UI.MUTED)
	_status.position = Vector2(34, 74)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_layer.add_child(_status)

# ------------------------------------------------------------ gathering
func set_status_visible(on: bool) -> void:
	_status_layer.visible = on

func spawn_gatherables() -> void:
	for g in GATHER:
		var id: String = g[0]
		var it: Node3D = game._add_interactable(g[1] + Vector3(0, 0.3, 0), "Gather " + GameState.ING[id], &"gather", id, 2.0)
		var vis := Node3D.new()
		it.add_child(vis)
		var mi := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.14
		sp.height = 0.28
		mi.mesh = sp
		var m := StandardMaterial3D.new()
		m.albedo_color = COLORS[id].darkened(0.4)
		m.emission_enabled = true
		m.emission = COLORS[id]
		m.emission_energy_multiplier = 2.2
		mi.material_override = m
		vis.add_child(mi)
		var l := OmniLight3D.new()
		l.light_color = COLORS[id]
		l.omni_range = 3.0
		l.light_energy = 0.8
		vis.add_child(l)
		_nodes.append({"it": it, "vis": vis})

func gather(it: Node3D, id: String) -> void:
	GameState.add_item(id)
	it.enabled = false
	for n in _nodes:
		if n["it"] == it:
			n["vis"].visible = false
	Sfx.play("pickup", -2.0)
	GameState.toast.emit("Gathered " + GameState.ING[id])

func reset_gatherables() -> void:
	for n in _nodes:
		n["it"].enabled = true
		n["vis"].visible = true

# ---------------------------------------------------------------- tick
func _process(delta: float) -> void:
	if game == null or not game.playing or get_tree().paused:
		return
	var p: Node3D = game.player
	if stasis_cd > 0.0:
		stasis_cd = maxf(0.0, stasis_cd - delta)
	for k in GameState.buffs.keys():
		GameState.buffs[k]["t"] -= delta
		if GameState.buffs[k]["t"] <= 0.0:
			GameState.buffs.erase(k)
	if GameState.buffs.has("regen") and p.state != p.S.DEAD:
		p.hp = minf(GameState.max_hp(), p.hp + GameState.buffs["regen"]["v"] * delta)
		p.hp_changed.emit(p.hp, GameState.max_hp())
	_status_t -= delta
	if _status_t <= 0.0:
		_status_t = 0.2
		_refresh_status()

func _refresh_status() -> void:
	var lines: Array = []
	var stasis_key: String = Inputs.prompt("stasis")
	lines.append("Stasis [%s]  %s" % [stasis_key, "ready" if stasis_cd <= 0.0 else "%ds" % ceili(stasis_cd)])
	var names := {"atk": "Damage", "def": "Guard", "stam": "Stamina regen", "regen": "Regen", "fp": "FP regen"}
	for k in GameState.buffs:
		var t: int = int(GameState.buffs[k]["t"])
		lines.append("%s  %d:%02d" % [names.get(k, k), t / 60, t % 60])
	if not GameState.fuse.is_empty():
		lines.append("Fused: %s  x%d" % [GameState.ING[GameState.fuse["id"]], int(GameState.fuse["hits"])])
	_status.text = "\n".join(lines)

# ------------------------------------------------------------- stasis
func try_stasis(p: Node3D) -> void:
	if stasis_cd > 0.0:
		GameState.toast.emit("Stasis recharging")
		return
	var t: Node3D = p.lock_target if is_instance_valid(p.lock_target) else null
	if t == null or t.dead:
		var best: float = 14.0
		for e in get_tree().get_nodes_in_group("enemy"):
			if e.dead or e.state == e.S.DORMANT:
				continue
			var to: Vector3 = e.global_position - p.global_position
			var d: float = to.length()
			if d < best and p.forward().dot(to.normalized()) > 0.2:
				best = d
				t = e
	if t == null:
		GameState.toast.emit("No target for Stasis")
		return
	stasis_cd = STASIS_CD
	t.freeze(2.5 if t.is_boss else 5.0)
	Sfx.play("bell", -6.0)
	GameState.toast.emit("Stasis: strike it, then watch the force release")

# ------------------------------------------------------------- fuse
func on_hit_landed(target: Node3D) -> void:
	if GameState.fuse.is_empty():
		return
	if GameState.fuse["id"] == "pepper" and target.has_method("ignite"):
		target.ignite(3.0)
	GameState.fuse["hits"] = int(GameState.fuse["hits"]) - 1
	if int(GameState.fuse["hits"]) <= 0:
		GameState.toast.emit("%s crumbles away" % GameState.ING[GameState.fuse["id"]])
		GameState.fuse = {}

# ------------------------------------------------------------- dishes
func _dish_order() -> Array:
	return ["dish_feast", "dish_roast", "dish_skewer", "dish_tea", "dish_broth", "dish_mess"]

func quick_eat() -> void:
	var p: Node3D = game.player
	if p.state != p.S.FREE:
		return
	for id in _dish_order():
		if GameState.item_count(id) > 0:
			eat(id)
			return
	GameState.toast.emit("No cooked dishes. Gather ingredients and cook at a bonfire.")

func eat(id: String) -> void:
	if not GameState.take_item(id):
		return
	var p: Node3D = game.player
	var r: Dictionary = {"heal": 0.10, "buffs": {}}
	for rr in GameState.RECIPES:
		if "dish_" + rr["id"] == id:
			r = rr
	if r.get("heal", 0.0) > 0.0:
		p.hp = minf(GameState.max_hp(), p.hp + GameState.max_hp() * r["heal"])
		p.hp_changed.emit(p.hp, GameState.max_hp())
	if r.get("fp", 0.0) > 0.0:
		p.fp = GameState.fp_max()
		p.fp_changed.emit(p.fp, GameState.fp_max())
	for k in r.get("buffs", {}):
		var b: Array = r["buffs"][k]
		GameState.buffs[k] = {"v": b[0], "t": b[1]}
	Sfx.play("estus", -2.0)
	Models.spark(game, p.global_position + Vector3(0, 1.2, 0), Color(1.0, 0.85, 0.4), 18, 2.0)
	GameState.toast.emit("Ate " + GameState.item_name(id))

# ------------------------------------------------------------- kitchen UI
func open_kitchen() -> void:
	var opts: Array = []
	for r in GameState.RECIPES:
		var ok: bool = true
		var need: Array = []
		for k in r["req"]:
			var have: int = GameState.item_count(k)
			if have < r["req"][k]:
				ok = false
			need.append("%s %d/%d" % [GameState.ING[k], have, r["req"][k]])
		var label: String = "%s   (%s)" % [r["name"], ", ".join(need)]
		if ok:
			opts.append({"text": "Cook: " + label, "call": func(): cook(r)})
		else:
			opts.append({"text": "- " + label, "call": func(): pass})
	opts.append({"text": "Fuse Weapon", "call": open_fuse})
	opts.append({"text": "Eat a Dish", "call": open_eat})
	opts.append({"text": "Back", "call": game._open_bonfire_menu})
	var info := "Cooking: stop the marker inside the glowing zone for a Delicious dish (two servings).\nPantry: "
	var have_bits: Array = []
	for k in GameState.ING:
		if GameState.item_count(k) > 0:
			have_bits.append("%s x%d" % [GameState.ING[k], GameState.item_count(k)])
	info += ", ".join(have_bits) if have_bits.size() else "empty"
	game._open_menu("Kitchen", opts, info)

func open_fuse() -> void:
	var opts: Array = []
	for k in GameState.FUSES:
		var f: Dictionary = GameState.FUSES[k]
		var t: String = "%s x%d  -  %s, %d hits" % [GameState.ING[k], GameState.item_count(k), f["desc"], f["hits"]]
		if GameState.item_count(k) > 0:
			opts.append({"text": "Fuse " + t, "call": func():
				GameState.take_item(k)
				GameState.fuse = {"id": k, "hits": f["hits"]}
				Sfx.play("latch", -2.0)
				GameState.toast.emit("Fused %s to your sword" % GameState.ING[k])
				open_kitchen()})
		else:
			opts.append({"text": "- " + t, "call": func(): pass})
	opts.append({"text": "Back", "call": open_kitchen})
	var cur: String = "Nothing fused." if GameState.fuse.is_empty() else "Currently fused: %s (%d hits left)." % [GameState.ING[GameState.fuse["id"]], int(GameState.fuse["hits"])]
	game._open_menu("Fuse Weapon", opts, cur + " Fusing replaces the current material.")

func open_eat() -> void:
	var opts: Array = []
	for id in _dish_order():
		if GameState.item_count(id) > 0:
			opts.append({"text": "%s x%d" % [GameState.item_name(id), GameState.item_count(id)], "call": func():
				eat(id)
				open_eat()})
	if opts.is_empty():
		opts.append({"text": "No dishes cooked yet", "call": func(): pass})
	opts.append({"text": "Back", "call": open_kitchen})
	game._open_menu("Eat", opts, "Dishes heal and grant timed bonuses. Quick-eat in the field with %s." % Inputs.prompt("eat"))

# ----------------------------------------------------------- cook game
class Cook extends Node:
	signal done(quality: int)
	var marker: ColorRect
	var bar_w: float = 560.0
	var x: float = 0.0
	var dir: float = 1.0
	var zone: float = 0.5
	var speed: float = 1.15
	var t0: int = 0
	var finished: bool = false
	func _process(dt: float) -> void:
		x += dir * speed * dt
		if x > 1.0:
			x = 1.0
			dir = -1.0
		elif x < 0.0:
			x = 0.0
			dir = 1.0
		marker.position.x = x * bar_w - 3.0
	func _input(e: InputEvent) -> void:
		if finished or Time.get_ticks_msec() - t0 < 450:
			return
		var hit: bool = e.is_action_pressed("interact") or e.is_action_pressed("ui_accept") or e.is_action_pressed("roll")
		if e is InputEventMouseButton and e.pressed:
			hit = true
		if e is InputEventScreenTouch and e.pressed:
			hit = true
		if hit:
			finished = true
			var d: float = absf(x - zone)
			done.emit(2 if d < 0.06 else (1 if d < 0.15 else 0))

func cook(r: Dictionary) -> void:
	game._clear_menu()
	var layer := CanvasLayer.new()
	layer.layer = 45
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	game.add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var title := UI.title_label("COOKING  -  " + String(r["name"]).to_upper(), 28, UI.GOLD_BRIGHT, 6)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title.offset_top = 170
	root.add_child(title)
	var bar := ColorRect.new()
	bar.color = Color(0.12, 0.1, 0.08, 0.95)
	bar.size = Vector2(560, 22)
	bar.set_anchors_preset(Control.PRESET_CENTER)
	bar.position = Vector2(-280, -11)
	root.add_child(bar)
	var c := Cook.new()
	c.zone = randf_range(0.25, 0.75)
	c.bar_w = 560.0
	for w in [[0.15, Color(0.55, 0.45, 0.2, 0.9)], [0.06, Color(1.0, 0.85, 0.4, 1.0)]]:
		var z := ColorRect.new()
		z.color = w[1]
		z.size = Vector2(560.0 * w[0] * 2.0, 22)
		z.position = Vector2(560.0 * (c.zone - w[0]), 0)
		bar.add_child(z)
	c.marker = ColorRect.new()
	c.marker.color = Color(0.95, 0.95, 0.95)
	c.marker.size = Vector2(6, 38)
	c.marker.position = Vector2(-3, -8)
	bar.add_child(c.marker)
	var hint := UI.label("Press %s when the marker is in the glow" % Inputs.prompt("interact"), 20, UI.MUTED)
	hint.set_anchors_preset(Control.PRESET_CENTER)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.position = Vector2(-190, 50)
	root.add_child(hint)
	c.t0 = Time.get_ticks_msec()
	layer.add_child(c)
	var q: int = await c.done
	for k in r["req"]:
		GameState.take_item(k, r["req"][k])
	var id: String = "dish_" + r["id"]
	var msg: String
	match q:
		2:
			GameState.add_item(id, 2)
			msg = "Delicious!  2x " + r["name"]
			Sfx.play("bell", -4.0)
		1:
			GameState.add_item(id)
			msg = "Cooked  " + r["name"]
			Sfx.play("pickup", 0.0)
		_:
			GameState.add_item("dish_mess")
			msg = "Burnt... Charred Mess"
			Sfx.play("hurt", -6.0)
	var res := UI.title_label(msg, 34, UI.GOLD_BRIGHT if q > 0 else UI.BLOOD, 4)
	res.set_anchors_preset(Control.PRESET_CENTER)
	res.grow_horizontal = Control.GROW_DIRECTION_BOTH
	res.position = Vector2(-200, 100)
	root.add_child(res)
	await get_tree().create_timer(1.3, true).timeout
	layer.queue_free()
	open_kitchen()
