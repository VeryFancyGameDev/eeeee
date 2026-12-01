extends Node
## Registers every gameplay input action in code (keyboard, mouse, gamepad)
## and tracks which device the player used last (for on-screen prompts).

signal device_changed(is_gamepad: bool)

var using_gamepad: bool = false
var touch_active: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_move("move_left", KEY_A, JOY_AXIS_LEFT_X, -1.0)
	_move("move_right", KEY_D, JOY_AXIS_LEFT_X, 1.0)
	_move("move_forward", KEY_W, JOY_AXIS_LEFT_Y, -1.0)
	_move("move_back", KEY_S, JOY_AXIS_LEFT_Y, 1.0)
	_move("cam_left", KEY_LEFT, JOY_AXIS_RIGHT_X, -1.0)
	_move("cam_right", KEY_RIGHT, JOY_AXIS_RIGHT_X, 1.0)
	_move("cam_up", KEY_UP, JOY_AXIS_RIGHT_Y, -1.0)
	_move("cam_down", KEY_DOWN, JOY_AXIS_RIGHT_Y, 1.0)
	var mobile: bool = OS.has_feature("mobile")
	_action("light_attack", [KEY_J], [JOY_BUTTON_RIGHT_SHOULDER], [] if mobile else [MOUSE_BUTTON_LEFT])
	_action("heavy_attack", [KEY_K], [], [] if mobile else [MOUSE_BUTTON_RIGHT])
	_axis_btn("heavy_attack", JOY_AXIS_TRIGGER_RIGHT)
	_action("block", [KEY_Q, KEY_SHIFT], [JOY_BUTTON_LEFT_SHOULDER], [])
	_action("roll", [KEY_SPACE], [JOY_BUTTON_B], [])
	_action("interact", [KEY_E], [JOY_BUTTON_A], [])
	_action("use_item", [KEY_R], [JOY_BUTTON_X], [])
	_action("lock_on", [KEY_TAB], [JOY_BUTTON_RIGHT_STICK], [MOUSE_BUTTON_MIDDLE])
	_action("eat", [KEY_C], [JOY_BUTTON_Y], [])
	_action("skill", [KEY_F], [JOY_BUTTON_LEFT_STICK], [])
	_axis_btn("skill", JOY_AXIS_TRIGGER_LEFT)
	_action("stasis", [KEY_G], [JOY_BUTTON_DPAD_UP], [])
	_action("pause", [KEY_ESCAPE], [JOY_BUTTON_START], [])
	_action("quest_log", [KEY_L], [JOY_BUTTON_BACK], [])
	for a in ["move_left", "move_right", "move_forward", "move_back", "cam_left", "cam_right", "cam_up", "cam_down"]:
		InputMap.action_set_deadzone(a, 0.2)
	InputMap.action_set_deadzone("heavy_attack", 0.5)

func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)

func _move(action: String, key: Key, axis: JoyAxis, value: float) -> void:
	_ensure(action)
	var k := InputEventKey.new()
	k.physical_keycode = key
	InputMap.action_add_event(action, k)
	var j := InputEventJoypadMotion.new()
	j.axis = axis
	j.axis_value = value
	InputMap.action_add_event(action, j)

func _axis_btn(action: String, axis: JoyAxis) -> void:
	var j := InputEventJoypadMotion.new()
	j.axis = axis
	j.axis_value = 1.0
	InputMap.action_add_event(action, j)

func _action(action: String, keys: Array, buttons: Array, mouse: Array) -> void:
	_ensure(action)
	for key in keys:
		var k := InputEventKey.new()
		k.physical_keycode = key
		InputMap.action_add_event(action, k)
	for b in buttons:
		var j := InputEventJoypadButton.new()
		j.button_index = b
		InputMap.action_add_event(action, j)
	for m in mouse:
		var e := InputEventMouseButton.new()
		e.button_index = m
		InputMap.action_add_event(action, e)

func _input(event: InputEvent) -> void:
	var pad: bool = event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5)
	var kb: bool = event is InputEventKey or event is InputEventMouseButton
	if pad and not using_gamepad:
		using_gamepad = true
		device_changed.emit(true)
	elif kb and using_gamepad:
		using_gamepad = false
		device_changed.emit(false)
	if event is InputEventScreenTouch:
		touch_active = true

## Text for an on-screen button prompt, depending on the last used device.
func prompt(action: String) -> String:
	if using_gamepad:
		match action:
			"interact": return "A"
			"roll": return "B"
			"use_item": return "X"
			"eat": return "Y"
			"skill": return "LT"
			"stasis": return "D-Pad Up"
			"light_attack": return "RB"
			"heavy_attack": return "RT"
			"block": return "LB"
			"lock_on": return "R3"
			"quest_log": return "Back"
			"pause": return "Start"
		return action
	match action:
		"interact": return "E"
		"roll": return "Space"
		"use_item": return "R"
		"eat": return "C"
		"skill": return "F"
		"stasis": return "G"
		"light_attack": return "LMB"
		"heavy_attack": return "RMB"
		"block": return "Q"
		"lock_on": return "Tab"
		"quest_log": return "L"
		"pause": return "Esc"
	return action
