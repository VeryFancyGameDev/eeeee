extends RefCounted
## Builds the dungeon from KayKit Dungeon Remastered pieces on a 4 m tile grid.
## Rooms are rectangles of tiles; walls are generated wherever two rooms (or a
## room and the void) meet, with doors cut where requested.

const DG := "res://assets/dungeon/"
const TILE := 4.0

var root: Node3D
var body: StaticBody3D
var tile_room: Dictionary = {}     # Vector2i -> room id
var doors: Dictionary = {}         # edge key -> "open" | "gate" | "fog"
var floors: Dictionary = {}        # room id -> floor piece name
var _cache: Dictionary = {}
var gate_node: Node3D
var gate_body: CollisionShape3D
var fog_shapes: Array = []
var fog_nodes: Array = []
var torch_points: Array = []

func _init(parent: Node3D) -> void:
	root = Node3D.new()
	root.name = "Level"
	parent.add_child(root)
	body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)

func piece(name: String) -> PackedScene:
	if _cache.has(name):
		return _cache[name]
	var p: String = DG + name + ".gltf.glb"
	if not ResourceLoader.exists(p):
		p = DG + name + ".glb"
	var ps: PackedScene = load(p) if ResourceLoader.exists(p) else null
	if ps == null:
		push_warning("Missing dungeon piece: " + name)
	_cache[name] = ps
	return ps

static var _mats := {}

static func _pbr_mat(kind: String) -> StandardMaterial3D:
	if not _mats.has(kind):
		var m := StandardMaterial3D.new()
		var d := "res://assets/real/tex/%s_" % kind
		m.albedo_texture = load(d + "Color.jpg")
		m.normal_enabled = true
		m.normal_texture = load(d + "NormalGL.jpg")
		m.roughness_texture = load(d + "Roughness.jpg")
		m.albedo_color = Color(0.72, 0.68, 0.64)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.45, 0.45, 0.45) if kind == "brick" else Vector3(0.35, 0.35, 0.35)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats[kind] = m
	return _mats[kind]

## Swap KayKit's flat-colour stone for scanned PBR brick / paving on architecture pieces.
static func _pbr(n: Node, piece_name: String) -> void:
	var kind := ""
	if piece_name.contains("floor") or piece_name.contains("stairs") or piece_name.contains("platform"):
		kind = "paving"
	elif piece_name.contains("wall") or piece_name.contains("pillar") or piece_name.contains("column") or piece_name.contains("arch") or piece_name.contains("gate"):
		kind = "brick"
	if kind == "":
		return
	for c in n.find_children("*", "MeshInstance3D", true, false):
		c.material_override = _pbr_mat(kind)

func place(name: String, pos: Vector3, yaw_deg: float = 0.0, scale_f: float = 1.0, parent: Node = null) -> Node3D:
	var ps := piece(name)
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	_pbr(n, name)
	(parent if parent else root).add_child(n)
	n.position = pos
	n.rotation.y = deg_to_rad(yaw_deg)
	n.scale = Vector3.ONE * scale_f
	return n

func box(center: Vector3, size: Vector3, yaw_deg: float = 0.0) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	cs.rotation.y = deg_to_rad(yaw_deg)
	body.add_child(cs)
	return cs

func add_room(id: String, i0: int, i1: int, j0: int, j1: int, floor_piece: String) -> void:
	floors[id] = floor_piece
	for i in range(i0, i1 + 1):
		for j in range(j0, j1 + 1):
			tile_room[Vector2i(i, j)] = id

func door(key: String, kind: String) -> void:
	doors[key] = kind

func _room_at(i: int, j: int) -> String:
	return tile_room.get(Vector2i(i, j), "")

