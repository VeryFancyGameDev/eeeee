extends Node
## Sound effects (Kenney CC0 packs). Non-positional pool + positional helper.

const R := "res://assets/audio/rpg/"
const I := "res://assets/audio/impact/"

const SOUNDS := {
	"swing": [R + "knife_slice.ogg", R + "knife_slice_2.ogg", R + "draw_knife_1.ogg"],
	"swing_heavy": [R + "chop.ogg", R + "draw_knife_3.ogg"],
	"hit": [I + "impact_punch_medium_002.ogg", I + "impact_punch_medium_003.ogg", I + "impact_punch_heavy_002.ogg"],
	"hit_metal": [I + "impact_metal_heavy_000.ogg", I + "impact_metal_heavy_001.ogg", I + "impact_metal_heavy_002.ogg"],
	"block": [I + "impact_metal_medium_000.ogg", I + "impact_metal_medium_001.ogg", I + "impact_plate_medium_000.ogg"],
	"hurt": [I + "impact_soft_heavy_000.ogg", I + "impact_soft_heavy_001.ogg", I + "impact_soft_heavy_002.ogg"],
	"roll": [R + "cloth_1.ogg", R + "cloth_2.ogg", R + "cloth_3.ogg", R + "cloth_4.ogg"],
	"step": [I + "footstep_concrete_000.ogg", I + "footstep_concrete_001.ogg"],
	"coins": [R + "handle_coins.ogg", R + "handle_coins_2.ogg"],
	"pickup": [R + "handle_small_leather.ogg", R + "handle_small_leather_2.ogg"],
	"bell": [I + "impact_bell_heavy_000.ogg", I + "impact_bell_heavy_003.ogg"],
	"death": [I + "impact_bell_heavy_004.ogg"],
	"door": [R + "door_open_1.ogg", R + "door_open_2.ogg"],
	"latch": [R + "metal_latch.ogg"],
	"metal_click": [R + "metal_click.ogg"],
	"book_open": [R + "book_open.ogg"],
	"book_flip_1": [R + "book_flip_1.ogg", R + "book_flip_2.ogg"],
	"estus": [R + "metal_pot_1.ogg", R + "metal_pot_2.ogg"],
	"boom": [I + "impact_plate_heavy_000.ogg", I + "impact_wood_heavy_000.ogg"],
	"creak": [R + "creak_1.ogg", R + "creak_2.ogg", R + "creak_3.ogg"],
}

var _cache: Dictionary = {}
var _pool: Array = []
var _next: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)

func _stream(name: String) -> AudioStream:
	if not SOUNDS.has(name):
		return null
	var arr: Array = SOUNDS[name]
	var path: String = arr[randi() % arr.size()]
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]

func play(name: String, volume_db: float = 0.0, pitch_var: float = 0.08) -> void:
	var s := _stream(name)
	if s == null or _pool.is_empty():
		return
	var p: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()

func play_at(name: String, pos: Vector3, volume_db: float = 0.0) -> void:
	var s := _stream(name)
	var root := get_tree().current_scene
	if s == null or root == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume_db
	p.unit_size = 6.0
	p.max_distance = 40.0
	p.pitch_scale = 1.0 + randf_range(-0.1, 0.1)
	root.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
