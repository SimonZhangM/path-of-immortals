extends RefCounted
## Freeze the selected passages when a scene starts. Old in-progress dialogue
## keeps its original cursor even when newly authored passages exist.
static func select(scene: Dictionary, narrative: Dictionary) -> Array:
	var result := []
	for key: String in scene.get("memories",{}):
		var part: Dictionary = scene.memories[key]
		if part.has("gender") and narrative.identity.get("gender","male")!=part.gender: continue
		if part.has("chat") and narrative.get("map_dialogues",{}).get(part.chat)!=-1: continue
		if part.has("flag") and not narrative.flags.get(part.flag,false): continue
		result.append(key)
	return result

static func valid(scene: Dictionary, keys: Variant) -> bool:
	if not keys is Array: return false
	var previous: int = scene.get("lines",[]).size()
	for key: Variant in keys:
		if not key is String or not scene.get("memories",{}).has(key): return false
		var part: Dictionary = scene.memories[key]
		if int(part.at)>=previous or int(part.at)+int(part.get("replace",0))>previous: return false
		previous = int(part.at)
	return true

static func configuration_error(scene: Dictionary, speakers: Dictionary) -> String:
	for key: String in scene.get("memories",{}):
		var part: Dictionary = scene.memories[key]
		if not WorldCalendar.integer_between(part.at,0,scene.lines.size()-1) or not valid(scene,[key]): return "同行对白插入位置无效。"
		if part.lines.is_empty() or part.lines.size()!=part.line_speakers.size(): return "同行对白缺少说话人。"
		for i in part.lines.size():
			if part.lines[i].is_empty() or not speakers.has(part.line_speakers[i]): return "同行对白或说话人无效。"
		var error := DialogueJournal.female_lines_error(part)
		if not error.is_empty(): return error
	return ""

# Work backwards in the original line coordinates. Only home adds an image;
# give that version its own texture list so the red cloth keeps its own page.
static func apply(event: Dictionary, keys: Array) -> void:
	for key: String in keys:
		var part: Dictionary = event.memories[key]
		var at := int(part.at)
		var resume := at+int(part.get("replace",0))
		var delta: int = part.lines.size()-(resume-at)
		for field in ["lines","line_speakers"]:
			event[field] = event[field].slice(0,at)+part[field]+event[field].slice(resume)
		var female := {}
		for index: String in event.get("female_lines",{}):
			if int(index)<at: female[index] = event.female_lines[index]
			elif int(index)>=resume: female[str(int(index)+delta)] = event.female_lines[index]
		for index: String in part.get("female_lines",{}):
			female[str(at+int(index))] = part.female_lines[index]
		event.female_lines = female
		if event.get("name_line",-1)>=resume: event.name_line += delta
		var art: Dictionary = event.illustration
		for page: Dictionary in art.pages:
			if page.line>=resume: page.line += delta
			if page.get("end_line",-1)>=resume: page.end_line += delta
		if art.resume_line>=resume: art.resume_line += delta
		if part.has("page"):
			event.id += "."+key
			art.pages.push_front(part.page)
