extends "res://tests/map_shop_tests.gd"

const PASSIVE := "base.cultivation_book.metal_01"
const SPELL_BOOK := "base.cultivation_book.metal_05"
const BATTLE_EVENT := "base.map_event.qingshihewan.cliff_encounter"

func run() -> void:
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var path := "user://primary-book-%d.json" % Time.get_ticks_usec()
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.defer_map_music = true
	map.defer_optional_views = true
	map.inventory_save_path = path
	root.add_child(map)
	await settle()
	check(map.startup_error.is_empty(), "map opens")
	var state: MapLoadoutState = map.loadout
	var library := state.registry.library
	state.growth.roots = ["metal"]
	state.knowledge.acquire(library, PASSIVE)
	check(not state.knowledge.is_admitted(PASSIVE), "owning a book does not buy admission")
	check(not MapLoadoutStore.set_primary_book(state, PASSIVE, path).is_empty(), "unadmitted book cannot become primary")
	var legacy := CultivationKnowledge.new()
	check(legacy.restore({"version":1, "learned":{}, "practice":{PASSIVE:1.5}}, library, 1) and legacy.is_admitted(PASSIVE) and legacy.primary_book_id.is_empty(), "legacy progress retains admission without inventing a primary")
	check(not legacy.restore({"version":1, "learned":{}, "primary_book_id":SPELL_BOOK}, library, 1), "invalid primary rejected")
	state.knowledge.admit(library, PASSIVE)
	state.knowledge.admit(library, SPELL_BOOK)
	state.storage.put(state._unit("test.primary.passive", PASSIVE))
	map.set_technique_open(true)
	var screen: MapTechniqueScreen = map.technique_screen
	check(screen != null and screen.visible, "normal technique entry")
	if screen == null: quit(1); return
	screen.focus_book(PASSIVE)
	await settle()
	check(not screen.primary_button.disabled, "admitted passive book is selectable")
	await click(screen.primary_button)
	check(state.knowledge.primary_book_id == PASSIVE and screen.primary_button.disabled, "primary button click commits selection")
	var card = screen.book_cards.filter(func(c): return c.book_id == PASSIVE)[0]
	check(card.primary_tag.visible and card.status.text == "已入门", "zero-stage primary has both badges")
	check(screen.spell_detail.visible or screen.enhancement_detail.visible, "passive book has progress display")
	screen.focus_book(SPELL_BOOK)
	check(state.knowledge.primary_book_id == PASSIVE and card.primary_tag.visible, "browsing another book preserves primary")
	check(not MapLoadoutStore.set_primary_book(state, SPELL_BOOK, "user://absent-parent/fail.json").is_empty() and state.knowledge.primary_book_id == PASSIVE, "failed save preserves selection")
	if DisplayServer.get_name() != "headless":
		screen.focus_book(PASSIVE)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/primary-book-panel.png")
	map.set_technique_open(false)
	map.set_character_open(true)
	check(map.character_screen.technique_empty.text.contains(library.books[PASSIVE].name), "character panel follows primary")
	map.set_character_open(false)
	var site := MapCultivationSession.new()
	var site_event: Dictionary = map.event_registry.events["base.map_event.qingshihewan.cultivation_n32"]
	check(site.begin(site_event,"technique",5,0) and site.bind(state,map.player_status,path), "prepare at waterfall")
	check(site.selected_ids == [PASSIVE] and site.paused and not site.started, "site preselects carried eligible primary without starting time")
	var day := WorldCalendar.current_day(state.calendar)
	state.lodging_bonus = {"source_id":"base.lodging.qingshizhen.standard","percent":10,"start_day":day,"expires_day":day+10}
	var growth_before := int(state.growth.progress)
	check(MapLoadoutStore.save(state,path).is_empty(), "persist selected book")
	var game := GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = path
	game.enemy_id = "base.enemy.chisong_liaozhu"
	game.player_snapshot = map.player_status.battle_snapshot()
	root.add_child(game)
	game.set_process(false)
	check(game.startup_error.is_empty() and game.party[0].knowledge.primary_book_id == PASSIVE, "battle loads saved selection")
	var flow = load("res://scripts/map/map_battle_return.gd").new()
	flow.manager = game
	flow.player_status = map.player_status
	flow.events = map.event_state
	flow.event_id = BATTLE_EVENT
	flow.save_path = path
	check(not flow._award_victory().is_empty(), "no preparation award")
	game.start_battle()
	game.simulation._finish("victory", 1000000)
	flow.save_path = "user://absent-parent/fail.json"
	check(not flow._award_victory().is_empty() and game.loot_practice_caption.is_empty(), "failed victory not published")
	flow.save_path = path
	check(flow._award_victory().is_empty(), "retry commits victory")
	var settled := game._durable_snapshot.duplicate(true)
	var credited := int(settled.growth.progress) - growth_before
	check(credited == 550 and CultivationGrowth.cents(settled.learning.practice[PASSIVE]) == credited, "boosted victory grants the same 5.5 to a passive book")
	check(not settled.learning.practice.has(SPELL_BOOK) and game.loot_practice_caption.contains(library.books[PASSIVE].name), "only primary credited and named in reward")
	check(flow._award_victory().is_empty() and game._durable_snapshot == settled, "repeated reward receipt has no effect")
	check(MapLoadoutStore.load_into(state,path).is_empty() and CultivationGrowth.cents(state.knowledge.practice_value(PASSIVE)) == credited, "saved gain survives reload")
	var reward_panel = load("res://scripts/ui/battle_reward_dialog.gd").new()
	root.add_child(reward_panel)
	var empty_loot: Array[Dictionary] = []
	reward_panel.present_loot(empty_loot, {}, "", game.loot_practice_caption)
	check(reward_panel.practice_label.is_visible_in_tree() and reward_panel.practice_label.text.contains("+5.5"), "reward panel shows gain even without item drops")
	if DisplayServer.get_name() != "headless":
		reward_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await settle()
		await RenderingServer.frame_post_draw
		var area: Rect2i = Rect2i(reward_panel.canvas.get_global_rect()).intersection(Rect2i(Vector2i.ZERO, root.size))
		root.get_texture().get_image().get_region(area).save_png("res://artifacts/primary-book-reward.png")
	reward_panel.queue_free()
	state.growth.realm = 1
	state.growth.layer = 10
	state.growth.progress = CultivationGrowth.target(state.growth) - 37
	state.knowledge.practice[SPELL_BOOK] = 599.90
	var change_error := MapLoadoutStore.set_primary_book(state,SPELL_BOOK,path)
	check(change_error.is_empty(), "change primary for next victory: " + change_error)
	game._durable_snapshot = state.snapshot()
	flow._battle_id = "test.primary.partial-cap"
	var award_error: String = flow._award_victory()
	check(award_error.is_empty(), "victory crosses book threshold near character cap: " + award_error)
	var limited: Dictionary = game._durable_snapshot.learning
	check(limited.learned[SPELL_BOOK].level == 1 and is_equal_approx(limited.practice[SPELL_BOOK],0.27), "only the actual 0.37 is awarded across stage rollover")
	var spell: Dictionary = library.spells.values().filter(func(s): return s.book_id == SPELL_BOOK and int(s.learned_at_book_level) == 1)[0]
	check(game._durable_snapshot.owned_units.values().count(spell.id) == 1 and limited.practice[PASSIVE] == settled.learning.practice[PASSIVE], "one unlocked spell and no gain on former primary")
	flow._battle_id = "test.primary.at-cap"
	check(flow._award_victory().is_empty() and game._durable_snapshot.learning == limited, "zero credited cultivation at cap gives zero practice")
	for result in ["retreat","defeat","draw"]:
		game.simulation.state.result = result
		check(not flow._award_victory().is_empty() and game._durable_snapshot.learning == limited, result + " gives no practice")
	flow.free()
	game.queue_free()
	map.queue_free()
	await settle()
	print("PRIMARY BOOK PRACTICE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
