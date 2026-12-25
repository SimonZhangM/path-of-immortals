extends SceneTree
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func settle() -> void:
	for i in 8: await process_frame
# Synthetic capacity values must never reach the normal entry/transition fixture.
func check_defense_rows() -> void:
	var scene = load("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.enemy_id = "base.enemy.chisong_liaozhu"
	game.loadout_save_path = ""
	root.add_child(scene)
	game.set_process(false)
	await settle()
	check(game.startup_error.is_empty(), "actual battle UI starts")
	var ui = scene.get_node("MainUI")
	var card: PartyMemberCard = ui.ally_panel.cards[0]
	var original: Vector2 = card.stat_icons.hp.global_position
	game.party[0].armor_capacity_sources.test = 10
	game.party[0].armor = 3.5
	game.party[0].barrier = 25
	card.refresh(game.party[0])
	check(not card.barrier_status.visible and not card.armor_status.visible, "rank/capacity alone never shows defense rows")
	check(game.party[0].inventory.add_item("test.shield", "base.map_item.t01_0096", Vector2i(0,0)), "equip actual shield source")
	check(game.party[0].inventory.add_item("test.hide", "base.organ.cslz_hide", Vector2i(1,0)), "equip actual armor source")
	card.refresh(game.party[0])
	await settle()
	check(card.stat_icons.hp.global_position == original, "extra rows preserve original resource positions")
	check(card.barrier_status.visible and card.armor_status.visible, "capacity shows both defense rows")
	var capacity := T01CombatRules.barrier_capacity(game.party[0])
	check(capacity == 60 and card.barrier_status.current_label.text == "25" and card.barrier_status.maximum_label.text == "60", "shield reads actual value and capacity")
	check(card.armor_status.current_label.text == "3.5" and card.armor_status.maximum_label.text == "10", "armor retains fractional actual value")
	check(is_equal_approx(card.armor_status.bar.ratio,.35) and is_equal_approx(card.barrier_status.bar.ratio,25.0/capacity), "defense fills reflect authoritative values")
	game.party[0].inventory.take("test.shield")
	card.refresh(game.party[0])
	check(not card.barrier_status.visible, "removing shield source refreshes visibility despite remaining value and capacity")
	game.party[0].inventory.add_item("test.shield", "base.map_item.t01_0096", Vector2i(0,0))
	card.refresh(game.party[0])
	game.party[0].armor = 0
	card.refresh(game.party[0])
	check(card.armor_status.visible, "zero current armor remains visible with capacity")
	game.party[0].armor_capacity_sources.erase("test")
	card.refresh(game.party[0])
	await settle()
	check(not card.armor_status.visible and card.stat_icons.hp.global_position == original, "no armor capacity hides only armor row")
	var log_button: BattleActionButton = ui.find_child("BattleLogButton",true,false)
	log_button.pressed.emit()
	check(not ui._log_panel.visible and log_button.disabled, "log unavailable before combat")
	ui._log_panel.hide()
	game.start_battle()
	game.pause_battle()
	game.party[0].armor_capacity_sources.test = 10
	game.party[0].armor = 3.5
	game.party[0].barrier = 25
	game.enemies[0].armor = 2
	game.enemies[0].barrier = 4
	ui._refresh()
	await settle()
	check(not ui.ally_panel.combat_status.text.contains("灵盾"), "no duplicate plain shield text")
	check(not ui.enemy_panel.cards[0].barrier_status.visible and ui.enemy_panel.cards[0].armor_status.visible, "boar shows hide armor but not innate shield capacity")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tmp/battle-status-polish.png")
	scene.queue_free()
	await settle()

func run() -> void:
	create_timer(40).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(2560,1440)
	await check_defense_rows()
	var scene = load("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.enemy_id = "base.enemy.chisong_liaozhu"
	game.loadout_save_path = ""
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	current_scene = scene
	await settle()
	var ui = scene.get_node("MainUI")
	check(game.startup_error.is_empty(),"battle initializes")
	check(game.simulation.state.phase == GameState.Phase.PREPARATION,"entry waits for explicit start")
	check(ui._battle_button.caption == "战斗开始","initial caption")
	for panel in [ui.ally_panel,ui.enemy_panel]:
		for node in panel.find_children("*","InventoryView",true,false):
			check(node._board_art != null and node._board_art.size.x > 0,"board ready while scene processing disabled")
			check(node._artworks.size() == node.inventory.get_instances().size(),"items ready before fade-in")
	var member = game.party[0]
	var card = ui.ally_panel.cards[0]
	for key in ["hp","stamina","spirit"]:
		var label = card.stat_values[key]
		var before: float = label.separator_center()
		member.set(key,12.3)
		card.refresh(member)
		check(is_equal_approx(member.get(key),12.3) and label.text.begins_with("13 /" if key=="hp" else "12.3 /"),"display precision preserves raw value "+key)
		check(label.separator_center() == before,"slash stable "+key)
	var tip := ItemTooltip.new()
	tip.configure(game.registry.get_item("base.material.cslz_heart"))
	root.add_child(tip)
	tip.position = Vector2(940,690)
	var tags = tip.find_child("CategoryTags",true,false)
	check(tags.get_children().all(func(label): return not label.text.begins_with("占格")),"material tooltip omits footprint")
	var organ_tip := ItemTooltip.new()
	organ_tip.configure(game.registry.get_item("base.organ.cslz_heart"))
	root.add_child(organ_tip)
	check(organ_tip.find_child("CategoryTags",true,false).get_children().any(func(label): return label.text.begins_with("占格")),"board organ retains footprint")
	organ_tip.queue_free()
	var material_card := MapInventoryItemCard.new()
	var material_record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/enemy_materials.json"))[-1]
	material_record.quality = "下品"
	material_card.configure(material_record,"兽材")
	root.add_child(material_card)
	material_card.position = Vector2(2110,1040)
	material_card.size = Vector2(210,280)
	await settle()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/battle-entry-values.png")
	ui._battle_button.pressed.emit()
	ui._refresh()
	check(game.simulation.state.phase == GameState.Phase.BATTLE and not game.simulation.clock.paused,"explicit start runs battle")
	check(ui._battle_button.caption == "战斗暂停","running caption unchanged")
	ui._battle_button.pressed.emit()
	ui._refresh()
	check(game.simulation.clock.paused and ui._battle_button.caption == "战斗继续","later pause caption unchanged")
	check(game.simulation.state.time_usec == 0,"no automatic simulation during entry")
	scene.queue_free()
	tip.queue_free()
	material_card.queue_free()
	await settle()
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = ""
	map.arrival_point_id = "base.map.quyu.qingshihewan.point.n30"
	root.add_child(map)
	current_scene = map
	await settle()
	check(map._try_start_event(map.arrival_point_id,"click",true),"actual map encounter opens")
	map._confirm_encounter()
	var presentation := root.get_node("MapPresentation")
	while current_scene == map or presentation.transitioning: await process_frame
	var entered := current_scene
	var entered_game: GameManager = entered.get_node("GameManager")
	check(entered_game.simulation.state.phase == GameState.Phase.PREPARATION and entered_game.simulation.state.time_usec == 0,"map transition completes without autostart")
	check(entered.get_node("MainUI")._battle_button.caption == "战斗开始","actual encounter starts with start caption")
	entered.queue_free()
	await settle()
	print("ENTRY VALUES: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)
