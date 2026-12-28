class_name MapInventoryScreen
extends Control

var pill_function_picker: OptionButton

signal close_requested
signal book_admission_requested(book_id: String)
signal warehouse_transfer_requested(id: String, item_id: String, withdraw: bool)
signal warehouse_bulk_transfer_requested(id: String, withdraw: bool)
signal warehouse_selection_changed
signal warehouse_quantity_transfer_requested(id: String, item_id: String, withdraw: bool, quantity: int)
signal warehouse_undo_requested(operation_id: int)

# Reuse the bag and layout for home storage; its other two columns are reserved.
var item_document: Control
const BookAdmissionDialog = preload("res://scripts/map/map_book_admission_dialog.gd")
var admission_dialog: BookAdmissionDialog
var document_host: MapInventoryScreen
var warehouse_id := ""
var warehouse_pane: MapInventoryScreen
var is_warehouse_pane := false
var technique_details_allowed: Callable
var warehouse_actions: Control
var warehouse_sidebar: VBoxContainer
var warehouse_title: TextureRect
var warehouse_history_provider: Callable
var _equipment_sections: Array[Control] = []

const GOLD := Color("dec995")
const WarehouseTransfer := preload("res://scripts/map/map_warehouse_transfer.gd")
const MUTED := Color("85989f")
const SECTION_TITLE_COLOR := Color("f9f8c8")
const MAIN_PANEL_BORDER_COLOR := Color("d9bb72")
const MAIN_PANEL_BACKGROUND_COLOR := Color("061725")
const MAIN_PANEL_BORDER_WIDTH := 3.0
const BOARD_PANEL_BORDER_WIDTH := 2.0
const BODY_HEIGHT := 910.0
const SIDEBAR_WIDTH := 208.0
# The bag's lower divider sits on the centerline of its 2px bottom rim.
const SIDEBAR_HEIGHT := 839.1165 + BOARD_PANEL_BORDER_WIDTH * 0.5
const BODY_WIDTH := 1874.0
const BODY_SIDE_MARGIN := 23.0
const BODY_COLUMN_GAP := 19
const FORMATION_HEIGHT := 174.0
const FORMATION_CARD_SIZE := Vector2(92, 138)
const FORMATION_ICON_SIZE := Vector2(78, 78)
const FORMATION_DIALOG_WIDTH := 460.0
const STORAGE_BACKGROUND_REGION := Rect2(33, 32, 1192, 1196)
const STORAGE_BACKGROUND_SCALE := 1.0404 * 1.15
const STORAGE_BACKGROUND_X_SHIFT := 2.0
const STORAGE_BACKGROUND_Y_SHIFT := 2.0
const STORAGE_CONTENT_INSET := 22
const STORAGE_TITLE_ICON_X_OFFSET := -42.0 / 300.0 * 26.0
const MIDDLE_GAP := 18.0
const STORAGE_WIDTH := 763.1666667 # Remove one original 131.8333px card plus its 15px gap.
const MIDDLE_WIDTH := 718.0 + (910.0 - STORAGE_WIDTH)
const BOARD_PANEL_RADIUS := 13.0
const BOARD_BACKGROUND_BORDER_INSET := 72.0
const BOARD_BACKGROUND_TOP_REFERENCE_SCALE := 0.9801
const BOARD_BACKGROUND_CONTENT_SCALE := 0.970299
const BOARD_BACKGROUND_LEFT_EXTENSION := 1.0
const BOARD_BACKGROUND_X_SHIFT := -7.5
const BOARD_BACKGROUND_ZOOM := 1.05
const BOARD_BACKGROUND_LINE_SOURCE_X := 638.0
const BOARD_BACKGROUND_HORIZONTAL_EXTENSION := 5.0
const BOARD_BACKGROUND_BOTTOM_EXTENSION := 5.0
const STORAGE_CARD_GAP := 15
const STORAGE_CARD_ROW_GAP := STORAGE_CARD_GAP
const STORAGE_CARD_INSET := STORAGE_CONTENT_INSET
const BOARD_HEALTH_ICON_SCALE := 1.1
const COLLECTION_SELECTED_FILL := Color("313126")
const COLLECTION_SELECTED_BORDER := Color("d6b85f")
const CATEGORY_SELECTED_FILL := Color("163b68")
const CATEGORY_SELECTED_BORDER := Color("78aef0")
var catalog: MapInventoryCatalog
var loadout: MapLoadoutState
var loadout_board: MapLoadoutBoard
const BoardEffects := preload("res://scripts/map/board_fx/inventory_board_fx.gd")
var board_effects: BoardEffects
const StorageLandscape := preload("res://scripts/map/map_inventory_landscape.gd")
var storage_landscape: StorageLandscape
var board_change_dialog: MapExitDialog
var _pending_board_change: Dictionary = {}
var config: Dictionary
const PanelCorners := preload("res://scripts/map/map_panel_corners.gd")
var panel_corners: PanelCorners
var stage: Control
var background_art: TextureRect
var body: HBoxContainer
var sidebar_spacer: Control
var sidebar: PanelContainer
var sidebar_art: TextureRect
var sidebar_formations: Control
var faction_slot: Control
var board_bonus_values: Dictionary = {}
const ArmorIndicator := preload("res://scripts/ui/armor_type_indicator.gd")
const ArmorSelection := preload("res://scripts/simulation/armor_type_selection.gd")
const STATUS_ART_SCALE := 196.0 / 1019.0
const EXTRA_STATUS_PITCH := 187.0
var armor_indicator: ArmorIndicator
var cultivation_bonus_value: Label
var cultivation_bonus_label: Control
var experience_bonus_value: Label
var buff_bonus_values: Dictionary = {}
const ATTRIBUTE_TEXT_COLOR := Color("fbf4bf")
const AttributeLabel := preload("res://scripts/map/map_attribute_label.gd")
const RESOURCE_MEANINGS := {
	"hp": "角色的生命值，降为0时无法继续战斗。",
	"stamina": "发动部分武器和道具时消耗，体力不足时无法发动。",
	"spirit": "施展法术时消耗的资源。",
}
const BuffBonuses := preload("res://scripts/map/map_buff_bonuses.gd")
var _bonus_board: BoardLayout
var _bonus_player: MapPlayerStatus
var board_panel: PanelContainer
const BoardCapacityArtwork := preload("res://scripts/map/map_board_capacity.gd")
var board_capacity: BoardCapacityArtwork
var _board_total_cells := 0
var formation_panel: PanelContainer
var formation_scroll: ScrollContainer
var formation_cards: HBoxContainer
var custom_formation_card: Button
var formation_dialog: Control
var _formation_previous_focus: Control
var formation_icon_buttons: Array[Button] = []
var formation_name_input: LineEdit
var formation_create_button: Button
var formation_cancel_button: Button
var formation_replace_layout: CheckBox
var formation_message: Label
var formation_save_callback: Callable
var _editing_formation_id := ""
var _selected_formation_icon := 0
var _formation_dialog_options: Array[Dictionary] = []
var _formation_preview: Control
var _formation_status: Label
var storage_panel: PanelContainer
var board_art: TextureRect
var return_button: BattleActionButton
var sidebar_return_rule: TextureRect
var storage_capacity: BoardCapacityArtwork
var storage_heading: HBoxContainer
var quality_picker: OptionButton
var order_picker: Button
var level_sort: OptionButton
var search_box: LineEdit
var _level_values: Array[int] = []
const STORAGE_CAPACITY_DISPLAY_PREVIEW := Vector2i(-1,-1) # Both bag and warehouse show actual kind counts.
var storage_toolbar: VBoxContainer
var empty_state: VBoxContainer
var empty_title: Label
var empty_caption: Label
const InventoryGrid := preload("res://scripts/map/map_inventory_grid.gd")
var grid: InventoryGrid
const ArtQueue := preload("res://scripts/map/map_inventory_art_queue.gd")
const JadePage := preload("res://scripts/map/map_inventory_jade_page.gd")
var art_queue: ArtQueue
var _pages: Array[JadePage] = []
var _art_range := Vector2i(-1,-1)
var _art_update_queued := false
var _collections: Dictionary = {}
var _categories: Dictionary = {}
var _category_filters: HFlowContainer
var _category_rule: Control
var _quality_values: Array[String] = []

func configure(model: MapInventoryCatalog, ui_config: Dictionary, board: BoardLayout, equipment: MapLoadoutState = null, player_status: MapPlayerStatus = null) -> void:
	if equipment != null: board = equipment.board
	catalog = model
	loadout = equipment
	_bonus_board = board
	_bonus_player = player_status
	config = ui_config
	name = "MapInventoryScreen"
	z_index = 25
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	theme = _theme()
	var backing := ColorRect.new()
	backing.color = Color("08121c")
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backing)
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background_art = TextureRect.new()
	background_art.name = "InventoryBackground"
	background_art.texture = load("res://assets/inv-background.webp")
	background_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background_art.self_modulate.a = 0.5
	background_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background_art)
	stage = Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	body = HBoxContainer.new()
	body.add_theme_constant_override("separation", BODY_COLUMN_GAP)
	stage.add_child(body)
	_build_sidebar(board)
	_refresh_buff_bonuses()
	if player_status != null:
		player_status.changed.connect(_refresh_buff_bonuses)
	sidebar_spacer = Control.new()
	sidebar_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sidebar.get_parent().add_child(sidebar_spacer)
	# Keep the middle column's footprint fixed when its warehouse panel narrows.
	# The unused right side is reserved space, not space for the bag to absorb.
	var middle := Control.new()
	middle.name = "MiddleColumn"
	middle.custom_minimum_size = Vector2(MIDDLE_WIDTH, BODY_HEIGHT)
	body.add_child(middle)
	middle.item_rect_changed.connect(_layout_warehouse_panel, CONNECT_DEFERRED)
	_build_board(middle, board)
	board_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Battle storage and the warehouse also build a grid, but only the map bag
	# has this ambient layer behind it.
	var storage_background := _build_storage()
	storage_landscape = StorageLandscape.new()
	storage_background.add_child(storage_landscape)
	panel_corners = PanelCorners.new()
	stage.add_child(panel_corners)
	panel_corners.bind("bag", sidebar, board_panel, storage_panel)
	storage_panel.item_rect_changed.connect(_layout_warehouse_panel, CONNECT_DEFERRED)
	warehouse_selection_changed.connect(_refresh_warehouse_actions, CONNECT_DEFERRED)
	if loadout != null:
		board_change_dialog = MapExitDialog.new()
		board_change_dialog.name = "BoardChangeDialog"
		board_change_dialog.use_board_change_art()
		board_change_dialog.message.text = "确定更换阵盘吗？"
		board_change_dialog.confirm_button.get_node("Caption").text = "确认"
		add_child(board_change_dialog)
		board_change_dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		board_change_dialog.confirmed.connect(_confirm_board_change)
		board_change_dialog.cancelled.connect(close_board_change_dialog)
		loadout_board.board_change_requested.connect(_open_board_change_dialog)
	catalog.changed.connect(_refresh)
	resized.connect(_layout)
	_refresh()
	_layout()
	if loadout != null:
		loadout.changed.connect(func(): catalog.replace_entries(loadout.storage_records()))
		loadout.changed.connect(_refresh_board_capacity)
		loadout.board_limit_reached.connect(_show_board_limit)
		loadout.changed.connect(_refresh_buff_bonuses)
		loadout.changed.connect(_restore_formation_view)
		loadout.formations_changed.connect(_restore_formation_view)
		visibility_changed.connect(func():
			if not visible:
				if admission_dialog != null: admission_dialog.hide()
				_restore_formation_view()
		)
		var sounds := {}
		for kind in ["pick", "place", "invalid"]:
			var player := AudioStreamPlayer.new()
			preload("res://scripts/settings/game_settings.gd").ensure_audio_buses()
			player.bus = "Effects"
			player.stream = GameAudio.STREAMS[kind]
			player.volume_db = -4
			add_child(player)
			sounds[kind] = player
		loadout.interaction.connect(func(kind: String): sounds[kind].play())

func is_admission_open() -> bool:
	return admission_dialog != null and admission_dialog.is_visible_in_tree()

