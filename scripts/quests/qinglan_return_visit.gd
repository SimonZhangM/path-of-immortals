extends RefCounted
## The fox travels incognito. Only a new conversation snapshots the bag.
const SCENES := ["pharmacy","clinic","clinic_outing","outpost_new","outpost_known","outpost_after_outing","road_departure"]
const FERN := "base.material.jinwenjue"
const MOSS := "base.material.xilutai"
const MUGWORT := "base.material.kuaiye"
static var herbs: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/herbs.json"))

static func _catalog() -> Dictionary:
	var names := {}
	for row: Dictionary in herbs:
		if row.get("subcategory")=="药材": names[row.id] = row.name
	return names

static func configuration_error(config: Dictionary, speakers: Dictionary) -> String:
	var catalog := _catalog()
	for id: String in config.herb_priority:
		if not catalog.has(id): return "返镇药材名录缺少对应药材。"
	for entry: Dictionary in config.pharmacy.values()+[config.clinic,config.outpost,config.road_departure]:
		if entry.lines.is_empty() or entry.lines.size()!=entry.line_speakers.size(): return "返镇对白与说话人不匹配。"
		for i in entry.lines.size():
			if entry.lines[i].strip_edges().is_empty() or not speakers.has(entry.line_speakers[i]): return "返镇对白无效。"
	return ""

static func has_herb(state: MapLoadoutState) -> bool:
	var bag := state.storage.quantities_by_item()
	for row: Dictionary in herbs:
		if row.get("subcategory")=="药材" and bag.get(row.id,0)>0: return true
	return false

static func pharmacy_visit(state: MapLoadoutState, priority: Array) -> Dictionary:
	var bag := state.storage.quantities_by_item()
	var ids := []
	for id: String in priority+_catalog().keys():
		if bag.get(id,0)>0 and id not in ids: ids.append(id)
	var more := ids.size()>4
	ids = ids.slice(0,4)
	# Keep the fern unwrapped in third place and the separately wrapped moss last.
	if ids.size()==4:
		for id: String in [FERN,MOSS]:
			if id in ids: ids.erase(id)
		if bag.get(FERN,0)>0: ids.insert(2,FERN)
		if bag.get(MOSS,0)>0: ids.append(MOSS)
	# A carried stack alone says nothing about its source. Use only completed
	# gathering records with a matching receipt, never shop or quest grants.
	var gathered := {}
	for offer: Dictionary in state.gathering_offers.values():
		if offer.has("ready_day") and MapLoadoutState.receipt_matches(state.granted_rewards.get(offer.id),offer):
			gathered[offer.item_id] = true
	return {"ids":ids,"more":more,"harvested":ids.size()>1 and gathered.has_all(ids)}

static func valid(scene: String, visit: Variant) -> bool:
	if scene not in SCENES or not visit is Dictionary: return false
	if scene=="road_departure": return visit.size()==1 and visit.get("book") is bool
	if scene!="pharmacy": return visit.is_empty()
	if visit.size()!=3 or not visit.get("ids") is Array or not visit.get("more") is bool or not visit.get("harvested") is bool: return false
	if visit.ids.size()>4 or (visit.more and visit.ids.size()!=4) or (visit.harvested and visit.ids.size()<2): return false
	var catalog := _catalog()
	for id: Variant in visit.ids:
		if not id is String or not catalog.has(id) or visit.ids.count(id)!=1: return false
	return true

static func _pharmacy(blocks: Dictionary, visit: Dictionary) -> Dictionary:
	var ids: Array = visit.ids
	var parts := ["intro"]
	var catalog := _catalog()
	var names := ids.map(func(id): return catalog[id])
	var args := {"all":"、".join(names)}
	match ids.size():
		0: parts.append("empty")
		1: parts.append("one")
		2,3: parts.append("first_pair" if ids.size()==2 and MUGWORT in ids and MOSS in ids else "few")
		4:
			args.merge({"first":"、".join(names.slice(0,2)),"third":names[2],"fourth":names[3]})
			parts.append_array(["many","fern" if ids[2]==FERN else "other","moss" if ids[3]==MOSS else "last"])
			if visit.more: parts.append("more")
	if ids.size()>1: parts.append("harvested" if visit.harvested else "labels")
	if not ids.is_empty(): parts.append("pause")
	parts.append("tell")
	var intro := {"lines":[],"line_speakers":[]}
	for key: String in parts:
		for line: String in blocks[key].lines: intro.lines.append(line.format(args))
		intro.line_speakers.append_array(blocks[key].line_speakers)
	return intro

# Replace an interval of the ordinary scene while keeping every untouched
# line's speaker, knowledge facts and gender / root alternatives aligned.
static func _replace(entry: Dictionary, start: int, end: int, block: Dictionary) -> void:
	for key: String in ["lines","line_speakers"]:
		entry[key] = entry[key].slice(0,start)+block[key]+entry[key].slice(end)
	var shift: int = block.lines.size()-(end-start)
	for key: String in ["female_lines","no_root_lines","facts_after","pending_book_lines"]:
		if not entry.has(key): continue
		var shifted := {}
		for index: String in entry[key]:
			var n := int(index)
			if n<start: shifted[index] = entry[key][index]
			elif n>=end: shifted[str(n+shift)] = entry[key][index]
		entry[key] = shifted

static func compose(base: Dictionary, config: Dictionary, visit: Dictionary) -> Dictionary:
	var result := base.duplicate(true)
	match base.step:
		"pharmacy": _replace(result,0,2,_pharmacy(config.pharmacy,visit))
		"clinic": _replace(result,1,4,config.clinic)
		"outpost":
			var after_route: int = base.lines.size()-2
			_replace(result,after_route,after_route,config.outpost)
		"road_departure":
			_replace(result,1,base.lines.size(),config.road_departure)
			if not visit.book: result.lines[1] = config.without_book
	return result
