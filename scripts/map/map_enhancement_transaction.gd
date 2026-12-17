extends RefCounted
## Validate against the live bag; save a candidate before publishing any cost.
const Model = preload("res://scripts/map/map_enhancement_model.gd")

static func execute(state: MapLoadoutState, main_id: String, auxiliary_ids: Array, material_id: String, expected_level: int, save_path: String, service := "blacksmith", quantity := 1) -> String:
	if state == null or state.inventory == null or state.inventory.locked or state.storage == null: return "当前不能强化。"
	var categories := Model.categories_for(service)
	if categories.is_empty(): return "此处未开放强化服务。"
	var main_item: String = state.carried_owned().get(main_id, "")
	if not main_item.is_empty() and state.records.get(main_item,{}).get("category", "") not in categories:
		return "宗门商铺仅可强化法器和符箓。" if service == "sect" else "铁匠铺仅可强化武器、防具和暗器。"
	var mains := Model.bag_units(state, false, service)
	var found := mains.filter(func(row): return row.unit_id == main_id)
	if found.is_empty(): return "主装备已不在储物袋，请重新选择。"
	var main: Dictionary = found[0]
	var level := int(main.enhancement_level)
	if level != expected_level: return "装备阶段已变化，请重新选择。"
	if level >= 2: return "此装备已完成二次强化。"
	var model := Model.new()
	if not EquipmentEnhancement.available(main.id, level + 1): return "此物品的强化数值尚未确定，暂不可强化。"
	var preview := model.preview(main, material_id)
	if material_id.is_empty() or material_id != preview.material_id: return "请选择一种适用材料。"
	if not preview.confirmed: return "此物品的强化数值尚未确定，暂不可强化。"
	if preview.material_count == null or preview.fee == null: return "此物品的强化消耗配置无效。"
	if Model.is_batch(main):
		return _execute_batch(state,main,auxiliary_ids,preview,quantity,save_path)
	if quantity != 1: return "普通装备每次只能强化1件。"
	if auxiliary_ids.size() != Model.required_auxiliaries(main): return "辅材数量不符。"
	var eligible := Model.bag_units(state, true, service)
	var consumed: Array = [main_id]
	for id: Variant in auxiliary_ids:
		if not id is String or id in consumed: return "主装备与辅材不能重复。"
		var matches := eligible.filter(func(row): return row.unit_id == id and Model.matches(main, row))
		if matches.is_empty(): return "辅材不在袋内、受到保护或品阶／类别／阶段不符。"
		consumed.append(id)
	consumed.erase(main_id)
	var amount := int(preview.material_count)
	var material_units: Array[String] = []
	for entry: Dictionary in state.storage.entries():
		if entry.item_id == material_id:
			for unit: Dictionary in entry.units: material_units.append(unit.id)
	material_units.sort()
	if material_units.size() < amount: return "所选材料不足，不能混用其他材料凑数。"
	if state.spirit_stones < int(preview.fee): return "灵石不足。"
	consumed.append_array(material_units.slice(0, amount))
	var next := state.snapshot()
	for id: String in consumed:
		if not next.owned_units.erase(id): return "材料或辅材扣除异常，未扣款。"
		next.unit_enhancements.erase(id)
	if not next.owned_units.has(main_id): return "主装备状态异常，未扣款。"
	next.unit_enhancements[main_id] = level + 1
	next.spirit_stones -= int(preview.fee)
	return _commit(state, next, main, save_path, "equipment_enhance")

static func _execute_batch(state: MapLoadoutState, main: Dictionary, auxiliaries: Array, preview: Dictionary, quantity: int, save_path: String) -> String:
	if not auxiliaries.is_empty(): return "符箓强化不使用辅装，也不消耗其他符箓。"
	var limit := int(EquipmentEnhancement.recipe(main.id).get("max_batch_size",0))
	if limit < 1: return "此符箓暂不可批量强化。"
	var units := Model.batch_units(state,main)
	if quantity < 1 or quantity > limit or quantity > units.size(): return "请选择1至%d张同名、同强化阶段的随身符箓。" % limit
	if preview.material_count == null or preview.fee == null: return "此物品的强化消耗配置无效。"
	if state.spirit_stones < int(preview.fee): return "灵石不足。"
	var materials: Array[String] = []
	for entry: Dictionary in state.storage.entries():
		if entry.item_id == preview.material_id:
			for unit: Dictionary in entry.units: materials.append(unit.id)
	materials.sort()
	if materials.size() < int(preview.material_count): return "强化材料不足。"
	var next := state.snapshot()
	for id: String in materials.slice(0,int(preview.material_count)):
		if not next.owned_units.erase(id): return "材料扣除异常，未扣款。"
		next.unit_enhancements.erase(id)
	for id: String in units.slice(0,quantity):
		if not next.owned_units.has(id): return "目标符箓状态异常，未扣款。"
		next.unit_enhancements[id] = int(main.enhancement_level)+1
	next.spirit_stones -= int(preview.fee)
	return _commit(state, next, main, save_path, "talisman_enhance")

static func _commit(state: MapLoadoutState, next: Dictionary, main: Dictionary, save_path: String, reason: String) -> String:
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var candidate: MapLoadoutState = prepared.state
	var error := candidate.restore(next, true)
	if not error.is_empty(): return error
	if int(main.enhancement_level) == 1:
		MapLoadoutState.Achievements.add_kind(candidate, "enhanced_kinds", main.id)
	error = MapLoadoutStore.save(candidate, save_path)
	if not error.is_empty(): return error
	error = state.restore(candidate.snapshot())
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(state, save_path, reason)
	return error
