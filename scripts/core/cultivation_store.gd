class_name CultivationStore
extends RefCounted

static func read_learning(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".bak"): return {"error":""}
	var source := path if FileAccess.file_exists(path) else path+".bak"
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(source)) != OK or not parser.data is Dictionary: return {"error":"学习存档损坏，原文件保留"}
	return {"error":"", "learning":parser.data}

static func load_into(knowledge: CultivationKnowledge, library: CultivationLibrary, realm: int, path: String) -> String:
	if knowledge == null or library == null: return "学习账本无效"
	var result := read_learning(path)
	if not result.has("learning"): return result.error
	return "" if knowledge.restore(result.learning,library,realm) else knowledge.error

static func save(knowledge: CultivationKnowledge, path: String) -> String:
	if knowledge == null: return "学习账本无效"
	if path.is_empty(): return ""
	var target := ProjectSettings.globalize_path(path)
	var tmp := target+".tmp"
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file==null: return "无法写入学习存档"
	var stored := file.store_string(JSON.stringify(knowledge.snapshot(),"\t"))
	file.flush()
	var result := file.get_error()
	file.close()
	if not stored or result!=OK:
		if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
		return "学习存档写入失败，原文件保留"
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path+".bak") and DirAccess.remove_absolute(target+".bak")!=OK:
			if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
			return "无法更新学习存档备份"
		if DirAccess.rename_absolute(target,target+".bak")!=OK:
			if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
			return "无法备份学习存档"
	if DirAccess.rename_absolute(tmp,target)!=OK:
		if FileAccess.file_exists(path+".bak"): DirAccess.rename_absolute(target+".bak",target)
		if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
		return "学习存档保存失败"
	return ""
