extends CanvasLayer
## Rendering/input only. The router owns loading and authoritative save validation.
const FADE_SECONDS := 0.4
const Opening = preload("res://scripts/entry/new_game_opening.gd")
var opening: Opening
var cover: ColorRect
var cover_image: Texture2D
var backdrop: TextureRect
var caption: Label
var ellipsis: Label
var row: HBoxContainer
var elapsed := 0.0
var ticks := 0
var max_frame_ms := 0.0
var _last_tick := 0
var _fading := false
var illustrated := false
var loading_view: Control
var progress := 0.0

static func show_for(tree: SceneTree, image: Texture2D = null, use_illustrated := false, new_game := false) -> CanvasLayer:
	var existing := tree.root.get_node_or_null("GameLoadingOverlay")
	if existing != null:
		if existing.is_queued_for_deletion() or existing.get("_fading") == true:
			existing.name = "GameLoadingOverlayClosing"
		else:
			return existing
	var overlay = load("res://scripts/entry/game_loading_overlay.gd").new()
	overlay.name = "GameLoadingOverlay"
	overlay.cover_image = image
	if new_game and DisplayServer.get_name() != "headless" and ResourceLoader.exists(Opening.CLIP):
		var stream := load(Opening.CLIP) as VideoStream
		if stream != null:
			overlay.opening = Opening.new()
			overlay.opening.video.stream = stream
	overlay.illustrated = use_illustrated and overlay.opening == null
	tree.root.add_child(overlay)
	return overlay

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	cover = ColorRect.new()
	cover.color = Color.BLACK
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_last_tick = Time.get_ticks_usec()
	if opening != null:
		cover.color = Color("061113")
		cover.modulate.a = 0.0
		cover.add_child(opening)
		return
	if illustrated:
		loading_view = load("res://scripts/entry/loading_screen.gd").new()
		loading_view.name = "LoadingScreen"
		cover.add_child(loading_view)
		loading_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		loading_view.set_progress(progress)
		return
	if cover_image != null:
		backdrop = TextureRect.new()
		backdrop.texture = cover_image
		backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cover.add_child(backdrop)
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(row)
	var font := preload("res://scripts/ui/ui_fonts.gd").simsun()
	for text in ["正在进入苍澜界", "…"]:
		var label := Label.new()
		label.text = text
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", font)
		label.add_theme_color_override("font_color", Color("e6d5aa"))
		label.add_theme_color_override("font_shadow_color", Color.BLACK)
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.add_theme_constant_override("shadow_outline_size", 3)
		row.add_child(label)
	caption = row.get_child(0)
	ellipsis = row.get_child(1)
	cover.resized.connect(_layout)
	_layout()

func set_progress(value: float) -> void:
	if not is_finite(value): return
	progress = maxf(progress, clampf(value, 0.0, 1.0))
	if opening != null: opening.set_progress(progress)
	if loading_view != null: loading_view.set_progress(progress)

func _layout() -> void:
	var font_size := maxi(18, roundi(36.0 * minf(cover.size.x/2560.0, cover.size.y/1440.0)))
	caption.add_theme_font_size_override("font_size", font_size)
	ellipsis.add_theme_font_size_override("font_size", font_size)

func _process(delta: float) -> void:
	elapsed += delta
	ticks += 1
	var now := Time.get_ticks_usec()
	if not _fading: max_frame_ms = maxf(max_frame_ms, (now-_last_tick)/1000.0)
	_last_tick = now
	if ellipsis != null:
		ellipsis.modulate.a = 0.3 + 0.7 * (0.5 + 0.5 * sin(elapsed * TAU / 1.2))

func _input(event: InputEvent) -> void:
	if opening != null and opening.allow_skip_gui(event): return
	get_viewport().set_input_as_handled()

func fade_from_creation() -> void:
	if not is_inside_tree(): return
	preload("res://scripts/entry/entry_music.gd").finish_for(get_tree(), FADE_SECONDS)
	var tween := create_tween().set_ignore_time_scale(true)
	tween.tween_property(cover, "modulate:a", 1.0, FADE_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished

func reveal() -> void:
	if _fading: return
	_fading = true
	if not is_inside_tree():
		queue_free()
		return
	var outgoing: CanvasItem = cover
	if illustrated:
		# Fade one composite. Fading the frame and the rectangular track separately
		# exposes the ends hidden under the gold caps, even with identical timing.
		var page := CanvasGroup.new()
		page.name = "LoadingPageFade"
		add_child(page)
		cover.reparent(page, false)
		# CanvasGroup is a Node2D, so the cover loses its viewport anchor reference.
		cover.size = get_viewport().get_visible_rect().size
		get_viewport().size_changed.connect(func(): cover.size = get_viewport().get_visible_rect().size)
		outgoing = page
	var tween := create_tween().set_ignore_time_scale(true)
	var opacity := ^"self_modulate:a" if illustrated else ^"modulate:a"
	tween.tween_property(outgoing, opacity, 0.0, FADE_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	queue_free()
