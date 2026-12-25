extends "res://scripts/ui/gold_ornament.gd"
## Follow the gold lines in the lower right of map-event-chatframe.webp.
const START := 0.85
const DURATION := 3.55
const LOOP := 10.0
const ART_SCALE := 0.93

var age := -START
var cloud: Curve2D

func _init() -> void:
	name = "DialogueCloudLight"
	cloud = wire([
		Vector2(1950,506), Vector2(1936,506), Vector2(1910,506), Vector2(1900,506),
		Vector2(1885,506), Vector2(1885,486), Vector2(1899,486),
		Vector2(1909,486), Vector2(1917,486), Vector2(1929,486),
		Vector2(1946,486), Vector2(1945,466), Vector2(1924,466),
		Vector2(1896,466), Vector2(1871,465), Vector2(1847,465),
		Vector2(1834,465), Vector2(1834,452), Vector2(1848,452),
		Vector2(1852,452), Vector2(1857,452), Vector2(1863,452),
		Vector2(1881,452), Vector2(1881,434), Vector2(1854,434),
		Vector2(1831,434), Vector2(1822,434), Vector2(1805,434),
		Vector2(1802,429), Vector2(1797,430), Vector2(1789,430),
		Vector2(1780,430), Vector2(1762,429), Vector2(1777,440),
		Vector2(1762,440), Vector2(1731,440), Vector2(1711,440)])

# The background owns this node, so its position and fade are inherited.
# Match the atlas crop and landscape transform in dialogue_body_mask.gdshader.
func fit_panel(factor: float) -> void:
	scale = Vector2.ONE * factor * ART_SCALE
	position = (Vector2(2114,527) - Vector2(27,126) - Vector2(2067,525) * ART_SCALE) * factor

func restart() -> void:
	age = -START
	queue_redraw()

func advance(delta: float) -> void:
	if not visible: return
	var was_lit := age > 0.0 and age < DURATION
	age = fposmod(age + START + delta, LOOP) - START
	# Clear once at the end of a sweep, then leave the resting panel alone.
	if was_lit or (age > 0.0 and age < DURATION):
		queue_redraw()

func _draw() -> void:
	if age <= 0.0 or age >= DURATION:
		return
	var u := age / DURATION
	var power := smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.79, 1.0, u))
	var travel := cloud.get_baked_length() * lerpf(u, smoothstep(0.0, 1.0, u), 0.28)
	var point := cloud.sample_baked(travel)
	var trail := PackedVector2Array()
	for n in 33:
		trail.append(cloud.sample_baked(maxf(0.0, travel - (32 - n) * 1.46)))
	filament(trail, power * 0.77, 1.48)
	glow(point, 15.5, power * 0.55)
	sparkle(point, 9.0 + 1.3 * sin(u * 15.0), power * 0.86, 0.09 * sin(7.0 * u), 1.17)
	# Specks rise a few pixels off the trace, then disappear before reaching text.
	for i in 5:
		var t := fposmod(age * 1.47 + i * 0.618034, 1.0)
		var pos := cloud.sample_baked(maxf(0.0, travel - t * 51.0))
		pos += Vector2(4.5 * sin(i * 4.7 + t), -3.0 - 10.0 * t * (0.78 + 0.36 * cos(i * 2.5)))
		var opacity := sin(t * PI) * power * 0.75
		glow(pos, 4.4, opacity * 0.46)
		draw_circle(pos, 1.41 + 0.35 * cos(i * 3.5), Color(IVORY, opacity), true, -1, true)
