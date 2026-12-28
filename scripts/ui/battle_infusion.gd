extends Control
## The layout uses the live InventoryView transform, including non-square cells.
## Only committed links reach the simulation. Preview, cancel and hover are local.
const Fonts := preload("res://scripts/ui/ui_fonts.gd")
const TAIL := preload("res://assets/UI-companion-ali-battle-tail.png")
const WARM := Color("fff0bb")
const GOLD := Color("ecc578")
const INKS := [Color("ff9888"), Color("d8e2f0"), Color("75edb4")]
const RELATIONS := ["被克", "中性", "克制"]
var manager: GameManager
var board: InventoryView
var entry := Button.new()
var picker := Control.new()
var confirm := Button.new()
var blocker := Control.new()
var candidates := Control.new()
var _colors := {}
var _letters := {"base.element.none":"无"}
var _brush := Fonts.kaiti()
var _face := Fonts.harmony()
var _options: Array[Dictionary] = []
var _draft := {}
var _selected := {}
var _keep := false
var _paused := false
var _phase := -1
var _compact := false
var _marker := Vector2.ZERO
var _weapon := ""

func configure(game: GameManager) -> void:
	name = "TailInfusion"
	manager = game
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for row: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/technique_categories.json")):
		_colors[row.element_id] = Color(row.get("text_color", row.color))
		_letters[row.element_id] = row.label
	_button(self, entry, "尾尖沾灵", open, _draw_entry)
	add_child(blocker)
	add_child(candidates)
	candidates.mouse_filter = MOUSE_FILTER_IGNORE
	candidates.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(picker)
	picker.draw.connect(_draw_picker)
	_button(picker, confirm, "确定", _commit, _draw_confirm)
	confirm.size = Vector2(102, 62)
	picker.hide()
	blocker.hide()
	manager.inventory_changed.connect(_inventory_changed)
	manager.adjustment_changed.connect(cancel)
	manager.battle_started.connect(cancel)

func _button(parent: Control, button: Button, caption: String, action: Callable, painter: Callable) -> void:
	button.name = caption
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for key in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(key, StyleBoxEmpty.new())
	button.pressed.connect(action)
	button.draw.connect(painter)
	parent.add_child(button)

func bind(view: InventoryView) -> void:
	board = view
	if not board.item_rect_changed.is_connected(_layout):
		board.item_rect_changed.connect(_layout, CONNECT_DEFERRED)
		board.board_layout_changed.connect(_layout, CONNECT_DEFERRED)
	cancel()
	_layout.call_deferred()

func _to_local() -> Transform2D:
	return get_global_transform().affine_inverse() * board.get_global_transform()

func _footprint(id: String) -> Rect2:
	var item := board.inventory.get_instance(id)
	if item.is_empty(): return Rect2()
	return _to_local() * board.board_layout.footprint_rect(item.cell, board.inventory.instance_size(id), board.size)

func _layout() -> void:
	if not is_instance_valid(board) or not is_inside_tree() or not visible: return
	var art := _to_local() * board.visible_art_rect()
	var center := art.get_center().x
	var top := art.position.y
	_compact = top < 505
	entry.size = Vector2(204, 58)
	entry.position = Vector2(28, 355) if _compact else Vector2(center - 102, top - 72)
	picker.size = Vector2(514, 92)
	picker.position = Vector2(center - 257, clampf(top - 103, 407, 427))
	# On a tall board keep the panel clear of the first playable row.
	if (_to_local() * board.grid_rect()).position.y < picker.get_rect().end.y + 3:
		picker.position = Vector2(680, 165)
	confirm.position = Vector2(398, 15)
	blocker.position = art.position
	blocker.size = art.size
	for target: Button in candidates.get_children():
		var rect := _footprint(target.get_meta("id")).grow(-2.0)
		target.position = rect.position
		target.size = rect.size
	_marker = Vector2.ZERO
	if not _selected.is_empty():
		var a := _footprint(_selected.weapon)
		var b := _footprint(_selected.artifact)
		if a.has_area() and b.has_area():
			var seam := a.grow(3).intersection(b.grow(3))
			_marker = seam.get_center() if seam.has_area() else a.position + Vector2(a.size.x-14, 14)
	queue_redraw()

func sync_phase() -> void:
	var sim := manager.simulation
	var paused := sim.state.phase == GameState.Phase.BATTLE and sim.clock.paused
	if _phase == sim.state.phase and paused == _paused: return
	_phase = sim.state.phase
	_paused = paused
	cancel()

func _inventory_changed() -> void:
	# The same notification also carries routine combat events.
	if manager.simulation.state.phase == GameState.Phase.PREPARATION or manager.adjustment_open:
		cancel()

func _clear_targets() -> void:
	for node in candidates.get_children():
		candidates.remove_child(node)
		node.queue_free()

