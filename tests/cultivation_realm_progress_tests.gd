extends SceneTree

var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var qi := CultivationGrowth.initial(1)
	var summary := CultivationGrowth.realm_progress(qi)
	check(summary.current == 0 and summary.required == 1410000, "Qi begins at zero of 14100 cultivation")
	check(summary.thresholds == [50000, 115000, 200000, 310000, 450000, 625000, 840000, 1100000], "Eight actual cumulative thresholds mark layers two through nine")
	CultivationGrowth.award(qi, 114999)
	check(qi.get("experience", 0) == 25, "Only the completed layer awards experience")
	check(CultivationGrowth.realm_progress(qi).current == 114999 and qi.layer == 2, "Fractional cultivation retained before the third layer")
	CultivationGrowth.award(qi, 1)
	check(qi.get("experience", 0) == 50, "Exactly reaching the next layer awards once")
	check(CultivationGrowth.realm_progress(qi).current == 115000 and qi.layer == 3 and qi.progress == 0, "Automatic layer crossing never resets realm progress")
	CultivationGrowth.award(qi, 1295000)
	check(qi.layer == 10 and CultivationGrowth.realm_progress(qi).current == 1410000, "Layer ten fills the track")
	CultivationGrowth.award(qi, 400000)
	check(qi.get("experience", 0) == 225, "All nine layer rewards accumulate, with none for preparation")
	var promoted := qi.duplicate(true)
	CultivationGrowth.advance_realm(promoted)
	CultivationGrowth.award(promoted, CultivationGrowth.target(promoted))
	check(promoted.realm == 2 and promoted.layer == 2 and promoted.experience == 225, "Foundation entry and layers have no Qi rewards")
	var before := qi.duplicate(true)
	check(CultivationGrowth.realm_progress(qi).current == 1410000, "Breakthrough preparation does not extend this track")
	check(qi == before, "Projection is read only")
	for realm in range(1, 6):
		var state := CultivationGrowth.initial(realm)
		var start := CultivationGrowth.realm_progress(state)
		check(start.current == 0 and start.thresholds.size() == 8, "Each new realm starts empty with eight boundaries")
		state.layer = 10
		var full := CultivationGrowth.realm_progress(state)
		check(full.current == full.required and full.required > 0, "Every cultivation realm fills at layer ten")
	var mortal := CultivationGrowth.initial(0)
	mortal.progress = 3750
	var mortal_summary := CultivationGrowth.realm_progress(mortal)
	check(mortal_summary.current == 3750 and mortal_summary.required == 10000 and mortal_summary.thresholds.is_empty(), "Mortal preparation uses its own target with no invented layers")
	mortal.experience = 17
	CultivationGrowth.award(mortal, 6250)
	check(mortal.experience == 17, "Filling the mortal bar alone awards nothing")
	CultivationGrowth.advance_realm(mortal)
	check(mortal.experience == 117 and mortal.layer == 1, "First Qi grants the entry reward only")
	CultivationGrowth.award(mortal, 1410000)
	check(mortal.experience == 342 and mortal.layer == 10, "Mortal to Qi ten adds 325 in total")
	print("CULTIVATION_REALM_PROGRESS: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
