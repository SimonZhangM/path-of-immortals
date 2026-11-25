extends Control
## Read-only result layer: same orb art/layouts as creation, anchored to scene pixels.
const CONFIG := preload("res://scripts/entry/root_selection_panel.gd").CONFIG
var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
var orbs: Array[TextureRect] = []
var region := Rect2()
var source_size := Vector2.ONE
const REVEAL_SECONDS := 2.0
var _reveal: Tween
var _elements: Array = []

func _init() -> void:
	name = "RootTestResult"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 7:
		var orb := TextureRect.new()
		orb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		orb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		orb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(orb)
		orbs.append(orb)
	hide()

func present(spec: Dictionary, line: int, image_size: Vector2) -> void:
	var should_show: bool = not spec.is_empty() and line>=int(spec.get("start_line",0)) and not spec.get("elements",[]).is_empty()
	if not should_show:
		dismiss()
		return
	var entering: bool = not visible or _elements!=spec.elements
	for orb in orbs: orb.hide()
	show()
	_elements = spec.elements.duplicate()
	source_size = image_size
	var r: Array = spec.region
	region = Rect2(r[0],r[1],r[2],r[3])
	var elements: Array = spec.elements
	var count := elements.size()
	# Formal creation uses 1–5. Legacy seven-root fixtures remain truthfully visible.
	var layout: Dictionary = config.orb_layouts.get(str(count),{"size":0.27,"centers":[[.2,.22],[.5,.22],[.8,.22],[.2,.54],[.5,.54],[.8,.54],[.5,.82]]})
	var half: float = layout.size*.5
	# Center the whole group; retain its previous icon sizes and spacing.
	var low := Vector2.ONE
	var high := Vector2.ZERO
	for i in count:
		var center := Vector2(layout.centers[i][0],layout.centers[i][1]*.86)
		low = low.min(center)
		high = high.max(center)
	var shift := Vector2.ONE*.5-(low+high)*.5
	for i in count:
		var center: Array = layout.centers[i]
		var key: String = elements[i]
		if count==4: key = "pseudo_four"
		elif count==5: key = "pseudo_five"
		orbs[i].texture = load(config.orb_textures[key])
		orbs[i].set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		orbs[i].anchor_left = center[0]-half+shift.x
		orbs[i].anchor_right = center[0]+half+shift.x
		orbs[i].anchor_top = (center[1]-half)*.86+shift.y
		orbs[i].anchor_bottom = (center[1]+half)*.86+shift.y
		orbs[i].show()
	update_layout()
	if entering:
		if _reveal!=null: _reveal.kill()
		modulate.a = 0
		_reveal = create_tween().set_ignore_time_scale(true)
		_reveal.tween_property(self,"modulate:a",1.0,REVEAL_SECONDS)

func dismiss() -> void:
	if _reveal!=null: _reveal.kill()
	_reveal = null
	_elements.clear()
	modulate.a = 0
	hide()

func update_layout() -> void:
	if not visible or get_parent()==null: return
	var window_size: Vector2 = get_parent().size
	# Match KEEP_ASPECT_COVERED, including its centered crop.
	var factor := maxf(window_size.x/source_size.x,window_size.y/source_size.y)
	var drawn := source_size*factor
	position = (window_size-drawn)*.5+region.position*drawn
	size = region.size*drawn
