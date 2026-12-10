extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr(label)

func run() -> void:
	for trial: String in ["reinforced", "cleanse", "miss", "unarmed"]:
		await check_binding(trial)
	print("Weapon bind VFX: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func check_binding(trial: String) -> void:
	var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	var ui = scene.get_node("MainUI")
	game.preview_spell_id = "base.spell.wood_08"
	game.preview_branch = "天罗固缚" if trial == "reinforced" else ""
	game.enemy_id = "base.enemy.shilianmukui"
	root.add_child(scene)
	game.set_process(false)
	ui.set_process(false)
	for i in 3: await process_frame
	var bag := game.enemies[0].inventory
	if trial != "unarmed":
		bag.locked = false
		for col: int in [0, 3]:
			var cell := Vector2i(col, 1)
			bag.take(bag.item_at(cell))
			check(bag.add_item("test.sword.%d" % col, "base.map_item.qingshi_short_sword", cell), trial + " equip sword")
	game.restart()
	game.start_battle()
	game.set_speed(1)
	var target := game.enemies[0]
	var board: InventoryView = ui.enemy_panel.bags[0]
	var ally: InventoryView = ui.ally_panel.bags[0]
	game.simulation.timeline.set_mode("preview.weapon", false)
	game.simulation.timeline.set_all(target, false)
	game.simulation.t01.forced_rolls.assign([1.0 if trial == "miss" else 0.0])
	var hp := target.hp
	game._process(10.499999)
	board._process(0)
	check(target.hp == hp and board._weapon_binds.is_empty(), trial + " waits for contact")
	game._process(.000001)
	board._process(0)
	ally._process(0)
	var hit := trial != "miss"
	check(target.hp == hp - (30 if hit else 0), trial + " contact damage")
	check(ally._weapon_binds.is_empty(), trial + " caster board clear")
	check(board._weapon_binds.size() == (2 if hit and trial != "unarmed" else 0), trial + " only target weapons")
	for id: String in board._weapon_binds:
		var entry := bag.get_instance(id)
		var rect := board.board_layout.footprint_rect(entry.cell, bag.instance_size(id), board.size)
		var sprite: Sprite2D = board._weapon_binds[id]
		check(sprite.position == rect.get_center() and sprite.frame == 0 and sprite.texture.resource_path.ends_with("weapon-bind-crossed.png"), trial + " centered crossed clasp")
	if trial == "reinforced":
		game._process(1.499999)
		board._process(0)
		check(board._weapon_binds.size() == 2, "reinforced hold lasts beyond the portrait effect")
		for sprite: Sprite2D in board._weapon_binds.values():
			check(sprite.frame == 7, "reinforced hold uses last cel")
		game._process(.000001)
	elif trial == "cleanse":
		game._process(.2)
		game.simulation.timeline.clear_control(target, "weapons", ["root"], game.simulation.presentation_time_usec())
	board._process(0)
	check(board._weapon_binds.is_empty(), trial + " no lingering clasps")
	scene.queue_free()
	await process_frame
