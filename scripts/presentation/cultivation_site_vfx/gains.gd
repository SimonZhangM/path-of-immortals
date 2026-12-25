extends "res://scripts/entry/root_particles/brush.gd"
## A flash follows a committed increase, never a clock tick or book selection.
const DURATION := 0.63
var session: MapCultivationSession
var bars: Array[CultivationProgressBar] = []
var shown := [0.0, 0.0]
var last_xp := 0
var last_books := {}
var lit_book := ""

func _init() -> void:
	visibility_changed.connect(_sync_visibility)

func bind(source: MapCultivationSession, cultivation: CultivationProgressBar, book: CultivationProgressBar) -> void:
	session = source
	bars = [cultivation, book]
	show()
	_sync_visibility()

func unbind() -> void:
	hide()
	_disconnect_session()
	session = null

func _disconnect_session() -> void:
	if session and session.presentation_events.is_connected(_on_commit):
		session.presentation_events.disconnect(_on_commit)

func _sync_visibility() -> void:
	_disconnect_session()
	shown.fill(0.0)
	lit_book = ""
	queue_redraw()
	if session and is_visible_in_tree():
		last_xp = session.cultivation_gain
		last_books = session.gains.duplicate()
		session.presentation_events.connect(_on_commit)

func _on_commit(_events: Array[Dictionary]) -> void:
	if session.cultivation_gain > last_xp:
		shown[0] = DURATION
	var id := session.selected_technique_id
	if not id.is_empty() and session.gains.get(id, 0) > last_books.get(id, 0):
		shown[1] = DURATION
		lit_book = id
	last_xp = session.cultivation_gain
	last_books = session.gains.duplicate()

func advance(delta: float, running: bool) -> void:
	if shown[0] <= 0.0 and shown[1] <= 0.0:
		return
	if session.selected_technique_id != lit_book:
		shown[1] = 0.0
	for i in 2:
		shown[i] = maxf(0.0, shown[i] - delta * (1.0 if running else 3.0))
	queue_redraw()

func _draw() -> void:
	for i in 2:
		if shown[i]<=0.: continue
		var bar := bars[i]
		if bar.ratio<=0.: continue
		var hue:=Color("ffbc43") if i==0 else Color("64dcff")
		var tip:=bar.position+Vector2(3.+(bar.size.x-6.)*bar.ratio,bar.size.y*.5)
		var u: float=1.-shown[i]/DURATION
		var a: float=smoothstep(0.,.16,u)*(1.-smoothstep(.19,1.,u))
		glow(tip,18,hue,.66*a)
		star(tip,10.,hue,a,0.,1.16)
		for j in 3:
			var d:=Vector2.from_angle(-1.12+j*1.03)*u*(12.+j)
			mote(tip+d,.96,hue,a*.86)
