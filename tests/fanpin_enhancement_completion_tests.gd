extends "res://tests/enhancement_execution_tests.gd"

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	var proposal: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/sources/fanpin-enhancement-completion-20261118.json"))
	if OS.get_environment("FANPIN_PROPOSAL") == "1":
		EquipmentEnhancement._config = JSON.parse_string(FileAccess.get_file_as_string("res://output/review/fanpin-enhancement-completion-20261118/proposed-recipes.json"))
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "production registry loads")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "complete enhancement config validates: " + created.error)
	if not created.error.is_empty(): quit(1); return
	baseline = created.state
	check(MapLoadoutStore.load_into(baseline, "").is_empty(), "isolated baseline")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts/equipment-completion-20261118"))
	var save_path := "res://artifacts/equipment-completion-20261118/enhancement-save.json"
	for row: Dictionary in proposal.items:
		var id: String = row.id
		if baseline.records[id].get("category", "") == "artifact":
			var state := fixture(id)
			var before := state.snapshot()
			check(not Transaction.execute(state,"enhance.test.0",["enhance.test.1","enhance.test.2"],EquipmentEnhancement.recipe(id).material_options[0].material_id,0,"").is_empty(), "artifact service unavailable " + id)
			check(state.snapshot() == before, "artifact refusal is atomic " + id)
			for stage in [1, 2]:
				var effective := EquipmentEnhancement.record(state.records[id],stage)
				for attribute: Dictionary in row.attributes:
					var value: Variant = effective
					for part: String in str(attribute.key).split("."):
						value = value[int(part)] if value is Array else value[part]
					check(value == attribute.values[stage], "retained artifact authored value: " + id)
			continue
		for level in [0,1]:
			var state := fixture(id,level)
			var recipe := EquipmentEnhancement.recipe(id)
			var material: String = recipe.material_options[0].material_id
			var before_material := count(state,material)
			var auxiliaries := ["enhance.test.1","enhance.test.2"] if level == 0 else ["enhance.test.1"]
			var error := Transaction.execute(state,"enhance.test.0",auxiliaries,material,level,save_path)
			check(error.is_empty(), id+" stage "+str(level+1)+" executes: "+error)
			if not error.is_empty(): continue
			check(state.spirit_stones == 1000-int(recipe.stages[level].fee), "only configured fee deducted")
			check(count(state,material)==before_material-int(recipe.material_options[0].count_each_stage), "exact selected material quantity deducted")
			check(auxiliaries.all(func(uid): return not state.snapshot().owned_units.has(uid)), "only required same-stage auxiliaries consumed")
			var actual := state.registry.item_for_entry(state._unit("enhance.test.0",id))
			for attribute: Dictionary in row.attributes:
				var value: Variant = actual.combat
				for part: String in str(attribute.key).split("."):
					value = value[int(part)] if value is Array else value[part]
				check(value == attribute.values[level+1], "explicit authored value: "+id+" "+str(attribute.key))
			var base_cd := float(row.cooldowns[0])
			check(actual.cooldown_usec==roundi((base_cd-[0.5,1.0][level] if base_cd>0 else 0.0)*1000000), "stage uses current cumulative CD reduction")
			check(actual.material_tags == state.registry.get_item(id).material_tags, "materials inherited")
			check(actual.stamina_cost==state.registry.get_item(id).stamina_cost and actual.spirit_cost==state.registry.get_item(id).spirit_cost, "costs unchanged")
			if actual.armor_type == "灵甲":
				check(actual.armor_capacity==0 and actual.barrier_capacity>0, "spirit armor capacity remains ordinary barrier")
			var reloaded: MapLoadoutState = MapLoadoutStore.candidate(state).state
			check(MapLoadoutStore.load_into(reloaded,save_path).is_empty(), "enhancement save reloads")
			var loaded := reloaded.registry.item_for_entry(reloaded._unit("enhance.test.0",id))
			check(loaded.effects==actual.effects and int(loaded.combat.get("enhancement_level",0))==level+1, "reload retains stage and effects")
		print("FANPIN_ITEM ",id," checks=",checks," failures=",failures)
	check(proposal.items.size()==73, "all formerly deferred items covered")
	print("FANPIN_COMPLETION checks=",checks," failures=",failures," proposal=",OS.get_environment("FANPIN_PROPOSAL"))
	quit(1 if failures else 0)
