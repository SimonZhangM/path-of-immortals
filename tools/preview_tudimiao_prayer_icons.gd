extends SceneTree
## Static rendering only: no mouse events, transactions or player save loads.
const OUTPUT := "res://artifacts/tudimiao-spacing-20261126"

func _initialize() -> void:
	call_deferred("render_previews")

func settle() -> void:
	for frame in 5:
		await process_frame
	await RenderingServer.frame_post_draw

func render_previews() -> void:
	root.get_node("SavePlaytime").set_process(false)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i.ZERO
	AudioServer.set_bus_mute(0, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var background := ColorRect.new()
	background.color = Color("142027")
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = load("res://scripts/map/map_service_panel.gd").new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_tudimiao.json"))
	panel.present(event)
	panel.select_category("prayer")
	var page = panel.prayer_page
	var item_records := {}
	for file: String in ["inventory_items", "herbs", "minerals", "enhancement_materials"]:
		for record: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % file)):
			item_records[record.id] = record
	var aid_entries: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/tudimiao_mutual_aid.json"))
	for resolution in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = resolution
		panel.select_category("prayer")
		for index in page.wishes.size():
			page.selected_index = index
			page.refresh()
			await settle()
			for icon: TextureRect in [page.effect_icon, page.description_icon]:
				assert(icon.texture != null and icon.texture.get_image().has_mipmaps(), "Prayer icon needs an imported mipmapped texture")
			for pair: Array in [[page.effect_icon, "effect_icon_rect"], [page.description_icon, "description_icon_rect"]]:
				var rect: Array = page.layout[pair[1]]
				var original_center := Vector2(rect[0] + rect[2] * 0.5, rect[1] + rect[3] * 0.5) - Vector2(32, 32)
				assert(pair[0].get_global_rect().get_center().distance_to(page.get_global_transform() * original_center) < 0.01, "Shrinking must retain the original icon center")
				assert(is_equal_approx(pair[0].get_global_rect().size.x, 43.2 * page.get_global_transform().x.length()), "Icon scales to 90 percent")
			var font: Font = page.incense_name.get_theme_font("font")
			var name_width := font.get_string_size("清香", HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x
			var dot_width := font.get_string_size("·", HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x
			var old_gap := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x + dot_width * 0.5
			assert(is_equal_approx(page.incense_separator.position.x + dot_width * 0.5 - page.incense_name.position.x - name_width, old_gap * 0.6), "Incense gap shrinks by 40 percent")
			var target := "%s/prayer-%d-%d.png" % [OUTPUT, index + 1, resolution.x]
			var error := root.get_texture().get_image().save_png(ProjectSettings.globalize_path(target))
			assert(error == OK, "Prayer icon preview could not be saved")
			print("PRAYER ICON PREVIEW: ", page.wish_title.text, " ", resolution, " -> ", target)
		panel.select_category("mutual_aid")
		for index in aid_entries.size():
			# Preview-only inventory numbers; no state construction, save or transaction.
			var entry: Dictionary = aid_entries[index].duplicate(true)
			entry.completed = false
			entry.choice = 0
			entry.eligible = true
			for row: Dictionary in entry.requirements:
				row.record = item_records[row.item_id]
				row.owned = row.quantity
				row.satisfied = true
			for row: Dictionary in entry.rewards: row.record = item_records[row.item_id]
			panel.show_aid(entry, index, aid_entries.size())
			await settle()
			var title: Label = panel.canvas.get_node("RequestTitle")
			assert(title.get_theme_font_size("font_size") == 37 and is_equal_approx(title.get_theme_font("font").variation_embolden, 0.12))
			assert(panel.entry_buttons[-1].position == Vector2(604, 283) and panel.entry_buttons[1].position == Vector2(686, 283))
			assert(panel.entry_buttons[-1].text == "‹ 上条" and panel.entry_buttons[1].text == "下条 ›")
			assert(panel.entry_buttons[1].get_rect().end.x < title.position.x, "Navigation must stay left of title")
			assert(root.get_texture().get_image().save_png("%s/aid-%d-%d.png" % [OUTPUT, index + 1, resolution.x]) == OK)
			print("AID STATIC PREVIEW: ", entry.title, " ", resolution)
	panel.queue_free()
	background.queue_free()
	await process_frame
	quit(0)
