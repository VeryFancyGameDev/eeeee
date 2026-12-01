extends Node3D
# Visual check of retargeted characters. xvfb-run -a godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility res://tests/viewer.tscn
const M := {"player":"player/Paladin","knight":"knight/Knight","skeleton":"skeleton/Skeleton","mage":"mage/Mage","boss":"boss/Boss"}
func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.2,0.2,0.22)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.7,0.7,0.7)
	add_child(env)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-45,30,0); add_child(l)
	var anims: PackedStringArray = OS.get_cmdline_user_args()
	var x := -4.0
	var heights := {}
	for k in M:
		var n: Node3D = load("res://assets/real/%s.fbx" % M[k]).instantiate()
		n.position = Vector3(x, 0, 0); x += 2.0
		add_child(n)
		var ap := AnimationPlayer.new(); n.add_child(ap)
		ap.root_node = ap.get_path_to(n)
		ap.add_animation_library("", load("res://assets/real/lib/%s.res" % k))
		var a: String = anims[0] if anims.size() else "Idle"
		if k == "boss" and a == "Slash": a = "BossAttack"
		ap.play(a); ap.seek(float(anims[1]) if anims.size() > 1 else 0.3, true)
		ap.pause()
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.4, 9); add_child(cam)
	await get_tree().create_timer(0.8).timeout
	for k in get_children():
		if k is Node3D and k.get_child_count() > 0 and k.get_child(0) is Skeleton3D:
			var sk: Skeleton3D = k.get_child(0); var top := 0.0
			for i in sk.get_bone_count(): top = maxf(top, sk.get_bone_global_pose(i).origin.y)
			print(k.name, " bone top y=", top)
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/shots/view_%s.png" % (anims[0] if anims.size() else "Idle"))
	get_tree().quit()
