extends SceneTree
## Export the registered player boards without creating a character or opening a save.
func _initialize() -> void:
	var path := OS.get_environment("POI_BOARD_DOC_DIR")
	if path.is_empty():
		push_error("Run tools/build_board_encyclopedia.py to supply a temporary directory.")
		quit(1)
		return
	var registry := ContentRegistry.new()
	if not registry.load_base_content():
		push_error(str(registry.errors))
		quit(1)
		return
	var rows := []
	for record: Dictionary in registry.player_boards:
		var board := registry.get_board(record.board_layout)
		var rank := registry.get_cultivation(record.required_cultivation)
		rows.append({
			"id": record.id, "layout": board.id, "name": record.name, "icon": record.icon,
			"quality": record.quality, "realm": rank.name, "price": registry.item_base_price(record.id),
			"columns": board.grid_size.x, "rows": board.grid_size.y,
			"highest": MapItemQuality.QUALITIES[board.max_item_level - 1], "quota": board.higher_cell_limit,
			"resources": board.resource_bonuses, "statuses": board.status_capacity_bonuses,
			"description": MapLoadoutState.board_description(record, board, rank)
		})
	var file := FileAccess.open(path.path_join("tooltips.json"), FileAccess.WRITE)
	if file == null:
		push_error("Cannot open temporary board file.")
		quit(1)
		return
	file.store_string(JSON.stringify(rows))
	file.close()
	quit(0)
