extends SceneTree
## Static rendering and binding checks only. Run with isolated APPDATA/LOCALAPPDATA.
const OUTPUT := "res://artifacts/tudimiao-chronicle-art-20261126/"
const PREFIX := "res://assets/tanchuang-qingshizhen-tudimiao-chengzhangjishi-"

func _initialize() -> void: run.call_deferred()

func settle() -> void:
	for frame in 4: await process_frame
	await RenderingServer.frame_post_draw

func run() -> void:
	root.get_node("SavePlaytime").set_process(false)
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var background := ColorRect.new()
	background.color = Color("142027")
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = load("res://scripts/map/map_service_panel.gd").new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_tudimiao.json"))
	var records: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/tudimiao_chronicles.json"))
	var unique_paths: Dictionary = {}
	for record: Dictionary in records:
		var slug: String = record.id.trim_prefix("base.chronicle.").replace("_", "-")
		assert(record.list_icon == PREFIX + "list-" + slug + ".webp")
		assert(record.detail_art == PREFIX + "detail-" + slug + ".webp")
		assert(record.gain_icons.size() == record.gains.size())
		for i in 2: assert(record.gain_icons[i] == PREFIX + "gain-" + slug + "-%d.webp" % (i + 1))
		for path: String in [record.list_icon, record.detail_art] + record.gain_icons:
			assert(not unique_paths.has(path))
			unique_paths[path] = true
			var texture: Texture2D = load(path)
			assert(texture != null and texture.get_width() == texture.get_height())
			assert(texture.get_image().has_mipmaps())
	assert(records.size() == 8 and unique_paths.size() == 32)
	panel.present(event)
	panel.select_category("memories")
	for resolution in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = resolution
		panel.set_chronicle_entries(records)
		var page = panel.chronicle_page
		for index in records.size():
			page.select_entry(index)
			await settle()
			var record: Dictionary = records[index]
			assert(page.detail_art.visible and page.detail_art.texture.resource_path == record.detail_art)
			assert(page.title_label.text == record.title)
			for slot in page.visible_count():
				var row_record: Dictionary = records[page.first_visible + slot]
				assert(page.row_icons[slot].visible and page.row_icons[slot].texture.resource_path == row_record.list_icon)
				assert(page.row_titles[slot].text == row_record.title)
				assert(page.row_titles[slot].get_minimum_size().x <= page.layout.row_text_rect[2])
				assert(page.row_icons[slot].position.x + page.row_icons[slot].size.x <= page.layout.row_text_rect[0])
			for i in 2:
				assert(page.gain_icons[i].visible and page.gain_icons[i].texture.resource_path == record.gain_icons[i])
				assert(page.gain_labels[i].text == record.gains[i])
				var group: CenterContainer = page.gain_groups[i]
				var row: HBoxContainer = group.get_child(0)
				assert(absf(row.position.x + row.size.x * 0.5 - group.size.x * 0.5) <= 1.0)
				assert(row.size.x <= group.size.x and row.size.y <= group.size.y)
			assert(page.summary_label.get_minimum_size().y <= page.layout.detail_summary_rect[3])
			assert(page.memo_label.get_minimum_size().y <= page.layout.memo_rect[3])
			assert(root.get_texture().get_image().save_png(OUTPUT + "entry-%02d-%d.png" % [index + 1, resolution.x]) == OK)
			print("ART PREVIEW ", resolution.x, " ", record.id, " ", record.gains)
		# Shrinking the list and empty state must not retain a previous entry's artwork.
		panel.set_chronicle_entries(records.slice(0, 1))
		await settle()
		for slot in range(1, 5): assert(page.row_icons[slot].texture == null and not page.row_buttons[slot].visible)
		assert(page.detail_art.texture.resource_path == records[0].detail_art)
		panel.set_chronicle_entries([])
		await settle()
		assert(page.detail_art.texture == null and not page.detail_art.visible)
		for icon: TextureRect in page.gain_icons: assert(icon.texture == null and not icon.visible)
		for icon: TextureRect in page.row_icons: assert(icon.texture == null and not icon.visible)
	panel.queue_free()
	background.queue_free()
	await process_frame
	print("PASS: 32 textures; 8 entries at 1080p and 2K; binding, mipmaps, layout and stale-image checks.")
	quit(0)
