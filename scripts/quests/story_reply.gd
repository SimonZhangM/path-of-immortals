extends RefCounted
## The saved cursor counts spoken lines, including the selected reply. Authored
## indices refer to the common scene, with the replies inserted after the prompt.

static func configuration_error(scene: Dictionary, speakers: Dictionary, keys: Array) -> String:
	if not WorldCalendar.integer_between(scene.get("choice_line"),0,scene.lines.size()-2): return "主线选择位置无效。"
	if not scene.get("replies") is Dictionary or scene.replies.keys()!=keys: return "主线选项不完整。"
	for key: String in keys:
		var reply: Variant = scene.replies[key]
		if not reply is Dictionary or not reply.get("label") is String or reply.label.strip_edges().is_empty(): return "主线选项名称无效。"
		if not reply.get("lines") is Array or not reply.get("line_speakers") is Array or reply.lines.is_empty() or reply.lines.size()!=reply.line_speakers.size(): return "主线应答与说话人不匹配。"
		for i in reply.lines.size():
			if not reply.lines[i] is String or reply.lines[i].strip_edges().is_empty() or not speakers.has(reply.line_speakers[i]): return "主线应答无效。"
	return ""

static func valid_cursor(scene: Dictionary, line: int, key: Variant) -> bool:
	if not key is String: return false
	if line<=scene.choice_line: return key.is_empty()
	return scene.replies.has(key) and line<scene.lines.size()+scene.replies[key].lines.size()

static func choose(saved: Dictionary, scene: Dictionary, field: String, key: String) -> String:
	if saved.reward_pending or saved.line!=scene.choice_line or not saved.get(field,"").is_empty() or not scene.replies.has(key):
		return "当前没有这项选择。"
	saved[field] = key
	saved.line += 1
	return ""

static func insert_reply(scene: Dictionary, key: String) -> void:
	if key.is_empty(): return
	var at := int(scene.choice_line)+1
	var reply: Dictionary = scene.replies[key]
	var count: int = reply.lines.size()
	for field in ["lines","line_speakers"]:
		scene[field] = scene[field].slice(0,at)+reply[field]+scene[field].slice(at)
	if scene.get("reward_after_line",-1)>=at: scene.reward_after_line += count
	for field in ["documents","facts_after","pending_book_lines","female_lines","no_root_lines"]:
		if not scene.has(field): continue
		var shifted := {}
		for index: String in scene[field]:
			shifted[str(int(index)+count) if int(index)>=at else index] = scene[field][index]
		scene[field] = shifted
