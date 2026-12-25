extends SceneTree
const Maintenance = preload("res://tools/save_maintenance.gd")

# The shared restore path already migrates legacy growth without replacing existing roots.
static func prepare(state: MapLoadoutState) -> Dictionary:
	return {"error": "", "snapshot": state.snapshot()}

func _initialize() -> void:
	Maintenance.run.call_deferred(self, "migrate_cultivation_growth", prepare)
