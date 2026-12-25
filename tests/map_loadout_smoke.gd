extends SceneTree

const SAVE := "res://artifacts/map-loadout-test.json"
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: " + message)

func _fresh() -> MapLoadoutState:
	var registry := ContentRegistry.new()
	registry.load_base_content()
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	_check(created.error.is_empty(), "canonical weapons register for both map and battle")
	_check(created.state.restore(created.state.snapshot()).is_empty(), "initialize current save defaults")
	_check(created.state.set_bag_capacity(maxi(created.state.storage_capacity_limit(), created.state.storage_used_slots())).is_empty(), "give layout fixtures room to return initial inventory")
	return created.state

func _clear_test_save() -> void:
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))

func _model_checks() -> void:
	var state := _fresh()
	var initial := state.snapshot()
	var initial_cards := state.storage.entries().size()
	var first: Dictionary = state.storage.get_entry("owned.base.map_item.qingshi_short_sword.0")
	var drag := state.drag_data("storage", first.instance_id)
	_check(not state.can_place(drag, Vector2i(0, 2)) and not state.can_place(drag, Vector2i(3, 0)), "vertical footprint rejects bottom and right overflow")
	_check(state.place(drag, Vector2i.ZERO), "storage unit transferred to board")
	_check(not state.valid_drag(drag) and not state.place(drag, Vector2i(1, 0)), "stale drag cannot duplicate item")
	var second: Dictionary = state.storage.get_entry("owned.base.map_item.hunting_bow.0")
	_check(state.placement_kind(state.drag_data("storage", second.instance_id), Vector2i.ZERO) == "swap" and state.place(state.drag_data("storage", second.instance_id), Vector2i.ZERO), "one overlapping item permits exchange")
	_check(not state.storage.get_entry(first.instance_id).is_empty() and state.inventory.get_instances().size() == 1 and state.storage.entries().size() == initial_cards - 1 and state.snapshot().owned_units == initial.owned_units, "exchange returns displaced item without changing ownership")
	_check(state.place(state.drag_data("storage", first.instance_id), Vector2i.ZERO), "exchange can be reversed")
	var before := state.snapshot()
	var malformed := before.duplicate(true)
	malformed.placements.append(malformed.placements[0].duplicate(true))
	_check(not state.restore(malformed).is_empty() and state.snapshot() == before, "duplicate persisted unit rejected without modifying live state")
	malformed = before.duplicate(true)
	malformed.placements[0].cell = [0, 2]
	_check(not state.restore(malformed).is_empty() and state.snapshot() == before, "out-of-bounds persisted unit rejected atomically")
	malformed = before.duplicate(true)
	malformed.placements[0].item_id = "unknown.item.id"
	_check(not state.restore(malformed).is_empty(), "unknown item rejected")
	_check(MapLoadoutStore.save(state, SAVE).is_empty(), "snapshot saves")
	var restored := _fresh()
	_check(MapLoadoutStore.load_into(restored, SAVE).is_empty() and _same_save(restored.snapshot(), before) and restored.storage.entries().size() == initial_cards - 1, "fresh model restores same owned item positions and remaining storage")
	_check(state.take_back(state.drag_data("board", first.instance_id)) and state.storage.entries().size() == initial_cards and state.snapshot().owned_units == initial.owned_units, "return conserves ownership")
	_check(MapLoadoutStore.save(state, SAVE).is_empty(), "empty layout replaces previous equipped save")
	_check(MapLoadoutStore.load_into(restored, SAVE).is_empty() and _same_save(restored.snapshot(), initial), "empty layout remains empty after restart")
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string("{incomplete")
	file.close()
	_check(not MapLoadoutStore.load_into(restored, SAVE).is_empty() and _same_save(restored.snapshot(), initial), "corrupt save is reported without mutating configuration")
	_clear_test_save()
	_swap_checks()
	_confirmed_swap_examples()

func _same_save(left: Dictionary, right: Dictionary) -> bool:
	return JSON.parse_string(JSON.stringify(left)) == JSON.parse_string(JSON.stringify(right))

