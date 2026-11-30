extends CanvasLayer
## In-game HUD: HP / stamina / flasks / souls, boss bar, quest tracker, prompts,
## toasts, banners and the YOU DIED screen.

const UI = preload("res://scripts/ui_style.gd")

var hp_bar: ProgressBar
var st_bar: ProgressBar
var estus_label: Label
var souls_label: Label
var prompt_label: Label
var toast_label: Label
var banner: Label
var died_rect: ColorRect
var died_label: Label
var boss_box: VBoxContainer
var boss_name: Label
var boss_bar: ProgressBar
var quest_title: Label
var quest_text: Label
var vignette: ColorRect
var _toast_q: Array = []
var _toast_busy: bool = false
var _root: Control

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	# damage vignette
	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.color = Color(0.6, 0, 0, 0)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(vignette)
	# top-left bars
	var tl := VBoxContainer.new()
	tl.position = Vector2(26, 20)
	tl.add_theme_constant_override("separation", 6)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(tl)
	hp_bar = UI.bar(Color(0.72, 0.1, 0.1))
	hp_bar.custom_minimum_size = Vector2(340, 18)
	tl.add_child(hp_bar)
	st_bar = UI.bar(Color(0.2, 0.62, 0.3))
	st_bar.custom_minimum_size = Vector2(250, 12)
	tl.add_child(st_bar)
	estus_label = UI.label("", 20, Color(1.0, 0.78, 0.35))
	tl.add_child(estus_label)
	# souls bottom-right
	souls_label = UI.label("0", 34, UI.GOLD)
	souls_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	souls_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	souls_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	souls_label.offset_right = -34
	souls_label.offset_bottom = -24
	souls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(souls_label)
	# quest tracker top-right
	var qb := VBoxContainer.new()
	qb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	qb.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	qb.offset_top = 20
	qb.offset_right = -26
	qb.custom_minimum_size = Vector2(360, 0)
	qb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(qb)
	quest_title = UI.label("", 18, UI.GOLD)
	quest_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	qb.add_child(quest_title)
	quest_text = UI.label("", 16, Color(0.85, 0.8, 0.72))
	quest_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quest_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_text.custom_minimum_size = Vector2(360, 0)
	qb.add_child(quest_text)
	# interact prompt
	prompt_label = UI.label("", 24, UI.PARCHMENT)
	prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt_label.offset_bottom = -150
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(prompt_label)
	# toast
	toast_label = UI.label("", 22, UI.GOLD)
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_label.offset_top = 90
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.modulate.a = 0.0
	_root.add_child(toast_label)
	# boss bar
	boss_box = VBoxContainer.new()
	boss_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	boss_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	boss_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	boss_box.offset_bottom = -60
	boss_box.visible = false
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(boss_box)
	boss_name = UI.label("", 22, UI.PARCHMENT)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(boss_name)
	boss_bar = UI.bar(Color(0.7, 0.1, 0.1))
	boss_bar.custom_minimum_size = Vector2(620, 16)
	boss_box.add_child(boss_bar)
	# banner
	banner = UI.label("", 64, UI.GOLD)
	banner.set_anchors_preset(Control.PRESET_CENTER)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.modulate.a = 0.0
	_root.add_child(banner)
	# death overlay
	died_rect = ColorRect.new()
	died_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	died_rect.color = Color(0, 0, 0, 0)
	died_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(died_rect)
	died_label = UI.label("YOU DIED", 96, Color(0.7, 0.08, 0.08))
	died_label.set_anchors_preset(Control.PRESET_CENTER)
	died_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	died_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	died_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	died_label.modulate.a = 0.0
	_root.add_child(died_label)
	GameState.souls_changed.connect(update_souls)
	GameState.stats_changed.connect(update_estus)
	GameState.quest_changed.connect(func(_id): update_quest())
	GameState.toast.connect(toast)
	update_souls()
	update_estus()
	update_quest()

func set_hp(cur: float, mx: float) -> void:
	hp_bar.max_value = mx
	hp_bar.value = cur
	hp_bar.custom_minimum_size.x = 200.0 + mx * 1.4
	hp_bar.size.x = hp_bar.custom_minimum_size.x

func set_stamina(cur: float, mx: float) -> void:
	st_bar.max_value = mx
	st_bar.value = cur
	st_bar.custom_minimum_size.x = 150.0 + mx * 1.0
	st_bar.size.x = st_bar.custom_minimum_size.x

func update_souls() -> void:
	souls_label.text = str(GameState.souls)

func update_estus() -> void:
	estus_label.text = "Ash Flask  %d / %d" % [GameState.estus, GameState.estus_max]

func update_quest() -> void:
	# show the most relevant active quest: main quest first
	var shown := ""
	for id in ["flame", "hammer", "cleanse"]:
		if GameState.quest_started(id) and not GameState.quest_done(id):
			shown = id
			if id == "flame":
				break
	if shown == "":
		quest_title.text = ""
		quest_text.text = ""
		return
	quest_title.text = GameState.Story.QUESTS[shown]["title"]
	quest_text.text = GameState.objective(shown)

func set_prompt(t: String) -> void:
	prompt_label.text = t

func show_boss(name: String, cur: float, mx: float) -> void:
	boss_box.visible = true
	boss_name.text = name
	boss_bar.max_value = mx
	boss_bar.value = cur

func hide_boss() -> void:
	boss_box.visible = false

func set_boss_hp(cur: float, mx: float) -> void:
	boss_bar.max_value = mx
	boss_bar.value = cur

func flash_damage() -> void:
	var t := create_tween()
	vignette.color = Color(0.6, 0, 0, 0.35)
	t.tween_property(vignette, "color:a", 0.0, 0.4)

func toast(text: String) -> void:
	_toast_q.append(text)
	if not _toast_busy:
		_next_toast()

func _next_toast() -> void:
	if _toast_q.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	toast_label.text = _toast_q.pop_front()
	var t := create_tween()
	t.tween_property(toast_label, "modulate:a", 1.0, 0.25)
	t.tween_interval(2.2)
	t.tween_property(toast_label, "modulate:a", 0.0, 0.5)
	t.tween_callback(_next_toast)

func show_banner(text: String, color: Color, hold: float = 2.2) -> void:
	banner.text = text
	banner.add_theme_color_override("font_color", color)
	banner.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(banner, "modulate:a", 1.0, 0.6)
	t.tween_interval(hold)
	t.tween_property(banner, "modulate:a", 0.0, 0.8)

func show_died() -> void:
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(died_rect, "color:a", 0.72, 1.4)
	t.tween_property(died_label, "modulate:a", 1.0, 1.4)

func hide_died() -> void:
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(died_rect, "color:a", 0.0, 0.8)
	t.tween_property(died_label, "modulate:a", 0.0, 0.5)

func set_visible_hud(on: bool) -> void:
	_root.visible = on