func book_origin(book_id: String) -> Vector2:
	# Publishing an admission can replace the card. Capture its visible image first.
	var to_stage := stage.get_global_transform().affine_inverse()
	var viewport_rect: Rect2 = grid.get_parent().get_global_rect()
	for card in grid.get_children():
		if not card is MapInventoryItemCard or card.entry.id != book_id: continue
		var rect: Rect2 = card.get_global_rect()
		rect.size.y = rect.size.x
		var shown := viewport_rect.intersection(rect)
		if shown.has_area(): return to_stage * shown.get_center()
	return to_stage * viewport_rect.get_center()

func _open_admission(book_id: String) -> void:
	if loadout == null or not is_visible_in_tree() or not warehouse_id.is_empty() or is_admission_open(): return
	if not loadout.registry.library.books.has(book_id) or loadout.knowledge.is_admitted(book_id) or loadout.inventory.locked: return
	ItemTooltipHost.for_control(self).dismiss()
	if admission_dialog == null:
		admission_dialog = BookAdmissionDialog.new()
		add_child(admission_dialog)
		admission_dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		admission_dialog.confirmed.connect(book_admission_requested.emit)
	admission_dialog.move_to_front()
	var element: String = loadout.registry.library.books[book_id].element
	var matches := CultivationGrowth.has_root(loadout.growth.get("roots", []), element)
	admission_dialog.present(book_id, loadout.book_admission_error(book_id).is_empty(), matches)

func _open_item_document(item_id: String) -> void:
	if document_host != null:
		document_host._open_item_document(item_id)
		return
	if loadout == null or item_id not in loadout.snapshot().owned_units.values(): return
	if item_document == null:
		item_document = preload("res://scripts/map/map_item_document.gd").new()
		add_child(item_document)
		item_document.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		visibility_changed.connect(func():
			if not visible: item_document.hide()
		)
	ItemTooltipHost.for_control(self).dismiss()
	item_document.open_item(item_id)

func is_item_document_open() -> bool:
	return item_document != null and item_document.is_visible_in_tree()

func is_board_change_dialog_open() -> bool:
	return board_change_dialog != null and board_change_dialog.visible

func set_warehouse(id: String = "") -> void:
	if admission_dialog != null: admission_dialog.hide()
	if item_document != null: item_document.hide()
	_restore_formation_view()
	cancel_item_drag()
	close_board_change_dialog()
	close_formation_dialog()
	ItemTooltipHost.for_control(self).dismiss()
	warehouse_id = id
	storage_landscape.set_bag_active(id.is_empty())
	if not id.is_empty() and warehouse_pane == null:
		warehouse_pane = MapInventoryScreen.new()
		warehouse_pane.name = "WarehouseInventory"
		warehouse_pane.document_host = self
		warehouse_pane._configure_warehouse_pane(config,loadout,id)
		board_panel.get_parent().add_child(warehouse_pane)
		warehouse_pane.warehouse_transfer_requested.connect(func(wid: String, item: String, withdraw: bool): warehouse_transfer_requested.emit(wid,item,withdraw))
		warehouse_pane.warehouse_selection_changed.connect(_refresh_warehouse_actions, CONNECT_DEFERRED)
		warehouse_pane.storage_panel.resized.connect(_layout_warehouse_actions, CONNECT_DEFERRED)
		warehouse_actions = preload("res://scripts/map/map_warehouse_actions.gd").new()
		stage.add_child(warehouse_actions)
		warehouse_actions.requested.connect(_request_warehouse_action)
	if warehouse_pane != null:
		warehouse_pane.warehouse_id = id
		warehouse_pane.visible = not id.is_empty()
		warehouse_pane._refresh_warehouse_records()
	for section in _equipment_sections: section.visible = id.is_empty()
	for card in grid.get_children():
		if card is MapInventoryItemCard: _configure_card_transfer(card)
	board_panel.visible = id.is_empty()
	board_panel.name = "BoardPanel" if id.is_empty() else "WarehousePanel"
	if warehouse_actions != null: warehouse_actions.visible = not id.is_empty()
	warehouse_sidebar.visible = not id.is_empty()
	warehouse_title.visible = not id.is_empty()
	_layout_sidebar_formations.call_deferred()
	# Preserve all three panel widths and the original direction sign. The
	# empty gap before the warehouse equals each empty gap beside the sign.
	var middle := board_panel.get_parent() as Control
	if id.is_empty():
		middle.custom_minimum_size.x = MIDDLE_WIDTH
		body.add_theme_constant_override("separation", BODY_COLUMN_GAP)
	else:
		var grid_width := roundf(STORAGE_WIDTH)
		var gap: float = (BODY_WIDTH - 208.0 - grid_width * 2.0 - warehouse_actions.original_direction_size().x) / 3.0
		body.add_theme_constant_override("separation", roundi(gap))
		middle.custom_minimum_size.x = BODY_WIDTH - 208.0 - grid_width - roundi(gap) * 2.0
	_layout_warehouse_panel()
	_refresh_warehouse_actions()
	if id.is_empty():
		panel_corners.bind("bag", sidebar, board_panel, storage_panel)
	else:
		panel_corners.bind("warehouse", sidebar, warehouse_pane.storage_panel, storage_panel)

func _layout_warehouse_panel() -> void:
	if board_panel == null or storage_panel == null: return
	board_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not warehouse_id.is_empty():
		board_panel.anchor_right = 0.0
		board_panel.offset_right = storage_panel.size.x
	if warehouse_pane != null:
		warehouse_pane.position = board_panel.position
		warehouse_pane.size = Vector2(storage_panel.size.x,board_panel.size.y)
		if not warehouse_id.is_empty():
			var left := sidebar.get_global_rect()
			var right := storage_panel.get_global_rect()
			var factor := stage.scale.x
			var gap: float = (right.position.x - left.end.x - (storage_panel.size.x + warehouse_actions.original_direction_size().x) * factor) / 3.0
			# Correct fractional HBox rounding at the inner panel, preserving the
			# integer grid widths and exact equality of the three visible spaces.
			warehouse_pane.position.x = (board_panel.get_parent().get_global_transform().affine_inverse() * Vector2(left.end.x + gap, left.position.y)).x
	_layout_warehouse_actions()

func _layout_warehouse_actions() -> void:
	if warehouse_actions == null or not warehouse_actions.visible: return
	var inverse := stage.get_global_transform().affine_inverse()
	warehouse_actions.place_between(inverse * warehouse_pane.storage_panel.get_global_rect(), inverse * storage_panel.get_global_rect())

func _selected_warehouse_item(withdraw: bool) -> String:
	var card := ItemTooltipHost.for_control(self).selected_card
	var source := warehouse_pane if withdraw else self
	if source == null or not is_instance_valid(card) or card.is_queued_for_deletion() or card.get_parent() != source.grid: return ""
	return card.entry.get("storage_id", card.entry.id) if card.selected else ""

func _warehouse_item_depositable(item_id: String) -> bool:
	return loadout.warehouse_deposit_error(loadout.selection_record(item_id).get("id","")).is_empty()

func _refresh_warehouse_actions() -> void:
	if warehouse_actions == null or warehouse_id.is_empty(): return
	var has_deposit := loadout.storage.quantities_by_item().keys().any(func(id: String): return loadout.warehouse_deposit_error(id).is_empty())
	var item_id := _selected_warehouse_item(true)
	var withdraw := not item_id.is_empty()
	if not withdraw: item_id = _selected_warehouse_item(false)
	var info := WarehouseTransfer.preview(loadout,warehouse_id,item_id,withdraw)
	var can_transfer: bool = info.available > 0 and not info.blocked
	warehouse_actions.set_available(withdraw and can_transfer, not loadout.warehouses.get(warehouse_id,{}).is_empty(), not withdraw and can_transfer, has_deposit)
	var rows: Array[Dictionary] = []
	if warehouse_history_provider.is_valid(): rows = warehouse_history_provider.call()
	warehouse_sidebar.present(loadout,warehouse_id,item_id,withdraw,catalog.category_names,rows,info)

func _request_warehouse_action(withdraw: bool, all_items: bool) -> void:
	if warehouse_id.is_empty() or not is_visible_in_tree(): return
	if all_items:
		warehouse_bulk_transfer_requested.emit(warehouse_id,withdraw)
	else:
		var item_id := _selected_warehouse_item(withdraw)
		if not item_id.is_empty():
			warehouse_sidebar.commit_amount()
			warehouse_quantity_transfer_requested.emit(warehouse_id,item_id,withdraw,warehouse_sidebar.quantity)

func _configure_warehouse_pane(ui_config: Dictionary, model: MapLoadoutState, id: String) -> void:
	is_warehouse_pane = true
	warehouse_id = id
	config = ui_config
	loadout = model
	catalog = MapInventoryCatalog.new()
	catalog.configure(config)
	theme = _theme()
	body = HBoxContainer.new()
	add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_storage()
	catalog.changed.connect(_refresh)
	loadout.changed.connect(_refresh_warehouse_records)
	_refresh_warehouse_records()

func _refresh_warehouse_records() -> void:
	if is_warehouse_pane: catalog.replace_entries(loadout.warehouse_records(warehouse_id))

func _configure_card_transfer(card: MapInventoryItemCard) -> void:
	if not card.admission_requested.is_connected(_open_admission): card.admission_requested.connect(_open_admission)
	if not card.document_requested.is_connected(_open_item_document): card.document_requested.connect(_open_item_document)
	if not card.selection_changed.is_connected(_card_selection_changed): card.selection_changed.connect(_card_selection_changed)
	card.technique_details_allowed = technique_details_allowed
	card.equipment_actions_enabled = warehouse_id.is_empty()
	if warehouse_id.is_empty(): card.configure_transfer(Callable(),Callable())
	else: card.configure_transfer(_warehouse_drag,func(item_id: String): warehouse_transfer_requested.emit(warehouse_id,item_id,is_warehouse_pane))

func _card_selection_changed() -> void:
	warehouse_selection_changed.emit()

func _warehouse_drag(item_id: String) -> Dictionary:
	if not is_warehouse_pane and not _warehouse_item_depositable(item_id): return {}
	return {"kind":"warehouse_transfer","owner":loadout.get_instance_id(),"revision":loadout.revision,"warehouse_id":warehouse_id,"item_id":item_id,"withdraw":is_warehouse_pane}

func _can_transfer(data: Variant) -> bool:
	return not warehouse_id.is_empty() and data is Dictionary and data.get("kind") == "warehouse_transfer" and data.get("owner") == loadout.get_instance_id() and data.get("revision") == loadout.revision and data.get("warehouse_id") == warehouse_id and data.get("withdraw") != is_warehouse_pane and data.get("item_id") is String and (data.withdraw or _warehouse_item_depositable(data.item_id))

func _open_board_change_dialog(data: Dictionary) -> void:
	if not warehouse_id.is_empty() or not visible or is_board_change_dialog_open() or not loadout_board.can_request_board_change(data): return
	_pending_board_change = data.duplicate(true)
	board_change_dialog.present(loadout.records[loadout.drag_entry(data).item_id].name)

func close_board_change_dialog() -> void:
	_pending_board_change.clear()
	if board_change_dialog != null: board_change_dialog.hide()

func _confirm_board_change() -> void:
	if not is_board_change_dialog_open(): return
	if not loadout_board.can_request_board_change(_pending_board_change):
		board_change_dialog.error_label.text = "阵盘状态已变化，请取消后重试。"
		board_change_dialog.confirm_button.disabled = true
		return
	var error := loadout.select_board(loadout.drag_entry(_pending_board_change).item_id)
	if not error.is_empty():
		board_change_dialog.error_label.text = error
		return
	loadout.interaction.emit("place")
	close_board_change_dialog()

