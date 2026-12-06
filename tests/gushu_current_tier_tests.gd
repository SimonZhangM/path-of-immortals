extends "res://tests/gushu_achievement_ui_tests.gd"
const CURRENT_OUT := "res://artifacts/gushu-status-test-save-20261127/"
const TRAINING := "base.achievement.training."

func capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(CURRENT_OUT + filename + ".png")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(CURRENT_OUT)
	MapLoadoutStore.GameSaveSession.index_path = CURRENT_OUT + "session.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	state = fresh()
	check(not tier_view(state,"base.achievement.realm.1").ready, "mortal not eligible")
	state.growth = CultivationGrowth.initial(1)
	check(tier_view(state,"base.achievement.realm.1").ready, "entering qi counts as first realm")
	check(tier_view(state,"base.achievement.realm.1").condition == "由凡人进入炼气期。", "realm condition is explicit")
	check(A.claim(state,"base.achievement.realm.1").is_empty(), "qi character can claim realm reward")
	var legacy := state.snapshot()
	legacy.achievements.erase("advanced")
	check(state.restore(legacy).is_empty() and state.achievements.advanced.is_empty(), "old ledger migrates without auto-advance")
	var invalid := state.snapshot()
	invalid.achievements.advanced[TRAINING+"1"] = true
	check(not state.restore(invalid).is_empty(), "unclaimed advance marker rejected")
	check(not A.advance_tier(state,TRAINING+"1").is_empty(), "cannot advance before claim")
	map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.arrival_point_id = POINT
	map.defer_map_music = true
	map.defer_location_save = true
	map.defer_optional_views = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "map starts")
	if not map.startup_error.is_empty(): quit(1); return
	var sample := fresh().snapshot()
	sample.is_test_save = true
	sample.growth = CultivationGrowth.initial(1)
	sample.achievements.counters.training_usec = 60 * 60000000
	check(map.loadout.restore(sample).is_empty(), "load cumulative 60-day fixture")
	map.inventory_save_path = CURRENT_OUT + "character.json"
	check(MapLoadoutStore.save(map.loadout,map.inventory_save_path).is_empty(), "isolated initial save")
	check(map._try_start_event(POINT,"click",true), "open real ancient tree panel")
	var panel = map.achievement_panel
	await settle()
	check(panel.cards.size() == 4 and panel.cards.has(TRAINING+"1") and not panel.cards.has(TRAINING+"2"), "one current tier per series")
	check(map.loadout.is_test_save and panel.cards["base.achievement.realm.1"].ready_button.visible, "qi test save displays ready realm badge")
	check(panel.tabs.legend.text == "历程成就", "story category uses appropriate label")
	var card = panel.cards[TRAINING+"1"]
	check(is_equal_approx(card.ready_group.position.y + 18, card.size.y / 2), "progress group vertically centered")
	check(is_equal_approx(card.completed_image.get_rect().get_center().y,card.size.y / 2), "completed label vertically centered")
	var realm_card = panel.cards["base.achievement.realm.1"]
	check(is_equal_approx(realm_card.ready_group.position.y + realm_card.ready_button.get_rect().get_center().y,realm_card.size.y / 2), "binary ready badge shares completed center")
	check(card.tier.display_progress == 60 and card.level_icons.size() == 1, "first tier retains cumulative total")
	var art: TextureRect = panel.canvas.get_node("AncientTreeIllustration")
	check(art.texture.resource_path.ends_with("gushu-chatu.webp") and art.texture.get_image().has_mipmaps(), "new illustration imported with mipmaps")
	check(art.get_rect().is_equal_approx(Rect2(44,50,747 * art.texture.get_size().aspect(),747)), "illustration within inner frame")
	for resolution in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await settle()
		var count: Label = panel.count_label
		var ink_width := count.get_theme_font("font").get_string_size(count.text,HORIZONTAL_ALIGNMENT_LEFT,-1,count.get_theme_font_size("font_size")).x
		check(ink_width <= 171 and count.position.x + ink_width < 870 - 32, "compact count leaves gap before divider")
		await capture("current-tier-%d" % resolution.x)
	root.size = Vector2i(1920,1080)
	await settle()
	await click(panel.cards["base.achievement.realm.1"].ready_button)
	await create_timer(0.65).timeout
	check(map.loadout.is_test_save and map.loadout.achievements.unlocked.has("base.achievement.realm.1") and A.bonuses(map.loadout.achievements).hp_flat == 10 and A.bonuses(map.loadout.achievements).stamina_flat == 10 and A.bonuses(map.loadout.achievements).spirit_flat == 10 and A.bonuses(map.loadout.achievements).resource_bp == 0, "test-save realm click persists reward while keeping test flag")
	await click(card.ready_button)
	check(map.loadout.achievements.unlocked.has(TRAINING+"1"), "ready click persists reward")
	check(panel.cards.has(TRAINING+"1") and not panel.cards.has(TRAINING+"2"), "claim does not advance")
	await create_timer(0.65).timeout
	check(card.completed_image.visible and not card.completed_button.disabled, "completed badge becomes advance action after fade")
	var snapshot: Dictionary = map.loadout.snapshot().duplicate(true)
	var bonus: Dictionary = A.bonuses(map.loadout.achievements)
	map._close_achievement_panel()
	check(map._try_start_event(POINT,"click",true), "reopen before completed click")
	await settle()
	check(panel.cards.has(TRAINING+"1") and panel.cards[TRAINING+"1"].completed_image.visible, "reopen keeps completed first tier")
	card = panel.cards[TRAINING+"1"]
	map.inventory_save_path = CURRENT_OUT + "missing/cannot-save.json"
	await click(card.completed_button)
	check(map.loadout.snapshot() == snapshot and panel.cards.has(TRAINING+"1") and not panel.error_label.text.is_empty(), "failed advance save preserves state and card")
	map.inventory_save_path = CURRENT_OUT + "character.json"
	await click(card.completed_button)
	await settle()
	check(panel.cards.has(TRAINING+"2") and not panel.cards.has(TRAINING+"1") and not panel.cards.has(TRAINING+"3"), "completed click replaces with only second tier")
	card = panel.cards[TRAINING+"2"]
	check(card.tier.display_progress == 60 and card.tier.display_target == 180, "second tier uses accumulated 60/180")
	check(card.level_icons.size() == 2 and is_equal_approx(card.progress_bar.ratio,1.0/3.0), "second tier badge and cumulative progress")
	check(A.bonuses(map.loadout.achievements) == bonus and map.loadout.achievements.counters.training_usec == 60*60000000, "advance changes neither rewards nor counters")
	check(not A.advance_tier(map.loadout,TRAINING+"1").is_empty(), "stale advance rejected")
	var readback := fresh()
	check(MapLoadoutStore.load_into(readback,map.inventory_save_path).is_empty(), "reload saved advance")
	panel.present(A.view(readback))
	check(panel.cards.has(TRAINING+"2"), "current tier survives save reload")
	await settle()
	await capture("second-tier-1920")
	readback.achievements.counters.training_usec = 2160*60000000
	for i in range(2,5):
		check(A.claim(readback,TRAINING+str(i)).is_empty(), "claim cumulative tier %d" % i)
		if i < 4: check(A.advance_tier(readback,TRAINING+str(i)).is_empty(), "explicit advance %d" % i)
	panel.present(A.view(readback))
	check(panel.cards.has(TRAINING+"4") and panel.cards[TRAINING+"4"].completed_image.visible and panel.cards[TRAINING+"4"].completed_button.disabled, "last tier retains completed badge")
	check(not A.advance_tier(readback,TRAINING+"4").is_empty(), "no advance past final tier")
	map.queue_free()
	await settle()
	print("GUSHU CURRENT TIER: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