func build() -> void:
	# floors
	var rooms_bounds: Dictionary = {}
	for t in tile_room:
		var id: String = tile_room[t]
		var c := Vector3(t.x * TILE + TILE * 0.5, 0.0, t.y * TILE + TILE * 0.5)
		var fp: String = floors[id]
		if id == "hub" and randf() < 0.18:
			fp = "floor_dirt_large_rocky"
		place(fp, c)
		if not rooms_bounds.has(id):
			rooms_bounds[id] = Rect2i(t, Vector2i.ONE)
		else:
			rooms_bounds[id] = (rooms_bounds[id] as Rect2i).expand(t).expand(t + Vector2i.ONE)
	for id in rooms_bounds:
		var r: Rect2i = rooms_bounds[id]
		var sz := Vector3(r.size.x * TILE, 2.0, r.size.y * TILE)
		var ctr := Vector3((r.position.x + r.size.x * 0.5) * TILE, -1.0 + 0.02, (r.position.y + r.size.y * 0.5) * TILE)
		box(ctr, sz)
	# walls on horizontal edges (along x, at z = j * TILE) and vertical edges
	for t in tile_room.keys():
		var i: int = t.x
		var j: int = t.y
		var id: String = tile_room[t]
		# north edge between (i, j-1) and (i, j) -> handled once from the south tile
		if _room_at(i, j - 1) != id:
			_wall("h,%d,%d" % [i, j], i, j, true, 1)   # room is on +z side
		if _room_at(i, j + 1) != id and _room_at(i, j + 1) == "":
			_wall("h,%d,%d" % [i, j + 1], i, j + 1, true, -1)
		if _room_at(i - 1, j) != id:
			_wall("v,%d,%d" % [i, j], i, j, false, 1)
		if _room_at(i + 1, j) != id and _room_at(i + 1, j) == "":
			_wall("v,%d,%d" % [i + 1, j], i + 1, j, false, -1)

var _done_edges: Dictionary = {}

func _wall(key: String, i: int, j: int, horizontal: bool, inward: int) -> void:
	if _done_edges.has(key):
		return
	_done_edges[key] = true
	var pos: Vector3
	var yaw: float
	if horizontal:
		pos = Vector3(i * TILE + TILE * 0.5, 0.0, j * TILE)
		yaw = 0.0
	else:
		pos = Vector3(i * TILE, 0.0, j * TILE + TILE * 0.5)
		yaw = 90.0
	var kind: String = doors.get(key, "")
	if kind == "":
		place("wall", pos, yaw)
		box(pos + Vector3(0, 2, 0), Vector3(TILE, 4, 1.0) if horizontal else Vector3(1.0, 4, TILE))
		torch_points.append({"pos": pos, "yaw": yaw, "horizontal": horizontal, "inward": inward})
		return
	if kind == "gate":
		gate_node = place("wall_gated", pos, yaw)
		gate_body = box(pos + Vector3(0, 2, 0), Vector3(TILE, 4, 1.0) if horizontal else Vector3(1.0, 4, TILE))
		return
	place("wall_doorway", pos, yaw)
	# two side blocks leaving a 2 m opening
	for s in [-1.5, 1.5]:
		var off: Vector3 = Vector3(s, 2, 0) if horizontal else Vector3(0, 2, s)
		box(pos + off, Vector3(1.0, 4, 1.0))
	if kind == "fog":
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.2, 3.2)
		m.mesh = q
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.85, 0.9, 1.0, 0.55)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_texture = _fog_tex()
		m.material_override = mat
		root.add_child(m)
		m.position = pos + Vector3(0, 1.6, 0)
		m.rotation.y = deg_to_rad(yaw)
		m.visible = false
		fog_nodes.append(m)
		var cs := box(pos + Vector3(0, 2, 0), Vector3(2.4, 4, 0.8) if horizontal else Vector3(0.8, 4, 2.4))
		cs.disabled = true
		fog_shapes.append(cs)

var _ftex: Texture2D
func _fog_tex() -> Texture2D:
	if _ftex == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.03
		var t := NoiseTexture2D.new()
		t.noise = n
		t.width = 128
		t.height = 128
		t.seamless = true
		_ftex = t
	return _ftex

func open_gate() -> void:
	if gate_node:
		gate_node.queue_free()
		gate_node = null
		var pos: Vector3 = Vector3(2.0, 0.0, 0.0)
		place("wall_doorway", pos, 0.0)
	if gate_body:
		gate_body.set_deferred("disabled", true)
		for s in [-1.5, 1.5]:
			box(Vector3(2.0 + s, 2, 0), Vector3(1.0, 4, 1.0))

func seal_fog(on: bool) -> void:
	for cs in fog_shapes:
		(cs as CollisionShape3D).set_deferred("disabled", not on)
	for n in fog_nodes:
		(n as Node3D).visible = on

## Decorative helper: a wall torch with a flame and warm light.
func add_light(pos: Vector3, color: Color = Color(1.0, 0.62, 0.3), energy: float = 1.6, rng: float = 9.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.3
	root.add_child(l)
	l.position = pos
	return l