func _theme() -> Theme:
	var result := Theme.new()
	var font := preload("res://scripts/ui/ui_fonts.gd").serif_noto()
	result.default_font = font
	result.default_font_size = 20
	result.set_stylebox("panel", "TooltipPanel", StyleBoxEmpty.new())
	result.set_color("font_color", "Label", Color("d4dbd8"))
	for type_name in ["Button", "OptionButton", "LineEdit"]:
		result.set_stylebox("normal", type_name, _box(Color("10222d"), Color("334c58"), 7, 12))
		result.set_stylebox("hover", type_name, _box(Color("1b3641"), Color("759795"), 7, 12))
		result.set_stylebox("pressed", type_name, _box(Color("25434b"), Color("b6ad79"), 7, 12))
		result.set_stylebox("focus", type_name, _box(Color(0, 0, 0, 0), Color("ac996a"), 7, 0))
		result.set_stylebox("disabled", type_name, _box(Color("101e27"), Color("35424a"), 7, 12))
		result.set_color("font_color", type_name, Color("b5c7cb"))
		result.set_color("font_hover_color", type_name, Color("f2e4b9"))
		result.set_color("font_pressed_color", type_name, Color("f2e4b9"))
		result.set_color("font_disabled_color", type_name, Color("958d77"))
	result.set_color("font_placeholder_color", "LineEdit", MUTED)
	result.set_stylebox("panel", "PopupMenu", _box(Color("12232e"), Color("796f55"), 8, 12))
	result.set_stylebox("hover", "PopupMenu", _box(Color("25434b"), Color("25434b"), 4, 5))
	result.set_color("font_color", "PopupMenu", Color("e6dfc9"))
	return result

