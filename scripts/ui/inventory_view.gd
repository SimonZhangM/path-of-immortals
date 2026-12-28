class_name InventoryView
extends Control

signal selection_changed(item_id: String)
signal feedback(message: String)
signal board_change_requested(data: Dictionary)
signal board_layout_changed

const PULSE_DURATION := 0.24
const FLASH_SHADER := preload("res://scripts/ui/item_flash.gdshader")
const WEAPON_FEEDBACK := preload("res://scripts/ui/weapon_activation_feedback.gd")
const SpellSlotParticles := preload("res://scripts/ui/spell_slot_particles.gd")
const BattleItemArt := preload("res://scripts/ui/battle_item_artwork.gd")
const BattleRim := preload("res://scripts/ui/battle_rim.gd")
const BattleBoardRim := preload("res://scripts/ui/battle_board_rim.gd")
const BossBoardRim := preload("res://scripts/ui/boss_board_rim.gd")
var _pulses: Dictionary = {}
var _spell_bursts: Dictionary[String, float] = {}
var _delay_feedback: Dictionary = {}
var _spell_fx_time := 0.0
var _weapon_feedback: Dictionary = {}
var _weapon_binds: Dictionary = {}
var _tax_rings: Dictionary = {}

var _hover_dimensions := Vector2i.ONE
var manager: GameManager
var member_index: int = 0
var enemy_side: bool = false
var compact: bool = false
var show_cooldown_badges := true:
	set(value):
		if show_cooldown_badges == value: return
		show_cooldown_badges = value
		if not value:
			_clear_weapon_feedback()
			_spell_bursts.clear()
		queue_redraw()
var display_side: float = 0.0
var input_art_bounds_only := false
var inventory: InventoryState:
	get:
		if manager == null:
			return null
		return (manager.enemies if enemy_side else manager.party)[member_index].inventory
var selected_instance: String = ""
var _grab_offset := Vector2i.ZERO
var _hover_cell := Vector2i(-100, -100)
var _hover_valid: bool = false
var _hover_swap := false
const LinkOverlay = preload("res://scripts/ui/board_link_overlay.gd")
var links: LinkOverlay
var _drag_instance: String = ""
var _hover_item: ItemData
var _drag_preview: ItemDragPreview
var _generation: int = 0
var _native_drag_active: bool = false
var _textures: Dictionary = {}
var _artworks: Dictionary = {}
var _board_art: TextureRect
var _decorations := true
var _board_rim: BattleRim
var _frost_layer: TextureRect
var _frost_recipient: PartyMemberState
var _frost_started_usec: int
var _last_time_usec: int = -1
var board_layout := BoardLayout.plain()
var board_texture: Texture2D
var _tooltip_entry: Dictionary = {}
var replay_mode := false:
	set(value):
		if replay_mode == value: return
		replay_mode = value
		_sync_links()
var replay_filter := "all"
var replay_tooltip_center: Callable
const ReplayFormat = preload("res://scripts/presentation/battle_replay_format.gd")
var _replay_font: FontVariation
const REPLAY_VEIL := Color(0.125, 0.145, 0.173, 0.55)
const REPLAY_ICON_SIDE := ReplayFormat.ICON_SIDE

func _ready() -> void:
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "battle_decorations", _set_decorations)
	ItemTooltipHost.bind(self, _tooltip_key_at, build_item_tooltip)
	custom_minimum_size = Vector2(220, 220) if compact else Vector2(495, 495)
	if display_side > 0:
		custom_minimum_size = Vector2.ONE * display_side
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(func(): _refresh_artworks(); queue_redraw())
	mouse_exited.connect(func(): _hover_cell = Vector2i(-100, -100); queue_redraw())

func bind_game(game: GameManager, index: int = 0, is_enemy: bool = false) -> void:
	manager = game
	member_index = index
	enemy_side = is_enemy
	var member: PartyMemberState = (manager.enemies if enemy_side else manager.party)[index]
	var mapped := manager.registry.get_board(member.definition.get("board_layout", ""))
	if mapped != null:
		board_layout = mapped
		board_texture = load(mapped.texture_path)
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	manager.inventory_changed.connect(queue_redraw)
	if not enemy_side:
		links = LinkOverlay.new()
		links.attach(self)
		manager.inventory_changed.connect(_sync_links.bind(true))
		_sync_links()
	manager.battle_restarted.connect(_reset_battle_feedback)
	manager.battle_started.connect(_reset_battle_feedback)
	manager.adjustment_changed.connect(reset_interaction)
	manager.selection_changed.connect(queue_redraw)
	manager.presentation_events.connect(_on_presentation_events)
	for instance in inventory.get_instances():
		var item := manager.registry.item_for_entry(instance)
		if not item.icon_path.is_empty():
			_textures[item.id] = load(item.icon_path)
	_refresh_artworks()
	queue_redraw()

func set_member(index: int) -> void:
	member_index = index
	reset_interaction()

func visible_art_rect() -> Rect2:
	if board_texture == null: return Rect2(Vector2.ZERO, size)
	var used := Rect2(MapItemArtwork.TextureMetrics.inspect(board_texture).visible_rect)
	return Rect2(board_layout.source_to_view(used.position, size), used.size * board_layout.scale_for(size))

func show_spell_frost(member: PartyMemberState, sheet: String, at: int) -> void:
	if _frost_layer == null:
		_frost_layer = TextureRect.new()
		_frost_layer.name = "SpellBoardFrost"
		_frost_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_frost_layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_frost_layer.show_behind_parent = true
		var frost_material := ShaderMaterial.new()
		frost_material.shader = preload("res://scripts/ui/spell_board_frost.gdshader")
		_frost_layer.material = frost_material
		add_child(_frost_layer)
	if _frost_recipient != member:
		_frost_started_usec = at
	_frost_recipient = member
	(_frost_layer.material as ShaderMaterial).set_shader_parameter("frost_sheet", load("res://" + sheet))
	_refresh_frost(member)

