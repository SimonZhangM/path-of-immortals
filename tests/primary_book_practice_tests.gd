extends "res://tests/fixtures/shop_test_base.gd"

const PASSIVE := "base.cultivation_book.metal_01"
const SPELL_BOOK := "base.cultivation_book.metal_05"
const BATTLE_EVENT := "base.map_event.qingshihewan.cliff_encounter"

func capture_button(screen: Control, label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var area := Rect2i(screen.primary_button.get_global_rect()).grow(6)
	check(root.get_texture().get_image().get_region(area).save_png("res://artifacts/primary-book-"+label+".png")==OK, label)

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
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "map opens")
	var state: MapLoadoutState = map.loadout
	var library := state.registry.library
	var fixture := state.snapshot()
	fixture.growth = CultivationGrowth.initial(1)
	fixture.growth.roots = ["metal"]
	fixture.learning = CultivationKnowledge.new().snapshot()
	fixture.owned_units["test.primary.passive"] = PASSIVE
	check(state.restore(fixture).is_empty(), "one carried metal book at qi refining")
	state.knowledge.acquire(library, PASSIVE)
	check(not state.knowledge.is_admitted(PASSIVE), "owning a book does not buy admission")
	check(not MapLoadoutStore.set_primary_book(state, PASSIVE, path).is_empty(), "unadmitted book cannot become primary")
	var legacy := CultivationKnowledge.new()
	check(legacy.restore({"version":1, "learned":{}, "practice":{PASSIVE:1.5}}, library, 1) and legacy.is_admitted(PASSIVE) and legacy.primary_book_id.is_empty(), "legacy progress retains admission without inventing a primary")
	check(not legacy.restore({"version":1, "learned":{}, "primary_book_id":SPELL_BOOK}, library, 1), "invalid primary rejected")
	state.knowledge.admit(library, PASSIVE)
	map.set_technique_open(true)
	var screen: MapTechniqueScreen = map.technique_screen
	check(screen != null and screen.visible, "normal technique entry")
	if screen == null: quit(1); return
	screen.focus_book(PASSIVE)
	await settle()
	check(screen.book_cards.size()==1 and not screen.primary_button.disabled, "only admitted book is selectable")
	var starting_art := screen.primary_button.texture_normal
	check(screen.primary_caption.text=="开始修行" and screen.primary_caption.get_theme_color("font_color")==Color.WHITE, "inactive white caption")
	await capture_button(screen, "start")
	await click(screen.primary_button)
	check(state.knowledge.primary_book_id == PASSIVE and not screen.primary_button.disabled, "active single book can be cancelled")
	check(screen.primary_caption.text=="正在修行" and screen.primary_caption.get_theme_color("font_color")==Color.BLACK and screen.primary_button.texture_normal!=starting_art, "gold button with black caption")
	await capture_button(screen, "active")
	var card = screen.book_cards.filter(func(c): return c.book_id == PASSIVE)[0]
	check(card.primary_tag.visible and card.status.text == "已入门", "zero-stage primary has both badges")
	check(screen.spell_detail.visible or screen.enhancement_detail.visible, "passive book has progress display")
	await click(screen.primary_button)
	check(state.knowledge.primary_book_id.is_empty() and not card.primary_tag.visible and state.knowledge.is_admitted(PASSIVE), "single book cancellation preserves admission")
	check(screen.primary_caption.text=="开始修行" and screen.primary_caption.get_theme_color("font_color")==Color.WHITE and screen.primary_button.texture_normal==starting_art, "original art restored")
	check(JSON.parse_string(FileAccess.get_file_as_string(path)).learning.primary_book_id=="", "cancel saved")
	await capture_button(screen, "cancelled")
	await click(screen.primary_button)
	state.knowledge.admit(library, SPELL_BOOK)
	screen.refresh_admitted_books()
	card = screen.book_cards.filter(func(c): return c.book_id == PASSIVE)[0]
	screen.focus_book(SPELL_BOOK)
	check(state.knowledge.primary_book_id == PASSIVE and card.primary_tag.visible, "browsing another book preserves primary")
	var saved := FileAccess.get_file_as_bytes(path)
	var blocker := ProjectSettings.globalize_path(path + ".tmp")
	check(DirAccess.make_dir_absolute(blocker) == OK, "block this working file")
	await click(screen.primary_button)
	check(not screen.primary_hint.text.is_empty() and card.primary_tag.visible and state.knowledge.primary_book_id == PASSIVE, "failed button save retains primary, badge and an error")
	check(FileAccess.get_file_as_bytes(path) == saved, "failed button save preserves the working file")
	map.set_technique_open(false)
	map.set_technique_open(true)
	check(screen.primary_hint.text.is_empty() and not screen.primary_button.disabled and card.primary_tag.visible, "reopening recalculates the selected book and clears the save error")
	check(DirAccess.remove_absolute(blocker) == OK, "release the same path")
	await click(screen.primary_button)
	check(state.knowledge.primary_book_id == SPELL_BOOK and not card.primary_tag.visible and JSON.parse_string(FileAccess.get_file_as_string(path)).learning.primary_book_id == SPELL_BOOK, "retry writes the new primary")
	screen.focus_book(PASSIVE)
	await click(screen.primary_button)
	const GENERAL := "base.cultivation_book.water_02"
	check(not screen.focus_book(GENERAL), "unadmitted book is hidden")
	state.knowledge.admit(library, GENERAL)
	screen.refresh_admitted_books()
	screen.focus_book(GENERAL)
	check(not screen.primary_button.disabled and screen.primary_hint.text.is_empty(), "different root still permits primary practice")
	var realm: int = state.growth.realm
	state.growth.realm = 0
	screen.focus_book(PASSIVE)
	check(not screen.primary_button.disabled and screen.primary_caption.text == "正在修行" and screen.primary_hint.text.is_empty(), "capped primary can still be cancelled")
	state.growth.realm = realm
	state.knowledge.record_achievement(library, GENERAL, 1, realm)
	var branch: String = library.books[GENERAL].branches["1"][1]
	check(state.knowledge.choose(library, GENERAL, 1, branch), "seed a nondefault branch for the battle reader")
	state.knowledge.practice[GENERAL] = 12.5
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
	map.hide()
	var scene := preload("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.loadout_save_path = path
	game.enemy_id = "base.enemy.chisong_liaozhu"
	game.player_snapshot = map.player_status.battle_snapshot()
	root.add_child(scene)
	game.set_process(false)
	check(game.startup_error.is_empty() and game.party[0].knowledge.primary_book_id == PASSIVE, "battle loads saved selection")
	await check_battle_details(scene.get_node("MainUI"), game, path, GENERAL, branch)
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
	# Loading the first win marks the encounter as cooling down. The cap cases
	# below model new victories after respawn, with the same lodging bonus.
	check(map.event_state.completed.has(BATTLE_EVENT) and not map.event_state.target_available(map.event_registry.events[BATTLE_EVENT].point_id), "first victory closes its spawn")
	state.encounter_cooldowns[BATTLE_EVENT] = WorldCalendar.current_day(state.calendar)
	map._sync_calendar(false)
	check(not map.event_state.completed.has(BATTLE_EVENT), "cap fixtures start at the respawn deadline")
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
	check(limited.learned[SPELL_BOOK].spell_ranks.is_empty() and spell.id not in game._durable_snapshot.owned_units.values() and limited.practice[PASSIVE] == settled.learning.practice[PASSIVE], "victory completes practice without granting the spell or adding to the former primary")
	flow._battle_id = "test.primary.at-cap"
	check(flow._award_victory().is_empty() and game._durable_snapshot.learning == limited, "zero credited cultivation at cap gives zero practice")
	# Both the layer bonus and the enemy reward land in the same transaction.
	game._durable_snapshot.growth.layer = 1
	game._durable_snapshot.growth.progress = CultivationGrowth.target(game._durable_snapshot.growth) - 1
	game._durable_snapshot.growth.experience = CultivationGrowth.MAX_EXPERIENCE
	flow._battle_id = "test.primary.experience-cap"
	check(flow._award_victory().is_empty() and MapLoadoutStore.load_into(state,path).is_empty(), "full experience victory remains readable")
	check(state.growth.layer == 2 and state.growth.experience == CultivationGrowth.MAX_EXPERIENCE and state.battle_rewards.has(flow._battle_id), "experience cap preserves layer and receipt")
	limited = game._durable_snapshot.learning
	for result in ["retreat","defeat","draw"]:
		game.simulation.state.result = result
		check(not flow._award_victory().is_empty() and game._durable_snapshot.learning == limited, result + " gives no practice")
	flow.free()
	scene.queue_free()
	check_partial_day(map, site_event)
	map.queue_free()
	await settle()
	print("PRIMARY BOOK PRACTICE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check_battle_details(ui: Control, game: GameManager, path: String, general: String, branch: String) -> void:
	var before := game.party[0].knowledge.snapshot()
	var disk := FileAccess.get_file_as_bytes(path)
	ui._bag_button.pressed.emit()
	await settle()
	var panel: BattleStoragePanel = ui.storage_panel
	panel.catalog.set_filter("collection", "cultivation")
	panel.catalog.set_filter("category", "book")
	await settle()
	var carried := panel.cards.values().filter(func(c): return c.entry.id == PASSIVE)
	check(not carried.is_empty(), "carried primary appears in the preparation bag")
	if carried.is_empty(): return
	var host := ItemTooltipHost.for_control(ui)
	host._show(carried[0], PASSIVE)
	var details_button: TextureButton = host.tooltip.find_child("TechniqueDetails", true, false)
	details_button.pressed.emit()
	await settle()
	var screen: MapTechniqueScreen = ui._book_details
	check(is_instance_valid(screen) and screen.visible and screen.selected_book_id == PASSIVE, "book tooltip opens the real battle details")
	if not is_instance_valid(screen): return
	var primary = screen.book_cards.filter(func(c): return c.book_id == PASSIVE)[0]
	check(primary.primary_tag.visible and primary.status.text == "已入门" and screen.primary_button.disabled, "read-only primary shows both badges at rank zero")
	screen.focus_book(general)
	screen.progress_art.rank_selection.select_rank(1)
	var detail = screen.enhancement_detail
	check(detail.visible and detail.labels.ProgressValue0.text == "1 / 5" and detail.progress_bar.value == 12.5 and detail.progress_bar.max_value == 3600, "five-stage book shows the saved rank, progress and actual target")
	check(detail.progress_requirement_met and detail.selected_branch == branch, "five-stage book selects the saved second branch")
	screen.progress_art.rank_selection.select_rank(2)
	check(not detail.progress_requirement_met and detail.learning_button.disabled, "unreached rank remains ineligible")
	screen.focus_book(SPELL_BOOK)
	screen.progress_art.rank_selection.select_rank(1)
	check(screen.spell_detail.visible and screen.spell_detail.labels.ProgressValue0.text == "0 / 8" and screen.spell_detail.progress_bar.value == 0, "eight-stage spell page shows the character's ledger")
	screen.primary_button.pressed.emit()
	check(screen.primary_button.disabled and screen.save_path.is_empty() and game.party[0].knowledge.snapshot() == before and FileAccess.get_file_as_bytes(path) == disk, "battle viewer has no write binding even when the primary signal is emitted")
	ui._close_book_details()
	game.set_adjustment(false)

func check_partial_day(map: Node, event: Dictionary) -> void:
	var state: MapLoadoutState = map.loadout
	var path := "user://partial-day-%d.json" % Time.get_ticks_usec()
	var raw := state.snapshot()
	raw.placements = [{"instance_id":"test.guide", "item_id":"base.map_item.training_guide_stone", "cell":[0,0], "unit_ids":["test.guide"]}]
	raw.owned_units["test.guide"] = "base.map_item.training_guide_stone"
	raw.growth.progress = 0
	raw.growth.realm = 1
	raw.growth.layer = 1
	raw.growth.roots = ["metal"]
	raw.growth.day_usec = 3000000
	raw.growth.budget = 25
	raw.learning = {"version":1,"learned":{PASSIVE:{"level":0,"branches":{},"admitted":true}}, "primary_book_id":PASSIVE}
	raw.owned_units["test.combat"] = SPELL_BOOK
	check(state.restore(raw).is_empty() and state.knowledge.admit(state.registry.library, SPELL_BOOK), "restore three seconds of a day and both book types")
	map.player_status.apply_growth(state.growth)
	var session := MapCultivationSession.new()
	check(session.begin(event, "technique", 5, 0) and session.bind(state, map.player_status, path), "prepare with carried-over time")
	check(session.selected_ids == [PASSIVE] and session.pending_ids.is_empty() and not session.started, "eligible passive primary is immediately selected")
	check(session.select_books([SPELL_BOOK]) and session.selected_ids == [SPELL_BOOK], "before starting, an eight-stage book can replace the preselection immediately")
	check(int(state.growth.budget) == 25 and state.knowledge.practice_value(SPELL_BOOK) == 0, "selecting a book gives no retroactive payment")
	session.set_paused(false, 0)
	session.advance(3)
	check(session.error.is_empty() and is_equal_approx(state.knowledge.practice_value(SPELL_BOOK), 0.2) and int(state.growth.budget) == 45, "first guide payment credits the selected book within the same day")
	check(session.select_books([PASSIVE]) and session.pending_ids == [PASSIVE] and session.selected_ids == [SPELL_BOOK], "changing books after training starts queues tomorrow's selection")
	session.advance(54)
	check(session.elapsed_days == 1 and int(state.growth.day_usec) == 0 and session.selected_ids == [PASSIVE] and session.pending_ids.is_empty(), "switch occurs exactly at the end of the remaining day")
	check(is_equal_approx(state.knowledge.practice_value(SPELL_BOOK), 3.8) and state.knowledge.practice_value(PASSIVE) == 0, "all nineteen payments through the boundary belong to the original book")
	session.advance(3)
	check(is_equal_approx(state.knowledge.practice_value(PASSIVE), 0.2) and is_equal_approx(state.knowledge.practice_value(SPELL_BOOK), 3.8), "first payment on the new day belongs to the passive book")
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(disk.learning.primary_book_id == PASSIVE and disk.learning.practice == state.knowledge.practice and disk.growth.day_usec == 3000000, "day remainder and both practice balances saved with the unchanged primary")
	session.select_books([SPELL_BOOK])
	session.finish(0)
	check(session.begin(event, "balanced", 5, 0) and session.bind(state, map.player_status, path), "reuse session after a mid-day finish")
	check(session.selected_ids == [PASSIVE] and session.pending_ids.is_empty() and session.gains.is_empty() and session.simulation.state.time_usec == 0, "fresh session discards previous selection queue and timer")
	var after := state.snapshot()
	var stored := {}
	for unit_id: String in after.owned_units:
		if after.owned_units[unit_id] == PASSIVE: stored[unit_id] = PASSIVE
	after.warehouses = {"base.warehouse.qingshizhen.home":stored}
	check(state.restore(after).is_empty(), "store the primary in the warehouse")
	session.begin(event, "balanced", 5, 0)
	check(session.bind(state, map.player_status, path) and session.selected_ids.is_empty() and session.waiting_for_books, "warehouse primary is not preselected")
	session.set_paused(false, 0)
	check(session.paused and not session.started, "an empty selection cannot spend resources")
	check(session.select_books([SPELL_BOOK]) and session.selected_ids == [SPELL_BOOK] and not session.waiting_for_books, "first manual choice immediately fills an empty session")
	var old_practice := state.knowledge.practice_value(SPELL_BOOK)
	session.set_paused(false, 0)
	session.advance(3)
	check(is_equal_approx(state.knowledge.practice_value(SPELL_BOOK) - old_practice, 0.12) and state.knowledge.primary_book_id == PASSIVE, "balanced mode credits the first manual choice and preserves the permanent primary")
	check(state.restore(raw).is_empty(), "return to carried primary")
	state.growth.roots = ["water"]
	session.begin(event, "technique", 5, 0)
	check(session.bind(state, map.player_status, path) and session.selected_ids == [PASSIVE] and not session.waiting_for_books and session.select_books([PASSIVE]), "carried primary remains selectable without its root")