func _box(color: Color, border: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style

func _checkbox_icon(show_check: bool) -> Texture2D:
	var check_path := ""
	if show_check:
		check_path = "<path d='M4.5 9.5 L8 13 L15 5.5' fill='none' stroke='#17242b' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'/>"
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='20' height='20' viewBox='0 0 20 20'><rect x='1.5' y='1.5' width='17' height='17' rx='3' fill='#dce5e6' stroke='#9aabad' stroke-width='1.5'/>%s</svg>" % check_path
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		return null
	return ImageTexture.create_from_image(image)

func _tab_box(color: Color, border: Color, radius: int, horizontal_padding: int, border_width: int = 1, shadow_color: Color = Color.TRANSPARENT, shadow_size: int = 0) -> StyleBoxFlat:
	var style := _box(color, border, radius, 0)
	style.set_border_width_all(border_width)
	style.content_margin_left = horizontal_padding
	style.content_margin_right = horizontal_padding
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	style.shadow_color = shadow_color
	style.shadow_size = shadow_size
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.0
	return style

func _style_collection_tab(button: Button) -> void:
	_style_category_tab(button)
	for state in ["normal","hover","pressed","hover_pressed"]:
		var style := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.set_corner_radius_all(16)
		style.content_margin_left = 8
		style.content_margin_right = 8
		if state in ["pressed", "hover_pressed"]:
			style.bg_color = COLLECTION_SELECTED_FILL
			style.border_color = COLLECTION_SELECTED_BORDER
			style.shadow_color = Color("edc35499")
		button.add_theme_stylebox_override(state,style)

func _style_category_tab(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _tab_box(Color("0b1923"), Color("29424f"), 6, 9, 1))
	button.add_theme_stylebox_override("hover", _tab_box(Color("142c3d"), Color("507895"), 6, 9, 1, Color("4889be45"), 2))
	var selected := _tab_box(CATEGORY_SELECTED_FILL, CATEGORY_SELECTED_BORDER, 6, 9, 2, Color("4d91ed99"), 5)
	button.add_theme_stylebox_override("pressed", selected)
	button.add_theme_stylebox_override("hover_pressed", selected.duplicate())
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", Color("aab9bd"))
	button.add_theme_color_override("font_hover_color", Color("e5eef2"))
	button.add_theme_color_override("font_pressed_color", Color("eff8ff"))
	button.add_theme_color_override("font_hover_pressed_color", Color("ffffff"))
	button.add_theme_constant_override("outline_size", 1)
	button.add_theme_color_override("font_outline_color", Color("071521c0"))

func _panel(parent: Node, node_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.add_theme_stylebox_override("panel", _box(MAIN_PANEL_BACKGROUND_COLOR, Color("60716d"), 18, 22))
	parent.add_child(panel)
	return panel

func _column(parent: Node, gap: int = 16) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", gap)
	parent.add_child(column)
	return column

func _label(parent: Node, caption: String, font_size: int = 20, color: Color = Color("d4dbd8")) -> Label:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _heading(parent: Node, caption: String) -> Label:
	var label := _label(parent, caption, 32, GOLD)
	var font := preload("res://scripts/ui/ui_fonts.gd").kaiti()
	label.add_theme_font_override("font", font)
	return label

func _section_heading(parent: Node, caption: String, icon_path: String = "", icon_x_offset: float = 0.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "SectionHeading"
	row.custom_minimum_size.y = 36
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	if icon_path.is_empty():
		var accent := ColorRect.new()
		accent.color = Color("fff0bd")
		accent.custom_minimum_size = Vector2(3, 23)
		accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(accent)
	else:
		var icon_parent: Node = row
		var uses_icon_slot := false
		if not is_zero_approx(icon_x_offset):
			var icon_slot := Control.new()
			icon_slot.name = "SectionTitleIconSlot"
			icon_slot.custom_minimum_size = Vector2(26, 26)
			icon_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			icon_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(icon_slot)
			icon_parent = icon_slot
			uses_icon_slot = true
		var icon := TextureRect.new()
		icon.name = "SectionTitleIcon"
		icon.texture = load(icon_path)
		icon.custom_minimum_size = Vector2(26, 26)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_parent.add_child(icon)
		if uses_icon_slot:
			icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			icon.offset_left = icon_x_offset
			icon.offset_right = icon_x_offset
	var title := _heading(row, caption)
	title.name = "SectionTitle"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", SECTION_TITLE_COLOR)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row

func _art_heading(parent: Node, asset: String, artwork_name: String, x_offset: float = 0.0, centered: bool = false, y_offset := 0.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "SectionHeading"
	row.custom_minimum_size.y = 36
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var slot := Control.new()
	slot.custom_minimum_size.x = 160
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(slot)
	var art := TextureRect.new()
	art.name = artwork_name
	art.texture = BattleActionButton.trimmed_art(asset)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = art.texture.get_size() * (50.0 / art.texture.get_height())
	art.position = Vector2(x_offset, -7 + y_offset)
	slot.add_child(art)
	if centered:
		var half_width := art.size.x * 0.5
		art.anchor_left = 0.5
		art.anchor_right = 0.5
		art.offset_left = x_offset - half_width
		art.offset_right = x_offset + half_width
	return row

func _rule(parent: Node) -> void:
	var rule := HSeparator.new()
	var style := StyleBoxLine.new()
	style.color = Color("344c53")
	style.thickness = 1
	rule.add_theme_stylebox_override("separator", style)
	parent.add_child(rule)

func _button(parent: Node, caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 40
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button

func _storage_theme() -> Theme:
	var result := _theme()
	var font := preload("res://scripts/ui/ui_fonts.gd").sans()
	result.default_font = font
	result.default_font_size = 15
	for type_name in ["Button", "OptionButton", "LineEdit"]:
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			var color := Color("142532")
			if state == "hover":
				color = Color("213c49")
			elif state in ["pressed", "hover_pressed"]:
				color = Color("24525c")
			elif state == "disabled":
				color = Color("111e28")
			elif state == "focus":
				color = Color(0, 0, 0, 0)
			var style := _box(color, Color.TRANSPARENT, 5, 0)
			style.set_border_width_all(0)
			style.content_margin_left = 10
			style.content_margin_right = 10
			style.content_margin_top = 3
			style.content_margin_bottom = 3
			if type_name == "LineEdit":
				style.set_corner_radius_all(16)
				style.content_margin_left = 14
			result.set_stylebox(state, type_name, style)
	result.set_constant("arrow_margin", "OptionButton", 6)
	result.set_font_size("font_size", "PopupMenu", 15)
	return result

func _compact_button(parent: Node, caption: String, height: float = 28) -> Button:
	var button := _button(parent, caption)
	button.custom_minimum_size.y = height
	return button

func _build_sidebar(board: BoardLayout) -> void:
	var left_column := HBoxContainer.new()
	left_column.add_theme_constant_override("separation", 0)
	body.add_child(left_column)
	sidebar = _panel(left_column, "InformationPanel")
	sidebar.add_theme_stylebox_override("panel", _box(Color.TRANSPARENT, Color.TRANSPARENT, 18, 22))
	sidebar.custom_minimum_size = Vector2(SIDEBAR_WIDTH, SIDEBAR_HEIGHT)
	sidebar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	# A non-Control holder keeps the background out of PanelContainer layout.
	var art_layer := Node2D.new()
	art_layer.name = "SidebarBackground"
	sidebar.add_child(art_layer)
	sidebar_art = TextureRect.new()
	sidebar_art.texture = load("res://assets/UI-chuwudai-left-bg.webp")
	sidebar_art.self_modulate.a = 1.0
	var sidebar_fade := ShaderMaterial.new()
	sidebar_fade.shader = preload("res://scripts/map/map_inventory_panel_art.gdshader")
	sidebar_art.material = sidebar_fade
	sidebar_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sidebar_art.stretch_mode = TextureRect.STRETCH_SCALE
	sidebar_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sidebar_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_layer.add_child(sidebar_art)
	sidebar.resized.connect(_layout_sidebar_art)
	var column := _column(sidebar, 18)
	var return_slot := Control.new()
	return_slot.custom_minimum_size.y = 56
	column.add_child(return_slot)
	warehouse_title = TextureRect.new()
	warehouse_title.name = "WarehouseTitleArtwork"
	warehouse_title.texture = load("res://assets/UI-cangchu-left-cangchu.webp")
	warehouse_title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	warehouse_title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	warehouse_title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	warehouse_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warehouse_title.size = sidebar_heading_size()
	warehouse_title.anchor_left = 0.5
	warehouse_title.anchor_right = 0.5
	warehouse_title.position = Vector2(-warehouse_title.size.x * 0.5, -7)
	warehouse_title.hide()
	return_slot.add_child(warehouse_title)
	var return_layer := Node2D.new()
	return_layer.name = "SidebarReturnButton"
	sidebar.add_child(return_layer)
	return_button = BattleActionButton.new()
	sidebar_return_rule = build_sidebar_footer(return_layer, sidebar, return_button)
	return_button.pressed.connect(func(): close_requested.emit())
	warehouse_sidebar = preload("res://scripts/map/map_warehouse_sidebar.gd").new()
	warehouse_sidebar.hide()
	column.add_child(warehouse_sidebar)
	warehouse_sidebar.undo_requested.connect(func(operation_id: int): warehouse_undo_requested.emit(operation_id))
	var gap := Control.new()
	_equipment_sections.append(gap)
	gap.custom_minimum_size.y = 90
	column.add_child(gap)
	faction_slot = Control.new()
	faction_slot.name = "FactionReserved"
	_equipment_sections.append(faction_slot)
	faction_slot.custom_minimum_size.y = 40
	column.add_child(faction_slot)
	var faction := _heading(faction_slot, config.faction_caption)
	faction.add_theme_color_override("font_color", Color("fff0bd"))
	faction.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Keep the sidebar heading centered and reserve room for its taller artwork.
	var attribute_center := VBoxContainer.new()
	attribute_center.name = "AttributeContentCenter"
	_equipment_sections.append(attribute_center)
	attribute_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sidebar.add_child(attribute_center)
	var attributes := _column(attribute_center, 9)
	attributes.name = "AttributeContentGroup"
	attributes.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	attributes.custom_minimum_size.x = 164
	var attribute_heading := _art_heading(attributes, "res://assets/UI-chuwudai-left-shuxingjiacheng.webp", "AttributesTitleArtwork", 0.0, true)
	# Move the following content up 23px while retaining the heading artwork position.
	attribute_heading.custom_minimum_size.y = 45
	var attribute_art := attribute_heading.find_child("AttributesTitleArtwork", true, false) as TextureRect
	# These four headings share a source canvas; preserve its alpha margins.
	attribute_art.texture = load("res://assets/UI-chuwudai-left-shuxingjiacheng.webp")
	attribute_art.offset_left = -98
	attribute_art.offset_right = 98
	attribute_art.offset_bottom = attribute_art.offset_top + 196.0 * attribute_art.texture.get_height() / attribute_art.texture.get_width()
	var details_margin := MarginContainer.new()
	details_margin.add_theme_constant_override("margin_top", 12)
	attributes.add_child(details_margin)
	var details := _column(details_margin, 9)
	var kai := preload("res://scripts/ui/ui_fonts.gd").kaiti()
	var properties := Control.new()
	properties.name = "BoardResourceBonuses"
	properties.custom_minimum_size = Vector2(164, (1440.0 + EXTRA_STATUS_PITCH) * STATUS_ART_SCALE)
	details.add_child(properties)
	# Repeat one interior stretch and keep both rounded ends at the original scale.
	var status_art := Control.new()
	status_art.name = "AttributeBackground"
	status_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	properties.add_child(status_art)
	const CUT := 736.5
	for region: Rect2 in [Rect2(0,0,1019,CUT),Rect2(0,CUT-EXTRA_STATUS_PITCH,1019,1440-CUT+EXTRA_STATUS_PITCH)]:
		var texture := AtlasTexture.new()
		texture.atlas = preload("res://assets/UI-chuwudai-left-7zhuangtai.webp")
		texture.region = region
		var section := TextureRect.new()
		section.texture = texture
		section.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		section.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		section.mouse_filter = Control.MOUSE_FILTER_IGNORE
		section.size = region.size * STATUS_ART_SCALE
		if region.position.y > 0: section.position.y = CUT * STATUS_ART_SCALE
		status_art.add_child(section)
	armor_indicator = ArmorIndicator.new()
	properties.add_child(armor_indicator)
	var keys := ["hp", "stamina", "spirit"]
	var captions := ["气血", "体力", "灵力"]
	var icons := ["health", "stamina", "spirit"]
	for index in keys.size():
		var source: Texture2D = load("res://assets/UI-player-status-%s.webp" % icons[index])
		var icon_texture: Texture2D = source
		if keys[index] == "hp":
			var health_region_size := source.get_size() / BOARD_HEALTH_ICON_SCALE
			var health_atlas := AtlasTexture.new()
			health_atlas.atlas = source
			health_atlas.region = Rect2((source.get_size() - health_region_size) * 0.5, health_region_size)
			icon_texture = health_atlas
		board_bonus_values[keys[index]] = _attribute_row(properties, keys[index], captions[index], icon_texture, RESOURCE_MEANINGS[keys[index]], "+%d" % board.resource_bonus(keys[index]), kai, true)
	cultivation_bonus_value = _attribute_row(properties, "cultivation", "修为", load("res://assets/UI-player-status-level.webp"), "修为收益的额外加成，住宿加成也适用于战斗胜利修为。", "+0%", kai, true)
	experience_bonus_value = _attribute_row(properties, "experience", "历练", load("res://assets/UI-player-status-exp.webp"), "历练收益的额外加成。", "+0%", kai, true)
	var buffs: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_buffs.json"))
	for buff: Dictionary in buffs:
		if buff.id not in ["armor", "shield"]: continue
		buff_bonus_values[buff.id] = _attribute_row(properties, buff.id, buff.name, load(buff.icon_path), buff.description, "+0", kai)
	properties.resized.connect(_layout_attribute_rows.bind(properties, status_art))
	_layout_attribute_rows(properties, status_art)
	var bottom_rule := TextureRect.new()
	bottom_rule.name = "AttributeBottomRule"
	bottom_rule.texture = BattleActionButton.trimmed_art("res://assets/UI-chuwudai-left-fengexian.webp")
	bottom_rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bottom_rule.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bottom_rule.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bottom_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rule_slot := Control.new()
	rule_slot.custom_minimum_size.y = 12
	rule_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_child(rule_slot)
	rule_slot.add_child(bottom_rule)
	bottom_rule.size = bottom_rule.texture.get_size() * (164.0 * 1.1 / bottom_rule.texture.get_width())
	bottom_rule.position = Vector2((164 - bottom_rule.size.x) * 0.5, (12 - bottom_rule.size.y) * 0.5)
	# Preserve the remaining heading/resource rows' positions after removing 7 buffs.
	var removed_rows_space := Control.new()
	removed_rows_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	removed_rows_space.custom_minimum_size.y = 7 * 42 + 1 - bottom_rule.get_combined_minimum_size().y - 9 - EXTRA_STATUS_PITCH * STATUS_ART_SCALE
	details.add_child(removed_rows_space)
	# Reuse the reserved space so the existing attribute rows do not move.
	var quick_heading := _art_heading(removed_rows_space, "res://assets/UI-title-kuaijiezhenxing.webp", "QuickFormationTitleArtwork", 0.0, true)
	quick_heading.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	quick_heading.offset_top = 7
	quick_heading.offset_bottom = 43
	var quick_art := quick_heading.find_child("QuickFormationTitleArtwork", true, false) as TextureRect
	quick_art.pivot_offset = quick_art.size * 0.5
	quick_art.scale = Vector2.ONE * 1.1
	var formation_layer := Node2D.new()
	formation_layer.name = "SidebarFormationLayer"
	sidebar.add_child(formation_layer)
	sidebar_formations = preload("res://scripts/map/map_inventory_sidebar_formations.gd").new()
	sidebar_formations.name = "SidebarFormations"
	formation_layer.add_child(sidebar_formations)
	_equipment_sections.append(sidebar_formations)
	sidebar_formations.configure(loadout, config.formation_icons)
	sidebar_formations.new_formation_requested.connect(_open_formation_dialog)
	sidebar_formations.action_requested.connect(_sidebar_formation_action)
	quick_art.item_rect_changed.connect(_layout_sidebar_formations, CONNECT_DEFERRED)
	_add_panel_border(sidebar, 18.0, 2.0)
	sidebar.move_child(return_layer, -1)
	_layout_sidebar_art()
	_layout_sidebar_formations.call_deferred()

func _layout_sidebar_formations() -> void:
	if sidebar_formations == null or not warehouse_id.is_empty():
		return
	var quick_art := sidebar.find_child("QuickFormationTitleArtwork", true, false) as TextureRect
	var inverse := sidebar.get_global_transform().affine_inverse()
	var top := (inverse * quick_art.get_global_rect().end).y + 8
	sidebar_formations.position = Vector2(0, top)
	sidebar_formations.size = Vector2(sidebar.size.x, maxf(0, sidebar_return_rule.position.y - top))
	sidebar_formations._layout()

func _layout_attribute_rows(properties: Control, art: Control) -> void:
	art.size = Vector2(196, (1440 + EXTRA_STATUS_PITCH) * STATUS_ART_SCALE)
	art.position = Vector2((properties.size.x - art.size.x) * 0.5, 0)
	armor_indicator.size = Vector2(properties.size.x,armor_indicator.custom_minimum_size.y)
	armor_indicator.position.y = 175.5 * STATUS_ART_SCALE - armor_indicator.size.y * 0.5
	# Original seven centers move down by exactly one pitch.
	var centers := [175.5, 362.5, 549.5, 736.5, 924.0, 1111.5, 1298.5]
	var index := 0
	for child in properties.get_children():
		if not child is HBoxContainer:
			continue
		var row := child as HBoxContainer
		row.size = Vector2(properties.size.x, row.get_combined_minimum_size().y)
		row.position = Vector2(0, (centers[index] + EXTRA_STATUS_PITCH) * STATUS_ART_SCALE - row.size.y * 0.5)
		index += 1

func _attribute_row(parent: Control, key: String, caption_text: String, texture: Texture2D, meaning: String, amount: String, font: Font, is_resource := false) -> Label:
	var row := HBoxContainer.new()
	row.name = ("ResourceBonus_" if is_resource else "BuffBonus_") + key
	row.add_theme_constant_override("separation", 7)
	parent.add_child(row)
	# Keep the original column widths; move their contents without changing layout.
	var label_slot := Control.new()
	label_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label_slot)
	var label_group := AttributeLabel.new()
	label_group.name = "AttributeLabel_" + key
	label_group.attribute_name = caption_text
	label_group.meaning = meaning
	label_group.tooltip_text = meaning
	if key == "cultivation": cultivation_bonus_label = label_group
	label_slot.add_child(label_group)
	label_group.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label_group.offset_left = 5
	label_group.offset_right = 5
	var icon := TextureRect.new()
	icon.name = ("BoardBonusIcon_" if is_resource else "BuffIcon_") + key
	icon.texture = texture
	icon.custom_minimum_size = Vector2(27, 27)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label_group.add_child(icon)
	var caption := _label(label_group, caption_text, 22, ATTRIBUTE_TEXT_COLOR)
	caption.name = "AttributeCaption"
	caption.add_theme_font_override("font", font)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value_slot := Control.new()
	value_slot.custom_minimum_size.x = 44
	value_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(value_slot)
	var value := _label(value_slot, amount, 20, ATTRIBUTE_TEXT_COLOR)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	value.offset_left = -10
	value.offset_right = -10
	# Original rows resolve to33px with the inherited value font after tree entry.
	row.custom_minimum_size.y = maxf(33, maxf(caption.get_combined_minimum_size().y, value.get_combined_minimum_size().y))
	return value

func _refresh_buff_bonuses() -> void:
	if armor_indicator != null:
		if loadout != null:
			var kind := ArmorSelection.select(loadout.inventory.get_instances(),loadout.registry)
			armor_indicator.update_type(kind,loadout.inventory,loadout.registry)
		else:
			armor_indicator.update_type("无甲",null,null)
	if experience_bonus_value!=null:
		var bonus := MapLoadoutState.Achievements.bonuses(loadout.achievements) if loadout!=null else {}
		_set_bonus(experience_bonus_value, float(bonus.get("experience_bp",0))/100.0, "%")
	if cultivation_bonus_value!=null:
		var percent := loadout.cultivation_bonus_percent() if loadout!=null else 0
		_set_bonus(cultivation_bonus_value, percent, "%")
		if cultivation_bonus_label != null:
			var base_meaning := "修为收益的额外加成，住宿加成也适用于战斗胜利修为。"
			var days := loadout.cultivation_bonus_days() if loadout != null else 0
			if days > 0:
				base_meaning += "\n当前客栈住宿加成：+%d%%（剩余%d天）。" % [int(loadout.lodging_bonus.get("percent", 0)), days]
			cultivation_bonus_label.meaning = base_meaning
			cultivation_bonus_label.tooltip_text = base_meaning
	var rank := {}
	var board := loadout.board if loadout != null else _bonus_board
	for key in board_bonus_values:
		_set_bonus(board_bonus_values[key], board.resource_bonus(key))
	if loadout != null:
		if _bonus_player != null:
			rank = loadout.registry.get_cultivation(_bonus_player.cultivation_rank_id)
	var totals := loadout.buff_bonus_totals(rank) if loadout != null else BuffBonuses.sum_sources(rank, board.buff_bonuses if board != null else {}, [])
	for key in buff_bonus_values:
		_set_bonus(buff_bonus_values[key], totals[key])

func _set_bonus(label: Label, value: float, suffix := "") -> void:
	label.text = "+" + EffectSystem.number_text(value) + suffix
	label.add_theme_color_override("font_color", Color("a1a8ae") if is_zero_approx(value) else Color("fff5c9"))

func _layout_sidebar_art() -> void:
	if sidebar_art == null or sidebar_art.texture == null:
		return
	# Crop the original landscape at the bottom rim without rescaling the mountains.
	sidebar_art.size = Vector2(sidebar.size.x, BODY_HEIGHT)
	sidebar_art.position = Vector2.ZERO
	_layout_panel_art(sidebar_art, sidebar, 18.0)
	_layout_sidebar_formations.call_deferred()

static func sidebar_heading_size() -> Vector2:
	var reference := load("res://assets/UI-chuwudai-left-shuxingjiacheng.webp") as Texture2D
	return Vector2(196, 196.0 * reference.get_height() / reference.get_width())

static func build_sidebar_footer(parent: Node, panel: Control, button: BattleActionButton) -> TextureRect:
	var rule := TextureRect.new()
	rule.name = "SidebarReturnRule"
	rule.texture = BattleActionButton.trimmed_art("res://assets/UI-chuwudai-left-fengexian.webp")
	rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rule.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.z_index = 2
	parent.add_child(rule)
	rule.size = rule.texture.get_size() * (164.0 * 1.1 / rule.texture.get_width())
	button.name = "ReturnToMap"
	button.configure("res://assets/UI-chuwudai-button-return.webp", Vector2(0, 56))
	parent.add_child(button)
	button.size = Vector2(164 * 1.44, 56 * 1.2)
	# Wider task and technique panels share the bag's button axis.
	button.position.x = (SIDEBAR_WIDTH - button.size.x) * 0.5
	# The visible gold stroke ends at row 285, before the dark lip and padding.
	button.position.y = BODY_HEIGHT - 1.0 - button.size.y * 285.0 / 324.0
	var place := func():
		rule.position = Vector2(panel.size.x * 0.5, panel.size.y - BOARD_PANEL_BORDER_WIDTH * 0.5) - rule.size * 0.5
	panel.resized.connect(place)
	place.call()
	return rule

func _layout_panel_art(art: TextureRect, panel: Control, radius: float) -> void:
	var material := art.material as ShaderMaterial
	material.set_shader_parameter("panel_size", panel.size)
	material.set_shader_parameter("art_size", art.size)
	material.set_shader_parameter("art_position", art.position)
	material.set_shader_parameter("corner_radius", radius)
	if art.texture is AtlasTexture:
		var atlas := art.texture as AtlasTexture
		material.set_shader_parameter("uv_origin", atlas.region.position / atlas.atlas.get_size())
		material.set_shader_parameter("uv_size", atlas.region.size / atlas.atlas.get_size())

func _build_board(parent: Node, board: BoardLayout) -> void:
	board_panel = _panel(parent, "BoardPanel")
	var panel_source: Texture2D = load("res://assets/inv-bg-2.webp")
	var inset := Vector2.ONE * BOARD_BACKGROUND_BORDER_INSET
	var base_region_size := panel_source.get_size() - inset * 2.0
	var top_reference_region_size := base_region_size / BOARD_BACKGROUND_TOP_REFERENCE_SCALE
	var scaled_region_size := base_region_size / BOARD_BACKGROUND_CONTENT_SCALE
	var scaled_region_position := Vector2(
		(panel_source.get_size().x - scaled_region_size.x) * 0.5,
		(panel_source.get_size().y - top_reference_region_size.y) * 0.5
	)
	var panel_texture := AtlasTexture.new()
	panel_texture.atlas = panel_source
	# The authored image includes its own gold picture frame. Crop to the inner
	# artwork. Keep the established top sample fixed while enlarging the current
	# background by1%, horizontally centered and without exposing a dark border.
	panel_texture.region = Rect2(scaled_region_position, scaled_region_size)
	var panel_style := _box(Color.TRANSPARENT, Color.TRANSPARENT, int(BOARD_PANEL_RADIUS), 22)
	panel_style.set_border_width_all(0)
	board_panel.add_theme_stylebox_override("panel", panel_style)
	_add_panel_border(board_panel, BOARD_PANEL_RADIUS, BOARD_PANEL_BORDER_WIDTH)
	# Keep the backing as a separate layer below the heading and interactive bag.
	var backdrop_layer := Node2D.new()
	backdrop_layer.name = "BoardBackdropLayer"
	board_panel.add_child(backdrop_layer)
	var backdrop := TextureRect.new()
	backdrop.name = "BoardPanelBackground"
	backdrop.texture = panel_texture
	backdrop.self_modulate.a = 1.0
	var backdrop_mask := ShaderMaterial.new()
	backdrop_mask.shader = preload("res://scripts/map/map_inventory_panel_art.gdshader")
	backdrop.material = backdrop_mask
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop_layer.add_child(backdrop)
	board_panel.resized.connect(func():
		backdrop.position = Vector2(
			-BOARD_BACKGROUND_LEFT_EXTENSION + BOARD_BACKGROUND_X_SHIFT - BOARD_BACKGROUND_HORIZONTAL_EXTENSION,
			0
		)
		backdrop.size = board_panel.size + Vector2(
			BOARD_BACKGROUND_LEFT_EXTENSION + BOARD_BACKGROUND_HORIZONTAL_EXTENSION * 2.0,
			BOARD_BACKGROUND_BOTTOM_EXTENSION
		)
		# Lock the authored vertical line after translation, not the image center.
		var pivot_uv := Vector2((BOARD_BACKGROUND_LINE_SOURCE_X - scaled_region_position.x) / scaled_region_size.x, 0.5)
		backdrop.position -= backdrop.size * pivot_uv * (BOARD_BACKGROUND_ZOOM - 1.0)
		backdrop.size *= BOARD_BACKGROUND_ZOOM
		_layout_panel_art(backdrop, board_panel, BOARD_PANEL_RADIUS)
	)
	board_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_panel.custom_minimum_size.y = BODY_HEIGHT
	var column := _column(board_panel, 10)
	_equipment_sections.append(column)
	var row := HBoxContainer.new()
	row.name = "SectionHeading"
	row.custom_minimum_size.y = 36
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var title_slot := Control.new()
	title_slot.name = "BoardTitleSlot"
	title_slot.custom_minimum_size.x = 160
	title_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(title_slot)
	var title_art := TextureRect.new()
	title_art.name = "BoardTitleArtwork"
	title_art.texture = BattleActionButton.trimmed_art("res://assets/UI-title-zhenpan.webp")
	title_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	title_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_art.size = title_art.texture.get_size() * (50.0 / title_art.texture.get_height())
	title_art.position = Vector2(-10, -7)
	title_slot.add_child(title_art)
	var capacity_row := Control.new()
	capacity_row.name = "BoardCapacity"
	capacity_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(capacity_row)
	board_capacity = BoardCapacityArtwork.new()
	board_capacity.number_offset = Vector2(-3,0)
	board_capacity.size = board_capacity.texture.get_size() * (title_art.size.y / board_capacity.texture.get_height())
	board_capacity.position.y = title_art.position.y
	capacity_row.custom_minimum_size.x = board_capacity.size.x
	capacity_row.add_child(board_capacity)
	_board_total_cells = board.grid_size.x * board.grid_size.y
	_refresh_board_capacity()
	board_art = TextureRect.new()
	if loadout != null:
		board_art.free()
		loadout_board = MapLoadoutBoard.new()
		loadout_board.configure(loadout)
		board_art = loadout_board
	board_art.name = "BoardArtwork"
	if loadout == null: board_art.texture = load(board.texture_path)
	board_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	board_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	board_art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_art.mouse_filter = Control.MOUSE_FILTER_STOP if loadout != null else Control.MOUSE_FILTER_IGNORE
	var art_slot := Control.new()
	art_slot.name = "BoardArtSlot"
	art_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(art_slot)
	if loadout_board != null:
		board_effects = BoardEffects.new()
		art_slot.add_child(board_effects)
	art_slot.add_child(board_art)
	art_slot.resized.connect(_layout_board_art.bind(art_slot, board))
	if loadout != null:
		loadout.changed.connect(_layout_board_art.bind(art_slot, board))
		board_effects.attach(loadout_board, board_panel, backdrop)
	_layout_board_art.call_deferred(art_slot, board)

func _layout_board_art(slot: Control, initial_board: BoardLayout) -> void:
	if slot.size.x <= 0 or slot.size.y <= 0: return
	var current_board := loadout.board if loadout != null else initial_board
	var factor := float(config.get("board_display_scales", {}).get(current_board.id, 1.0))
	# Preserve the previous square panel's art size before applying the requested
	# per-board reduction; the extra panel height only adds centered breathing room.
	var previous_size := slot.size - Vector2(0, board_panel.size.y - MIDDLE_WIDTH)
	board_art.size = previous_size * factor
	var texture := load(current_board.texture_path) as Texture2D
	var visible := Rect2(MapItemArtwork.TextureMetrics.inspect(texture).visible_rect)
	var panel_center := slot.get_global_transform().affine_inverse() * board_panel.get_global_rect().get_center()
	board_art.position = panel_center - current_board.source_to_view(visible.get_center(), board_art.size)
	board_art.position.x += float(config.get("board_display_x_offsets", {}).get(current_board.id, 0.0))
	if board_effects != null: board_effects.aligned()
	if is_instance_valid(_formation_preview):
		_formation_preview.position = board_art.position
		_formation_preview.size = board_art.size

func _add_panel_border(panel: PanelContainer, radius: float, line_width: float = MAIN_PANEL_BORDER_WIDTH) -> void:
	var fill := panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	fill.set_border_width_all(0)
	fill.corner_detail = 16
	fill.anti_aliasing = true
	panel.add_theme_stylebox_override("panel", fill)
	# Analytic coverage avoids segmented Line2D joins along subpixel-width curves.
	# A Node2D keeps this overlay out of PanelContainer's content layout.
	var rim_layer := Node2D.new()
	rim_layer.z_index = 1
	panel.add_child(rim_layer)
	var rim := ColorRect.new()
	rim.name = str(panel.name) + "Border"
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/map/map_panel_border.gdshader")
	paint.set_shader_parameter("corner_radius", radius)
	paint.set_shader_parameter("line_width", line_width)
	paint.set_shader_parameter("line_color", MAIN_PANEL_BORDER_COLOR)
	rim.material = paint
	rim_layer.add_child(rim)
	panel.resized.connect(_layout_panel_border.bind(panel, rim))
	_layout_panel_border(panel, rim)

func _layout_panel_border(panel: Control, rim: ColorRect) -> void:
	rim.position = -Vector2.ONE * 2.0
	rim.size = panel.size + Vector2.ONE * 4.0
	(rim.material as ShaderMaterial).set_shader_parameter("panel_size", panel.size)

func _refresh_board_capacity() -> void:
	if loadout != null: _board_total_cells = loadout.board.grid_size.x * loadout.board.grid_size.y
	var occupied := loadout.inventory.occupied_cells() if loadout != null else 0
	board_capacity.set_capacity(occupied, _board_total_cells)
	board_capacity.tooltip_text = loadout.inventory.quality_summary() if loadout != null else ""
	board_capacity.mouse_filter = Control.MOUSE_FILTER_PASS if not board_capacity.tooltip_text.is_empty() else Control.MOUSE_FILTER_IGNORE

func _build_formations(parent: Node) -> void:
	formation_panel = _panel(parent, "FormationPanel")
	formation_panel.custom_minimum_size.y = FORMATION_HEIGHT
	var formation_style := _box(Color.TRANSPARENT, Color.TRANSPARENT, int(BOARD_PANEL_RADIUS), 14)
	formation_style.set_border_width_all(0)
	formation_panel.add_theme_stylebox_override("panel", formation_style)
	_add_panel_border(formation_panel, BOARD_PANEL_RADIUS)
	formation_scroll = ScrollContainer.new()
	formation_scroll.name = "FormationScroll"
	formation_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	formation_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	formation_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	formation_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	formation_panel.add_child(formation_scroll)
	formation_scroll.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			formation_scroll.scroll_horizontal += -106 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 106
			formation_scroll.accept_event()
	)
	var card_center := CenterContainer.new()
	card_center.name = "FormationCardCenter"
	card_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	formation_scroll.add_child(card_center)
	formation_cards = HBoxContainer.new()
	formation_cards.name = "FormationCards"
	formation_cards.add_theme_constant_override("separation", 14)
	formation_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	formation_cards.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card_center.add_child(formation_cards)
	_refresh_formations()

func _refresh_formations() -> void:
	for child in formation_cards.get_children():
		formation_cards.remove_child(child)
		child.queue_free()
	if loadout != null:
		for entry: Dictionary in loadout.formations:
			var card := _formation_card(formation_cards, entry.name, entry.icon)
			card.name = "Formation_" + entry.id
			card.set_meta("formation_id", entry.id)
			card.tooltip_text = "点击恢复已保存的道具布局；悬停3秒可修改。阵型较多时可用滚轮浏览。"
			preload("res://scripts/ui/simple_tooltip.gd").apply(card)
			card.pressed.connect(_apply_formation.bind(entry.id))
			card.enable_edit()
			card.edit_requested.connect(_open_formation_dialog.bind(entry.id))
	custom_formation_card = _formation_card(formation_cards, "阵型记录", "", true)
	custom_formation_card.name = "AddFormation"
	custom_formation_card.disabled = loadout == null
	custom_formation_card.tooltip_text = "将当前行囊中的道具和格位保存为新阵型。"
	preload("res://scripts/ui/simple_tooltip.gd").apply(custom_formation_card)
	custom_formation_card.pressed.connect(_open_formation_dialog)

func _formation_card(parent: Node, caption: String, icon_path: String, add_card: bool = false) -> Button:
	var card := preload("res://scripts/map/map_formation_card.gd").new()
	card.custom_minimum_size = FORMATION_CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty_style := StyleBoxEmpty.new()
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		card.add_theme_stylebox_override(style_name, empty_style)
	parent.add_child(card)
	_populate_formation_card(card, caption, icon_path, add_card)
	return card

func _populate_formation_card(card: Button, caption: String, icon_path: String, add_card: bool = false) -> void:
	# Saved formation icons are legacy type keys; resolve the current artwork.
	for option: Dictionary in config.get("formation_icons", []):
		if option.icon == icon_path:
			icon_path = option.get("sidebar_icon", "")
			break
	for child in card.get_children():
		child.free()
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 0)
	card.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 7
	content.offset_top = 7
	content.offset_right = -7
	content.offset_bottom = -3
	var icon_slot := CenterContainer.new()
	icon_slot.name = "FormationIconSlot"
	icon_slot.custom_minimum_size = FORMATION_ICON_SIZE
	icon_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon_slot)
	# The former add-card artwork is retired; live creation uses the sidebar.
	if not add_card and not icon_path.is_empty() and ResourceLoader.exists(icon_path, "Texture2D"):
		var icon := TextureRect.new()
		icon.name = "FormationIcon"
		icon.texture = load(icon_path)
		icon.custom_minimum_size = FORMATION_ICON_SIZE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_slot.add_child(icon)
	if add_card:
		var record_caption := VBoxContainer.new()
		record_caption.name = "FormationRecordCaption"
		record_caption.custom_minimum_size.y = 50
		record_caption.size_flags_vertical = Control.SIZE_EXPAND_FILL
		record_caption.alignment = BoxContainer.ALIGNMENT_CENTER
		record_caption.add_theme_constant_override("separation", -5)
		record_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(record_caption)
		var plus := Label.new()
		plus.name = "FormationAddMark"
		plus.text = "+"
		plus.custom_minimum_size.y = 25
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plus.add_theme_font_size_override("font_size", 22)
		plus.add_theme_color_override("font_color", SECTION_TITLE_COLOR)
		var plus_base := preload("res://scripts/ui/ui_fonts.gd").sans()
		var plus_font := FontVariation.new()
		plus_font.base_font = plus_base
		plus_font.variation_embolden = 1.5
		plus.add_theme_font_override("font", plus_font)
		record_caption.add_child(plus)
		var record_name := _formation_name_label(record_caption, caption, SECTION_TITLE_COLOR)
		record_name.custom_minimum_size.y = 25
	else:
		var formation_name := _formation_name_label(content, caption, Color("e7dcc0"))
		formation_name.custom_minimum_size.y = 50

func _formation_name_label(parent: Node, caption: String, color: Color) -> Label:
	var name_label := Label.new()
	name_label.name = "FormationName"
	name_label.text = caption
	name_label.custom_minimum_size.y = 54
	name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	name_label.max_lines_visible = 2
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.add_theme_constant_override("line_spacing", -6)
	name_label.add_theme_color_override("font_color", color)
	parent.add_child(name_label)
	return name_label

func _build_formation_dialog() -> void:
	var dialog := preload("res://scripts/map/map_formation_create_dialog.gd").new()
	add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.configure(config)
	formation_dialog = dialog
	formation_dialog.hide()
	formation_icon_buttons = dialog.choices
	_formation_dialog_options = dialog.options
	formation_name_input = dialog.name_input
	formation_create_button = dialog.save_button
	formation_cancel_button = dialog.cancel_button
	formation_replace_layout = dialog.replace_layout
	formation_message = dialog.message
	for index in formation_icon_buttons.size():
		formation_icon_buttons[index].pressed.connect(_select_formation_icon.bind(index))
	formation_name_input.text_changed.connect(func(_value: String): _update_formation_create_enabled())
	formation_name_input.text_submitted.connect(func(_value: String): _create_custom_formation())
	formation_create_button.pressed.connect(_create_custom_formation)
	formation_cancel_button.pressed.connect(_close_formation_dialog)
	_select_formation_icon(0)
	_update_formation_create_enabled()

func _formation_icon_choice(parent: Node, caption: String, icon_path: String) -> Button:
	var choice := Button.new()
	choice.toggle_mode = true
	choice.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	choice.focus_mode = Control.FOCUS_NONE
	choice.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	choice.custom_minimum_size = Vector2(124, 130)
	var normal := _box(Color("0c1217d9"), Color("3c484d"), 12, 0)
	var hover := _box(Color("152229ed"), Color("7c8370"), 12, 0)
	var pressed := _box(Color("33211ced"), Color("c47d5f"), 12, 0)
	choice.add_theme_stylebox_override("normal", normal)
	choice.add_theme_stylebox_override("hover", hover)
	choice.add_theme_stylebox_override("pressed", pressed)
	choice.add_theme_stylebox_override("hover_pressed", pressed)
	choice.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(choice)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 2)
	choice.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 8
	content.offset_top = 8
	content.offset_right = -8
	content.offset_bottom = -8
	var icon_slot := CenterContainer.new()
	icon_slot.name = "FormationChoiceIconSlot"
	icon_slot.custom_minimum_size = Vector2(82, 82)
	icon_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon_slot)
	var icon := TextureRect.new()
	icon.name = "FormationChoiceIcon"
	icon.texture = load(icon_path)
	icon.custom_minimum_size = Vector2(82, 82)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_slot.add_child(icon)
	var label := Label.new()
	label.text = caption
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color("e1d5b8"))
	content.add_child(label)
	return choice

