extends "res://tests/fixtures/shop_test_base.gd"
## Check event boundaries independently of the user's audio device.
var heard := []

func expect(events: Array, label: String) -> void:
	check(heard == events, "%s: expected %s, heard %s" % [label, events, heard])
	heard.clear()

func run() -> void:
	AudioServer.set_bus_mute(0, true)
	var audio := root.get_node("UiButtonAudio")
	audio.click_played.connect(func(): heard.append(&"click"))
	audio.cue_played.connect(func(kind): heard.append(kind))
	for kind in audio.CUES:
		var player: AudioStreamPlayer = audio._cues[kind]
		var stream := player.stream as AudioStreamWAV
		check(player.bus == "Effects" and stream.mix_rate == 48000 and stream.stereo and stream.format == AudioStreamWAV.FORMAT_16_BITS and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, str(kind) + " is stereo PCM on Effects")
		if kind in [&"trade", &"page"]:
			check(is_equal_approx(player.volume_db, audio.player.volume_db - 2.0), str(kind) + " gain")
	var pick: AudioStreamOggVorbis = GameAudio.STREAMS.pick
	var place: AudioStreamOggVorbis = GameAudio.STREAMS.place
	check(not pick.loop and absf(pick.get_length() - 0.156) < 0.002, "pickup uses the first short click")
	check(not place.loop and absf(place.get_length() - 0.184) < 0.002, "placement uses the second short click")
	var click: AudioStreamOggVorbis = GameAudio.STREAMS.click
	check(audio.player.stream == click and not click.loop and absf(click.get_length() - 0.160) < 0.002, "global and combat buttons share the short non-looping click")
	check(audio.player.bus == "Effects" and is_equal_approx(audio.player.volume_db, -4.0), "global click retains Effects gain")
	var invalid: AudioStreamOggVorbis = GameAudio.STREAMS.invalid
	check(not invalid.loop and absf(invalid.get_length() - 0.400) < 0.002, "invalid placement uses the short non-looping rejection cue")
	var click_hash := FileAccess.get_sha256(click.resource_path)
	var pick_hash := FileAccess.get_sha256(pick.resource_path)
	var place_hash := FileAccess.get_sha256(place.resource_path)
	check(pick_hash != click_hash and place_hash != click_hash and pick_hash != place_hash, "pickup, placement and button clicks are distinct")
	pages()
	await equipment()
	await trades()
	print("UI CRAFT AUDIO: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func pages() -> void:
	var manual = load("res://scripts/map/map_help_manual.gd").new()
	root.add_child(manual)
	manual.tabs[manual.page_index].pressed.emit()
	manual.show_page(-1)
	expect([], "opening, current page and edges")
	manual.next_button.pressed.emit()
	manual.dots[0].pressed.emit()
	manual.tabs[1].pressed.emit()
	manual.previous_button.pressed.emit()
	manual.close_button.pressed.emit()
	expect([&"page", &"page", &"page", &"page", &"click"], "manual replaces clicks only when turning")
	manual.queue_free()
	var guide = load("res://scripts/ui/guide_overlay.gd").new()
	root.add_child(guide)
	guide._present("test", [guide.section("a","1",[]), guide.section("b","2",[])], true, 0.0, false)
	guide._forward.pressed.emit()
	guide._back.pressed.emit()
	expect([&"page", &"page"], "guide navigation")
	guide.dismiss()
	guide.queue_free()
	var letter = load("res://scripts/map/map_story_document.gd").new()
	root.add_child(letter)
	var page := {"title":"家书", "body":"平安。"}
	letter.present(page, true)
	letter.present(page, true)
	letter.present({"layout":"small", "title":"结束", "body":"收好"}, true)
	expect([&"page"], "letter opens once, refresh and notice silent")
	letter.queue_free()
	var item = load("res://scripts/map/map_item_document.gd").new()
	root.add_child(item)
	item.open_item("base.map_item.yesongnian_letter")
	item.action.pressed.emit()
	item.action.pressed.emit()
	expect([&"page", &"click"], "item letter turns then closes")
	item.queue_free()

func equipment() -> void:
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "load content")
	var layout := registry.get_board("base.board.bag")
	check(MapLoadoutStore.create_state(registry, layout).error.is_empty(), "load item definitions")
	var bag := InventoryState.new(registry, Vector2i(3,3))
	var badge = load("res://scripts/ui/armor_type_indicator.gd").new()
	root.add_child(badge)
	for kind in ["无甲", "轻甲", "轻甲", "重甲", "灵甲", "无甲"]:
		badge.update_type(kind, bag, registry)
	badge.pulse()
	badge.hide()
	badge.update_type("轻甲", bag, registry)
	expect([&"armor_clasp", &"armor_clasp", &"armor_soft", &"armor_soft"], "only visible armor changes")
	badge.queue_free()
	var board := Control.new()
	board.size = Vector2(500,500)
	root.add_child(board)
	var links = load("res://scripts/ui/board_link_overlay.gd").new()
	links.attach(board)
	check(bag.add_item("body", "base.map_item.coarse_cloth_armor", Vector2i(1,0)), "body")
	check(bag.add_item("arm", "base.map_item.t01_0014", Vector2i(2,0)), "arm")
	links.sync(bag, registry, layout, true)
	# Let initial resource loads settle before measuring the presentation delay.
	await settle()
	check(bag.add_item("leg", "base.map_item.t01_0015", Vector2i(2,1)), "leg")
	var start := Time.get_ticks_usec()
	root.get_node("UiButtonAudio").cue_played.connect(func(kind):
		if kind == &"board_link": print("Link delay (ms): ", (Time.get_ticks_usec()-start)/1000.0)
	)
	links.sync(bag, registry, layout, true)
	expect([], "link does not mask placement")
	await create_timer(0.12).timeout
	await process_frame # Timers precede tweens within a frame.
	expect([&"board_link"], "one delayed link chime")
	links.sync(bag, registry, layout, true)
	await create_timer(0.12).timeout
	await process_frame
	expect([], "refresh does not replay links")
	board.queue_free()
	await settle()