func _same_after_playtime(actual: Dictionary, previous: Dictionary) -> bool:
	var expected := previous.duplicate(true)
	if actual.achievements.counters.playtime_ms < previous.achievements.counters.playtime_ms: return false
	expected.achievements.counters.playtime_ms = actual.achievements.counters.playtime_ms
	return _same_save(actual, expected)

func _confirmed_swap_examples() -> void:
	const SWORD := "owned.base.map_item.qingshi_short_sword.0"
	const CLOTH := "owned.base.map_item.coarse_cloth_armor.0"
	const HEAVY := "owned.base.map_item.old_iron_helmet.0"
	const JADE := "reward.base.map_reward.swap_test_jade.0"
	var same_size := _fresh()
	_check(same_size.place(same_size.drag_data("storage", SWORD), Vector2i.ZERO), "example: sword occupies two vertical cells")
	_check(same_size.placement_kind(same_size.drag_data("storage", CLOTH), Vector2i.ZERO) == "swap" and same_size.place(same_size.drag_data("storage", CLOTH), Vector2i.ZERO), "example: cloth armor replaces the sword's exact two cells")
	_check(same_size.inventory.occupied_cells() == 2 and not same_size.storage.get_entry(SWORD).is_empty(), "example: whole sword returns to storage")
	for blocker_cell in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 0)]:
		var state := _fresh()
		_check(state.add_reward({"id":"base.map_reward.swap_test_jade", "item_id":"base.map_item.warm_jade", "quantity":1}).is_empty(), "grant quest jade for overlap test")
		# Stand in for a future 2x2 heavy armor without adding a production item.
		state.registry.get_item("base.map_item.old_iron_helmet").grid_size = Vector2i(2, 2)
		_check(state.place(state.drag_data("storage", CLOTH), Vector2i.ZERO) and state.place(state.drag_data("storage", JADE), blocker_cell), "example: cloth plus a one-cell neighbor at %s" % blocker_cell)
		var data := state.drag_data("storage", HEAVY)
		var before := state.snapshot()
		var storage_before := state.storage.entries().duplicate(true)
		var revision_before := state.revision
		if blocker_cell.x == 1:
			_check(state.placement_kind(data, Vector2i.ZERO) == "invalid" and not state.place(data, Vector2i.ZERO), "one occupied extra cell prevents the 2x2 swap: %s" % blocker_cell)
			_check(state.snapshot() == before and state.storage.entries() == storage_before and state.revision == revision_before, "rejected swap keeps both inventories and drag revision unchanged")
			_check(state.take_back(state.drag_data("board", JADE)), "clear the extra column")
			data = state.drag_data("storage", HEAVY)
		_check(state.placement_kind(data, Vector2i.ZERO) == "swap" and state.place(data, Vector2i.ZERO), "2x2 replaces cloth when its extra column is empty")
		_check(state.inventory.get_instance(HEAVY).cell == Vector2i.ZERO and not state.storage.get_entry(CLOTH).is_empty() and state.storage.get_entry(HEAVY).is_empty(), "larger armor enters at target and displaced cloth returns whole")
		if blocker_cell.x == 2:
			_check(state.inventory.get_instance(JADE).cell == blocker_cell, "adjacent item outside incoming footprint is untouched")