func _refresh_frost(member: PartyMemberState) -> void:
	var now := manager.simulation.presentation_time_usec()
	if member != _frost_recipient or member.frozen_until <= now or manager.simulation.state.phase != GameState.Phase.BATTLE:
		_frost_layer.hide()
		_frost_recipient = null
		return
	var rect := board_layout.art_rect(size)
	if not rect.has_area(): return
	var mat := _frost_layer.material as ShaderMaterial
	if _frost_layer.texture != board_texture or _frost_layer.get_rect() != rect:
		var visible_rect := visible_art_rect()
		var uv := (visible_rect.position - rect.position) / rect.size
		var extent := visible_rect.size / rect.size
		_frost_layer.texture = board_texture
		_frost_layer.position = rect.position
		_frost_layer.size = rect.size
		mat.set_shader_parameter("visible_uv", Vector4(uv.x, uv.y, extent.x, extent.y))
		mat.set_shader_parameter("rim_width_uv", Vector2.ONE * 3.2 / rect.size)
	mat.set_shader_parameter("frost_frame", clampi(floori((now - _frost_started_usec) * 30.0 / 1_000_000), 0, 3))
	_frost_layer.show()

func _has_point(point: Vector2) -> bool:
	# Fitting tall source images may extend transparent canvas over the status
	# area. That invisible padding must not steal existing status hover input.
	return (visible_art_rect() if input_art_bounds_only else Rect2(Vector2.ZERO, size)).has_point(point)

func _process(delta: float) -> void:
	if manager != null and manager.simulation != null and manager.simulation.state.phase == GameState.Phase.BATTLE:
		if not manager.simulation.clock.paused:
			_spell_fx_time += delta
		if not _spell_bursts.is_empty() and not manager.simulation.clock.paused: queue_redraw()
		for id: String in _spell_bursts.keys():
			if _spell_fx_time - _spell_bursts[id] >= SpellSlotParticles.BURST_SECONDS or inventory.get_instance(id).is_empty():
				_spell_bursts.erase(id)
	else:
		_spell_bursts.clear()
	for id in _weapon_feedback.keys():
		var effect = _weapon_feedback[id]
		effect.advance(delta)
		if effect.elapsed >= WEAPON_FEEDBACK.DURATION or inventory.get_instance(id).is_empty():
			effect.queue_free()
			_weapon_feedback.erase(id)
	for id in _pulses.keys():
		_pulses[id]["elapsed"] += delta
		if _pulses[id]["elapsed"] >= PULSE_DURATION:
			_pulses[id]["overlay"].queue_free()
			_pulses.erase(id)
		queue_redraw()
	if manager != null and manager.simulation != null:
		var time_usec := manager.simulation.presentation_time_usec()
		if _board_rim != null:
			var sim := manager.simulation
			var member: PartyMemberState = (manager.enemies if enemy_side else manager.party)[member_index]
			if sim.state.phase != GameState.Phase.BATTLE or replay_mode or member.frozen_until > time_usec:
				_board_rim.hide()
			elif not sim.clock.paused:
				_board_rim.advance(delta)
		if time_usec != _last_time_usec:
			_last_time_usec = time_usec
			queue_redraw()
	_refresh_artworks()

func _set_decorations(enabled: bool) -> void:
	if _decorations == enabled: return
	_decorations = enabled
	if _board_art != null and manager != null:
		var member: PartyMemberState = (manager.enemies if enemy_side else manager.party)[member_index]
		_configure_board_rim(member)
		if _board_rim != null: _board_rim.fit(_board_art.size, board_layout.source_size)
	queue_redraw()

func _configure_board_rim(member: PartyMemberState) -> void:
	if _board_rim != null:
		_board_rim.hide()
		_board_rim.queue_free()
		_board_rim = null
	if not _decorations: return
	if enemy_side:
		if member.definition.get("battle_role") != "boss" or board_layout.id not in BossBoardRim.BOARDS:
			return
		_board_rim = BossBoardRim.new(board_layout.id)
	else:
		if not BattleBoardRim.TIERS.has(board_layout.id): return
		_board_rim = BattleBoardRim.new(BattleBoardRim.TIERS[board_layout.id])
	_board_art.add_child(_board_rim)
	manager.battle_started.connect(_board_rim.reset)
	manager.battle_restarted.connect(_board_rim.reset)

