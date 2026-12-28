extends "res://scripts/ui/board_link_painter.gd"
## One passive overlay shared by the two boards. No hit targets or game timers.
const FLASH_SECONDS := 0.52
const LINK_SOUND_DELAY := 0.05
var before := {}
var _bag: InventoryState
var _registry: ContentRegistry
var _drag := {}
var _from_board := false
var _candidates := []
var _last_action := ""
var _last_cell := Vector2i.ZERO
var _hover := ""
var _tick := 0.0

func _ready() -> void:
	set_process(false)

func attach(board: Control) -> void:
	name = "BoardLinks"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 3
	board.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	board.visibility_changed.connect(clear)
	board.mouse_exited.connect(leave_grid)
	_caption_style.bg_color = Color("061725f5")
	_caption_style.set_border_width_all(1)
	_caption_style.set_corner_radius_all(5)

func clear() -> void:
	_drag = {}
	_candidates = []
	rim_candidates = false
	_last_action = ""
	_hover = ""
	_hide_marks()

func _hide_marks() -> void:
	flash = false
	snapshot = {}
	empty_edges.clear()
	related = []
	spaces = []
	focus = ""
	message = ""
	invalid = false
	modulate.a = 1
	set_process(false)
	queue_redraw()

func sync(bag: InventoryState, registry: ContentRegistry, board: BoardLayout, allow_flash := false) -> void:
	var previous := before
	var same_board := _bag == bag and layout == board
	_bag = bag
	_registry = registry
	if layout != board:
		art_bottom = board.source_size.y
		if not board.texture_path.is_empty():
			var metrics := preload("res://scripts/map/map_texture_metrics.gd").inspect(load(board.texture_path))
			art_bottom = metrics.visible_rect.end.y
	layout = board
	before = Links.inspect(bag, registry)
	clear()
	if allow_flash and same_board and is_visible_in_tree():
		var fresh := Links.gained(previous, before)
		if not fresh.is_empty():
			flash = true
			_show(before, fresh, "")
			# Play once for the whole placement, just behind its impact.
			create_tween().set_ignore_time_scale(true).tween_callback(_play_link).set_delay(LINK_SOUND_DELAY)

func _play_link() -> void:
	if is_visible_in_tree(): get_node("/root/UiButtonAudio").play_cue(&"board_link")

func _show(state: Dictionary, relations: Array, caption: String) -> void:
	snapshot = state
	related = relations
	message = caption
	_caption_style.border_color = Color("ae6250") if invalid else Color("ad8954")
	empty_edges.clear()
	if not flash:
		for row: Dictionary in relations:
			if row.kind == "set" and not row.active:
				empty_edges[row.id] = _empty_edges(row.rect)
	elapsed = 0.0
	set_process(flash or not relations.is_empty())
	queue_redraw()

func _empty_edges(rect: Rect2i) -> Array:
	var result := []
	var bounds := Rect2i(Vector2i.ZERO, snapshot.grid)
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			for side: String in DIRECTIONS:
				var neighbor := Vector2i(x,y) + Vector2i(DIRECTIONS[side])
				if not bounds.has_point(neighbor): continue
				if snapshot.rows.values().any(func(t): return t.rect.has_point(neighbor)): continue
				result.append({"side":side, "cell":Vector2i(x,y)})
	return result

func watch(panel: Control, id: String) -> void:
	panel.tree_entered.connect(_open.bind(id), CONNECT_ONE_SHOT)
	panel.tree_exiting.connect(_close.bind(id), CONNECT_ONE_SHOT)

func _open(id: String) -> void:
	if not _drag.is_empty() or before.is_empty() or flash: return
	var rows := Links.relevant(before, id)
	if rows.is_empty(): return
	_hover = id
	focus = id
	_show(before, rows, Hints.describe(before, before, rows, id))

func _close(id: String) -> void:
	if _hover == id: clear()

func begin(entry: Dictionary, from_board: bool) -> void:
	clear()
	if entry.is_empty() or _bag == null or _bag.locked: return
	_drag = entry
	_from_board = from_board
	focus = entry.instance_id
	rim_candidates = EquipmentMechanics.config(_registry.item_for_entry(entry)).get("condition") == "edge"
	_candidates = Links.candidates(_bag, _registry, before, entry, from_board)
	leave_grid()

func leave_grid() -> void:
	if _drag.is_empty() or _last_action == "pick": return
	_last_action = "pick"
	invalid = false
	spaces = _candidates
	var rows := Links.relevant(before, focus)
	_show(before, rows, Hints.describe(before, before, rows, focus))

func preview(cell: Vector2i, action: String) -> void:
	if _drag.is_empty() or (_last_action == action and _last_cell == cell): return
	_last_action = action
	_last_cell = cell
	invalid = action == "invalid"
	if invalid:
		spaces = []
		_show(before, [], Hints.blocked(_bag, _registry.item_for_entry(_drag), _drag, cell, _from_board))
		return
	var copy := Links.trial(_bag, _drag, _from_board, cell, action)
	if copy == null:
		_hide_marks()
		return
	var now := Links.inspect(copy, _registry)
	var rows := Links.relevant(now, focus)
	for row: Dictionary in now.rows.values():
		var prior: Dictionary = before.rows.get(row.id, {})
		if not prior.is_empty() and (row.active != prior.active or row.targets != prior.targets) and not row.get("blocked", false) and row not in rows:
			rows.append(row)
	spaces = [] if action in ["return", "return_partial"] else _candidates
	var caption := Hints.describe(before, now, rows, focus)
	_show(now, rows, caption)

func preview_return(id: String, allowed: bool) -> void:
	if _drag.is_empty() or not _from_board or focus != id: return
	if allowed:
		if _last_action not in ["return","return_partial"]:
			preview(Vector2i.ZERO, "return_partial" if _bag.returnable_count(id) < _drag.units.size() else "return")
	elif _last_action != "blocked_return":
		_last_action = "blocked_return"
		invalid = true
		spaces = []
		_show(before, [], "已开启的丹药需留在阵盘用完")

func finish(success: bool) -> void:
	if success and _bag != null and layout != null:
		var board := get_parent_control()
		var cell := layout.cell_at(board.get_local_mouse_position(), board.size)
		var id := _bag.item_at(cell)
		if not id.is_empty(): ItemTooltipHost.for_control(board).suppress_item(board, id)
	if not flash: clear()

func _process(delta: float) -> void:
	elapsed += delta
	if flash:
		if elapsed >= FLASH_SECONDS:
			clear()
			return
		modulate.a = 1 - smoothstep(0.30, FLASH_SECONDS, elapsed)
	_tick += delta
	if _tick >= 1.0/30.0:
		_tick = 0.0
		queue_redraw()
