extends SceneTree
const PAGE = preload("res://scenes/entry/character_preparation.tscn")
const Tips = preload("res://scripts/entry/loading_tip_catalog.gd")
const DIR := "res://artifacts/loading-screen-preview-20261127/"
var checks := 0
var failures := 0
var received := {}
var visual_only := OS.get_environment("LOADING_VISUAL_ONLY") == "1"

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func settle() -> void:
	for frame in 4: await process_frame
func click(control: Control) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
	await settle()
func capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var snapshot := root.get_texture().get_image()
	snapshot.save_png(DIR + file_name + ".png")
	snapshot.save_jpg(DIR + file_name + ".jpg", 0.92)
func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(DIR)
	AudioServer.set_bus_mute(0, true)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var page = PAGE.instantiate()
	page.loading_preview_only = true
	root.add_child(page)
	current_scene = page
	await settle()
	page.creation_draft.set_manual_name("林澈")
	page.creation_draft.gender = "male"
	page.show_page(4)
	var chosen_roots: Array[String] = ["wood", "water"]
	page._finish_root_selection(chosen_roots)
	page.preparation_requested.connect(func(details: Dictionary): received = details)
	var original: Dictionary = page.creation_draft.root_selection.duplicate(true)
	if visual_only:
		page._request_preparation()
		await settle()
	else:
		await click(page.root_panel.enter_button)
	check(is_instance_valid(page.loading_preview), "fourth-page button opens loading art preview")
	var preview = page.loading_preview
	if not is_instance_valid(preview): quit(1); return
	var view = preview.view
	check(received.get("full_name") == "林澈" and received.get("root_selection") == original, "original preparation signal keeps selected identity and roots")
	check(view.config.backgrounds.has(view.background.texture.resource_path), "background uses a configured original asset directly")
	check(view.bar_background.z_index < view.fill.z_index and view.fill.z_index < view.bar_frame.z_index and view.sparks.z_index > view.bar_frame.z_index, "background fill frame sparks layer order")
	check(is_equal_approx(view.caption.get_rect().get_center().x, view.dots.get_rect().get_center().x) and view.dots.position.y > view.caption.position.y, "title and lower dots share centerline")
	check(view.progress >= 0.0 and view.progress < 1.0, "demonstration starts below completion")
	preview.set_process(false)
	view.set_process(false)
	var picked: Dictionary = view.selected_tip.duplicate(true)
	view.elapsed = 0.0
	for sample in [[0.0, "."], [0.39, ".."], [0.78, "..."], [1.5, "..."], [1.81, "."]]:
		view.elapsed = sample[0]
		view.advance_animation(0.0)
		check(view.dots.visible_count == str(sample[1]).length(), "one two three fixed-position dots then pause and repeat")
	check(view.selected_tip == picked, "tip stays fixed within the same opening")
	var all_tips := Tips.entries()
	var authored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Tips.PATH))
	check(not all_tips.is_empty() and all_tips.size() == authored.tips.size(), "all authored tips loaded")
	var text_font: Font = view.tip_label.get_theme_font("font")
	var longest := ""
	var longest_width := 0.0
	for tip in all_tips:
		var copy := "小提示：" + str(tip.text)
		check(copy.length() <= 22 and copy.ends_with("。"), "each complete tip including prefix and period is at most 22 characters")
		var width := text_font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, int(view.config.tips_font_size)).x
		if width > longest_width: longest_width = width; longest = copy
	check(longest_width <= view.tip_label.size.x, "all default-key tip text fits a single line")
	var stored_events := InputMap.action_get_events("map_character")
	InputMap.action_erase_events("map_character")
	var long_binding := InputEventKey.new()
	long_binding.physical_keycode = KEY_PRINT
	InputMap.action_add_event("map_character", long_binding)
	var long_key_tip: Dictionary = Tips.pick(["base.loading_tip.character"])
	check(("小提示：" + str(long_key_tip.text)).length() <= 22 and str(long_key_tip.text).ends_with("。"), "long remapped key also produces complete short copy")
	InputMap.action_erase_events("map_character")
	for event in stored_events: InputMap.action_add_event("map_character", event)
	if not visual_only:
		var old_binding := InputMap.action_get_events("map_character")
		InputMap.action_erase_events("map_character")
		var replacement := InputEventKey.new()
		replacement.physical_keycode = KEY_F8
		InputMap.action_add_event("map_character", replacement)
		check(Tips.pick(["base.loading_tip.character"]).text.contains("F8"), "tips read actual remapped shortcut")
		InputMap.action_erase_events("map_character")
		for event in old_binding: InputMap.action_add_event("map_character", event)
	for viewport in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = viewport
		await settle()
		check(view.get_global_rect().encloses(view.bar_frame.get_global_rect()), "bar remains in viewport")
		check(view.get_global_rect().encloses(view.tip_label.get_global_rect()), "tips remain in viewport")
		check(is_equal_approx(view.canvas.scale.x, view.canvas.scale.y), "original artwork scales uniformly")
		view.tip_label.text = longest
		view.elapsed = 2.83
		view.advance_animation(0.0)
		view.set_progress(0.70)
		await capture("loading-70-" + str(viewport.x))
	view.set_progress(0.0)
	await capture("loading-empty-2560")
	view.set_progress(1.0)
	await capture("loading-full-2560")
	preview.elapsed = preview.duration - 0.05
	preview._process(0.1)
	check(preview.finished and view.progress == 1.0, "demo completes and remains available for review")
	if visual_only:
		preview.close_preview()
	else:
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.pressed = true
		root.push_input(escape, true)
	await settle()
	check(not is_instance_valid(page.loading_preview) and current_scene == page and page.current_page == 4, "Esc returns to original fourth page")
	check(page.creation_draft.root_selection == original and page.creation_draft.full_name == "林澈", "return preserves root selection and name")
	if visual_only:
		page._request_preparation()
		await settle()
	else:
		await click(page.root_panel.enter_button)
	check(is_instance_valid(page.loading_preview) and page.loading_preview.view.progress < 0.1, "reopening creates a fresh demo and selects a tip")
	page.loading_preview.close_preview()
	await settle()
	check(not FileAccess.file_exists(MapLoadoutStore.DEFAULT_PATH), "preview does not create a character save")
	check(not FileAccess.file_exists("user://save_slots/live_session.json"), "preview does not create a working session")
	var result := FileAccess.open(DIR + ("visual-result.json" if visual_only else "result.json"), FileAccess.WRITE)
	result.store_string(JSON.stringify({"checks": checks, "failures": failures, "longest_tip_width": longest_width}, "\t"))
	result.close()
	page.queue_free()
	await settle()
	var music := root.get_node_or_null("EntryMusic")
	if music != null: music.queue_free()
	await settle()
	print("LOADING_SCREEN_CHECKS=", checks, " FAILURES=", failures)
	quit(1 if failures else 0)
