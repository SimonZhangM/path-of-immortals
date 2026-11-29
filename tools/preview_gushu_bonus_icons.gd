extends "res://tools/preview_gushu_card_layout.gd"
## Static top/bottom effect-list previews; no input injection or real save access.
const BONUS_OUT := "res://artifacts/gushu-positive-effects-frame-20261127"

func render_previews() -> void:
	root.get_node("SavePlaytime").set_process(false)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BONUS_OUT))
	var panel = load("res://scripts/map/map_achievement_panel.gd").new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var data := preview_data()
	panel.present(data)
	if panel.effects.get_child_count() != 0: issues.append("Zero bonuses must be hidden")
	data.effects[0].value = 15
	panel.present(data)
	if panel.effects.get_child_count() != 1 or panel.effects.get_child(0).get_child(0).name != "EffectIcon_hp":
		issues.append("Only the increased HP bonus should appear")
	await settle()
	root.get_texture().get_image().save_png(BONUS_OUT + "/only-hp.png")
	var trim: TextureRect = panel.canvas.get_node("AncientTreeInnerFrame")
	var scene: TextureRect = panel.canvas.get_node("AncientTreeIllustration")
	if trim.z_index <= scene.z_index or not trim.get_rect().get_center().is_equal_approx(panel.FRAME.size / 2):
		issues.append("Inner frame must be centered above the illustration")
	for effect: Dictionary in data.effects: effect.value = 0.1
	panel.present(data)
	var seen := {}
	for resolution in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		panel.effect_scroll.scroll_vertical = 0
		await settle()
		if panel.effects.get_child_count() != 12: issues.append("Expected twelve effects")
		for holder: Control in panel.effects.get_children():
			var slot: Control = holder.get_child(0)
			var icon := slot.get_node_or_null("BonusIcon") as TextureRect
			if icon == null or icon.texture == null:
				issues.append("Missing effect texture: " + slot.name)
				continue
			seen[icon.texture.resource_path] = true
			var texture_image := icon.texture.get_image()
			if not texture_image.has_mipmaps(): issues.append("Missing mipmaps: " + slot.name)
			if not icon.get_rect().get_center().is_equal_approx(slot.size / 2): issues.append("Off-center icon: " + slot.name)
			if slot.size != Vector2(29,29) or slot.get_rect().end.x >= holder.get_child(1).position.x:
				issues.append("Icon/text overlap: " + slot.name)
		root.get_texture().get_image().save_png("%s/effects-top-%d.png" % [BONUS_OUT,resolution.x])
		panel.effect_scroll.scroll_vertical = 10000
		await settle()
		root.get_texture().get_image().save_png("%s/effects-bottom-%d.png" % [BONUS_OUT,resolution.x])
	if seen.size() != 12: issues.append("Expected twelve unique effect textures")
	print("GUSHU BONUS ICONS: ", seen.size(), " textures; 5 images; empty/single/fractional bonuses and frame checked; ", issues.size(), " issues")
	for issue in issues: push_error(issue)
	panel.free()
	quit(0 if issues.is_empty() else 1)
