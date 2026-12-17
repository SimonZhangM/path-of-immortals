extends Control
## Reusable loading presentation. Only the caller supplies progress/completion.
class LoadingDots extends Control:
	var visible_count := 1
	var spacing := 16.0
	var radius := 2.4
	func _draw() -> void:
		for index in visible_count:
			var point := Vector2(size.x * 0.5 + (index - 1) * spacing, size.y * 0.7)
			draw_circle(point + Vector2(0, 1.5), radius + 0.7, Color(0.05, 0.1, 0.15, 0.65))
			draw_circle(point, radius, Color("fff4d6"))
	func show_count(count: int) -> void:
		visible_count = count
		queue_redraw()

const CONFIG := "res://data/ui/loading_screen.json"
var _background_random := RandomNumberGenerator.new()
const Tips = preload("res://scripts/entry/loading_tip_catalog.gd")
const Sparks = preload("res://scripts/entry/loading_progress_sparks.gd")
var config: Dictionary
var canvas: Control
var background: TextureRect
var bar_background: TextureRect
var bar_frame: TextureRect
var fill: ColorRect
var fill_material: ShaderMaterial
var progress_head: TextureRect
var head_material: ShaderMaterial
var head_anchor := Vector2.ZERO
var sparks: Sparks
var caption: Label
var dots: LoadingDots
var tip_label: Label
var selected_tip: Dictionary = {}
var progress := 0.0
var elapsed := 0.0
var fill_bounds := Rect2()

func _init() -> void:
	# Presentation randomness is independent of combat and persistent menu rotation.
	_background_random.randomize()

func _ready() -> void:
	config = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	var candidates: Array = config.get("backgrounds", [config.background])
	if not candidates.is_empty():
		config.background = str(candidates[_background_random.randi_range(0, candidates.size() - 1)])
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var matte := ColorRect.new()
	matte.color = Color.BLACK
	matte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(matte)
	matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.name = "OriginalArtworkCanvas"
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.size = Vector2(config.reference_size[0], config.reference_size[1])
	add_child(canvas)
	background = _image("Background", config.background, Rect2(Vector2.ZERO, canvas.size), 0)
	_image("LoadingOrnament", config.loading_art.texture, _rect(config.loading_art.rect), 10)
	var bar := _rect(config.bar.rect)
	bar_background = _image("BarBackground", config.bar.background, bar, 10)
	var bar_scale := bar.size / Vector2(config.bar.source_size[0], config.bar.source_size[1])
	var inner := _rect(config.bar.fill_rect)
	fill_bounds = Rect2(bar.position + inner.position * bar_scale, inner.size * bar_scale)
	fill = ColorRect.new()
	fill.name = "ProgressFill"
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.position = fill_bounds.position
	fill.size = fill_bounds.size
	fill.z_index = 11
	fill_material = ShaderMaterial.new()
	fill_material.shader = preload("res://scripts/entry/loading_fill.gdshader")
	fill.material = fill_material
	canvas.add_child(fill)
	var mask_rect := Vector4(inner.position.x, inner.position.y, inner.size.x, inner.size.y) / Vector4(config.bar.source_size[0], config.bar.source_size[1], config.bar.source_size[0], config.bar.source_size[1])
	fill_material.set_shader_parameter("track_mask", bar_background.texture)
	fill_material.set_shader_parameter("mask_rect", mask_rect)
	fill_material.set_shader_parameter("track_size", fill_bounds.size)
	var head_config: Dictionary = config.bar.head
	var head_size := Vector2(head_config.size[0], head_config.size[1])
	progress_head = _image("ProgressHead", head_config.texture, Rect2(Vector2.ZERO, head_size), 12)
	var head_tex_size := progress_head.texture.get_size() if progress_head.texture != null else head_size
	if head_tex_size.x <= 0.0 or head_tex_size.y <= 0.0: head_tex_size = Vector2.ONE
	var head_scale := head_size / head_tex_size
	head_anchor = Vector2(head_config.anchor[0], head_config.anchor[1]) * head_scale
	fill_material.set_shader_parameter("head_anchor", head_anchor)
	fill_material.set_shader_parameter("curve_center", Vector2(head_config.curve_center[0], head_config.curve_center[1]) * head_scale)
	fill_material.set_shader_parameter("curve_radius", Vector2(head_config.curve_radius[0], head_config.curve_radius[1]) * head_scale)
	fill_material.set_shader_parameter("overlap", float(head_config.overlap) * head_scale.x)
	head_material = ShaderMaterial.new()
	head_material.shader = preload("res://scripts/entry/loading_head.gdshader")
	head_material.set_shader_parameter("track_mask", bar_background.texture)
	head_material.set_shader_parameter("mask_rect", mask_rect)
	head_material.set_shader_parameter("source_size", head_tex_size)
	head_material.set_shader_parameter("curve_center", Vector2(head_config.curve_center[0], head_config.curve_center[1]))
	head_material.set_shader_parameter("curve_radius", Vector2(head_config.curve_radius[0], head_config.curve_radius[1]))
	progress_head.material = head_material
	bar_frame = _image("BarFrame", config.bar.frame, bar, 13)
	sparks = Sparks.new()
	sparks.name = "ProgressSparks"
	sparks.z_index = 20
	canvas.add_child(sparks)
	var tips_frame := _image("TipsOrnament", config.tips_art.texture, _rect(config.tips_art.rect), 10)
	var caption_box := _rect(config.caption_rect)
	_add_caption_shade(caption_box)
	# Title and dots have separate centered rows; animation never moves the title.
	caption = _label("LoadingCaption", "加载中", caption_box, int(config.caption_font_size))
	dots = LoadingDots.new()
	dots.name = "LoadingDots"
	var dots_box := _rect(config.dots_rect)
	dots.position = Vector2(caption_box.get_center().x - dots_box.size.x * 0.5, dots_box.position.y)
	dots.size = dots_box.size
	dots.spacing = float(config.dots_spacing)
	dots.radius = float(config.dots_radius)
	dots.z_index = 30
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(dots)
	# In the tips artwork the inner edges of the two gold rules are at y=24 and y=77.
	tip_label = _label("TipText", "", _rect(config.tips_art.text_rect), int(config.tips_font_size))
	tip_label.reparent(tips_frame, false)
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	choose_tip()
	resized.connect(_layout)
	_layout()
	set_progress(0.0)

