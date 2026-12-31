extends SceneTree

var failures := 0
var checks := 0
var sounds: Array[String] = []
var events: Array[Dictionary] = []

func _init() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func run() -> void:
	if OS.get_environment("QINGFENGDICHEN_ONLY") == "1":
		await check_qingfengdichen()
		print("QINGFENGDICHEN ARRIVAL: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	if OS.get_environment("QINGMINGGUANRI_ONLY") == "1":
		await check_qingmingguanri()
		print("QINGMINGGUANRI ARRIVAL: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	if OS.get_environment("LIEKONGGANGFENG_ONLY") == "1":
		await check_liekonggangfeng()
		print("LIEKONGGANGFENG ARRIVAL: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	if OS.get_environment("CHUANYUNQIANG_ONLY") == "1":
		await check_chuanyunqiang()
		print("CHUANYUNQIANG ARRIVAL: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	if OS.get_environment("FENGYUSHI_ONLY") == "1":
		await check_fengyushi()
		print("FENGYUSHI ARRIVAL: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	if OS.get_environment("SHANHEBENG_ONLY") == "1":
		await check_shanhebeng()
		print("SHANHEBENG ARRIVAL: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	if OS.get_environment("XUANGENGGUIYIJIAN_ONLY") == "1":
		await check_xuangengguiyijian()
		print("XUANGENGGUIYIJIAN ARRIVAL: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	if OS.get_environment("GENGFENGJIAN_ONLY") == "1":
		await check_gengfengjian()
		print("GENGFENGJIAN ARRIVAL: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	var spear_only := OS.get_environment("XUANTINGQIANG_ONLY") == "1"
	if not spear_only:
		for branch: String in ["", "疾电", "刻雷"]:
			await check_spell("base.spell.thunder_01", branch, 3.0 if branch == "疾电" else 4.0, 300_000, ["miss", "hit"])
		if OS.get_environment("LEIGUANGZHI_ONLY") == "1":
			print("LEIGUANGZHI ARRIVAL: %d checks, %d failures" % [checks, failures])
			quit(1 if failures else 0)
			return
	await check_spell("base.spell.thunder_02", "", 6, 400_000, ["hit", "armored"])
	await check_spell("base.spell.thunder_02", "贯霆", 6, 400_000, ["hit"])
	await check_spell("base.spell.thunder_02", "引印", 6, 400_000, ["hit", "armored", "miss", "cross_threshold"])
	if spear_only:
		print("XUANTINGQIANG ARRIVAL: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	check_atlas_contract()
	await check_gengfengjian()
	await check_xuangengguiyijian()
	await check_yangangchui()
	await check_zhuiyueyin()
	await check_shanhebeng()
	await check_spell("base.spell.fire_01", "蓄焰", 4, 400_000)
	await check_spell("base.spell.fire_02", "熔锋", 6, 333_333)
	for branch: String in ["", "凝锋", "覆霜"]:
		await check_spell("base.spell.water_01", branch, 4, 400_000)
	await check_spell("base.spell.water_02", "", 6, 333_333)
	await check_spell("base.spell.water_03", "", 8, 500_000)
	await check_spell("base.spell.water_03", "叠浪", 6, 500_000)
	await check_spell("base.spell.water_03", "凝潮", 8, 500_000)
	for branch: String in ["", "断江", "覆海"]:
		await check_spell("base.spell.water_04", branch, 10, 600_000)
	for branch: String in ["", "深蚀", "回流"]:
		await check_spell("base.spell.water_05", branch, 4, 333_333)
	await check_spell("base.spell.water_08", "", 10, 666_667)
	for branch: String in ["", "锐刺", "毒芽"]:
		await check_spell("base.spell.wood_01", branch, 4, 400_000)
	for branch: String in ["", "连刃", "缚刃"]:
		await check_spell("base.spell.wood_02", branch, 4.5 if branch == "连刃" else 6.0, 400_000)
	await check_spell("base.spell.wood_03", "", 8, 500_000)
	await check_fengyushi()
	await check_chuanyunqiang()
	await check_liekonggangfeng()
	await check_qingmingguanri()
	await check_qingfengdichen()
	for branch: String in ["", "森罗尽发", "枯荣夺生"]:
		await check_spell("base.spell.wood_04", branch, 10, 900_000)
	await check_spell("base.spell.fire_03", "焚印", 8, 400_000)
	await check_spell("base.spell.fire_04", "", 10, 533_333)
	await check_spell("base.spell.fire_04", "天火余烬", 10, 533_333)
	for branch: String in ["", "炎尽", "余火"]:
		await check_spell("base.spell.fire_08", branch, 10, 416_667)
	for branch: String in ["", "聚炎", "疾引"]:
		await check_self_cast(branch)
	for branch: String in ["", "深熔", "炽裂"]:
		await check_immediate_impact(branch)
	await check_contact_track("base.spell.fire_07", 8, 0, 30, "灼烧", 6)
	await check_contact_track("base.spell.water_06", 6, 0, 18, "枯脉", 4)
	await check_contact_track("base.spell.water_07", 8, 200_000, 16, "寒霜", 6)
	await check_contact_track("base.spell.wood_05", 5, 266_667, 8, "缠绕", 3)
	await check_contact_track("base.spell.wood_06", 6, 300_000, 18, "毒蚀", 4)
	await check_lotus_casts()
	await check_enchant_audio()
	print("SPELL ARRIVAL: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check_atlas_contract() -> void:
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "spell registry for atlas validation")
	if not registry.errors.is_empty(): return
	var validator := CultivationLibrary.new()
	validator.spells = registry.library.spells
	for row: Dictionary in registry.library.spell_timelines.values() + registry.library.derived_timelines.values():
		check(validator._valid_timeline(row, true), "imported atlas grid: " + row.id)
	var fire: Dictionary = registry.library.spell_timelines["base.spell.fire_01"]
	for fault in ["menu", "extra", "mirror", "grid", "ambiguous", "anchor"]:
		var row := fire.duplicate(true)
		match fault:
			"menu": row.sequences.impact.sheet = "assets/UI-startbg-haianyuantiao.webp"
			"extra": row.sequences.bogus = {}
			"mirror":
				row.origin = "casterPortrait"
				row.mirrorForEnemy = true
				row.sequences.erase("projectile")
			"grid": row.sequences.impact.cellSize = 999
			"ambiguous": row.sequences.impact.frameWidth = 999
			"anchor": row.sequences.impact.anchor[0] = NAN
		check(not validator._valid_timeline(row, fault == "grid"), "reject broken timeline: " + fault)

func check_enchant_audio() -> void:
	var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	var ui = scene.get_node("MainUI")
	game.preview_spell_id = "base.spell.metal_05"
	root.add_child(scene)
	game.set_process(false)
	ui.set_process(false)
	game.restart()
	game.start_battle()
	game.set_speed(2)
	game.simulation.timeline.set_mode("preview.weapon", false)
	game.simulation.timeline.set_all(game.enemies[0], false)
	sounds.clear()
	ui.game_audio.sound_played.connect(func(kind): sounds.append(kind))
	game._process(2.999999)
	check(sounds.is_empty(), "enchant waits for activation at double speed")
	game._process(.000001)
	check(sounds == ["base.spell.metal_05"] and ui._spell_sequences.size() == 1, "ring starts exactly with enchant animation")
	game._process(.3)
	check(sounds.size() == 1, "no second ring at the star")
	scene.queue_free()
	await process_frame

func check_lotus_casts() -> void:
	for variant: String in ["", "急生", "长养", "full_hp"]:
		var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
		var game: GameManager = scene.get_node("GameManager")
		var ui = scene.get_node("MainUI")
		game.preview_spell_id = "base.spell.wood_07"
		game.preview_branch = "" if variant == "full_hp" else variant
		root.add_child(scene)
		game.set_process(false)
		ui.set_process(false)
		for i in 3: await process_frame
		game.restart()
		game.start_battle()
		game.set_speed(1)
		game.simulation.timeline.set_mode("preview.weapon", false)
		game.simulation.timeline.set_all(game.enemies[0], false)
		for i in 3: await process_frame
		var caster := game.party[0]
		if variant == "full_hp": caster.hp = caster.maximum("hp")
		var hp := caster.hp
		var healing := float({"急生": 22.5, "长养": 11.25, "full_hp": 0.0}.get(variant, 15.0))
		var layers := 6 if variant == "长养" else 4
		sounds.clear()
		ui.game_audio.sound_played.connect(func(kind): sounds.append(kind))
		game._process(7.999999)
		ui._process(0)
		check(caster.hp == hp and ui._spell_sequences.is_empty() and sounds.is_empty(), "lotus waits for cast")
		game._process(.000001)
		ui._process(0)
		check(is_equal_approx(caster.hp, hp+T01CombatRules.resource_q(caster, healing)) and game.simulation.t01.layers(caster,"生机") == layers, "lotus restores HP and applies regeneration on first cel: "+variant)
		check(ui._spell_sequences.size()==1 and sounds==["base.spell.wood_07"], "one lotus and one spell sound even at full health")
		if ui._spell_sequences.size()==1:
			var flower: Sprite2D = ui._spell_sequences[0]
			var portrait: TextureRect = ui.ally_panel.cards[0].portrait
			var center := portrait.get_global_transform_with_canvas()*(portrait.size*.5)
			check(flower.texture.resource_path == "res://assets/battle-vfx-wood-huichunshu-cast.png" and flower.frame==0 and
				(flower.get_global_transform_with_canvas()*(flower.offset+Vector2(160,160))).distance_to(center)<.1, "registered atlas and caster portrait heart")
			var dew := flower.get_node_or_null("LotusDew") as Node2D
			check(dew != null and not dew.visible, "lotus starts with just the flower: "+variant)
			game._process(0.2)
			ui._process(0)
			check(dew != null and dew.visible and dew.show_behind_parent, "dew behind the opening leaf")
			game._process(0.3)
			ui._process(0)
			check(dew != null and dew.visible and not dew.show_behind_parent, "dew crosses the front of the lotus")
			var until_tick := int(caster.combat_statuses["生机"].next)-game.simulation.state.time_usec
			game._process(until_tick/1_000_000.0)
			ui._process(0)
			check(ui._spell_sequences==[flower] and flower.frame==30 and game.simulation.t01.layers(caster,"生机")==layers-1, "status tick continues the same lotus")
			check(sounds.count("base.spell.wood_07")==1 and sounds.count("restore")==int(variant!="full_hp"), "regeneration keeps its own sound on actual recovery")
			game._process(.1)
			ui._process(0)
			check(dew != null and not dew.visible and ui._spell_sequences == [flower], "pollen clears before the last petals")
			game._process(.1)
			ui._process(0)
			check(ui._spell_sequences.is_empty(), "lotus clears at 1.20 seconds")
		scene.queue_free()
		await process_frame

func check_contact_track(spell: String, cooldown: int, travel_usec: int, damage: int, status: String, layers: int) -> void:
	var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	var ui = scene.get_node("MainUI")
	game.preview_spell_id = spell
	game.enemy_id = "base.enemy.shilianmukui"
	root.add_child(scene)
	game.set_process(false)
	ui.set_process(false)
	for i in 3: await process_frame
	game.presentation_events.connect(func(batch): events.append_array(batch))
	ui.game_audio.sound_played.connect(func(kind): sounds.append(kind))
	var cue := spell if spell == "base.spell.wood_05" else "magic"
	var contact := cooldown * 1_000_000 + travel_usec
	var trials := ["hit", "miss"]
	if spell == "base.spell.water_07": trials.append_array(["extend", "cleanse"])
	for trial: String in trials:
		game.restart()
		game.start_battle()
		game.set_speed(1)
		var target := game.enemies[0]
		game.simulation.timeline.set_mode("preview.weapon", false)
		game.simulation.timeline.set_all(target, false)
		for i in 3: await process_frame
		events.clear()
		sounds.clear()
		var hp := target.hp
		var spirit := game.party[0].spirit
		game.simulation.t01.forced_rolls.assign([1.0 if trial == "miss" else 0.0, 0.0])
		game._process((contact - 1) / 1_000_000.0)
		ui._process(0)
		check(target.hp == hp and game.simulation.t01.layers(target, status) == 0 and sounds.count(cue) == 0, spell + " no effect before contact")
		check((game.party[0].spirit < spirit) == (travel_usec > 0) and ui._spell_sequences.size() == int(travel_usec > 0), spell + " only windup pays and plays before contact")
		game._process(0.000001)
		ui._process(0)
		var hit := trial != "miss"
		var launches := events.filter(func(e): return e.kind == "spell_launch")
		var impacts := events.filter(func(e): return e.kind == "spell_impact")
		check(launches.size() == int(travel_usec > 0) and (launches.is_empty() or launches[0].at_usec == cooldown * 1_000_000), spell + " launch timestamp")
		check(impacts.size() == int(hit) and (impacts.is_empty() or impacts[0].at_usec == contact) and sounds.count(cue) == int(hit), spell + " single impact and sound on hit")
		if cue != "magic": check(not sounds.has("magic"), spell + " does not double the generic impact")
		check(target.hp == hp - damage * int(hit) and ui._spell_sequences.size() == int(hit), spell + " contact damage and impact sprite")
		if spell == "base.spell.water_07":
			var board: InventoryView = ui.enemy_panel.bags[0]
			board._process(0)
			var ice := board.get_node_or_null("SpellBoardFrost") as TextureRect
			check((is_instance_valid(ice) and ice.is_visible_in_tree()) == hit, "frost overlay only on landed lock")
			check(game.simulation.t01.layers(target, status) == (layers - 1) * int(hit), "one of the six frost layers is spent to freeze on hit")
			if hit:
				check(target.frozen_until == contact + 500_000, "basic lock freezes for half a second")
				check_frost_thaw(game, ui, board, target, trial, contact)
		else:
			check(game.simulation.t01.layers(target, status) == layers * int(hit), spell + " applies status only on hit")
			events.clear()
			game._process(1.0)
			ui._process(0)
			check(not events.any(func(e): return e.kind == "spell_impact") and sounds.count(cue) == int(hit), spell + " status tick does not replay the impact")
	scene.queue_free()
	await process_frame

func check_frost_thaw(game: GameManager, ui: Control, board: InventoryView, target: PartyMemberState, trial: String, contact: int) -> void:
	game._process(0.2)
	var at := contact + 200_000
	var thaw := contact + 500_000
	if trial == "extend":
		game.simulation.timeline.apply_control(target, "freeze", "all", 300_000, "test", at)
		thaw += 300_000
	elif trial == "cleanse":
		game.simulation.timeline.clear_control(target, "all", ["freeze"], at)
		thaw = at
	var ice := board.get_node_or_null("SpellBoardFrost") as TextureRect
	if not is_instance_valid(ice): return # The contact assertion reports a missing overlay.
	if thaw > at:
		game._process((thaw - at - 1) / 1_000_000.0)
		ui._process(0)
		board._process(0)
		check(ice.is_visible_in_tree(), "board frost remains until actual thaw: " + trial)
		game._process(0.000001)
	ui._process(0)
	board._process(0)
	check(not ice.is_visible_in_tree() and target.frozen_until <= thaw, "board frost clears on actual thaw: " + trial)

func check_immediate_impact(branch: String) -> void:
	var spell := "base.spell.fire_06"
	var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	var ui = scene.get_node("MainUI")
	game.preview_spell_id = spell
	game.preview_branch = branch
	game.enemy_id = "base.enemy.shilianmukui"
	ui.battle_background_path = "res://assets/battle-qinglanzong-shilianmukui-v2.png"
	root.add_child(scene)
	game.set_process(false)
	ui.set_process(false)
	for i in 3: await process_frame
	ui.game_audio.sound_played.connect(func(kind): sounds.append(kind))
	game.presentation_events.connect(func(batch): events.append_array(batch))
	for trial in (["hit", "miss", "lethal"] if branch.is_empty() else ["armored"]):
		game.restart()
		game.start_battle()
		game.set_speed(1)
		game.simulation.timeline.set_mode("preview.weapon", false)
		game.simulation.timeline.set_all(game.enemies[0], false)
		for i in 3: await process_frame
		var target := game.enemies[0]
		if trial == "lethal": target.hp = 1
		game._process(5.999999)
		ui._process(0)
		if trial == "armored":
			target.armor_capacity_sources.test = 1000
			target.armor = 1000
			game.simulation.t01.apply_status(target, "破甲", 4, game.party[0], 5_999_999)
		var layers := game.simulation.t01.layers(target, "破甲")
		var hp := target.hp
		game.simulation.t01.forced_rolls.assign([1.0 if trial == "miss" else 0.0])
		events.clear()
		sounds.clear()
		check(ui._spell_sequences.is_empty(), "no armor melting before contact")
		game._process(0.000001)
		ui._process(0)
		var hit: bool = trial != "miss"
		var impacts := events.filter(func(e): return e.kind == "spell_impact")
		check(events.all(func(e): return e.kind != "spell_launch"), "instant attack has no projectile")
		check(impacts.size() == int(hit) and sounds.count("magic") == int(hit) and ui._spell_sequences.size() == int(hit), "one impact and one sound on successful contact only")
		if hit and not impacts.is_empty():
			check(impacts[0].target_id == target.id and impacts[0].at_usec == 6_000_000, "instant impact uses actual recipient and cast time")
		if trial != "lethal":
			check(game.simulation.t01.layers(target, "破甲") == layers + ((6 if branch == "深熔" else 4) if hit else 0), "armor break follows the hit and branch")
		if trial == "armored":
			var bursts := events.filter(func(e): return e.kind == "armor_only" and e.label == "熔爆")
			check(bursts.size() == 1 and bursts[0].value == (3 if branch == "炽裂" else 2), "burst uses existing stacks once on armor")
			var primary := events.filter(func(e): return e.kind == "damage" and e.get("item_id") == spell)
			check(primary.size() == 1 and is_equal_approx(hp - target.hp, primary[0].value), "only the primary hit contributes HP damage through existing armor break")
		if trial == "miss":
			check(target.hp == hp, "dodged spell leaves HP alone")
		if trial == "lethal":
			check(game.simulation.state.finished_at_usec == 6_000_000 and not ui.victory_banner.visible, "lethal cast resolves at first frame")
		if trial != "hit" or ui._spell_sequences.is_empty(): continue
		check(target.hp == hp - 18, "basic bare target takes 18 on first frame")
		var sprite: Sprite2D = ui._spell_sequences[0]
		var portrait: TextureRect = ui.enemy_panel.cards[0].portrait
		var center := portrait.get_global_transform_with_canvas() * (portrait.size * 0.5)
		var capture := OS.get_environment("CAPTURE_SPELL_VFX") == "1" and OS.get_environment("CAPTURE_SPELL_ID") == spell
		check(sprite.texture.resource_path == "res://assets/battle-vfx-fire-rongjiayan-impact.png" and sprite.scale.is_equal_approx(Vector2.ONE * 166 / 223), "approved atlas and scale")
		game.simulation.clock.paused = true
		game._process(1)
		ui._process(1)
		check(sprite.frame == 0, "pause holds initial impact frame")
		game.simulation.clock.paused = false
		for frame in 16:
			check(sprite.frame == frame and (sprite.get_global_transform_with_canvas() * (Vector2(160, 160) + sprite.offset)).distance_to(center) < 0.1, "impact frame centered on enemy portrait")
			if capture: await save_frame(spell, frame)
			game.set_speed(2)
			game._process(0.025)
			ui._process(0)
		check(ui._spell_sequences.is_empty(), "armor melting ends at 0.80 simulation seconds")
		if capture: await save_frame(spell, 16)
	scene.queue_free()
	await process_frame

func check_self_cast(branch: String) -> void:
	var spell := "base.spell.fire_05"
	var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	var ui = scene.get_node("MainUI")
	game.preview_spell_id = spell
	game.preview_branch = branch
	game.enemy_id = "base.enemy.shilianmukui"
	ui.battle_background_path = "res://assets/battle-qinglanzong-shilianmukui-v2.png"
	root.add_child(scene)
	game.set_process(false)
	ui.set_process(false)
	for i in 3: await process_frame
	game.restart()
	game.start_battle()
	game.set_speed(1)
	game.simulation.timeline.set_mode("preview.weapon", false)
	game.simulation.timeline.set_all(game.enemies[0], false)
	for i in 3: await process_frame
	var caster := game.party[0]
	var enemy_hp := game.enemies[0].hp
	var layers := game.simulation.t01.layers(caster, "附炎")
	var cooldown := 4.5 if branch == "疾引" else 6.0
	game._process(cooldown - 0.000001)
	ui._process(0)
	check(ui._spell_sequences.is_empty() and game.simulation.t01.layers(caster, "附炎") == layers, "no flames before successful cast")
	sounds.clear()
	ui.game_audio.sound_played.connect(func(kind): sounds.append(kind))
	game._process(0.000001)
	ui._process(0)
	check(game.simulation.t01.layers(caster, "附炎") == layers + (10 if branch == "聚炎" else 6), "self cast applies flame stacks immediately")
	check(ui._spell_sequences.size() == 1, "self cast plays once")
	var portrait: TextureRect = ui.ally_panel.cards[0].portrait
	var center := portrait.get_global_transform_with_canvas() * (portrait.size * 0.5)
	var capture := branch.is_empty() and OS.get_environment("CAPTURE_SPELL_VFX") == "1" and OS.get_environment("CAPTURE_SPELL_ID") == spell
	for frame_index in 16:
		if ui._spell_sequences.size() != 1: break
		var sprite: Sprite2D = ui._spell_sequences[0]
		check(sprite.frame == frame_index and sprite.texture.resource_path == "res://assets/battle-vfx-fire-yinyanjue-cast.png", "self cast samples approved atlas")
		check(sprite.scale.is_equal_approx(Vector2.ONE * 198.0 / 268.0) and (sprite.get_global_transform_with_canvas() * (Vector2(160, 160) + sprite.offset)).distance_to(center) < 0.1, "flame core stays on caster center at approved scale")
		if capture: await save_frame(spell, frame_index)
		if frame_index == 0:
			game.simulation.clock.paused = true
			game._process(1)
			ui._process(1)
			check(sprite.frame == 0, "paused cast stays on its first frame")
			game.simulation.clock.paused = false
		game.set_speed(2)
		game._process(0.025)
		ui._process(0)
	check(game.enemies[0].hp == enemy_hp and sounds.count("magic") == 0, "self buff causes no offensive hit")
	check(ui._spell_sequences.is_empty(), "self cast ends at 0.80 battle seconds")
	if capture: await save_frame(spell, 16)
	scene.queue_free()
	await process_frame

func check_xuangengguiyijian() -> void:
	for branch: String in ["", "破军", "留煞"]:
		var trials := ["hit", "miss"]
		if branch == "留煞": trials.append("armored")
		if branch.is_empty(): trials.append("lethal")
		await check_spell("base.spell.metal_04", branch, 10.0, 600_000, trials)

func check_gengfengjian() -> void:
	for branch: String in ["", "剑锋", "留痕"]:
		await check_spell("base.spell.metal_01", branch, 4.0, 333_333, ["hit", "miss"])

func check_yangangchui() -> void:
	for branch: String in ["", "重岳", "震乏"]:
		await check_spell("base.spell.earth_01", branch, 4.0, 600_000, ["hit", "miss"])

func check_zhuiyueyin() -> void:
	for branch: String in ["", "镇山", "乘乏"]:
		await check_spell("base.spell.earth_02", branch, 6.0, 600_000, ["hit", "fatigued", "miss"])

func check_fengyushi() -> void:
	await check_spell("base.spell.wind_01", "", 4, 400_000, ["hit", "miss", "lethal"])
	for branch: String in ["疾羽", "透风"]:
		await check_spell("base.spell.wind_01", branch, 3 if branch == "疾羽" else 4, 400_000, ["hit", "miss"])

func check_chuanyunqiang() -> void:
	await check_spell("base.spell.wind_02", "", 6, 400_000, ["hit", "miss", "lethal"])
	for branch: String in ["贯云", "破隙"]:
		await check_spell("base.spell.wind_02", branch, 6, 400_000, ["hit", "miss"])

func check_liekonggangfeng() -> void:
	await check_spell("base.spell.wind_03", "", 8, 500_000, ["hit", "miss", "lethal"])
	for branch: String in ["风暴", "乱流"]:
		await check_spell("base.spell.wind_03", branch, 8, 500_000, ["hit", "miss"])

func check_qingfengdichen() -> void:
	for branch: String in ["", "洗尘", "乘风"]:
		await check_spell("base.spell.wind_08", branch, 8, 400_000, ["hit", "miss"])

func check_qingmingguanri() -> void:
	await check_spell("base.spell.wind_04", "", 10, 600_000, ["hit", "miss", "lethal"])
	for branch: String in ["贯日", "逐隙"]:
		await check_spell("base.spell.wind_04", branch, 10, 600_000, ["hit", "miss"])

func check_shanhebeng() -> void:
	for branch: String in ["", "倾岳", "伤崩"]:
		await check_spell("base.spell.earth_04", branch, 10.0, 600_000, ["hit", "injured", "miss"])

func check_spell(spell: String, branch: String, cooldown: float, travel_usec: int, trials: Array = ["miss", "hit", "shielded", "armored", "lethal"]) -> void:
	var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	var ui = scene.get_node("MainUI")
	game.preview_spell_id = spell
	game.preview_branch = branch
	game.enemy_id = "base.enemy.shilianmukui"
	ui.battle_background_path = "res://assets/battle-qinglanzong-shilianmukui-v2.png"
	root.add_child(scene)
	game.set_process(false)
	ui.set_process(false)
	for i in 3: await process_frame
	check(game.startup_error.is_empty(), "battle scene loads")
	check(ui.game_audio.players["magic"].stream.resource_path == "res://assets/sfx-magic.ogg", "default spell impact file")
	if not game.registry.library.spell_timelines.has(spell):
		check(false, spell + " missing formal timeline")
		scene.queue_free()
		await process_frame
		return
	var track: Dictionary = game.registry.library.spell_timelines[spell]
	var projectile: Dictionary = track.sequences.projectile
	var impact: Dictionary = track.sequences.impact
	var contact_at := roundi(cooldown * 1_000_000) + travel_usec
	if spell == "base.spell.wood_02":
		check(track.impact_usec == 400_000 and projectile.frameCount == 12 and projectile.fps == 30 and impact.frameCount == 12 and impact.fps == 20, "青藤刃 spins for 400 ms and cuts for 600 ms")
		check(track.get("sideNumbers", false), "vine slash keeps damage text beside the blade")
	if spell == "base.spell.wood_04":
		check(track.impact_usec == 900_000 and projectile.frameCount == 27 and impact.frameCount == 18 and projectile.fps == 30 and impact.fps == 30, "万木森罗 reaches the portrait on cel 28 and ends at 1.50 s")
		check(track.get("sideNumbers", false), "forest crown keeps damage text clear of the crossing")
	var capture_id := OS.get_environment("CAPTURE_SPELL_ID") if OS.has_environment("CAPTURE_SPELL_ID") else "base.spell.fire_01"
	ui.game_audio.sound_played.connect(func(kind): sounds.append(kind))
	game.presentation_events.connect(func(batch): events.append_array(batch))
	var dedicated := spell in ["base.spell.fire_01", "base.spell.thunder_01", "base.spell.metal_01",
		"base.spell.wood_01", "base.spell.water_01", "base.spell.water_02", "base.spell.water_03",
		"base.spell.water_05", "base.spell.earth_01", "base.spell.wind_01"]
	var impact_cue := spell if dedicated else "magic"
	var thunder := spell == "base.spell.thunder_01"
	var spear := spell == "base.spell.thunder_02"
	var heavenly_sword := spell == "base.spell.metal_04"
	var mountain_seal := spell == "base.spell.earth_02"
	var collapse := spell == "base.spell.earth_04"
	if collapse:
		check(track.impact_usec == 600_000 and projectile.frameCount == 18 and impact.frameCount == 27 and track.sequences.miss.frameCount == 9, "山河崩 approved 18 + 27 cels, 9 on miss")
	if spear:
		check(track.impact_usec == 400_000 and projectile.frameCount == 12 and impact.frameCount == 18 and projectile.fps == 30 and impact.fps == 30, "玄霆枪 uses the adopted 12 + 18 cel timeline")
		check(projectile.sheet == "assets/battle-vfx-thunder-xuantingqiang-projectile.png" and impact.sheet == "assets/battle-vfx-thunder-xuantingqiang-impact.png", "玄霆枪 and its branches share the formal projectile and impact atlases")
	if thunder:
		check(track.impact_usec == 300_000 and projectile.frameCount == 9 and impact.frameCount == 15 and projectile.fps == 30 and impact.fps == 30, "雷光指 uses the adopted 9 + 15 cel timeline")
		check(projectile.sheet == "assets/battle-vfx-thunder-leiguangzhi-projectile.png" and impact.sheet == "assets/battle-vfx-thunder-leiguangzhi-impact.png", "雷光指 uses both adopted game atlases")
	for trial: String in trials:
		game.restart()
		game.start_battle()
		game.set_speed(1)
		game.simulation.timeline.set_mode("preview.weapon", false)
		game.simulation.timeline.set_all(game.enemies[0], false)
		for i in 3: await process_frame
		var target := game.enemies[0]
		if trial == "lethal": target.hp = 1
		var hp := target.hp
		var spirit := game.party[0].spirit
		if spell == "base.spell.wind_02" and branch == "破隙":
			game.simulation.t01.apply_status(target, "失衡", 3, game.party[0], 0)
		game.simulation.t01.forced_rolls.assign([1.0 if trial == "miss" else 0.0])
		events.clear()
		sounds.clear()
		# Layer-based impact effects see later applications. Resonance and flame use the launch snapshot.
		var launch_earth := game.simulation.cultivation.resonance(game.party[0], target, "earth")
		var fire_resonance := game.simulation.cultivation.resonance(game.party[0], target, "fire")
		game._process(cooldown)
		ui._process(0)
		check(game.party[0].spirit < spirit and target.hp == hp and sounds.count(impact_cue) == 0, "cast pays without hitting")
		check(ui._spell_sequences.size() == 1, "one projectile")
		if ui._spell_sequences.is_empty(): break
		var flight: Sprite2D = ui._spell_sequences[0]
		if spell == "base.spell.fire_03": check(is_zero_approx(flight.rotation), "sun seal stays upright along the arc")
		var board: InventoryView = ui.ally_panel.bags[0]
		var center := board.get_global_transform_with_canvas() * board.cell_center(Vector2i.ZERO)
		if spell == "base.spell.wind_04":
			center = board.get_global_transform_with_canvas() * board.board_layout.footprint_rect(Vector2i.ZERO, Vector2i(1, 2), board.size).get_center()
			var cue: Sprite2D = flight._target_cue
			flight.sample(499_999)
			check(not cue.visible, "青冥贯日 waits for the last three flight frames")
			for j in 3:
				flight.sample(500_000 + ceili(j * 1_000_000.0 / 30))
				check(cue.visible and cue.show_behind_parent and cue.frame == j and (flight.transform * cue.position).distance_to(flight._target) < 0.01, "青冥贯日 target cue %d" % j)
			flight.sample(0)
		var sky := spell == "base.spell.fire_04"
		var sword := spell == "base.spell.fire_08"
		var portrait: TextureRect = ui.enemy_panel.cards[0].portrait
		var contact_ratio := Vector2(0.5, 0.73333 if sky else 0.5)
		var wood_extent: float = {"base.spell.wood_01": 132.0, "base.spell.wood_02": 126.84}.get(spell, 0.0)
		var portrait_to_ui: Transform2D = ui.get_global_transform_with_canvas().affine_inverse() * portrait.get_global_transform_with_canvas()
		var portrait_scale := portrait_to_ui.x.length() * portrait.size.x / 276.0
		if wood_extent > 0:
			check(is_equal_approx(flight.scale.x, portrait_scale * wood_extent / projectile.sourceExtent), "wood projectile at approved portrait scale")
		if spell in ["base.spell.water_01", "base.spell.wood_02"]: contact_ratio = Vector2(0.5543464, 0.4592402)
		if spell in ["base.spell.fire_02", "base.spell.water_02"]:
			check(flight.scale.is_equal_approx(Vector2.ONE * 192.0 / 341.0), "spear flight uses the enlarged 192-pixel extent")
		if sword: contact_ratio.y = 0.777173913
		if spell == "base.spell.water_03": contact_ratio.y = 2.0 / 3.0
		var contact := portrait.get_global_transform_with_canvas() * (portrait.size * contact_ratio)
		if track.get("targetAnchor") == "nameplate_top_center":
			contact = ui.enemy_panel.cards[0].nameplate_top_center()
		if track.get("subject") == "enemy":
			center = contact
		if sky:
			center.x = (board.get_global_transform_with_canvas() * board.grid_rect().get_center()).x
			center.y = ui.get_viewport_rect().position.y - 75 * ui.get_global_transform_with_canvas().get_scale().y
		if sword:
			center = contact
			check(flight.scale.is_equal_approx(Vector2.ONE * 0.9375) and is_zero_approx(flight.rotation), "upright descent at approved size")
			check(flight._origin.is_equal_approx(flight._target), "sword descends within the painted cels on the recipient")
		if trial == "hit":
			var preview: Array = track.previewDisplacement
			check((flight._target - flight._origin).distance_to(Vector2(preview[0],preview[1])) < 0.1, "preview uses actual battle displacement")
		var launch_anchor := Vector2(projectile.launchAnchor[0], projectile.launchAnchor[1])
		var launch_scale: Vector2 = flight.scale
		check((flight.get_global_transform_with_canvas() * (launch_anchor + flight.offset)).distance_to(center) < 0.1, "launch at the configured spell origin")
		if spell == "base.spell.wood_01" and trial == "hit":
			flight.sample(133_333)
			check(flight.frame == 3 and (flight.get_global_transform_with_canvas() * (launch_anchor + flight.offset)).distance_to(center) < 0.1, "thorn forms in the same cell for four frames")
			flight.sample(266_667)
			check(flight.position.distance_to(flight._origin.lerp(flight._target, 0.5)) < 0.1, "thorn crosses half the path halfway through its eight flight cels")
			flight.sample(0)
		var launch_angle := flight.rotation
		if thunder:
			var casts := events.filter(func(e): return e.kind == "item_activated" and e.get("item_id") == spell)
			var due := roundi(cooldown * 1_000_000)
			var fee := 1.5 if branch == "疾电" else 2.0
			check(casts.size() == 1 and casts[0].at_usec == due and casts[0].spirit_cost == fee and casts[0].stamina_cost == 0 and is_equal_approx(spirit - game.party[0].spirit, fee), "雷光指 pays the branch fee on its first cooldown: " + branch)
		var frame_size := Vector2(projectile.get("frameWidth",projectile.get("cellSize")),projectile.get("frameHeight",projectile.get("cellSize")))
		check(flight.texture.resource_path == "res://" + str(projectile.sheet) and flight.get_rect().size == frame_size, "flight uses game atlas and exact frame dimensions")
		var base_capture_only := sky or sword or spell in ["base.spell.wood_01", "base.spell.wood_02", "base.spell.wood_04"]
		var capture := trial == "hit" and OS.get_environment("CAPTURE_SPELL_VFX") == "1" and spell == capture_id and (not base_capture_only or branch.is_empty())
		if capture:
			var elapsed := 0
			for frame_index in int(projectile.frameCount):
				var frame_at := ceili(float(frame_index * travel_usec) / projectile.frameCount)
				if frame_index > 0:
					game._process((frame_at - elapsed) / 1_000_000.0)
					ui._process(0)
				elapsed = frame_at
				check(flight.frame == frame_index, "render flight frame %d" % frame_index)
				await save_frame(spell, frame_index)
			game._process((travel_usec - 1 - elapsed) / 1_000_000.0)
		else:
			game.simulation.clock.paused = true
			game._process(1)
			ui._process(1)
			check(flight.frame == 0, "pause freezes flight")
			game.simulation.clock.paused = false
			game.set_speed(2)
			game._process((travel_usec - 1) / 2_000_000.0)
			game.set_speed(1)
		ui._process(0)
		check(target.hp == hp and flight.frame == int(projectile.frameCount)-1 and sounds.count(impact_cue) == 0 and not game.simulation.state.is_finished(), "one microsecond before contact")
		if spell == "base.spell.wind_08":
			check(game.simulation.t01.layers(target, "驱散") == 0, "no dispel during wind-up")
		if spell in ["base.spell.wind_03", "base.spell.wind_04"]:
			check(game.simulation.t01.layers(target, "失衡") == 0, spell + " no imbalance in flight")
		if heavenly_sword:
			check(game.simulation.t01.forced_rolls.size() == 1 and not events.any(func(e): return e.kind in ["damage","miss","spell_impact","status_applied"]), "玄庚归一剑 waits to resolve until 600 ms")
		var wounds := 4 if collapse and trial != "hit" else 0
		if collapse:
			check(game.simulation.t01.forced_rolls.size() == 1 and flight.frame == 17 and flight._origin.is_equal_approx(flight._target), "山河崩 waits at the portrait until contact")
			if wounds:
				game.simulation.t01.apply_status(target, "重伤", wounds, game.party[0], contact_at - 1)
		var old_fatigue := 4 if mountain_seal and trial != "hit" else 0
		if mountain_seal:
			check(game.simulation.t01.forced_rolls.size() == 1 and flight.frame == 17 and flight._origin.is_equal_approx(flight._target) and is_zero_approx(flight.rotation), "坠岳印 stays over the portrait and waits to roll")
			if old_fatigue:
				game.simulation.t01.apply_status(target, "疲惫", old_fatigue, game.party[0], contact_at - 1)
		if spell == "base.spell.metal_01":
			check(game.simulation.t01.layers(target, "锋痕") == 0 and game.simulation.t01.forced_rolls.size() == 1, "庚锋剑 waits for contact before rolling or applying marks")
		if spell == "base.spell.earth_01":
			check(game.simulation.t01.layers(target, "疲惫") == 0 and game.simulation.t01.forced_rolls.size() == 1, "岩罡锤 waits for contact before rolling or applying fatigue")
			check(spirit - game.party[0].spirit == 2 and flight.frame == 17 and is_zero_approx(flight.rotation), "岩罡锤 pays on cast and keeps the painted swing orientation")
		if thunder:
			var ray: Node2D = flight._ray
			check(ray != null and ray.get_global_transform_with_canvas().origin.distance_to(center) < 0.1, "雷光指 stays on its casting cell in flight")
			if ray:
				var tip := ray.get_global_transform_with_canvas() * Vector2(ray.span, 0)
				check(tip.distance_to(contact) < 0.1 and ray.energy > 0, "雷光指 reaches the portrait without losing the cell end")
		if thunder or spear:
			check(game.simulation.t01.forced_rolls.size() == 1 and game.simulation.t01.layers(target, "雷印") == 0 and not events.any(func(e): return e.kind in ["attack_started", "damage", "miss", "spell_impact", "status_applied"]), spell + " does not roll, deal damage or apply marks before contact: " + branch + trial)
		# Give the target pre-existing marks in flight, distinct from the spell's own hit event.
		var old_marks := 0
		if spear:
			old_marks = 5 if trial == "cross_threshold" else (10 if trial == "miss" or (branch.is_empty() and trial == "armored") else 0)
			if old_marks > 0:
				game.simulation.t01.apply_status(target, "雷印", old_marks, game.party[0], contact_at - 1)
				check(game.simulation.t01.layers(target, "雷印") == old_marks, "in-flight mark fixture")
		if sky:
			check(flight.rotation > launch_angle and flight.rotation - launch_angle < 0.22, "fireball turns gently down the arc")
			check((flight.get_global_transform_with_canvas() * (launch_anchor + flight.offset)).distance_to(contact) < 0.1, "fireball nose arrives on chest centerline")
			check(game.simulation.t01.layers(target, "灼烧") == 0 and game.simulation.t01.layers(target, "破甲") == 0, "no fireball status in flight")
		if trial == "armored":
			target.armor_capacity_sources.test = 1000
			target.armor = 1000
		if trial == "shielded": game.simulation.cultivation.add_barrier(target, 4, "test.shield")
		if branch == "焚印" and trial == "hit":
			game.simulation.t01.apply_status(target, "灼烧", 4, game.party[0], contact_at - 1)
		var burn_expires := 0
		var break_next := 0
		if sword and not branch.is_empty() and trial in ["hit", "miss"]:
			game.simulation.t01.apply_status(target, "灼烧", 6, game.party[0], contact_at - 1)
			game.simulation.t01.apply_status(target, "破甲", 4, game.party[0], contact_at - 1)
			burn_expires = target.combat_statuses["灼烧"].expires
			break_next = target.combat_statuses["破甲"].next
		var late_flame := 6 if sky and trial in ["hit", "miss"] else 0
		if late_flame > 0:
			game.simulation.t01.apply_status(game.party[0], "附炎", late_flame, game.party[0], contact_at - 1)
		game._process(0.000001)
		ui._process(0)
		var hit := trial != "miss"
		if dedicated:
			check(not sounds.has("magic"), spell + " replaces generic cue, including absorbed hits")
			check(sounds.count("barrier_break") == int(trial == "shielded" and target.barrier == 0), spell + " only a shattered barrier sounds")
		check((target.hp < hp) == (hit and trial != "armored") and sounds.count(impact_cue) == int(hit), "sound and damage gated by arrival and hit")
		check(ui._spell_sequences.size() == int(hit or track.sequences.has("miss")), "show the corresponding contact or miss sequence")
		if spell == "base.spell.wind_08":
			var dispels := events.filter(func(e): return e.kind == "status_applied" and e.get("status") == "驱散")
			check(dispels.size() == int(hit) and dispels.all(func(e): return e.at_usec == contact_at and e.value == (12 if branch == "洗尘" else 8)), "dispel only on successful contact " + branch)
		if (heavenly_sword or mountain_seal or collapse or spell == "base.spell.earth_01") and not hit and not ui._spell_sequences.is_empty():
			var passing: Sprite2D = ui._spell_sequences[0]
			check(not passing.impact and passing.texture.resource_path == "res://"+track.sequences.miss.sheet, "miss continues without an impact")
		if spell == "base.spell.wood_01" and trial == "hit":
			check(is_equal_approx(hp - target.hp, 12.5 if branch == "锐刺" else 10.0), "thorn damage at contact")
			check(game.simulation.t01.layers(target, "毒蚀") == (3 if branch == "毒芽" else 0), "thorn poison branch on contact")
		if spell == "base.spell.wood_02" and trial in ["hit", "miss"]:
			var strikes := events.filter(func(e): return e.kind == "damage" and e.get("item_id") == spell)
			check(strikes.size() == int(hit) and is_equal_approx(hp - target.hp, 22.0 if hit else 0.0), "vine slash deals its damage once on contact")
			var binds := events.filter(func(e): return e.kind == "status_applied" and e.get("status") == "缠绕")
			check(binds.size() == int(hit and branch == "缚刃"), "binding requires a landed vine slash with the binding branch")
			if not binds.is_empty():
				check(binds[0].at_usec == contact_at and binds[0].value == 5, "five binding stacks at vine contact")
		if spell == "base.spell.wood_03" and trial == "hit":
			check(is_equal_approx(hp - target.hp, 36.0), "wood spell base damage at contact")
		if spell == "base.spell.wood_04" and trial in ["hit", "miss"]:
			var strikes := events.filter(func(e): return e.kind == "damage" and e.get("item_id") == spell)
			var amount := 84.0 if branch == "森罗尽发" else 60.0
			check(strikes.size() == int(hit) and is_equal_approx(hp - target.hp, amount if hit else 0.0), "three tips resolve as one wood spell at contact")
		if spell == "base.spell.water_01":
			var frost := events.filter(func(e): return e.kind == "status_applied" and e.get("status") == "寒霜")
			check(frost.size() == int(hit and branch == "覆霜"), "moon blade frost requires a landed 覆霜")
			if not frost.is_empty():
				check(frost[0].at_usec == contact_at and frost[0].value == 3, "three frost layers at blade contact")
			if trial == "hit":
				check(is_equal_approx(hp - target.hp, 16.5 if branch == "凝锋" else 12.0), "moon blade damage on unprotected target")
		if spell == "base.spell.water_03":
			var frost := events.filter(func(e): return e.kind == "status_applied" and e.get("status") == "寒霜")
			check(frost.size() == int(hit and branch == "凝潮"), "only a landed condensed tide applies frost")
			if not frost.is_empty():
				check(frost[0].at_usec == contact_at and frost[0].value == 2, "two frost layers applied at contact")
			if trial == "hit":
				check(is_equal_approx(hp - target.hp, 52.0 if branch == "凝潮" else 40.0), "tide damage on unprotected target")
		if spell == "base.spell.water_04":
			var frost := events.filter(func(e): return e.kind == "status_applied" and e.get("status") == "寒霜")
			check(frost.size() == int(hit and branch == "覆海"), "river frost requires a landed 覆海")
			if not frost.is_empty():
				check(frost[0].at_usec == contact_at and frost[0].value == 6, "river applies six frost layers on contact")
			if trial == "hit":
				var damage: float = {"": 60, "断江": 96.6, "覆海": 48}[branch]
				check(is_equal_approx(hp - target.hp, damage), "river damage at the nameplate")
		if branch == "焚印":
			var derived := events.filter(func(e): return e.kind == "damage" and e.get("record_mode") == "derived" and e.get("item_id") == spell)
			check(derived.size() == int(trial == "hit"), "burst reads burn present on arrival")
			check(game.simulation.t01.layers(target, "灼烧") == (4 if trial == "hit" else 0), "seal flames neither add nor consume burn")
		if hit:
			var burst: Sprite2D = ui._spell_sequences[0]
			if impact.has("blendProjectileMs"):
				var layer: Sprite2D = burst._contact_layer
				check(is_instance_valid(layer), spell + " keeps a contact cel under the burst")
				if is_instance_valid(layer):
					var tip := Vector2(projectile.anchor[0], projectile.anchor[1])
					var landed := layer.get_global_transform_with_canvas() * (tip + layer.offset)
					check(landed.distance_to(contact) < 0.1 and layer.frame == projectile.frameCount - 1, spell + " last projectile frame on contact")
					check(layer.texture == flight.texture and layer.show_behind_parent and is_equal_approx(layer.global_rotation, flight.global_rotation), spell + " preserves arrival angle and paints under impact")
					burst.sample(int(impact.blendProjectileMs * 500))
					check(layer.visible and is_equal_approx(layer.modulate.a, 0.5), spell + " half blend in simulation time")
					burst.sample(int(impact.blendProjectileMs * 1000))
					check(not layer.visible, spell + " no residual projectile after blend")
					burst.sample(0)
			if track.get("sideNumbers", false) and trial == "hit":
				var feedback: Array = ui.enemy_panel.cards[0].hit_effects
				check(not feedback.is_empty() and feedback.back().slot_index % 3 != 0, spell + " contact is clear of damage text")
			if wood_extent > 0:
				var impact_extent := 177.24 if spell == "base.spell.wood_02" else wood_extent
				check(is_equal_approx(burst.scale.x, portrait_scale * impact_extent / impact.sourceExtent), "wood impact at approved portrait scale")
			if spell == "base.spell.wood_04":
				var card: PartyMemberCard = ui.enemy_panel.cards[0]
				var art := card._nameplate_art_rect()
				var plate_bottom := card.nameplate.get_global_transform_with_canvas() * Vector2(art.get_center().x, art.end.y)
				plate_bottom.y += 2.0 * portrait_scale * ui.get_global_transform_with_canvas().y.length()
				check(burst.scale.is_equal_approx(launch_scale), "forest root remains fixed across contact")
				var root_tip := burst.get_global_transform_with_canvas() * (burst.offset + Vector2(224, 478))
				check(burst.get_rect().size == Vector2(448, 512), "forest crown uses the v6 impact cel size")
				check(root_tip.distance_to(plate_bottom) < 0.1 and card.name_label.z_index > burst.z_index, "branch roots sit below the nameplate and leave its text readable")
			if impact.get("inheritFlightAngle", false):
				check(is_equal_approx(burst.rotation, launch_angle), "impact inherits the projectile direction")
			var anchor := Vector2(impact.anchor[0],impact.anchor[1])
			check((burst.get_global_transform_with_canvas() * (anchor + burst.offset)).distance_to(contact) < 0.1, "impact contact on portrait")
			check(burst.frame == 0 and burst.texture.resource_path == "res://" + str(impact.sheet), "impact atlas starts on frame zero")
			if sword: check(burst.scale.is_equal_approx(Vector2.ONE * 0.9375), "sword and golden flame share the approved size")
		if sword and trial == "hit":
			var damage: float = {"": 60, "炎尽": 69, "余火": 66}[branch] + 60.0 * fire_resonance
			check(is_equal_approx(hp - target.hp, damage), "sword reads burn and armor break present at contact: " + branch)
		if branch == "余火" and trial in ["hit", "miss"]:
			check(game.simulation.t01.layers(game.party[0], "附炎") == (6 if hit else 0), "remaining fire grants flame only on contact")
			var expiry := contact_at + 10_000_000
			check(target.combat_statuses["灼烧"].expires == (maxi(burn_expires, expiry) if hit else burn_expires) and target.combat_statuses["破甲"].next == (expiry if hit else break_next), "remaining fire refreshes both statuses only on hit")
		if branch == "熔锋":
			check(game.simulation.t01.layers(target, "破甲") == (3 if trial == "armored" else 0), "only actual armor damage triggers 熔锋")
		if branch == "天火余烬" and trial != "lethal":
			check(game.simulation.t01.layers(target, "灼烧") == (6 if hit else 0), "天火余烬 burn at hit")
			check(game.simulation.t01.layers(target, "破甲") == (4 if trial == "armored" else 0), "天火余烬 armor break after armor damage")
		if trial == "shielded": check(target.barrier < 4, "shield gained in flight")
		if trial == "hit":
			if branch == "蓄焰": check(game.simulation.t01.layers(game.party[0], "附炎") == 3, "on-hit flame enhancement")
			if capture:
				var elapsed := 0
				for frame_index in int(impact.frameCount):
					var frame_at := ceili(float(frame_index) * 1_000_000 / impact.fps)
					if frame_index > 0:
						game._process((frame_at-elapsed) / 1_000_000.0)
						ui._process(0)
					elapsed = frame_at
					check(ui._spell_sequences[0].frame == frame_index, "render impact frame %d" % frame_index)
					await save_frame(spell, int(projectile.frameCount) + frame_index)
		if trial == "miss" or late_flame > 0:
			check(game.simulation.t01.layers(game.party[0], "附炎") == late_flame, "only in-flight flame remains on hit or miss")
		if trial == "lethal":
			check(game.simulation.state.finished_at_usec == contact_at and game.simulation.state.result == "victory", "lethal hit decides battle at contact")
			check(not ui.victory_banner.visible, "impact visible before result banner")
			ui._process(float(impact.frameCount)/impact.fps + 0.001)
			ui._process(0)
			check(ui.victory_banner.visible and ui._spell_sequences.is_empty(), "banner follows final flame")
		var launched := events.filter(func(e): return e.kind == "spell_launch")
		var resolved := events.filter(func(e): return e.kind in ["damage", "miss"] and e.get("item_id") == spell)
		check(launched.size() == 1 and not resolved.is_empty() and launched[0].record_action_id == resolved[0].record_action_id and resolved[0].at_usec == contact_at, "one action in replay with exact arrival")
		if spell == "base.spell.wind_01":
			var impacts := events.filter(func(e): return e.kind == "spell_impact" and e.at_usec == contact_at)
			check(resolved.size() == 1 and impacts.size() == int(hit), "风羽矢 resolves once with impact only on hit")
			if trial == "hit":
				check(is_equal_approx(hp - target.hp, 12.5 if branch == "透风" else 10.0), "风羽矢 damage at contact " + branch)
		if spell == "base.spell.wind_04":
			var label := "青冥贯日 " + branch + trial
			var impacts := events.filter(func(e): return e.kind == "spell_impact")
			check(resolved.size() == 1 and impacts.size() == int(hit) and impacts.all(func(e): return e.at_usec == contact_at), label + " single strike")
			check(game.simulation.t01.layers(target, "失衡") == (6 if hit and branch == "逐隙" else 0), label + " imbalance")
			if trial == "hit":
				check(is_equal_approx(hp - target.hp, 96.6 if branch == "贯日" else 60.0), label + " damage")
				game._process(0.8)
				ui._process(0)
				check(ui._spell_sequences.is_empty() and sounds.count(impact_cue) == 1, label + " ends at 1.4 seconds with one cue")
		if spell == "base.spell.wind_03":
			var label := "裂空罡风 " + branch + trial
			var impacts := events.filter(func(e): return e.kind == "spell_impact")
			check(resolved.size() == 1 and impacts.size() == int(hit) and impacts.all(func(e): return e.at_usec == contact_at), label + " single strike")
			if trial != "lethal":
				var count := 8 if branch == "乱流" else 4
				var stacks := events.filter(func(e): return e.kind == "status_applied" and e.get("status") == "失衡")
				check(stacks.size() == int(hit) and stacks.all(func(e): return e.at_usec == contact_at and e.value == count), label + " status at contact")
				check(game.simulation.t01.layers(target, "失衡") == (count if hit else 0), label + " imbalance")
			if trial == "hit":
				check(is_equal_approx(hp - target.hp, 52.0 if branch == "风暴" else 40.0), label + " damage")
				game._process(0.7)
				ui._process(0)
				check(ui._spell_sequences.is_empty() and sounds.count(impact_cue) == 1, label + " ends at 1.2 seconds with one cue")
		if spell == "base.spell.wind_02":
			var impacts := events.filter(func(e): return e.kind == "spell_impact")
			var extra := resolved.filter(func(e): return e.get("record_mode") == "derived")
			check(impacts.size() == int(hit) and impacts.all(func(e): return e.at_usec == contact_at), "穿云枪 single contact on hit")
			check(extra.size() == int(hit and branch == "破隙") and resolved.all(func(e): return e.at_usec == contact_at), "破隙 follows the landed strike at contact")
			if branch == "破隙":
				check(game.simulation.t01.layers(target, "失衡") == 3, "破隙 preserves imbalance")
			if trial == "hit":
				# The three imbalance stacks also contribute wind resonance to the primary hit only.
				var resonance := game.simulation.cultivation.resonance(game.party[0], target, "wind")
				var direct := T01CombatRules.q(26.0 * ((1.3 if branch == "贯云" else 1.0) + resonance))
				var expected := [direct, 6.0] if branch == "破隙" else [direct]
				check(resolved.map(func(e): return e.value) == expected, "穿云枪 damage at contact " + branch + str(resolved.map(func(e): return e.value)))
				check(is_equal_approx(hp - target.hp, direct + (6.0 if branch == "破隙" else 0.0)), "穿云枪 total HP loss " + branch)
				game._process(0.6)
				ui._process(0)
				check(ui._spell_sequences.is_empty() and sounds.count(impact_cue) == 1, "穿云枪 ends at one second with one cue")
		if heavenly_sword:
			var label := "玄庚归一剑 " + branch + trial
			var damage: float = {"":60, "破军":84, "留煞":48}[branch]
			var scar := hit and branch == "留煞"
			check(resolved.size() == 1 and events.filter(func(e): return e.kind == "spell_impact").size() == int(hit), label + " one resolution")
			if trial != "lethal":
				check(is_equal_approx(hp - target.hp, damage if hit and trial != "armored" else 0.0), label + " damage")
				check(game.simulation.t01.layers(target,"锋痕") == (6 if scar else 0) and game.simulation.t01.layers(target,"流血") == (3 if scar and trial != "armored" else 0), label + " gated statuses")
				game._process(0.9 if hit else 0.3)
				ui._process(0)
				check(ui._spell_sequences.is_empty() and sounds.count(impact_cue) == int(hit), label + " tail complete")
			if branch.is_empty() and trial == "hit":
				var portrait_left: TextureRect = ui.ally_panel.cards[0].portrait
				var left_center := portrait_left.get_global_transform_with_canvas() * (portrait_left.size * 0.5)
				for phase in ["projectile","impact","miss"]:
					ui._show_spell_sequence({"item_id":spell,"side":1,"target_id":game.party[0].id,"record_action_id":1,"at_usec":contact_at}, phase)
					var reverse: Sprite2D = ui._spell_sequences.back()
					var xf := reverse.get_global_transform_with_canvas()
					check(xf.x.x < 0 and xf.y.y > 0 and xf.origin.distance_to(left_center) < 0.1, "mirror about ally portrait " + phase)
					ui._clear_spell_sequences()
		if collapse:
			var label := "山河崩 " + branch + "/" + trial
			var resonance := launch_earth
			var direct := T01CombatRules.q(60.0 * ((1.4 if branch == "倾岳" else 1.0) + resonance))
			var extra := wounds * (3.0 if branch == "伤崩" else 2.0)
			var packets := events.filter(func(e): return e.kind == "damage")
			var expected := [direct, extra] if wounds else [direct]
			check(packets.all(func(e): return e.at_usec == contact_at) and packets.map(func(e): return e.value) == (expected if hit else []), label + " direct and 崩体 damage at contact")
			check(is_equal_approx(hp - target.hp, direct + extra if hit else 0.0), label + " total HP loss")
			check(game.simulation.t01.layers(target, "重伤") == wounds, label + " preserves wounds")
			check(events.filter(func(e): return e.kind == "spell_impact").size() == int(hit), label + " single impact")
			game._process(0.9 if hit else 0.3)
			ui._process(0)
			check(ui._spell_sequences.is_empty() and sounds.count(impact_cue) == int(hit), label + " clears without extra impact cues")
		if mountain_seal:
			var label := "坠岳印 " + branch + "/" + trial
			var resonance := launch_earth
			var direct := T01CombatRules.q(24.0 * ((1.3 if branch == "镇山" else 1.0) + resonance))
			var extra := old_fatigue * (3.0 if branch == "乘乏" else 2.0)
			var packets := events.filter(func(e): return e.kind == "damage")
			check(packets.size() == (1 + int(extra > 0) if hit else 0) and packets.all(func(e): return e.at_usec == contact_at), label + " damage only at contact")
			var expected := [direct, extra] if extra > 0 else [direct]
			check(packets.map(func(e): return e.value) == (expected if hit else []), label + " direct and 震溃 bonuses stay separate")
			check(is_equal_approx(hp - target.hp, direct + extra if hit else 0.0), label + " HP reflects both packets")
			check(game.simulation.t01.layers(target, "疲惫") == old_fatigue, label + " leaves fatigue unchanged")
			check(events.filter(func(e): return e.kind == "spell_impact" and e.at_usec == contact_at).size() == int(hit), label + " single impact")
			game._process(0.6)
			ui._process(0)
			check(ui._spell_sequences.is_empty() and sounds.count(impact_cue) == int(hit), label + " clears at 1.20 s without extra cues")
		if spell == "base.spell.earth_01":
			var expected := 15.0 if branch == "重岳" else 12.0
			var fatigue := 4 if hit and branch == "震乏" else 0
			check(resolved.size() == 1 and is_equal_approx(hp - target.hp, expected if hit else 0.0), "岩罡锤 resolves once " + branch + trial)
			check(game.simulation.t01.layers(target, "疲惫") == fatigue, "震乏 requires a landed strike")
			check(events.filter(func(e): return e.kind == "spell_impact" and e.at_usec == contact_at).size() == int(hit), "岩罡锤 contact event at 600 ms")
			game._process(0.4)
			ui._process(0)
			check(ui._spell_sequences.is_empty() and sounds.count(impact_cue) == int(hit), "岩罡锤 clears after one second")
		if spell == "base.spell.metal_01":
			var expected := 15.0 if branch == "剑锋" else 12.0
			check(resolved.size() == 1 and is_equal_approx(hp - target.hp, expected if hit else 0.0), "庚锋剑 resolves once " + branch + trial)
			check(game.simulation.t01.layers(target, "锋痕") == (3 if hit and branch == "留痕" else 0), "留痕 only on contact")
			game._process(0.466667)
			ui._process(0)
			check(ui._spell_sequences.is_empty() and sounds.count(impact_cue) == int(hit), "庚锋剑 ends at 800 ms")
		if thunder:
			var label := "雷光指 %s/%s: " % [branch if not branch.is_empty() else "基础", trial]
			var marks := 3 if hit and branch == "刻雷" else 0
			var applications := events.filter(func(e): return e.kind == "status_applied" and e.get("status") == "雷印")
			var impacts := events.filter(func(e): return e.kind == "spell_impact" and e.get("item_id") == spell)
			check(resolved.size() == 1 and resolved[0].kind == ("damage" if hit else "miss") and hp - target.hp == (10 if hit else 0), label + "one resolved hit for 10 or one dodge for zero")
			check(game.simulation.t01.layers(target, "雷印") == marks and applications.size() == int(marks > 0), label + "only a landed 刻雷 gives 雷印")
			if marks > 0 and applications.size() == 1 and resolved.size() == 1:
				check(applications[0].value == 3 and applications[0].at_usec == contact_at and applications[0].record_sequence > resolved[0].record_sequence, label + "three marks after damage on the contact frame")
			check(impacts.size() == int(hit) and (impacts.is_empty() or impacts[0].at_usec == contact_at), label + "one successful impact at +0.30s or none on dodge")
			game._process(0.499999)
			ui._process(0)
			if hit and not ui._spell_sequences.is_empty():
				var ray: Node2D = ui._spell_sequences[0]._ray
				check(ray != null and ray.energy > 0 and ray.energy < 0.1, label + "ray fades on the last impact cel")
				if ray:
					var beam := ray.get_global_transform_with_canvas()
					check(beam.origin.distance_to(center) < 0.1 and (beam * Vector2(ray.span, 0)).distance_to(contact) < 0.1, label + "both endpoints stay fixed through the fade")
			else:
				check(not hit and ui._spell_sequences.is_empty(), label + "only dodges skip the fading ray")
			game._process(0.000001)
			ui._process(0)
			check(ui._spell_sequences.is_empty() and sounds.count(impact_cue) == int(hit), label + "ends at +0.80s without replaying the successful sound")
		if spear:
			check_spear_result(game, ui, branch, trial, old_marks, hp, contact_at)
		if sky:
			var log: BattleLog = ui._battle_log
			var impact_rows := log.filtered("damage").filter(func(row): return row.item_id == spell and row.at_usec == contact_at)
			check(impact_rows.size() == 1, "赤阳天火 has one attack row at arrival")
			if not impact_rows.is_empty():
				var result_text := log.result_text(impact_rows[0])
				check(not result_text.contains("附炎消耗"), "赤阳天火 never spends in-flight flame on " + trial)
		if branch == "天火余烬" and trial == "hit":
			var hp_at_contact := target.hp
			game._process(2)
			ui._process(0)
			check(target.hp < hp_at_contact and ui._spell_sequences.is_empty() and sounds.count(impact_cue) == 1, "burn ticks deal damage without repeating spell impact")
	scene.queue_free()
	await process_frame

func check_spear_result(game: GameManager, ui: Control, branch: String, trial: String, old_marks: int, hp: float, contact_at: int) -> void:
	var target := game.enemies[0]
	var hit := trial != "miss"
	var new_marks := (5 if branch == "引印" else 2) if hit else 0
	var strike := hit and old_marks >= 10
	var label := "玄霆枪 %s/%s: " % ["基础" if branch.is_empty() else branch, trial]
	var hp_at_contact := target.hp
	var armor_at_contact := target.armor
	var marks_at_contact := game.simulation.t01.layers(target, "雷印")
	game._process((contact_at + 600_000 - game.simulation.state.time_usec) / 1_000_000.0)
	ui._process(0)
	var main := events.filter(func(e): return e.kind in ["damage", "miss"] and e.get("item_id") == "base.spell.thunder_02" and e.get("record_mode") != "derived")
	var impacts := events.filter(func(e): return e.kind == "spell_impact")
	var added := events.filter(func(e): return e.kind == "status_applied" and e.get("status") == "雷印" and e.at_usec != contact_at - 1)
	check(main.size() == 1 and main[0].at_usec == contact_at and main[0].kind == ("damage" if hit else "miss"), label + "one direct resolution at contact")
	check(impacts.size() == int(hit) and (not hit or impacts[0].at_usec == contact_at) and sounds.count("magic") == int(hit), label + "one successful impact and sound, including a fully armored hit")
	check(added.size() == int(hit) and (not hit or (added[0].at_usec == contact_at and added[0].value == new_marks and main.size() == 1 and added[0].record_sequence > main[0].record_sequence)), label + "one grant of the correct mark count, after direct damage")
	check(marks_at_contact == old_marks + new_marks, label + "no debit at primary contact")
	check(ui._spell_sequences.size()==int(strike), label + "only eligible hits launch a strike after the spear")
	game._process(.099999)
	ui._process(0)
	check(target.armor==armor_at_contact and game.simulation.t01.layers(target,"雷印")==marks_at_contact and sounds.count("magic")==int(hit) and not sounds.has(CultivationLibrary.THUNDER_STRIKE),label+"no debit or second sound before lightning contact")
	game._process(.000001)
	ui._process(0)
	var spent := events.filter(func(e): return e.kind == "status_consumed" and e.get("status") == "雷印")
	var extra := events.filter(func(e): return e.kind == "damage" and e.get("record_mode") == "derived")
	check(spent.size() == int(strike) and extra.size() == int(strike), label + "one derived strike and one debit only for an eligible hit")
	if strike and spent.size()==1 and extra.size()==1 and main.size()==1:
		check(spent[0].value==10 and spent[0].at_usec==contact_at+700_000 and extra[0].label=="雷击" and extra[0].at_usec==spent[0].at_usec and spent[0].record_sequence<extra[0].record_sequence,label+"ten old marks debited on strike contact")
		check(hp_at_contact==hp and main[0].armor_absorbed>0 and extra[0].armor_absorbed>0 and is_equal_approx(1000-target.armor,main[0].armor_absorbed+extra[0].armor_absorbed), label+"armor absorbed both packets")
		if impacts.size()==1:
			check_spear_feedback_scope(ui, impacts[0], spent[0], extra[0])
	if trial == "armored" and not strike:
		check(hp_at_contact == hp and is_equal_approx(1000 - armor_at_contact, 26.0), label + "unmarked armored target loses only 26 armor, still gains five marks")
	if trial == "hit":
		check(is_equal_approx(hp - hp_at_contact, 33.8 if branch == "贯霆" else 26.0), label + "unmarked target takes the exact base or enhanced damage")
	var final_armor := target.armor
	game._process(.4)
	ui._process(0)
	check(ui._spell_sequences.is_empty() and target.hp==hp_at_contact and target.armor==final_armor and game.simulation.t01.layers(target,"雷印")==marks_at_contact-10*int(strike) and sounds.count("magic")==int(hit) and sounds.count(CultivationLibrary.THUNDER_STRIKE)==int(strike),label+"each landed effect settles and sounds once")

# Probe the feedback predicate only; these variants never enter simulation or play audio.
func check_spear_feedback_scope(ui: Control, impact: Dictionary, debit: Dictionary, bolt: Dictionary) -> void:
	var impacts := {impact.record_action_id: impact}
	var parents := {bolt.record_action_id: bolt.record_parent_id, debit.record_action_id: debit.record_parent_id}
	check(not ui._shares_spell_impact(bolt, impacts, parents), "actual delayed strike has independent feedback")
	bolt = bolt.merged({"at_usec":impact.at_usec},true)
	check(ui._shares_spell_impact(bolt, impacts, parents), "same-instant nested lightning shares the actual spell impact")
	check(not ui._shares_spell_impact(bolt.merged({"target_id": "test.other_target"}, true), impacts, parents), "another target retains its own feedback")
	check(not ui._shares_spell_impact(bolt.merged({"at_usec": bolt.at_usec + 1}, true), impacts, parents), "a later packet retains its own feedback")
	check(not ui._shares_spell_impact(bolt.merged({"record_action_id": bolt.record_action_id + 1, "record_parent_id": 0, "record_mode": "action"}, true), impacts, parents), "an independent action on the same target at the same instant retains its own feedback")

func save_frame(spell: String, index: int) -> void:
	await RenderingServer.frame_post_draw
	var dir := "res://artifacts/spell-timing-check/frames" if spell == "base.spell.fire_01" else "res://artifacts/spell-timing-check/%s/frames" % spell
	DirAccess.make_dir_recursive_absolute(dir)
	check(root.get_texture().get_image().save_png(dir + "/%02d.png" % index) == OK, "capture frame %d" % index)
