extends SceneTree

const Browser = preload("res://scripts/entry/save_browser.gd")
const Catalog = preload("res://scripts/entry/save_catalog.gd")
const Files = preload("res://scripts/entry/save_file.gd")
var catalog := Catalog.new()
var directory := "res://artifacts/save-browser-default/run-%d/" % Time.get_ticks_usec()
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)

func write_slot(path: String, milliseconds: int, kind := "manual") -> void:
	check(Files.write(path,{"version":1,"board_id":"base.board.bag","placements":[],
		"save_info":{"saved_at_unix":int(milliseconds/1000),"saved_at_unix_ms":milliseconds,"save_kind":kind}})==OK,"write isolated slot")

func open_browser(in_game := true) -> Control:
	var view := Browser.new()
	view.catalog=catalog
	view.in_game=in_game
	root.add_child(view)
	for unused in 3: await process_frame
	return view

func close_browser(view: Control) -> void:
	view.queue_free()
	await process_frame

func selected(view: Control) -> Dictionary:
	return view.entries[view.selected_index]

func run() -> void:
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	DirAccess.make_dir_recursive_absolute(directory)
	catalog.index_path=directory+"slots.json"
	catalog.legacy_path=directory+"auto.json"
	catalog.manual_directory=directory
	var view := await open_browser()
	check(selected(view).get("empty_slot",false),"no saves selects empty manual slot")
	await close_browser(view)
	write_slot(catalog.legacy_path,200000,"auto")
	write_slot(catalog.quick_path(),300000,"quick")
	view=await open_browser()
	check(selected(view).get("empty_slot",false),"system-only saves still select empty manual slot")
	await close_browser(view)
	var paths: Array[String] = []
	for index in 8:
		var path := directory+"manual_%d.json" % index
		paths.append(path)
		write_slot(path,100000+index)
		check(catalog.register(path)==OK,"register manual slot")
	view=await open_browser()
	check(selected(view).path==paths[7],"latest manual selected, newer quick/auto ignored")
	check(view.list.scroll_vertical>0,"latest row automatically scrolled into view")
	var row: Control=view.row_buttons[view.selected_index]
	var visible_rect: Rect2=view.list.get_global_rect()
	var row_rect := row.get_global_rect()
	check(row_rect.position.y>=visible_rect.position.y-1 and row_rect.end.y<=visible_rect.end.y+1,"selected row vertically visible")
	check(view.row_buttons[view.selected_index].get_node("Selection").visible and not view.load_button.disabled,"highlight and read button follow selection")
	view.row_buttons[2].pressed.emit()
	check(selected(view).path==paths[0],"manual row selection still works")
	view.refresh()
	check(selected(view).path==paths[0],"refresh retains current selection")
	await close_browser(view)
	view=await open_browser()
	check(selected(view).path==paths[7],"reopening recomputes latest instead of last browsed slot")
	await close_browser(view)
	write_slot(paths[0],100008)
	view=await open_browser()
	check(selected(view).path==paths[0],"overwrite time wins even within same second and earlier row")
	await close_browser(view)
	check(Files.write(paths[1],{"broken":true,"save_info":{"saved_at_unix_ms":999999}})==OK,"corrupt fixture")
	view=await open_browser()
	check(selected(view).path==paths[0],"unreadable slot excluded")
	await close_browser(view)
	write_slot(paths[2],100009)
	check(DirAccess.rename_absolute(paths[2],paths[2]+".bak")==OK,"backup-only fixture")
	view=await open_browser()
	check(selected(view).path==paths[2],"recoverable backup uses its save time")
	await close_browser(view)
	var menu := preload("res://scenes/entry/start_menu.tscn").instantiate()
	menu.continue_fallback_path = catalog.legacy_path
	menu.save_catalog_override = catalog
	root.add_child(menu)
	menu._open_saves()
	view=menu.save_browser
	check(selected(view).path==catalog.quick_path(),"main-menu initial selection unchanged")
	await close_browser(menu)
	check(Files.write(paths[3],{"version":1,"board_id":"base.board.bag","placements":[],"save_info":{"saved_at_unix":500}})==OK,"seconds-only legacy fixture")
	check(catalog.describe(paths[3],6).saved_at_unix_ms==500000,"legacy seconds converted to milliseconds")
	check(Files.write(paths[3],{"version":1,"board_id":"base.board.bag","placements":[],"save_info":{"saved_at_unix_ms":123456789,"timezone_bias":0}})==OK,"milliseconds-only fixture")
	var ms_row := catalog.describe(paths[3],6)
	check(ms_row.saved_at_unix_ms==123456789 and ms_row.saved_at=="1970/01/02 10:17","display and sorting both use the timestamp from the snapshot")
	check(Files.write(paths[4],{"version":1,"board_id":"base.board.bag","placements":[]})==OK,"metadata-free legacy fixture")
	check(catalog.describe(paths[4],7).saved_at_unix_ms==int(FileAccess.get_modified_time(paths[4]))*1000,"old save falls back to file time")
	print("Save browser default selection: %d checks, %d failures" % [checks,failures])
	call_deferred("quit",1 if failures else 0)