func _refresh_artworks() -> void:
	if manager == null or inventory == null: return
	var member: PartyMemberState = (manager.enemies if enemy_side else manager.party)[member_index]
	var update_rim := _board_art == null
	if member.board != null and member.board != board_layout:
		board_layout = member.board
		board_texture = load(board_layout.texture_path)
		update_rim = true
		reset_interaction()
		board_layout_changed.emit()
	if _board_art == null:
		_board_art = TextureRect.new()
		_board_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_board_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_board_art.show_behind_parent = true
		add_child(_board_art)
		move_child(_board_art, 0)
	# Item feedback changes every frame. Board geometry only changes on equip or resize.
	var board_rect := board_layout.art_rect(size)
	if update_rim or _board_art.texture != board_texture or _board_art.get_rect() != board_rect:
		_board_art.texture = board_texture
		_board_art.position = board_rect.position
		_board_art.size = board_rect.size
		if update_rim:
			_configure_board_rim(member)
		if _board_rim != null:
			_board_rim.fit(_board_art.size, board_layout.source_size)
	var entries := inventory.get_instances()
	for id in _pulses:
		if inventory.get_instance(id).is_empty(): entries.append(_pulses[id].entry)
	var visible_ids := {}
	var root_control: Dictionary = {}
	var bind: Dictionary = {}
	var now := 0
	var sim := manager.simulation
	if not replay_mode and sim != null and sim.timeline != null and sim.state.phase == GameState.Phase.BATTLE:
		now = sim.presentation_time_usec()
		root_control = sim.timeline.weapon_root(member, now)
		if root_control.has("source_item_id"):
			var track: Dictionary = manager.registry.library.spell_timelines.get(root_control.source_item_id, {})
			bind = track.get("sequences", {}).get("weaponBind", {})
	for instance: Dictionary in entries:
		var id: String = instance.instance_id
		visible_ids[id] = true
		var item := manager.registry.item_for_entry(instance)
		if not _artworks.has(id):
			var art := BattleItemArt.new()
			art.configure(MapItemArtwork.battle_record(manager, item))
			art.show_behind_parent = true
			add_child(art)
			art.attach_board_badge(EquipmentEnhancement.level(instance))
			_artworks[id] = art
			queue_redraw()
		var footprint := board_layout.footprint_rect(instance.cell, Vector2i(1,2) if instance.get("vertical_book",false) else item.grid_size, size)
		var enlargement := pulse_scale(_pulses[id].elapsed / PULSE_DURATION) if _pulses.has(id) else 1.0
		_artworks[id].place_on_board(footprint, enlargement)
		if item.combat.get("prime_highlight", false):
			var primed := not replay_mode and sim != null and sim.state.phase == GameState.Phase.BATTLE and member.pending_item_attacks.has(item.id)
			_artworks[id].self_modulate = Color(1.08, 1.55, 1.16) if primed else Color.WHITE
		if _tax_rings.has(id):
			var ring: Sprite2D = _tax_rings[id].sprite
			var frame := floori((now - int(_tax_rings[id].at)) * 30.0 / 1_000_000)
			if frame < 0 or frame >= 24 or not show_cooldown_badges or replay_mode or sim.state.phase != GameState.Phase.BATTLE:
				_remove_tax_ring(id)
			else:
				ring.frame = frame
				ring.position = footprint.get_center()
				ring.scale = footprint.size * 1.08 / 190.0
		if not bind.is_empty() and item.category == "weapon" and sim.timeline.timers.has(id):
			_place_weapon_bind(id, footprint, bind, now - int(root_control.applied_at), int(root_control.until) - now)
		if _weapon_feedback.has(id):
			_weapon_feedback[id].layout_from(_artworks[id], footprint)
			_artworks[id].position.x += _weapon_feedback[id].shake_x()
		_artworks[id].set_board_opacity(0.25 if _native_drag_active and _drag_instance == id else 1.0)
	for id in _tax_rings.keys():
		if not visible_ids.has(id): _remove_tax_ring(id)
	for id in _weapon_binds.keys():
		if bind.is_empty() or not visible_ids.has(id) or not sim.timeline.timers.has(id):
			_weapon_binds[id].hide()
			_weapon_binds[id].queue_free()
			_weapon_binds.erase(id)
	for id in _artworks.keys():
		if not visible_ids.has(id):
			_artworks[id].remove_from_board()
			_artworks.erase(id)
	if _frost_recipient != null:
		if _frost_layer.get_index() != get_child_count() - 1:
			move_child(_frost_layer, -1)
		_refresh_frost(member)

func _place_weapon_bind(id: String, footprint: Rect2, seq: Dictionary, elapsed: int, remaining: int) -> void:
	var sprite: Sprite2D = _weapon_binds.get(id)
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.centered = false
		sprite.z_index = 4
		add_child(sprite)
		_weapon_binds[id] = sprite
	var path := "res://" + str(seq.sheet)
	if sprite.texture == null or sprite.texture.resource_path != path:
		sprite.texture = load(path)
		sprite.hframes = int(seq.columns)
		sprite.vframes = int(seq.rows)
		sprite.offset = -Vector2(seq.anchor[0], seq.anchor[1])
	sprite.frame = _weapon_bind_frame(seq, elapsed, remaining)
	sprite.position = footprint.get_center()
	sprite.scale = Vector2.ONE * minf(footprint.size.x, footprint.size.y) * float(seq.footprintRatio) / float(seq.sourceExtent)

static func _weapon_bind_frame(seq: Dictionary, elapsed: int, remaining: int) -> int:
	var count := int(seq.frameCount)
	var fps := int(seq.fps)
	var frame := floori(elapsed * float(fps) / 1_000_000)
	# Only stretch the half-open hold interval. Preserve both closing and breaking at native speed.
	var extra := (elapsed + remaining) * fps - count * 1_000_000
	if extra > 0 and seq.has("holdRange"):
		var start := int(seq.holdRange[0])
		var end := int(seq.holdRange[1])
		var into_hold := elapsed * fps - start * 1_000_000
		var hold_length := (end - start) * 1_000_000 + extra
		if into_hold >= hold_length:
			frame = count - ceili(remaining * float(fps) / 1_000_000)
		elif into_hold >= 0:
			frame = start + floori(float(into_hold) * (end - start) / hold_length)
	return clampi(frame, 0, count - 1)

func _remove_tax_ring(id: String) -> void:
	_tax_rings[id].sprite.hide()
	_tax_rings[id].sprite.queue_free()
	_tax_rings.erase(id)

