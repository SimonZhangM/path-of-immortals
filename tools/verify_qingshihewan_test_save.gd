extends SceneTree
## Validate only the prepared copy. The live save and its sidecars are never opened.
const BASE := "res://artifacts/qingshihewan-golden-reset/"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var error := _verify()
	if not error.is_empty():
		push_error(error)
		quit(1)
		return
	print("River reset candidate passed Godot restore.")
	quit(0)

func _verify() -> String:
	var name := OS.get_environment("POI_RESET_PLAN")
	var plans := DirAccess.open(BASE)
	if not name.begins_with("plan-") or not name.is_valid_filename() or plans == null or plans.is_link(name):
		return "Set POI_RESET_PLAN to the generated plan folder name."
	var folder := BASE + name + "/"
	var plan := DirAccess.open(folder)
	if plan == null or plan.file_exists("applied.json"): return "Missing or previously applied plan."
	for file in ["plan.json", "candidate.json", "verified.json"]:
		if plan.is_link(file): return "Unexpected link inside the plan."
	var record := folder + "verified.json"
	if plan.file_exists("verified.json") and plan.remove("verified.json") != OK:
		return "Cannot invalidate the previous check."
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder + "plan.json"))
	var path := folder + "candidate.json"
	var digest := FileAccess.get_sha256(path)
	if digest.is_empty() or not data is Dictionary or digest != data.get("candidate_sha256"):
		return "Prepared candidate digest mismatch."
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not raw is Dictionary or raw.get("is_test_save") != true or not raw.get("board_id") is String:
		return "Expected a marked test save."
	var registry := ContentRegistry.new()
	if not registry.load_base_content(): return str(registry.errors)
	var board := registry.get_board(raw.board_id)
	if board == null: return "Missing board."
	var made := MapLoadoutStore.create_state(registry, board)
	if not made.error.is_empty(): return made.error
	var state: MapLoadoutState = made.state
	var error := state.restore(raw)
	if not error.is_empty(): return error
	if not state.is_test_save or state.growth.layer != 1 or CultivationGrowth.rules().realms[int(state.growth.realm)].id != "golden_core":
		return "Expected a golden core layer 1 test save."
	if FileAccess.get_sha256(path) != digest: return "Candidate changed during verification."
	var result := FileAccess.open(record, FileAccess.WRITE)
	if result == null: return "Cannot create verification record."
	var text := JSON.stringify({"passed": true, "candidate_sha256": digest})
	result.store_string(text)
	result.close()
	if FileAccess.get_file_as_string(record) != text: return "Incomplete verification record."
	return ""
