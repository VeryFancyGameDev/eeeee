extends Node3D
## A talkable villager built from a KayKit adventurer model.

const Models = preload("res://scripts/models.gd")
const Interactable = preload("res://scripts/interactable.gd")

var npc_id: String = ""
var display_name: String = ""
var model_path: String = ""
var keep: Array = []
var model: Node3D
var anim: AnimationPlayer
var player: Node3D
var idle_anim: String = "Idle"
var home_yaw: float = 0.0
var talk_range: float = 5.5

func _ready() -> void:
	model = Models.load_model(model_path)
	add_child(model)
	anim = Models.anim_player(model)
	Models.set_loops(anim, [idle_anim, "Idle", "Unarmed_Idle", "2H_Melee_Idle", "Sit_Chair_Idle"])
	var sk := Models.skeleton(model)
	if sk:
		for c in sk.get_children():
			if c is BoneAttachment3D and not (c.name in keep):
				var n := String(c.name)
				if not ("Hat" in n or "Cape" in n or "Helmet" in n):
					c.visible = false
	if anim and anim.has_animation(idle_anim):
		anim.play(idle_anim)
		anim.seek(randf() * 2.0, true)
	home_yaw = rotation.y
	model.rotation.y = home_yaw
	rotation.y = 0.0
	var it := Interactable.new()
	it.prompt = "Talk to " + display_name
	it.method = &"talk_to"
	it.arg = npc_id
	it.interact_range = 2.8
	add_child(it)
	it.add_to_group("interactable")
	it.position = Vector3(0, 0.5, 0)

func _process(delta: float) -> void:
	var want: float = home_yaw
	if player and is_instance_valid(player):
		var d: Vector3 = player.global_position - global_position
		d.y = 0.0
		if d.length() < talk_range:
			want = atan2(d.x, d.z)
	model.rotation.y = lerp_angle(model.rotation.y, want, 1.0 - exp(-5.0 * delta))
