extends SceneTree

const TALISMAN := "base.map_item.talisman_chiyanfu"
const PILL := "base.map_item.hemostatic_pill"
const SWORD := "base.map_item.qingshi_short_sword"
const RECIPE := "base.pill_recipe.hemostatic_pill"
const HERB := "base.material.zhixuecao"
const FOOD := "base.food.qingcha"
const SPELL := "base.spell.fire_01"
const BOARD_ITEM := "base.map_item.qinglan_board_5"
const WAREHOUSE_ID := "base.warehouse.qingshizhen.home"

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

func _find_card(grid: Control, item_id: String, enh: int = -1) -> MapInventoryItemCard:
	for child in grid.get_children():
		if child is MapInventoryItemCard and child.entry.id == item_id:
			if enh < 0 or int(child.entry.get("enhancement_level", 0)) == enh:
				return child
	return null

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)

	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "content registry loads")
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json"))

	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "loadout initializes: " + created.error)
	var state: MapLoadoutState = created.state
	var base_sword: Dictionary = state.records[SWORD]

	# --- A6: Catalog quality grade order & deterministic tie-breaking ---
	var catalog := MapInventoryCatalog.new()
	catalog.configure(config)
	var grade_rows: Array = []
	var input_grades := ["良品", "仙品", "下品", "上品", "凡品", "玄品", "灵品"]
	for i in input_grades.size():
		var row := base_sword.duplicate(true)
		row.id = "test.grade.%d" % i
		row.storage_id = "test.grade.%d" % i
		row.quality = input_grades[i]
		row.acquired_at = 10
		grade_rows.append(row)
	check(catalog.replace_entries(grade_rows).is_empty(), "grade rows validate")
	check(catalog.qualities() == ["下品", "凡品", "良品", "上品", "灵品", "玄品", "仙品"], "qualities sorted by grade level instead of Unicode")

	var tie_a := base_sword.duplicate(true)
	tie_a.storage_id = "unit.b"
	tie_a.enhancement_level = 0
	tie_a.acquired_at = 50
	var tie_b := base_sword.duplicate(true)
	tie_b.storage_id = "unit.a"
	tie_b.enhancement_level = 1
	tie_b.acquired_at = 50
	var tie_c := base_sword.duplicate(true)
	tie_c.storage_id = "unit.a0"
	tie_c.enhancement_level = 0
	tie_c.acquired_at = 50
	check(catalog.replace_entries([tie_a, tie_b, tie_c]).is_empty(), "forward tie rows validate")
	var forward_keys := catalog.visible_entries().map(func(r): return r.storage_id)
	check(catalog.replace_entries([tie_c, tie_a, tie_b]).is_empty(), "reversed tie rows validate")
	var reverse_keys := catalog.visible_entries().map(func(r): return r.storage_id)
	check(forward_keys == ["unit.a", "unit.a0", "unit.b"] and reverse_keys == forward_keys, "same-id/same-time entries sort deterministically by enhancement then storage_id")

	# --- A2/A3/A4/A5/B1: MapInventoryScreen + MapInventoryItemCard + Formations ---
	var snap := state.snapshot()
	snap.growth = state._growth_for_rank("base.cultivation.qi_refining")
	snap.owned_units = {
		"u.sword.0": SWORD,
		"u.tal.0a": TALISMAN,
		"u.tal.0b": TALISMAN,
		"u.tal.0c": TALISMAN,
		"u.tal.1a": TALISMAN,
		"u.tal.1b": TALISMAN,
		"u.tal.1c": TALISMAN,
		"u.pill.0a": PILL,
		"u.pill.0b": PILL,
		"u.recipe.0": RECIPE,
		"u.herb.0": HERB,
		"u.food.0": FOOD,
		"u.board.0": BOARD_ITEM,
	}
	snap.unit_enhancements = {"u.tal.1a": 1, "u.tal.1b": 1, "u.tal.1c": 1}
	snap.placements = []
	snap.bag_capacity = 30
	var restore_err := state.restore(snap)
	check(restore_err.is_empty(), "custom 2-04 loadout fixture restores: " + restore_err)

	var ui_catalog := MapInventoryCatalog.new()
	ui_catalog.configure(config)
	ui_catalog.replace_entries(state.storage_records())
	var ui := MapInventoryScreen.new()
	ui.configure(ui_catalog, config, state.board, state)
	root.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.show()
	ui_catalog.set_filter("collection","all")
	await settle(6)

	# A2: pill_recipe / herb / food / board have no footprint marker; weapon / talisman / pill do
	var recipe_card := _find_card(ui.grid, RECIPE)
	var herb_card := _find_card(ui.grid, HERB)
	var food_card := _find_card(ui.grid, FOOD)
	var sword_card := _find_card(ui.grid, SWORD)
	var tal0_card := _find_card(ui.grid, TALISMAN, 0)
	var tal1_card := _find_card(ui.grid, TALISMAN, 1)
	var pill_card := _find_card(ui.grid, PILL)
	var board_card := _find_card(ui.grid, BOARD_ITEM)
	check(recipe_card != null and recipe_card.footprint_marker == null, "pill_recipe card has no board footprint marker")
	check(herb_card != null and herb_card.footprint_marker == null, "herb card has no board footprint marker")
	check(food_card != null and food_card.footprint_marker == null, "food card has no board footprint marker")
	check(board_card != null and board_card.footprint_marker == null, "board card has no board footprint marker")
	check(sword_card != null and sword_card.footprint_marker != null, "weapon card retains board footprint marker")
	check(tal0_card != null and tal0_card.footprint_marker != null, "talisman card retains board footprint marker")
	check(pill_card != null and pill_card.footprint_marker != null, "pill card retains board footprint marker")

	# B1 + A4: talisman DeployQuantity present for +0 and +1; +1 offsets clear of EnhancementBadge
	check(tal0_card.quantity_picker != null and tal0_card.quantity_picker.visible and int(tal0_card.quantity_picker.max_value) == 3, "+0 talisman card exposes DeployQuantity capped at count")
	check(tal1_card != null and tal1_card.quantity_picker != null and tal1_card.quantity_picker.visible and int(tal1_card.quantity_picker.max_value) == 3, "+1 talisman card exposes DeployQuantity")
	check(tal1_card.enhancement_badge != null and tal1_card.quantity_picker.position.x >= 40.0, "+1 talisman DeployQuantity shifts clear of EnhancementBadge")

	# A3: non-equippable cards cannot start board drag in bag mode; equippables & boards can
	check(herb_card._storage_drag_data().is_empty(), "herb card blocks board drag in bag mode")
	check(recipe_card._storage_drag_data().is_empty(), "pill_recipe card blocks board drag in bag mode")
	check(food_card._storage_drag_data().is_empty(), "food card blocks board drag in bag mode")
	check(not sword_card._storage_drag_data().is_empty(), "weapon card allows board drag in bag mode")
	check(not tal0_card._storage_drag_data().is_empty(), "talisman card allows board drag in bag mode")
	check(not board_card._storage_drag_data().is_empty(), "board card allows board-change drag in bag mode")

	# A3: locked board blocks bag-side drags too
	state.inventory.locked = true
	check(sword_card._storage_drag_data().is_empty(), "locked board blocks weapon drag from bag")
	check(tal0_card._storage_drag_data().is_empty(), "locked board blocks talisman drag from bag")
	check(board_card._storage_drag_data().is_empty(), "locked board blocks board-change drag from bag")
	state.inventory.locked = false

	# A3: null target_board card safely ignores clicks without crashing
	var orphan_card := MapInventoryItemCard.new()
	orphan_card.configure(state.storage_records()[0], "武器", true)
	orphan_card.bind_loadout(state, null)
	root.add_child(orphan_card)
	orphan_card._begin_drag(state.drag_data("storage", sword_card.entry.storage_id))
	check(not root.gui_is_dragging(), "card with null target_board does not start drag or crash")
	orphan_card.queue_free()

	# Optional 1080p visual check screenshot when explicitly requested
	var shot_dir := OS.get_environment("RENDER_204_SHOT")
	if not shot_dir.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(shot_dir)
		await settle(6)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shot_dir.path_join("bag-cards-1080p.png"))

	# A4 + A3 warehouse mode: DeployQuantity hidden, non-equippable transfer drag works
	ui.set_warehouse(WAREHOUSE_ID)
	await settle(4)
	check(not pill_card.quantity_picker.visible and not tal0_card.quantity_picker.visible and not tal1_card.quantity_picker.visible, "warehouse mode hides DeployQuantity on pill and talisman cards")
	check(herb_card._storage_drag_data().get("kind") == "warehouse_transfer", "herb card allows warehouse transfer drag in warehouse mode")
	check(recipe_card._storage_drag_data().get("kind") == "warehouse_transfer", "pill_recipe card allows warehouse transfer drag in warehouse mode")
	if not shot_dir.is_empty() and DisplayServer.get_name() != "headless":
		await settle(4)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shot_dir.path_join("warehouse-cards-1080p.png"))
	ui.set_warehouse("")
	await settle(4)
	check(pill_card.quantity_picker.visible and tal0_card.quantity_picker.visible, "leaving warehouse restores DeployQuantity visibility")
	tal0_card.equipment_actions_enabled = false
	check(not tal0_card.quantity_picker.visible, "disabling equipment_actions_enabled hides DeployQuantity")
	tal0_card.equipment_actions_enabled = true
	check(tal0_card.quantity_picker.visible, "re-enabling equipment_actions_enabled restores DeployQuantity")

	# A5: legacy zhen-liandan.webp formation configure fallback & missing-id apply status
	check(state.save_formation("旧炼丹阵", "res://assets/zhen-liandan.webp").is_empty(), "legacy zhen-liandan formation saves")
	var liandan_id: String = state.formations[0].id
	ui._open_formation_dialog(liandan_id)
	await settle(2)
	check(ui.is_formation_dialog_open(), "formation configure dialog opens for legacy zhen-liandan")
	check(ui._selected_formation_icon >= 0 and ui._formation_dialog_options[ui._selected_formation_icon].get("sidebar_icon", "").ends_with("UI-chuwudai-left-zhenxing-liandan.webp"), "legacy zhen-liandan maps to merged alchemy/craft icon slot")
	check(not ui.formation_create_button.disabled, "save button remains enabled for legacy zhen-liandan configure")
	ui.formation_name_input.text = "新炼丹阵"
	ui._update_formation_create_enabled()
	ui._create_custom_formation()
	check(not ui.is_formation_dialog_open() and state.find_formation(liandan_id).name == "新炼丹阵", "legacy zhen-liandan formation renames and saves cleanly")
	ui._apply_formation("missing.formation.id")
	check(not ui.is_formation_dialog_open() and ui._formation_status != null and ui._formation_status.visible and ui._formation_status.text.contains("无法恢复阵型"), "missing formation apply error falls back to visible status banner")

	# A7: MapFormationPreview negative cell rejection
	var bad_preview := preload("res://scripts/map/map_formation_preview.gd").new()
	var neg_x_err := bad_preview.configure(state, {"layout": {"placements": [{"instance_id": "u.sword.0", "item_id": SWORD, "cell": [-1, 0], "unit_ids": ["u.sword.0"]}]}})
	check(not neg_x_err.is_empty(), "MapFormationPreview rejects negative x cell")
	bad_preview.free()
	var bad_preview_y := preload("res://scripts/map/map_formation_preview.gd").new()
	var neg_y_err := bad_preview_y.configure(state, {"layout": {"placements": [{"instance_id": "u.sword.0", "item_id": SWORD, "cell": [0, -1], "unit_ids": ["u.sword.0"]}]}})
	check(not neg_y_err.is_empty(), "MapFormationPreview rejects negative y cell")
	bad_preview_y.free()

	ui.queue_free()
	await settle(4)

	# --- A1 & A7: Battle InventoryView / GameManager enhanced consumable stacking + ItemDragPreview + StorageItemCard ---
	var manager := GameManager.new()
	manager.use_saved_loadout = true
	manager.loadout_save_path = ""
	root.add_child(manager)
	await settle(4)
	check(manager.startup_error.is_empty(), "battle manager starts cleanly: " + manager.startup_error)
	manager.party[0].cultivation_rank_id = "base.cultivation.qi_refining"
	manager.party[0].inventory = InventoryState.new(manager.registry, Vector2i(3, 3))
	manager.storage = SharedStorage.new()
	var board_pill0 := {"instance_id": "b.pill.0", "item_id": PILL, "units": [{"id": "b.pill.0", "uses_left": 1, "enhancement_level": 0}]}
	check(not manager.party[0].inventory.put(board_pill0, Vector2i(0, 0)).is_empty(), "place +0 pill on battle board")
	manager.storage.put({"instance_id": "s.pill.1a", "item_id": PILL, "units": [{"id": "s.pill.1a", "uses_left": 1, "enhancement_level": 1}]})
	manager.storage.put({"instance_id": "s.pill.1b", "item_id": PILL, "units": [{"id": "s.pill.1b", "uses_left": 1, "enhancement_level": 1}]})
	manager.storage.put({"instance_id": "s.pill.0b", "item_id": PILL, "units": [{"id": "s.pill.0b", "uses_left": 1, "enhancement_level": 0}]})
	manager.storage.put({"instance_id": "s.tal.1a", "item_id": TALISMAN, "units": [{"id": "s.tal.1a", "uses_left": 1, "enhancement_level": 1}]})
	manager.storage.put({"instance_id": "s.tal.1b", "item_id": TALISMAN, "units": [{"id": "s.tal.1b", "uses_left": 1, "enhancement_level": 1}]})
	manager.set_adjustment(true)

	var view := InventoryView.new()
	view.position = Vector2(50, 50)
	view.size = Vector2(495, 495)
	root.add_child(view)
	view.bind_game(manager, 0, false)
	await settle(4)

	var pill1_storage_id := ""
	var pill0_storage_id := ""
	var tal1_storage_id := ""
	for e: Dictionary in manager.storage.entries():
		if e.item_id == PILL:
			if EquipmentEnhancement.level(e) == 1: pill1_storage_id = e.instance_id
			else: pill0_storage_id = e.instance_id
		elif e.item_id == TALISMAN and EquipmentEnhancement.level(e) == 1:
			tal1_storage_id = e.instance_id
	check(not pill1_storage_id.is_empty() and not pill0_storage_id.is_empty(), "battle storage separates +0 and +1 pill stacks")

	# Dragging +1 pill to empty cell (1,0) must NOT snap onto +0 stack at (0,0) and must reject a second same-id stack
	var drag_pill1 := {"kind": "storage", "storage_id": pill1_storage_id, "epoch": manager.interaction_epoch, "quantity": 1}
	var empty_point := view.cell_center(Vector2i(1, 0))
	check(not view._can_drop_data(empty_point, drag_pill1), "InventoryView rejects adding a second +1 pill stack while +0 stack is on board")
	check(view._hover_cell == Vector2i(1, 0), "+1 pill hover cell stays at (1,0), does not falsely snap to +0 stack at (0,0)")

	# Dropping +1 pill directly onto (0,0) replaces the +0 stack cleanly instead of mixing
	var slot0_point := view.cell_center(Vector2i(0, 0))
	check(view._can_drop_data(slot0_point, drag_pill1), "InventoryView allows replacing +0 pill stack with +1 pill at (0,0)")
	view._drop_data(slot0_point, drag_pill1)
	check(manager.party[0].inventory.get_instances().size() == 1 and manager.party[0].inventory.item_at(Vector2i(0, 0)) == "s.pill.1a", "+1 pill replaced +0 pill at (0,0)")

	# With +1 pill on board, dragging or equip_random another +1 pill must find and merge into the +1 stack
	var drag_pill1_next := {"kind": "storage", "storage_id": pill1_storage_id, "epoch": manager.interaction_epoch, "quantity": 1}
	check(view._can_drop_data(empty_point, drag_pill1_next) and view._hover_cell == Vector2i(0, 0), "second +1 pill snaps to existing +1 stack at (0,0)")
	check(manager.equip_random(pill1_storage_id, 1), "equip_random stacks second +1 pill onto existing +1 stack")
	check(manager.party[0].inventory.get_instances().size() == 1 and manager.party[0].inventory.get_instance("s.pill.1a").units.size() == 2, "+1 stack count incremented to 2")

	# With +1 pill on board, +0 pill must NOT falsely merge into +1 stack
	check(not manager.can_equip(pill0_storage_id, 0, Vector2i(1, 0), 1), "+0 pill cannot falsely merge into or coexist with +1 pill stack")

	# Batch deploying 2 sheets of +1 talisman places a 2-unit stack in one slot
	check(manager.equip(tal1_storage_id, 0, Vector2i(2, 0), 2), "batch deploy 2 sheets of +1 talisman succeeds")
	var placed_tal := manager.party[0].inventory.get_instance(manager.party[0].inventory.item_at(Vector2i(2, 0)))
	check(placed_tal.units.size() == 2 and EquipmentEnhancement.level(placed_tal) == 1, "deployed +1 talisman stack has 2 units")

	# ItemDragPreview attaches EnhancementBadge for +1 item and omits for +0
	var preview_plus1 := view.make_drag_preview(manager.registry.item_for_entry(placed_tal), placed_tal)
	check(preview_plus1.find_child("EnhancementBadge", true, false) != null, "ItemDragPreview renders EnhancementBadge for +1 item")
	preview_plus1.free()
	var stored_pill0 := manager.storage.get_entry(pill0_storage_id)
	var preview_plus0 := view.make_drag_preview(manager.registry.item_for_entry(stored_pill0), stored_pill0)
	check(preview_plus0.find_child("EnhancementBadge", true, false) == null, "ItemDragPreview omits EnhancementBadge for +0 item")
	preview_plus0.free()

	# A7: StorageItemCard handles non-enum category (spell) without crashing & uses storage_id tooltip key
	var spell_card := StorageItemCard.new()
	root.add_child(spell_card)
	spell_card.configure(manager, {"instance_id": "s.spell.0", "item_id": SPELL, "units": [{"id": "s.spell.0", "uses_left": 0, "enhancement_level": 0}]})
	check(spell_card.item.id == SPELL, "StorageItemCard configures non-enum category (spell) safely")
	var card_a := StorageItemCard.new()
	var card_b := StorageItemCard.new()
	root.add_child(card_a)
	root.add_child(card_b)
	card_a.configure(manager, {"instance_id": "s.sw.0", "item_id": SWORD, "units": [{"id": "s.sw.0", "uses_left": 0, "enhancement_level": 0}]})
	card_b.configure(manager, {"instance_id": "s.sw.1", "item_id": SWORD, "units": [{"id": "s.sw.1", "uses_left": 0, "enhancement_level": 1}]})
	check(card_a.storage_id != card_b.storage_id, "StorageItemCard instances have distinct storage_ids")
	var key_a: String = card_a.get_meta(ItemTooltipHost.SOURCE_META).key_at.call(Vector2.ZERO)
	var key_b: String = card_b.get_meta(ItemTooltipHost.SOURCE_META).key_at.call(Vector2.ZERO)
	check(key_a == "s.sw.0" and key_b == "s.sw.1" and key_a != key_b, "StorageItemCard tooltip keys distinguish enhanced stacks by storage_id")

	spell_card.queue_free()
	card_a.queue_free()
	card_b.queue_free()
	view.queue_free()
	manager.queue_free()
	await settle(4)

	print("INVENTORY_UI_FORMATIONS_204: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