func _on_presentation_events(events: Array[Dictionary]) -> void:
	var owner: PartyMemberState = (manager.enemies if enemy_side else manager.party)[member_index]
	for event in events:
		if event.kind == "cooldown_changed":
			if not enemy_side and event.target_id == owner.id and event.seconds > 0 and event.has("target_instance_id"):
				_delay_feedback[event.target_instance_id] = {"until": event.at_usec + 900_000, "seconds": event.seconds}
				queue_redraw()
			continue
		if event.kind == "cast_tax_applied":
			if not show_cooldown_badges or replay_mode or event.owner_id != owner.id or event.side != int(enemy_side): continue
			var key: String = event.instance_id
			if inventory.get_instance(key).get("item_id") != event.item_id: continue
			if _tax_rings.has(key): _remove_tax_ring(key)
			var ring := Sprite2D.new()
			ring.texture = preload("res://assets/battle-vfx-earth-zhenmaijue-ring.png")
			ring.hframes = 6
			ring.vframes = 4
			ring.z_index = 5
			add_child(ring)
			_tax_rings[key] = {"at":event.at_usec, "sprite":ring}
			_refresh_artworks()
			continue
		if event.kind == "spell_launch" and event.has("weapon_entries") and event.owner_id == owner.id and event.side == (1 if enemy_side else 0):
			if show_cooldown_badges and not replay_mode and manager.simulation.state.phase == GameState.Phase.BATTLE:
				for weapon: Dictionary in event.weapon_entries:
					var current := inventory.get_instance(weapon.instance_id)
					if current.is_empty() or current.item_id != weapon.item_id: continue
					if manager.registry.item_for_entry(current).category == "weapon":
						_spell_bursts[weapon.instance_id] = _spell_fx_time
				queue_redraw()
			continue
		if event["kind"] not in ["item_activated", "item_activation_failed"] or event["owner_id"] != owner.id or event["side"] != (1 if enemy_side else 0):
			continue
		var entry: Dictionary = event["entry"]
		var id: String = entry["instance_id"]
		var item := manager.registry.item_for_entry(entry)
		if item.category == "spell":
			if event.kind == "item_activated" and show_cooldown_badges and not replay_mode and manager.simulation.state.phase == GameState.Phase.BATTLE:
				_spell_bursts[id] = _spell_fx_time
			continue
		if item.category == "weapon":
			if not show_cooldown_badges: continue
			if event.kind == "item_activated" and event.has("commanded_by") and not replay_mode and manager.simulation.state.phase == GameState.Phase.BATTLE:
				_spell_bursts[id] = _spell_fx_time
			if _weapon_feedback.has(id): _weapon_feedback[id].queue_free()
			var effect = WEAPON_FEEDBACK.new()
			effect.failed = event.kind == "item_activation_failed"
			add_child(effect)
			_weapon_feedback[id] = effect
			_refresh_artworks()
			continue
		if event.kind == "item_activation_failed": continue
		if _pulses.has(id):
			_pulses[id]["overlay"].queue_free()
		var overlay := TextureRect.new()
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var icon_path := manager.registry.item_for_entry(entry).icon_path
		if not icon_path.is_empty():
			var source: Texture2D = load(icon_path)
			var trimmed := AtlasTexture.new()
			trimmed.atlas = source
			trimmed.region = MapItemArtwork.TextureMetrics.inspect(source).used_rect
			overlay.texture = trimmed
		var flash := ShaderMaterial.new()
		flash.shader = FLASH_SHADER
		overlay.material = flash
		overlay.modulate.a = 0
		add_child(overlay)
		_pulses[id] = {"entry": entry, "elapsed": 0.0, "overlay": overlay}
	queue_redraw()

static func pulse_scale(progress: float) -> float:
	if progress < 0.35:
		return lerpf(1.0, 1.08, sin(progress / 0.35 * PI * 0.5))
	if progress < 0.75:
		return lerpf(1.08, 0.97, smoothstep(0.35, 0.75, progress))
	return lerpf(0.97, 1.0, smoothstep(0.75, 1.0, progress))

func cooldown_progress(instance_id: String) -> float:
	return manager.simulation.activation_progress(instance_id)

func _reset_battle_feedback() -> void:
	# Consumed items can keep a brief flash in the same fight, never across fights.
	for pulse in _pulses.values():
		pulse.overlay.hide()
		pulse.overlay.queue_free()
	_pulses.clear()
	_delay_feedback.clear()
	reset_interaction()

func _links_available() -> bool:
	return links != null and not replay_mode and manager != null and manager.can_edit_inventory() and not inventory.locked

func _sync_links(animate := false) -> void:
	if _links_available():
		links.sync(inventory, manager.registry, board_layout, animate)
	elif links != null:
		links.clear()

func reset_interaction() -> void:
	_sync_links()
	_clear_weapon_feedback()
	_spell_bursts.clear()
	_generation += 1
	selected_instance = ""
	_drag_instance = ""
	_hover_item = null
	_hover_cell = Vector2i(-100, -100)
	queue_redraw()

func _clear_weapon_feedback() -> void:
	for id in _tax_rings.keys(): _remove_tax_ring(id)
	for effect in _weapon_feedback.values(): effect.queue_free()
	_weapon_feedback.clear()

func grid_rect() -> Rect2:
	return board_layout.footprint_rect(Vector2i.ZERO, inventory.grid_size, size)

func cell_center(cell: Vector2i) -> Vector2:
	return board_layout.footprint_rect(cell, Vector2i.ONE, size).get_center()