func _select_formation_icon(index: int) -> void:
	if formation_icon_buttons.is_empty():
		_selected_formation_icon = -1
		return
	_selected_formation_icon = -1 if index < 0 else clampi(index, 0, formation_icon_buttons.size() - 1)
	for button_index in formation_icon_buttons.size():
		formation_icon_buttons[button_index].button_pressed = button_index == _selected_formation_icon
	_update_formation_create_enabled()

func _open_formation_dialog(id: String = "") -> void:
	if loadout == null:
		return
	_restore_formation_view()
	cancel_item_drag()
	ItemTooltipHost.for_control(self).dismiss()
	if formation_dialog == null:
		_build_formation_dialog()
	if formation_cards != null:
		for card in formation_cards.get_children():
			if card.has_method("_reset_edit_hover"):
				card._reset_edit_hover()
	_editing_formation_id = id
	formation_dialog.title_label.text = "新建阵型" if id.is_empty() else "阵型配置"
	formation_dialog.description_label.text = "将当前阵盘配置保存为快捷阵型" if id.is_empty() else "修改所选阵型的名称与类型"
	formation_name_input.text = ""
	formation_replace_layout.visible = not id.is_empty()
	formation_dialog.save_note.visible = id.is_empty()
	formation_replace_layout.text = "按当前阵盘的道具和格位保存" if id.is_empty() else "用当前阵盘布局更新已保存的道具记录"
	formation_replace_layout.button_pressed = id.is_empty()
	formation_message.text = ""
	formation_message.visible = false
	_select_formation_icon(0)
	if not id.is_empty():
		var entry := loadout.find_formation(id)
		if entry.is_empty():
			return
		formation_name_input.text = entry.name
		_select_formation_icon(-1)
		var matched := -1
		for index in _formation_dialog_options.size():
			if _formation_dialog_options[index].icon == entry.icon:
				matched = index
				break
		if matched < 0:
			var expected_sidebar := ""
			for option: Dictionary in config.get("formation_icons", []):
				if option.get("icon", "") == entry.icon:
					expected_sidebar = String(option.get("sidebar_icon", ""))
					break
			if not expected_sidebar.is_empty():
				for index in _formation_dialog_options.size():
					if _formation_dialog_options[index].get("sidebar_icon", "") == expected_sidebar:
						matched = index
						break
		if matched >= 0:
			_select_formation_icon(matched)
	_formation_previous_focus = get_viewport().gui_get_focus_owner()
	formation_dialog.visible = true
	formation_dialog.configure_focus()
	formation_name_input.grab_focus()
	_update_formation_create_enabled()

