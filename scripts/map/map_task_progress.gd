extends "res://scripts/entry/root_particles/brush.gd"
## A short-lived overlay in TaskObjectiveRow, inside the tracker scroll clip.
const HONEY := Color("ffd062")
const PALE := Color("fff1ad")
const CHANGE := 1.14
const MAX_AREAS := 8
var current: Label
var held: Label
var message: Label
var marker: Control
var wash: ShaderMaterial
var completed := false
var new_target := false
var delivery := false
var ranges: Array[Vector2i] = []
var boxes: Array[Rect2] = []
var digits := Rect2()
var line := Rect2()
var pin := Rect2()
var phase := 0.
var seed_phase := 0.
var needs_layout := true

static func caption(goal: Dictionary) -> String:
	var text: String = goal.text
	if goal.get("show_count",false):
		text += ("（%d/%d）" if goal.get("inline_count",false) else " %d/%d") % [goal.current,goal.required]
	return text

# The tracker normally filters out newly completed objectives. Recover only the
# ones visible before this refresh, matching nested materials by their own ID.
static func changes(previous: Dictionary, entry: Dictionary) -> Dictionary:
	if previous.get("id","")!=entry.id: return {}
	var active := QuestTracking.objectives(previous)
	var changed := {}
	var finished := false
	var incoming := {}
	for row: Dictionary in entry.get("objectives",[]):
		for goal: Dictionary in row.get("requirements",[row]):
			if goal.has("id"): incoming[goal.id] = goal
	for old: Dictionary in active:
		if not old.get("show_count",false) or not old.has("id"): continue
		var goal: Dictionary = incoming.get(old.id,{})
		if not goal.get("show_count",false) or goal.get("required",0)!=old.required: continue
		if goal.current<=old.current: continue
		changed[old.id] = goal
		finished = finished or goal.get("completed",false)
	if changed.is_empty(): return {}
	# Preserve sibling lines and measure exact offsets. Two lines may have
	# identical counts or use Chinese parentheses around the count.
	var text := ""
	var spans: Array[Vector2i] = []
	var seed_value := 0.
	for row: Dictionary in (active if finished else QuestTracking.objectives(entry)):
		if not text.is_empty(): text+="\n"
		var goal: Dictionary = changed.get(row.get("id",""),row)
		var value := caption(goal)
		if changed.has(row.get("id","")):
			var count := "%d/%d" % [goal.current,goal.required]
			var start := text.length()+value.rfind(count)
			spans.append(Vector2i(start,start+count.length()-1))
			seed_value += float(goal.current)*2.39996
		text += value
	if spans.is_empty(): return {}
	var advances := false
	if finished:
		for goal: Dictionary in QuestTracking.objectives(entry):
			if not active.any(func(old: Dictionary): return old.get("id","")==goal.get("id","")):
				advances = true
				break
	return {"text":text,"ranges":spans,"hold":finished,"advance":advances,"seed":seed_value}

func play(label: Label,icon: Control,change: Dictionary) -> void:
	current = label
	marker = icon
	seed_phase = change.seed
	ranges = change.ranges
	completed = change.hold
	new_target = change.advance
	message = current
	if completed:
		# The real label and locate action already have the new objective.
		# This temporary sibling owns the old line's layout until it fades.
		held = current.duplicate(0)
		held.name = "CompletedCount"
		held.text = change.text
		current.hide()
		current.get_parent().add_child(held)
		message = held
	wash = ShaderMaterial.new()
	wash.shader = preload("map_task_count.gdshader")
	wash.set_shader_parameter("enter",1000.)
	message.material = wash
	current.get_parent().hidden.connect(_finish)
	z_index = 1

func _finish() -> void:
	if is_queued_for_deletion(): return
	if is_instance_valid(current):
		current.material = null
		current.show()
	if is_instance_valid(held):
		held.hide()
		held.queue_free()
	hide()
	set_process(false)
	queue_free()

func _measure() -> void:
	pin = marker.get_rect()
	line = Rect2(message.position,message.size)
	boxes.clear()
	var areas := PackedVector4Array()
	areas.resize(MAX_AREAS)
	if not delivery:
		for span in ranges:
			var bounds := message.get_character_bounds(span.x).merge(message.get_character_bounds(span.y))
			if not bounds.has_area(): continue
			if boxes.size()<MAX_AREAS:
				areas[boxes.size()] = Vector4(bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y)
			bounds.position += message.position
			boxes.append(bounds)
		if boxes.is_empty(): return
		line.position.y = boxes[0].position.y
		line.size = Vector2(boxes[0].end.x-line.position.x,boxes[0].size.y)
	elif not message.text.is_empty():
		var width := 0.
		for i in message.text.length():
			width = maxf(width,message.get_character_bounds(i).end.x)
		line.size.x = width
		line.size.y = message.get_character_bounds(0).size.y
	wash.set_shader_parameter("areas",areas)
	wash.set_shader_parameter("count",mini(boxes.size(),MAX_AREAS))
	needs_layout = false

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_finish()
		return
	phase += delta
	if phase>=(CHANGE+.89 if completed else 1.08):
		_finish()
		return
	if completed and not delivery and phase>=CHANGE:
		if not new_target:
			_finish()
			return
		delivery = true
		held.hide()
		held.queue_free()
		message = current
		current.material = wash
		wash.set_shader_parameter("leave",0.)
		wash.set_shader_parameter("enter",0.)
		current.show()
		needs_layout = true
		queue_redraw()
		return
	if needs_layout:
		_measure()
		if needs_layout: return
	var u := phase-CHANGE
	var light := smoothstep(.0,.11,phase)*(1.-smoothstep(.51,1.08,phase))
	var front := smoothstep(.27,.90,phase) if completed else .0
	var head := (line.size.x+20.)*front-10.
	var passing := smoothstep(.26,.38,phase)*(1.-smoothstep(.83,1.02,phase)) if completed else .0
	if delivery:
		head = (line.size.x+65.)*smoothstep(.0,.63,u)-20.
		light = .0
		passing = .74*smoothstep(.0,.17,u)*(1.-smoothstep(.50,.72,u))
		wash.set_shader_parameter("enter",head+24.)
	elif completed and new_target:
		wash.set_shader_parameter("leave",smoothstep(.91,CHANGE,phase))
	wash.set_shader_parameter("light",light)
	wash.set_shader_parameter("passing",passing)
	wash.set_shader_parameter("at",head)
	queue_redraw()

