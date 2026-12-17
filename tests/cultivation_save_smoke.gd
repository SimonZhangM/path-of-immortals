extends "res://tests/fixtures/shop_test_base.gd"

const Files = preload("res://scripts/entry/save_file.gd")
const BOOK := "base.cultivation_book.wood_04"

func run() -> void:
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var isolated := "user://cultivation-smoke-%d.json" % Time.get_ticks_usec()
	var content := ContentRegistry.new()
	check(content.load_base_content(),"load fixture content")
	var made := MapLoadoutStore.create_state(content,content.get_board("base.board.bag"))
	check(made.error.is_empty(),"build independent legacy inventory")
	if not made.error.is_empty(): quit(1); return
	var fixture: MapLoadoutState = made.state
	fixture.growth = CultivationGrowth.initial(5)
	fixture.is_test_save = true
	fixture.content_grants[MapLoadoutState.TEST_SPELL_GRANT] = true
	fixture.narrative.flags["base.story.hewanfengxian.cultivation_unlocked"] = true
	fixture.storage.put(fixture._unit("test.smoke.wood-book",BOOK))
	var owned: Dictionary = fixture.snapshot().owned_units
	var slots := fixture.storage_used_slots()
	var legacy := fixture.snapshot()
	legacy.erase("learning")
	legacy.erase("achievements")
	check(Files.write(isolated,legacy)==OK,"write isolated legacy inventory")
	var map=load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path=isolated
	map.defer_map_music=true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),"isolated legacy save opens: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	check(map.player_status.rank_name.contains("化神") and map.loadout.growth.layer==1,"correct test realm")
	check(map.loadout.growth.roots.size()==7,"seven roots loaded")
	check(map.loadout.storage_used_slots()==slots and map.loadout.snapshot().owned_units==owned,"existing inventory and unit IDs retained")
	check(map.loadout.knowledge.learned.is_empty(),"existing zero mastery retained")
	check(Files.read(isolated).get("learning",{}).get("learned",null)=={},"migration embeds an empty learning ledger")
	var town: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_cultivation.json"))
	check(not MapEventRegistry.is_unlocked(map.loadout,town),"town N05 practice remains closed")
	await check_technique_controls(map,isolated)
	var point: String="base.map.quyu.qingshihewan.point.n32"
	map.travel.current_node_id=point
	map.travel.map_position=map.travel.node_positions[point]
	map.travel.stop_at_current_node()
	map._visit_exploration(point)
	check(map._try_start_event(point,"arrival",true),"unlocked waterfall opens on arrival")
	map._request_cultivation("technique",5)
	check(map.cultivation_progress_dialog.visible and map.cultivation_session!=null and map.cultivation_session.site.slots==2,"waterfall two-slot runtime")
	if map.cultivation_session==null: quit(1); return
	check(map.cultivation_session.paused and map.cultivation_session.waiting_for_books,"book modes wait for selection before time advances")
	check(map.loadout.snapshot().owned_units==owned,"entering training preserves exact ownership")
	map.loadout.knowledge.admit(map.loadout.registry.library,BOOK)
	map.cultivation_session.refresh_records()
	check(map.cultivation_session.select_books([BOOK]) and map.cultivation_session.paused,"selection still waits for start")
	check(not map.cultivation_session.select_books([BOOK,"base.cultivation_book.fire_04","base.cultivation_book.water_04"]),"waterfall rejects three books")
	map.cultivation_session.set_paused(true,0)
	map.cultivation_session.finish(0)
	var manager:=GameManager.new()
	manager.use_saved_loadout=true
	manager.loadout_save_path=isolated
	root.add_child(manager)
	manager.set_process(false)
	check(manager.startup_error.is_empty(),"battle entry with migrated save: "+manager.startup_error)
	check(manager.party[0].definition.max_hp==6400 and manager.party[0].definition.max_stamina==4000 and manager.party[0].definition.max_spirit==5000,"battle uses growth maxima")
	check(manager.party[0].test_spell_access,"previous test spell access retained")
	check(manager._durable_snapshot.owned_units==owned,"map and battle load the same physical units")
	manager.queue_free(); map.queue_free()
	await settle()
	print("CULTIVATION SAVE SMOKE: ",checks," checks; ",failures," failures")
	quit(1 if failures else 0)

func check_technique_controls(map: Node, path: String) -> void:
	var state: MapLoadoutState = map.loadout
	var general := "base.cultivation_book.water_02"
	for rank in range(1,5):
		check(state.knowledge.record_achievement(state.registry.library,general,rank,5),"seed reached rank")
	check(state.knowledge.choose(state.registry.library,general,1,"玄水凝锋"),"seed a committed branch by display name")
	check(MapLoadoutStore.save(state,path).is_empty(),"persist known branch and empty fourth rank choice")
	map.set_technique_open(true)
	var screen: MapTechniqueScreen = map.technique_screen
	screen.focus_book(general)
	await settle()
	var ledger := state.knowledge.snapshot()
	var original := FileAccess.get_file_as_bytes(path)
	var detail = screen.enhancement_detail
	for rank in [1,4]:
		screen.progress_art.rank_selection.select_rank(rank)
		await settle()
		var card = detail.cards[1]
		detail.options_scroll.scroll_vertical = roundi(card.position.y)
		await settle()
		await click(card.marker)
		check(card.selected and detail.selected_branch==card.record.branch_key,"card changes the preview at rank %d" % rank)
		check(not detail.learning_button.disabled,"reached rank shows enabled confirmation")
		await click(detail.learning_button)
		check(state.knowledge.snapshot()==ledger and FileAccess.get_file_as_bytes(path)==original,"confirming preview preserves ledger and save at rank %d" % rank)
	check(state.knowledge.branch(general,1)=="水锋" and state.knowledge.branch(general,4).is_empty(),"known choice and pending link both survive browsing")
	await click(screen.primary_button)
	check(state.knowledge.primary_book_id==general and Files.read(path).learning.primary_book_id==general,"map primary button commits to memory and disk")
	map.set_technique_open(false)
