extends RefCounted
## Authored recipes and atomic borrowed-furnace production. UI never rolls yields.
const PATH := "res://data/alchemy/recipes.json"
const FUNCTIONS := {"recovery":"回复调养","support":"增益辅助","cleanse":"净化解厄"}

static func recipes() -> Array:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return raw if raw is Array else []

static func recipe(id: String) -> Dictionary:
	for row: Dictionary in recipes():
		if row.id == id: return row
	return {}

static func function_key(record: Dictionary, records: Dictionary = {}) -> String:
	if record.get("category") == "pill_recipe":
		return str(records.get(record.get("recipe_output_item_id",""),{}).get("pill_function",record.get("pill_function","")))
	return str(record.get("pill_function",""))

static func bag_count(state: MapLoadoutState, id: String) -> int:
	var count := 0
	for row: Dictionary in state.storage.entries():
		if row.item_id == id: count += row.units.size()
	return count

static func owned_recipes(state: MapLoadoutState) -> Array:
	var result := []
	for row: Dictionary in recipes():
		if bag_count(state,row.id) == 0: continue
		row.category = FUNCTIONS.get(function_key(state.records[row.output_item_id]),"")
		row.yield_min = row.base_yield
		row.yield_max = row.base_yield
		result.append(row)
	return result

static func validation_error(records: Dictionary) -> String:
	var rows := recipes()
	if rows.is_empty(): return "丹方目录为空或无效。"
	var ids := {}
	for raw: Variant in rows:
		if not raw is Dictionary: return "丹方记录必须为对象。"
		var row: Dictionary = raw
		if not row.get("id") is String or ids.has(row.id) or records.get(row.id,{}).get("category") != "pill_recipe": return "丹方标识无效。"
		ids[row.id] = true
		var product: Dictionary = records.get(row.get("output_item_id",""),{})
		if product.get("category") != "pill" or not FUNCTIONS.has(product.get("pill_function","")): return "丹方成品或功能分类无效。"
		if records[row.id].recipe_output_item_id != row.output_item_id or records[row.id].quality != product.quality: return "丹方与成品不一致。"
		if not row.get("description") is String or row.description.strip_edges().is_empty(): return "丹方缺少说明。"
		for key in ["base_yield","stone_cost","days"]:
			if not WorldCalendar.integer_between(row.get(key),1,1000): return "丹方数值无效："+key
		if not WorldCalendar.integer_between(row.get("success_percent"),1,100) or not WorldCalendar.integer_between(row.get("required_realm_order"),0,5): return "丹方成功率或境界无效。"
		if not row.get("materials") is Array or row.materials.size() not in [2,3]: return "丹方需要两种或三种材料。"
		var materials := {}
		for part: Variant in row.materials:
			if not part is Dictionary or not part.get("item_id") is String or materials.has(part.item_id): return "丹方材料重复或无效。"
			if records.get(part.item_id,{}).get("category") not in ["plant","beast","mineral"] or not WorldCalendar.integer_between(part.get("quantity"),1,1000): return "丹方用料无效。"
			materials[part.item_id] = true
	return ""

static func unavailable_reason(state: MapLoadoutState, row: Dictionary, batches: int) -> String:
	if state == null or state.inventory.locked: return "当前不能炼丹。"
	if row.is_empty() or batches < 1 or batches > MapShop.MAX_QUANTITY: return "丹方或炼制次数无效。"
	if bag_count(state,row.id) < 1: return "请先将这张丹方放入储物袋。"
	if int(state.registry.get_cultivation(state.cultivation_rank_id).order) < int(row.required_realm_order): return "炼气期起才可借炉炼制此丹。"
	if state.spirit_stones < int(row.stone_cost)*batches: return "灵石不足，无法支付炉资。"
	for part: Dictionary in row.materials:
		if bag_count(state,part.item_id)<int(part.quantity)*batches: return "材料不足："+str(state.records[part.item_id].name)
	if state.purchase_serial >= 1000000000: return "生产流水已达上限。"
	var trial_calendar := state.calendar.duplicate(true)
	return WorldCalendar.advance(trial_calendar,int(row.days)*batches,"alchemy_preview")

static func execute(state: MapLoadoutState, id: String, batches: int, save_path: String) -> Dictionary:
	var row := recipe(id)
	var error := unavailable_reason(state,row,batches)
	if not error.is_empty(): return {"error":error}
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return {"error":prepared.error}
	var candidate: MapLoadoutState = prepared.state
	var next := candidate.snapshot()
	next.purchase_serial += 1
	next.spirit_stones -= int(row.stone_cost)*batches
	# Only units in the carried bag are consumed; warehouse/equipped units stay.
	for part: Dictionary in row.materials:
		var remaining := int(part.quantity)*batches
		for entry: Dictionary in state.storage.entries():
			if entry.item_id != part.item_id: continue
			for unit: Dictionary in entry.units:
				if remaining == 0: break
				next.owned_units.erase(unit.id)
				next.unit_enhancements.erase(unit.id)
				remaining -= 1
	var rng := RandomNumberGenerator.new()
	# Stable retry after capacity/write failure; a successful commit advances serial.
	rng.seed = hash("alchemy:%s:%d:%d" % [id,int(next.purchase_serial),WorldCalendar.current_day(state.calendar)])
	var produced := 0
	var successes := 0
	var yields: Array[int] = []
	for index in batches:
		var amount := 0
		if rng.randf() < float(row.success_percent)/100.0:
			successes += 1
			amount = int(row.base_yield)
			if rng.randf() < MapLoadoutState.Achievements.alchemy_extra_chance(candidate.achievements,0.0): amount += 1
		produced += amount
		yields.append(amount)
	for index in produced:
		var unit_id := "alchemy.%d.%d" % [int(next.purchase_serial),index]
		if next.owned_units.has(unit_id): return {"error":"生产流水冲突。"}
		next.owned_units[unit_id] = row.output_item_id
	# Compare the finished inventory to the bag at the start of the order.
	error = candidate.restore(next,true)
	if not error.is_empty(): return {"error":error}
	for index in yields.size():
		if yields[index] > 0:
			MapLoadoutState.Achievements.record_alchemy(candidate, yields[index], "%d.%d" % [int(next.purchase_serial),index], row.output_item_id)
	error = candidate.advance_days(int(row.days)*batches,"alchemy:"+id)
	if error.is_empty(): error = MapLoadoutStore.save(candidate,save_path)
	if not error.is_empty(): return {"error":error}
	error = state.restore(candidate.snapshot())
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(state,save_path,"alchemy")
	return {"error":error,"produced":produced,"batches":batches,"successes":successes,"yields":yields,"days":int(row.days)*batches}
