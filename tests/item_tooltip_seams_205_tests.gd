extends SceneTree

const HERB := "base.material.zhixuecao"
const RECIPE := "base.pill_recipe.hemostatic_pill"
const FOOD := "base.food.qingcha"
const SWORD := "base.map_item.qingshi_short_sword"
const FISHING_NET := "base.map_item.fishing_net"
const BOARD_BAG := "base.map_item.bag_board"
const BOARD_QL1 := "base.map_item.qinglan_board_1"

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func settle(frames := 4) -> void:
	for i in frames:
		await process_frame

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)

	var tmp_dir := "res://artifacts/review-class2-05-fix/tmp-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(tmp_dir))
	var save_path := tmp_dir + "save.json"

	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "content registry loads")
	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(made.error.is_empty(), "loadout creates: " + made.error)
	var loadout: MapLoadoutState = made.state

	# First rank makes a spell available for manual study.
	var book_id := ""
	var unlock_spell_id := ""
	for sid: String in registry.library.spells:
		var sp: Dictionary = registry.library.spells[sid]
		if int(sp.get("learned_at_book_level", 0)) == 1 and registry.library.books.has(sp.book_id):
			book_id = sp.book_id
			unlock_spell_id = sid
			break
	check(not book_id.is_empty() and not unlock_spell_id.is_empty(), "found level-1 spell unlocking book: %s -> %s" % [book_id, unlock_spell_id])

	# --- A4 & B1: ItemTooltip, ItemTooltipHost, MapTextureMetrics, MapItemArtwork, MapItemThumbnail, MapRewardItemTile ---
	# B1: classification_tags uses EQUIPPABLE_CATEGORIES allowlist (book without description & pill_recipe get no 占格)
	var bare_book := ItemData.new({
		"id": "test.bare.book",
		"name": "无简介古卷",
		"type": "book",
		"category": "book",
		"cooldown": 0,
		"size": [1, 1],
		"tags": ["功法", "书籍"],
		"effects": [],
	})
	var book_tags := ItemTooltip.classification_tags(bare_book)
	check(not book_tags.any(func(t): return str(t).begins_with("占格")), "bare book tooltip tags omit footprint label")
	var recipe_item := registry.get_item(RECIPE)
	check(recipe_item != null and not ItemTooltip.classification_tags(recipe_item).any(func(t): return str(t).begins_with("占格")), "pill_recipe tooltip tags omit footprint label")
	var sword_item := registry.get_item(SWORD)
	check(ItemTooltip.classification_tags(sword_item).any(func(t): return str(t).begins_with("占格")), "equippable weapon tooltip tags keep footprint label")

	# A4: MapTextureMetrics null texture guards
	var null_metrics := MapItemArtwork.TextureMetrics.inspect(null)
	check(null_metrics.has("visible_rect") and null_metrics.visible_rect == Rect2i(), "TextureMetrics.inspect(null) includes visible_rect")
	check(is_equal_approx(MapItemArtwork.TextureMetrics.artwork_scale(null), 1.0), "TextureMetrics.artwork_scale(null) returns 1.0")
	check(MapItemArtwork.TextureMetrics.alignment_center(null) == Vector2.ZERO, "TextureMetrics.alignment_center(null) returns ZERO")
	check(MapItemArtwork.TextureMetrics.alignment_offset(null, "tooltip") == Vector2.ZERO, "TextureMetrics.alignment_offset(null) returns ZERO")

	# A4: MapItemArtwork orphan attach_board_badge / remove_from_board safety
	var orphan_art := MapItemArtwork.new()
	orphan_art.configure(loadout.records[SWORD])
	orphan_art.attach_board_badge(1)
	check(orphan_art.board_badge == null, "attach_board_badge without parent stays null safely")
	orphan_art.remove_from_board()
	check(true, "remove_from_board without parent completes safely")

	# A4: ItemTooltipHost._show() before deferred add_child & missing SOURCE_META safety
	var dummy_ctrl := Control.new()
	root.add_child(dummy_ctrl)
	var host := ItemTooltipHost.for_control(dummy_ctrl)
	host._show(dummy_ctrl, "missing") # lacks SOURCE_META, must not crash
	ItemTooltipHost.bind(dummy_ctrl, func(_p): return SWORD, func(_k):
		var tip := ItemTooltip.new()
		tip.configure(sword_item)
		return tip
	)
	host._show(dummy_ctrl, SWORD) # before deferred add_child completes: safely ignored without null viewport crash
	check(not is_instance_valid(host.tooltip), "ItemTooltipHost._show safely no-ops before host enters tree")
	await settle(2)
	host._show(dummy_ctrl, SWORD)
	check(is_instance_valid(host.tooltip), "ItemTooltipHost._show displays tooltip once host is in tree")
	host.dismiss(false)
	dummy_ctrl.queue_free()

	# A4: MapItemThumbnail rectangular background freed-before-deferred safety
	var thumb_holder := Control.new()
	root.add_child(thumb_holder)
	var rect_thumb := MapItemThumbnail.create(thumb_holder, loadout.records[SWORD], 80.0, 120.0)
	rect_thumb.free()
	thumb_holder.queue_free()
	await settle(2)
	check(true, "MapItemThumbnail deferred layout survives immediate free")

	# A4: MapRewardItemTile renders enhanced item tooltip using item_for_entry
	var reward_tile := preload("res://scripts/map/map_reward_item_tile.gd").new()
	reward_tile.loadout = loadout
	var enh_sword_rec := EquipmentEnhancement.record(loadout.records[SWORD], 1)
	enh_sword_rec.quantity = 1
	reward_tile.configure(enh_sword_rec)
	root.add_child(reward_tile)
	var reward_tip := reward_tile.build_item_tooltip("") as ItemTooltip
	check(reward_tip != null, "MapRewardItemTile builds tooltip")
	var reward_tags: Array = reward_tip.find_child("CategoryTags", true, false).get_children().map(func(c): return c.text)
	check("强化一次" in reward_tags, "MapRewardItemTile tooltip reflects enhancement level via item_for_entry")
	reward_tip.free()
	reward_tile.queue_free()
	await settle(2)

	# --- A1: Layer 2 Training Retreat Book Progress survives return_to_map / persist_consumption ---
	var snap := loadout.snapshot()
	snap.growth = loadout._growth_for_rank("base.cultivation.qi_refining")
	var story := QinglanDepartureQuest.initial()
	story.accepted_location = QinglanDepartureQuest.data.accepted_location
	story.token_received = true
	story.done = ["mother", "pharmacy", "clinic", "outpost", "mountain_gate", "gate", "reunion", "root_test", "trial_intro", "trial_battle", "trial_passed", "registration", "residence", "letters"]
	story.visited_peaks.assign(QinglanDepartureQuest.data.exploration.peaks.map(func(peak): return peak.id))
	snap.quests[QinglanDepartureQuest.ID] = story
	snap.map_location = QinglanDepartureQuest.data.locations.trial_intro.duplicate()
	snap.bag_capacity = 30
	snap.owned_units = {
		"u.sword.0": SWORD,
		"u.herb.0": HERB,
		"u.recipe.0": RECIPE,
		"u.food.0": FOOD,
		"u.net.0": FISHING_NET,
		"u.board.bag": BOARD_BAG,
		"u.board.ql1": BOARD_QL1,
		"u.book.0": book_id,
	}
	snap.placements = []
	var target_cents := int(CultivationGrowth.book_target(registry.library, loadout.knowledge, book_id))
	snap.learning = {
		"version": 1,
		"primary_book_id": book_id,
		"learned": {book_id: {"level": 0, "branches": {}, "admitted": true}},
		"practice": {book_id: maxf(0.0, target_cents / 100.0 - 0.5)},
	}
	var seed_err := loadout.restore(snap)
	check(seed_err.is_empty(), "seed training retreat + battle storage fixture: " + seed_err)
	check(MapLoadoutStore.save(loadout, save_path).is_empty(), "save isolated 2-05 fixture")

	var manager := GameManager.new()
	manager.use_saved_loadout = true
	manager.loadout_save_path = save_path
	manager.enemy_id = QinglanDepartureQuest.data.battle.enemy_id
	manager.free_practice = true
	root.add_child(manager)
	await settle(4)
	check(manager.startup_error.is_empty(), "battle manager loads fixture: " + manager.startup_error)

	# --- A3: BattleInventoryItemCard guards non-equippable / key-restricted / locked board ---
	var bpanel := BattleStoragePanel.new()
	root.add_child(bpanel)
	bpanel.configure_battle(manager)
	manager.set_adjustment(true)
	await settle(4)
	# Battle storage opens on equipment. Exercise the full set of card guards.
	bpanel.catalog.reset_filters("all")
	var by_id := {}
	for c in bpanel.grid.get_children():
		if c is BattleInventoryItemCard:
			by_id[c.entry.id] = c
	check(by_id.has(HERB) and by_id[HERB].drag_data().is_empty(), "BattleInventoryItemCard blocks herb drag/equip")
	check(by_id.has(RECIPE) and by_id[RECIPE].drag_data().is_empty(), "BattleInventoryItemCard blocks pill_recipe drag/equip")
	check(by_id.has(FOOD) and by_id[FOOD].drag_data().is_empty(), "BattleInventoryItemCard blocks food drag/equip")
	check(by_id.has(FISHING_NET) and by_id[FISHING_NET].drag_data().is_empty(), "BattleInventoryItemCard blocks key-restricted fishing_net drag/equip")
	check(by_id.has(SWORD) and not by_id[SWORD].drag_data().is_empty(), "BattleInventoryItemCard allows equippable sword")
	check(by_id.has(BOARD_QL1) and by_id[BOARD_QL1].drag_data().get("kind") == "battle_board", "BattleInventoryItemCard allows board switch drag")
	manager.party[0].inventory.locked = true
	check(by_id[SWORD].drag_data().is_empty() and by_id[BOARD_QL1].drag_data().is_empty(), "BattleInventoryItemCard blocks drag when board is locked")
	manager.party[0].inventory.locked = false

	# --- A2: In-battle change_board syncs _durable_loadout.board & BattleStoragePanel active_board ---
	var ql1_storage_id: String = by_id[BOARD_QL1].entry.storage_id
	check(manager.change_board(ql1_storage_id), "in-battle change_board to qinglan_1 succeeds")
	check(manager._durable_loadout.board.id == "base.board.qinglan_1" and manager._durable_loadout.inventory == manager.party[0].inventory, "_durable_loadout board and inventory stay synced after battle change_board")
	bpanel._sync_records()
	await settle(2)
	var ql1_active := false
	var bag_active := false
	for c in bpanel.grid.get_children():
		if c is BattleInventoryItemCard:
			if c.entry.id == BOARD_QL1: ql1_active = c.entry.get("active_board", false)
			if c.entry.id == BOARD_BAG: bag_active = c.entry.get("active_board", false)
	check(ql1_active and not bag_active, "BattleStoragePanel reflects new active_board immediately after battle board switch")
	bpanel.queue_free()

	# --- Complete A1 test: trigger training retreat leveling the primary book, then run persist_consumption ---
	var flow = load("res://scripts/map/map_battle_return.gd").new()
	flow.manager = manager
	flow.training = true
	var event: Dictionary = QinglanDepartureQuest.data.battle
	var content := MapEventRegistry.new()
	check(content.configure([event], [event.point_id]).is_empty(), "registered training event")
	flow.events = MapEventState.new(content, {})
	flow.event_id = event.id
	flow.point_id = event.point_id
	flow.events.active_id = event.id
	flow.events.phase = "encounter"
	flow.save_path = save_path
	flow.player_status = MapPlayerStatus.new()
	var status_cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json"))
	check(flow.player_status.configure(manager.registry, status_cfg).is_empty(), "player_status configures for training retreat")
	flow.player_status.apply_growth(manager._durable_snapshot.growth)
	manager.start_battle()
	manager.enemies[0].hp = manager.enemies[0].maximum("hp") * 0.4
	manager.simulation._finish("retreat", 0)
	var original_xp: int = manager._durable_snapshot.growth.experience
	var retreat_err: String = flow._award_training_retreat()
	check(retreat_err.is_empty(), "training retreat awards cultivation & book practice cleanly: " + retreat_err)
	var credited: Dictionary = manager._durable_snapshot.learning.duplicate(true)
	check(credited.learned[book_id].level == 1 and is_equal_approx(credited.practice[book_id], 11.5), "12 practice credits finish the missing 0.5, carrying 11.5 to rank two")
	check(credited.learned[book_id].spell_ranks.is_empty() and manager._durable_snapshot.growth.experience == original_xp, "rank gain waits for manual spell purchase")
	check(unlock_spell_id not in manager._durable_snapshot.owned_units.values() and not manager.storage.entries().any(func(e): return e.item_id == unlock_spell_id), "no spell granted to saved or live storage")
	var settled := manager._durable_snapshot.duplicate(true)
	check(flow._award_training_retreat().is_empty() and manager._durable_snapshot == settled, "retry cannot award training twice")
	check(manager.persist_consumption(), "subsequent persist_consumption during return_to_map succeeds")
	check(manager._durable_snapshot.learning == credited, "inventory persistence preserves training progress")
	var fresh_reg := ContentRegistry.new()
	fresh_reg.load_base_content()
	var reloaded: MapLoadoutState = MapLoadoutStore.create_state(fresh_reg, fresh_reg.get_board("base.board.bag")).state
	check(MapLoadoutStore.load_into(reloaded, save_path).is_empty(), "saved file reloads cleanly after training retreat + persist_consumption")
	check(reloaded.knowledge.snapshot() == credited and unlock_spell_id not in reloaded.snapshot().owned_units.values(), "training progress survives disk reload without granting an unpurchased spell")

	flow.free()
	manager.queue_free()
	await settle(4)

	# Clean temp dir
	for suffix in ["", ".bak", ".tmp"]:
		var full := ProjectSettings.globalize_path(save_path + suffix)
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(full)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_dir))

	print("ITEM_TOOLTIP_SEAMS_205: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
