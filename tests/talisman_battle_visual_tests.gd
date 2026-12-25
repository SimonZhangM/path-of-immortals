extends "res://tests/talisman_tests.gd"
func settle() -> void:
	for i in 8: await process_frame
func run() -> void:
	create_timer(50).timeout.connect(func():quit(2))
	AudioServer.set_bus_mute(0,true);root.size=Vector2i(1920,1080)
	check(registry.load_base_content(), "registry")
	if failures: quit(1); return
	var loaded := MapLoadoutStore.create_state(registry, registry.get_board("base.board.qinglan_2"))
	check(loaded.error.is_empty(), "loadout " + loaded.error)
	if failures: quit(1); return
	var state: MapLoadoutState = loaded.state
	state.cultivation_rank_id = "base.cultivation.qi_refining"
	state.growth = CultivationGrowth.initial(1)
	state.spirit_stones = 1000
	state.inventory = InventoryState.for_board(registry, state.board)
	state.storage = SharedStorage.new()
	state.storage.put(state._unit("trial.board", "base.map_item.qinglan_board_2"))
	var shop := MapShop.new()
	check(shop.load_catalog("res://data/shops/qinglanzong_sect.json", state).is_empty(), "shop")
	var folder := "res://artifacts/talisman-v2/%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	check(DirAccess.make_dir_recursive_absolute(folder) == OK, "create preview folder")
	if failures: quit(1); return
	var path := folder.path_join("battle-preview-save.json")
	var codes := ["jielingfu", "chiyanfu", "jifengfu"]
	for code: String in codes:
		var error := shop.purchase(state, TAL + code, 3, path)
		check(error.is_empty(), "purchase " + code + " " + error)
		if failures: quit(1); return
	for i in codes.size():
		var id := stored_id(state, TAL + codes[i])
		check(not id.is_empty() and state.place(state.drag_data("storage", id, 3), Vector2i(i, 0)), "place " + codes[i])
		if failures: quit(1); return
	check(MapLoadoutStore.save(state, path).is_empty(), "preview save")
	if failures: quit(1); return
	var scene=preload("res://scenes/main/main.tscn").instantiate()
	var game: GameManager=scene.get_node("GameManager")
	game.loadout_save_path=path;game.enemy_id="base.enemy.chisong_liaozhu"
	scene.process_mode=Node.PROCESS_MODE_DISABLED
	var ui=scene.get_node("MainUI");ui.defer_battle_music=true
	root.add_child(scene);current_scene=scene;await settle()
	check(game.startup_error.is_empty(),"actual battle scene startup "+game.startup_error)
	if not game.startup_error.is_empty():quit(1);return
	var p: PartyMemberState=game.party[0]
	p.set_cultivation_rank("base.cultivation.qi_refining");p.spirit=p.maximum("spirit")
	game.start_battle()
	var equipped := {}
	for entry: Dictionary in p.inventory.get_instances():
		equipped[entry.item_id] = entry.instance_id
	for code: String in codes:
		check(equipped.has(TAL + code), "loaded " + code)
	for code in ["jielingfu", "chiyanfu"]:
		check(game.activate_manual(equipped.get(TAL + code, "")), "activate " + code)
	for panel in [ui.ally_panel,ui.enemy_panel]: panel._process(0)
	await settle()
	var talisman_status: Dictionary=SpecialStatuses.snapshot(p,game.simulation)
	check(talisman_status.has("节灵符") and not talisman_status.has("汲锋符"),"only sustained status icon")
	var view: InventoryView=ui.ally_panel.bags[0]
	check(view.show_cooldown_badges,"shared timer visible in actual battle")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(folder.path_join("battle-types-1920.png")) == OK, "save preview")
	check(view._pulses.size()==2, "both activated talismans flash in this fight")
	var flashes := view._pulses.values()
	game.restart()
	check(view._pulses.is_empty(), "restart clears old talisman flashes")
	for flash in flashes:
		check(not flash.overlay.visible and flash.overlay.is_queued_for_deletion(), "retired flash cannot draw on the new board")
	print("TALISMAN BATTLE VISUAL: %d checks, %d failures"%[checks,failures])
	scene.queue_free();await process_frame
	quit(1 if failures else 0)

