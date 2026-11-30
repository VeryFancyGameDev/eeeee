extends Node3D
## Simple homing-free magic bolt fired by skeleton mages.

var velocity: Vector3 = Vector3.ZERO
var damage: float = 18.0
var life: float = 4.0
var player: Node3D

func _ready() -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 1.0, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 1.0, 0.6)
	mat.emission_energy_multiplier = 3.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(0.3, 1.0, 0.6)
	l.omni_range = 6.0
	l.light_energy = 1.5
	add_child(l)

func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	life -= delta
	if is_instance_valid(player) and player.has_method("hurt"):
		var c: Vector3 = player.global_position + Vector3(0, 1.0, 0)
		if global_position.distance_to(c) < 0.9:
			player.hurt(damage, global_position - velocity.normalized(), true)
			_burst()
			return
	if life <= 0.0:
		_burst()

func _burst() -> void:
	const Models = preload("res://scripts/models.gd")
	Models.spark(get_tree().current_scene, global_position, Color(0.4, 1.0, 0.7), 16, 3.5)
	queue_free()
