extends SceneTree
## Used by build_consumable_encyclopedia.py. Resolve only the two item families, without a save.
func _initialize() -> void:
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/inventory_items.json"))
	var rows := {}
	for record: Dictionary in catalog:
		if record.category not in ["throwable", "talisman"]:
			continue
		var base := ItemData.new(T01Definition.item_record(record))
		var versions := []
		for stage in 3:
			if stage > 0 and not EquipmentEnhancement.available(base.id, stage):
				continue
			var item := EquipmentEnhancement.item(base, stage)
			versions.append(ItemTooltip.effect_text(item))
		rows[base.id] = versions
	var path := OS.get_environment("POI_CONSUMABLE_DOC_DIR")
	if path.is_empty():
		push_error("Run tools/build_consumable_encyclopedia.py to supply a temporary directory.")
		quit(1)
		return
	var file := FileAccess.open(path.path_join("tooltips.json"), FileAccess.WRITE)
	if file == null:
		push_error("Cannot open temporary tooltip file.")
		quit(1)
		return
	file.store_string(JSON.stringify(rows))
	file.close()
	quit(0)