func _swap_checks() -> void:
	for victim_size in [Vector2i(1, 2), Vector2i(2, 1)]:
		var state := _fresh()
		var units := []
		for suffix in ["qingshi_short_sword", "hunting_bow", "short_iron_hammer"]:
			units.append(state.storage.get_entry("owned.base.map_item." + suffix + ".0"))
		state.registry.get_item(units[0].item_id).grid_size = Vector2i(2, 2)
		state.registry.get_item(units[1].item_id).grid_size = victim_size
		state.registry.get_item(units[2].item_id).grid_size = victim_size
		state.place(state.drag_data("storage", units[1].instance_id), Vector2i.ZERO)
		var data := state.drag_data("storage", units[0].instance_id)
		_check(state.placement_kind(data, Vector2i.ZERO) == "swap", "2x2 over multiple cells of ONE item is exchangeable: %s" % victim_size)
		state.place(state.drag_data("storage", units[2].instance_id), Vector2i(1, 0) if victim_size.x == 1 else Vector2i(0, 1))
		data = state.drag_data("storage", units[0].instance_id)
		var before := state.snapshot()
		var storage_before := state.storage.entries()
		var revision_before := state.revision
		_check(state.placement_kind(data, Vector2i.ZERO) == "invalid" and not state.place(data, Vector2i.ZERO) and state.snapshot() == before and state.storage.entries() == storage_before and state.revision == revision_before, "2x2 across TWO items rejects without mutation: %s" % victim_size)
		_check(not state.can_place(data, Vector2i(2, 1)), "exchange cannot bypass board bounds")
		state.take_back(state.drag_data("board", units[2].instance_id))
		data = state.drag_data("storage", units[0].instance_id)
		_check(state.place(data, Vector2i.ZERO) and state.inventory.occupied_cells() == 4 and state.inventory.get_instance(units[1].instance_id).is_empty() and not state.storage.get_entry(units[1].instance_id).is_empty(), "2x2 exchange consumes one incoming unit and returns whole displaced item")
		_check(not state.valid_drag(data) and not state.place(data, Vector2i.ZERO), "exchange invalidates old drag token")
		var reverse := state.drag_data("storage", units[1].instance_id)
		_check(state.place(reverse, Vector2i.ZERO) and state.inventory.occupied_cells() == 2, "smaller item exchanges with one larger item and clears its leftover cells")
		var board_drag := state.drag_data("board", units[1].instance_id)
		state.inventory.locked = true
		_check(not state.can_place(board_drag, Vector2i.ZERO) and not state.can_place(state.drag_data("storage", units[0].instance_id), Vector2i.ZERO), "locked inventory rejects both moves and swaps")

func _map() -> Control:
	var screen: Control = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	screen.inventory_save_path = SAVE
	root.add_child(screen)
	screen.set_process(false)
	return screen

