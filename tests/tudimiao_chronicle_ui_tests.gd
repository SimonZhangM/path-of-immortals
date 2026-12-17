extends SceneTree
## Isolated UI rendering, read-only projection and the new list's direct inputs only.
const OUTPUT := "res://artifacts/tudimiao-chronicles-ui-20261126/"
const View = preload("res://scripts/map/tudimiao_chronicle_view.gd")
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)

func settle() -> void:
	for frame in 4: await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw

func capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless": return
	check(root.get_texture().get_image().save_png(OUTPUT + filename + ".png") == OK, "save preview " + filename)

func mouse(control: Control, button: MouseButton) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await settle()

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false})
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string(View.DATA))
	check(View.entries({}, {}).is_empty(), "no invented memories for a new or missing story state")
	var quests := {"quest.prologue.hewanfengxian": {"done": ["closing"]}}
	var narrative := {"flags": {}, "npcs": {"base.npc.mother": {"done": ["base.dialogue.mother.mirror"]}}}
	check(View.entries(quests, narrative).size() == 1, "incomplete family dialogue is not narrated as completed")
	narrative.npcs["base.npc.mother"].done.append("base.dialogue.mother.past")
	check(View.entries(quests, narrative).size() == 2, "both family conversations enable their retrospective")
	var before: Array = [quests.duplicate(true), narrative.duplicate(true)]
	var projected: Array = View.entries(quests, narrative)
	projected[0].title = "test copy"
	check([quests, narrative] == before and View.entries(quests, narrative)[0].title == "河湾援手", "projection and view copies cannot mutate source story facts")
	var background := ColorRect.new()
	background.color = Color("142027")
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = preload("res://scripts/map/map_service_panel.gd").new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_tudimiao.json"))
	panel.present(event)
	panel.set_chronicle_entries([])
	await mouse(panel.tabs.memories, MOUSE_BUTTON_LEFT)
	var page = panel.chronicle_page
	check(page != null and page.visible and not panel.delivery_button.visible, "memories tab opens the new page without aid controls")
	check((load(page.layout.background) as Texture2D).get_image().has_mipmaps(), "chronicle background uses mipmaps")
	for resolution in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = resolution
		for count in [0, 1, 5]:
			panel.set_chronicle_entries(catalog.slice(0, count))
			await settle()
			check(page.visible_count() == count, "visible list length " + str(count))
			if count == 0:
				check(page.ellipsis_centers().is_empty() and page.empty_label.visible, "zero records has no invented dots or timeline")
			else:
				var points: PackedVector2Array = page.ellipsis_centers()
				check(points.size() == 3, "three continuation dots")
				var last: Array = page.layout.row_rects[count - 1]
				check(is_equal_approx(points[0].y + 32.0, float(last[1] + last[3]) + 3.0), "tail follows the actual last row")
				if count == 5:
					check(is_equal_approx(points[2].y + 32.0 + page.layout.ellipsis_radius, 801.0), "fifth-row last dot aligns with updated paper bottom")
			capture("chronicles-%d-%d" % [count, resolution.x])
	panel.set_chronicle_entries(catalog)
	await settle()
	await mouse(page.row_buttons[2], MOUSE_BUTTON_LEFT)
	check(page.selected_index == 2 and page.title_label.text == "引气初成", "actual row click updates matching detail")
	await mouse(page.row_buttons[2], MOUSE_BUTTON_WHEEL_DOWN)
	check(page.first_visible == 1, "wheel over a row advances exactly one slot")
	for i in 5: await mouse(page.row_buttons[2], MOUSE_BUTTON_WHEEL_DOWN)
	check(page.first_visible == 3 and page.row_titles[4].text == "山海第一页", "eight entries remain accessible and scrolling clamps at the end")
	await mouse(page.row_buttons[4], MOUSE_BUTTON_LEFT)
	check(page.title_label.text == "山海第一页", "last entry can be selected")
	capture("chronicles-last-2560")
	for i in catalog.size():
		page.select_entry(i)
		await settle()
		for key: String in ["detail_summary_rect", "memo_rect"]:
			var label: Label = page.summary_label if key == "detail_summary_rect" else page.memo_label
			check(label.get_minimum_size().y <= float(page.layout[key][3]) + 0.1, "text fits " + catalog[i].title + " " + key)
	await mouse(panel.tabs.prayer, MOUSE_BUTTON_LEFT)
	check(not page.visible and panel._background_view.material == null, "chronicle mask cannot leak into prayer")
	await mouse(panel.tabs.mutual_aid, MOUSE_BUTTON_LEFT)
	check(not page.visible and panel.delivery_button.visible and panel._background_view.material == null, "aid visuals restored on tab switch")
	panel.set_chronicle_entries(catalog.slice(0, 1))
	await mouse(panel.tabs.memories, MOUSE_BUTTON_LEFT)
	check(page.selected_index == 0 and page.first_visible == 0 and page.visible_count() == 1, "new visit data resets and removes stale rows")
	panel.queue_free()
	background.queue_free()
	await settle()
	# Verify the actual N27 dispatch supplies the read-only projection, without loading a player save.
	MapLoadoutStore.GameSaveSession.index_path = OUTPUT + "session.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.arrival_point_id = "base.map.quyu.qingshizhen.point.n27"
	map.defer_map_music = true
	map.defer_location_save = true
	map.defer_optional_views = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "town starts after chronicle integration")
	var state_before: Dictionary = map.loadout.snapshot().duplicate(true)
	check(map._start_registered_event("base.map.quyu.qingshizhen.point.n27", "click", true), "actual shrine dispatch opens service panel")
	map.service_panel.select_category("memories")
	await settle()
	check(map.service_panel.chronicle_page.records == View.entries(map.loadout.quests, map.loadout.narrative), "map passes actual quest and dialogue facts to the page")
	check(map.loadout.snapshot() == state_before, "reading chronicles does not change the loadout")
	map.queue_free()
	await settle()
	print("TUDIMIAO CHRONICLES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
