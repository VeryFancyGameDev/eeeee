extends SceneTree
# Build-time tool: retargets Mixamo/Synty-rig animations onto each character skeleton and
# saves one AnimationLibrary per character (res://assets/real/lib/<name>.res).
# Run: godot --headless --path . -s res://tools/retarget.gd

const R := "res://assets/real/"
const TARGETS := {"player": "player/Paladin", "knight": "knight/Knight", "skeleton": "skeleton/Skeleton", "mage": "mage/Mage", "boss": "boss/Boss"}
const SRC := {
	"Idle": "anim/Idle", "Walk": "anim/Walk", "Run": "anim/Run", "Slash": "anim/Slash", "Attack": "anim/Attack",
	"Backslash": "anim/Backhanded_Slash", "Heavy": "anim/Sword_Ability1", "Kick": "anim/Kick", "Roll": "anim/Roll",
	"BlockIdle": "anim/BlockIdle", "BlockHit": "anim/BlockHit", "Impact": "anim/Impact", "Death": "anim/Death", "Death2": "anim/Death2",
	"StandUp": "anim/StandUp", "Strafe": "anim/Strafe", "Drink": "anim/Drinking", "Pray": "anim/Pray", "Yell": "anim/Yell",
	"Stunned": "anim/Stunned", "IdleNPC1": "anim/Idle_NPC1", "IdleNPC2": "anim/Idle_NPC2", "WalkNPC": "anim/Walk_NPC",
	"Cast1": "anim/Cast1", "Cast2": "anim/Cast2", "Cast3": "anim/Cast3", "PickUp": "anim/Picking_Up",
	"BossIdle": "boss_anim/Idle", "BossAttack": "boss_anim/Attack", "BossRun": "boss_anim/Run", "BossHit": "boss_anim/Hit",
	"BossDeath": "boss_anim/Death", "BossJump": "anim/Jump_Attack",
}
const LOOPS := ["Idle", "Walk", "Run", "BlockIdle", "Strafe", "IdleNPC1", "IdleNPC2", "WalkNPC", "BossIdle", "BossRun", "Pray"]
const SYNTY := {"Spine_01": "Spine", "Spine_02": "Spine1", "Spine_03": "Spine2", "Clavicle_L": "LeftShoulder", "Shoulder_L": "LeftArm", "Elbow_L": "LeftForeArm", "Hand_L": "LeftHand",
	"Clavicle_R": "RightShoulder", "Shoulder_R": "RightArm", "Elbow_R": "RightForeArm", "Hand_R": "RightHand",
	"UpperLeg_L": "LeftUpLeg", "LowerLeg_L": "LeftLeg", "Ankle_L": "LeftFoot", "Ball_L": "LeftToeBase",
	"UpperLeg_R": "RightUpLeg", "LowerLeg_R": "RightLeg", "Ankle_R": "RightFoot", "Ball_R": "RightToeBase"}
const KEYS := ["Hips","Spine","Spine1","Spine2","Neck","Head","LeftShoulder","LeftArm","LeftForeArm","LeftHand","RightShoulder","RightArm","RightForeArm","RightHand","LeftUpLeg","LeftLeg","LeftFoot","LeftToeBase","RightUpLeg","RightLeg","RightFoot","RightToeBase"]

class U:
	static func canon(n: String) -> String:
		if SYNTY.has(n): return SYNTY[n]
		n = n.replace("mixamorig_", "").replace("mixamorig:", "")
		return n if n in KEYS else ""

	static func chain(node: Node, root: Node) -> Transform3D:
		var t := Transform3D.IDENTITY
		var n := node
		while n != null and n != root:
			if n is Node3D: t = (n as Node3D).transform * t
			n = n.get_parent()
		return t



class Rig:
	var root: Node
	var sk: Skeleton3D
	var m: Transform3D
	var map := {}      # canon -> bone idx
	var rest_g := []   # global rest per bone (skeleton space)
	var anim: Animation
	func _init(path: String) -> void:
		root = load(path).instantiate()
		sk = root.find_children("*", "Skeleton3D", true, false)[0]
		m = U.chain(sk, root)
		var n := sk.get_bone_count()
		rest_g.resize(n)
		for i in n:
			var p := sk.get_bone_parent(i)
			rest_g[i] = (rest_g[p] if p >= 0 else Transform3D.IDENTITY) * sk.get_bone_rest(i)
			var c := U.canon(sk.get_bone_name(i))
			if c != "" and not map.has(c): map[c] = i
		var ap = root.find_children("*", "AnimationPlayer", true, false)
		if ap.size():
			var names: PackedStringArray = ap[0].get_animation_list()
			for nm in names:
				if nm == "mixamo_com" or anim == null: anim = ap[0].get_animation(nm)
	func rq(b: int) -> Quaternion:
		return sk.get_bone_rest(b).basis.get_rotation_quaternion()
	func q_of(m: Basis) -> Quaternion:
		return m.orthonormalized().get_rotation_quaternion()

