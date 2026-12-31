extends MapItemArtwork

var _sweep: ColorRect
var _paint: ShaderMaterial

# The sweep is a child of the art so that numbers and spell-ready particles
# drawn by the inventory remain above it. Its bounds follow the whole footprint.
func update_sweep(rect: Rect2, sim: BattleSimulation, item: ItemData, id: String, registry: ContentRegistry, enabled: bool) -> int:
	var entry_left := 0
	var progress := 1.0
	if enabled and sim.state.phase == GameState.Phase.BATTLE and sim.state.item_runtime.has(id):
		entry_left = sim.cooling_remaining_usec(id)
		if entry_left > 0:
			progress = 0.0
		elif not sim.state.item_runtime[id].get("manual_spell_ready", false):
			progress = sim.activation_progress(id)
	set_sweep_progress(rect, item, registry, progress)
	return entry_left

func hide_sweep() -> void:
	if _sweep != null: _sweep.hide()

# Battle and breakthrough supply their own presentation time. The shader's
# light widths are in battle design pixels even on the larger breakthrough canvas.
func set_sweep_progress(rect: Rect2, item: ItemData, registry: ContentRegistry, progress: float, design_scale := 1.0) -> void:
	if progress >= 1.0:
		hide_sweep()
		return
	if _sweep == null:
		_sweep = ColorRect.new()
		_sweep.name = "CooldownSweep"
		_sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://scripts/ui/battle_cooldown_sweep.gdshader")
		_paint.set_shader_parameter("sector", item.category == "spell")
		_paint.set_shader_parameter("tint", CooldownRing.tint(registry, item.element) if item.category == "spell" else Color.WHITE)
		_sweep.material = _paint
		add_child(_sweep)
	_sweep.position = rect.position - position
	_sweep.size = rect.size
	_paint.set_shader_parameter("extent", rect.size / design_scale)
	_paint.set_shader_parameter("progress", progress)
	_sweep.show()
