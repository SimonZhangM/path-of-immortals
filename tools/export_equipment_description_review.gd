extends SceneTree
## Read-only definition/tooltip snapshot; does not construct a game or load saves.
func _initialize() -> void:
	var registry := ContentRegistry.new()
	if not registry.load_base_content():
		push_error("\n".join(registry.errors))
		quit(1)
		return
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/inventory_items.json"))
	for record: Dictionary in catalog:
		if record.category not in ["weapon", "armor", "artifact"]: continue
		var material_error: String = preload("res://scripts/data/item_materials.gd").validation_error(record)
		if not material_error.is_empty():
			push_error(material_error)
			quit(1)
			return
		var raw := {}
		if record.get("rule_version", 0) == 1:
			raw = T01Definition.item_record(record)
		else:
			assert(record.get("training", false))
			raw = {"id":record.id, "name":record.name, "type":record.category, "category":record.category,
				"quality":record.quality, "tags":[record.subcategory], "size":[record.footprint_columns,record.footprint_rows],
				"icon":record.icon, "cooldown":record.cooldown, "stamina_cost":record.base_stamina_cost,
				"spirit_cost":record.spirit_cost, "training":true, "effects":record.effects, "combat":record.duplicate(true)}
		if not registry.register_item(raw):
			push_error("\n".join(registry.errors))
			quit(1)
			return
	var rows := {}
	for id: String in registry._items:
		var item: ItemData = registry.get_item(id)
		var versions := []
		for stage in 3:
			if stage > 0 and not EquipmentEnhancement.available(id, stage): continue
			var effective := EquipmentEnhancement.item(item, stage)
			versions.append({"stage": stage, "raw": effective.raw_data, "current_text": ItemTooltip.effect_text(effective), "material_tags": effective.material_tags})
		rows[id] = versions
	var path := "res://artifacts/equipment-description-review-20261118/runtime-snapshot.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(rows, "\t"))
	file.close()
	print("DESCRIPTION_SNAPSHOT_OK items=", rows.size())
	quit(0)