func recovery_origin(event: Dictionary) -> Vector2:
	var entry := inventory.get_instance(event.get("instance_id", ""))
	if entry.is_empty(): entry = event.get("entry", {})
	if entry.is_empty(): return Vector2.INF
	var item := manager.registry.item_for_entry(entry)
	if item == null: return Vector2.INF
	var dimensions := Vector2i(1, 2) if entry.get("vertical_book", false) else item.grid_size
	var center := board_layout.footprint_rect(entry.cell, dimensions, size).get_center()
	return get_global_transform_with_canvas() * center

func _cell_at(point: Vector2) -> Vector2i:
	return board_layout.cell_at(point, size)

func nearest_footprint_cell(point: Vector2, dimensions: Vector2i) -> Vector2i:
	var closest := Vector2i.ZERO
	var distance := INF
	for y in range(inventory.grid_size.y - dimensions.y + 1):
		for x in range(inventory.grid_size.x - dimensions.x + 1):
			var cell := Vector2i(x, y)
			var candidate := board_layout.footprint_rect(cell, dimensions, size).get_center().distance_squared_to(point)
			if candidate < distance:
				distance = candidate
				closest = cell
	return closest

func make_drag_preview(item: ItemData, entry: Dictionary) -> Control:
	var holder := Control.new()
	holder.name = "CenteredItemDragPreview"
	holder.z_index = 30
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Godot reparents drag previews to the viewport, outside MainUI's scale.
	# Preserve the board's on-screen scale for both storage and board drags.
	holder.scale = get_global_transform_with_canvas().get_scale()
	_drag_preview = ItemDragPreview.new()
	holder.add_child(_drag_preview)
	_drag_preview.configure(manager, item, entry, board_layout.footprint_rect(entry.get("cell", Vector2i.ZERO), Vector2i(1,2) if entry.get("vertical_book",false) else item.grid_size, size).size)
	return holder

# Use the simulation deadlines so pause, control and speed changes keep the cue in sync.
static func attack_cue(sim: BattleSimulation, item: ItemData, id: String, now: int) -> String:
	var rt: Dictionary = sim.state.item_runtime.get(id, {})
	var due: int = rt.get("followup_due_usec", 0)
	if due > now and item.combat.has("followup_label"):
		return "%s %.1f秒" % [item.combat.followup_label, ceili((due - now) / 100000.0) / 10.0]
	if not item.combat.has("windup_label") or sim.timeline == null: return ""
	var timer: Dictionary = sim.timeline.timers.get(id, {})
	if not timer.get("auto", false) or timer.speed <= 0 or timer.entry > 0: return ""
	var left := int(rt.get("next_activation_usec", 0)) - now
	if left <= 0 or left > 1_500_000: return ""
	return item.combat.windup_label if sim._can_activate(id) else ""

func _draw_cue(rect: Rect2, text: String, tint: Color) -> void:
	var font := get_theme_default_font()
	var font_size := 15
	while font_size > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > rect.size.x - 6:
		font_size -= 1
	var pos := rect.position + Vector2(0, font_size + 3)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, 4, Color("211609"))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, tint)

