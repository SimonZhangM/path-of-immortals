extends "res://tests/fixtures/shop_test_base.gd"

const BOOK := "base.cultivation_book.water_04"
const Slots = MapLoadoutStore.SaveSlots
const Files = preload("res://scripts/entry/save_file.gd")
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")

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
	# Admitted at zero progress.
	state.knowledge = CultivationKnowledge.new()
	state.knowledge.admit(state.registry.library,BOOK)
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
	await check_learning(map, state, screen)
	print("TECHNIQUE PROGRESS COPY: %d checks, %d failures" % [checks, failures])
	map.free()
	quit(1 if failures else 0)

func capture(detail: Control, label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts/manual-learning-20261217"))
	await RenderingServer.frame_post_draw
	var area := Rect2i(detail.get_global_rect()).intersection(Rect2i(Vector2i.ZERO, root.size))
	root.get_texture().get_image().get_region(area).save_png("res://artifacts/manual-learning-20261217/"+label+".png")

func check_learning(map, state: MapLoadoutState, screen: MapTechniqueScreen) -> void:
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"quick_save":true})
	var folder := "user://learning-%d" % Time.get_ticks_usec()
	check(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(folder)) == OK, "isolated slots")
	Slots.auto_path = folder.path_join("inventory_loadout.json")
	MapLoadoutStore.GameSaveSession.index_path = folder.path_join("index.json")
	var path := Slots.working_path()
	var quick := Slots.quick_path()
	map.inventory_save_path = path
	var fixture := state.snapshot()
	fixture.growth = CultivationGrowth.initial(4)
	fixture.growth.roots = []
	fixture.growth.experience = 1500
	fixture.spirit_stones = 2250
	fixture.content_grants[MapLoadoutState.TEST_SPELL_GRANT] = false
	fixture.placements = []
	fixture.owned_units = {"book":BOOK}
	fixture.unit_enhancements = {}
	check(state.restore(fixture).is_empty(), "isolated book without roots")
	screen.save_path = path
	var library := state.registry.library
	var spell := "base.spell.water_01"
	var detail = screen.spell_detail
	var enhancement = screen.enhancement_detail
	var ranks = screen.progress_art.rank_selection
	ranks.select_rank(1)
	check(detail.learning_button.disabled and not MapLoadoutStore.learn_combat_stage(state,BOOK,1,"",path).is_empty(), "no early purchase")
	for amount in [600,1800,3600,10800,21600,64800,129600,388800]:
		check(CultivationGrowth.award_book(state.growth,library,state.knowledge,BOOK,amount*100)==amount*100,"unchanged practice requirement")
	check(state.knowledge.level(BOOK)==8 and not state.can_use_item(spell) and state.knowledge.learned_spells(library).is_empty(),"full practice grants no spells")
	var legacy := state.knowledge.snapshot()
	legacy.learned[BOOK].erase("spell_ranks")
	var old := CultivationKnowledge.new()
	check(old.restore(legacy,library,4) and old.learned_spells(library).size()==4,"legacy spells retained")
	state.changed.emit()
	ranks.select_rank(2)
	check(enhancement.learning_button.disabled and not MapLoadoutStore.learn_combat_stage(state,BOOK,2,enhancement.selected_branch,path).is_empty(),"preceding spell required")
	ranks.select_rank(1)
	for missing in ["stones","experience"]:
		state.spirit_stones = 99 if missing=="stones" else 2250
		state.growth.experience = 99 if missing=="experience" else 1500
		state.changed.emit()
		var before := state.snapshot()
		check(detail.learning_button.disabled and not MapLoadoutStore.learn_combat_stage(state,BOOK,1,"",path).is_empty() and state.snapshot()==before,"insufficient "+missing)
	state.growth.experience=1500
	state.spirit_stones=2250
	state.changed.emit()
	var original := state.snapshot()
	check(map._save_loadout(true).is_empty() and FileAccess.file_exists(path), "working file before learning")
	var before_hash := FileAccess.get_sha256(path)
	check_bad_costs(state, detail, path)
	await check_held_click(screen)
	check(state.snapshot()==original and FileAccess.get_sha256(path)==before_hash and not FileAccess.file_exists(quick), "switching ranks during click cancels the purchase")
	ranks.select_rank(1)
	var blocker := ProjectSettings.globalize_path(path + ".tmp")
	check(DirAccess.make_dir_absolute(blocker)==OK, "block working write")
	await click(detail.learning_button)
	check(not screen.primary_hint.text.is_empty() and state.snapshot()==original and FileAccess.get_sha256(path)==before_hash, "failed write is atomic and visible")
	check(not FileAccess.file_exists(quick) and Checkpoints.pending_quick.is_empty(), "failed learning cannot checkpoint")
	ranks.select_rank(3)
	check(screen.primary_hint.text.is_empty(), "no stale save error on a different rank")
	ranks.select_rank(1)
	check(DirAccess.remove_absolute(blocker)==OK, "allow retry")
	await settle()
	await capture(detail,"spell")
	await click(detail.learning_button)
	check(state.can_use_item(spell) and state.growth.experience==1400 and state.spirit_stones==2150 and count(state,spell)==1,"actual spell click charges both and issues one copy")
	var learned := Files.read(quick)
	var purchased: Array = learned.learning.learned[BOOK].spell_ranks
	check(learned.save_info.checkpoint_reason=="spell_learning" and purchased.size()==1 and purchased[0]==1 and learned.spirit_stones==2150 and learned.growth.experience==1400, "spell snapshot includes exactly one purchase")
	check(map._saved_loadout_revision==state.revision and map._save_loadout().is_empty() and FileAccess.get_sha256(path+".bak")==before_hash, "spell preserves pre-purchase backup")
	var spell_hash := FileAccess.get_sha256(quick)
	check(detail.learning_button.disabled and not MapLoadoutStore.learn_combat_stage(state,BOOK,1,"",path).is_empty() and FileAccess.get_sha256(quick)==spell_hash,"no repeated spell purchase")
	ranks.select_rank(2)
	await settle()
	for page in [detail, enhancement]:
		var value: Label = page.labels.ProgressValue1
		var width := value.get_theme_font("font").get_string_size(value.text,HORIZONTAL_ALIGNMENT_LEFT,-1,value.get_theme_font_size("font_size")).x
		var center: float = value.position.x + width * value.scale.x * 0.5
		check(value.text == "已圆满" and absf(center-page._rect(page.layout.progress_cards[1]).get_center().x) <= 1,"completed rank centered in its own card")
	enhancement.options_scroll.scroll_vertical = roundi(enhancement.cards[1].position.y)
	await settle()
	await click(enhancement.cards[1].marker)
	var chosen: String = enhancement.cards[1].record.branch_key
	check(enhancement.selected_branch==chosen and state.knowledge.branch(BOOK,2).is_empty(),"preview spends nothing")
	await capture(enhancement,"enhancement")
	check(FileAccess.get_sha256(quick)==spell_hash, "preview leaves quick file alone")
	before_hash = FileAccess.get_sha256(path)
	var quick_blocker := ProjectSettings.globalize_path(quick + ".tmp")
	check(DirAccess.make_dir_absolute(quick_blocker)==OK, "block only quick snapshot")
	await click(enhancement.learning_button)
	check(state.knowledge.branch(BOOK,2)==chosen and state.growth.experience==1350 and state.spirit_stones==2100,"actual enhancement click charges half")
	check(map._saved_loadout_revision==state.revision and map._save_loadout().is_empty() and FileAccess.get_sha256(path+".bak")==before_hash, "enhancement preserves backup")
	check(FileAccess.get_sha256(quick)==spell_hash and not Checkpoints.pending_quick.is_empty(), "pending quick keeps earlier snapshot")
	check(DirAccess.remove_absolute(quick_blocker)==OK and Checkpoints.flush_pending(path), "retry only the snapshot")
	var enhanced := Files.read(quick)
	check(enhanced.save_info.checkpoint_reason=="spell_enhancement" and enhanced.learning.learned[BOOK].branches["2"]==chosen and enhanced.growth.experience==1350 and enhanced.spirit_stones==2100, "retry is already paid")
	check(enhancement.learning_button.disabled and not MapLoadoutStore.learn_combat_stage(state,BOOK,2,chosen,path).is_empty(),"no repeated enhancement")
	root.get_node("GameSettings").apply_values({"quick_save":false})
	var kept := FileAccess.get_sha256(quick)
	for rank in range(3,9):
		ranks.select_rank(rank)
		var choice: String = enhancement.selected_branch if rank%2==0 else ""
		var exp_before := int(state.growth.experience)
		var stones_before := state.spirit_stones
		var issue := MapLoadoutStore.learn_combat_stage(state,BOOK,rank,choice,path)
		check(issue.is_empty() and exp_before-state.growth.experience==[200,100,300,150,400,200][rank-3] and stones_before-state.spirit_stones==[200,100,400,200,800,400][rank-3],"cost for rank %d %s" % [rank,issue])
	check(FileAccess.get_sha256(quick)==kept and Checkpoints.pending_quick.is_empty(), "disabled action checkpoints keep previous quick file")
	var reload_state: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(reload_state,path).is_empty() and reload_state.knowledge.snapshot()==state.knowledge.snapshot() and reload_state.growth.experience==0 and reload_state.spirit_stones==0 and count(reload_state,spell)==1,"all eight purchases persisted")

