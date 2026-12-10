extends "res://tests/qingheyuan_tests.gd"

func alt(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ALT
	event.physical_keycode = KEY_ALT
	event.pressed = pressed
	root.push_input(event, true)

func run() -> void:
	output = "res://artifacts/map-location-names"
	save_path = output + "/fixture-%d.json" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(output)
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920,1080)
	var map := await boot("qingshizhen", TOWN + ".point.n13")
	if not map.startup_error.is_empty(): quit(1); return
	var inn: MapRoutePoint = map.content.get_node("Points/N13")
	var hidden: MapRoutePoint = map.content.get_node("Points/N01")
	var plain: MapRoutePoint = map.content.get_node("Points/N06")
	var junction: MapRoutePoint = map.content.get_node("Points/N37")
	junction.present_exploration(true, true)
	inn.present_exploration(true, true)
	hidden.present_exploration(false, false)
	map.content.position = map.map_viewport.size * 0.5 - inn.position * map.content.scale
	map._clamp_position()
	check(inn._nameplate == null, "dot before Alt")
	await create_timer(0.5).timeout
	alt(true)
	check(map.showing_location_names, "real Alt press reaches the region")
	if inn._nameplate == null: push_error("missing inn plaque"); quit(1); return
	var plate := inn._nameplate
	var label := plate.get_child(0) as Label
	check(plate.is_visible_in_tree() and inn.self_modulate.a == 0, "visible name replaces the route dot")
	check(label.text == "客栈" and label.get_theme_color("font_color") == Color.WHITE and label.get_theme_font("font").resource_path.ends_with("HarmonyOS_Sans_SC_Regular.ttf"), "white HarmonyOS location text")
	check(inn.get_parent().z_index + inn.z_index + plate.z_index > map.player.z_index, "plate drawn above player")
	check(plain._nameplate == null and plain.self_modulate.a == 1, "unnamed dot preserved")
	check(hidden._nameplate == null, "unexplored location concealed")
	check(junction.location_note == "客栈前街口" and junction._nameplate == null and junction.self_modulate.a == 1, "named junction without a sign keeps its dot")
	check(plate.mouse_filter == Control.MOUSE_FILTER_IGNORE and label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "decorative overlays")
	await capture("alt-held")
	check(plate.visible, "held through rendered frames")
	var quest_signs := preload("res://scripts/map/map_quest_signs.gd").new()
	quest_signs.configure(map.content.get_node("Points"), map.sign_motion)
	quest_signs.show_at([junction.point_id])
	await settle()
	check(junction._nameplate != null and junction._nameplate.is_visible_in_tree(), "temporary square sign enables junction name while held")
	quest_signs.show_at([])
	await settle()
	check(not junction._nameplate.visible and junction.self_modulate.a == 1, "retired quest sign restores junction dot while held")
	alt(false)
	check(not plate.visible and inn.self_modulate.a == 1, "release restores dot")
	alt(true)
	map.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(not map.showing_location_names and not plate.visible, "focus loss clears held names")
	alt(false)
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("LOCATION NAME HOLD: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