func cancel() -> void:
	_clear_targets()
	blocker.hide()
	picker.hide()
	_options.clear()
	_draft = {}
	_weapon = ""
	_selected = manager.simulation.infusion.current()
	visible = manager.simulation.infusion.available() and not manager.simulation.state.is_finished()
	entry.visible = visible and manager.can_change_board() and not manager.adjustment_open
	entry.queue_redraw()
	_layout()

func open() -> void:
	if not entry.is_visible_in_tree() or not manager.can_change_board(): return
	_options = manager.simulation.infusion.choices()
	entry.hide()
	picker.show()
	blocker.show()
	var ids := []
	for option in _options:
		if option.weapon not in ids: ids.append(option.weapon)
	if not _selected.is_empty() and _selected in _options:
		_preview(_selected.weapon, _selected)
	elif ids.size() == 1:
		_preview(ids.front())
	else:
		_redraw_options()

func _preview(weapon: String, preferred := {}) -> void:
	_weapon = weapon
	_keep = false
	var best := -2
	_draft = {}
	for option in _options:
		if option.weapon != weapon: continue
		var score := manager.simulation.infusion.matchup(option.element)
		if option == preferred: score = 2
		if score > best:
			_draft = option
			best = score
	_redraw_options()

func _redraw_options() -> void:
	_clear_targets()
	var seen := {}
	for option in _options:
		_add_target(option.weapon, seen)
		if option.weapon == _weapon: _add_target(option.artifact, seen)
	picker.queue_redraw()
	confirm.queue_redraw()
	_layout()

func _add_target(id: String, seen: Dictionary) -> void:
	if seen.has(id): return
	seen[id] = true
	var target := Button.new()
	target.set_meta("id", id)
	_button(candidates, target, "Option%d" % seen.size(), _pick.bind(id), _draw_target.bind(target,id))

func _pick(id: String) -> void:
	if id == _weapon:
		_keep = true
	elif manager.registry.item_for_entry(board.inventory.get_instance(id)).category == "weapon":
		_preview(id)
		return
	else:
		var matching := _options.filter(func(o): return o.weapon == _weapon and o.artifact == id)
		if matching.is_empty(): return
		# Both segments may qualify. Re-select the same donor to cycle the
		# segment, always showing its original element before commitment.
		var index := matching.find(_draft)
		_draft = matching[(index + 1) % matching.size()] if not _keep else matching.front()
		_keep = false
	for view in candidates.get_children(): view.queue_redraw()
	picker.queue_redraw()
	confirm.queue_redraw()

func _commit() -> void:
	if _draft.is_empty():
		cancel()
		return
	if _keep: manager.choose_infusion("", "")
	else: manager.choose_infusion(_draft.weapon, _draft.artifact, _draft.part)
	cancel()

func _box(canvas: Control, area: Rect2, fill: Color, line: Color, radius: int, width := 2) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	canvas.draw_style_box(box, area)

