extends "res://scripts/ui/spell_sequence_sprite.gd"

# One battle action, several independently registered copies of the painted cels.
# The two composite sheets are the preview room's fixed-distance view.
var shots: Array[Sprite2D] = []
var _schedule: Array
var _flight_count: int
var _end_frame: int
var _source_length: float

func configure(track: Dictionary, phase: String, start: Vector2, target: Vector2, at: int) -> void:
	var volley: Dictionary = track.volley
	impact = phase == "impact"
	started_usec = at
	duration_usec = track.duration_usec if impact else track.impact_usec
	_origin = start
	_target = target
	position = start
	_arc = track.arcHeight
	_flight_count = int(track.sequences.projectile.frameCount)
	_end_frame = _flight_count + int(track.sequences.impact.frameCount) - 1
	_frames = int(track.sequences[phase].frameCount)
	hframes = _frames
	_schedule = volley.shots
	_source_length = volley.sourceLength
	var atlas: Texture2D = load("res://" + str(volley.sheet))
	for shot in _schedule:
		var layer := Sprite2D.new()
		layer.texture = atlas
		layer.hframes = int(volley.columns)
		layer.vframes = int(volley.rows)
		layer.centered = false
		layer.offset = -Vector2(volley.anchor[0], volley.anchor[1])
		layer.scale = Vector2.ONE * float(shot.length) / _source_length
		add_child(layer)
		move_child(layer, 0)
		shots.append(layer)
	sample(0)

func sample(age_usec: int) -> void:
	frame = clampi(floori(float(age_usec) * _frames / duration_usec), 0, _frames - 1)
	var tick := frame + (_flight_count if impact else 0)
	# Work in reference portrait units. Follow the curved path's tangent, with
	# the side lanes perpendicular to its endpoint even on right-to-left casts.
	var path := (_target - _origin) / scale.x
	var across := (path + Vector2.DOWN * 4.0 * _arc).normalized().orthogonal()
	for k in shots.size():
		var layer := shots[k]
		var shot: Dictionary = _schedule[k]
		layer.visible = tick >= shot.launch
		if not layer.visible: continue
		var u := minf(1.0, float(tick - shot.launch) / (shot.contact - shot.launch))
		var lane := across * float(shot.offset)
		var spread := sin(PI * 0.5 * u) + 0.18 * pow(sin(PI * u), 2)
		var slope := PI * 0.5 * cos(PI * 0.5 * u) + 0.18 * PI * sin(TAU * u)
		var tangent := path + Vector2.UP * 4.0 * _arc * (2.0*u - 3.0*u*u) + lane * slope
		layer.rotation = tangent.angle()
		layer.position = path*u + Vector2.UP * 4.0 * _arc * u*u*(1.0-u) + lane * spread
		# Start with the blade midpoint over the cell, end with its tip on the portrait.
		layer.position += tangent.normalized() * float(shot.length) * 0.5 * (1.0-u)
		if tick < shot.contact:
			layer.frame = roundi(u * (_flight_count - 1))
		else:
			var elapsed: float = float(tick - shot.contact) / (_end_frame - shot.contact)
			layer.frame = _flight_count + roundi(elapsed * (_end_frame - _flight_count))
