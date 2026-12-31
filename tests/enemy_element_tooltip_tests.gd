extends SceneTree

const Indicator := preload("res://scripts/ui/enemy_element_indicator.gd")
const Battle := preload("res://scenes/main/main.tscn")
var failures := 0
var checks := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func settle() -> void:
	for frame in 6: await process_frame

func captions(badge: Indicator) -> Array:
	var tip := badge._make_custom_tooltip(badge.tooltip_text) as Control
	var result := tip.find_children("*", "Label", true, false).map(func(label): return label.text)
	tip.free()
	return result

func find_tip(node: Node) -> Control:
	if node is Indicator.Tooltip: return node
	for child in node.get_children(true):
		var found := find_tip(child)
		if found != null: return found
	return null

func hover(badge: Indicator, view: String) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = badge.get_global_rect().get_center()
	root.push_input(motion, true)
	await process_frame
	check(root.gui_get_hovered_control() == badge, view + " hover")
	await create_timer(0.85).timeout
	var tip := find_tip(root)
	check(tip != null, view + " opens native element tooltip")
	if tip != null:
		var popup := tip.get_window()
		var rect := Rect2(popup.position, popup.size)
		check(root.get_visible_rect().encloses(rect) and not rect.intersects(badge.get_global_rect()), view + " popup clears badge")
		if badge._nameplate != null:
			check(rect.position.y > badge._nameplate.get_global_rect().end.y, view + " popup clears plaque")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var region := Rect2i(1175,100,720,610) if view == "battle" else Rect2i(Vector2i.ZERO, root.size)
		root.get_texture().get_image().get_region(region).save_png("res://tmp/enemy-element-" + view + ".png")
	motion.position = Vector2(3, 3)
	root.push_input(motion, true)
	await settle()
	check(find_tip(root) == null, view + " mouse exit closes tip")

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0, true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var scene := Battle.instantiate()
	var game: GameManager = scene.get_node("GameManager")
	var ui = scene.get_node("MainUI")
	game.use_saved_loadout = false
	game.enemy_id = "base.enemy.tanyingmuqiu"
	root.add_child(scene)
	game.set_process(false)
	var hero: PartyMemberState = game.party[0]
	var enemy: PartyMemberState = game.enemies[0]
	hero.set_cultivation_rank("base.cultivation.qi_refining")
	hero.definition.cultivation_rank = hero.cultivation_rank_id
	hero.definition.cultivation_layer = 1
	game.restart()
	await settle()
	var card: PartyMemberCard = ui.enemy_panel.cards[0]
	var badge := card.element_badge
	check(ui.ally_panel.cards[0].element_badge == null, "no enemy badge on player")
	check(not card.portrait_frame.get_node("EnemyAttribute").visible, "no duplicate top marker")
	var left := card.armor_badge.get_global_rect()
	var right := badge.get_global_rect()
	check(left.size.is_equal_approx(right.size) and left.get_center().y == right.get_center().y, "same size and height")
	check(absf((left.get_center().x + right.get_center().x) / 2 - card.portrait.get_global_rect().get_center().x) < 1, "mirror badges")
	check(captions(badge).slice(6,16) == ["金","火","克制木系","110%","120%","水","风","被木系克制","90%","80%"], "wood, from attacker perspective")
	await hover(badge, "battle")
	game.start_battle()
	game.simulation._finish("victory", 0)
	ui._set_replay(true)
	await settle()
	check(badge.modulate == card.DEFEATED_TINT and badge.get_global_rect().is_equal_approx(right), "replay tint and position")
	await hover(badge, "replay")
	ui._set_replay(false)
	ui.hide()
	var dialog := MapEncounterDialog.new()
	root.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/biluolingyuan_encounter_n36.json"))
	dialog.present(event, enemy, {}, 1)
	await settle()
	check(captions(dialog.element_badge) == captions(badge), "same preview and combat")
	await hover(dialog.element_badge, "encounter")
	dialog.present(event, enemy, {}, 0)
	check(captions(dialog.element_badge).count("100%") == 4, "mortal disables all modifiers")
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280,720)
		await settle()
		await hover(dialog.element_badge, "small window mortal")
	for key: String in T01CombatRules.COUNTERS:
		enemy.definition.element = "base.element." + key
		dialog.present(event, enemy, {}, 2)
		var words := captions(dialog.element_badge)
		var kind: String = game.registry.get_element(enemy.definition.element).name
		check(words[0] == kind + "系", "refresh " + key)
		for attack: String in T01CombatRules.COUNTERS:
			var letter: String = game.registry.get_element("base.element." + attack).name
			var direction := 1 if key in T01CombatRules.COUNTERS[attack] else -1 if attack in T01CombatRules.COUNTERS[key] else 0
			var shown := 1 if letter in words.slice(6,8) else -1 if letter in words.slice(11,13) else 0
			check(shown == direction, attack + " vs " + key)
	enemy.definition.element = "base.element.none"
	for race in ["", "ghost", "demon"]:
		enemy.definition.race = race
		dialog.present(event, enemy, {}, 1)
		check(not dialog.element_badge.is_visible_in_tree(), "no elemental hover for neutral " + race)
	dialog.queue_free()
	scene.queue_free()
	await settle()
	print("ELEMENT TOOLTIP: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