func _ink(canvas: Control, at: Vector2, text: String, px: int, color := WARM, font: Font = null, limit := 0.0) -> void:
	if font == null: font = _brush
	while limit > 0 and px > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > limit:
		px -= 1
	var bounds := CooldownRing.ink_vertical_bounds(font, text, px)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	canvas.draw_string(font, at - Vector2(width, bounds.x + bounds.y)*.5, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func _element(canvas: Control, at: Vector2, element: String, px: int) -> void:
	_ink(canvas, at, _letters.get(element, "无"), px, _colors.get(element, WARM))

func _relation(canvas: Control, at: Vector2, element: String, px: int) -> void:
	var i := manager.simulation.infusion.matchup(element) + 1
	_ink(canvas, at, RELATIONS[i], px, INKS[i])

func _item_name(id: String) -> String:
	var item := manager.registry.item_for_entry(board.inventory.get_instance(id))
	return item.display_name if item != null else ""

func _draw_entry() -> void:
	_box(entry, Rect2(Vector2.ZERO,entry.size), Color("144148" if entry.is_hovered() else "0d2c38"), GOLD, 29)
	_box(entry, Rect2(Vector2.ONE*5,entry.size-Vector2.ONE*10), Color.TRANSPARENT, Color("ad8756"), 24, 1)
	entry.draw_texture_rect(TAIL, Rect2(-9,-9,78,78),false)
	if _selected.is_empty():
		_ink(entry, Vector2(125,29), "尾尖沾灵", 30)
	else:
		_element(entry, Vector2(82,29), _selected.element, 29)
		_ink(entry, Vector2(141,29), "灵已附", 29)

func _draw_picker() -> void:
	_box(picker, Rect2(Vector2.ZERO,picker.size),Color("0b1d2b"), GOLD, 10)
	_box(picker, Rect2(Vector2.ONE*5,picker.size-Vector2.ONE*10),Color.TRANSPARENT, Color("967243"), 7, 1)
	picker.draw_texture_rect(TAIL,Rect2(4,9,76,76),false)
	if _draft.is_empty():
		_ink(picker,Vector2(233,31), "尾尖沾灵",25,GOLD,_face)
		_ink(picker,Vector2(233,65), "请先将武器与有属性的法器相邻放置" if _options.is_empty() else "选择要借灵的武器",21,WARM,_face,300)
		return
	_ink(picker,Vector2(122,28),_item_name(_weapon),26,WARM,_face,100)
	# Fixed columns. Keeping the weapon's original element never moves the
	# relation text; the opponent takes the donor's place on the left.
	_relation(picker,Vector2(213,65),_draft.original,26)
	if _keep:
		var defense := manager.enemies[0].defense_element
		_ink(picker,Vector2(96,65),"对",26)
		_element(picker,Vector2(123,65),defense,26)
		_ink(picker,Vector2(153,65),"·",26)
		_ink(picker,Vector2(216,28),"保留",27)
		_element(picker,Vector2(256,28),_draft.original,27)
		_ink(picker,Vector2(296,28),"属性",27)
	else:
		_ink(picker,Vector2(122,65),_item_name(_draft.artifact),26,WARM,_face,100)
		_element(picker,Vector2(201,28),_draft.original,28)
		_arrow(Vector2(243,28))
		_element(picker,Vector2(291,28),_draft.element,28)
		_arrow(Vector2(263,65))
		_relation(picker,Vector2(318,65),_draft.element,26)

func _arrow(center: Vector2) -> void:
	picker.draw_line(center + Vector2(-11,0), center + Vector2(5,0), WARM, 3)
	picker.draw_colored_polygon(PackedVector2Array([center+Vector2(4,-8),center+Vector2(11,0),center+Vector2(4,8)]), WARM)

func _draw_confirm() -> void:
	_box(confirm,Rect2(Vector2.ZERO,confirm.size),Color("167470" if confirm.is_hovered() else "0c5354"),GOLD,6,1)
	_ink(confirm,confirm.size*.5,"返回" if _draft.is_empty() else "确定",27,WARM,_face)

func _draw_target(button: Button, id: String) -> void:
	var item := manager.registry.item_for_entry(board.inventory.get_instance(id))
	if item == null: return
	var chosen: bool = not _draft.is_empty() and id == (_weapon if _keep else _draft.artifact)
	var area := Rect2(Vector2.ZERO,button.size)
	var line := Color("89ffda") if chosen else GOLD
	_box(button,area,Color("6cf9b619" if chosen or button.is_hovered() else "00000000"),line,9,3 if chosen else 2)
	var px := mini(24, int(area.size.x / 4.4))
	var center := Vector2(area.size.x*.5,area.size.y-px*.7)
	_box(button,Rect2(1,area.size.y-px*1.4,area.size.x-2,px*1.4-1),Color("093737" if chosen else "12212d"),Color.TRANSPARENT,6,0)
	if id == _weapon:
		_ink(button,center - Vector2(px*.5,0),"保留",px)
		_element(button,center + Vector2(px,0),_draft.original,px)
	elif item.category == "weapon":
		_ink(button,center,"选武器",px)
	else:
		_element(button,center - Vector2(px*1.45,0),item.element,px)
		_ink(button,center - Vector2(px*.5,0),"·",px)
		_relation(button,center + Vector2(px,0),item.element,px)
		if chosen and _options.any(func(o): return o.weapon == _weapon and o.artifact == id and o.part != _draft.part):
			_box(button,Rect2(1,1,area.size.x-2,px+4),Color("093737"),Color.TRANSPARENT,5,0)
			_ink(button,Vector2(center.x,px*.5+3),"再点换段",px-2)

func _draw() -> void:
	if _marker == Vector2.ZERO or picker.visible or manager.adjustment_open: return
	draw_set_transform(_marker, 0.0, Vector2.ONE * (2.0 / 3.0))
	draw_circle(Vector2.ZERO,21,Color("132734"),true,-1,true)
	draw_circle(Vector2.ZERO,20,GOLD,true,-1,true)
	draw_circle(Vector2.ZERO,18.5,Color("0e5546"),true,-1,true)
	for delta: Vector2 in [Vector2(-10,-4),Vector2(-4,-9),Vector2(4,-9),Vector2(10,-4)]:
		draw_circle(delta,3.5,WARM,true,-1,true)
	for delta: Vector2 in [Vector2(0,3),Vector2(-4,7),Vector2(4,7)]:
		draw_circle(delta,5.5,WARM,true,-1,true)
	draw_set_transform(Vector2.ZERO)
	if _paused:
		var box := Rect2(entry.position - Vector2(89,0),Vector2(382,54))
		if _compact: box = Rect2(680,184,382,54)
		_box(self,box,Color("0b2831"),GOLD,8)
		var c := box.get_center()
		_ink(self,c-Vector2(128,0),_item_name(_selected.weapon),23,WARM,_face,109)
		_element(self,c-Vector2(48,0),_selected.element,25)
		_relation(self,c+Vector2(13,0),_selected.element,24)
		_ink(self,c+Vector2(117,0),_item_name(_selected.artifact),23,WARM,_face,125)