func _draw() -> void:
	if manager == null or inventory == null:
		return
	# Board artwork and item art draw behind this control. Cover only the inner
	# playing surface, then draw the statistics above it; preserve the outer frame.
	var detail_key := ""
	if replay_mode:
		draw_rect(grid_rect().grow(-3), REPLAY_VEIL)
		var host := ItemTooltipHost.for_control(self)
		if host.source == self and is_instance_valid(host.tooltip) and host.tooltip.modulate.a > 0:
			detail_key = host.source_key
	var visible_items := inventory.get_instances()
	for id in _pulses:
		if inventory.get_instance(id).is_empty():
			visible_items.append(_pulses[id]["entry"])
	for instance in visible_items:
		var item := manager.registry.item_for_entry(instance)
		if not _textures.has(item.id) and not item.icon_path.is_empty():
			_textures[item.id] = load(item.icon_path)
		var rect := board_layout.footprint_rect(instance["cell"], Vector2i(1,2) if instance.get("vertical_book",false) else item.grid_size, size).grow(-4)
		var id: String = instance["instance_id"]
		var ghost := inventory.get_instance(id).is_empty()
		var art: BattleItemArt = _artworks.get(id)
		var remaining := 0
		if art != null:
			remaining = art.update_sweep(rect, manager.simulation, item, id, manager.registry, show_cooldown_badges and not replay_mode and not ghost)
		if replay_mode:
			if not ghost:
				if detail_key == _replay_key(id):
					draw_rect(rect.grow(1), Color("#d7a24f60"), false, 5, true)
					draw_rect(rect.grow(1), Color("#ffda83"), false, 2, true)
				_draw_replay(rect,item,manager.simulation.replay.item(id))
			continue
		if _textures.has(item.id):
			var texture: Texture2D = _textures[item.id]
			var icon_draw_rect := ItemDragPreview.fitted_icon_rect(texture, rect.grow(4))
			if _pulses.has(id):
				var pulse: Dictionary = _pulses[id]
				var t: float = pulse["elapsed"] / PULSE_DURATION
				icon_draw_rect = ItemDragPreview.fitted_icon_rect(texture, rect.grow(4), pulse_scale(t))
				pulse["overlay"].position = icon_draw_rect.position
				pulse["overlay"].size = icon_draw_rect.size
				pulse["overlay"].modulate.a = 0.26 * sin(PI * t)
		if ghost:
			continue
		if item.category in ["spell", "weapon"] and show_cooldown_badges and manager.simulation.state.phase == GameState.Phase.BATTLE:
			var waiting: bool = item.category == "spell" and manager.simulation.state.item_runtime.get(id, {}).get("manual_spell_ready", false)
			if _spell_bursts.has(id) or waiting:
				var element := "base.element.metal" if item.category == "weapon" else item.element
				var silver: bool = manager.simulation.state.item_runtime.get(id, {}).get("enemy_item", false)
				SpellSlotParticles.paint(self, rect.grow(1), element, _spell_fx_time, _spell_bursts.get(id, -1.0), silver, _decorations)
		if not enemy_side and _delay_feedback.has(id) and show_cooldown_badges and manager.simulation.state.phase == GameState.Phase.BATTLE:
			var delay: Dictionary = _delay_feedback[id]
			if delay.until > manager.simulation.presentation_time_usec():
				_draw_cue(rect, "延后%s秒" % EffectSystem.number_text(delay.seconds), Color("ffba84"))
			else:
				_delay_feedback.erase(id)
		if enemy_side and show_cooldown_badges and manager.simulation.state.phase == GameState.Phase.BATTLE:
			var enemy: PartyMemberState = manager.enemies[member_index]
			var now := manager.simulation.presentation_time_usec()
			var cue := attack_cue(manager.simulation, item, id, now)
			if not cue.is_empty():
				_draw_cue(rect, cue, Color("ffe49c"))
			elif item.is_consumable() and item.combat.get("activation_threshold", {}).get("resource") == "hp":
				var threshold: Dictionary = item.combat.activation_threshold
				var timer: Dictionary = manager.simulation.timeline.timers.get(id, {})
				if timer.get("speed", 0) > 0 and manager.simulation.timeline.remaining_at(id, now) == 0:
					_draw_cue(rect, "血≤%d%%" % roundi(100.0 * threshold.numerator / threshold.denominator), Color("d1ff9d"))
			var prime: Dictionary = enemy.pending_attack_origins.get(item.id, {})
			var left := int(prime.get("until", 0)) - manager.simulation.presentation_time_usec()
			if left > 0:
				var center := rect.position + Vector2(rect.size.x * 0.5, 20)
				var element: String = prime.element
				var glow := Color("ffad57") if element == "base.element.fire" else CooldownRing.tint(manager.registry, element)
				draw_line(center - Vector2(25, 0), center + Vector2(25, 0), Color("411903"), 5, true)
				draw_line(center - Vector2(25, 0), center + Vector2(25, 0), glow, 2, true)
				var text := "%s %d秒" % [ItemTooltip.attachment_label(element), ceili(left / 1_000_000.0)]
				var pos := center - Vector2(rect.size.x * 0.5, 3)
				draw_string_outline(get_theme_default_font(), pos, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 15, 4, Color("251304"))
				draw_string(get_theme_default_font(), pos, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 15, glow)
		if item.combat.get("clapper_cue", false) and show_cooldown_badges and manager.simulation.state.phase == GameState.Phase.BATTLE:
			var count := int(manager.simulation.item_rules.unit(id).get("counter", 0))
			for i in 2:
				var center := rect.position + Vector2(rect.size.x * 0.5 + (i - 0.5) * 12, 10)
				var axis := Vector2(2, -3)
				draw_line(center - axis, center + axis, Color("21190f"), 8, true)
				draw_line(center - axis, center + axis, Color("ffe595") if count > i else Color("79684a"), 5, true)
		if remaining > 0:
			CooldownRing.paint_entry(self, rect, remaining, manager.simulation.insertion_cooldown_usec, CooldownRing.tint(manager.registry, item.element))
		if remaining == 0 and manager.simulation.state.item_runtime.get(id,{}).get("barrier_stopped",false):
			draw_string(get_theme_default_font(),rect.position+Vector2(8,25),"灵盾已满·停用",HORIZONTAL_ALIGNMENT_LEFT,rect.size.x-16,16,Color.WHITE)
		if item.is_consumable():
			var badge_size := Vector2(19, 20) if compact else Vector2(28, 25)
			var badge := Rect2(rect.end - badge_size, badge_size)
			if remaining > 0 and show_cooldown_badges:
				badge.position.x = rect.position.x
			draw_rect(badge, Color("152124"))
			draw_string(get_theme_default_font(), badge.position + Vector2(0, badge_size.y - 4), str(instance["units"].size()), HORIZONTAL_ALIGNMENT_CENTER, badge_size.x, 13 if compact else 16, Color("f4d48e"))
	if _hover_item != null and _hover_cell.x > -100:
		var tint := Color("7ed6ad") if _hover_valid else Color("ee857a")
		if _hover_swap: tint = Color("8cccff")
		for y in _hover_dimensions.y:
			for x in _hover_dimensions.x:
				var preview := board_layout.footprint_rect(_hover_cell + Vector2i(x, y), Vector2i.ONE, size).grow(-3)
				draw_rect(preview, Color(tint, 0.22))
				draw_rect(preview, tint, false, 2)

func _gui_input(event: InputEvent) -> void:
	if manager == null:
		return
	if replay_mode:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var key := _tooltip_key_at(event.position)
			if not key.is_empty():
				ItemTooltipHost.for_control(self).show_item(self, key)
				accept_event()
		return
	if not enemy_side and event is InputEventMouseButton and event.pressed:
		manager.select_member(member_index)
	if not enemy_side and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
		var id := inventory.item_at(_cell_at(event.position))
		if not id.is_empty():
			var item := manager.registry.item_for_entry(inventory.get_instance(id))
			if item.category == "talisman":
				if TalismanRules.subtype(item) == "passive": feedback.emit("被动型符箓在条件满足时自动触发")
				elif manager.is_item_automatic(id):
					feedback.emit("此符箓已设为自动使用")
				elif manager.activate_manual(id): feedback.emit("已使用" + item.display_name)
				else: feedback.emit("当前无法使用：请检查灵力、使用间隔与持续符箓名额")
				accept_event()
				return
	if enemy_side or inventory.locked or not manager.can_edit_inventory():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		var hit := inventory.item_at(_cell_at(event.position))
		if not hit.is_empty():
			manager.unequip(member_index, hit, true)
			reset_interaction()
		accept_event()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var cell := _cell_at(event.position)
		var hit := inventory.item_at(cell)
		if not hit.is_empty():
			selected_instance = hit
			manager.inventory_interaction.emit("pick")
			var instance := inventory.get_instance(hit)
			_grab_offset = cell - Vector2i(instance["cell"])
			selection_changed.emit(instance["item_id"])
		elif not selected_instance.is_empty():
			var moved := manager.move_item(member_index, selected_instance, cell)
			if manager.consumption_save_error.is_empty():
				feedback.emit("已调整位置" if moved else "此处放不下：不能越界或与其他装备重叠")
		queue_redraw()
		accept_event()

