extends Node2D
## Map inventory only. The live board owns all items and input throughout a change.
const Rim := preload("jade.gd")
const BoardSky := preload("sky.gd")
const BOARDS := [
	"base.board.bag", "base.board.qinglan_1", "base.board.qinglan_2",
	"base.board.qinglan_3", "base.board.qinglan_4", "base.board.qinglan_5",
	"base.board.qinglan_6",
]
const LIFT := [8.0, 33.0, 9.0, 14.0, 12.0, 43.0, 9.0]
const IDLE := 4.0
const RISE_TIME := 0.68

var board: MapLoadoutBoard
var surface: TextureRect
var panel: Control
var backdrop: TextureRect
var rim: Rim
var sky: BoardSky
var previous: TextureRect
var previous_sky: BoardSky
var previous_alpha := 1.0
var origin := Vector2.ZERO
var tier := -1
var _particles_enabled := true
var equipping := false
var age := IDLE
var seconds := 0.0
var placed_id := ""
var falling: MapItemArtwork
var landing := Vector2.ZERO
var landing_size := Vector2.ZERO
var badge_landing := Vector2.ZERO

func _ready() -> void:
	if board == null or not board.is_visible_in_tree():
		set_process(false)

func attach(view: MapLoadoutBoard, frame: Control, painting: TextureRect) -> void:
	name = "InventoryBoardEffects"
	board = view
	surface = board.get_node("BoardSurface")
	panel = frame
	backdrop = painting
	board.state.board_equipped.connect(_equip)
	board.state.item_placed.connect(_place)
	board.visibility_changed.connect(_visibility)
	panel.resized.connect(_fit_sky)
	preload("res://scripts/settings/game_settings.gd").watch_effect(self, "ui_particles", _toggle_particles)

func _toggle_particles(enabled: bool) -> void:
	_particles_enabled = enabled
	_visibility()

func _fit_sky() -> void:
	if sky != null:
		sky.fit(backdrop, panel)

func _visibility() -> void:
	set_process(false)
	_clear_previous()
	if not _particles_enabled or not board.is_visible_in_tree():
		equipping = false
		if age < RISE_TIME:
			board.position = origin
			board.modulate.a = 1.0
		if is_instance_valid(falling):
			_fall(1.0)
		if sky != null: sky.hide()
		if rim != null:
			rim.hide()
			rim.at = -10.0
		age = IDLE
		return
	# Reopening a saved board or returning from a formation starts in ambient light.
	origin = board.position
	_sync()

func _clear_previous() -> void:
	for layer in [previous, previous_sky]:
		if layer != null:
			layer.hide()
			layer.queue_free()
	previous = null
	previous_sky = null

func _equip() -> void:
	if not _particles_enabled: return
	if not panel.is_visible_in_tree(): return
	_clear_previous()
	# Only the old painting and its light fade out. Never duplicate items, input,
	# or the contents of the viewport, even during rapid consecutive changes.
	if tier >= 0 and board.is_visible_in_tree() and board.modulate.a > 0.1:
		previous = TextureRect.new()
		previous.mouse_filter = Control.MOUSE_FILTER_IGNORE
		previous.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		previous.texture_filter = surface.texture_filter
		previous.texture = surface.texture
		previous.size = surface.size
		previous.position = board.position + surface.position
		previous_alpha = board.modulate.a
		add_child(previous)
		rim.reparent(previous, false)
		rim = null
		previous_sky = sky
		sky = null
	# The following layout refresh supplies the new board's final position.
	equipping = true

func aligned() -> void:
	origin = board.position
	# A resize can relayout the existing item while its short fade is in progress.
	if is_instance_valid(falling) and falling.is_inside_tree() and board.size != landing_size:
		falling.self_modulate.a = 1.0
		if falling.board_badge != null: falling.board_badge.self_modulate.a = 1.0
		falling = null
	if rim != null and not board._items.has(placed_id):
		rim.at = -10.0
	if not is_instance_valid(falling) or not falling.is_inside_tree():
		falling = null
	if _particles_enabled and board.is_visible_in_tree(): _sync()

func _sync() -> void:
	var next := BOARDS.find(board.layout.id)
	if tier != next:
		if equipping:
			age = 0.0
		else:
			# A restored snapshot can replace the layout without an equip command.
			_clear_previous()
			age = IDLE
			board.modulate.a = 1.0
		for layer in [rim, sky]:
			if layer != null:
				layer.hide()
				layer.queue_free()
		rim = null
		sky = null
		tier = next
	equipping = false
	if tier < 0:
		_clear_previous()
		board.modulate.a = 1.0
		age = IDLE
		set_process(false)
		return
	if rim == null:
		rim = Rim.new()
		rim.change(tier)
		surface.add_child(rim)
	if tier > 0:
		if sky == null:
			sky = BoardSky.new()
			sky.tier = tier
			backdrop.add_child(sky)
		sky.show()
		_fit_sky()
	rim.scale = surface.size / board.layout.source_size
	_advance(0.0)

func _place(instance_id: String) -> void:
	if not _particles_enabled: return
	if not board.is_visible_in_tree() or rim == null or not board.get_rect().has_area(): return
	var inventory := board.state.inventory
	var entry := inventory.get_instance(instance_id)
	if entry.is_empty(): return
	falling = board._items.get(instance_id)
	if falling == null: return
	placed_id = instance_id
	landing = falling.position
	landing_size = board.size
	if falling.board_badge != null: badge_landing = falling.board_badge.position
	rim.drop(board, entry.cell, inventory.instance_size(instance_id), seconds)
	_advance(0.0)

func _fall(q: float) -> void:
	var offset := Vector2.UP * (7.0 if tier == 0 else 15.0) * pow(1.0 - q, 3.0)
	falling.position = landing + offset
	# Drag opacity belongs to the item itself. Keep the landing fade independent.
	falling.self_modulate.a = smoothstep(-0.09, 0.49, q)
	if falling.board_badge != null:
		falling.board_badge.position = badge_landing + offset
		falling.board_badge.self_modulate.a = falling.self_modulate.a
	if q >= 1.0: falling = null

func _process(delta: float) -> void:
	_advance(delta)

func _advance(delta: float) -> void:
	var rising := age < RISE_TIME
	seconds += delta
	age += delta
	if rising:
		var q := minf(age / RISE_TIME, 1.0)
		board.position = origin + Vector2.DOWN * LIFT[tier] * pow(1.0 - q, 3.0)
		board.modulate.a = smoothstep(-0.04, 0.30, age)
	if previous != null:
		# Let the old grid disappear before the new cells become legible.
		previous.modulate.a = previous_alpha * (1.0 - smoothstep(0.0, 0.23, age))
		previous.self_modulate.a = 1.0 - smoothstep(0.0, 0.14, age)
		if previous_sky != null:
			previous_sky.modulate.a = 1.0 - smoothstep(0.0, 0.33, age)
		if age >= 0.33: _clear_previous()
	if is_instance_valid(falling):
		_fall(minf((seconds - rim.at) / (8.0 / 60.0 if tier == 0 else 0.2), 1.0))
	rim.seek(seconds, age, tier > 0)
	if sky != null: sky.seek(seconds, age)
	# The cloth bag has no ambient particles.
	set_process(tier > 0 or age < RISE_TIME or rim.visible)
