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
	var error := preload("res://scripts/entry/save_file.gd").write_record(path, knowledge.snapshot())
	return "" if error == OK else "学习存档写入失败，原文件保留"
