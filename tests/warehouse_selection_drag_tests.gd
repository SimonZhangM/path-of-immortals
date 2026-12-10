extends "res://tests/warehouse_inventory_tests.gd"

const SECT_HOME := "base.warehouse.qinglanzong.home"
const RESIDENCE := "base.map.quyu.qinglanzong.point.n33"

var map: Control
var ui: MapInventoryScreen
var feedback: Array[String] = []

func open_residence_warehouse() -> bool:
	var started: bool = map._try_start_event(RESIDENCE, "click", true)
	check(started and map.rest_dialog.visible and map.rest_dialog.warehouse_button.visible, "N33 rest event offers warehouse")
	if not started: return false
	await settle()
	await click(map.rest_dialog.warehouse_button.get_global_rect().get_center())
	check(ui.is_visible_in_tree() and ui.warehouse_id == SECT_HOME, "rest button opens the sect warehouse")
	return ui.is_visible_in_tree() and ui.warehouse_id == SECT_HOME

func check_filter() -> void:
	var pane := ui.warehouse_pane
	var enhanced: MapInventoryItemCard
	for card: MapInventoryItemCard in pane.grid.get_children():
		if card.entry.enhancement_level == 1: enhanced = card
	var before: Dictionary = map.loadout.snapshot()
	await click(enhanced.get_global_rect().get_center())
	ui.warehouse_sidebar.set_quantity(2)
	pane.search_box.text = "短剑"
	pane.search_box.text_changed.emit("短剑")
	await settle()
	check(enhanced.selected and ui.warehouse_sidebar.quantity == 2 and not ui.warehouse_actions.withdraw_button.disabled, "keeping the selected stack visible preserves quantity")
	pane.level_sort.get_popup().index_pressed.emit(1)
	await settle()
	check(pane.grid.get_child_count() == 1 and pane.grid.get_child(0).entry.enhancement_level == 0, "level filter leaves only the plain sword")
	check(ui.warehouse_sidebar.item_name.text == "未选中" and not ui.warehouse_sidebar.amount.editable, "hiding the selected stack clears the sidebar")
	check(ui.warehouse_actions.withdraw_button.disabled and not ui.warehouse_actions.withdraw_all_button.disabled, "hidden selection disables only single withdrawal")
	await click(ui.warehouse_actions.withdraw_button.get_global_rect().get_center())
	check(map.loadout.snapshot() == before and map.warehouse_transfers.history.is_empty(), "hidden selection cannot withdraw the plain sword")
	pane.catalog.reset_filters()
	await settle()
	check(ui.warehouse_actions.withdraw_button.disabled and not ui.warehouse_sidebar.amount.editable, "resetting filters does not revive selection")
	var plain: MapInventoryItemCard
	for card: MapInventoryItemCard in pane.grid.get_children():
		if card.entry.enhancement_level == 0: plain = card
	await click(plain.get_global_rect().get_center())
	check(not ui.warehouse_actions.withdraw_button.disabled and ui.warehouse_sidebar.maximum == 1 and ui.warehouse_sidebar.amount.editable, "selecting the plain sword enables its own single unit")

func start_drag(card: MapInventoryItemCard) -> void:
	var point := card.get_global_rect().get_center()
	motion(point)
	button(point, MOUSE_BUTTON_LEFT, true)
	motion(point + Vector2(16, 0), true)
	Input.flush_buffered_events()

func check_cancel(withdraw: bool, close: bool) -> void:
	var src := ui.warehouse_pane if withdraw else ui
	var dst := ui if withdraw else ui.warehouse_pane
	var card := find_card(src, SWORD if withdraw else FIRE_SAND)
	var target := dst.storage_panel.get_global_rect().get_center()
	var before: Dictionary = map.loadout.snapshot()
	var label := "%s / %s" % ["withdraw" if withdraw else "deposit", "Esc" if close else "focus"]
	start_drag(card)
	await settle()
	check(root.gui_is_dragging() and root.gui_get_drag_data().get("withdraw") == withdraw and card.modulate.a < 1, label + " starts native drag")
	motion(target, true)
	await settle()
	if close:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.pressed = true
		root.push_input(key, true)
	else:
		map.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(not root.gui_is_dragging(), label + " ends drag before release")
	check(ui.visible != close and (close or is_equal_approx(card.modulate.a, 1)), label + " closes warehouse or restores card opacity")
	var invalids := feedback.count("invalid")
	button(target, MOUSE_BUTTON_LEFT, false)
	await settle()
	check(feedback.count("invalid") == invalids and map.loadout.snapshot() == before and map.warehouse_transfers.history.is_empty(), label + " release sends no extra rejection or transfer")

func check_pending_drag(lose_focus: bool) -> void:
	var card := find_card(ui, FIRE_SAND)
	var picks := feedback.count("pick")
	start_drag(card)
	check(card._drag_requested and not root.gui_is_dragging(), "mouse motion queued the drag before native start")
	if lose_focus:
		map.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	else:
		var revision: int = map.loadout.revision
		check(map.loadout.restore(map.loadout.snapshot()).is_empty() and map.loadout.revision > revision, "same inventory restored at a newer revision")
	await settle()
	check(not root.gui_is_dragging() and feedback.count("pick") == picks, "deferred drag stopped after focus loss" if lose_focus else "deferred drag rejected the stale revision")
	button(card.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, false)
	await settle()

func check_cancel_ownership() -> void:
	var card := find_card(ui, FIRE_SAND)
	var payload := card._storage_drag_data()
	for revision in [payload.revision, payload.revision - 1]:
		payload.revision = revision
		card.force_drag(payload, Control.new())
		ui.cancel_item_drag()
		check(not root.gui_is_dragging(), "inventory cancels an owned warehouse drag at revision %d" % revision)
		if root.gui_is_dragging(): root.gui_cancel_drag()
	var other_owner := payload.duplicate()
	other_owner.owner = map.get_instance_id()
	var other_kind := payload.duplicate()
	other_kind.kind = "other"
	for foreign in [other_owner, other_kind]:
		card.force_drag(foreign, Control.new())
		ui.cancel_item_drag()
		check(root.gui_is_dragging(), "inventory leaves unrelated drag alone")
		root.gui_cancel_drag()

func run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(2)
		return
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(2560, 1440)
	map = load("res://scenes/maps/qinglanzong.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	ui = map.inventory_screen
	var snapshot: Dictionary = map.loadout.snapshot()
	snapshot.placements = []
	snapshot.owned_units = {"sand": FIRE_SAND, "plain": SWORD, "plus.a": SWORD, "plus.b": SWORD, "board": BAG}
	snapshot.unit_enhancements = {"plus.a": 1, "plus.b": 1}
	snapshot.warehouses = {SECT_HOME: {"plain": SWORD, "plus.a": SWORD, "plus.b": SWORD}}
	check(map.startup_error.is_empty() and map.loadout.restore(snapshot).is_empty(), "sect map and exact-unit fixture ready")
	map.travel.current_node_id = RESIDENCE
	map.travel.map_position = map.travel.node_positions[RESIDENCE]
	map.loadout.interaction.connect(func(action: String): feedback.append(action))
	if not await open_residence_warehouse(): quit(1); return
	await check_filter()
	await check_pending_drag(true)
	await check_pending_drag(false)
	check_cancel_ownership()
	for withdraw in [false, true]:
		await check_cancel(withdraw, false)
		await check_cancel(withdraw, true)
		if not await open_residence_warehouse(): quit(1); return
	map.queue_free()
	await settle()
	print("WAREHOUSE SELECTION AND DRAG: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
