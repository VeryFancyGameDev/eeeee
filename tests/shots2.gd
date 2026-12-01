extends Node
func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/shots/%s.png" % n)
func _ready() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH))
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await secs(1.0)
	main._start_game(false)
	var cs = null
	while cs == null:
		await get_tree().process_frame
		for c in main.get_children():
			if c is CanvasLayer and c.get_script() and String(c.get_script().resource_path).ends_with("cutscene.gd"):
				cs = c
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500: await get_tree().process_frame
	await snap("c1_intro_a")
	while is_instance_valid(cs) and not cs._done and cs._i < 1: await get_tree().process_frame
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500: await get_tree().process_frame
	await snap("c2_intro_b")
	while is_instance_valid(cs) and not cs._done: await get_tree().process_frame
	await secs(1.0)
	main.dialogue._close()
	main.player.set_busy(false)
	main.player._invuln = 999
	GameState.add_item("herb", 3); GameState.add_item("meat", 2); GameState.add_item("pepper", 2); GameState.add_item("mushroom", 2)
	main.systems.open_kitchen()
	await secs(0.6)
	await snap("c3_kitchen")
	main.systems.cook(GameState.RECIPES[2])
	await secs(1.0)
	await snap("c4_cooking")
	main._close_menu()
	get_tree().quit()
