extends SceneTree

const Battle := preload("res://scenes/main/main.tscn")
const Indicator := preload("res://scripts/ui/armor_type_indicator.gd")
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func settle() -> void:
	for frame in 7: await process_frame

func equip(game: GameManager, code: String, cell := Vector2i.ZERO) -> void:
	var id := "test.armor." + code
	game.storage.put({"instance_id":id, "item_id":"base.map_item." + code,
		"units":[{"id":id, "uses_left":-1, "enhancement_level":0}]})
	check(game.equip(id,0,cell), "equip " + code)

func verify_tip(indicator: Indicator, kind: String, body: String, percents: Array) -> void:
	var tip := indicator._make_custom_tooltip(indicator.tooltip_text) as Control
	var captions := []
	var rates := []
	for label: Label in tip.find_children("*","Label",true,false):
		captions.append(label.text)
		if label.text.ends_with("%"): rates.append(label.text)
	check(indicator.armor_type == kind and kind in captions and body in captions, "armor and source " + kind)
	check(rates == percents, "defense rates " + kind + str(rates))
	if indicator.enemy_side:
		check("首次上阵·按一轮回复量折算后补充" in captions and "仅身甲决定甲型，破甲后仍有效。" not in captions, "enemy shows entry rates without player-only note")
	tip.free()

func verify_enemy_badge(player: PartyMemberCard, enemy: PartyMemberCard) -> void:
	var badge := enemy.armor_badge
	var player_rect := player.armor_badge.get_global_rect()
	var rect := badge.get_global_rect()
	var offset := player_rect.get_center().x - player.portrait.get_global_rect().get_center().x
	check(badge.is_visible_in_tree() and rect.size.is_equal_approx(player_rect.size), "same size enemy badge")
	check(absf(enemy.portrait.get_global_rect().get_center().x - rect.get_center().x - offset) < 1 and absf(rect.get_center().y - player_rect.get_center().y) < 1, "mirrored portrait badges")
	check(not rect.intersects(enemy.nameplate.get_global_rect()), "enemy badge clears nameplate")

