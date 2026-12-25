extends SceneTree
const Maintenance = preload("res://tools/save_maintenance.gd")

static func prepare(state: MapLoadoutState) -> Dictionary:
	var error := QuestStory.prepare_start(state)
	if not error.is_empty(): return {"error": error}
	return {"error": "", "snapshot": state.snapshot()}

func _initialize() -> void:
	Maintenance.run.call_deferred(self, "prepare_prologue_start", prepare)
