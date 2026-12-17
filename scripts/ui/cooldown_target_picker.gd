extends Control
## The battle owns eligibility and remembered instance IDs. This overlay owns
## only the temporary pause, pointer and arc while the player makes a choice.
const HAND := preload("res://assets/UI-map-cursor-drag_ready.webp")
const Slot := preload("res://scripts/ui/spell_slot_particles.gd")
var game: GameManager
var ui: Control
var sim: BattleSimulation
var bag: InventoryView
var destination: InventoryView
var cast_id := ""
var picking := false
var automatic := false
var suppressed := false
var hostile := false
var hovered := ""
var point := Vector2.ZERO
var tip := Vector2.ZERO
var time := 0.0
var tint: Color
var core: Color
var dot_tex: Texture2D
var _previous_mouse := Input.MOUSE_MODE_VISIBLE

func setup(manager: GameManager, battle_ui: Control) -> void:
	game = manager
	ui = battle_ui
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dot_tex = Slot._soft_dot()
	game.battle_restarted.connect(_bind)
	game.inventory_changed.connect(_bind)
	game.battle_started.connect(_bind)
	_bind()

func _bind() -> void:
	var current := game.simulation
	var choices: Dictionary = current.timeline.item_choices if current != null and current.timeline != null else {}
	# Each learned spell can occupy only one slot on the player's board.
	if sim == current and choices.has(cast_id): return
	if picking: _close()
	sim = current
	cast_id = "" if choices.is_empty() else choices.keys()[0]
	suppressed = false
	visible = not cast_id.is_empty()
	set_process(visible)
	set_process_input(visible)
	if not visible: return
	bag = ui.ally_panel.bags[0]
	hostile = choices[cast_id]
	destination = ui.enemy_panel.bags[0] if hostile else bag
	automatic = game.is_item_automatic(cast_id)
	tint = Color("a6b5c8") if hostile else Color("24f6aa")
	core = Color("f8fbff") if hostile else Color("e5ffdc")
	queue_redraw()

func footprint(board:InventoryView,id:String)->Rect2:
	var entry:=board.inventory.get_instance(id)
	if entry.is_empty(): return Rect2()
	var item:=game.registry.item_for_entry(entry)
	var rect:=board.board_layout.footprint_rect(entry.cell,item.grid_size,board.size)
	return get_global_transform_with_canvas().affine_inverse()*board.get_global_transform_with_canvas()*rect

func badge()->Rect2:
	var r:=footprint(bag,cast_id)
	var w:=r.size.x*.26
	return Rect2(r.position+Vector2(r.size.x-w,0),Vector2(w,w))

func ready_now()->bool:
	return not sim.state.is_finished() and sim.state.item_runtime.get(cast_id,{}).get("manual_spell_ready",false)

func eligible(id: String) -> bool:
	return sim.timeline.valid_choice(cast_id, id)

func set_pointer(pos:Vector2)->void:
	point=pos
	hovered=""
	var local:=destination.get_global_transform_with_canvas().affine_inverse()*(get_global_transform_with_canvas()*pos)
	var id:=destination.inventory.item_at(destination._cell_at(local))
	if picking and eligible(id): hovered=id
	queue_redraw()

func begin() -> void:
	if picking or not ready_now() or sim.clock.paused: return
	game.pause_battle()
	if not sim.clock.paused: return
	# Pausing flushes the pending fraction of simulation time.
	if not ready_now():
		game.toggle_pause()
		return
	ItemTooltipHost.for_control(ui).dismiss()
	picking = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	tip = footprint(bag, cast_id).get_center()
	_previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	set_pointer(get_local_mouse_position())

func _close() -> void:
	picking = false
	hovered = ""
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = _previous_mouse
	queue_redraw()

func finish(id: String) -> void:
	if not id.is_empty() and not eligible(id): return
	_close()
	suppressed = id.is_empty()
	if sim != game.simulation or not sim.clock.paused: return
	game.toggle_pause()
	if not id.is_empty(): game.activate_manual(cast_id, id)

func _available() -> bool:
	return ui.is_visible_in_tree() and bag.is_visible_in_tree() and not bag.replay_mode and not game.adjustment_open and not sim.state.is_finished() and not is_instance_valid(ui._book_details)

