extends Sprite2D

var impact := false
var action_id: int
var started_usec: int
var duration_usec: int
var _origin: Vector2
var _target: Vector2
var _anchor: Vector2
var _launch_anchor: Vector2
var _arc: float
var _follow_arc := false
var _fit_to_endpoints := false
var _frames: int
var _windup_frames: int
var _terminal_elapsed := 0

func configure(track: Dictionary, phase: String, start: Vector2, target: Vector2, at: int) -> void:
	var seq: Dictionary = track.sequences[phase]
	impact = phase == "impact"
	started_usec = at
	_fit_to_endpoints = seq.get("fitToEndpoints", false)
	duration_usec = int(track.impact_usec) if phase == "projectile" and not _fit_to_endpoints else roundi(seq.frameCount * 1_000_000.0 / seq.fps)
	_origin = start
	_target = target
	_arc = track.get("arcHeight", 0.0)
	_follow_arc = seq.get("followArc", false)
	_frames = int(seq.frameCount)
	_windup_frames = int(seq.get("windupFrames", 0))
	_anchor = Vector2(seq.anchor[0], seq.anchor[1])
	var launch: Array = seq.get("launchAnchor", seq.anchor)
	_launch_anchor = Vector2(launch[0], launch[1])
	texture = load("res://" + str(seq.sheet))
	hframes = int(seq.columns)
	vframes = int(seq.rows)
	centered = false
	scale = Vector2.ONE * float(seq.displayExtent) / float(seq.sourceExtent)
	if _fit_to_endpoints: scale.x = start.distance_to(target) / (_anchor.x - _launch_anchor.x)
	rotation = start.angle_to_point(target) if not impact and seq.get("alignToPath", true) else 0.0
	sample(0)

func sample(age_usec: int) -> void:
	var progress := clampf(float(age_usec) / duration_usec, 0, 1)
	var frame_position := progress * _frames
	frame = mini(_frames - 1, floori(frame_position))
	if _fit_to_endpoints:
		offset = -_launch_anchor
		position = _origin
		return
	# Keep the casting cell and its anchor fixed while the first cels form the spell.
	if _windup_frames > 0:
		progress = maxf(0.0, (frame_position - _windup_frames) / (_frames - _windup_frames))
	offset = -_launch_anchor.lerp(_anchor, progress)
	position = _target if impact else _origin.lerp(_target, progress) + Vector2.UP * (4 * _arc * progress * (1 - progress))
	if _follow_arc:
		rotation = _arc_angle(progress)

func _arc_angle(progress: float) -> float:
	return (_target - _origin + Vector2.UP * (4 * _arc * (1 - 2 * progress))).angle()

func arrival_rotation() -> float:
	return _arc_angle(1.0) if _follow_arc else rotation

func advance(sim: BattleSimulation, delta: float) -> bool:
	var age := sim.presentation_time_usec() - started_usec
	if sim.state.is_finished():
		if not impact: return false
		age += _terminal_elapsed
		_terminal_elapsed += roundi(delta * sim.clock.speed_multiplier * 1_000_000)
	if age >= duration_usec: return false
	sample(age)
	return true
