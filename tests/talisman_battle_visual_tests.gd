extends "res://tests/talisman_tests.gd"
func settle() -> void:
	for i in 8: await process_frame
func run() -> void:
	create_timer(50).timeout.connect(func():quit(2))
	AudioServer.set_bus_mute(0,true);root.size=Vector2i(1920,1080)
	check(registry.load_base_content(),"registry")
	var loaded:=MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(),"loadout")
	var state: MapLoadoutState=loaded.state
	state.cultivation_rank_id="base.cultivation.qi_refining";state.growth=CultivationGrowth.initial(1)
	state.spirit_stones=1000;state.inventory=InventoryState.new(registry,state.board.grid_size);state.storage=SharedStorage.new()
	var shop:=MapShop.new();check(shop.load_catalog("res://data/shops/qinglanzong_sect.json",state).is_empty(),"shop")
	var path: String="res://artifacts/talisman-v2/battle-preview-save.json"
	for code in ["jielingfu","chiyanfu","jifengfu"]:
		check(shop.purchase(state,TAL+code,3,path).is_empty(),"purchase "+code)
	for i in 3:
		check(state.place(state.drag_data("storage",state.storage.entries()[0].instance_id,3),Vector2i(i,0)),"place "+str(i))
	check(MapLoadoutStore.save(state,path).is_empty(),"preview save")
	var scene=load("res://scenes/main/main.tscn").instantiate()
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
	for entry: Dictionary in p.inventory.get_instances():
		if entry.item_id==TAL+"jielingfu": check(game.activate_manual(entry.instance_id),"activate sustained on real game manager")
	for entry: Dictionary in p.inventory.get_instances():
		if entry.item_id==TAL+"chiyanfu": check(game.activate_manual(entry.instance_id),"activate instant alongside sustained")
	for panel in [ui.ally_panel,ui.enemy_panel]: panel._process(0)
	await settle()
	var talisman_status: Dictionary=SpecialStatuses.snapshot(p,game.simulation)
	check(talisman_status.has("节灵符") and not talisman_status.has("汲锋符"),"only sustained status icon")
	var view: InventoryView=ui.ally_panel.bags[0]
	check(view.show_cooldown_badges,"shared timer visible in actual battle")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/talisman-v2/battle-types-1920.png")
	print("TALISMAN BATTLE VISUAL: %d checks, %d failures"%[checks,failures])
	scene.queue_free();await process_frame
	quit(1 if failures else 0)

