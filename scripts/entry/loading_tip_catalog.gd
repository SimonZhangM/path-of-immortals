extends RefCounted
## Presentation-only catalog. Callers decide eligibility; this never reads a save.
const PATH := "res://data/ui/loading_tips.json"
const MAX_BODY_LENGTH := 18 # Together with "小提示：", the full line is at most 22 characters.
const SettingsInput = preload("res://scripts/settings/settings_input.gd")
const Settings = preload("res://scripts/settings/game_settings.gd")
static var _records: Array[Dictionary] = []

## Returns independent records with keys resolved from the current input settings.
## The UI adds the common "小提示：" prefix.
static func entries() -> Array[Dictionary]:
	_ensure_loaded()
	var show_keys := bool(Settings.value("shortcut_hints", true))
	var result: Array[Dictionary] = []
	for source: Dictionary in _records:
		var record: Dictionary = source.duplicate(true)
		if record.has("action"):
			var key := _action_label(StringName(record.action)) if show_keys else ""
			record.text = str(record.text).replace("{key}", key) if not key.is_empty() else str(record.unbound_text)
			# Long user-selected key names must not widen or truncate the authored line.
			if str(record.text).length() > MAX_BODY_LENGTH:
				record.text = str(record.unbound_text)
		result.append(record)
	return result

## Empty eligibility means all tips (the loading-art preview has no live character).
## A nonempty list with no matching IDs returns {} rather than bypassing filtering.
static func pick(eligible_ids: Array[String] = []) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for record: Dictionary in entries():
		if eligible_ids.is_empty() or str(record.id) in eligible_ids:
			candidates.append(record)
	if candidates.is_empty(): return {}
	# UI randomness stays separate from the deterministic combat random stream.
	var random := RandomNumberGenerator.new()
	random.randomize()
	return candidates[random.randi_range(0, candidates.size() - 1)].duplicate(true)

static func _action_label(action: StringName) -> String:
	if InputMap.has_action(action): return SettingsInput.action_label(action)
	# Standalone previews may run before the settings autoload applies InputMap.
	var bindings: Dictionary = Settings.value("bindings", {})
	var code := int(bindings.get(str(action), 0))
	if code == KEY_SPACE: return "空格"
	if code == KEY_ESCAPE: return "Esc"
	return OS.get_keycode_string(code) if code != 0 else ""

static func _ensure_loaded() -> void:
	if not _records.is_empty(): return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not parsed is Dictionary or not parsed.get("tips") is Array:
		push_error("加载提示目录格式无效。")
		return
	var seen := {}
	for value: Variant in parsed.tips:
		if not value is Dictionary or str(value.get("id", "")).is_empty() or str(value.get("text", "")).is_empty():
			push_error("加载提示缺少ID或正文。")
			return
		if seen.has(value.id) or (value.has("action") and not value.has("unbound_text")):
			push_error("加载提示ID重复或缺少无按键说明。")
			return
		var short_text := str(value.get("unbound_text", value.text))
		if short_text.length() > MAX_BODY_LENGTH or not short_text.ends_with("。"):
			push_error("加载提示须以句号结束，正文最多18字。")
			return
		seen[value.id] = true
	# Publish only after the entire data set validates.
	for value: Dictionary in parsed.tips:
		_records.append(value.duplicate(true))
