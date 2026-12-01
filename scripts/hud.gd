extends CanvasLayer
## In-game HUD in the spirit of Elden Ring: slim gauges top-left, diamond quick
## slots bottom-left, runes (souls) bottom-right, banded banners and a boss gauge.

const UI = preload("res://scripts/ui_style.gd")
const StatBar = preload("res://scripts/stat_bar.gd")
const EquipCluster = preload("res://scripts/equip_cluster.gd")

var hp_bar: Control
var fp_bar: StatBar
var st_bar: Control
var equip: Control
var souls_label: Label
var souls_gain: Label
var prompt_box: PanelContainer
var prompt_key: Label
var prompt_text: Label
var toast_box: Control
var toast_label: Label
var banner_box: Control
var banner_label: Label
var died_box: Control
var died_dim: ColorRect
var died_label: Label
var boss_box: VBoxContainer
var boss_name: Label
var boss_bar: Control
var quest_title: Label
var quest_text: Label
var vignette: ColorRect
var _toast_q: Array = []
var _toast_busy: bool = false
var _root: Control
var _last_souls: int = 0
var _gain_tween: Tween

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.color = Color(0.45, 0, 0, 0)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(vignette)
	_build_gauges()
	_build_equipment()
	_build_souls()
	_build_quest()
	_build_prompt()
	_build_toast()
	_build_banner()
	_build_boss()
	_build_died()
	GameState.souls_changed.connect(update_souls)
	GameState.stats_changed.connect(update_estus)
	GameState.quest_changed.connect(func(_id): update_quest())
	GameState.toast.connect(toast)
	_last_souls = GameState.souls
	update_souls()
	update_estus()
	update_quest()

# ------------------------------------------------------------- construction
func _build_gauges() -> void:
	var tl := VBoxContainer.new()
	tl.position = Vector2(34, 26)
	tl.add_theme_constant_override("separation", 5)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(tl)
	hp_bar = StatBar.new()
	hp_bar.fill_color = Color(0.60, 0.09, 0.09)
	hp_bar.custom_minimum_size = Vector2(320, 13)
	tl.add_child(hp_bar)
	st_bar = StatBar.new()
	st_bar.fill_color = Color(0.36, 0.58, 0.26)
	st_bar.use_trail = false
	st_bar.custom_minimum_size = Vector2(230, 7)
	tl.add_child(st_bar)
	fp_bar = StatBar.new()
	fp_bar.fill_color = Color(0.25, 0.42, 0.78)
	fp_bar.use_trail = false
	fp_bar.custom_minimum_size = Vector2(170, 6)
	tl.add_child(fp_bar)

func _build_equipment() -> void:
	equip = EquipCluster.new()
	equip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	equip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	equip.offset_left = 28
	equip.offset_bottom = -18
	equip.offset_top = -188
	equip.offset_right = 198
	_root.add_child(equip)

func _build_souls() -> void:
	var box := HBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_right = -40
	box.offset_bottom = -34
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(22, 30)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func():
		var c := Vector2(11, 17)
		var pts := PackedVector2Array([c + Vector2(0, -11), c + Vector2(8, 0), c + Vector2(0, 11), c + Vector2(-8, 0)])
		icon.draw_colored_polygon(pts, Color(0.86, 0.66, 0.28, 0.95))
		var inner := PackedVector2Array([c + Vector2(0, -6), c + Vector2(4, 0), c + Vector2(0, 6), c + Vector2(-4, 0)])
		icon.draw_colored_polygon(inner, Color(1.0, 0.92, 0.7, 0.95)))
	box.add_child(icon)
	souls_label = UI.label("0", 32, UI.GOLD_BRIGHT)
	souls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(souls_label)
	souls_gain = UI.label("", 22, Color(0.85, 0.78, 0.6))
	souls_gain.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	souls_gain.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	souls_gain.grow_vertical = Control.GROW_DIRECTION_BEGIN
	souls_gain.offset_right = -40
	souls_gain.offset_bottom = -76
	souls_gain.modulate.a = 0.0
	_root.add_child(souls_gain)

func _build_quest() -> void:
	var qb := VBoxContainer.new()
	qb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	qb.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	qb.offset_top = 24
	qb.offset_right = -34
	qb.custom_minimum_size = Vector2(340, 0)
	qb.add_theme_constant_override("separation", 5)
	qb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qb.modulate.a = 0.88
	_root.add_child(qb)
	quest_title = UI.title_label("", 14, UI.GOLD, 3)
	quest_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	qb.add_child(quest_title)
	qb.add_child(UI.rule(Color(0.62, 0.55, 0.40, 0.35)))
	quest_text = UI.label("", 17, UI.MUTED)
	quest_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quest_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_text.custom_minimum_size = Vector2(340, 0)
	qb.add_child(quest_text)