func _check_drop_rules(panel: MapInventoryScreen) -> void:
	var model := panel.loadout
	var original := model.snapshot()
	var fixture := original.duplicate(true)
	const HELM := "base.map_item.old_iron_helmet"
	const SWORD := "base.map_item.qingshi_short_sword"
	const PILL := "base.map_item.hemostatic_pill"
	fixture.owned_units = {"helmet.a": HELM, "helmet.b": HELM, "sword": SWORD, "pill.a": PILL, "pill.b": PILL, "pill.c": PILL}
	fixture.placements = []
	fixture.unit_enhancements = {}
	fixture.bag_capacity = 1
	_check(model.restore(fixture).is_empty(), "load isolated real equipment and overfull bag")
	var view := panel.loadout_board
	var empty := view.layout.footprint_rect(Vector2i(2, 2), Vector2i.ONE, view.size).get_center()
	var occupied := view.layout.footprint_rect(Vector2i(1, 0), Vector2i.ONE, view.size).get_center()
	var signals: Array[String] = []
	var listener := func(kind: String): signals.append(kind)
	model.interaction.connect(listener)
	_check(model.place(model.drag_data("storage", "helmet.a"), Vector2i.ZERO) and model.place(model.drag_data("storage", "sword"), Vector2i(1, 0)), "wear helmet and sword")
	# The remaining helmet is still represented by the original bag card.
	var spare := model.drag_data("storage", "helmet.a")
	_check(model.drag_entry(spare).instance_id == "helmet.b", "stable card selects the remaining physical helmet")
	var before := model.snapshot()
	_check(not view._can_drop_data(empty, spare) and not view._hover_valid, "second helmet rejected on empty cell")
	_check(not view._can_drop_data(occupied, spare) and not view._hover_swap, "second helmet cannot displace a sword with first helmet on board")
	signals.clear()
	_check(not model.equip_random(spare.id) and signals == ["invalid"], "right-click equip gives one rejection")
	_check(not model.place(spare, Vector2i(2, 2)) and signals == ["invalid", "invalid"] and model.snapshot() == before, "forced conflicting drop preserves every unit")
	var same_slot := view.layout.footprint_rect(Vector2i.ZERO, Vector2i.ONE, view.size).get_center()
	_check(view._can_drop_data(same_slot, spare) and view._hover_swap, "exchanging the equipped helmet remains legal")
	view._drop_data(same_slot, spare)
	_check(model.inventory.get_instance("helmet.b").cell == Vector2i.ZERO and model.storage.peek_one("helmet.a").instance_id == "helmet.a", "helmet exchange preserves both real IDs")
	var board_drag := model.drag_data("board", "sword")
	var bag_point := panel.get_global_transform().affine_inverse() * panel.storage_panel.get_global_rect().get_center()
	var child_can: Callable = panel.grid.get_meta("cursor_drop_allowed")
	_check(panel._can_drop_data(bag_point, board_drag) and child_can.call(Vector2.ZERO, board_drag), "overfull bag accepts both the panel and child drop targets")
	before = model.snapshot()
	var pill := model.drag_data("storage", "pill.a")
	_check(view._can_drop_data(occupied, pill) and model.can_take_back(board_drag) and model.snapshot() == before, "partial stack swap and direct return are previewable while overfull")
	var same_place := model.revision
	_check(model.place(board_drag, Vector2i(1, 0)) and model.revision == same_place and model.valid_drag(board_drag), "same-cell drop leaves the save revision and other drag tokens intact")
	var last := model.drag_data("storage", "pill.a", 3)
	_check(view._can_drop_data(occupied, last) and view._hover_swap, "returning the sword can use the outgoing last kind even when over capacity")
	view._drop_data(occupied, last)
	_check(model.storage.peek_one("sword").instance_id == "sword" and model.inventory.get_instance("pill.a").units.size() == 3, "complete stack swap transfers exactly the selected units")
	_check(model.restore(fixture).is_empty(), "reset for merge and locked bag")
	_check(model.place(model.drag_data("storage", "pill.a"), Vector2i.ZERO), "start one pill stack")
	pill = model.drag_data("storage", "pill.a")
	_check(view._can_drop_data(empty, pill) and view._hover_cell == Vector2i.ZERO, "hover over a distant cell highlights the actual pile")
	view._drop_data(empty, pill)
	_check(model.inventory.get_instance("pill.a").units.size() == 2 and model.inventory.item_at(Vector2i(2,2)).is_empty(), "drop merges where preview indicated")
	board_drag = model.drag_data("board", "pill.a")
	_check(panel._can_drop_data(bag_point, board_drag) and child_can.call(Vector2.ZERO, board_drag), "existing bag kind accepts a return while over capacity")
	model.inventory.locked = true
	_check(not panel._can_drop_data(bag_point, board_drag) and not child_can.call(Vector2.ZERO, board_drag) and not model.take_back(board_drag), "locked inventory rejects both targets and command")
	model.inventory.locked = false
	_check(model.take_back(board_drag) and model.snapshot().owned_units == fixture.owned_units, "return restores all physical IDs")
	fixture.unit_enhancements = {"helmet.b": 1}
	fixture.bag_capacity = 2
	_check(model.restore(fixture).is_empty() and model.place(model.drag_data("storage", "sword"), Vector2i(1,0)), "exactly full bag with two grades of helmet")
	var graded := model.drag_data("storage", "helmet.b")
	_check(model.storage_used_slots() == model.storage_capacity_limit() and view._can_drop_data(occupied, graded), "full bag permits swap even though a base helmet remains in the bag")
	for i in 9: fixture.owned_units["extra.pill.%d" % i] = PILL
	_check(model.restore(fixture).is_empty(), "load twelve pills for quantity picker")
	var previous_collection: String = panel.catalog.collection
	panel.catalog.set_filter("collection", "consumable")
	var pill_card: MapInventoryItemCard
	for c: MapInventoryItemCard in panel.grid.get_children():
		if c.entry.id == PILL: pill_card = c
	_check(pill_card != null and pill_card.quantity_picker.max_value == 10, "actual bag card caps twelve pills at ten")
	if pill_card != null:
		var old_drag := pill_card._storage_drag_data()
		_check(model.equip_random("helmet.a"), "change loadout before the deferred drag starts")
		pill_card._begin_drag(old_drag)
		_check(not root.gui_is_dragging(), "card revalidates stale drag before starting")
	panel.catalog.set_filter("collection", previous_collection)
	model.interaction.disconnect(listener)
	_check(model.restore(original).is_empty(), "restore initial map after isolated checks")

