extends SceneTree
## Core maintenance invariants. The explicit CLI is also exercised externally.
const Maintenance = preload("res://tools/save_maintenance.gd")
const Spells = preload("res://tools/grant_test_combat_spells.gd")
const Books = preload("res://tools/grant_test_cultivation_books.gd")
const Equipment = preload("res://tools/prepare_test_enhancement_inventory.gd")
const Growth = preload("res://tools/migrate_cultivation_growth.gd")
const Files = preload("res://scripts/entry/save_file.gd")
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Saves = preload("res://tests/fixtures/isolated_save.gd")
const HOME := "base.warehouse.qingshizhen.home"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	var directory := Saves.begin()
	var registry := ContentRegistry.new()
	if directory.is_empty() or not registry.load_base_content(): quit(1); return
	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	if not made.error.is_empty(): push_error(made.error); quit(1); return
	var state: MapLoadoutState = made.state
	check(state.restore(state.snapshot()).is_empty(), "initialize existing save")
	_check_identity(state)
	_check_formal(state, directory.path_join("formal.json"))
	_check_slots(state)
	_check_ownership(state)
	_check_export(state, directory.path_join("legacy.json"))
	print("SAVE MAINTENANCE 1002: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _check_identity(state: MapLoadoutState) -> void:
	var raw := state.snapshot()
	raw.content_grants[Books.RECEIPT] = true
	for test_flag in [false, true]:
		raw.is_test_save = test_flag
		raw.new_game_version = 1 if test_flag else 0
		if test_flag: raw.growth.roots = ["water"] # Keep the formal version valid while testing grant policy.
		var made := MapLoadoutStore.candidate_from_snapshot(state, raw)
		check(made.error.is_empty(), "existing receipt still readable")
		if not made.error.is_empty(): return
		var other: MapLoadoutState = made.state
		check(other.content_grants[Books.RECEIPT], "no revocation")
		check(not Spells.prepare(other).error.is_empty(), "no spell bypass")
		check(not Books.prepare(other).error.is_empty(), "no book bypass")
		check(not Equipment.prepare(other).error.is_empty(), "no supply bypass")
	raw.erase("is_test_save")
	raw.erase("new_game_version")
	raw.growth.roots = state.growth.roots.duplicate()
	var old := MapLoadoutStore.candidate_from_snapshot(state, raw)
	check(old.error.is_empty() and old.state.is_test_save, "dedicated historical receipt identifies an unmarked fixture")
	check(Spells.prepare(old.state).error.is_empty(), "historical test can receive spells")
	raw.content_grants.erase(Books.RECEIPT)
	var unmarked := MapLoadoutStore.candidate_from_snapshot(state, raw)
	check(unmarked.error.is_empty() and not unmarked.state.is_test_save, "ordinary grants never identify a test")

func _check_formal(state: MapLoadoutState, path: String) -> void:
	var registry := ContentRegistry.new()
	if not registry.load_base_content(): check(false, "formal registry"); return
	var made := preload("res://scripts/entry/new_game_state.gd").create(
		{"full_name": "林溪", "gender": "female", "root_selection": {"elements": ["water"]}}, registry)
	check(made.error.is_empty(), "create single-root character")
	if not made.error.is_empty(): return
	var raw: Dictionary = made.state.snapshot()
	raw.erase("content_grants")
	var loaded := MapLoadoutStore.candidate_from_snapshot(state, raw)
	check(loaded.error.is_empty() and loaded.state.snapshot().owned_units == raw.owned_units, "no legacy packs in a formal save")
	check(Files.write(path, raw) == OK, "formal fixture")
	var args := PackedStringArray(["--source=" + path])
	var preview := Maintenance.execute(args, "migrate_cultivation_growth", Growth.prepare)
	check(preview.error.is_empty() and preview.report.added_units == 0 and preview.report.roots == ["water"], "preserve formal roots and ownership")
	raw.erase("growth")
	check(Files.write(path, raw) == OK, "incomplete formal fixture")
	check(not Maintenance.execute(args, "migrate_cultivation_growth", Growth.prepare).error.is_empty(), "do not infer formal growth from test defaults")

func _check_slots(state: MapLoadoutState) -> void:
	for path: String in [Slots.auto_path, Slots.quick_path(), Slots.working_path()]:
		var alias := path.get_base_dir().path_join(path.get_file().to_upper())
		var windows := OS.get_name() == "Windows"
		check(Slots.same_path(path, alias) == windows, "platform path comparison")
		check(Slots.same_path(path, ProjectSettings.globalize_path(path)), "absolute path")
		if not windows: continue
		if Slots.is_working(path):
			check(Slots.is_working(alias) and not Slots.is_snapshot(alias), "work alias")
			continue
		check(Files.write(path, state.snapshot()) == OK, "isolated slot")
		var digest := FileAccess.get_sha256(path)
		check(not MapLoadoutStore.save(state, alias).is_empty(), "case alias cannot overwrite a snapshot")
		check(FileAccess.get_sha256(path) == digest and not FileAccess.file_exists(path + ".bak"), "no rotation")

func _check_ownership(state: MapLoadoutState) -> void:
	var raw := state.snapshot()
	var sword := "owned.base.map_item.t01_0028.0"
	raw.placements = [{"instance_id": sword, "item_id": raw.owned_units[sword], "cell": [0, 0], "unit_ids": [sword]}]
	raw.formations = [{"id": "old", "name": "旧阵", "icon": state.formation_icons.front(), "layout": {"placements": raw.placements.duplicate(true)}}]
	var grants := {"t01.115.v1": "hemostatic_pill", "qinglan.boards.v1": "qinglan_board_1", "starter.bag.v1": "bag_board"}
	for receipt: String in grants:
		var saved := raw.duplicate(true)
		var item: String = "base.map_item." + grants[receipt]
		var id := "owned." + item + ".0"
		saved.content_grants.erase(receipt)
		var unchanged := MapLoadoutStore.candidate_from_snapshot(state, saved)
		check(unchanged.error.is_empty() and unchanged.state.snapshot().owned_units == raw.owned_units, "item present " + receipt)
		saved.owned_units[id] = "base.map_item.detox_powder"
		saved.owned_units[id + ".migration.1"] = "base.map_item.detox_powder"
		saved.warehouses = {HOME: {id: saved.owned_units[id]}}
		var made := MapLoadoutStore.candidate_from_snapshot(state, saved)
		check(made.error.is_empty(), "restore " + receipt + " " + made.error)
		if not made.error.is_empty(): continue
		var result: Dictionary = made.state.snapshot()
		var expected: Dictionary = saved.owned_units.duplicate()
		expected[id + ".migration.2"] = item
		check(result.owned_units == expected and result.content_grants[receipt], "preserve both occupied IDs and add exactly one")
		check(result.warehouses == saved.warehouses and result.placements == raw.placements and result.formations == raw.formations, "preserve references")
		var again := MapLoadoutStore.candidate(made.state)
		check(again.error.is_empty() and again.state.snapshot() == result, "stable second restore")

func _check_export(state: MapLoadoutState, source: String) -> void:
	var raw := state.snapshot()
	raw.erase("learning")
	raw.growth.roots = ["water"]
	raw.spirit_stones = 9007199254740995
	raw.save_info = {"save_kind": "session", "playtime_ms": 2300}
	var side := source + ".cultivation.json"
	var knowledge := CultivationKnowledge.new()
	check(knowledge.record_achievement(state.registry.library, "base.cultivation_book.fire_04", 1, 1), "legacy learning")
	check(Files.write(source, raw) == OK and CultivationStore.save(knowledge, side + ".bak").is_empty(), "legacy files")
	var source_hash := FileAccess.get_sha256(source)
	var side_hash := FileAccess.get_sha256(side + ".bak")
	var arg := "--source=" + source
	for args in [[], ["--source=" + source + ".missing"], [arg, arg], [arg, "--apply"], [arg, "--output=" + source], [arg, "--export", "--dry-run"]]:
		check(not Maintenance.options(PackedStringArray(args)).error.is_empty(), "reject unsafe arguments")
	var dry := Maintenance.execute([arg], "migrate_cultivation_growth", Growth.prepare)
	check(dry.error.is_empty() and not dry.report.exported and not dry.report.has("candidate"), "default preview " + dry.error)
	var result := Maintenance.execute([arg, "--export"], "migrate_cultivation_growth", Growth.prepare)
	check(result.error.is_empty(), "publish " + result.error)
	if not result.error.is_empty() or not dry.error.is_empty(): return
	var path: String = result.report.candidate
	var report := path.get_base_dir().path_join("report.json")
	var candidate := Files.read(path)
	check(Files.read(report).get("candidate_sha256") == FileAccess.get_sha256(path) and dry.report.candidate_sha256 == result.report.candidate_sha256, "report, preview and disk agree")
	# Compare nested numbers in the same representation (JSON reads them as floats).
	check(candidate.get("spirit_stones") == "9007199254740995", "exact balance beyond JSON's safe integer range")
	check(candidate.get("save_info") == Files.read(source).save_info, "original save metadata")
	check(candidate.growth.roots == ["water"], "do not replace selected roots")
	check(candidate.learning == Files.read(side + ".bak"), "standalone learning from backup")
	check(FileAccess.get_sha256(source) == source_hash and FileAccess.get_sha256(side + ".bak") == side_hash, "source and sidecar unchanged")
	# Remove only this run's two verified outputs, never enumerate other runs.
	if path.begins_with(Maintenance.OUTPUT + "/migrate_cultivation_growth-") and path.get_file() == "candidate.json":
		for file in [path, report, path.get_base_dir()]:
			check(DirAccess.remove_absolute(ProjectSettings.globalize_path(file)) == OK, "remove own export")
	check(Files.write(side, {"invalid": true}) == OK, "malformed primary")
	check(not Maintenance.execute([arg], "migrate_cultivation_growth", Growth.prepare).error.is_empty(), "corrupt primary cannot silently fall back")
	check(Files.write(source, candidate) == OK and Maintenance.execute([arg], "migrate_cultivation_growth", Growth.prepare).error.is_empty(), "embedded learning overrides corrupt sidecar")
