extends SceneTree
## Static UI preview only; no mouse simulation or player save reads/writes.
const OUTPUT := "res://artifacts/tudimiao-chronicles-ui-20261126/"

func _initialize() -> void: run.call_deferred()

func settle() -> void:
	for frame in 4: await process_frame
	await RenderingServer.frame_post_draw

func check_gain_centers(page: Control, with_icons: bool) -> void:
	for group: CenterContainer in page.gain_groups:
		var row: HBoxContainer = group.get_child(0)
		var offset := row.position.x + row.size.x * 0.5 - group.size.x * 0.5
		print("GAIN CENTER ", group.name, " icons=", with_icons, " offset=", offset)
		# CenterContainer rounds child rects to pixels; the half-column is 241.5px.
		assert(absf(offset) <= 1.0)

func run() -> void:
	root.get_node("SavePlaytime").set_process(false)
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	var background := ColorRect.new()
	background.color = Color("142027")
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = load("res://scripts/map/map_service_panel.gd").new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_tudimiao.json"))
	var records: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/tudimiao_chronicles.json"))
	panel.present(event)
	panel.select_category("memories")
	for resolution in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = resolution
		for count in [0, 1, 5, 8]:
			panel.set_chronicle_entries(records.slice(0, count))
			if count == 8: panel.chronicle_page.select_entry(7)
			await settle()
			if count > 0:
				assert(panel.chronicle_page.phase_label.get_minimum_size().x <= panel.chronicle_page.layout.detail_phase_rect[2] - 16.0)
			var filename := "chronicles-last-%d.png" % resolution.x if count == 8 else "chronicles-%d-%d.png" % [count, resolution.x]
			assert(root.get_texture().get_image().save_png(OUTPUT + filename) == OK)
			print("CHRONICLE STATIC PREVIEW ", filename)
		# Explicit preview fixture only; production ages come from completion receipts.
		var with_age := records.duplicate(true)
		with_age[7].completed_age = 16
		panel.set_chronicle_entries(with_age)
		panel.chronicle_page.select_entry(7)
		await settle()
		var page = panel.chronicle_page
		assert(page.phase_label.text == "山海初识·16岁")
		assert(page.phase_label.get_minimum_size().x <= page.layout.detail_phase_rect[2] - 16.0)
		var divider_center: Vector2 = page.gains_separator.position + page.gains_separator.size * 0.5
		check_gain_centers(page, false)
		assert(root.get_texture().get_image().save_png(OUTPUT + "chronicles-age-%d.png" % resolution.x) == OK)
		# Verify future image+caption groups stay centered without moving the divider.
		for icon: TextureRect in page.gain_icons:
			icon.texture = GradientTexture2D.new()
			icon.show()
		await settle()
		check_gain_centers(page, true)
		assert(divider_center.is_equal_approx(page.gains_separator.position + page.gains_separator.size * 0.5))
	panel.queue_free()
	background.queue_free()
	await process_frame
	quit(0)
