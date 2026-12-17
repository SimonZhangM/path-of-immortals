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
	for trial: String in ["normal", "reinforced", "裂地", "cleanse", "miss", "unarmed"]:
		await check_binding(trial, true)
	print("Weapon bind VFX: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func check_binding(trial: String, earthquake := false) -> void:
	var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	var ui = scene.get_node("MainUI")
	game.preview_spell_id = "base.spell.wood_08"
	game.preview_branch = "天罗固缚" if trial == "reinforced" else ""
	if earthquake:
		game.preview_spell_id = "base.spell.earth_03"
		game.preview_branch = {"reinforced":"沉岳", "裂地":"裂地"}.get(trial, "")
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
	var sounds: Array[String] = []
	ui.game_audio.sound_played.connect(func(kind): sounds.append(kind))
	var hp := target.hp
	game._process(8.299999 if earthquake else 10.499999)
	board._process(0)
	check(target.hp == hp and board._weapon_binds.is_empty(), trial + " waits for contact")
	check(sounds.count("magic") == 0 and game.simulation.t01.forced_rolls.size() == 1, trial + " no sound or roll before contact")
	game._process(.000001)
	board._process(0)
	ally._process(0)
	var hit := trial != "miss"
	var damage := 39 if trial == "裂地" else 30
	check(target.hp == hp - (damage if hit else 0), trial + " contact damage")
	check(sounds.count("magic") == int(hit), trial + " one successful cue")
	if earthquake:
		var root_info := game.simulation.timeline.weapon_root(target, 8_300_000)
		var expiry := 10_300_000 if trial == "reinforced" else 9_300_000
		check(root_info.get("until", 0) == (expiry if hit else 0), trial + " actual control window")
		check(game.simulation.t01.layers(target, "重伤") == (3 if trial == "reinforced" else 0), trial + " injury on 沉岳")
	check(ally._weapon_binds.is_empty(), trial + " caster board clear")
	check(board._weapon_binds.size() == (2 if hit and trial != "unarmed" else 0), trial + " only target weapons")
	for id: String in board._weapon_binds:
		var entry := bag.get_instance(id)
		var rect := board.board_layout.footprint_rect(entry.cell, bag.instance_size(id), board.size)
		var sprite: Sprite2D = board._weapon_binds[id]
		var sheet := "earth-dimaizhen-weapon-bind.png" if earthquake else "wood-qingluotianluo-weapon-bind-crossed.png"
		check(sprite.position == rect.get_center() and sprite.frame == 0 and sprite.texture.resource_path.ends_with(sheet), trial + " centered clasp")
	if earthquake and trial in ["normal", "reinforced", "裂地"]:
		var duration := 2_000_000 if trial == "reinforced" else 1_000_000
		var previous := 0
		for at: int in [200_000, duration / 2, duration - 166_667, duration - 166_666, duration - 1]:
			game._process((at - previous) / 1_000_000.0)
			previous = at
			board._process(0)
			check(board._weapon_binds.size() == 2, trial + " both swords remain bound")
			for sprite: Sprite2D in board._weapon_binds.values():
				if at < duration - 166_666:
					check(sprite.frame >= 6 and sprite.frame < 25, trial + " held until break")
				else:
					check(sprite.frame == (29 if at == duration - 1 else 25), trial + " break synchronized to release")
		game._process(.000001)
		check(not game.simulation.timeline.blocked("test.sword.0", 8_300_000 + duration), trial + " weapon available at expiry")
	elif trial == "reinforced":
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
	check(sounds.count("magic") == int(hit), trial + " no extra sound")
	scene.queue_free()
	await process_frame
