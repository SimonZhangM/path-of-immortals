extends "res://scripts/map/map_save_browser_controller.gd"

var reject := true
var attempts := 0

func _open_session_scene(tree: SceneTree) -> Error:
	attempts += 1
	if reject: return ERR_CANT_OPEN
	return super._open_session_scene(tree)