func inspect(indicator: Indicator, view: String) -> void:
	var frame := indicator.get_theme_stylebox("panel","TooltipPanel")
	check(frame is StyleBoxEmpty, view + " avoids double tooltip backing")
	if DisplayServer.get_name() == "headless":
		var motion := InputEventMouseMotion.new()
		motion.position = indicator.get_global_rect().get_center()
		root.push_input(motion,true)
		await process_frame
		check(root.gui_get_hovered_control() == indicator, view + " armor hover")
		return
	var panel := indicator._make_custom_tooltip(indicator.tooltip_text) as Control
	panel.z_index = 100
	root.add_child(panel)
	panel.position = Vector2(390,360) if view == "bag" else Vector2(460,390)
	await settle()
	await RenderingServer.frame_post_draw
	var area := Rect2i(0,0,850,1080 if view == "bag" else 750)
	root.get_texture().get_image().get_region(area).save_png("res://tmp/armor-type-live-" + view + ".png")
	panel.queue_free()

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var scene := Battle.instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.use_saved_loadout = false
	game.enemy_id = "base.enemy.chisong_liaozhu"
	var ui = scene.get_node("MainUI")
	root.add_child(scene)
	game.set_process(false)
	var made := MapLoadoutStore.create_state(game.registry,game.registry.get_board("base.board.qinglan_1"))
	var state: MapLoadoutState = made.state
	var hero: PartyMemberState = game.party[0]
	hero.board = state.board
	hero.inventory = state.inventory
	hero.cultivation_rank_id = "base.cultivation.qi_refining"
	hero.definition.cultivation_rank = hero.cultivation_rank_id
	hero.definition.cultivation_layer = 10
	state.cultivation_rank_id = hero.cultivation_rank_id
	game.restart()
	await settle()
	var card: PartyMemberCard = ui.ally_panel.cards[0]
	var badge := card.armor_badge
	var center := card.portrait.get_global_rect().get_center()
	var original := badge.get_global_rect().get_center()
	check(absf(center.y-card.stat_icons.stamina.get_global_rect().get_center().y) < 3, "portrait and stamina center")
	check(badge.is_visible_in_tree() and not badge.is_pulsing(), "static player badge")
	var enemy: PartyMemberCard = ui.enemy_panel.cards[0]
	verify_enemy_badge(card,enemy)
	verify_tip(enemy.armor_badge,"轻甲","厚鬃皮",["50%","0%","100%","110%","80%","100%"])
	if DisplayServer.get_name() == "headless": await inspect(enemy.armor_badge,"enemy")
	check(not card.armor_status.visible and not card.barrier_status.visible, "empty defense bars stay hidden")
	verify_tip(badge,"无甲","未穿身甲",["0%","0%","120%","120%","120%","120%"])
	equip(game,"old_iron_helmet",Vector2i(1,0))
	check(badge.armor_type == "无甲" and not badge.is_pulsing(), "helmet does not change class")
	equip(game,"t01_0055")
	check(badge.is_pulsing(), "light armor pulses")
	verify_tip(badge,"轻甲","皮护甲",["50%","50%","100%","110%","80%","100%"])
	equip(game,"t01_0057")
	check(badge.icon.texture is AtlasTexture, "heavy armor uses center crop")
	verify_tip(badge,"重甲","札甲",["100%","50%","80%","80%","110%","110%"])
	equip(game,"t01_0059")
	verify_tip(badge,"灵甲","雷纹法袍",["50%","100%","110%","100%","100%","80%"])
	await create_timer(0.36).timeout
	check(not badge.is_pulsing() and badge.scale.is_equal_approx(Vector2.ONE), "pulse settles")
	check(game.move_item(0,"test.armor.old_iron_helmet",Vector2i(2,0)) and not badge.is_pulsing(), "move keeps class")
	game.start_battle()
	check(badge.is_pulsing() and hero.armor > 0 and hero.barrier > 0, "opening pulse with both defenses")
	game.pause_battle()
	await create_timer(0.36).timeout
	await inspect(badge,"battle")
	hero.armor = 0
	game.simulation.cultivation.spend_barrier(hero,hero.barrier)
	game.inventory_changed.emit()
	check(not badge.is_pulsing() and badge.armor_type == "灵甲", "depletion retains class")
	game.set_adjustment(true)
	check(game.unequip(0,"test.armor.t01_0059") and badge.armor_type == "无甲" and badge.is_pulsing(), "live removal")
	check(game.equip("test.armor.t01_0055",0,Vector2i.ZERO), "re-equip the same light body")
	game.set_adjustment(false)
	game.simulation._finish("retreat",0)
	ui._set_replay(true)
	await create_timer(0.36).timeout
	await settle()
	check(badge.armor_type == "轻甲" and badge.is_visible_in_tree() and original.distance_to(badge.get_global_rect().get_center()) < 1, "replay retains last class and position")
	check(badge.modulate == card.DEFEATED_TINT, "replay defeat tint")
	ui._set_replay(false)
	await settle()
	check(center.distance_to(card.portrait.get_global_rect().get_center()) < 1, "portrait stays aligned")
	check(badge.modulate == Color.WHITE, "leaving replay restores badge")
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(2560,1440)
		await settle()
		verify_enemy_badge(card,enemy)
		check(absf(card.portrait.get_global_rect().get_center().y-card.stat_icons.stamina.get_global_rect().get_center().y) < 3, "2K portrait remains aligned")
		# The nameplate control includes transparent padding around the painted rim.
		var art := card.nameplate.get_global_transform_with_canvas() * card._nameplate_art_rect()
		var badge_rect := badge.get_global_rect()
		var point := badge_rect.get_center()
		check(badge_rect.end.y < art.position.y, "2K badge clears plaque " + str([badge_rect,art]))
		var radius := badge_rect.size.x * Indicator.PEAK_SCALE * 0.5
		check(point.distance_to(point.clamp(art.position,art.end)) > radius, "2K pulse clears plaque " + str([badge_rect,art]))
		check(point.x + radius < card.stat_icons.spirit.get_global_rect().position.x, "2K pulse clears spirit icon")
	scene.queue_free()
	await settle()
	await check_sidebar(state)
	print("ARMOR TYPE UI: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check_sidebar(state: MapLoadoutState) -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json"))
	var catalog := MapInventoryCatalog.new()
	catalog.configure(config)
	catalog.replace_entries(state.storage_records())
	for i in 6: state.save_formation("第%d阵" % (i+1), config.formation_icons[0].icon)
	var bag := MapInventoryScreen.new()
	bag.configure(catalog,config,state.board,state)
	root.add_child(bag)
	bag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bag.show()
	await settle()
	var row := bag.armor_indicator
	verify_tip(row,"轻甲","皮护甲",["50%","50%","100%","110%","80%","100%"])
	check(absf(row._value.get_global_rect().get_center().x - bag.board_bonus_values.hp.get_global_rect().get_center().x) < 1, "armor and bonus column alignment")
	check(absf(row.get_node("ArmorTypeCaption").get_global_rect().get_center().y - row.icon.get_global_rect().get_center().y) < 1, "armor caption alignment")
	check(row.get_global_rect().end.y <= bag.board_bonus_values.hp.get_global_rect().position.y and bag.buff_bonus_values.size() == 2, "separate first row and both capacities")
	var quick := bag.sidebar_formations
	check(quick.rows.get_child_count() == 6 and quick.rows.get_child(4).get_global_rect().end.y <= quick.scroll.get_global_rect().end.y + 1 and quick.scroll.get_v_scroll_bar().visible, "five visible formation slots plus scroll")
	await inspect(row,"bag")
	state.inventory.locked = false
	check(state.take_back(state.drag_data("board","test.armor.t01_0055")), "remove body in map loadout")
	check(row.armor_type == "无甲" and row.is_pulsing(), "sidebar follows live equipment")
	bag.queue_free()
	await settle()