func _check_close_retry(screen: Control) -> void:
	var state: MapLoadoutState = screen.loadout
	var sword := "owned.base.map_item.qingshi_short_sword.0"
	var original_cell: Vector2i = state.inventory.get_instance(sword).cell
	_check(screen._save_loadout().is_empty(), "establish a good on-disk snapshot")
	var bytes_before := FileAccess.get_file_as_bytes(SAVE)
	var saved_revision: int = screen._saved_loadout_revision
	_check(state.place(state.drag_data("board", sword), original_cell + Vector2i.DOWN), "move an actual unit before close")
	var tmp := ProjectSettings.globalize_path(SAVE + ".tmp")
	_check(DirAccess.make_dir_absolute(tmp) == OK, "block the same working file's temporary write")
	screen.set_inventory_open(false)
	var notice := screen.find_children("*", "AcceptDialog", false, false)
	_check(screen.inventory_screen.visible and notice.size() == 1, "failed save keeps bag open and shows one error")
	_check(FileAccess.get_file_as_bytes(SAVE) == bytes_before and screen._saved_loadout_revision == saved_revision, "failed save preserves file and last saved revision")
	if notice.size() == 1:
		notice[0].notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		await _settle()
		_check(screen.find_children("*", "AcceptDialog", false, false).is_empty(), "canceling the save error frees its dialog")
	_check(DirAccess.remove_absolute(tmp) == OK, "unblock the same working file")
	screen.set_inventory_open(false)
	var written: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	_check(not screen.inventory_screen.visible and _same_save({"rows": written.placements}, {"rows": state.formation_snapshot().placements}) and screen._saved_loadout_revision == state.revision, "retry commits the original unit and closes the bag")
	screen.set_inventory_open(true)
	await _settle()
	_check(state.place(state.drag_data("board", sword), original_cell), "restore the starting layout")