func _close_formation_dialog() -> void:
	formation_dialog.visible = false
	var previous := _formation_previous_focus
	_formation_previous_focus = null
	if is_instance_valid(previous) and is_ancestor_of(previous) and previous.is_visible_in_tree() and previous.focus_mode != Control.FOCUS_NONE:
		previous.grab_focus()

func _update_formation_create_enabled() -> void:
	if formation_create_button != null:
		formation_create_button.disabled = _selected_formation_icon < 0 or _selected_formation_icon >= _formation_dialog_options.size() or formation_name_input == null or formation_name_input.text.strip_edges().is_empty()

func _create_custom_formation() -> void:
	if formation_create_button.disabled:
		return
	var option: Dictionary = _formation_dialog_options[_selected_formation_icon]
	var before := loadout.formations.duplicate(true)
	var error := loadout.save_formation(
		formation_name_input.text.strip_edges(),
		option.icon,
		_editing_formation_id,
		formation_replace_layout.button_pressed,
		formation_replace_layout.button_pressed
	)
	if error.is_empty():
		error = _persist_formation_records(before)
	if not error.is_empty():
		formation_message.text = error
		formation_message.visible = true
		return
	_close_formation_dialog()

func _persist_formation_records(before: Array) -> String:
	if not formation_save_callback.is_valid(): return ""
	var error: String = formation_save_callback.call()
	if not error.is_empty(): loadout.restore_formation_records(before)
	return error

func _persist_formation_change(before: Dictionary) -> String:
	if not formation_save_callback.is_valid():
		return ""
	var error: String = formation_save_callback.call()
	if not error.is_empty():
		loadout.restore(before)
	return error

func _sidebar_formation_action(action: String, id: String) -> void:
	if loadout == null: return
	match action:
		"preview": _preview_formation(id)
		"restore": _restore_formation_view()
		"configure": _open_formation_dialog(id)
		"delete":
			var before := loadout.formations.duplicate(true)
			var error := loadout.delete_formation(id)
			if error.is_empty(): error = _persist_formation_records(before)
			if not error.is_empty():
				sidebar_formations.select_formation(id)
				_show_formation_status(error)

func _show_board_limit(message: String) -> void:
	if not is_visible_in_tree(): return
	_show_formation_status(message)
	get_tree().create_timer(2.5).timeout.connect(func():
		if is_instance_valid(_formation_status) and _formation_status.text == message:
			_formation_status.hide()
	)

func _show_formation_status(text: String) -> void:
	if _formation_status == null:
		_formation_status = Label.new()
		_formation_status.name = "FormationPreviewStatus"
		_formation_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_formation_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_formation_status.add_theme_font_size_override("font_size", 18)
		_formation_status.add_theme_color_override("font_color", GOLD)
		board_art.get_parent().add_child(_formation_status)
		_formation_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		_formation_status.offset_top = 8
		_formation_status.offset_bottom = 40
	_formation_status.text = text
	_formation_status.visible = not text.is_empty()

func _preview_formation(id: String) -> void:
	var entry := loadout.find_formation(id)
	if entry.is_empty(): return
	cancel_item_drag()
	ItemTooltipHost.for_control(self).dismiss()
	_restore_formation_view()
	var preview := preload("res://scripts/map/map_formation_preview.gd").new()
	var error := preview.configure(loadout, entry)
	if not error.is_empty():
		preview.free()
		_show_formation_status(error)
		return
	preview.name = "SavedFormationPreview"
	board_art.get_parent().add_child(preview)
	board_art.hide()
	preview.position = board_art.position
	preview.size = board_art.size
	_formation_preview = preview
	sidebar_formations.set_preview_active(true)

func _restore_formation_view() -> void:
	if is_instance_valid(_formation_preview):
		ItemTooltipHost.for_control(self).dismiss()
		_formation_preview.get_parent().remove_child(_formation_preview)
		_formation_preview.queue_free()
		_formation_preview = null
	if board_art != null: board_art.show()
	if sidebar_formations != null: sidebar_formations.set_preview_active(false)
	if _formation_status != null: _formation_status.hide()

