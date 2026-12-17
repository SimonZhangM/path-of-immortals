extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func settle() -> void:
	for frame in 8: await process_frame

func run() -> void:
	create_timer(30).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(2560,1440)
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
	check(card.barrier_status.current_label.text == "25" and card.barrier_status.maximum_label.text == "50", "shield reads actual value and capacity")
	check(card.armor_status.current_label.text == "3.5" and card.armor_status.maximum_label.text == "10", "armor retains fractional actual value")
	check(is_equal_approx(card.armor_status.bar.ratio,.35) and is_equal_approx(card.barrier_status.bar.ratio,.5), "defense fills reflect authoritative values")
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
	check(ui._log_panel.visible, "replacement button retains log callback")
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
		root.get_texture().get_image().save_png("res://artifacts/battle-status-polish.png")
	scene.queue_free()
	await settle()
	print("BATTLE STATUS POLISH: %d checks; %d failures"%[checks,failures])
	quit(1 if failures else 0)
