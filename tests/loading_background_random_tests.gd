extends SceneTree

const Loading = preload("res://scripts/entry/loading_screen.gd")
const OUT := "res://artifacts/loading-random-20261128/"
const SHANMEN := "res://assets/UI-loadingbg-shanmenyuanwang.webp"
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
	DirAccess.make_dir_recursive_absolute(OUT)
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i.ZERO
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Loading.CONFIG))
	var paths: Array = config.backgrounds
	check(paths.size() == 10, "exactly ten loading backgrounds")
	var unique := {}
	for path in paths:
		unique[path] = true
		var texture := load(path) as Texture2D
		check(texture != null and texture.get_size() == Vector2(2784, 1566), "full-size imported background: " + path)
		check(texture.get_image().has_mipmaps(), "background mipmaps: " + path)
	check(unique.size() == 10 and unique.has(SHANMEN), "ten unique paths include final Shanmen")
	# A legacy cycle file must not affect random selection or be overwritten.
	var sentinel := ConfigFile.new()
	sentinel.set_value("background", "next_index", 7)
	sentinel.save("user://loading_background.cfg")
	var before := FileAccess.get_file_as_bytes("user://loading_background.cfg")
	var selections: Array[String] = []
	for sample in 24:
		var test_seed := 1000 + sample / 2
		var expected_random := RandomNumberGenerator.new()
		expected_random.seed = test_seed
		var expected := str(paths[expected_random.randi_range(0, paths.size() - 1)])
		var view := Loading.new()
		view._background_random.seed = test_seed
		root.add_child(view)
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		check(view.background.texture.resource_path == expected, "each fresh loading screen samples its independent RNG")
		selections.append(expected)
		view.set_progress(0.65)
		view.advance_animation(2.0)
		view.choose_tip()
		check(view.background.texture.resource_path == expected, "progress animation and tips do not reroll background")
		view.free()
	check(selections[0] == selections[1], "consecutive identical draws are allowed")
	check(FileAccess.get_file_as_bytes("user://loading_background.cfg") == before, "legacy rotation state untouched")
	var seed_for_shanmen := 0
	var probe := RandomNumberGenerator.new()
	while true:
		probe.seed = seed_for_shanmen
		if paths[probe.randi_range(0, paths.size() - 1)] == SHANMEN: break
		seed_for_shanmen += 1
	var final_view := Loading.new()
	final_view._background_random.seed = seed_for_shanmen
	root.add_child(final_view)
	final_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	final_view.set_progress(0.65)
	final_view.set_process(false)
	for frame in 4: await process_frame
	var imported := final_view.background.texture.get_image()
	imported.clear_mipmaps()
	imported.convert(Image.FORMAT_RGBA8)
	var original := Image.load_from_file(SHANMEN)
	original.convert(Image.FORMAT_RGBA8)
	check(imported.get_data() == original.get_data(), "imported texture matches user's final WebP pixels")
	check(final_view.get_global_rect().encloses(final_view.bar_frame.get_global_rect()), "progress bar stays within screen")
	check(final_view.get_global_rect().encloses(final_view.tip_label.get_global_rect()), "tip stays within screen")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT + "shanmen-loading-1920.jpg", 0.94)
	var result := FileAccess.open(OUT + "result.json", FileAccess.WRITE)
	result.store_string(JSON.stringify({"checks": checks, "failures": failures, "selections": selections}, "\t"))
	result.close()
	final_view.free()
	print("LOADING_RANDOM_CHECKS=", checks, " FAILURES=", failures)
	quit(1 if failures else 0)
