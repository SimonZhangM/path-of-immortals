extends SceneTree

const Catalog = preload("res://scripts/entry/save_catalog.gd")
const Files = preload("res://scripts/entry/save_file.gd")
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
var directory := "res://artifacts/save-browser-delete-close/run-%d/" % Time.get_ticks_usec()
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func settle() -> void:
	for i in 6: await process_frame
func click(button: Control) -> void:
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame
	await settle()
func escape(echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	event.echo = echo
	root.push_input(event,true)
	await settle()
func run() -> void:
	create_timer(50).timeout.connect(func():quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(2560,1440)
	DirAccess.make_dir_recursive_absolute(directory)
	var catalog := Catalog.new()
	catalog.index_path = directory+"slots.json"
	catalog.legacy_path = directory+"auto.json"
	catalog.manual_directory = directory
	Slots.auto_path = catalog.legacy_path
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"quick_save":true})
	var raw := {"version":1,"board_id":"base.board.bag","placements":[],"map_location":{"map_id":"base.map.quyu.qingshihewan","point_id":"N15"},"save_info":{"saved_at_unix":1795953600,"saved_at_unix_ms":1795953600000,"save_kind":"manual"}}
	for i in 6:
		var path := directory+"manual_%d.json"%i
		check(Files.write(path,raw)==OK and catalog.register(path)==OK,"create isolated save")
		if i == 0: check(Files.write(path,raw)==OK,"create backup")
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = Slots.working_path()
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	check(map.startup_error.is_empty(),"isolated map starts")
	if not map.startup_error.is_empty(): quit(1); return
	var controller = load("res://scripts/map/map_save_browser_controller.gd").new()
	controller.map = map
	controller.catalog_override = catalog
	map.add_child(controller)
	map.save_browser_controller = controller
	map._open_system_menu()
	map.system_menu_controller._act("saves")
	await settle()
	var browser = controller.browser
	check(browser.delete_requested.is_connected(controller.delete_slot),"actual game delete wiring")
	check(browser.delete_button.text=="删除" and browser.back_button.text=="存储" and browser.load_button.text=="读取","three action labels")
	check(browser.close_button.texture_normal.resource_path.ends_with("UI-battle-record-close.webp"),"requested corner art")
	for resolution: Vector2i in [Vector2i(2560,1440),Vector2i(1920,1080)]:
		root.size = resolution
		await settle()
		check(root.get_visible_rect().encloses(browser.close_button.get_global_rect()),"close fully on screen")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(directory+"saves-%d.png"%resolution.x)
	if OS.get_environment("SAVE_BROWSER_RENDER_ONLY") == "1":
		map.queue_free()
		await settle()
		print("SAVE BROWSER STATIC: ",checks," checks; ",failures," failures; ",directory)
		quit(1 if failures else 0)
		return
	var source := directory+"manual_0.json"
	for i in browser.entries.size():
		if browser.entries[i].path == source: browser.select(i)
	var working_hash := FileAccess.get_sha256(map.inventory_save_path)
	var remaining_hash := FileAccess.get_sha256(directory+"manual_1.json")
	browser.busy = true
	await click(browser.delete_button)
	await click(browser.close_button)
	await escape()
	check(controller.is_open() and FileAccess.file_exists(source),"busy blocks delete and closing")
	browser.busy = false
	await click(browser.delete_button)
	check(is_instance_valid(browser.delete_dialog) and browser.delete_dialog.visible and FileAccess.file_exists(source),"delete opens confirmation without removing save")
	check(browser.delete_dialog.message.text=="确定删除存档吗？","confirmation uses requested generic wording")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(directory+"delete-confirmation.png")
	var before_index: int = browser.selected_index
	browser.select(3)
	browser._request_slot()
	browser._request_action()
	browser._request_close()
	check(browser.selected_index==before_index and controller.is_open() and browser.delete_dialog.visible,"confirmation blocks selection and background actions")
	await click(browser.delete_dialog.cancel_button)
	check(FileAccess.file_exists(source) and FileAccess.file_exists(source+".bak") and not browser.delete_dialog.visible,"cancel preserves save and backup")
	await click(browser.delete_button)
	await escape()
	check(controller.is_open() and not browser.delete_dialog.visible and FileAccess.file_exists(source),"Escape cancels only deletion")
	await click(browser.delete_button)
	var right := InputEventMouseButton.new()
	right.button_index=MOUSE_BUTTON_RIGHT
	right.pressed=true
	root.push_input(right,true)
	await settle()
	check(not browser.delete_dialog.visible and FileAccess.file_exists(source),"right click cancels deletion")
	await click(browser.delete_button)
	await click(browser.delete_dialog.confirm_button)
	browser._confirm_delete()
	check(not FileAccess.file_exists(source) and not FileAccess.file_exists(source+".bak"),"delete removes selected save and backup")
	check(controller.is_open(),"deletion keeps browser open")
	check(FileAccess.get_sha256(map.inventory_save_path)==working_hash and FileAccess.get_sha256(directory+"manual_1.json")==remaining_hash,"current session and other saves untouched")
	for i in browser.entries.size():
		if browser.entries[i].get("empty_slot",false): browser.select(i)
	check(browser.delete_button.disabled,"empty manual slot cannot delete")
	browser.select(0)
	check(browser.delete_button.disabled,"empty quick slot cannot delete")
	check(Checkpoints.quick_save_now(map.loadout, map.inventory_save_path).is_empty(),"create visible quick slot")
	check(DirAccess.make_dir_absolute(Slots.quick_path()+".tmp")==OK,"block next quick write")
	Checkpoints.after_action(map.loadout, map.inventory_save_path, "trade_sell")
	DirAccess.remove_absolute(Slots.quick_path()+".tmp")
	browser.refresh()
	browser.select(0)
	await click(browser.delete_button)
	check(browser.delete_dialog.visible and not Checkpoints.pending_quick.is_empty(),"01 confirmation opens with an event save pending")
	await click(browser.delete_dialog.confirm_button)
	Checkpoints.retry_pending(5.0, map.inventory_save_path, true)
	browser.refresh()
	check(browser.entries[0].get("empty_system_slot",false) and not FileAccess.file_exists(Slots.quick_path()),"confirmed quick deletion survives retry in the browser")
	await escape(true)
	check(controller.is_open(),"held Escape ignored")
	await click(browser.close_button)
	check(not controller.is_open() and map.system_menu_controller.menu.visible,"corner click returns to system menu")
	map.system_menu_controller._act("saves")
	await settle()
	browser = controller.browser
	await click(browser.back_button)
	check(is_instance_valid(browser.overwrite_dialog) and browser.overwrite_dialog.visible,"store still opens overwrite prompt")
	await escape()
	check(controller.is_open() and not browser.overwrite_dialog.visible,"Escape first closes nested overwrite prompt")
	await escape()
	check(not controller.is_open() and map.system_menu_controller.menu.visible,"Escape closes browser to system menu")
	map.queue_free()
	await settle()
	# Main menu uses the same prompt before its existing delete action signal.
	var menu = load("res://scripts/entry/save_browser.gd").new()
	menu.catalog=catalog
	root.add_child(menu)
	menu.action_requested.connect(func(path: String):
		check(preload("res://scripts/entry/save_operations.gd").delete_slot(catalog,path).is_empty(),"menu confirmed delete succeeds")
		menu.refresh())
	await settle()
	var menu_source := directory+"manual_1.json"
	for i in menu.entries.size():
		if menu.entries[i].path==menu_source: menu.select(i)
	await click(menu.back_button)
	check(menu.delete_dialog.visible and FileAccess.file_exists(menu_source),"menu delete also requires confirmation")
	await click(menu.delete_dialog.cancel_button)
	check(FileAccess.file_exists(menu_source),"menu cancel preserves save")
	await click(menu.back_button)
	await click(menu.delete_dialog.confirm_button)
	check(not FileAccess.file_exists(menu_source),"menu confirm deletes selected save")
	menu.queue_free()
	await settle()
	print("SAVE DELETE/CLOSE: ",checks," checks; ",failures," failures; ",directory)
	quit(1 if failures else 0)
