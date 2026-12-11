extends SceneTree

const OUT := "res://artifacts/bag-polish"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func settle() -> void:
	for i in 8: await process_frame

func run() -> void:
	root.size = Vector2i(1920,1080)
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = ""
	root.add_child(map)
	var bag: MapLoadoutState = map.loadout
	var snapshot := bag.snapshot()
	snapshot.owned_units["test.tooltip.jade"] = "base.map_item.warm_jade"
	snapshot.owned_units["test.tooltip.book"] = "base.book.yinqijue"
	var preview_path := OS.get_environment("INVENTORY_REVISION_SAVE")
	if not preview_path.is_empty():
		snapshot = JSON.parse_string(FileAccess.get_file_as_string(preview_path))
		root.size = Vector2i(2560,1440)
	check(bag.restore(snapshot).is_empty(), "in-memory bag fixture")
	map.set_inventory_open(true)
	await settle()
	var panel: MapInventoryScreen = map.inventory_screen
	for button: Button in [map.status_header.tasks_button, map.status_header.locator_button]:
		check(button.is_visible_in_tree() and button.disabled and button.self_modulate.r < 0.7, "map-only button stays in place and dims")
	check(panel.storage_capacity.tooltip_text.contains("普通功法书") and panel.storage_capacity.mouse_filter != Control.MOUSE_FILTER_IGNORE, "capacity explanation accepts hover")
	check(panel.catalog.bag_used_slots() == bag.storage_used_slots(), "catalog capacity matches live inventory")
	for collection in ["all", "key", "cultivation"]:
		panel.catalog.set_filter("collection", collection)
		check(panel.catalog.visible_entries().any(func(row): return row.id == "base.book.yinqijue") == (collection != "cultivation"), "reading book category: " + collection)
	panel.catalog.set_filter("collection", "all")
	var heading: Control = panel.storage_heading.find_child("StorageTitleArtwork", true, false)
	check(is_equal_approx(heading.position.y, -9.25), "bag heading offset")
	check(is_equal_approx(panel.storage_capacity.position.y + panel.storage_capacity.number_center().y, 13.5), "capacity artwork and digits move together")
	if not preview_path.is_empty():
		print("BAG COUNTS: ", panel._collections.all.text, " / ", panel._collections.cultivation.text, " / ", panel._collections.key.text, " / ", panel.storage_capacity.text)
		await settle()
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
			var shot := root.get_texture().get_image()
			var bounds := panel.storage_heading.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, panel.storage_heading.size)
			check(shot.get_region(Rect2i(bounds.grow(22))).save_png(OUT + "/heading-2k.png") == OK, "capture native heading")
	var form = panel.sidebar_formations
	check(form.empty_hint.is_visible_in_tree() and not form.new_button.disabled, "empty list has a hint and create action")
	for btn: Button in form.action_buttons.values():
		check(btn.disabled, "empty list disables " + btn.name)
	for bonus: Label in panel.buff_bonus_values.values():
		var expected := Color("a1a8ae") if bonus.text == "+0" else Color("fff5c9")
		check(bonus.get_theme_color("font_color") == expected, "buff brightness matches its displayed amount")
	var host := ItemTooltipHost.for_control(panel)
	host.set_process(false)
	var search := panel.search_box
	if preview_path.is_empty():
		search.grab_focus()
		for character in "温玉佩":
			var key := InputEventKey.new()
			key.unicode = character.unicode_at(0)
			key.pressed = true
			root.push_input(key, true)
	else:
		panel.catalog.set_filter("search", "温玉佩")
	await settle()
	check(panel.grid.get_child_count() == 1 and panel.catalog.search_text == "温玉佩", "typed search filters bag (%s, %d)" % [panel.catalog.search_text,panel.grid.get_child_count()])
	var card: MapInventoryItemCard
	for child in panel.grid.get_children():
		if child is MapInventoryItemCard and child.entry.id == "base.map_item.warm_jade": card = child
	check(card != null, "warm jade appears in the bag")
	if card != null:
		host._show(card, card.entry.id)
		await settle()
		var rich := ""
		for line: RichTextLabel in host.tooltip.find_child("EffectDescription", true, false).get_children():
			rich += line.text
		for value in ["4点", "2/3", "5点", "6秒"]:
			check(("[color=#f5eedb]" + value + "[/color]") in rich, "warm jade highlights " + value)
		check(host.tooltip.find_child("InventoryActionHint", true, false) == null, "item tooltip has no action footer")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
			check(root.get_texture().get_image().save_png(OUT + "/bag.png") == OK, "render bag preview")
	host.dismiss(false)
	if not preview_path.is_empty():
		await finish(map)
		return
	var style := search.get_theme_stylebox("normal")
	var clear_center := Vector2(search.size.x - style.get_margin(SIDE_RIGHT) - search.get_theme_icon("clear").get_width() * 0.5, search.size.y * 0.5)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = search.get_global_transform_with_canvas() * clear_center
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await settle()
	check(search.text.is_empty() and panel.catalog.search_text.is_empty() and panel.grid.get_child_count() > 1, "clicking clear restores items")
	check(bag.save_formation("测试阵型", panel.config.formation_icons[0].icon).is_empty(), "save fixture formation")
	var id: String = bag.formations[0].id
	form.select_formation(id)
	check(not form.empty_hint.visible and not form.action_buttons.preview.disabled and form.action_buttons.restore.disabled, "selected formation can be called")
	panel._sidebar_formation_action("preview", id)
	check(not form.action_buttons.restore.disabled, "restore enabled during preview")
	panel._sidebar_formation_action("restore", id)
	check(form.action_buttons.restore.disabled, "restored board clears restore action")
	await finish(map)

func finish(map: Node) -> void:
	map.set_inventory_open(false)
	for button: Button in [map.status_header.tasks_button, map.status_header.locator_button]:
		check(button.is_visible_in_tree() and not button.disabled and button.self_modulate == Color.WHITE, "return to map restores controls")
	map.queue_free()
	await settle()
	print("INVENTORY_READABILITY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