func _build_prompt() -> void:
	prompt_box = PanelContainer.new()
	var sb := UI.panel_style(0.72)
	sb.content_margin_left = 14
	sb.content_margin_right = 18
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	sb.border_color = Color(0.55, 0.5, 0.38, 0.35)
	prompt_box.add_theme_stylebox_override("panel", sb)
	prompt_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt_box.offset_bottom = -128
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_box.visible = false
	_root.add_child(prompt_box)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	prompt_box.add_child(hb)
	var kp := PanelContainer.new()
	var ks := StyleBoxFlat.new()
	ks.bg_color = Color(0.06, 0.06, 0.07, 0.9)
	ks.border_color = Color(0.85, 0.78, 0.6, 0.9)
	ks.set_border_width_all(1)
	ks.set_corner_radius_all(2)
	ks.content_margin_left = 9
	ks.content_margin_right = 9
	ks.content_margin_top = 1
	ks.content_margin_bottom = 1
	kp.add_theme_stylebox_override("panel", ks)
	hb.add_child(kp)
	prompt_key = UI.label("E", 19, UI.GOLD_BRIGHT)
	kp.add_child(prompt_key)
	prompt_text = UI.label("", 22, UI.PARCHMENT)
	hb.add_child(prompt_text)

func _build_toast() -> void:
	toast_box = Control.new()
	toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_box.offset_top = 96
	toast_box.custom_minimum_size = Vector2(900, 56)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.modulate.a = 0.0
	_root.add_child(toast_box)
	var band := TextureRect.new()
	band.texture = UI.band_texture()
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.set_anchors_preset(Control.PRESET_FULL_RECT)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_child(band)
	toast_label = UI.label("", 21, UI.GOLD)
	toast_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_box.add_child(toast_label)

func _build_banner() -> void:
	banner_box = Control.new()
	banner_box.set_anchors_preset(Control.PRESET_CENTER)
	banner_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner_box.offset_left = -620
	banner_box.offset_right = 620
	banner_box.offset_top = -150
	banner_box.offset_bottom = 10
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_box.modulate.a = 0.0
	_root.add_child(banner_box)
	var band := TextureRect.new()
	band.texture = UI.band_texture()
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.set_anchors_preset(Control.PRESET_FULL_RECT)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_box.add_child(band)
	banner_label = UI.title_label("", 50, UI.GOLD_BRIGHT, 9)
	banner_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner_box.add_child(banner_label)

func _build_boss() -> void:
	boss_box = VBoxContainer.new()
	boss_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	boss_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	boss_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	boss_box.offset_bottom = -58
	boss_box.add_theme_constant_override("separation", 6)
	boss_box.visible = false
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(boss_box)
	boss_name = UI.label("", 22, UI.PARCHMENT)
	boss_box.add_child(boss_name)
	boss_bar = StatBar.new()
	boss_bar.fill_color = Color(0.58, 0.08, 0.08)
	boss_bar.custom_minimum_size = Vector2(620, 11)
	boss_box.add_child(boss_bar)

func _build_died() -> void:
	died_box = Control.new()
	died_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	died_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(died_box)
	died_dim = ColorRect.new()
	died_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	died_dim.color = Color(0, 0, 0, 0)
	died_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	died_box.add_child(died_dim)
	var band := TextureRect.new()
	band.texture = UI.band_texture()
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.set_anchors_preset(Control.PRESET_CENTER)
	band.grow_horizontal = Control.GROW_DIRECTION_BOTH
	band.grow_vertical = Control.GROW_DIRECTION_BOTH
	band.offset_left = -2000
	band.offset_right = 2000
	band.offset_top = -120
	band.offset_bottom = 120
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.name = "Band"
	band.modulate.a = 0.0
	died_box.add_child(band)
	died_label = UI.title_label("YOU DIED", 96, Color(0.62, 0.09, 0.09), 14)
	died_label.set_anchors_preset(Control.PRESET_CENTER)
	died_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	died_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	died_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	died_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	died_label.modulate.a = 0.0
	died_box.add_child(died_label)

