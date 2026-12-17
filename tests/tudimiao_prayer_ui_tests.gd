extends "res://tests/tudimiao_ui_tests.gd"

const OUT := "res://artifacts/tudimiao-prayer-ui-20261126/"

func capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + filename + ".png")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path = OUT + "session.json"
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
	check(map.startup_error.is_empty(), "map starts with prayer page")
	if not map.startup_error.is_empty(): quit(1); return
	map._start_registered_event(POINT, "click", true)
	var panel = map.service_panel
	var before: Dictionary = map.loadout.snapshot().duplicate(true)
	check(panel.prayer_page == null, "prayer content is lazy")
	await click(panel.tabs.prayer)
	var page = panel.prayer_page
	check(page != null and page.visible, "native tab click opens prayer page")
	check(panel._background_view.texture.atlas.resource_path.ends_with("-jingxiangqiyuan.webp"), "prayer background selected")
	check(not panel.delivery_button.visible and not panel.gift_heading.visible and (panel.chronicle_page == null or not panel.chronicle_page.visible), "other-page overlays are hidden")
	for control: Control in panel.aid_controls: check(not control.visible, "aid control hidden")
	check(page.wishes.size() == 4 and page.selected_index == 0, "four wishes with first default")
	check(page.incense_count == 1 and page.duration_value.text == "10天" and page.blessing_title.text == "土地微佑", "one incense preview")
	check(page.minus_button.disabled and not page.plus_button.disabled, "one is minimum")
	await click(page.minus_button)
	check(page.incense_count == 1, "disabled minus does not underflow")
	await capture("prayer-one-1920")
	await click(page.plus_button)
	check(page.incense_count == 2 and page.duration_value.text == "20天" and page.blessing_title.text == "土地福佑", "two incense preview")
	await capture("prayer-two-1920")
	await click(page.plus_button)
	check(page.incense_count == 3 and page.duration_value.text == "30天" and page.blessing_title.text == "土地厚佑", "three incense preview")
	check(page.plus_button.disabled and not page.minus_button.disabled, "three is maximum")
	await click(page.plus_button)
	check(page.incense_count == 3, "disabled plus does not overflow")
	for index in page.wishes.size():
		check(page.selected_index == index, "next wish advances once")
		var wish: Dictionary = page.wishes[index]
		check(page.wish_title.text == wish.name and page.wish_summary.text == wish.summary, "name and summary match")
		check(page.effect_label.text == wish.effect_label and page.effect_change.text == wish.change, "effect preview matches wish")
		check(page.effect_label.text.length() == 4 and page.blessing_description.text == wish.description, "four-character effect and separate flavor")
		check(page.incense_count == 3 and page.duration_value.text == "30天", "wish switch preserves quantity")
		if index == 3: await capture("prayer-gathering-1920")
		await click(page.next_button)
	check(page.selected_index == 0, "last wraps to first")
	await click(page.previous_button)
	check(page.selected_index == 3, "first wraps backward to last")
	await click(page.minus_button)
	check(page.incense_count == 2, "minus decrements")
	check(page.single_wish.text == "一次只能祈愿一类", "notice reflects confirmed rule")
	for key: String in page.image_slots:
		if key == "incense_image":
			check(page.incense_image.texture.resource_path.ends_with("-2zhi.webp"), "incense art follows quantity")
		else:
			var icon: TextureRect = page.image_slots[key].get_child(0)
			check(icon.texture.resource_path == page.wishes[page.selected_index][key], "prayer art follows selected wish " + key)
	var rect: Array = page.layout.burn_button_rect
	check((page.burn_button.position + Vector2(32, 32)).is_equal_approx(Vector2(rect[0], rect[1])), "burn source position recorded")
	check(page.burn_button.size.is_equal_approx(Vector2(rect[2], rect[3])), "burn source size recorded")
	await click(page.burn_button)
	check(map.loadout.snapshot() == before, "authored burn art has no false grant or consumption")
	root.size = Vector2i(2560, 1440)
	await settle()
	await capture("prayer-gathering-2560")
	await click(panel.tabs.mutual_aid)
	check(not page.visible and panel.delivery_button.visible, "aid tab restored")
	check(panel._background_view.texture.atlas.resource_path.ends_with("-xianglihuji.webp"), "aid source restored")
	await click(panel.tabs.memories)
	check(not page.visible and panel.chronicle_page.visible, "chronicle page replaces the old blank page")
	await click(panel.tabs.prayer)
	check(page.selected_index == 3 and page.incense_count == 2, "tab round trip retains preview")
	await click(panel.canvas.get_node("LeaveButton"))
	check(not panel.visible and not map.event_state.is_active(), "leave still closes service")
	map._start_registered_event(POINT, "click", true)
	await click(panel.tabs.prayer)
	check(page.selected_index == 0 and page.incense_count == 1, "new visit resets preview to first and one")
	check(map.loadout.snapshot() == before, "all UI changes leave inventory calendar and save state untouched")
	check((load(page.layout.background) as Texture2D).get_image().has_mipmaps(), "prayer texture mipmaps")
	map.queue_free()
	await settle()
	print("TUDIMIAO PRAYER UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
