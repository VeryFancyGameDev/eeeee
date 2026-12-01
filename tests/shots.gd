extends Node
## Visual check: renders key screens to PNG. Needs a display (e.g. xvfb-run).
## xvfb-run -a godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility res://tests/shots.tscn

var main: Node
var out_dir: String = "/tmp/claude-0/shots"

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout

func shot(name: String) -> void:
	await frames(4)
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name, " ", img.get_size())

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH))
	get_window().size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await frames(30)
	await shot("01_title")
	main._start_game(false)
	await frames(10)
	await shot("02_intro_dialogue")
	main.dialogue._close()
	main.player.set_busy(false)
	GameState.souls = 1240
	GameState.souls_changed.emit()
	GameState.quest_start("flame")
	GameState.quest_set_stage("flame", 1)
	await frames(20)
	await shot("03_hud_village")
	main.player.global_position = Vector3(3.2, 0.1, 9.2)
	main.cam_rig.yaw = 0.5
	await frames(30)
	await shot("04_prompt_npc")
	main.talk_to(null, "maren")
	await frames(2)
	main.dialogue.ignore_until = 0
	main.dialogue._finish_typing()
	await shot("05_npc_dialogue")
	main.dialogue._advance()
	main.dialogue.ignore_until = 0
	main.dialogue._finish_typing()
	main.dialogue._advance()
	main.dialogue.ignore_until = 0
	main.dialogue._finish_typing()
	await shot("06_dialogue_choices")
	main.dialogue._close()
	main.player.set_busy(false)
	main.hud.show_banner("Bonfire Lit", Color(0.9, 0.8, 0.5), 4.0)
	await secs(1.6)
	await shot("07_banner")
	await secs(5.0)
	main._open_bonfire_menu()
	await frames(4)
	await shot("08_bonfire_menu")
	main._close_menu()
	main.player.hp = 55.0
	main.player.hp_changed.emit(55.0, GameState.max_hp())
	await frames(40)
	main.player._invuln = 999.0
	main.player.global_position = Vector3(2.0, 0.2, -27.0)
	await frames(6)
	main.player.global_position = Vector3(2.0, 0.2, -28.5)
	main.cam_rig.yaw = 0.0
	await secs(3.0)
	main.boss.take_hit(200.0, main.player, 0.0)
	await secs(1.5)
	await shot("09_boss")
	main.player._invuln = 0.0
	main.player.hurt(9999.0, main.boss.global_position, false)
	await secs(2.6)
	await shot("10_you_died")
	get_tree().quit()
