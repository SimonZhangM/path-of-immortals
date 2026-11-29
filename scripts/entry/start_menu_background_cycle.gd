extends RefCounted
## Presentation preference only; independent of character saves and game time.
static var state_path := "user://start_menu_background.cfg"

static func next_path(paths: Array, cycle_state_path: String = "") -> String:
	if paths.is_empty(): return "res://assets/UI-startbg-haianyuantiao.webp"
	var selected_state_path := state_path if cycle_state_path.is_empty() else cycle_state_path
	var state := ConfigFile.new()
	var index := 0
	if state.load(selected_state_path) == OK:
		var saved: Variant = state.get_value("background", "next_index", 0)
		if saved is int and saved >= 0: index = saved % paths.size()
	var selected: String = paths[index]
	state.set_value("background", "next_index", (index + 1) % paths.size())
	var error := state.save(selected_state_path)
	if error != OK:
		push_warning("界面背景顺序未能保存：%s" % error_string(error))
	return selected
