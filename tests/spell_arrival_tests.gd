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
	await check_spell("base.spell.wood_01", "", 4, 400_000)
	await check_spell("base.spell.fire_03", "焚印", 8, 400_000)
	await check_spell("base.spell.fire_04", "", 10, 533_333)
	await check_spell("base.spell.fire_04", "天火余烬", 10, 533_333)
	for branch: String in ["", "炎尽", "余火"]:
		await check_spell("base.spell.fire_08", branch, 10, 416_667)
	for branch: String in ["", "聚炎", "疾引"]:
		await check_self_cast(branch)
	for branch: String in ["", "深熔", "炽裂"]:
		await check_immediate_impact(branch)
	print("SPELL ARRIVAL: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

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

func check_spell(spell: String, branch: String, cooldown: int, travel_usec: int) -> void:
	var scene := load("res://scenes/main/cultivation_preview.tscn").instantiate() as Node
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
	var track: Dictionary = game.registry.library.spell_timelines[spell]
	var projectile: Dictionary = track.sequences.projectile
	var impact: Dictionary = track.sequences.impact
	var contact_at := cooldown * 1_000_000 + travel_usec
	var capture_id := OS.get_environment("CAPTURE_SPELL_ID") if OS.has_environment("CAPTURE_SPELL_ID") else "base.spell.fire_01"
	ui.game_audio.sound_played.connect(func(kind): sounds.append(kind))
	game.presentation_events.connect(func(batch): events.append_array(batch))
	for trial: String in ["miss", "hit", "shielded", "armored", "lethal"]:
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
		game.simulation.t01.forced_rolls.assign([1.0 if trial == "miss" else 0.0])
		events.clear()
		sounds.clear()
		game._process(cooldown)
		ui._process(0)
		check(game.party[0].spirit < spirit and target.hp == hp and sounds.count("magic") == 0, "cast pays without hitting")
		check(ui._spell_sequences.size() == 1, "one projectile")
		if ui._spell_sequences.is_empty(): break
		var flight: Sprite2D = ui._spell_sequences[0]
		if spell == "base.spell.fire_03": check(is_zero_approx(flight.rotation), "sun seal stays upright along the arc")
		var board: InventoryView = ui.ally_panel.bags[0]
		var center := board.get_global_transform_with_canvas() * board.cell_center(Vector2i.ZERO)
		var sky := spell == "base.spell.fire_04"
		var sword := spell == "base.spell.fire_08"
		var portrait: TextureRect = ui.enemy_panel.cards[0].portrait
		var contact_ratio := Vector2(0.5, 0.73333 if sky else 0.5)
		if spell == "base.spell.water_01": contact_ratio = Vector2(0.5543464, 0.4592402)
		if spell in ["base.spell.fire_02", "base.spell.water_02"]:
			check(flight.scale.is_equal_approx(Vector2.ONE * 192.0 / 341.0), "spear flight uses the enlarged 192-pixel extent")
		if sword: contact_ratio.y = 0.777173913
		if spell == "base.spell.water_03": contact_ratio.y = 2.0 / 3.0
		var contact := portrait.get_global_transform_with_canvas() * (portrait.size * contact_ratio)
		if track.get("targetAnchor") == "nameplate_top_center":
			contact = ui.enemy_panel.cards[0].nameplate_top_center()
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
		check((flight.get_global_transform_with_canvas() * (launch_anchor + flight.offset)).distance_to(center) < 0.1, "launch at the configured spell origin")
		if spell == "base.spell.wood_01" and trial == "hit":
			flight.sample(133_333)
			check(flight.frame == 3 and (flight.get_global_transform_with_canvas() * (launch_anchor + flight.offset)).distance_to(center) < 0.1, "thorn forms in the same cell for four frames")
			flight.sample(266_667)
			check(flight.position.distance_to(flight._origin.lerp(flight._target, 0.5)) < 0.1, "thorn crosses half the path halfway through its eight flight cels")
			flight.sample(0)
		var launch_angle := flight.rotation
		var frame_size := Vector2(projectile.get("frameWidth",projectile.get("cellSize")),projectile.get("frameHeight",projectile.get("cellSize")))
		check(flight.texture.resource_path == "res://" + str(projectile.sheet) and flight.get_rect().size == frame_size, "flight uses game atlas and exact frame dimensions")
		var capture := trial == "hit" and OS.get_environment("CAPTURE_SPELL_VFX") == "1" and spell == capture_id and (not (sky or sword) or branch.is_empty())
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
		check(target.hp == hp and flight.frame == int(projectile.frameCount)-1 and sounds.count("magic") == 0 and not game.simulation.state.is_finished(), "one microsecond before contact")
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
		var fire_resonance := 0.0
		var burn_expires := 0
		var break_next := 0
		if sword and not branch.is_empty() and trial in ["hit", "miss"]:
			game.simulation.t01.apply_status(target, "灼烧", 6, game.party[0], contact_at - 1)
			game.simulation.t01.apply_status(target, "破甲", 4, game.party[0], contact_at - 1)
			fire_resonance = game.simulation.cultivation.resonance(game.party[0], target, "fire")
			burn_expires = target.combat_statuses["灼烧"].expires
			break_next = target.combat_statuses["破甲"].next
		var flame_spent := 6 if sky and trial in ["hit", "miss"] else 0
		if flame_spent > 0:
			game.simulation.t01.apply_status(game.party[0], "附炎", flame_spent, game.party[0], contact_at - 1)
		game._process(0.000001)
		ui._process(0)
		var hit := trial != "miss"
		check((target.hp < hp) == (hit and trial != "armored") and sounds.count("magic") == int(hit), "sound and damage gated by arrival and hit")
		check(ui._spell_sequences.size() == int(hit), "impact only on hit")
		if spell == "base.spell.wood_01" and trial == "hit":
			check(is_equal_approx(hp - target.hp, 12.5 if branch == "锐刺" else 10.0), "thorn damage at contact")
			check(game.simulation.t01.layers(target, "毒蚀") == (3 if branch == "毒芽" else 0), "thorn poison branch on contact")
		if spell == "base.spell.water_01":
			var frost := events.filter(func(e): return e.kind == "status_applied" and e.get("status") == "寒霜")
			check(frost.size() == int(hit and branch == "覆霜"), "moon blade frost requires a landed 覆霜")
			if not frost.is_empty():
				check(frost[0].at_usec == contact_at and frost[0].value == 3, "three frost layers at blade contact")
			if trial == "hit":
				check(is_equal_approx(hp - target.hp, 15.0 if branch == "凝锋" else 12.0), "moon blade damage on contact")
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
				var damage: float = {"": 60, "断江": 84, "覆海": 48}[branch]
				check(is_equal_approx(hp - target.hp, damage), "river damage at the nameplate")
		if branch == "焚印":
			var derived := events.filter(func(e): return e.kind == "damage" and e.get("record_mode") == "derived" and e.get("item_id") == spell)
			check(derived.size() == int(trial == "hit"), "burst reads burn present on arrival")
			check(game.simulation.t01.layers(target, "灼烧") == (4 if trial == "hit" else 0), "seal flames neither add nor consume burn")
		if hit:
			var burst: Sprite2D = ui._spell_sequences[0]
			if impact.get("inheritFlightAngle", false):
				check(is_equal_approx(burst.rotation, launch_angle), "ice shards inherit this spear's direction")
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
			check(target.combat_statuses["灼烧"].expires == (expiry if hit else burn_expires) and target.combat_statuses["破甲"].next == (expiry if hit else break_next), "remaining fire refreshes both statuses only on hit")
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
		if trial == "miss":
			check(game.simulation.t01.layers(game.party[0], "附炎") == 0, "miss grants no enhancement")
		if trial == "lethal":
			check(game.simulation.state.finished_at_usec == contact_at and game.simulation.state.result == "victory", "lethal hit decides battle at contact")
			check(not ui.victory_banner.visible, "impact visible before result banner")
			ui._process(float(impact.frameCount)/impact.fps + 0.001)
			ui._process(0)
			check(ui.victory_banner.visible and ui._spell_sequences.is_empty(), "banner follows final flame")
		var launched := events.filter(func(e): return e.kind == "spell_launch")
		var resolved := events.filter(func(e): return e.kind in ["damage", "miss"] and e.get("item_id") == spell)
		check(launched.size() == 1 and not resolved.is_empty() and launched[0].record_action_id == resolved[0].record_action_id and resolved[0].at_usec == contact_at, "one action in replay with exact arrival")
		if sky:
			var log: BattleLog = ui._battle_log
			var impact_rows := log.filtered("damage").filter(func(row): return row.item_id == spell and row.at_usec == contact_at)
			check(impact_rows.size() == 1, "赤阳天火 has one attack row at arrival")
			if not impact_rows.is_empty():
				var result_text := log.result_text(impact_rows[0])
				var expected_note := "附炎消耗%d层" % flame_spent
				check(result_text.contains(expected_note) if flame_spent > 0 else not result_text.contains("附炎消耗"), "赤阳天火 reports actual flame spent on " + trial)
		if branch == "天火余烬" and trial == "hit":
			var hp_at_contact := target.hp
			game._process(2)
			ui._process(0)
			check(target.hp < hp_at_contact and ui._spell_sequences.is_empty() and sounds.count("magic") == 1, "burn ticks deal damage without repeating spell impact")
	scene.queue_free()
	await process_frame

func save_frame(spell: String, index: int) -> void:
	await RenderingServer.frame_post_draw
	var dir := "res://artifacts/spell-timing-check/frames" if spell == "base.spell.fire_01" else "res://artifacts/spell-timing-check/%s/frames" % spell
	DirAccess.make_dir_recursive_absolute(dir)
	check(root.get_texture().get_image().save_png(dir + "/%02d.png" % index) == OK, "capture frame %d" % index)
