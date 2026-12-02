extends SceneTree
## Static layout previews only. No input injection, claims or save reads/writes.
const OUTPUT := "res://artifacts/gushu-card-layout"
const Achievements = preload("res://scripts/core/game_achievements.gd")
var issues: Array[String] = []
var icon_series: Dictionary = {}
var image_count := 0

func _initialize() -> void:
	call_deferred("render_previews")

func settle() -> void:
	for frame in 5: await process_frame
	await RenderingServer.frame_post_draw

func preview_data() -> Dictionary:
	var data := {"entries":[], "effects":[], "completed":1, "total":0}
	for source: Dictionary in Achievements.catalog().entries:
		var row := source.duplicate(true)
		row.tiers = []
		var divisor := 60000000 if source.metric == "training_usec" else 3600000 if source.metric == "playtime_ms" else 1
		for index in source.tiers.size():
			var tier: Dictionary = source.tiers[index].duplicate(true)
			if tier.available: data.total += 1
			if not tier.available and not source.get("preview", false): continue
			tier.completed = source.metric == "realm"
			tier.ready = tier.available and index == 0 and not tier.completed
			tier.tier_number = index + 1
			tier.tier_count = source.tiers.size()
			tier.progress = tier.target if tier.ready or tier.completed else 0
			tier.display_target = float(tier.target) / divisor
			tier.display_progress = float(tier.progress) / divisor
			tier.condition = str(tier.get("condition", source.condition_template)).replace("{target}", str(int(tier.display_target)))
			row.tiers.append(tier)
		if not row.tiers.is_empty(): data.entries.append(row)
	data.effects = Achievements.effect_summary({"growth":CultivationGrowth.initial(1), "achievements":Achievements.initial()})
	return data

func render_previews() -> void:
	root.get_node("SavePlaytime").set_process(false)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var backdrop := TextureRect.new()
	backdrop.texture = load("res://assets/map-quyu-qingshizhen.webp")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = load("res://scripts/map/map_achievement_panel.gd").new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var data := preview_data()
	panel.present(data)
	for resolution in [Vector2i(1920,1080), Vector2i(2560,1440)]:
		root.size = resolution
		for tab: Dictionary in panel.layout.tabs:
			var category: String = tab.id
			panel.select_category(category)
			await settle()
			for card in panel.cards.values():
				var icon := card.get_node_or_null("AchievementIconSlot/SeriesIcon") as TextureRect
				if icon == null or icon.texture == null or not icon.texture.get_image().has_mipmaps():
					issues.append("Missing imported/mipmapped series icon: " + str(card.tier.id))
				else:
					icon_series[icon.texture.resource_path] = true
				var skin: TextureRect = card.get_node("AuthoredCardBackground")
				if not skin.size.is_equal_approx(skin.texture.region.size) or skin.material != null:
					issues.append("Authored card must retain its aspect and untouched texture: " + str(card.tier.id))
				if card.reward_box.get_rect().end.x > card.size.x - 8 or card.reward_box.get_rect().end.y > card.size.y - 4:
					issues.append("Reward overflow: %s %s" % [card.tier.id, card.reward_box.get_rect()])
			var page := 0
			while true:
				root.get_texture().get_image().save_png("%s/%s-%d-page%d.png" % [OUTPUT,category,resolution.x,page+1])
				image_count += 1
				var current: int = panel.list_scroll.scroll_vertical
				panel.list_scroll.scroll_vertical += 456
				await settle()
				if panel.list_scroll.scroll_vertical == current: break
				page += 1
	if icon_series.size() != data.entries.size(): issues.append("Expected a distinct texture for each visible series")
	print("GUSHU STATIC PREVIEW: ", image_count, " images; ", icon_series.size(), " series icons; ", issues.size(), " layout issues")
	for issue in issues: push_error(issue)
	panel.free()
	backdrop.free()
	quit(0 if issues.is_empty() else 1)
