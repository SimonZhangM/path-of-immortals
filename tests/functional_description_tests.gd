extends SceneTree
var checks := 0
var failures := 0
const OUT := "res://artifacts/functional-descriptions-20261118/"
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(label)
func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "production registry")
	var loaded := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(), "catalog")
	if not loaded.error.is_empty(): quit(1); return
	registry = loaded.state.registry
	check(registry.get_item("base.weapon.dog_claw") == null, "generic claw removed")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ItemTooltip.FUNCTIONAL_DESCRIPTIONS_PATH)).items
	check(catalog.size() == 220, "220 definitions")
	var versions := 0
	var longest_id := ""
	var longest_size := 0
	for id: String in catalog:
		var base := registry.get_item(id)
		check(base != null, "published definition exists " + id)
		for stage: String in catalog[id]:
			versions += 1
			var effective := EquipmentEnhancement.item(base, int(stage))
			var text := ItemTooltip.effect_text(effective)
			check(text == catalog[id][stage], "runtime matches approved version " + id + " / " + stage)
			check(not text.contains("收益沿用目标资格") and not text.contains("不扩大所选功法"), "removed training sentence")
			check(not text.contains("同名只取最高") and not text.contains("该资源上限"), "current vocabulary")
			var lines := text.split("\n")
			if text.contains("冷却："): check(lines[-1].begins_with("冷却："), "cooldown last")
			if int(stage) == 0 and text.length() > longest_size:
				longest_id = id
				longest_size = text.length()
	check(versions == 526, "526 versions")
	if DisplayServer.get_name() != "headless":
		root.content_scale_size = Vector2i.ZERO
		root.size = Vector2i(1920, 1080)
		var samples := [longest_id, "base.map_item.expansion_huijidun", "base.map_item.expansion_tiaoyuanchi", "base.organ.shanlang_claw"]
		for index in samples.size():
			var tooltip := ItemTooltip.new()
			root.add_child(tooltip)
			tooltip.configure(registry.get_item(samples[index]))
			tooltip.position = Vector2(40, 20)
			for frame in 5: await process_frame
			check(tooltip.description == catalog[samples[index]]["0"], "actual tooltip uses published text")
			check(tooltip.size.y <= 1040, "tooltip fits 1080p " + samples[index] + " height=" + str(tooltip.size.y))
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUT + "tooltip-%d.png" % index)
			tooltip.free()
	var report := {"checks": checks, "failures": failures, "items": catalog.size(), "versions": versions, "longest_id": longest_id}
	var file := FileAccess.open(OUT + "result.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t")); file.close()
	print("FUNCTIONAL DESCRIPTIONS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