# Two fine lines gather under the changed numerals and lift off on the
# empty side of the row. A separate, longer sweep is reserved for completion.
func _curl(f: float) -> Vector2:
	var v := clampf(f,0.,1.)
	var lift := 14.+3.3*cos(seed_phase)
	return digits.position+Vector2(-3.+v*(digits.size.x+25.+4.*sin(seed_phase)),digits.size.y-.7+2.3*sin(v*PI*1.67)-lift*v*v*v*v)

func _flash() -> void:
	var q := phase
	var power := smoothstep(.0,.13,q)*(1.-smoothstep(.44,.89,q))
	var start := digits.get_center()
	glow(start,25.,GOLD,.16*bell(q-.23,.26))
	var f := 1.-pow(1.-clampf(q/.79,0.,1.),1.68)
	var arc := PackedVector2Array()
	var echo := PackedVector2Array()
	for i in 30:
		var k := i/29.
		var p := _curl(f*(.12+.88*k))
		arc.append(p)
		echo.append(p+Vector2(-3.,-2.9*sin(k*TAU)*f))
	silk(arc,HONEY,power,.77,true)
	silk(echo,HONEY,power*.62,.44)
	star(arc[-1],5.4+4.*bell(q-.41,.12),HONEY,power,.03+q*.65)
	for i in 9:
		var z := (q-.037*(i%6))/.77
		if z<=0. or z>=1.: continue
		var side := (i%3-1)*1.
		var tip := digits.end+Vector2(11.-float(i%4)*2.,-2.-float(i%2)*4.)
		var offset := Vector2(13.+side*8.+6.*sin(i*4.81+seed_phase),-10.-fmod(i*7.11+seed_phase*3.,22.))
		var p := tip+offset*pow(z,.71)+Vector2(3.*sin(i+6.*z+seed_phase),3.*z*z)
		mote(p,.80+.23*(i%4),HONEY,.88*sin(PI*z))

func _sweep(origin: float,duration: float,incoming: bool) -> void:
	var u:=clampf((phase-origin)/duration,0.,1.)
	if u<=.0 or u>=1.: return
	var f := smoothstep(.02,.90,u)
	var power := smoothstep(.0,.21,u)*(1.-smoothstep(.69,1.,u))
	var base := line.position+Vector2(-4.,line.size.y+1.35)
	var path := PackedVector2Array()
	for i in 40:
		var r := clampf(f-(1.-i/39.)*.68,0.,1.)
		path.append(base+Vector2((line.size.x+16.)*r,sin(r*TAU*1.2)*1.01-4.2*pow(r,6.)))
	silk(path,HONEY,power*(.55 if incoming else .81),.65,true)
	star(path[-1],6.1,HONEY,power*.88,.05+.94*u)
	for i in 14:
		var x := fmod(i*.618,1.)
		var life := (f-x)*1.82
		if life<=0. or life>1.: continue
		var p := base+Vector2((line.size.x+13.)*x+6.*life,-(3.+5.*(i%3))*life)
		mote(p,.67+(i%3)*.21,HONEY,power*.77*sin(PI*life))

func _guide(u: float) -> void:
	var p := pin.get_center()+Vector2(.0,-2.5)
	var power := bell(u-.21,.165)
	glow(p,20.,HONEY,.54*power)
	star(p+Vector2(4.,-4.),8.6,HONEY,power,.32+u)
	for i in 8:
		var v := (u-.02-.031*(i%3))/.76
		if v<=0. or v>=1.: continue
		var d:=radial(2.4*i+.25)
		mote(p+d*(5.+(9.+i%4)*sqrt(v)),.91+.28*(i%2),PALE,.83*sin(v*PI))

func _draw() -> void:
	if needs_layout: return
	if not delivery:
		if phase<1.:
			for bounds in boxes:
				digits = bounds
				_flash()
		if completed: _sweep(.27,.81,false)
	else:
		_guide(phase-CHANGE)
		_sweep(CHANGE,.81,true)