func check_held_click(screen: MapTechniqueScreen) -> void:
	var ranks = screen.progress_art.rank_selection
	await click(ranks.rank_buttons[0])
	var button: Button = screen.spell_detail.learning_button
	check(not button.disabled, "first spell available")
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event, true)
		await settle()
		if not down: continue
		check(button.button_pressed, "pointer is holding learn")
		for code in [KEY_RIGHT, KEY_RIGHT, KEY_SPACE]:
			for pressed in [true, false]:
				var key := InputEventKey.new()
				key.keycode = code
				key.physical_keycode = code
				key.pressed = pressed
				root.push_input(key, true)
			await settle()
		check(ranks.selected_rank == 3 and not button.disabled, "keyboard shows another affordable spell before release")

func check_bad_costs(state: MapLoadoutState, detail, path: String) -> void:
	var rules := CultivationGrowth.rules()
	var snapshot := state.snapshot()
	for field in ["combat_learning_experience", "combat_learning_stones"]:
		var original: Array = rules[field]
		for invalid in [null, [], [100], [100,200,300,400,500], [-100,200,300,400], [0,200,300,400],
				[1.5,200,300,400], [101,200,300,400], ["100",200,300,400], [INF,200,300,400], [100,200,300,9007199254740992]]:
			rules[field] = invalid
			var error := MapLoadoutStore.learn_combat_stage(state, BOOK, 1, "", path)
			check(error==CultivationGrowth.INVALID_LEARNING_COST and state.snapshot()==snapshot, "invalid fee rejected: "+field)
		state.changed.emit()
		check(detail.learning_button.disabled and detail.labels.LearningButtonCaption.text=="费用配置异常", "no purchase with invalid cost")
		rules[field] = original
	state.changed.emit()
	check(not detail.learning_button.disabled, "valid costs restore learning")
