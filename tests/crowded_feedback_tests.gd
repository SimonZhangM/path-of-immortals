extends SceneTree

const Layout := preload("res://scripts/ui/damage_number_layout.gd")
const FIRE := "base.element.fire"
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func check_burst(layout: Layout, speed: int) -> void:
	# Same timing and local text sizes as the 6.5–12.9s mantis fixture.
	var times := [30,60,60,75,75,90,90,105,120,135,165]
	var size := Vector2(272,272)
	var blocked: Array[Rect2] = [Rect2(65,235,142,31),Rect2(270,188,82,34)]
	var hits: Array[Rect2] = []
	for j in times.size():
		var taken: Array[Rect2] = []
		for k in j:
			var age: float = (times[j] - times[k]) * 2.0 / speed
			if age >= 48: continue
			var r := hits[k]
			r.position += Layout.FALL * age / 48
			taken.append(r)
		var box := Vector2(71 if j in [1,5,7,8,9,10] else 48,82 if j == 0 else 40)
		var rect := Rect2(layout.pick(size, box, taken, blocked), box)
		var p := rect.get_center() / size
		var radius := 0.354 - 0.075 * pow(absf((p.y - 0.5) / 0.375), 2.25)
		check(is_equal_approx(absf(p.x - 0.5), radius), "new number on approved curve")
		check(not Layout._overlaps(rect, taken), "independent numbers remain separate")
		check(not Layout._overlaps(rect.expand(rect.end + Layout.FALL), blocked), "full vertical path clear")
		hits.append(rect)

func make_hit(layout: Layout, active: Array[HitFeedback], kind: String, element: String) -> HitFeedback:
	var hit := HitFeedback.new()
	root.add_child(hit)
	hit.size = Vector2(272,272)
	hit.configure(20, 0, 0, 0, false)
	if kind != "": hit.show_impact(kind, Vector2.RIGHT)
	if element != "": hit.show_element(element, kind, Vector2.RIGHT)
	active.append(hit)
	hit.place_loss(layout, active, [])
	return hit

func run() -> void:
	var layout := Layout.new()
	for i in Layout.STEPS + 1:
		var l := Layout.point(Vector2.ONE,-1,i)
		var r := Layout.point(Vector2.ONE,1,i)
		check(is_equal_approx(l.x+r.x,1.0) and is_equal_approx(l.y,r.y), "mirrored points")
	check(Layout.point(Vector2.ONE,1,32).x > Layout.point(Vector2.ONE,1,0).x, "widest at mid-height")
	for speed in [1,2]:
		for n in range(1,151):
			layout.rng.seed = n
			check_burst(layout,speed)
	var active: Array[HitFeedback] = []
	for sand_first in [true,false]:
		active.clear()
		var first := make_hit(layout,active,"" if sand_first else "穿刺",FIRE)
		var second := make_hit(layout,active,"穿刺" if sand_first else "",FIRE)
		var sand := first if sand_first else second
		var spear := second if sand_first else first
		check(sand.element_impact.visible and not spear.element_impact.visible and spear.impact_sprite.visible, "one standalone fire and one physical hit")
		var start := spear.number_bounds()
		spear._process(0.1)
		sand._process(0.1)
		var follow := make_hit(layout,active,"斩击",FIRE)
		check(follow.element_impact.visible and spear.impact_sprite.modulate.a == 0, "new contact retains fire and trims old tail")
		spear._process(0.1)
		check(spear.number_bounds().position == start.position + Layout.FALL * 0.25, "trimmed hit still falls vertically")
		check(spear._numbers.modulate.a == 0.75, "unchanged fade")
	active.clear()
	var burst := make_hit(layout,active,"穿刺",FIRE)
	burst._process(0.04)
	make_hit(layout,active,"钝击","")
	check(burst.impact_sprite.modulate.a == 1, "retain the attack opening")
	var full: Array[Rect2] = [Rect2(0,0,272,272)]
	var spill := Rect2(layout.pick(Vector2(272,272),Vector2(70,40),full,[]),Vector2(70,40))
	check(not spill.intersects(full[0]), "overflow retains an extra number without overwriting")
	print("CROWDED FEEDBACK: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
