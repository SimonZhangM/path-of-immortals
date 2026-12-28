extends Sprite2D

const LotusDew := preload("res://scripts/presentation/lotus_dew.gd")
const ThunderRay := preload("res://scripts/presentation/thunder_ray.gd")

var impact := false
var action_id: int
var weapon_id := ""
var skip_windup := false
# Hold the original instance. Breaking or replacing a screen clears that dictionary.
var bound_screen: Variant = null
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
var _weapon_fps := 0.0
var _contact_remainder := 0
var _windup_frames: int
var _terminal_elapsed := 0
var _contact_usec := 0
var _contact_layer: Sprite2D
var _blend_usec: int
var _target_cue: Sprite2D
var _ray: ThunderRay
var _cue_start_usec: int
var _cue_fps: int
var _cue_angle: float

func configure(track: Dictionary, phase: String, start: Vector2, target: Vector2, at: int) -> void:
	var seq: Dictionary = track.sequences[phase]
	impact = phase in ["impact", "enemyImpact", "casterShield"]
	started_usec = at
	_contact_usec = track.get("contact_usec", 0)
	_fit_to_endpoints = seq.get("fitToEndpoints", false)
	duration_usec = int(track.impact_usec) if phase == "projectile" and not _fit_to_endpoints else roundi(seq.frameCount * 1_000_000.0 / seq.fps)
	_origin = start
	_target = target
	_arc = track.get("arcHeight", 0.0)
	if track.get("subject") == "weapon":
		_arc = minf(_arc, start.distance_to(target) * 0.16)
		_weapon_fps = seq.fps
		if impact: _contact_remainder = roundi((track.impact_usec - track.impactMs * 1000.0) * _weapon_fps)
	if phase == "projectile" and track.has("slot_usec"):
		# The enemy wind-up begins after the weapon particles, on the same cast clock.
		duration_usec = track.impact_usec - track.slot_usec
		_weapon_fps = seq.fps
		_contact_remainder = roundi((track.slot_usec - track.slotMs * 1000.0) * _weapon_fps)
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
	if seq.get("overlay") == "lotus_dew":
		# Cancel only the sheet scale. Portrait scaling is inherited by both layers.
		LotusDew.new().bind(self, float(seq.displayExtent) / float(seq.sourceExtent))
	elif seq.get("overlay") == "thunder_ray":
		_ray = ThunderRay.new()
		_ray.scale = Vector2.ONE / scale
		add_child(_ray)
	if _fit_to_endpoints: scale.x = start.distance_to(target) / (_anchor.x - _launch_anchor.x)
	rotation = start.angle_to_point(target) if not impact and seq.get("alignToPath", true) else 0.0
	if phase == "projectile" and track.sequences.has("targetCue"):
		var cue: Dictionary = track.sequences.targetCue
		_cue_start_usec = roundi(cue.delayMs * 1000.0)
		_cue_fps = int(cue.fps)
		_target_cue = Sprite2D.new()
		_target_cue.texture = load("res://" + str(cue.sheet))
		_target_cue.hframes = int(cue.columns)
		_target_cue.vframes = int(cue.rows)
		_target_cue.centered = false
		_target_cue.offset = -Vector2(cue.anchor[0], cue.anchor[1])
		_target_cue.scale = Vector2.ONE * (float(cue.displayExtent) / cue.sourceExtent) / scale
		_cue_angle = arrival_rotation() if cue.get("inheritFlightAngle", false) else 0.0
		_target_cue.show_behind_parent = true
		add_child(_target_cue)
	sample(0)

func inherit_flight_angle(flight: Sprite2D) -> void:
	rotation = flight.arrival_rotation()
	if not flight._ray: return
	# Keep the same emitter through contact. A missed shot simply expires with its ray.
	_origin = flight._origin
	_ray = flight._ray
	flight._ray = null
	_ray.scale *= flight.scale / scale
	_ray.reparent(self, false)
	_ray.sample(self, _origin)

func blend_projectile(flight: Sprite2D, milliseconds: int) -> void:
	# The last painted cel lands under the impact, even if the previous draw was
	# several ticks before contact. The impact owns its lifetime and clock.
	_blend_usec = milliseconds * 1000
	_contact_layer = Sprite2D.new()
	_contact_layer.texture = flight.texture
	_contact_layer.hframes = flight.hframes
	_contact_layer.vframes = flight.vframes
	_contact_layer.frame = flight._frames - 1
	_contact_layer.centered = false
	_contact_layer.offset = -flight._anchor
	_contact_layer.scale = flight.scale / scale
	_contact_layer.rotation = flight.arrival_rotation() - rotation
	_contact_layer.show_behind_parent = true
	add_child(_contact_layer)

func sample(age_usec: int) -> void:
	if _contact_layer:
		_contact_layer.visible = age_usec < _blend_usec
		_contact_layer.modulate.a = clampf(1.0 - float(age_usec) / _blend_usec, 0, 1)
	var progress := clampf(float(age_usec) / duration_usec, 0, 1)
	var frame_position := progress * _frames
	# Each phase starts on the first whole microsecond of its frame. Preserve
	# the fractional offset at contact so the next cel never slips by a tick.
	if _weapon_fps > 0:
		frame_position = (age_usec * _weapon_fps + _contact_remainder) / 1_000_000.0
	frame = mini(_frames - 1, floori(frame_position))
	if skip_windup: visible = frame >= _windup_frames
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
	if _ray:
		_ray.sample(self, _origin)
	if _target_cue:
		# Keep the cue at the recipient while the flight owns its clock and lifetime, even on a miss.
		_target_cue.visible = age_usec >= _cue_start_usec and age_usec < duration_usec
		if _target_cue.visible:
			_target_cue.position = transform.affine_inverse() * _target
			_target_cue.rotation = _cue_angle - rotation
			_target_cue.frame = floori((age_usec - _cue_start_usec) * _cue_fps / 1_000_000.0)

func _arc_angle(progress: float) -> float:
	return (_target - _origin + Vector2.UP * (4 * _arc * (1 - 2 * progress))).angle()

func arrival_rotation() -> float:
	return _arc_angle(1.0) if _follow_arc else rotation

func advance(sim: BattleSimulation, delta: float) -> bool:
	if bound_screen != null and bound_screen.is_empty(): return false
	var age := sim.presentation_time_usec() - started_usec
	if sim.state.is_finished():
		if not impact or age < _contact_usec: return false
		age += _terminal_elapsed
		_terminal_elapsed += roundi(delta * sim.clock.speed_multiplier * 1_000_000)
	if age >= duration_usec: return false
	sample(age)
	return true
