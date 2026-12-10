extends "res://tests/map_shop_tests.gd"

const BOOK := "base.cultivation_book.water_04"

func run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "Qingshihewan map starts")
	if not map.startup_error.is_empty(): quit(1); return
	var state: MapLoadoutState = map.loadout
	# Model a player who has found a book but has yet to train it.
	state.map_shortcuts.technique_book_acquired = true
	state.knowledge = CultivationKnowledge.new()
	var learning_before := state.knowledge.snapshot()
	var stones_before := state.spirit_stones
	var owned_before := state.carried_owned().duplicate(true)
	map.set_technique_open(true)
	check(map.is_technique_open(), "formal map technique panel opens")
	if not map.is_technique_open(): quit(1); return
	var screen: MapTechniqueScreen = map.technique_screen
	check(screen.focus_book(BOOK), "select Hanyue")
	await settle()
	var effects: Array[String] = []
	for label: Label in screen.progress_art.captions:
		if label.get_meta("kind") == "ChoiceEffect" and label.is_visible_in_tree():
			effects.append(label.text)
	check(effects == ["（气血增伤）", "（命中施霜）", "（克制增伤）", "（攻甲强化）", "（减耗提速）", "（增伤施霜）", "（气血增伤）", "（舍伤施霜）"], "eight middle-column effects in rank and branch order")
	for index in 4:
		screen.progress_art.rank_selection.select_rank(2 * index + 1)
		await settle()
		var detail = screen.spell_detail
		var spell_id := "base.spell.water_%02d" % (index + 1)
		check(detail.is_visible_in_tree() and detail.selected_spell_id == spell_id, "select odd rank " + spell_id)
		var expected := "消耗%d灵力" % [2, 4, 6, 10][index]
		var visible_points: Array[String] = []
		var labels: Array = detail.body_labels if detail.body_scroll.visible else detail.labels.values()
		for label: Label in labels:
			if label.is_visible_in_tree(): visible_points.append(label.text)
		check("\n".join(visible_points).contains(expected), "detail shows " + expected)
		check(detail.labels.LearningCost.text == str([100, 200, 400, 800][index]), "learning stones use a separate field")
		check(detail.labels.ProgressValue0.text == "0 / 8", "zero-rank player sees the real ledger")
	var art_preview := preload("res://scripts/map/map_technique_practice_view.gd").new()
	art_preview.library = state.registry.library
	var sample := art_preview.read(BOOK)
	check(sample.achieved == 2 and sample.target == 3600 and sample.practice == 0, "unbound artwork uses the 2/8 sample")
	check(state.knowledge.snapshot() == learning_before and state.spirit_stones == stones_before and state.carried_owned() == owned_before, "browsing preserves learning, currency and owned units")
	print("TECHNIQUE PROGRESS COPY: %d checks, %d failures" % [checks, failures])
	map.free()
	quit(1 if failures else 0)
