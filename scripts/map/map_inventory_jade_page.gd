extends SubViewport

# Each page is rasterized once, never sampled back onto the CPU. The screen
# retains only the pages in its scrolling window, independent of bag capacity.
const TILE := Vector2i(176, 210)
const ROWS := 4
const SHADER := preload("res://scripts/map/map_inventory_jade.gdshader")
var _keys: Array[String] = []

func _init() -> void:
	disable_3d = true
	gui_disable_input = true
	render_target_update_mode = UPDATE_DISABLED

func bind_page(grid: Container, start: int, columns: int) -> void:
	var layout := Vector2i(columns, ROWS)
	var total := mini(columns * ROWS, grid.get_child_count() - start)
	var changed := size != layout * TILE
	if changed:
		size = layout * TILE
		_keys.resize(columns * ROWS)
	for i in total:
		var card := grid.get_child(start + i) as MapInventoryItemCard
		if card == null or card.background == null or card.jade_level == 0: continue
		var cell := Vector2i(i % columns, i / columns)
		card.bind_jade(get_texture(), Vector4(float(cell.x)/columns, float(cell.y)/ROWS, 1.0/columns, 1.0/ROWS))
		var key := "%s/%s" % [card.entry.id,card.jade_level]
		if _keys[i] == key: continue
		changed = true
		_keys[i] = key
		while get_child_count() <= i:
			var tile := ColorRect.new()
			tile.size = TILE
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.material = ShaderMaterial.new()
			tile.material.shader = SHADER
			tile.hide()
			add_child(tile)
		var surface := get_child(i) as ColorRect
		surface.show()
		surface.position = cell * TILE
		var dye: Color = MapItemQuality.COLORS[card.jade_level - 1]
		var rng := RandomNumberGenerator.new()
		rng.seed = String(card.entry.id).hash()
		surface.material.set_shader_parameter("ink",Vector4(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
		surface.material.set_shader_parameter("dye",Vector3(dye.r,dye.g,dye.b))
		surface.material.set_shader_parameter("grade",float(card.jade_level))
	if changed and get_child_count() > 0:
		render_target_update_mode = UPDATE_ONCE