func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_clear_test_save()
	_model_checks()
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var screen := _map()
	await _settle()
	screen.set_inventory_open(true)
	await _settle()
	var panel: MapInventoryScreen = screen.inventory_screen
	screen.loadout.set_bag_capacity(maxi(screen.loadout.storage_used_slots(), screen.loadout.storage_capacity_limit()))
	_check_drop_rules(panel)
	await _settle()
	var board := panel.loadout_board
	var initial_cards := panel.grid.get_child_count()
	var six_card_size: Vector2 = panel.grid.get_child(0).size
	var sword_card: MapInventoryItemCard
	for card in panel.grid.get_children():
		if card.entry.name == "青石短剑":
			sword_card = card
	await _reveal_card(sword_card)
	var start := sword_card.get_global_rect().get_center()
	var finish := _board_center(board, Vector2i.ZERO)
	await _start_drag(start)
	_check(root.gui_is_dragging(), "left drag past the selection threshold starts native drag")
	_motion(finish, true)
	await _settle()
	var preview := root.find_child("MapItemDragPreview", true, false)
	_check(preview != null, "full item preview exists")
	if preview != null:
		var art: TextureRect = preview.get_child(0)
		_check(art.get_global_rect().get_center().distance_to(finish) < 2 and art.texture is AtlasTexture and art.has_node("ItemGlow"), "whole icon and halo centered on pointer (expected %s, actual %s, mouse %s, window %s)" % [finish, art.get_global_rect().get_center(), root.get_mouse_position(), root.size])
	_check(board._hover_valid and board._hover_dimensions == Vector2i(1, 2), "nearest two vertical cells preview legal placement")
	await _capture("map_loadout_drag_valid")
	_mouse(finish, MOUSE_BUTTON_LEFT, false)
	await _settle()
	_check(screen.loadout.inventory.get_instances().size() == 1 and panel.grid.get_child_count() == initial_cards - 1 and panel.board_capacity.text == "2/9", "actual drag equips one two-cell item and updates occupied capacity")
	_check(panel.grid.get_child(0).size.is_equal_approx(six_card_size), "remaining cards retain the six-column card size")
	if screen.loadout.inventory.get_instances().is_empty():
		quit(1)
		return
	var sword: Dictionary = screen.loadout.inventory.get_instances()[0]
	await _drag(finish, _board_center(board, Vector2i(1, 1)))
	_check(screen.loadout.inventory.get_instance(sword.instance_id).cell == Vector2i(1, 1) and panel.board_capacity.text == "2/9", "board move keeps occupied capacity")
	var blocked_card: MapInventoryItemCard
	for candidate: MapInventoryItemCard in panel.grid.get_children():
		if candidate.entry.id == "base.map_item.coarse_cloth_armor": blocked_card = candidate
	var blocked_size: Vector2i = screen.loadout.registry.get_item(blocked_card.entry.id).grid_size
	var swap_target: Vector2 = board.get_global_transform() * board.layout.footprint_rect(Vector2i(1, 1), blocked_size, board.size).get_center()
	await _reveal_card(blocked_card)
	await _start_drag(blocked_card.get_global_rect().get_center())
	_motion(swap_target, true)
	await _settle()
	_check(board._hover_valid and board._hover_swap, "single overlapping item previews a light-blue exchange target")
	await _capture("map_loadout_drag_swap")
	_mouse(swap_target, MOUSE_BUTTON_LEFT, false)
	await _settle()
	_check(panel.grid.get_child_count() == initial_cards - 1 and screen.loadout.inventory.get_instance(sword.instance_id).is_empty() and not screen.loadout.storage.get_entry(sword.instance_id).is_empty(), "drop exchanges with the one occupied item and returns sword to storage")
	var swapped: Dictionary = screen.loadout.inventory.get_instances()[0]
	var swapped_size: Vector2i = screen.loadout.registry.get_item(swapped.item_id).grid_size
	var swapped_center: Vector2 = board.get_global_transform() * board.layout.footprint_rect(swapped.cell, swapped_size, board.size).get_center()
	await _drag(swapped_center, panel.storage_panel.get_global_rect().get_center() + Vector2(0, 250))
	_check(screen.loadout.inventory.get_instances().is_empty() and panel.grid.get_child_count() == initial_cards and panel.board_capacity.text == "0/9", "dragging to storage returns weapon and clears occupied capacity")
	var random_card: MapInventoryItemCard
	for card: MapInventoryItemCard in panel.grid.get_children():
		if card.entry.name == "猎弓":
			random_card = card
			break
	await _reveal_card(random_card)
	_mouse(random_card.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT, true)
	_mouse(random_card.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT, false)
	await _settle()
	_check(screen.loadout.inventory.get_instances().size() == 1, "storage right click equips in a legal random cell")
	var random_entry: Dictionary = screen.loadout.inventory.get_instances()[0]
	var equipped_bow: MapItemArtwork = board._items[random_entry.instance_id]
	_check(equipped_bow.has_node("ItemOutline") and equipped_bow.get_node("ItemOutline").z_index == 0, "equipped hunting bow keeps its outline above the board background")
	await _capture("map_loadout_bow_outline")
	var random_center := _board_center(board, random_entry.cell)
	_mouse(random_center, MOUSE_BUTTON_RIGHT, true)
	_mouse(random_center, MOUSE_BUTTON_RIGHT, false)
	await _settle()
	_check(screen.loadout.inventory.get_instances().is_empty(), "board right click returns item")
	# Closing while holding an uncommitted drag must cancel it before saving.
	var cancel_card: MapInventoryItemCard
	for card: MapInventoryItemCard in panel.grid.get_children():
		if card.entry.id == sword.item_id: cancel_card = card
	await _reveal_card(cancel_card)
	await _start_drag(cancel_card.get_global_rect().get_center())
	_check(root.gui_is_dragging(), "close fixture has a live native drag")
	screen.set_inventory_open(false)
	_mouse(Vector2(800, 800), MOUSE_BUTTON_LEFT, false)
	await _settle()
	_check(not root.gui_is_dragging() and screen.loadout.inventory.get_instances().is_empty(), "closing cancels drag without equipping or losing ownership")
	screen.set_inventory_open(true)
	await _settle()
	await _reveal_card(cancel_card)
	await _start_drag(cancel_card.get_global_rect().get_center())
	_check(root.gui_is_dragging(), "focus-loss fixture has a live native drag")
	screen.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_mouse(Vector2(800, 800), MOUSE_BUTTON_LEFT, false)
	await _settle()
	_check(not root.gui_is_dragging() and screen.loadout.inventory.get_instances().is_empty(), "focus loss cancels drag without changing ownership")
	board.scale = Vector2.ONE * 0.75
	var scaled_data: Dictionary = screen.loadout.drag_data("storage", sword.instance_id)
	var scaled_preview := board.make_preview(scaled_data)
	var preview_item: ItemData = screen.loadout.registry.get_item(screen.loadout.drag_entry(scaled_data).item_id)
	var expected_size := board.layout.footprint_rect(Vector2i.ZERO, preview_item.grid_size, board.size).grow(-9).size * 0.9 * board.get_global_transform().get_scale().abs()
	_check((scaled_preview.get_child(0).size * scaled_preview.scale).is_equal_approx(expected_size), "preview inset and footprint scale together with board")
	scaled_preview.free()
	board.scale = Vector2.ONE
	for card in panel.grid.get_children():
		if card.entry.name == "青石短剑":
			sword_card = card
	await _reveal_card(sword_card)
	await _drag(sword_card.get_global_rect().get_center(), _board_center(board, Vector2i(2, 0)))
	for card in panel.grid.get_children():
		if card.entry.name == "粗布甲":
			await _reveal_card(card)
			await _drag(card.get_global_rect().get_center(), _board_center(board, Vector2i.ZERO))
			break
	_check(screen.loadout.inventory.get_instances().size() == 2 and panel.board_capacity.text == "4/9", "armor and weapon capacity counts cells rather than item count")
	await _capture("map_loadout_equipped")
	await _check_close_retry(screen)
	var saved: Dictionary = screen.loadout.snapshot()
	screen.set_inventory_open(false)
	_check(FileAccess.file_exists(SAVE), "closing interface writes local snapshot")
	var written: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	var saved_time := maxi(int(written.save_info.playtime_ms), int(written.achievements.counters.playtime_ms))
	_check(saved_time >= int(saved.achievements.counters.playtime_ms), "saved playtime includes time spent organizing")
	saved.achievements.counters.playtime_ms = saved_time
	screen.queue_free()
	await _settle()
	screen = _map()
	await _settle()
	_check(screen.startup_error.is_empty() and _same_after_playtime(screen.loadout.snapshot(), saved), "new map scene loads last closed layout")
	# Standalone F6 battle has no map underneath; hide the retained save fixture.
	screen.hide()
	var map_file_before_battle := FileAccess.get_file_as_bytes(SAVE)
	var battle: Node = load("res://scenes/main/main.tscn").instantiate()
	battle.get_node("GameManager").loadout_save_path = SAVE
	battle.get_node("GameManager").battle_seed_override = 17
	root.add_child(battle)
	await _settle()
	var game: GameManager = battle.get_node("GameManager")
	game.set_process(false)
	_check(game.startup_error.is_empty() and game.party[0].inventory.get_instances().size() == 2 and game.party[0].inventory.get_instance(sword.instance_id).cell == Vector2i(2, 0), "real battle entry reads exact saved positions without legacy equipment")
	_check(game.storage.quantities_by_item() == screen.loadout.storage.quantities_by_item(), "battle storage contains exactly the remaining map inventory")
	var events: Array = []
	game.presentation_events.connect(func(batch: Array[Dictionary]): events.append_array(batch))
	game.start_battle()
	game._process(5.5)
	var sword_damage := events.filter(func(e): return e.kind == "damage" and e.get("instance_id") == sword.instance_id)
	_check(sword_damage.size() == 1 and sword_damage[0].at_usec == 5_500_000 and sword_damage[0].value > 0 and sword_damage[0].stamina_cost == game.registry.get_item(sword.item_id).stamina_cost, "actual equipped short sword pays and damages the enemy on its first rotation")
	var first_claw := events.filter(func(e): return e.kind == "damage" and e.get("item_id") == "base.organ.shanlang_claw" and e.at_usec == 2_500_000)
	_check(first_claw.size() == 1 and first_claw[0].armor_absorbed > 0 and first_claw[0].value > 0, "wolf claw consumes actual starting armor and deals the remaining damage to HP")
	var cloth := events.filter(func(e): return e.kind == "restore" and e.get("instance_id") == "owned.base.map_item.coarse_cloth_armor.0" and e.at_usec == 4_000_000)
	_check(cloth.size() == 1 and cloth[0].value == 2 and game.party[0].maximum("armor") > 0, "saved cloth restores its two armor at four seconds")
	await _settle()
	await _capture("armor_battle_runtime")
	_check(FileAccess.get_file_as_bytes(SAVE) == map_file_before_battle, "rotations leave the persisted map file byte-for-byte intact")
	_check(MapLoadoutStore.load_into(screen.loadout, SAVE).is_empty() and _same_after_playtime(screen.loadout.snapshot(), saved), "battle does not write temporary changes into map preset")
	battle.queue_free()
	screen.queue_free()
	await _settle()
	# Let the audio mixer release stopped music/hit voices before quitting.
	await create_timer(0.2).timeout
	if preload("res://scripts/entry/save_metadata.gd").active_path == SAVE:
		preload("res://scripts/entry/save_metadata.gd").stop()
	_clear_test_save()
	print("MAP LOADOUT RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _board_center(board: MapLoadoutBoard, cell: Vector2i) -> Vector2:
	return board.get_global_transform() * board.layout.footprint_rect(cell, Vector2i(1, 2), board.size).get_center()

func _reveal_card(card: Control) -> void:
	(card.get_parent().get_parent() as ScrollContainer).ensure_control_visible(card)
	await _settle()

func _drag(from: Vector2, to: Vector2) -> void:
	await _start_drag(from)
	_motion(to, true)
	await _settle()
	_mouse(to, MOUSE_BUTTON_LEFT, false)
	await _settle()

func _start_drag(point: Vector2) -> void:
	_motion(point)
	await _settle()
	_mouse(point, MOUSE_BUTTON_LEFT, true)
	await _settle()
	_motion(point + Vector2(15, 0), true)
	await _settle()

func _mouse(point: Vector2, button: MouseButton, pressed: bool) -> void:
	if DisplayServer.get_name() != "headless":
		root.warp_mouse(point)
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	Input.parse_input_event(event)

func _motion(point: Vector2, held: bool = false) -> void:
	if DisplayServer.get_name() != "headless":
		root.warp_mouse(point)
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.relative = Vector2(20, 0)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	Input.parse_input_event(event)

func _settle() -> void:
	for i in 6:
		await process_frame

func _capture(file_name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/" + file_name + ".png")
