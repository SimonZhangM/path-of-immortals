class_name BattleInventoryItemCard
extends MapInventoryItemCard

# Map artwork/layout, battle commands. Never route combat edits through MapLoadoutState.
var manager: GameManager
var battle_board: InventoryView
var _battle_drag_active := false

func bind_battle(game: GameManager, board_view: InventoryView) -> void:
	manager = game
	battle_board = board_view
	set_identified(manager._durable_loadout.can_use_item(entry.id) if entry.category == "board" else manager.party[0].can_use_item(manager.registry.item_for_entry(entry)))
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func drag_data() -> Dictionary:
	var category := String(entry.get("category", ""))
	if category != "board" and category not in InventoryState.EQUIPPABLE_CATEGORIES:
		return {}
	var storage_id: String = entry.get("storage_id", "")
	if manager == null or not identified or manager.storage.get_entry(storage_id).is_empty():
		return {}
	if category == "board":
		if not manager.can_change_board(): return {}
	elif manager.party.is_empty() or manager.party[0].inventory.locked or not manager.can_edit_inventory():
		return {}
	var item := manager.registry.get_item(entry.id)
	if item == null or (category != "board" and not item.key_equipment_allowed()):
		return {}
	return {"kind": "battle_board" if category == "board" else "storage", "storage_id": storage_id, "quantity": selected_quantity(), "epoch": manager.interaction_epoch}

func _gui_input(event: InputEvent) -> void:
	if _handle_selection_input(event): return
	if not event is InputEventMouseButton or not event.pressed or drag_data().is_empty():
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if entry.category == "board":
			if is_instance_valid(battle_board): battle_board.request_board_change(drag_data())
		else:
			manager.equip_random(entry.storage_id, selected_quantity())
		accept_event()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		_begin_drag.call_deferred(drag_data())
		accept_event()

func cursor_hover_state(_point: Vector2) -> int:
	return GameCursorManager.State.INTERACT

func cursor_drag_is_valid(data: Variant) -> bool:
	if not data is Dictionary or manager == null or data.get("epoch") != manager.interaction_epoch:
		return false
	if data.get("kind") == "battle_board" and not manager.can_change_board():
		return false
	return manager.can_edit_inventory() and not manager.storage.get_entry(data.get("storage_id", "")).is_empty()

func _storage_drag_data() -> Dictionary:
	return drag_data()

func _begin_drag(data: Dictionary) -> void:
	if not is_visible_in_tree() or data.is_empty() or data.get("epoch") != manager.interaction_epoch or drag_data().is_empty() or get_viewport().gui_is_dragging():
		return
	if not is_instance_valid(battle_board):
		return
	var item := manager.registry.item_for_entry(entry)
	var units := manager.storage.peek_units(entry.storage_id, selected_quantity())
	_battle_drag_active = true
	ItemTooltipHost.for_control(self).dismiss()
	manager.inventory_interaction.emit("pick")
	if entry.category == "board":
		var holder := Control.new()
		var art := TextureRect.new()
		art.texture = load(item.icon_path)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.mouse_filter = MOUSE_FILTER_IGNORE
		art.size = Vector2(180, 180) * battle_board.get_global_transform().get_scale().abs()
		art.position = -art.size * 0.5
		holder.add_child(art)
		force_drag(data, holder)
	else:
		force_drag(data, battle_board.make_drag_preview(item, units))
	var cursor := get_node_or_null("/root/CursorManager")
	if cursor != null: cursor.begin_drag(self)
	modulate.a = 0.4

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _battle_drag_active:
		_battle_drag_active = false
		modulate.a = 1.0
		if not get_viewport().gui_is_drag_successful():
			manager.inventory_interaction.emit("invalid")

func build_item_tooltip(_for_text: String) -> Object:
	var tooltip := ItemTooltip.new()
	var context := manager.storage.get_entry(entry.storage_id)
	context.merge(CultivationDescription.tooltip_context(manager.party[0].knowledge, entry.id, manager.registry.item_for_entry(entry)), true)
	tooltip.configure(manager.registry.item_for_entry(entry), context, -1, 0, identified)
	return tooltip