func _init() -> void:
	var srcs := {}
	for k in SRC:
		srcs[k] = Rig.new(R + SRC[k] + ".fbx")
	for tname in TARGETS:
		var B := Rig.new(R + TARGETS[tname] + ".fbx")
		var lib := AnimationLibrary.new()
		var skpath := str(B.root.get_path_to(B.sk)) if B.root.is_ancestor_of(B.sk) else "Skeleton3D"
		var bpos := B.root.get_path_to(B.sk) if false else NodePath()
		skpath = _rel(B.root, B.sk)
		for k in SRC:
			var A: Rig = srcs[k]
			if A.anim == null: print("NO ANIM ", k); continue
			lib.add_animation(k, _retarget(A, B, skpath, k in LOOPS))
		ResourceSaver.save(lib, R + "lib/" + tname + ".res")
		print("saved ", tname, " ", lib.get_animation_list().size(), " skeleton path=", skpath)
	quit()

func _rel(root: Node, n: Node) -> String:
	var parts := []
	var c := n
	while c != root and c != null:
		parts.push_front(String(c.name)); c = c.get_parent()
	return "/".join(parts)

func _retarget(A: Rig, B: Rig, skpath: String, loop: bool) -> Animation:
	var src := A.anim
	var out := Animation.new()
	out.length = src.length
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var qa := A.q_of(A.m.basis); var qb := B.q_of(B.m.basis)
	var rot_idx := {}; var pos_hips := -1
	for i in src.get_track_count():
		var p := String(src.track_get_path(i))
		var bn := p.get_slice(":", 1) if ":" in p else ""
		if bn == "": continue
		var t := src.track_get_type(i)
		if t == Animation.TYPE_ROTATION_3D: rot_idx[bn] = i
		elif t == Animation.TYPE_POSITION_3D and U.canon(bn) == "Hips": pos_hips = i
	var ha: float = (A.m * A.rest_g[A.map["Hips"]]).origin.y
	var hb: float = (B.m * B.rest_g[B.map["Hips"]]).origin.y
	var ratio: float = hb / ha if absf(ha) > 0.0001 else 1.0
	var tr_for := {}
	var bone_of_canon := {}
	for c in A.map:
		if B.map.has(c): bone_of_canon[c] = true
	var nb := B.sk.get_bone_count()
	var tracks := {}
	for b in nb:
		var tix := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(tix, NodePath(skpath + ":" + B.sk.get_bone_name(b)))
		tracks[b] = tix
	var ptrack := out.add_track(Animation.TYPE_POSITION_3D)
	var hips_b: int = B.map["Hips"]
	out.track_set_path(ptrack, NodePath(skpath + ":" + B.sk.get_bone_name(hips_b)))
	var a_name_of := {}
	for c in A.map: a_name_of[c] = A.sk.get_bone_name(A.map[c])
	var frames := int(ceil(src.length * 30.0)) + 1
	var n_a := A.sk.get_bone_count()
	var inv_a_rest := []
	for i in n_a: inv_a_rest.append(A.q_of(A.rest_g[i].basis).inverse())
	for f in frames:
		var t := minf(f / 30.0, src.length)
		# source global rotations (skeleton space)
		var ga := []
		ga.resize(n_a)
		for i in n_a:
			var p := A.sk.get_bone_parent(i)
			var q := A.rq(i)
			var nm := A.sk.get_bone_name(i)
			if rot_idx.has(nm): q = src.rotation_track_interpolate(rot_idx[nm], t)
			ga[i] = (ga[p] if p >= 0 else Quaternion.IDENTITY) * q
		var gb := []
		gb.resize(nb)
		for b in nb:
			var p := B.sk.get_bone_parent(b)
			var par: Quaternion = gb[p] if p >= 0 else Quaternion.IDENTITY
			var c := U.canon(B.sk.get_bone_name(b))
			var gq: Quaternion
			if c != "" and A.map.has(c) and B.map.get(c, -1) == b:
				var ai: int = A.map[c]
				var delta_w: Quaternion = qa * ga[ai] * inv_a_rest[ai] * qa.inverse()
				gq = qb.inverse() * delta_w * qb * B.q_of(B.rest_g[b].basis)
			else:
				gq = par * B.rq(b)
			gb[b] = gq
			var local := par.inverse() * gq
			out.rotation_track_insert_key(tracks[b], t, local.normalized())
		var pos := B.sk.get_bone_rest(hips_b).origin
		if pos_hips >= 0:
			var pa: Vector3 = src.position_track_interpolate(pos_hips, t)
			var d: Vector3 = A.m.basis * (pa - A.sk.get_bone_rest(A.map["Hips"]).origin)
			d *= ratio
			d.x = 0.0; d.z = 0.0
			pos += B.m.basis.inverse() * d
		out.position_track_insert_key(ptrack, t, pos)
	return out
