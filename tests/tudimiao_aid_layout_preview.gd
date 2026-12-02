extends "res://tests/tudimiao_mutual_aid_tests.gd"
## Visual-only preview: no delivery, mouse input, clock advance or save mutation.

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path = OUT + "preview-session.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false})
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.arrival_point_id = POINT
	map.defer_map_music = true
	map.defer_location_save = true
	map.defer_optional_views = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "preview starts")
	if not map.startup_error.is_empty(): quit(1); return
	map._start_registered_event(POINT, "click", true)
	var panel = map.service_panel
	var before: Dictionary = map.loadout.snapshot().duplicate(true)
	for index in 3:
		var entry := Aid.view(map.loadout, index, 0)
		entry.completed = false
		entry.eligible = true
		for requirement: Dictionary in entry.requirements:
			requirement.owned = int(requirement.quantity) + 1
			requirement.satisfied = true
		panel.show_aid(entry, index, 3)
		await settle()
		check(panel.entry_counter.text == "（%d/3）" % (index + 1), "current entry counter")
		check(panel.entry_buttons[-1].position == Vector2(604, 283) and panel.entry_buttons[1].position == Vector2(686, 283), "navigation follows updated paper left of title")
		for i in 2:
			var card: TextureRect = panel.reward_backgrounds[i]
			check(card.texture.resource_path.ends_with("-weixuanzhong.webp"), "all rewards preserve the normal frame texture")
			check((card.material != null) == (int(entry.choice) == i), "only selected original frame uses highlight shader")
			check(panel.reward_buttons[i].tooltip_text.is_empty(), "reward simple tooltip removed")
			check(card.texture.get_image().has_mipmaps(), "reward art mipmaps")
			check((card.position + card.size * 0.5).is_equal_approx(panel.reward_buttons[i].position + panel.reward_buttons[i].size * 0.5), "reward art preserves slot center")
			check(panel.reward_buttons[i].get_theme_stylebox("normal") is StyleBoxEmpty and panel.reward_buttons[i].get_theme_stylebox("hover") is StyleBoxEmpty, "no extra selected or hover decoration")
		for control: Control in panel.aid_controls:
			if control is TextureRect and control.size == Vector2(157, 157):
				check(control.position + Vector2(32, 32) == Vector2(635, 360), "main request image fits updated paper")
			if control is Label and control.text == entry.title:
				check("HarmonyOS Sans SC" in control.get_theme_font("font").base_font.font_names, "request title uses Huawei font")
				check(control.get_theme_font_size("font_size") == 37 and is_equal_approx(control.get_theme_font("font").variation_embolden, 0.12), "request title smaller and visibly bold")
			if control is Label and control.autowrap_mode != TextServer.AUTOWRAP_OFF:
				check(control.get_line_count() <= 3, "note fits three lines")
				check(control.position.y + control.size.y <= 412, "note above baked requirement header")
		await capture("layout-%d-1920" % (index + 1))
		if index == 0:
			root.size = Vector2i(2560, 1440)
			await settle()
			await capture("layout-1-2560")
			root.size = Vector2i(1920, 1080)
			entry.eligible = false
			entry.choice = -1
			panel.show_aid(entry, index, 3)
			await settle()
			for card: TextureRect in panel.reward_backgrounds:
				check(card.texture.resource_path.ends_with("-weixuanzhong.webp"), "unselected rewards both use normal art")
			await capture("layout-disabled-1920")
			entry.choice = 1
			panel.show_aid(entry, index, 3)
			await settle()
			check(panel.reward_backgrounds[0].material == null and panel.reward_backgrounds[1].material is ShaderMaterial, "right reward selection moves in-place highlight")
			await capture("layout-right-selected-1920")
	panel.select_category("prayer")
	var page = panel.prayer_page
	check(page.previous_caption.text == "‹ 上条" and page.next_caption.text == "下条 ›", "short navigation labels with symbols")
	check("KaiTi" in page.wish_title.get_theme_font("font").font_names, "prayer title uses KaiTi")
	for control in [page.previous_caption, page.next_caption]:
		check("HarmonyOS Sans SC" in control.get_theme_font("font").font_names, "prayer header uses Huawei font")
	check(page.previous_button.tooltip_text.is_empty() and page.next_button.tooltip_text.is_empty(), "prayer simple tooltips removed")
	check(page.image_slots.incense_image.position + Vector2(32, 32) == Vector2(655, 443), "incense image follows updated offering frame")
	check(page.duration_value.position.x + 32 == 1256, "duration left ten pixels")
	await settle()
	var minus_center: Vector2 = page.minus_button.position + page.minus_button.size * page.minus_button.scale * 0.5
	var plus_center: Vector2 = page.plus_button.position + page.plus_button.size * page.plus_button.scale * 0.5
	check((page.quantity_label.position + page.quantity_label.size * 0.5).is_equal_approx((minus_center + plus_center) * 0.5), "quantity text centered between frames as a whole")
	for button in [page.minus_button, page.plus_button]:
		check((button.size * button.scale).is_equal_approx(Vector2(29.6, 29.6)), "quantity frame keeps requested size")
		check(button.text.is_empty() and button.draw.is_connected(page._draw_quantity_symbol.bind(button, button == page.plus_button)), "plus/minus drawn at frame center")
	check(page.previous_caption.text == panel.entry_buttons[-1].text and page.next_caption.text == panel.entry_buttons[1].text, "prayer and mutual aid navigation text match including symbols")
	var expected: Array = ["融会贯通", "见多识广", "巧舌如簧", "满载而归"]
	check(page.wishes.size() == expected.size(), "only four requested wishes remain")
	for index in expected.size():
		check(page.wish_title.text == expected[index], "four wishes retain requested order")
		await settle()
		if index == 0 or index == 3: await capture("four-prayers-%d-1920" % (index + 1))
		page.select_wish(1)
	check(page.selected_index == 0, "four wishes wrap to first")
	page.select_wish(-1)
	check(page.wish_title.text == "满载而归", "four wishes wrap backward")
	page.select_wish(1)
	page.set_incense(2)
	await settle()
	await capture("centered-prayer-2-1920")
	root.size = Vector2i(2560, 1440)
	page.set_incense(3)
	await settle()
	await capture("centered-prayer-3-2560")
	check(map.loadout.snapshot() == before, "visual preview leaves saved state untouched")
	map.queue_free()
	await settle()
	print("TUDIMIAO LAYOUT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
