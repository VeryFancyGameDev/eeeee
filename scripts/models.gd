extends RefCounted
## Helpers for loading glTF characters, attaching props to bones and spawning effects.

static var _spark_mesh: Mesh
static var _flash_mat: StandardMaterial3D

static func load_model(path: String) -> Node3D:
	var ps: PackedScene = load(path)
	if ps == null:
		push_error("Missing model: " + path)
		return Node3D.new()
	return ps.instantiate()

static var _paladin: Node3D
static var _paladin_sk: Skeleton3D

## Instance one of the realistic Mixamo-rigged characters with its retargeted animation library.
static func real(key: String) -> Node3D:
	var paths := {"player": "player/Paladin", "knight": "knight/Knight", "skeleton": "skeleton/Skeleton", "mage": "mage/Mage", "boss": "boss/Boss"}
	var n := load_model("res://assets/real/%s.fbx" % paths[key])
	for old in n.find_children("*", "AnimationPlayer", true, false):
		old.get_parent().remove_child(old)
		old.free()
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	n.add_child(ap)
	ap.root_node = ap.get_path_to(n)
	ap.add_animation_library("", load("res://assets/real/lib/%s.res" % key))
	return n

## Bolt the Paladin's sword / shield mesh onto another Mixamo character's hand.
static func add_gear(model: Node3D, which: String) -> void:
	if _paladin == null:
		_paladin = load_model("res://assets/real/player/Paladin.fbx")
		_paladin_sk = skeleton(_paladin)
	var part := "Sword" if which == "sword" else "Shield"
	var hand := "RightHand" if which == "sword" else "LeftHand"
	var src: MeshInstance3D = null
	for m in meshes(_paladin):
		if String(m.name).ends_with(part):
			src = m
	var sk := skeleton(model)
	if src == null or sk == null:
		return
	var hb := -1
	for i in sk.get_bone_count():
		if String(sk.get_bone_name(i)).ends_with(hand):
			hb = i
	var pb := -1
	for i in _paladin_sk.get_bone_count():
		if String(_paladin_sk.get_bone_name(i)).ends_with(hand):
			pb = i
	if hb < 0 or pb < 0:
		return
	var rest := Transform3D.IDENTITY
	var b := pb
	while b >= 0:
		rest = _paladin_sk.get_bone_rest(b) * rest
		b = _paladin_sk.get_bone_parent(b)
	var att := BoneAttachment3D.new()
	att.bone_name = sk.get_bone_name(hb)
	sk.add_child(att)
	var mi := MeshInstance3D.new()
	mi.mesh = src.mesh
	mi.transform = rest.affine_inverse() * src.transform
	att.add_child(mi)

static func find_type(root: Node, type_name: String) -> Node:
	if root.get_class() == type_name:
		return root
	for c in root.get_children():
		var r := find_type(c, type_name)
		if r:
			return r
	return null

static func anim_player(root: Node) -> AnimationPlayer:
	return find_type(root, "AnimationPlayer") as AnimationPlayer

static func skeleton(root: Node) -> Skeleton3D:
	return find_type(root, "Skeleton3D") as Skeleton3D

static func set_loops(ap: AnimationPlayer, names: Array) -> void:
	if ap == null:
		return
	for n in names:
		if ap.has_animation(n):
			ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR

static func meshes(root: Node, out: Array = []) -> Array:
	if root is MeshInstance3D:
		out.append(root)
	for c in root.get_children():
		meshes(c, out)
	return out

## Attach a glTF prop to a bone (e.g. "handslot.r") using the same local
## transform KayKit uses for the knight's own weapons.
static func attach_prop(model: Node3D, bone: String, path: String, offhand: bool = false) -> Node3D:
	var sk := skeleton(model)
	if sk == null or sk.find_bone(bone) < 0:
		return null
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	sk.add_child(att)
	var prop := load_model(path)
	att.add_child(prop)
	if offhand:
		prop.position = Vector3(0, 0.017, 0.156)
	else:
		prop.position = Vector3(0, 0.033, 0)
		prop.rotation.y = PI
	return prop

static func flash_materials(model: Node) -> Array:
	return meshes(model)

static func hit_flash(mesh_list: Array, strength: float = 1.0) -> void:
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.albedo_color = Color(1, 1, 1, 0.5)
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.emission_enabled = true
		_flash_mat.emission = Color(1, 0.9, 0.8)
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for m in mesh_list:
		if is_instance_valid(m):
			m.material_overlay = _flash_mat if strength > 0.0 else null

static func spark(parent: Node, pos: Vector3, color: Color = Color(1.0, 0.75, 0.35), amount: int = 14, speed: float = 4.0) -> void:
	if _spark_mesh == null:
		var sm := SphereMesh.new()
		sm.radius = 0.035
		sm.height = 0.07
		sm.radial_segments = 6
		sm.rings = 3
		_spark_mesh = sm
	var p := CPUParticles3D.new()
	p.mesh = _spark_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = mat
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.45
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.0, 0)
	p.emitting = true
	parent.add_child(p)
	p.global_position = pos
	parent.get_tree().create_timer(1.0).timeout.connect(p.queue_free)

static func flame(color_a: Color, scale_f: float = 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.28, 0.28) * scale_f
	p.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _soft_dot()
	p.material_override = mat
	p.amount = 14
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 1.6, 0)
	p.initial_velocity_min = 0.3 * scale_f
	p.initial_velocity_max = 0.9 * scale_f
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var grad := Gradient.new()
	grad.set_color(0, Color(color_a, 0.9))
	grad.set_color(1, Color(0.6, 0.1, 0.0, 0.0))
	p.color_ramp = grad
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.7))
	curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	return p

static var _dot_tex: Texture2D
static func _soft_dot() -> Texture2D:
	if _dot_tex == null:
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 1))
		grad.set_color(1, Color(1, 1, 1, 0))
		g.gradient = grad
		g.width = 64
		g.height = 64
		_dot_tex = g
	return _dot_tex