func _input(event: InputEvent) -> void:
	if picking:
		if event is InputEventMouseMotion:
			set_pointer(event.position)
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT: finish("")
			elif event.button_index == MOUSE_BUTTON_LEFT:
				set_pointer(event.position)
				if not hovered.is_empty(): finish(hovered)
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			finish("")
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT: return
	if not _available() or sim.clock.paused or get_viewport().gui_is_dragging(): return
	if badge().has_point(event.position):
		game.set_item_automatic(cast_id, not game.is_item_automatic(cast_id))
		suppressed = false
	elif ready_now() and footprint(bag, cast_id).has_point(event.position):
		begin()
	else:
		return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	visible = _available()
	if picking and (not visible or not sim.clock.paused):
		_close()
	if not visible: return
	if automatic != game.is_item_automatic(cast_id):
		automatic = not automatic
		suppressed = false
	if automatic and not suppressed and not picking and ready_now() and not sim.clock.paused:
		begin()
	time+=delta
	if picking:
		var goal:=point
		if not hovered.is_empty():
			var rect:=footprint(destination,hovered)
			var uv:=(point-rect.get_center()).abs()/(rect.size*.5)
			# Begin the pull inside the edge and increase it toward the centre.
			goal=point.lerp(rect.get_center(),.82*(1.-smoothstep(.05,1.,maxf(uv.x,uv.y))))
		tip=tip.lerp(goal,1.-exp(-delta*29.))
	queue_redraw()

func _exit_tree() -> void:
	if picking: Input.mouse_mode = _previous_mouse

func glow(p:Vector2,r:float,strength:=1.)->void:
	var radius:=Vector2.ONE*r*(1.45 if hostile else 1.1)
	if hostile:
		draw_texture_rect(dot_tex,Rect2(p-radius*3.8,radius*7.6),false,Color(.08,.11,.18,.76*strength))
	draw_texture_rect(dot_tex,Rect2(p-radius*4.6,radius*9.2),false,Color(tint,.59*strength))
	draw_texture_rect(dot_tex,Rect2(p-radius*1.75,radius*3.5),false,Color(core,strength))

func _draw()->void:
	var b:=badge()
	if not b.has_area(): return
	var center:=b.get_center()
	var r:=b.size.x/2
	draw_circle(center,r,Color("092e31"),true,-1,true)
	draw_arc(center,r-1,0,TAU,48,Color("f1d991"),2,true)
	var fs:=roundi(r*1.35)
	draw_string(get_theme_default_font(),Vector2(b.position.x,center.y+.36*fs),"自" if automatic else "手",HORIZONTAL_ALIGNMENT_CENTER,b.size.x,fs,Color("fbebc6"))
	if not picking: return
	var origin:=footprint(bag,cast_id).get_center()
	var dest:=tip
	if not hovered.is_empty():
		var bounds:=footprint(destination,hovered)
		var border:=StyleBoxFlat.new()
		border.draw_center=false
		border.set_corner_radius_all(roundi(r*.56))
		for edge in [[14,.09],[9,.17],[5,.48],[2,.96]]:
			border.set_border_width_all(edge[0])
			border.border_color=Color(tint,edge[1]) if edge[0]>2 else core
			draw_style_box(border,bounds.grow(edge[0]*.5-3))
	var d:=dest-origin
	var length:=d.length()
	var px:=r/23.
	if length>2.:
		# One circular segment, sampled by angle. Tangents and speed stay continuous.
		var angle:=lerpf(.81,.52,smoothstep(r*13.,r*78.,length))
		var middle:=origin.lerp(dest,.5)-Vector2(d.y,-d.x)*.5/tan(angle)
		var radial:=origin-middle
		var arc_length:=radial.length()*angle*2.
		var path:=PackedVector2Array()
		var steps:=clampi(ceili(arc_length/(6.*px)),32,480)
		for i in steps+1: path.append(middle+radial.rotated(2.*angle*i/steps))
		var edge:=Color("32394a") if hostile else Color("075943")
		for layer in [[21.,.06],[15.,.10],[10.,.21],[6.,.49],[3.4,.94],[1.55,1.]]:
			var shade:=edge if layer[0]>=15. else (core if layer[0]<3. else tint)
			draw_polyline(path,Color(shade,layer[1]),layer[0]*px,true)
		# Stable spacing with slight individual drift. Newly revealed dust fades in.
		for i in 240:
			var amount:=clampf(arc_length/(6.8*px),0.,240.)
			if i>amount: break
			var t:=fposmod(i*.61803399+time*(.51+.11*sin(i*8.93)),1.)
			var offset:=radial.rotated(2.*angle*t)
			var wave:=sin(PI*t)
			var spread:=px*(5.8+float((i*13)%23))*(.80+.20*sin(time*4.+i))
			var p:=middle+offset+offset.normalized()*sin(i*7.07+t*3.1)*wave*spread
			var intensity:=minf(1.,amount-i)*(.3+.65*wave)*(.78+.22*cos(i+time*5.))
			glow(p,px*(1.2+.54*(i%4)),minf(1.,intensity*1.28))
	for p in [origin,dest]: glow(p,5.5*px)
	var hs:=Vector2.ONE*r*3.35
	draw_texture_rect(HAND,Rect2(point-hs*.5,hs),false)
