extends Node
## Headless smoke test: boots the game, plays through combat, dialogue, quests,
## death/respawn, boss and ending. Run: godot --headless --path . res://tests/smoke.tscn

var main: Node
var fails: int = 0

func ok(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await frames(2)
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)

func _ready() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH))
	(load("res://scripts/cutscene.gd") as GDScript).set("skip_all", true)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await frames(5)
	ok(main.in_title, "boots to title screen")
	main._start_game(false)
	await frames(3)
	ok(main.playing and not main.in_title, "new game starts")
	main.dialogue._close()
	await frames(5)
	var p = main.player
	ok(p.state == p.S.FREE, "player free after intro")
	ok(p.is_on_floor(), "player standing on floor at spawn y=%.2f" % p.global_position.y)
	ok(main.enemies.size() >= 10, "enemies spawned: %d" % main.enemies.size())
	ok(main.boss != null, "boss spawned")

	# --- movement
	Input.action_press("move_forward", 1.0)
	var start: Vector3 = p.global_position
	await frames(40)
	Input.action_release("move_forward")
	ok(p.global_position.distance_to(start) > 1.5, "player moves (%.1f m)" % p.global_position.distance_to(start))

	# --- roll
	var stam0: float = p.stamina
	await press("roll")
	await frames(10)
	ok(p.state == p.S.ROLL or p.stamina < stam0, "roll consumes stamina")
	await frames(60)

	# --- attacks / combo
	await press("light_attack")
	await frames(4)
	ok(p.state == p.S.ATTACK, "light attack starts")
	var t0 := Time.get_ticks_msec()
	while p.state == p.S.ATTACK and Time.get_ticks_msec() - t0 < 6000:
		await frames(5)
	ok(p.state == p.S.FREE, "attack ends")
	await press("heavy_attack")
	await frames(4)
	ok(p.state == p.S.ATTACK, "heavy attack starts")
	await frames(90)
	# second light attack uses the combo chain
	await press("light_attack")
	await frames(60)
	var t1 := Time.get_ticks_msec()
	while p.state != p.S.FREE and Time.get_ticks_msec() - t1 < 8000:
		await frames(5)
	# block
	Input.action_press("block")
	await frames(10)
	ok(p.blocking, "blocking works")
	Input.action_release("block")
	await frames(5)

	# --- NPC dialogue + quest flow
	p.global_position = Vector3(3.5, 0.2, 8.0)
	await frames(10)
	main.talk_to(null, "maren")
	await frames(3)
	ok(main.dialogue.is_open(), "Maren dialogue opens")
	var d = main.dialogue
	# fast-forward text, advance to menu
	for i in 4:
		d.ignore_until = 0
		d._finish_typing()
		if not d.current.has("choices"):
			d._advance()
	ok(d.current.has("choices"), "dialogue reached a choice menu")
	var choice: Dictionary = {}
	for c in d.current["choices"]:
		if c["next"] == "maren_begin":
			choice = c
	ok(not choice.is_empty(), "Where do I begin? choice exists")
	d._choose(choice)
	d.ignore_until = 0
	d._finish_typing()
	ok(GameState.quest_stage("flame") == 1, "main quest advances to stage 1")
	d._advance()
	await frames(3)
	ok(not d.is_open(), "dialogue closes")
	main.player.set_busy(false)

	# Brannoch -> key -> gate
	main.talk_to(null, "brannoch")
	await frames(2)
	d.ignore_until = 0
	d._finish_typing()
	d._advance()
	d.ignore_until = 0
	d._finish_typing()
	var key_choice: Dictionary = {}
	for c in d.current.get("choices", []):
		if c["next"] == "bran_key":
			key_choice = c
	ok(not key_choice.is_empty(), "Brannoch key option available after Maren")
	d._choose(key_choice)
	for i in 2:
		d.ignore_until = 0
		d._finish_typing()
		if not d.current.has("choices"):
			d._advance()
	for c in d.current.get("choices", []):
		if c["next"] == "bran_accept":
			d._choose(c)
			break
	d.ignore_until = 0
	d._finish_typing()
	d._advance()
	await frames(3)
	ok(GameState.flag("gate_open"), "crypt gate unlocked")
	ok(GameState.quest_started("hammer"), "hammer quest started")
	ok(GameState.quest_stage("flame") == 2, "main quest stage 2")
	main.player.set_busy(false)

	# --- walk through gate to hall1 and fight
	p.global_position = Vector3(2.0, 0.2, 3.0)
	Input.action_press("move_forward", 1.0)
	main.cam_rig.yaw = 0.0
	await frames(120)
	Input.action_release("move_forward")
	ok(p.global_position.z < -1.0, "player passes through the opened gate (z=%.1f)" % p.global_position.z)

	# lock-on and kill a minion
	var target: Node3D = null
	for e in main.enemies:
		if e.type_name == "minion" and e.global_position.z < -3.0:
			target = e
			break
	p.global_position = target.global_position + Vector3(0, 0.1, 3.0)
	await frames(5)
	target.wake()
	await frames(80)
	await press("lock_on")
	await frames(3)
	ok(p.lock_target != null, "lock-on acquires a target")
	var kills0: int = GameState.cleanse_kills
	var hp0: float = target.hp
	for i in 12:
		if target.dead:
			break
		p.global_position = target.global_position + Vector3(0, 0.1, 1.6)
		await press("light_attack")
		await frames(35)
	ok(target.hp < hp0 or target.dead, "player damages enemy (%.0f -> %.0f)" % [hp0, target.hp])
	await frames(10)
	ok(target.dead or target.hp < hp0, "minion hit")
	if target.dead:
		ok(GameState.souls > 0, "souls awarded (%d)" % GameState.souls)

	# --- enemy hurts player & death / stain
	var hits: int = 0
	var dummy = main.enemies[2]
	p.global_position = dummy.global_position + Vector3(0, 0.1, 1.2)
	dummy.reset()
	dummy.wake()
	GameState.souls = 321
	await frames(60)
	var hp_before: float = p.hp
	p.hurt(30.0, dummy.global_position)
	ok(p.hp < hp_before, "player takes damage")
	await frames(40)
	p.hurt(9999.0, dummy.global_position, false)
	await frames(5)
	ok(p.state == p.S.DEAD, "player dies")
	ok(not GameState.stain.is_empty() and GameState.stain["souls"] == 321, "soul stain created")
	await get_tree().create_timer(4.2).timeout
	ok(p.state == p.S.FREE and p.hp > 0.0, "player respawns at bonfire")
	ok(GameState.souls == 0, "souls dropped on death")
	ok(main.stain_it != null and is_instance_valid(main.stain_it), "stain interactable exists")
	main.recover_stain(null)
	ok(GameState.souls == 321, "souls recovered from stain")

	# --- bonfire menu / level up
	GameState.souls = 5000
	main.use_bonfire(main.bonfire_lights["village"]["it"])
	await frames(3)
	ok(main.menu_open and get_tree().paused, "bonfire menu pauses the game")
	main._open_level_menu()
	await frames(2)
	var lv: int = GameState.level
	GameState.level_up()
	ok(GameState.level == lv + 1, "level up works")
	main._close_menu()
	await frames(2)
	ok(not get_tree().paused, "menu closes")
	ok(GameState.has_save(), "game saved")

	# --- boss
	GameState.quest_set_stage("flame", 2)
	p.global_position = Vector3(2.0, 0.2, -27.0)
	await frames(3)
	p.global_position = Vector3(2.0, 0.2, -28.0)
	await frames(30)
	ok(main.boss.state != main.boss.S.DORMANT, "boss wakes when entering arena")
	ok(main.boss_fight, "boss fight flag set")
	await frames(120)
	main.boss.take_hit(500.0, p, 1.0)
	await frames(10)
	ok(main.boss.phase2, "boss enters phase 2 at half health")
	main.boss.take_hit(9999.0, p, 1.0)
	await frames(10)
	ok(main.boss.dead and GameState.flag("boss_dead"), "boss dies")
	ok(main.crest_it.enabled, "Ember Crest available")
	main.dialogue._close()
	main.player.set_busy(false)
	main.take_crest(main.crest_it)
	ok(GameState.quest_stage("flame") == 3, "quest stage 3 after crest")
	main.talk_to(null, "maren")
	await frames(2)
	ok(main.dialogue.current.get("text", "").begins_with("You carry it"), "Maren recognises the Crest")
	main.dialogue._close()
	GameState.run("ending:ash")
	await get_tree().create_timer(3.0).timeout
	ok(GameState.quest_done("flame"), "main quest complete after ending")

	# --- save/load round trip
	# --- new systems: gathering, dishes, fuse, stasis, skills, perfect dodge, cooking
	p.set_busy(false)
	p.hp = 30.0
	var herbs0: int = GameState.item_count("herb")
	main.systems.gather(main.systems._nodes[0]["it"], "herb")
	ok(GameState.item_count("herb") == herbs0 + 1, "gathering adds an ingredient")
	GameState.add_item("dish_roast")
	main.systems.eat("dish_roast")
	ok(GameState.buff_mult("atk") > 1.2 and p.hp > 30.0, "eating a dish heals and buffs")
	GameState.fuse = {"id": "shard", "hits": 2}
	ok(GameState.fuse_mult() > 1.4, "fuse boosts damage")
	var foe: Node3D = main._spawn_enemy("minion", p.global_position + Vector3(0, 0.1, -3.0), 0.0, false)
	await frames(10)
	p.lock_target = foe
	main.systems.stasis_cd = 0.0
	main.systems.try_stasis(p)
	ok(foe.frozen_t > 0.0, "stasis freezes the target")
	foe.take_hit(20.0, p, 1.0)
	ok(foe._store > 0.0, "frozen target stores damage")
	var hp_pre: float = foe.hp
	foe.frozen_t = 0.01
	await frames(8)
	ok(foe.hp < hp_pre, "stored force releases on thaw (%.0f -> %.0f)" % [hp_pre, foe.hp])
	p.lock_target = null
	p.state = p.S.FREE
	p.fp = 60.0
	p._start_skill()
	ok(p.state == p.S.ATTACK and p.fp < 40.0, "Ash of War spends FP")
	await frames(90)
	p._flurry_rush()
	ok(p.flurry_t > 0.0, "perfect dodge grants Flurry Rush")
	Engine.time_scale = 1.0
	p.flurry_t = 0.0
	GameState.add_item("herb", 2)
	var dishes0: int = GameState.item_count("dish_broth") + GameState.item_count("dish_mess")
	main.systems.cook(GameState.RECIPES[0])
	await get_tree().create_timer(0.7).timeout
	await press("interact")
	await get_tree().create_timer(1.6).timeout
	ok(GameState.item_count("dish_broth") + GameState.item_count("dish_mess") > dishes0, "cooking mini-game yields a dish")
	main._close_menu()
	await frames(3)

	GameState.save_game()
	var lvl: int = GameState.level
	GameState.new_game()
	ok(GameState.load_game() and GameState.level == lvl and GameState.flag("boss_dead"), "save / load round-trips")

	print("")
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