# ------------------------------------------------------------------ updates
func set_hp(cur: float, mx: float) -> void:
	if cur < hp_bar.value - 0.5 and cur > 0.0:
		flash_damage()
	hp_bar.max_value = mx
	var w: float = 180.0 + mx * 1.45
	hp_bar.custom_minimum_size.x = w
	hp_bar.size.x = w
	hp_bar.set_value_animated(cur)

func set_fp(cur: float, mx: float) -> void:
	fp_bar.max_value = mx
	var w: float = 90.0 + mx * 1.1
	fp_bar.custom_minimum_size.x = w
	fp_bar.size.x = w
	fp_bar.value = cur

func set_stamina(cur: float, mx: float) -> void:
	st_bar.max_value = mx
	var w: float = 130.0 + mx * 1.0
	st_bar.custom_minimum_size.x = w
	st_bar.size.x = w
	st_bar.value = cur

func update_souls() -> void:
	var now: int = GameState.souls
	souls_label.text = _group(now)
	if now > _last_souls:
		souls_gain.text = "+" + _group(now - _last_souls)
		if _gain_tween:
			_gain_tween.kill()
		souls_gain.modulate.a = 1.0
		_gain_tween = create_tween()
		_gain_tween.tween_interval(1.1)
		_gain_tween.tween_property(souls_gain, "modulate:a", 0.0, 0.7)
	_last_souls = now

func _group(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

func update_estus() -> void:
	equip.queue_redraw()

func update_quest() -> void:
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
	quest_title.text = String(GameState.Story.QUESTS[shown]["title"]).to_upper()
	quest_text.text = GameState.objective(shown)

func set_prompt(t: String) -> void:
	if t == "":
		prompt_box.visible = false
		return
	var key := ""
	var rest := t
	if t.begins_with("["):
		var e: int = t.find("]")
		if e > 0:
			key = t.substr(1, e - 1)
			rest = t.substr(e + 1).strip_edges()
	prompt_key.text = key
	prompt_key.get_parent().visible = key != ""
	prompt_text.text = rest
	prompt_box.visible = true

func show_boss(name: String, cur: float, mx: float) -> void:
	boss_box.visible = true
	boss_name.text = name
	boss_bar.max_value = mx
	boss_bar.trail = cur
	boss_bar.value = cur

func hide_boss() -> void:
	boss_box.visible = false

func set_boss_hp(cur: float, mx: float) -> void:
	boss_bar.max_value = mx
	boss_bar.set_value_animated(cur)

func flash_damage() -> void:
	var t := create_tween()
	vignette.color = Color(0.45, 0, 0, 0.26)
	t.tween_property(vignette, "color:a", 0.0, 0.45)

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
	t.tween_property(toast_box, "modulate:a", 1.0, 0.3)
	t.tween_interval(2.4)
	t.tween_property(toast_box, "modulate:a", 0.0, 0.6)
	t.tween_callback(_next_toast)

func show_banner(text: String, color: Color, hold: float = 2.2) -> void:
	banner_label.text = text.to_upper()
	banner_label.add_theme_color_override("font_color", color.lerp(Color(0.92, 0.82, 0.55), 0.35))
	banner_box.modulate.a = 0.0
	banner_box.pivot_offset = banner_box.size * 0.5
	banner_box.scale = Vector2(0.95, 0.95)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(banner_box, "modulate:a", 1.0, 0.8)
	t.tween_property(banner_box, "scale", Vector2(1.0, 1.0), hold + 1.6).set_trans(Tween.TRANS_SINE)
	t.chain().tween_interval(hold)
	t.chain().tween_property(banner_box, "modulate:a", 0.0, 1.0)

func show_died() -> void:
	var band: Control = died_box.get_node("Band")
	died_label.pivot_offset = died_label.size * 0.5
	died_label.scale = Vector2(0.96, 0.96)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(died_dim, "color:a", 0.55, 1.6)
	t.tween_property(band, "modulate:a", 1.0, 1.4)
	t.tween_property(died_label, "modulate:a", 1.0, 1.6)
	t.tween_property(died_label, "scale", Vector2(1.04, 1.04), 4.0).set_trans(Tween.TRANS_SINE)

func hide_died() -> void:
	var band: Control = died_box.get_node("Band")
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(died_dim, "color:a", 0.0, 0.8)
	t.tween_property(band, "modulate:a", 0.0, 0.6)
	t.tween_property(died_label, "modulate:a", 0.0, 0.5)

func set_visible_hud(on: bool) -> void:
	_root.visible = on
