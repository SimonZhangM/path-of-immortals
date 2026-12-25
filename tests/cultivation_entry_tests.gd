extends SceneTree

const Files := preload("res://scripts/entry/save_file.gd")
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; printerr("FAIL: "+label)
func settle() -> void:
	for i in 6: await process_frame
func capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/cultivation-"+label+".png")

func run() -> void:
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1920,1080)
	var save_path := "user://cultivation-entry-%d.json" % Time.get_ticks_usec()
	var content := ContentRegistry.new()
	check(content.load_base_content(), "load fixture content")
	var made := MapLoadoutStore.create_state(content,content.get_board("base.board.bag"))
	check(made.error.is_empty(),"create isolated inventory")
	if not made.error.is_empty(): quit(1); return
	var state: MapLoadoutState = made.state
	state.growth = CultivationGrowth.initial(2)
	state.growth.experience = 150
	state.spirit_stones = 150
	state.is_test_save = true # Explicit stage-grant fixture, not a player save.
	var legacy := state.snapshot()
	legacy.erase("learning")
	check(Files.write(save_path,legacy)==OK,"write inventory without embedded or external learning")
	var manager := GameManager.new()
	manager.use_saved_loadout=true; manager.loadout_save_path=save_path
	root.add_child(manager); manager.set_process(false)
	check(manager.startup_error.is_empty(),"real game manager loads old save without learning file")
	check(manager.party[0].knowledge.learned.is_empty(),"old save grants no learned spells")
	var owned_before: Dictionary = manager._durable_snapshot.owned_units.duplicate()
	check(manager.record_book_acquired("base.cultivation_book.metal_04"),"acquire book through durable command")
	check(not manager.equip_known_book("base.cultivation_book.metal_04",Vector2i(2,1),true),"zero-stage original book cannot deploy")
	check(manager.record_cultivation_achievement("base.cultivation_book.metal_04",1),"record achieved stage through durable command")
	check(manager.record_cultivation_achievement("base.cultivation_book.metal_04",2),"record second stage")
	check(not manager.choose_cultivation_branch("base.cultivation_book.metal_04",2,"剑锋"),"branch requires the paid spell")
	manager.queue_free(); await settle()
	check(MapLoadoutStore.load_into(state,save_path).is_empty(),"load achieved stages")
	check(MapLoadoutStore.learn_combat_stage(state,"base.cultivation_book.metal_04",1,"",save_path).is_empty(),"learn from the map before entry")
	owned_before = state.snapshot().owned_units.duplicate()
	manager=GameManager.new(); manager.use_saved_loadout=true; manager.loadout_save_path=save_path
	root.add_child(manager); manager.set_process(false)
	check(manager.choose_cultivation_branch("base.cultivation_book.metal_04",2,"剑锋"),"branch persists through manager")
	check(manager.equip_learned_spell("base.spell.metal_01",Vector2i.ZERO),"learned spell independent placement")
	check(not manager.equip_learned_spell("base.spell.metal_01",Vector2i(1,0)),"real entry rejects duplicate spell")
	var expected := manager.party[0].knowledge.snapshot()
	var committed := Files.read(save_path)
	var disk_knowledge := CultivationKnowledge.new()
	check(committed.has("learning") and disk_knowledge.restore(committed.learning,content.library,2) and disk_knowledge.snapshot()==expected,"embedded learning restores the exact achieved stages and branch")
	check(committed.owned_units==owned_before and committed.growth.experience==0 and committed.spirit_stones==0,"enhancement charges both without issuing or losing units")
	check(not FileAccess.file_exists(save_path+".cultivation.json"),"current save needs no learning sidecar")
	var saved_bytes := FileAccess.get_file_as_bytes(save_path)
	var blocker := ProjectSettings.globalize_path(save_path+".tmp")
	check(DirAccess.make_dir_absolute(blocker)==OK,"block the working save temporary file")
	check(not manager.record_cultivation_achievement("base.cultivation_book.metal_04",3),"failed disk write rejects achievement")
	check(manager.party[0].knowledge.snapshot()==expected,"failed write rolls back in memory")
	check(FileAccess.get_file_as_bytes(save_path)==saved_bytes and manager._durable_snapshot.learning==expected,"failed learning write preserves committed bytes and snapshot")
	check(DirAccess.remove_absolute(blocker)==OK,"unblock same working save")
	check(manager.record_cultivation_achievement("base.cultivation_book.metal_04",3),"retry the same stage after storage recovers")
	expected = manager.party[0].knowledge.snapshot()
	manager.queue_free(); await settle()
	manager=GameManager.new(); manager.use_saved_loadout=true; manager.loadout_save_path=save_path
	root.add_child(manager); manager.set_process(false)
	check(manager.startup_error.is_empty() and manager.party[0].knowledge.snapshot()==expected,"learning survives real entry reload")
	check(manager._durable_loadout.knowledge == manager.party[0].knowledge,"battle and inventory share learned state")
	check(manager._durable_snapshot.owned_units==owned_before,"all unit identities preserved after reload")
	var before := manager.party[0].knowledge.snapshot()
	var invalid := FileAccess.open(save_path+".cultivation.json",FileAccess.WRITE); invalid.store_string("{bad"); invalid.close()
	check(not CultivationStore.load_into(manager.party[0].knowledge,manager.registry.library,4,save_path+".cultivation.json").is_empty() and manager.party[0].knowledge.snapshot()==before,"corrupt learning file reports error and retains state")
	manager.queue_free(); await settle()
	var scene: Node = load("res://scenes/main/cultivation_preview.tscn").instantiate()
	manager=scene.get_node("GameManager"); manager.preview_spell_id="base.spell.metal_03"; manager.preview_branch="返剑"
	# Use the live map's player presentation, not the retired prototype portrait.
	var status_registry := ContentRegistry.new()
	status_registry.load_base_content()
	var status := MapPlayerStatus.new()
	check(status.configure(status_registry, JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json"))).is_empty(), "current map player fixture")
	manager.player_snapshot = status.battle_snapshot()
	root.add_child(scene); manager.set_process(false); await settle()
	var ui: Control = scene.get_node("MainUI")
	check(manager.startup_error.is_empty() and manager.party[0].definition.max_spirit==50,"preview real scene with approved resource baseline")
	ItemTooltipHost.for_control(ui).technique_requested.emit("base.cultivation_book.metal_04")
	await settle()
	check(is_instance_valid(ui._book_details) and ui._book_details.visible and ui._book_details.learning_state==null,"battle preparation opens the book viewer without a writable map binding")
	ui._close_book_details()
	check(manager.party[0].inventory.get_instances().size()==2,"preview only deploys spell and weapon")
	manager.set_all_automatic(false)
	check(manager.set_item_automatic("preview.spell",false),"per-item manual command")
	check(not manager.set_item_automatic(manager.enemies[0].inventory.get_instances()[0].instance_id,false),"UI command cannot change enemy mode")
	ui._battle_button.pressed.emit()
	manager._process(8)
	check(manager.simulation.state.item_runtime["preview.spell"].activation_count==0,"manual waits at zero in real scene")
	check(manager.activate_manual("preview.spell"),"real manual activation command")
	await settle()
	check(ui.ally_panel.status_icons.slots["剑幕"].visible and ui.ally_panel.status_icons.counts["剑幕"].text=="30","authoritative sword screen visible")
	manager.simulation.timeline.apply_control(manager.party[0],"silence","spells",3_000_000,"fixture",8_000_000)
	manager._process(0); await settle()
	check(ui.ally_panel.combat_status.text.contains("沉默"),"control visible with Chinese name")
	var log_button: Button = ui.find_child("BattleLogButton",true,false)
	manager.pause_battle()
	await settle()
	log_button.pressed.emit(); await settle()
	check(ui._log_panel.visible,"battle record opens while paused")
	check(ui._battle_log.text().contains("回锋剑幕") and ui._battle_log.text().contains("沉默"),"battle record shows shield spell and control: "+ui._battle_log.text())
	await capture("screen-and-log")
	ui._log_panel.hide()
	var spell_bag: InventoryView = ui.ally_panel.bags[0]
	spell_bag._tooltip_key_at(spell_bag.board_layout.footprint_rect(Vector2i.ZERO,Vector2i.ONE,spell_bag.size).get_center())
	var tooltip: ItemTooltip = spell_bag.build_item_tooltip("")
	root.add_child(tooltip); tooltip.position=Vector2(900,180)
	check(tooltip.description.contains("返剑反击15") and tooltip.description.contains("生成30点剑幕"),"tooltip shows resolved branch effects with empty image")
	await settle(); await capture("spell-tooltip")
	tooltip.queue_free(); await settle()
	manager.pause_battle(); manager.set_adjustment(true)
	check(not manager.equip_known_book("base.cultivation_book.metal_04",Vector2i(2,1),true),"battle adjustment also rejects original book")
	check(manager.party[0].inventory.get_instances().all(func(entry): return manager.registry.get_item(entry.item_id).category != "book"),"no original book remains on battle board")
	scene.queue_free(); await settle()
	await _test_wind_target_mode()
	# Every definition is also built through the actual GameManager entry, using
	# the same 3x3 board and 50 spirit instead of the simulation test's large pool.
	var library := CultivationLibrary.new()
	var reg := ContentRegistry.new(); reg.load_base_content(); library=reg.library
	for id: String in library.spells:
		manager=GameManager.new(); manager.cultivation_preview=true; manager.preview_spell_id=id
		# Reproduce the same weapon hits for reactive spells in this short observation window.
		manager.battle_seed_override = 42
		root.add_child(manager); manager.set_process(false)
		check(manager.startup_error.is_empty(),"preview startup "+id)
		manager.start_battle()
		if id=="base.spell.earth_05":
			var spirit := manager.party[0].spirit
			manager._process(11.5)
			check(manager.simulation.state.item_runtime["preview.spell"].activation_count==1 and not manager.party[0].mountain_guard.is_empty() and is_equal_approx(spirit-manager.party[0].spirit,3.0),"ready guard stored for three spirit")
			manager._process(0.5)
			check(manager.simulation.state.item_runtime["preview.spell"].activation_count==1 and manager.party[0].mountain_guard.is_empty() and is_equal_approx(spirit-manager.party[0].spirit,3.0),"dummy's critical spends guard without a second payment")
		else:
			manager._process(13)
		if id=="base.spell.wind_07":
			check(manager.activate_manual("preview.spell","preview.weapon"),"select a cooling weapon for the first 回风引")
		check(manager.simulation.configuration_error.is_empty(),"preview settlement "+id)
		check(manager.simulation.state.item_runtime["preview.spell"].activation_count>0,"preview actually activates "+id)
		manager.queue_free(); await process_frame
	await settle()
	print("CULTIVATION ENTRY CHECKS %d; FAILURES %d" % [checks,failures])
	quit(1 if failures else 0)

func _test_wind_target_mode() -> void:
	var scene: Node = load("res://scenes/main/cultivation_preview.tscn").instantiate()
	var manager: GameManager = scene.get_node("GameManager")
	var ui: Control = scene.get_node("MainUI")
	manager.preview_spell_id = "base.spell.wind_08"
	manager.preview_branch = "乘风"
	manager.enemy_id = "base.enemy.shilianmukui"
	root.add_child(scene)
	manager.set_process(false)
	await settle()
	var p := manager.party[0]
	p.inventory = InventoryState.new(manager.registry, p.board.grid_size)
	check(p.inventory.add_item("preview.spell", manager.preview_spell_id, Vector2i.ZERO), "wind trigger")
	check(p.inventory.add_item("bow", "base.map_item.hunting_bow", Vector2i(2,0)), "first eligible")
	check(p.inventory.add_item("spear", "base.map_item.t01_0006", Vector2i(0,2)), "second eligible")
	manager.restart()
	manager.start_battle()
	manager.set_speed(1.0)
	await settle()
	var sim := manager.simulation
	check(ui._wind_button.is_visible_in_tree() and not sim.cultivation.wind_manual, "automatic wind target by default")
	ui._wind_button.pressed.emit()
	sim.timeline.set_all(p, false)
	sim.timeline.set_all(manager.enemies[0], false)
	sim.advance(8.0)
	for id in ["bow","spear"]:
		sim.timeline.change_cd(id, 6_000_000 - sim.timeline.remaining(id), 8_000_000)
	sim.t01.forced_rolls.assign([0.0, .99, .99])
	check(manager.activate_manual("preview.spell"), "wind casts before choice")
	manager._process(2.0)
	await settle()
	check(ui._cd_picker.picking and manager.wind_targeting() and sim.clock.time_usec == 8_400_000, "pause exactly at successful application")
	manager.toggle_pause()
	check(sim.clock.paused and not manager.can_adjust(), "choice locks ordinary pause and editing")
	ui._cd_picker.finish("spear")
	check(not sim.clock.paused and sim.timeline.remaining("spear") == 3_600_000 and sim.timeline.remaining("bow") == 5_600_000, "pick second through the battle UI")
	manager.restart()
	check(not manager.wind_targeting() and not manager.simulation.cultivation.wind_manual, "restart clears targeting")
	scene.queue_free()
	await settle()
