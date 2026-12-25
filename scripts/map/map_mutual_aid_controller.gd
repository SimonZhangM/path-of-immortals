extends Node

const Aid = preload("res://scripts/map/tudimiao_mutual_aid.gd")
var map: Node
var panel: Control
var receipt: MapRewardDialog
var index := 0
var choice := -1
var batch := -1
var busy := false

func setup(owner_map: Node, view: Control) -> void:
	map = owner_map
	panel = view
	panel.entry_requested.connect(select_entry)
	panel.reward_selected.connect(select_reward)
	panel.delivery_requested.connect(deliver)
	panel.category_selected.connect(func(category_id: String):
		if category_id != "mutual_aid": dismiss_receipt())
	map.loadout.changed.connect(refresh)

func open() -> void:
	index = 0
	choice = -1
	batch = Aid.month(map.loadout)
	refresh()

func refresh() -> void:
	if not panel.visible or busy: return
	if batch != Aid.month(map.loadout):
		batch = Aid.month(map.loadout)
		index = 0
		choice = -1
	var entry := Aid.view(map.loadout, index, choice)
	if entry.receipt_conflict: choice = -1
	panel.show_aid(entry, index, Aid.entries.size())
	if entry.receipt_conflict: panel.show_aid_error(Aid.RECEIPT_ERROR)

func select_entry(step: int) -> void:
	if busy or (receipt != null and receipt.visible): return
	index = posmod(index + step, Aid.entries.size())
	choice = -1
	refresh()

func select_reward(value: int) -> void:
	if busy or (receipt != null and receipt.visible): return
	choice = value
	refresh()

func deliver() -> void:
	if busy or not panel.visible or panel.selected_category != "mutual_aid" or is_receipt_open(): return
	busy = true
	var path: String = map.inventory_save_path
	var before: int = map.loadout.revision
	var result := Aid.deliver(map.loadout, path, index, choice, batch)
	busy = false
	refresh()
	if not result.error.is_empty():
		panel.show_aid_error(result.error)
		return
	if not path.is_empty(): map._mark_saved_revision(path, before + 1)
	if receipt == null:
		receipt = MapRewardDialog.new()
		map.add_child(receipt)
		receipt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		receipt.accept_requested.connect(func(): receipt.hide())
	receipt.present_changes(result.changes)
	for tile in receipt.change_cards: tile.loadout = map.loadout

func is_receipt_open() -> bool:
	return receipt != null and receipt.visible

func dismiss_receipt() -> bool:
	if not is_receipt_open(): return false
	receipt.hide()
	return true
