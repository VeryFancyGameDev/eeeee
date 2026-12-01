extends CanvasLayer
## Typewriter dialogue box with branching choices. Works with mouse, touch,
## keyboard and gamepad (choices are focusable buttons).

signal finished

const Story = preload("res://scripts/story.gd")
const UI = preload("res://scripts/ui_style.gd")

var panel: PanelContainer
var speaker_label: Label
var text_label: Label
var hint_label: Label
var choices_box: VBoxContainer
var nodes: Dictionary = {}
var current: Dictionary = {}
var active: bool = false
var typing: bool = false
var shown: float = 0.0
var ignore_until: int = 0

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = PanelContainer.new()
	var sb := UI.panel_style(0.84)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 20
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 0.17
	panel.anchor_right = 0.83
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_top = -250
	panel.offset_bottom = -30
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	speaker_label = UI.title_label("", 17, UI.GOLD, 4)
	vb.add_child(speaker_label)
	vb.add_child(UI.rule(Color(0.62, 0.55, 0.40, 0.3)))
	text_label = UI.label("", 25)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(600, 64)
	vb.add_child(text_label)
	choices_box = VBoxContainer.new()
	choices_box.add_theme_constant_override("separation", 6)
	vb.add_child(choices_box)
	hint_label = UI.label("", 15, UI.MUTED)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(hint_label)
	panel.gui_input.connect(_on_panel_input)
	visible = false

func is_open() -> bool:
	return active

## Run a node graph from Story.D (or a custom dictionary).
func start(first: String, graph: Dictionary = Story.D) -> void:
	if first == "" or active:
		return
	nodes = graph
	active = true
	GameState.in_dialogue = true
	visible = true
	ignore_until = Time.get_ticks_msec() + 250
	Sfx.play("book_open", -6.0)
	_show_node(first)

## Play a linear list of {"speaker","text"} lines.
func start_lines(lines: Array) -> void:
	var g := {}
	for i in lines.size():
		var n: Dictionary = (lines[i] as Dictionary).duplicate()
		n["next"] = "l%d" % (i + 1) if i + 1 < lines.size() else ""
		g["l%d" % i] = n
	start("l0", g)

func _show_node(id: String) -> void:
	if id == "" or not nodes.has(id):
		_close()
		return
	current = nodes[id]
	for cmd in current.get("do", []):
		GameState.run(cmd)
	var who: String = current.get("speaker", "")
	speaker_label.text = who.to_upper()
	speaker_label.visible = who != ""
	text_label.text = String(current.get("text", "")).format(GameState.text_vars())
	text_label.visible_characters = 0
	shown = 0.0
	typing = true
	_clear_choices()
	hint_label.text = ""

func _clear_choices() -> void:
	for c in choices_box.get_children():
		choices_box.remove_child(c)
		c.queue_free()

func _build_choices() -> void:
	var first: Button = null
	for c in current.get("choices", []):
		if not GameState.check(c.get("cond", "")):
			continue
		var b := UI.button(String(c["text"]).format(GameState.text_vars()), 22)
		b.pressed.connect(_choose.bind(c))
		choices_box.add_child(b)
		if first == null:
			first = b
	if first:
		first.grab_focus()

func _choose(c: Dictionary) -> void:
	Sfx.play("metal_click", -8.0)
	for cmd in c.get("do", []):
		GameState.run(cmd)
	if c.has("call"):
		(c["call"] as Callable).call()
	_clear_choices()
	_show_node(c.get("next", ""))

func _process(delta: float) -> void:
	if not active or not typing:
		return
	shown += delta * 55.0
	var total: int = text_label.text.length()
	text_label.visible_characters = int(shown)
	if shown >= total:
		_finish_typing()

func _finish_typing() -> void:
	typing = false
	text_label.visible_characters = -1
	if current.has("choices"):
		_build_choices()
	else:
		hint_label.text = "%s  Continue" % ("A" if Inputs.using_gamepad else "Enter / Tap")

func _advance() -> void:
	if Time.get_ticks_msec() < ignore_until:
		return
	if typing:
		_finish_typing()
	elif not current.has("choices"):
		Sfx.play("book_flip_1", -10.0)
		_show_node(current.get("next", ""))

func _input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_action_pressed("ui_accept") and not current.has("choices"):
		_advance()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and typing:
		_advance()
		get_viewport().set_input_as_handled()

func _on_panel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
	elif event is InputEventScreenTouch and event.pressed:
		_advance()

func _close() -> void:
	active = false
	visible = false
	GameState.in_dialogue = false
	_clear_choices()
	finished.emit()
