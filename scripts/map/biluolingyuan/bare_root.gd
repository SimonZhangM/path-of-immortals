extends RefCounted
## The jade is painted into both N35 images. Cover only the spot below
## the root, independent of the optional wind and running water passes.
const SPRING := Rect2(372, 168, 50, 100)
const TOAD := Rect2(544, 194, 50, 80)

static func show_on(art: CanvasItem, collected: bool) -> void:
	var patch := art.get_node_or_null("BareRoot") as TextureRect
	if patch != null:
		patch.visible = collected
		return
	if not collected: return
	var region := AtlasTexture.new()
	region.atlas = art.texture
	region.region = TOAD if art is TextureRect else SPRING
	var rock := ShaderMaterial.new()
	rock.shader = preload("bare_root.gdshader")
	rock.set_shader_parameter(&"encounter", art is TextureRect)
	patch = TextureRect.new()
	patch.name = "BareRoot"
	patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	patch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	patch.texture = region
	patch.material = rock
	art.add_child(patch)
	if art is TextureRect:
		# The encounter illustration is fitted to its native aspect on resize.
		var extent := region.atlas.get_size()
		patch.anchor_left = TOAD.position.x / extent.x
		patch.anchor_top = TOAD.position.y / extent.y
		patch.anchor_right = TOAD.end.x / extent.x
		patch.anchor_bottom = TOAD.end.y / extent.y
	else:
		patch.position = SPRING.position
		patch.size = SPRING.size
