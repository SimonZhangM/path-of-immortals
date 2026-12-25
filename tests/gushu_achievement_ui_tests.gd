extends "res://tests/achievement_tests.gd"
const UI_OUT := "res://artifacts/gushu-ui-20261127/"
const POINT := "base.map.quyu.qingshizhen.point.n11"
var map

func settle() -> void:
	for i in 5: await process_frame

func click(control: Control) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = control.get_global_rect().get_center()
	root.push_input(motion, true)
	await settle()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await settle()

func scroll_at(control: Control) -> void:
	for i in 5:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_WHEEL_DOWN
		event.pressed = true
		root.push_input(event, true)
		await settle()
		event = event.duplicate()
		event.pressed = false
		root.push_input(event, true)
		await settle()

func capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(UI_OUT + filename + ".png")

func tier_view(s, id: String) -> Dictionary:
	for row: Dictionary in A.view(s).entries:
		for item: Dictionary in row.tiers:
			if item.id == id: return item
	return {}

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(UI_OUT)
	MapLoadoutStore.GameSaveSession.index_path = UI_OUT + "session.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	state = fresh()
	state.achievements.counters.kills = 200
	A.reconcile(state)
	check(A.bonuses(state.achievements).damage_bp == 0 and A.bonuses(state.achievements).hp_regen_bp == 0, "qualified statistics grant no rewards before click")
	check(tier_view(state, "base.achievement.kills.1").ready, "qualified tier is ready")
	check(not A.claim(state, "base.achievement.kills.2").is_empty(), "unfinished tier rejected")
	check(not A.claim(state, "base.achievement.realm.5").is_empty(), "future tier rejected")
	check(not A.claim(state, "base.achievement.unknown").is_empty(), "unknown tier rejected")
	check(A.claim(state, "base.achievement.kills.1").is_empty(), "valid explicit claim")
	check(A.bonuses(state.achievements).damage_bp == 200, "claimed reward applied once")
	var saved := state.snapshot().duplicate(true)
	check(not A.claim(state, "base.achievement.kills.1").is_empty() and state.snapshot() == saved, "duplicate claim has no mutation")
	check(state.restore(saved).is_empty() and A.bonuses(state.achievements).damage_bp == 200, "previously awarded saves retained")
	var legacy := fresh().snapshot()
	legacy.erase("achievements")
	legacy.save_info = {"playtime_ms":36000000}
	check(state.restore(legacy).is_empty() and state.achievements.unlocked.is_empty(), "legacy time becomes eligibility only")
	check(tier_view(state, "base.achievement.playtime.1").ready, "legacy known progress ready to claim")
	state.is_test_save = true
	check(A.claim(state, "base.achievement.playtime.1").is_empty(), "test save claim supported")
	map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.arrival_point_id = POINT
	map.defer_map_music = true
	map.defer_location_save = true
	map.defer_optional_views = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "map starts with achievement event")
	if not map.startup_error.is_empty(): quit(1); return
	var sample := fresh().snapshot()
	sample.achievements.counters.training_usec = 1800000000
	sample.achievements.counters.kills = 100
	sample.achievements.counters.herbs = 100
	check(map.loadout.restore(sample).is_empty(), "isolated UI fixture")
	map.inventory_save_path = UI_OUT + "character.json"
	check(MapLoadoutStore.save(map.loadout, map.inventory_save_path).is_empty(), "initial isolated save")
	check(map.achievement_panel == null, "panel created lazily")
	check(not map._start_registered_event(POINT, "arrival", true), "arrival does not open panel")
	check(map._try_start_event(POINT, "click", true), "node click opens panel")
	var panel = map.achievement_panel
	check(panel != null and panel.visible and map.travel.paused, "modal panel pauses travel")
	check(map.event_state.phase == "achievement_panel" and map.event_state.advance().is_empty(), "independent non-dialogue phase")
	check(not map.can_recover_achievements(), "panel blocks natural recovery")
	check(panel.tabs.size() == 6 and panel.selected_category == "training", "six categories default training")
	check(panel.view.total == 47 and panel.view.completed == 0, "real published counts")
	check(panel.effects.get_child_count() == 0, "unclaimed bonuses stay hidden")
	for effect in panel.effects.get_children():
		check(effect.get_child(0).name.begins_with("EffectIcon_") and effect.get_child(0).get_node_or_null("BonusIcon") != null, "effect icon populated")
	await settle()
	await capture("training-ready-1920")
	var card = panel.cards["base.achievement.training.1"]
	check(card.ready_group.visible and card.ready_button.visible and card.progress_bar.ratio == 1, "ready badge above full progress")
	check(card.level_icons.size() == 1 and not panel.cards.has("base.achievement.training.4"), "only current tier shown")
	for entry in panel.cards.values():
		check(entry.reward_box.size.x <= 446 and entry.reward_box.size.x > entry.reward_label.size.x, "reward box fits content and row: %s %s" % [entry.tier.id, entry.reward_box.size])
	var resources: Dictionary = map.loadout.growth.resources.duplicate()
	await click(card.ready_button)
	check(map.loadout.achievements.unlocked.has("base.achievement.training.1") and A.bonuses(map.loadout.achievements).cultivation_bp == 100, "click persists before publishing reward")
	check(card.animating and card.ready_group.modulate.a < 1, "progress and ready fade together")
	await create_timer(0.65).timeout
	check(not card.ready_group.visible and card.completed_image.visible and is_equal_approx(card.completed_image.modulate.a,1), "completed badge fades in")
	check(map.loadout.growth.resources == resources, "reward does not refill resources")
	check(panel.view.completed == 1, "summary updated after claim")
	var readback := fresh()
	check(MapLoadoutStore.load_into(readback, map.inventory_save_path).is_empty() and readback.achievements.unlocked.has("base.achievement.training.1"), "claim survives save reload")
	await capture("training-claimed-1920")
	check(panel.cards.size() == 4, "four current training series fit one page")
	check(panel.effects.get_child_count() == 1, "single claimed effect visible")
	var scrolled_state := fresh()
	for row: Dictionary in A.catalog().entries:
		for t: Dictionary in row.tiers:
			scrolled_state.achievements.unlocked[t.id] = {"day":0,"legacy":false}
	panel.view = A.view(scrolled_state)
	panel._refresh_summary()
	await settle()
	await scroll_at(panel.effect_scroll)
	check(panel.effect_scroll.scroll_vertical > 0, "right effect mouse wheel scrolls")
	panel.view = map.get_achievement_view()
	panel._refresh_summary()
	await settle()
	await click(panel.tabs.battle)
	await settle()
	check(panel.selected_category == "battle", "battle tab responds after scrolling: " + panel.selected_category)
	if not panel.cards.has("base.achievement.kills.1"):
		await capture("category-failure")
		quit(1)
		return
	check(panel.cards["base.achievement.kills.1"].level_icons.size() == 1 and not panel.cards.has("base.achievement.kills.5"), "later tiers remain hidden")
	var before: Dictionary = map.loadout.snapshot().duplicate(true)
	map.inventory_save_path = UI_OUT + "missing/cannot-save.json"
	var failed_card = panel.cards["base.achievement.kills.1"]
	await click(failed_card.ready_button)
	check(map.loadout.snapshot() == before and not panel.error_label.text.is_empty(), "failed save does not grant reward")
	check(not failed_card.animating and failed_card.ready_group.visible and not failed_card.ready_button.disabled, "failed claim remains retryable")
	map.inventory_save_path = UI_OUT + "character.json"
	await click(failed_card.ready_button)
	await create_timer(0.65).timeout
	check(A.bonuses(map.loadout.achievements).damage_bp == 200, "retry grants reward exactly once")
	root.size = Vector2i(2560,1440)
	await settle()
	await capture("battle-2560")
	await click(panel.tabs.craft)
	await settle()
	await capture("craft-2560")
	await click(panel.tabs.people)
	check(panel.cards.has("base.achievement.village_aid.1"), "people category shows village aid")
	await click(panel.leave_button)
	check(not panel.visible and not map.event_state.is_active() and not map.travel.paused, "leave returns to map")
	check(map._try_start_event(POINT,"click",true), "node can reopen")
	check(panel.cards["base.achievement.training.1"].completed_image.visible, "reopen retains completed badge")
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key, true)
	await settle()
	check(not panel.visible and not map.event_state.is_active(), "escape closes panel")
	map.queue_free()
	await settle()
	print("GUSHU ACHIEVEMENT UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
