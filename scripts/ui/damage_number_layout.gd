extends RefCounted

# Coordinates in the portrait's local space. Only sample on a new loss.
const STEPS := 64
const FALL := Vector2(0, 45)
# Private presentation RNG. Never consume simulation rolls or the global stream.
var rng := RandomNumberGenerator.new()

static func point(size: Vector2, side: float, index: int) -> Vector2:
	var t := 2.0 * index / STEPS - 1.0
	var radius := 0.354 - 0.075 * pow(absf(t), 2.25)
	return size * Vector2(0.5 + side * radius, 0.5 + 0.375 * t)

func pick(size: Vector2, box: Vector2, taken: Array[Rect2], blocked: Array[Rect2]) -> Vector2:
	var best := INF
	var options := PackedVector2Array()
	for side: float in [-1.0, 1.0]:
		var count := 0
		for other in taken:
			if (other.get_center().x - size.x * 0.5) * side > 0: count += 1
		if count * 2 > best: continue
		for i in STEPS + 1:
			var center := point(size, side, i)
			var rect := Rect2(center - box * 0.5, box)
			if rect.position.y < 0 or center.y + FALL.y > size.y: continue
			# Visible groups fall at the same speed. Only fixed UI needs the full path.
			if _overlaps(rect.grow(1), taken): continue
			if _overlaps(rect.expand(rect.end + FALL).grow(2), blocked): continue
			# Prefer the less crowded side, then separated bands along the arc.
			# All other free points remain available in dense bursts.
			var preferred := i in [5, 6, 22, 23, 24, 40, 41, 42]
			var score := count * 2 + (0 if preferred else 1)
			if score > best: continue
			if score < best:
				best = score
				options.clear()
			options.append(rect.position)
	if not options.is_empty():
		return options[rng.randi_range(0, options.size() - 1)]
	# Oversized or saturated stacks: keep every number, spilling up on the
	# side with more room. Never shift or reassign existing groups.
	return _overflow(size, box, taken, blocked)

static func _overlaps(rect: Rect2, others: Array[Rect2]) -> bool:
	for other in others:
		if rect.intersects(other): return true
	return false

static func _overflow(size: Vector2, box: Vector2, taken: Array[Rect2], blocked: Array[Rect2]) -> Vector2:
	var obstacles := taken.duplicate()
	for region in blocked:
		obstacles.append(Rect2(region.position - FALL, region.size + FALL))
	obstacles.sort_custom(func(a: Rect2, b: Rect2): return a.end.y > b.end.y)
	var best := Vector2(0, -INF)
	for side: float in [-1.0, 1.0]:
		var rect := Rect2(point(size, side, STEPS / 2) - box * 0.5, box)
		rect.position.x = clampf(rect.position.x, 0, maxf(0, size.x - box.x))
		for obstacle in obstacles:
			if rect.grow(2).intersects(obstacle):
				rect.position.y = obstacle.position.y - box.y - 2
		if rect.position.y > best.y: best = rect.position
	return best