func drag_data_at(point: Vector2) -> Dictionary:
	if manager == null or enemy_side or inventory.locked or not manager.can_edit_inventory():
		return {}
	var cell := _cell_at(point)
	var hit := inventory.item_at(cell)
	if hit.is_empty():
		return {}
	var instance := inventory.get_instance(hit)
	selected_instance = hit
	_drag_instance = hit
	_grab_offset = cell - Vector2i(instance["cell"])
	selection_changed.emit(instance["item_id"])
	return {"kind": "inventory", "epoch": manager.interaction_epoch, "source": get_instance_id(), "generation": _generation, "member_index": member_index, "instance_id": hit, "offset": _grab_offset}

func cursor_hover_state(point: Vector2) -> int:
	if manager == null or inventory == null or enemy_side or replay_mode:
		return GameCursorManager.State.NORMAL
	if not inventory.locked and manager.can_edit_inventory() and not inventory.item_at(_cell_at(point)).is_empty():
		return GameCursorManager.State.DRAG_READY
	return GameCursorManager.State.NORMAL

func cursor_drop_state(point: Vector2, data: Variant) -> int:
	return int(_can_drop_data(point, data))

func cursor_drag_is_valid(data: Variant) -> bool:
	return data is Dictionary and manager != null and manager.can_edit_inventory() and data.get("epoch") == manager.interaction_epoch and not inventory.get_instance(data.get("instance_id", "")).is_empty()

func _get_drag_data(point: Vector2) -> Variant:
	var data := drag_data_at(point)
	if data.is_empty():
		return null
	_native_drag_active = true
	var entry := inventory.get_instance(data["instance_id"])
	var item := manager.registry.item_for_entry(entry)
	set_drag_preview(make_drag_preview(item, entry))
	var cursor := get_node_or_null("/root/CursorManager")
	if cursor != null:
		cursor.begin_drag(self)
	return data

func _can_drop_data(point: Vector2, data: Variant) -> bool:
	_hover_cell = Vector2i(-100, -100)
	_hover_item = null
	_hover_swap = false
	queue_redraw()
	if data is Dictionary and data.get("kind") == "battle_board":
		return visible_art_rect().has_point(point) and can_request_board_change(data)
	if manager == null or enemy_side or not manager.can_edit_inventory() or not data is Dictionary or data.get("epoch") != manager.interaction_epoch or not grid_rect().has_point(point):
		if links != null: links.leave_grid()
		return false
	var action := "place"
	if data.get("kind") == "storage":
		var entry := manager.storage.peek_units(data.get("storage_id", ""), int(data.get("quantity", 1)))
		if entry.is_empty():
			return false
		_hover_item = manager.registry.item_for_entry(entry)
		_hover_dimensions = Vector2i(1,2) if entry.get("vertical_book",false) else _hover_item.grid_size
		_hover_cell = nearest_footprint_cell(point, _hover_dimensions)
		var stack := inventory.matching_stack(_hover_item.id, EquipmentEnhancement.level(entry))
		if not stack.is_empty():
			_hover_cell = inventory.get_instance(stack)["cell"]
		_hover_valid = manager.can_equip(data["storage_id"], member_index, _hover_cell, int(data.get("quantity", 1)))
		if not stack.is_empty(): action = "stack"
		elif _hover_valid: _hover_swap = not inventory.replacement_target(entry, _hover_cell).is_empty()
	elif data.get("kind") == "inventory" and data.get("source") == get_instance_id() and data.get("generation") == _generation and data.get("member_index") == member_index:
		var entry := inventory.get_instance(data.get("instance_id", ""))
		if entry.is_empty():
			return false
		_hover_item = manager.registry.item_for_entry(entry)
		_hover_dimensions = Vector2i(1,2) if entry.get("vertical_book",false) else _hover_item.grid_size
		_hover_cell = nearest_footprint_cell(point, _hover_dimensions)
		_drag_instance = data["instance_id"]
		_hover_valid = inventory.can_move(_drag_instance, _hover_cell)
		_hover_swap = _hover_valid and not inventory.swap_target(_drag_instance, _hover_cell).is_empty()
	else:
		return false
	if links != null: links.preview(_hover_cell, ("swap" if _hover_swap else action) if _hover_valid else "invalid")
	if is_instance_valid(_drag_preview):
		_drag_preview.set_footprint(board_layout.footprint_rect(_hover_cell, _hover_dimensions, size).size)
	return _hover_valid

func _drop_data(point: Vector2, data: Variant) -> void:
	if _can_drop_data(point, data):
		if data.get("kind") == "battle_board":
			request_board_change(data)
		else:
			var moved: bool
			if data.get("kind") == "storage":
				moved = manager.equip(data["storage_id"], member_index, _hover_cell, int(data.get("quantity", 1)))
			else:
				moved = manager.move_item(member_index, data["instance_id"], _hover_cell)
			if moved and manager.consumption_save_error.is_empty(): feedback.emit("已调整位置")
	_drag_instance = ""
	_hover_cell = Vector2i(-100, -100)
	queue_redraw()

