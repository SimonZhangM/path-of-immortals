extends "res://scripts/map/map_system_menu_controller.gd"

var reject := true

func _open_main_menu(tree: SceneTree) -> Error:
	if reject: return ERR_CANT_OPEN
	return super._open_main_menu(tree)
