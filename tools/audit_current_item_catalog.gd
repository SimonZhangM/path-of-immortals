extends SceneTree
## Read-only registry export for the 2026-12-02 content design review.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var registry := ContentRegistry.new()
	assert(registry.load_base_content(), str(registry.errors))
	var result := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	assert(result.error.is_empty(),result.error)
	var state: MapLoadoutState = result.state
	var records := []
	for base: Dictionary in state.records.values():
		var row := base.duplicate(true)
		row.audit_versions = []
		for stage in 3:
			if stage > 0 and not EquipmentEnhancement.available(base.id,stage): continue
			var effective := EquipmentEnhancement.record(base,stage)
			var item := registry.item_for_entry(effective)
			row.audit_versions.append({"level":stage,"record":effective,"description":ItemTooltip.effect_text(item)})
		records.append(row)
	var enemies := []
	var enemy_items := {}
	for enemy: Dictionary in registry._enemies.values():
		enemies.append(enemy)
		for placement: Dictionary in enemy.get("loadout", []):
			var item := registry.get_item(str(placement.item_id))
			assert(item != null, str(placement.item_id))
			enemy_items[item.id] = {"record":item.raw_data, "description":ItemTooltip.effect_text(item)}
	var out := "res://artifacts/item-audit-20261202/"
	DirAccess.make_dir_recursive_absolute(out)
	var file := FileAccess.open(out+"catalog.json",FileAccess.WRITE)
	assert(file != null)
	file.store_string(JSON.stringify({"records":records,"enemies":enemies,"enemy_items":enemy_items},"\t"))
	file.close()
	print("ITEM AUDIT: exported %d carried catalog records, %d enemy definitions and %d distinct enemy loadout items; no simulations or saves." % [records.size(),enemies.size(),enemy_items.size()])
	quit()