func can_request_board_change(data: Dictionary) -> bool:
	return manager != null and not enemy_side and member_index == 0 and data.get("kind") == "battle_board" and data.get("epoch") == manager.interaction_epoch and manager.board_change_error(data.get("storage_id", "")).is_empty()

func request_board_change(data: Dictionary) -> void:
	if can_request_board_change(data):
		board_change_requested.emit(data.duplicate(true))
	elif manager != null:
		manager.feedback.emit(manager.board_change_error(data.get("storage_id", "")))

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN and _links_available() and is_visible_in_tree():
		var data: Variant = get_viewport().gui_get_drag_data()
		if data is Dictionary and data.get("epoch") == manager.interaction_epoch:
			if data.get("kind") == "storage":
				links.begin(manager.storage.peek_units(data.get("storage_id", ""), int(data.get("quantity", 1))), false)
			elif data.get("kind") == "inventory" and data.get("source") == get_instance_id() and data.get("generation") == _generation:
				links.begin(inventory.get_instance(data.instance_id), true)
	if what == NOTIFICATION_DRAG_END:
		if _links_available() and is_visible_in_tree(): links.finish(get_viewport().gui_is_drag_successful())
		if _native_drag_active:
			_native_drag_active = false
			if not get_viewport().gui_is_drag_successful():
				manager.inventory_interaction.emit("invalid")
		_drag_instance = ""
		_hover_cell = Vector2i(-100, -100)
		queue_redraw()

func _get_tooltip(_at_position: Vector2) -> String:
	return ""

func _tooltip_key_at(at_position: Vector2) -> String:
	if inventory == null:
		return ""
	var entry := inventory.get_instance(inventory.item_at(_cell_at(at_position)))
	if entry.is_empty():
		return ""
	_tooltip_entry = entry
	return _replay_key(entry.instance_id) if replay_mode else str(entry.instance_id)

func _replay_key(id: String) -> String:
	return "replay/%s/%s" % [manager.simulation.replay.battle_id, id]

func build_item_tooltip(_for_text: String) -> Object:
	if _tooltip_entry.is_empty():
		return null
	var item := manager.registry.item_for_entry(_tooltip_entry)
	var owner: PartyMemberState = (manager.enemies if enemy_side else manager.party)[member_index]
	if replay_mode:
		var stats_panel = preload("res://scripts/ui/battle_replay_tooltip.gd").new()
		var context := {"enemy_armor_type": EnemyPresentation.combat_tags(owner).armor} if enemy_side else {}
		if replay_tooltip_center.is_valid(): context.replay_center = replay_tooltip_center
		stats_panel.configure_stats(item,manager.simulation.replay.item(_tooltip_entry.instance_id),manager.registry,manager.simulation.replay.snapshot(),get_viewport_rect().size,context)
		return stats_panel
	var panel := ItemTooltip.new()
	if enemy_side:
		_tooltip_entry["enemy_armor_type"] = EnemyPresentation.combat_tags(owner).armor
	else:
		_tooltip_entry.erase("enemy_armor_type")
	if item.category == "spell":
		_tooltip_entry.merge(CultivationDescription.tooltip_context(owner.knowledge, item.id, item), true)
	elif item.category == "book":
		_tooltip_entry.merge(CultivationDescription.tooltip_context(owner.knowledge, item.id), true)
	panel.configure(item, _tooltip_entry, owner.defense if manager.simulation.state.legacy_fixed_defense else -1, manager.simulation.cooling_remaining_usec(_tooltip_entry["instance_id"]), manager.party[0].can_use_item(item))
	if _links_available(): links.watch(panel, _tooltip_entry.instance_id)
	return panel

static func rotation_ring_center(rect: Rect2, item: ItemData) -> Vector2:
	# Bottom left for stacks reserves bottom right for quantity; otherwise bottom right.
	var inset := 23.0 * CooldownRing.SIZE_SCALE + 2.0
	return Vector2(rect.position.x + inset if item.is_consumable() else rect.end.x - inset, rect.end.y - inset)

func _draw_replay(rect: Rect2, item: ItemData, row: Dictionary) -> void:
	var entries := ReplayFormat.lines(item,row,replay_filter)
	if entries.is_empty(): return
	if _replay_font==null:
		_replay_font=FontVariation.new()
		_replay_font.base_font=get_theme_default_font()
		_replay_font.variation_embolden=0.8
	var font: Font = _replay_font
	var line_height := REPLAY_ICON_SIDE-2
	var grid: bool = entries.size()==4 and rect.size.y<line_height*4+6
	var rows := 2 if grid else entries.size()
	var start := Vector2(rect.position.x+4,rect.end.y-rows*line_height-3)
	for i in entries.size():
		var entry: Dictionary = entries[i]
		var offset := Vector2((i%2)*rect.size.x*0.5,(i/2)*line_height) if grid else Vector2(0,i*line_height)
		var position := start+offset
		var width := rect.size.x/(2 if grid else 1)-6
		var text_x := REPLAY_ICON_SIDE+4
		var icon := ReplayFormat.icon(entry.key)
		if icon != null:
			draw_texture_rect(icon,Rect2(position+Vector2(1,0.5),Vector2.ONE*REPLAY_ICON_SIDE),false)
		draw_string(font,position+Vector2(text_x,18),entry.text,HORIZONTAL_ALIGNMENT_LEFT,width-text_x,16,Color.WHITE)