func _add_caption_shade(caption_box: Rect2) -> void:
	var settings: Dictionary = config.caption_shade
	var opacity := float(settings.opacity)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.65, 1.0])
	gradient.colors = PackedColorArray([
		Color(0, 0, 0, opacity), Color(0, 0, 0, opacity * 0.82),
		Color(0, 0, 0, opacity * 0.32), Color(0, 0, 0, 0)
	])
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 96
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var padding := Vector2(settings.padding[0], settings.padding[1])
	var rect := caption_box.grow_individual(padding.x, padding.y, padding.x, padding.y)
	var shade := TextureRect.new()
	shade.name = "LoadingCaptionShade"
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.position = rect.position
	shade.size = rect.size
	shade.z_index = 5
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(shade)

func _image(node_name: String, path: String, rect: Rect2, layer: int) -> TextureRect:
	var view := TextureRect.new()
	view.name = node_name
	view.texture = load(path)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.position = rect.position
	view.size = rect.size
	view.z_index = layer
	canvas.add_child(view)
	return view

func _label(node_name: String, text: String, rect: Rect2, font_size: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 30
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["SimSun", "宋体", "Noto Serif CJK SC", "serif"])
	var bold := FontVariation.new()
	bold.base_font = font
	bold.variation_embolden = 0.5
	label.add_theme_font_override("font", bold)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("fff4d6"))
	label.add_theme_color_override("font_shadow_color", Color(0.05, 0.1, 0.15, 0.85))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 2)
	canvas.add_child(label)
	return label

func choose_tip(eligible_ids: Array[String] = []) -> void:
	selected_tip = Tips.pick(eligible_ids)
	tip_label.text = "小提示：" + str(selected_tip.get("text", "")) if not selected_tip.is_empty() else ""

func set_progress(value: float) -> void:
	progress = clampf(value, 0.0, 1.0)
	if fill_material != null: fill_material.set_shader_parameter("progress", progress)
	if progress_head != null and fill_bounds.size.x > 0.0 and fill_bounds.size.y > 0.0:
		var head := Vector2(fill_bounds.position.x + fill_bounds.size.x * progress, fill_bounds.get_center().y)
		progress_head.position = head - head_anchor
		var offset := (progress_head.position - fill_bounds.position) / fill_bounds.size
		var extent := progress_head.size / fill_bounds.size
		if head_material != null:
			head_material.set_shader_parameter("head_in_track", Vector4(offset.x, offset.y, extent.x, extent.y))
		progress_head.modulate.a = smoothstep(0.0, 0.004, progress) * (1.0 - smoothstep(0.994, 1.0, progress))
	if sparks != null: sparks.update_effect(progress, elapsed, fill_bounds)

func _process(delta: float) -> void:
	advance_animation(delta)

func advance_animation(delta: float) -> void:
	if config.is_empty() or dots == null: return
	elapsed += delta
	var step_seconds := maxf(float(config.dot_step_seconds), 0.001)
	var cycle := maxf(step_seconds * 3.0 + float(config.dot_hold_seconds), step_seconds)
	var count := mini(3, int(fmod(elapsed, cycle) / step_seconds) + 1)
	dots.show_count(count)
	if fill_material != null: fill_material.set_shader_parameter("phase", elapsed)
	if sparks != null: sparks.update_effect(progress, elapsed, fill_bounds)

func _layout() -> void:
	if canvas == null: return
	var factor := minf(size.x / canvas.size.x, size.y / canvas.size.y)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (size - canvas.size * factor) * 0.5

static func _rect(value: Array) -> Rect2:
	return Rect2(value[0], value[1], value[2], value[3])
