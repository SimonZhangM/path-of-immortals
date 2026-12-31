extends RefCounted
## One driver per battle portrait. The hit supplies its presentation age, never a timer.
const Frames := preload("res://scripts/presentation/enemy_portrait_frames.gd")
const RecoilShader := preload("res://scripts/ui/portrait_recoil.gdshader")
const REST := Vector4(0, 0, 0, 1) # UV offset, roll, uniform scale
# Peak poses on the uncompressed animation timeline, in seconds.
const CHASE_PEAK := {"穿刺": 0.020, "斩击": 0.050, "钝击": 2.0 / 60.0}
var _face: TextureRect
var _rest: ShaderMaterial
var _material := ShaderMaterial.new()
var _driver: Node
var _kind: String
var _axis: Vector2
var _critical := false
var _frame := -1
var _pose := REST
var _from := REST
var _light := 0.0
var _from_light := 0.0
var _chase_window := 0.0

func _init(face: TextureRect, precut: bool) -> void:
	_face = face
	_rest = face.material
	_material.shader = RecoilShader
	if precut:
		var geom := Frames.geometry
		_material.set_shader_parameter("radius", float(geom.portrait_radius) / float(geom.portrait_canvas_size))

func begin(driver: Node, kind: String, direction: Vector2, critical: bool, chase_window := 0.0) -> bool:
	# For simultaneous hits prefer a critical over a normal, never sum offsets.
	var frame := Engine.get_process_frames()
	if _frame == frame and is_instance_valid(_driver) and not _driver.is_queued_for_deletion() and (_critical or not critical):
		return false
	_frame = frame
	_driver = driver
	_kind = kind
	_axis = direction.normalized()
	_critical = critical
	_chase_window = chase_window
	_from = _pose
	_from_light = _light
	return true

func release(driver: Node) -> void:
	if _driver != driver: return
	_driver = null
	_pose = REST
	_light = 0.0
	if not is_instance_valid(_face): return
	if _rest != null: _rest.set_shader_parameter("portrait_size", _face.size)
	_face.material = _rest

# A normalized, damped impulse followed by one small opposite overshoot.
static func _wave(t: float, half_period: float, decay: float, cutoff: float) -> float:
	if t <= 0.0 or t >= cutoff: return 0.0
	var omega := PI / half_period
	var peak := atan(omega / decay) / omega
	var push := sin(t * omega) * exp(-decay * (t - peak)) / sin(peak * omega)
	return push * (1.0 - smoothstep(cutoff * 0.738095, cutoff, t))

func sample(driver: Node, t: float) -> bool:
	if driver != _driver: return false
	if t <= 0.0: return true
	var blend_time := 0.033
	# A fast chase can step straight from rest to the rebound. Show the peak
	# once, then catch up on the next frame. Never replay an expired contact.
	if _chase_window > 0.0:
		var peak: float = CHASE_PEAK[_kind]
		blend_time = minf(blend_time, peak)
		if t >= peak:
			if t < _chase_window: t = peak
			_chase_window = 0.0
	var shift := Vector2.ZERO
	var roll := 0.0
	var zoom := 1.0
	var light := 0.0
	var side := -1.0 if _axis.x < 0 else 1.0
	match _kind:
		"钝击":
			var press := _wave(t, 0.105, 18.0, 0.210)
			roll = 0.044 * press * side
			var pivot := Vector2(0.13 * side, 0.18)
			shift = Vector2(0.022 * side, 0.029) * press + pivot - pivot.rotated(-roll)
			if _critical: shift.y *= 1.2
		"穿刺":
			shift = _axis * 0.0365 * _wave(t, 0.062, 33.0, 0.124)
			if _critical: shift *= 1.25
		"斩击":
			shift = Vector2(-0.022 * side, 0.015) * _wave(t, 0.116, 21.0, 0.205)
			roll = 0.101 * side * _wave(t, 0.149, 15.0, 0.276)
			if _critical: roll *= 1.2
		"法术型":
			zoom -= 0.071 * _wave(t, 0.167, 12.5, 0.30)
			light = 0.335 * maxf(0.0, _wave(t, 0.125, 30.0, 0.125))
	# Start a fresh contact from the last visible pose, even during a fast follow-up.
	var blend := smoothstep(0.0, blend_time, t) if _from != REST else 1.0
	_pose = _from.lerp(Vector4(shift.x, shift.y, roll, zoom), blend)
	_light = lerpf(_from_light, light, blend)
	if _pose == REST and _light == 0.0:
		release(driver)
		return false
	_material.set_shader_parameter("offset_uv", Vector2(_pose.x, _pose.y))
	_material.set_shader_parameter("roll", _pose.z)
	_material.set_shader_parameter("zoom", _pose.w)
	_material.set_shader_parameter("light", _light)
	if _face.material != _material:
		_material.set_shader_parameter("portrait_size", _face.size)
		_face.material = _material
	return true
