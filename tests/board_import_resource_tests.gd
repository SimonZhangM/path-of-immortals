extends "res://tests/single_task_tracking_tests.gd"
const CONFIG := "res://data/boards/bag.json"
const PACKED_TEXTURE := "res://board_import_test/bag.webp"
const COMPILED := "res://board_import_test/bag.ctex"
var directory: String
var pack_number := 0

func mount_board(definition: Dictionary, texture_source := "", include_pixels := true) -> bool:
	pack_number += 1
	var path := directory + str(pack_number) + ".pck"
	var json_path := directory + "bag.json"
	var file := FileAccess.open(json_path, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(definition))
	file.close()
	var pack := PCKPacker.new()
	if pack.pck_start(path) != OK or pack.add_file(CONFIG, json_path) != OK: return false
	if not texture_source.is_empty():
		var remap := ConfigFile.new()
		if remap.load(texture_source + ".import") != OK: return false
		var original: String = remap.get_value("remap", "path")
		remap.set_value("remap", "path", COMPILED)
		var import_path := directory + "bag.import"
		if remap.save(import_path) != OK: return false
		if pack.add_file(PACKED_TEXTURE + ".import", import_path) != OK: return false
		if include_pixels and pack.add_file(COMPILED, original) != OK: return false
	return pack.flush() == OK and ProjectSettings.load_resource_pack(path, true)

func check_registry_cases(definition: Dictionary, registry: ContentRegistry) -> void:
	var source: String = definition.texture
	for path: String in ["res://board_import_test/missing.webp", "res://assets/battle.mp3"]:
		definition.texture = path
		check(mount_board(definition), "mount invalid board fixture")
		check(not registry.load_base_content() and ("Missing board texture: " + path) in registry.errors, "reject missing or wrong type " + path)
	definition.pending_art = true
	definition.texture = ""
	check(mount_board(definition) and registry.load_base_content(), "pending art may omit a texture")
	definition.texture = "res://board_import_test/missing.webp"
	check(mount_board(definition) and not registry.load_base_content(), "pending art with an explicit invalid texture is rejected")
	definition.pending_art = false
	definition.texture = PACKED_TEXTURE
	check(mount_board(definition, source, false) and not registry.load_base_content(), "reject orphaned import without pixels")
	check(mount_board(definition, source), "mount imported texture without source WebP")

func run() -> void:
	directory = "user://board-import-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	var definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	var registry := ContentRegistry.new()
	var exported := OS.get_environment("BOARD_IMPORT_TEST_PCK")
	if exported.is_empty():
		check_registry_cases(definition, registry)
	else:
		check(ProjectSettings.load_resource_pack(exported, true), "mount editor-exported board PCK")
	check(not FileAccess.file_exists(PACKED_TEXTURE) and ResourceLoader.exists(PACKED_TEXTURE, "Texture2D"), "resource-only PCK fixture")
	check(registry.load_base_content(), "registration reads packed texture: " + str(registry.errors))
	var texture := ResourceLoader.load(PACKED_TEXTURE) as Texture2D
	check(texture != null and texture.get_width() == int(definition.source_size[0]), "packed pixels load at the configured size")
	if DisplayServer.get_name() != "headless" and failures == 0:
		root.get_node("GameSettings").apply_values({"background_pause": false})
		var router = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
		router.inventory_save_path = directory + "entry.json"
		router.defer_map_music = true
		root.add_child(router)
		current_scene = router
		var deadline := Time.get_ticks_msec() + 30000
		while is_instance_valid(router) and Time.get_ticks_msec() < deadline: await process_frame
		var arrived := current_scene
		check(arrived != null and arrived.has_method("activate_location") and arrived._location_active and arrived.startup_error.is_empty() and arrived.loadout.board.texture_path == PACKED_TEXTURE, "configured main scene enters a playable map with the PCK board")
		if arrived != null and arrived.has_method("deactivate_location"):
			arrived.deactivate_location()
			arrived.queue_free()
			await settle()
	print("BOARD IMPORT RESOURCE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