func trades() -> void:
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_optional_views = true
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	map._ensure_event_views()
	await settle()
	check(map.startup_error.is_empty(), "town startup")
	var state: MapLoadoutState = map.loadout
	var seed := state.snapshot()
	seed.placements = []
	seed.spirit_stones = 10000
	seed.owned_units = {"audio.dagger":"base.map_item.t01_0005"}
	seed.unit_enhancements = {"audio.dagger":1}
	check(state.restore(seed).is_empty(), "enhanced sale fixture")
	var forge := "base.map_event.qingshizhen.blacksmith"
	var shop: MapShop = map.shops[forge]
	state.shop_stocks[shop.definition.id] = shop.Stock.generate(shop.definition,state.records,1,state.calendar,12345)
	map.event_state.phase = "shop"
	map.event_state.active_id = forge
	var dialog: MapShopDialog = map.shop_dialog
	dialog.present(map.event_registry.events[forge], shop, state)
	dialog.set_selling(false)
	dialog.set_category("armor")
	dialog.select_slot(0)
	var purchased := dialog.selected_id
	dialog.buy_button.pressed.emit()
	expect([&"trade"], "buy button")
	dialog.set_selling(true)
	dialog.set_category("armor")
	dialog.select_slot(0)
	check(dialog.selected_id == purchased, "purchased armor available")
	dialog.buy_button.pressed.emit()
	expect([&"trade"], "ordinary sale")
	dialog.set_category("weapon")
	dialog.select_slot(0)
	dialog.buy_button.pressed.emit()
	expect([&"click"], "enhanced sale opens confirmation only")
	dialog.sale_confirmation.confirm_button.pressed.emit()
	expect([&"trade"], "enhanced sale confirmed")
	map._close_shop()
	map.event_state.phase = "inn"
	map.event_state.active_id = "base.map_event.qingshizhen.inn"
	map._present_event_progress()
	map.inn_dialog.set_mode("food")
	var food: MapShopDialog = map.inn_dialog.food_view
	food.select_slot(0)
	food.change_quantity(2)
	food.buy_button.pressed.emit()
	expect([&"trade"], "one cue per multi-item food purchase")
	map.queue_free()
	await settle()