func _apply_formation(id: String) -> void:
	cancel_item_drag()
	var before := loadout.snapshot()
	var error := loadout.apply_formation(id)
	if error.is_empty():
		error = _persist_formation_change(before)
	if not error.is_empty():
		_open_formation_dialog(id)
		if is_formation_dialog_open():
			formation_message.text = "无法恢复阵型：" + error
			formation_message.visible = true
		else:
			_show_formation_status("无法恢复阵型：" + error)

func is_formation_dialog_open() -> bool:
	return formation_dialog != null and formation_dialog.visible

func close_formation_dialog() -> bool:
	if not is_formation_dialog_open():
		return false
	_close_formation_dialog()
	return true

func _build_storage() -> TextureRect:
	storage_panel = _panel(body, "StoragePanel")
	storage_panel.theme = _storage_theme()
	var storage_style := _box(Color.TRANSPARENT, Color.TRANSPARENT, int(BOARD_PANEL_RADIUS), 14)
	storage_style.set_border_width_all(0)
	storage_style.content_margin_top = 22
	storage_style.content_margin_left = 0
	storage_style.content_margin_right = 0
	storage_panel.add_theme_stylebox_override("panel", storage_style)
	_add_panel_border(storage_panel, BOARD_PANEL_RADIUS, 2.0)
	storage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var background_source: Texture2D = load("res://assets/UI-bg-cangku.webp" if is_warehouse_pane else "res://assets/inv-bg-3.webp")
	var background_texture := AtlasTexture.new()
	background_texture.atlas = background_source
	background_texture.region = STORAGE_BACKGROUND_REGION
	var background_layer := Node2D.new()
	background_layer.name = "StorageBackgroundLayer"
	storage_panel.add_child(background_layer)
	var background := TextureRect.new()
	background.name = "StoragePanelBackground"
	background.texture = background_source if is_warehouse_pane else background_texture
	background.self_modulate.a = 1.0
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background_mask := ShaderMaterial.new()
	background_mask.shader = preload("res://scripts/map/map_inventory_panel_art.gdshader")
	background.material = background_mask
	background_layer.add_child(background)
	storage_panel.resized.connect(func():
		if is_warehouse_pane:
			var factor := maxf(storage_panel.size.x / background_source.get_width(),storage_panel.size.y / background_source.get_height())
			background.size = background_source.get_size() * factor
			background.position = (storage_panel.size - background.size) * 0.5
		else:
			background.size = storage_panel.size * STORAGE_BACKGROUND_SCALE
			background.position = (storage_panel.size - background.size) * 0.5 + Vector2(STORAGE_BACKGROUND_X_SHIFT, STORAGE_BACKGROUND_Y_SHIFT)
		_layout_panel_art(background, storage_panel, BOARD_PANEL_RADIUS)
	)
	# Item well moved up another 3 design px (7 total); toolbar stays put.
	var column := _column(storage_panel, 1)
	var toolbar_margin := MarginContainer.new()
	toolbar_margin.name = "StorageToolbarMargin"
	toolbar_margin.add_theme_constant_override("margin_left", STORAGE_CONTENT_INSET)
	toolbar_margin.add_theme_constant_override("margin_right", STORAGE_CONTENT_INSET)
	column.add_child(toolbar_margin)
	storage_toolbar = _column(toolbar_margin, 6)
	storage_toolbar.name = "StorageToolbar"
	# Three native 2K pixels on the inventory's 1920-wide design canvas.
	storage_heading = _art_heading(storage_toolbar, "res://assets/UI-title-cangku.webp" if is_warehouse_pane else "res://assets/UI-title-chuwudai.webp", "StorageTitleArtwork", -10, false, 0.0 if is_warehouse_pane else -2.25)
	var capacity_slot := Control.new()
	capacity_slot.name = "StorageCapacitySlot"
	capacity_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	storage_heading.add_child(capacity_slot)
	storage_capacity = BoardCapacityArtwork.new()
	storage_capacity.set_art("res://assets/UI-title-rongliang-kucun.webp" if is_warehouse_pane else "res://assets/UI-title-rongliang-chuwudai.webp")
	storage_capacity.number_offset = Vector2(-3,0)
	storage_capacity.preview_capacity = STORAGE_CAPACITY_DISPLAY_PREVIEW
	storage_capacity.font_size_adjustment = -1
	storage_capacity.name = "StorageCapacityArtwork"
	storage_capacity.warn_over_capacity = not is_warehouse_pane
	storage_capacity.mouse_filter = Control.MOUSE_FILTER_PASS
	storage_capacity.tooltip_text = _storage_capacity_tooltip(false)
	storage_capacity.align_storage_heading()
	if not is_warehouse_pane: storage_capacity.position.y -= 4.5
	capacity_slot.custom_minimum_size.x = storage_capacity.size.x
	capacity_slot.add_child(storage_capacity)
	var tabs := HFlowContainer.new()
	tabs.name = "CollectionTabs"
	tabs.add_theme_constant_override("h_separation", 5)
	tabs.add_theme_constant_override("v_separation", 5)
	# Add space only below the heading; preserve the title/capacity positions and
	# all existing gaps between the remaining rows. The item viewport follows.
	var tabs_margin := MarginContainer.new()
	tabs_margin.name = "StorageHeadingBottomGap"
	tabs_margin.add_theme_constant_override("margin_top", 6)
	storage_toolbar.add_child(tabs_margin)
	tabs_margin.add_child(tabs)
	for key: String in catalog.collection_names:
		var button := _compact_button(tabs, catalog.collection_names[key], 32)
		button.name = "CollectionTab_" + key
		if key == "key":
			button.tooltip_text = "查看剧情、任务及探索所用的关键物品。"
			preload("res://scripts/ui/simple_tooltip.gd").apply(button)
		button.add_theme_font_size_override("font_size", 16)
		button.toggle_mode = true
		_style_collection_tab(button)
		button.pressed.connect(func(): catalog.set_filter("collection", key))
		_collections[key] = button
	_rule(storage_toolbar)
	var filters := HFlowContainer.new()
	_category_filters = filters
	filters.name = "CategoryFilters"
	filters.add_theme_constant_override("h_separation", 5)
	filters.add_theme_constant_override("v_separation", 5)
	storage_toolbar.add_child(filters)
	var filter_names := catalog.category_names.duplicate()
	filter_names.merge(catalog.book_elements)
	for key: String in filter_names:
		if key in ["all", "key", "misc"]:
			continue
		var button := _compact_button(filters, filter_names[key], 30)
		button.name = "CategoryTab_" + key
		button.add_theme_font_size_override("font_size", 14)
		button.toggle_mode = true
		_style_category_tab(button)
		button.pressed.connect(func(): catalog.set_filter("category", "all" if catalog.category == key else key))
		_categories[key] = button
	_rule(storage_toolbar)
	_category_rule = storage_toolbar.get_child(-1)
	var sorting := HBoxContainer.new()
	sorting.add_theme_constant_override("separation", 8)
	storage_toolbar.add_child(sorting)
	search_box = preload("res://scripts/map/map_inventory_search.gd").new()
	var search_style := _tab_box(Color("0b1923"),Color("29424f"),7,30)
	search_style.content_margin_right = 9
	search_box.add_theme_stylebox_override("normal",search_style)
	search_box.add_theme_stylebox_override("focus",search_style.duplicate())
	sorting.add_child(search_box)
	search_box.text_changed.connect(func(value: String): catalog.set_filter("search",value))
	pill_function_picker = OptionButton.new()
	pill_function_picker.name = "PillFunctionFilter"
	pill_function_picker.add_item("全部功效")
	for label: String in preload("res://scripts/map/map_alchemy.gd").FUNCTIONS.values(): pill_function_picker.add_item(label)
	_style_category_tab(pill_function_picker)
	sorting.add_child(pill_function_picker)
	pill_function_picker.item_selected.connect(func(index: int): catalog.set_filter("pill_function","" if index==0 else preload("res://scripts/map/map_alchemy.gd").FUNCTIONS.keys()[index-1]))
	quality_picker = OptionButton.new()
	quality_picker.name = "QualityFilter"
	quality_picker.custom_minimum_size = Vector2(80, 30)
	quality_picker.focus_mode = Control.FOCUS_NONE
	_style_category_tab(quality_picker)
	sorting.add_child(quality_picker)
	quality_picker.item_selected.connect(func(index: int): catalog.set_filter("quality", "" if index == 0 else _quality_values[index - 1]))
	level_sort = OptionButton.new()
	level_sort.name = "EnhancementFilter"
	level_sort.custom_minimum_size = Vector2(80,30)
	level_sort.focus_mode = Control.FOCUS_NONE
	_level_values = catalog.enhancement_levels()
	level_sort.add_item("强化")
	for value in _level_values: level_sort.add_item("+%d" % value)
	level_sort.tooltip_text = "筛选物品强化等级"
	preload("res://scripts/ui/simple_tooltip.gd").apply(level_sort)
	_style_category_tab(level_sort)
	sorting.add_child(level_sort)
	level_sort.item_selected.connect(func(index: int): catalog.set_filter("enhancement_level","" if index == 0 else str(_level_values[index-1])))
	order_picker = _compact_button(sorting, "获得时间 ↓", 30)
	order_picker.name = "AcquiredOrder"
	order_picker.custom_minimum_size.x = 128
	order_picker.toggle_mode = true
	order_picker.pressed.connect(func(): catalog.set_newest_first(not catalog.newest_first if catalog.sort_key == "acquired_at" else catalog.newest_first))
	var reset := _compact_button(sorting, "重置筛选", 30)
	reset.add_theme_font_size_override("font_size", 14)
	reset.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	reset.pressed.connect(catalog.reset_filters)
	var well := PanelContainer.new()
	well.name = "StorageItemWell"
	var well_style := _box(Color.TRANSPARENT, Color.TRANSPARENT, 8, 10)
	well_style.content_margin_left = STORAGE_CARD_INSET
	well_style.content_margin_right = STORAGE_CARD_INSET
	well_style.set_border_width_all(0)
	well.add_theme_stylebox_override("panel", well_style)
	well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(well)
	var content_stack := Control.new()
	well.add_child(content_stack)
	var scroll := preload("res://scripts/map/map_inventory_scroll.gd").new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	# Wheel scrolling must not add/remove a scrollbar-width slice from the cards.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	content_stack.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid = InventoryGrid.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", STORAGE_CARD_GAP)
	grid.add_theme_constant_override("v_separation", STORAGE_CARD_ROW_GAP)
	scroll.add_child(grid)
	if art_queue == null:
		art_queue = ArtQueue.new()
		add_child(art_queue)
	grid.sort_children.connect(_queue_visible_rows)
	scroll.resized.connect(_queue_visible_rows)
	scroll.get_v_scroll_bar().value_changed.connect(func(_value: float): _queue_visible_rows())
	visibility_changed.connect(func():
		if is_visible_in_tree():
			_queue_visible_rows()
		elif _art_range.x >= 0:
			_art_range = Vector2i(-1,-1)
			art_queue.prioritize([])
	)
	grid.resized.connect(_size_item_cards)
	scroll.resized.connect(_size_item_cards)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_stack.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	empty_state = _column(center, 14)
	empty_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_title = _label(empty_state, "储物袋空空如也", 20, Color("b4b39c"))
	empty_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_caption = _label(empty_state, "获得的物品会显示在这里", 14, MUTED)
	empty_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not is_warehouse_pane:
		# Prepare the opening collection before constructing any card controls.
		catalog.reset_filters("equipment")
		visibility_changed.connect(func():
			if is_visible_in_tree():
				if not catalog.has_default_filters("equipment"): catalog.reset_filters("equipment")
				scroll.scroll_vertical = 0
		)
	return background

func _queue_visible_rows() -> void:
	if _art_update_queued or not is_visible_in_tree(): return
	_art_update_queued = true
	_update_visible_rows.call_deferred()

