extends Node3D
## Anything the player can press "interact" on. Calls a method on the main scene.

var prompt: String = "Interact"
var method: StringName = &""
var arg: Variant = null
var interact_range: float = 2.6
var enabled: bool = true
var auto: bool = false   ## triggers by proximity instead of a button press

func can_interact() -> bool:
	return enabled and is_inside_tree()

func interact(player: Node3D) -> void:
	var game := get_tree().current_scene
	if game and game.has_method(method):
		if arg == null:
			game.call(method, self)
		else:
			game.call(method, self, arg)
