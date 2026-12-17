extends "res://tests/tudimiao_prayer_ui_tests.gd"

var prayer_requests: Array = []

func move_pointer(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	root.push_input(event, true)
	await settle()

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path = OUT + "polish-session.json"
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
	check(map.startup_error.is_empty(), "map starts")
	if not map.startup_error.is_empty(): quit(1); return
	map._start_registered_event(POINT, "click", true)
	var panel = map.service_panel
	panel.select_category("prayer")
	await settle()
	var page = panel.prayer_page
	var before: Dictionary = map.loadout.snapshot().duplicate(true)
	page.prayer_requested.connect(func(id: String, quantity: int): prayer_requests.append([id, quantity]))
	check(page.previous_caption.text == "‹ 上一条" and page.next_caption.text == "下一条 ›", "navigation captions")
	await click(page.next_caption)
	check(page.selected_index == 1 and page.wish_title.text == "见多识广", "new next caption changes wish")
	await click(page.previous_caption)
	check(page.selected_index == 0 and page.wish_title.text == "融会贯通", "new previous caption changes wish")
	await click(page.previous_caption)
	check(page.selected_index == 3, "caption wraps backward")
	await click(page.next_caption)
	check(page.selected_index == 0, "caption wraps forward")
	check((page.minus_button.size * page.minus_button.scale).is_equal_approx(Vector2(29.6, 29.6)) and (page.plus_button.size * page.plus_button.scale).is_equal_approx(Vector2(29.6, 29.6)), "quantity buttons 80 percent: %s / %s, min %s, scale %s" % [page.minus_button.size, page.plus_button.size, page.minus_button.get_combined_minimum_size(), page.minus_button.scale])
	check(page.single_wish.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT, "notice left aligned")
	var duration_heading: Label = page.get_node("DurationHeading")
	var duration_text_width := duration_heading.get_theme_font("font").get_string_size(duration_heading.text, HORIZONTAL_ALIGNMENT_LEFT, -1, duration_heading.get_theme_font_size("font_size")).x
	check(is_equal_approx(page.single_wish.position.x, duration_heading.position.x + (duration_heading.size.x - duration_text_width) / 2), "notice first character aligns with duration first character")
	check(page.single_wish.get_theme_font_size("font_size") == page.get_node("DurationHeading").get_theme_font_size("font_size"), "notice matches duration font")
	check(page.get_node("IncenseName").position.y == 430 and page.incense_description.position.y == 478, "offering content down three source pixels")
	check(page.get_node("PreviewHeading").position.y == 529, "preview heading up three source pixels")
	check(page.incense_description.text == "一炷清香，聊表寸心。", "one incense description")
	check(page.incense_image.texture.resource_path.ends_with("-1zhi.webp") and page.incense_image.texture.get_image().has_mipmaps(), "one incense artwork with mipmaps")
	await click(page.plus_button)
	check(page.incense_count == 2 and page.incense_description.text == "两炷清香，诚心致意。" and page.duration_value.text == "20天", "two incense text and time")
	check(page.incense_image.texture.resource_path.ends_with("-2zhi.webp") and page.incense_image.texture.get_image().has_mipmaps(), "two incense artwork with mipmaps")
	await capture("polish-two-1920")
	await click(page.plus_button)
	check(page.incense_count == 3 and page.incense_description.text == "三炷清香，虔诚祈愿。" and page.plus_button.disabled, "three incense text and upper bound")
	check(page.incense_image.texture.resource_path.ends_with("-3zhi.webp") and page.incense_image.texture.get_image().has_mipmaps(), "three incense artwork with mipmaps")
	await click(page.minus_button)
	await click(page.minus_button)
	check(page.incense_count == 1 and page.minus_button.disabled and page.incense_description.text.begins_with("一炷"), "minus restores one and lower bound")
	check(page.burn_button.texture_normal.resource_path.ends_with("-qiyuan1.webp") and page.burn_button.texture_hover.resource_path.ends_with("-qiyuan2.webp"), "authored default and hover images")
	check(page.burn_button.texture_normal.get_image().has_mipmaps() and page.burn_button.texture_hover.get_image().has_mipmaps(), "button textures have mipmaps")
	check((page.burn_button.position + page.burn_button.size / 2 + Vector2(32, 32)).is_equal_approx(Vector2(1028, 785)), "full canvases share original center")
	await move_pointer(Vector2(10, 10))
	check(page.burn_button.get_draw_mode() == BaseButton.DRAW_NORMAL, "default button state")
	await capture("polish-default-1920")
	await move_pointer(page.burn_button.get_global_rect().get_center())
	check(page.burn_button.is_hovered() and page.burn_button.get_draw_mode() == BaseButton.DRAW_HOVER, "pointer selects hover image")
	await capture("polish-hover-1920")
	await click(page.burn_button)
	check(prayer_requests == [[page.wishes[0].id, 1]], "button emits current preview once")
	check(map.loadout.snapshot() == before, "UI request does not grant buffs or consume inventory")
	root.size = Vector2i(2560, 1440)
	page.set_incense(3)
	await move_pointer(Vector2(10, 10))
	await capture("polish-three-2560")
	map.queue_free()
	await settle()
	print("TUDIMIAO PRAYER POLISH: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