func _update_visible_rows() -> void:
	_art_update_queued = false
	if not is_visible_in_tree(): return
	var scroll := grid.get_parent() as ScrollContainer
	var count := grid.get_child_count()
	if count == 0:
		art_queue.prioritize([])
		return
	var pitch := (grid.get_child(0) as Control).size.y + STORAGE_CARD_ROW_GAP
	if pitch <= STORAGE_CARD_ROW_GAP or scroll.size.y <= 0: return
	var first := clampi(floori(scroll.scroll_vertical / pitch)*grid.columns,0,count)
	var end := mini(count,ceili((scroll.scroll_vertical + scroll.size.y)/pitch)*grid.columns)
	if _art_range == Vector2i(first,end): return
	_art_range = Vector2i(first,end)
	# Visible cards first, then one row on either side of the viewport.
	var start_buffer := maxi(0,first-grid.columns)
	var end_buffer := mini(count,end+grid.columns)
	var visible_cards: Array[MapInventoryItemCard] = []
	for span in [Vector2i(first,end_buffer),Vector2i(start_buffer,first)]:
		for index in range(span.x,span.y):
			var card := grid.get_child(index) as MapInventoryItemCard
			if card == null: continue
			if card.canvas == null:
				card.build_face()
				_enable_storage_drop(card)
			visible_cards.append(card)
	art_queue.prioritize(visible_cards)
	if DisplayServer.get_name() == "headless": return
	# Reuse a bounded ring of pages. Count is tied to view height, never inventory size.
	var page_size := JadePage.ROWS * grid.columns
	var first_page := start_buffer / page_size
	var last_page := (end_buffer-1) / page_size
	var slots := maxi(3,last_page-first_page+1)
	for index in range(first_page,last_page+1):
		var slot := index % slots
		while _pages.size() <= slot:
			var page := JadePage.new()
			add_child(page,false,Node.INTERNAL_MODE_BACK)
			_pages.append(page)
		_pages[slot].bind_page(grid,index*page_size,grid.columns)

func _storage_capacity_model() -> MapLoadoutState:
	return loadout

func _storage_capacity_tooltip(over_capacity: bool) -> String:
	if is_warehouse_pane:
		return "仓库容量按物品种类计算，同种物品合计占一格。"
	var base := "同种物品合计占一格，不同强化阶段也算一种。法术和关键物品免占容量，普通功法书占一格。"
	return base + "\n当前已超容，地图移动时无法跑步，请先清理或存入仓库。" if over_capacity else base

func _refresh_storage_capacity() -> void:
	if storage_capacity == null: return
	var model := _storage_capacity_model()
	if model != null:
		if is_warehouse_pane:
			storage_capacity.set_capacity(MapLoadoutState.warehouse_used_slots(model.warehouses.get(warehouse_id, {})),model.warehouse_capacity_limit(warehouse_id))
			storage_capacity.tooltip_text = _storage_capacity_tooltip(false)
		else:
			var used := model.storage_used_slots()
			var limit := model.storage_capacity_limit()
			storage_capacity.set_capacity(used, limit)
			storage_capacity.tooltip_text = _storage_capacity_tooltip(used > limit)
	else:
		var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/storage_capacity.json"))
		var limit := int(rules.get("test_capacity_override", 0))
		var resolved_limit := limit if limit > 0 else int(rules.starting_capacity)
		var used := catalog.bag_used_slots()
		storage_capacity.set_capacity(used, resolved_limit)
		storage_capacity.tooltip_text = _storage_capacity_tooltip(not is_warehouse_pane and used > resolved_limit)

func _refresh() -> void:
	_refresh_storage_capacity()
	if pill_function_picker != null:
		pill_function_picker.visible = catalog.category in ["pill","pill_recipe","blueprint"] or catalog.collection=="blueprint"
		pill_function_picker.select(0 if catalog.pill_function.is_empty() else preload("res://scripts/map/map_alchemy.gd").FUNCTIONS.keys().find(catalog.pill_function)+1)
	for key in _collections:
		_collections[key].text = "%s %d" % [catalog.collection_names[key], catalog.collection_count(key)]
		_collections[key].set_pressed_no_signal(catalog.collection == key)
	for key in _categories:
		_categories[key].visible = key in catalog.subcategories()
		_categories[key].set_pressed_no_signal(catalog.category == key)
	_category_filters.visible = not catalog.subcategories().is_empty()
	_category_rule.visible = _category_filters.visible
	_quality_values = catalog.qualities()
	quality_picker.clear()
	quality_picker.add_item("品质")
	for value in _quality_values:
		quality_picker.add_item(value)
	quality_picker.select(0 if catalog.quality.is_empty() else _quality_values.find(catalog.quality) + 1)
	level_sort.select(0 if catalog.enhancement_filter < 0 else _level_values.find(catalog.enhancement_filter)+1)
	if search_box.text != catalog.search_text: search_box.text = catalog.search_text
	order_picker.set_pressed_no_signal(catalog.sort_key == "acquired_at")
	order_picker.text = "获得时间 " + (("↓" if catalog.newest_first else "↑") if catalog.sort_key == "acquired_at" else "↕")
	order_picker.tooltip_text = "按获得时间排序；↓ 新到旧，↑ 旧到新"
	preload("res://scripts/ui/simple_tooltip.gd").apply(order_picker)
	var entries := catalog.visible_entries()
	# Transfers change only one or two records. Keep unchanged cards alive:
	# rebuilding their fonts/artwork synchronously stalls the drop frame.
	var reusable := {}
	for child in grid.get_children():
		if child is MapInventoryItemCard:
			reusable[child.entry.get("storage_id", child.entry.id)] = child
		else:
			grid.remove_child(child)
			child.queue_free()
	for index in entries.size():
		var entry: Dictionary = entries[index]
		var card: MapInventoryItemCard = reusable.get(entry.get("storage_id", entry.id))
		if card != null and card.entry != entry:
			grid.remove_child(card)
			card.queue_free()
			card = null
		reusable.erase(entry.get("storage_id", entry.id))
		if card == null:
			_add_item_card(entry)
			grid.move_child(grid.get_child(-1), index)
		else:
			grid.move_child(card, index)
	for child in reusable.values():
		grid.remove_child(child)
		child.queue_free()
	_size_item_cards()
	_art_range = Vector2i(-1,-1)
	_queue_visible_rows()
	empty_state.visible = entries.is_empty()
	empty_title.text = "储物袋空空如也" if catalog.total_count() == 0 else "没有符合条件的物品"
	empty_caption.text = "获得的物品会显示在这里" if catalog.total_count() == 0 else "试试其他分类，或重置筛选"
	if is_warehouse_pane and catalog.total_count() == 0:
		empty_title.text = "仓库空空如也"
		empty_caption.text = "右键物品或拖到此处，整叠存入仓库"
	_enable_storage_drop(storage_panel)
	if not warehouse_id.is_empty(): warehouse_selection_changed.emit()

func _enable_storage_drop(node: Node) -> void:
	if loadout == null:
		return
	if node is Control:
		var can_drop := func(_point: Vector2, data: Variant): return _can_transfer(data) if not warehouse_id.is_empty() else _preview_take_back(data)
		node.set_meta("cursor_drop_allowed", can_drop)
		node.set_drag_forwarding(Callable(), can_drop, func(_point: Vector2, data: Variant):
			if not warehouse_id.is_empty():
				if _can_transfer(data): warehouse_transfer_requested.emit(warehouse_id,data.item_id,data.withdraw)
			else: loadout.take_back(data)
		)
	for child in node.get_children():
		_enable_storage_drop(child)

func _add_item_card(entry: Dictionary) -> void:
	# Grade and mastery determine the face. Legacy card_frame belongs only
	# to the other presentation surfaces that still use the old artwork.
	var card := MapInventoryItemCard.new()
	card.configure_storage(entry)
	_configure_card_transfer(card)
	if loadout != null:
		card.bind_loadout(loadout, loadout_board)
	grid.add_child(card)

func _size_item_cards() -> void:
	if grid == null:
		return
	# Measure the visible viewport, not the grid's content minimum, which can
	# retain the previous wider cards and push the last column offscreen.
	var scroll := grid.get_parent() as ScrollContainer
	var available := (scroll.get_parent() as Control).size.x
	if available <= 0:
		return
	var width := (available - grid.get_theme_constant("h_separation") * (grid.columns - 1)) / grid.columns
	for card in grid.get_children():
		if card is MapInventoryItemCard:
			card.set_card_width(width)

func _layout() -> void:
	if stage == null or size.x <= 0:
		return
	# Keep every inventory component on one fixed design canvas. The map Head
	# retains its own width-based scaling; fit and center the canvas below it.
	var base_head := MapStatusHeader.height_for_width(1920.0)
	var head_height := MapStatusHeader.height_for_width(size.x)
	background_art.position = Vector2(0, head_height)
	background_art.size = Vector2(size.x, maxf(0, size.y - head_height))
	var factor := minf(size.x / 1920.0, (size.y - head_height) / (1080.0 - base_head))
	stage.scale = Vector2.ONE * factor
	stage.size = Vector2(1920, 1080)
	stage.position = Vector2((size.x - 1920.0 * factor) * 0.5, head_height - base_head * factor + (size.y - head_height - (1080.0 - base_head) * factor) * 0.5)
	# At16:9 the left/right margins are23px and both column gaps are19px.
	# On wider windows, use the
	# spare sides for the sidebar and storage while keeping the middle in place.
	var extra_width := maxf(0, size.x / factor - 1920.0)
	sidebar_spacer.visible = extra_width > 0
	sidebar_spacer.custom_minimum_size.x = extra_width * 0.5
	body.position = Vector2(BODY_SIDE_MARGIN - extra_width * 0.5, 146)
	body.size = Vector2(BODY_WIDTH + extra_width, BODY_HEIGHT)
	_layout_warehouse_panel.call_deferred()

func _input(event: InputEvent) -> void:
	if is_admission_open(): return
	if visible and is_formation_dialog_open() and event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			if not event.echo: _close_formation_dialog()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_TAB:
			# With no focus Godot starts at the first field on the underlying panel.
			var focus := get_viewport().gui_get_focus_owner()
			if focus == null or not formation_dialog.is_ancestor_of(focus):
				formation_name_input.grab_focus()
				formation_name_input.edit()
				get_viewport().set_input_as_handled()
		return
	if visible and is_board_change_dialog_open():
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed: close_board_change_dialog()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed:
			if event.keycode == KEY_ESCAPE or event.is_action_pressed("map_inventory", false, true): close_board_change_dialog()
			get_viewport().set_input_as_handled()
		return
	if not visible or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	if is_formation_dialog_open():
		return
	# Route the small edit target before the enclosing card, matching the modal
	# buttons above. Limit hit testing to the visible scroll area.
	if formation_scroll == null or not formation_scroll.get_global_rect().has_point(event.position):
		return
	for card in formation_cards.get_children():
		if not card.has_meta("formation_id") or not card.get_global_rect().has_point(event.position):
			continue
		if card.edit_button.visible and card.edit_button.get_global_rect().has_point(event.position):
			_open_formation_dialog(card.get_meta("formation_id"))
		else:
			_apply_formation(card.get_meta("formation_id"))
		get_viewport().set_input_as_handled()
		return
	if custom_formation_card != null and not custom_formation_card.disabled and custom_formation_card.get_global_rect().has_point(event.position):
		_open_formation_dialog()
		get_viewport().set_input_as_handled()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		accept_event()

func _preview_take_back(data: Variant) -> bool:
	var allowed := loadout.can_take_back(data)
	if allowed and loadout_board != null: loadout_board.links.preview_return(data.id, true)
	return allowed

func _can_drop_data(point: Vector2, data: Variant) -> bool:
	return warehouse_id.is_empty() and loadout != null and storage_panel.get_global_rect().has_point(get_global_transform() * point) and _preview_take_back(data)

func cursor_drop_state(point: Vector2, data: Variant) -> int:
	if not storage_panel.get_global_rect().has_point(get_global_transform() * point): return -1
	return int(_can_drop_data(point, data))

func _drop_data(point: Vector2, data: Variant) -> void:
	if _can_drop_data(point, data):
		loadout.take_back(data)

func cancel_item_drag() -> void:
	if loadout == null: return
	var card := ItemTooltipHost.for_control(self).selected_card
	if is_instance_valid(card) and card is MapInventoryItemCard and card.loadout == loadout:
		card.cancel_pending_drag()
	var viewport := get_viewport()
	if not viewport.gui_is_dragging(): return
	var data: Variant = viewport.gui_get_drag_data()
	if data is Dictionary and data.get("owner") == loadout.get_instance_id() and data.get("kind") in ["map_loadout", "warehouse_transfer"]:
		viewport.gui_cancel_drag()
