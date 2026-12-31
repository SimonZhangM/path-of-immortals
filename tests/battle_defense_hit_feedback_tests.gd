extends SceneTree
## Actual settlement events -> both portrait cards; no mouse input or real saves.
const OUT := "res://artifacts/battle-defense-hit-feedback-20261130"
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func settle() -> void:
	for i in 6: await process_frame

func clear_hits(ui: Control) -> void:
	for panel in [ui.ally_panel, ui.enemy_panel]:
		for card: PartyMemberCard in panel.cards:
			for effect: HitFeedback in card.hit_effects:
				if is_instance_valid(effect): effect.free()
			card.hit_effects.clear()

func actual_hit(game: GameManager, ui: Control, side: int, hp: float, armor: float, shield: float, amount: float, critical := false) -> HitFeedback:
	var owner: PartyMemberState = game.party[0] if side == 0 else game.enemies[0]
	var target: PartyMemberState = game.enemies[0] if side == 0 else game.party[0]
	target.hp = hp
	target.armor = armor
	target.barrier = shield
	game.simulation.drain_events()
	game.simulation.t01.damage(owner, target, amount, "穿刺", "", 0, {"kind":"preview", "label":"测试攻击", "primary":true, "critical":critical}, false, {"allowance":100.0})
	var events := game.simulation.drain_events()
	var damages: Array[Dictionary] = []
	for event: Dictionary in events:
		if event.kind == "damage": damages.append(event)
	check(damages.size() == 1, "one settled damage event")
	if damages.is_empty(): return null
	var hit: Dictionary = damages[0]
	check(is_equal_approx(hit.value, hp - target.hp), "HP display reads actual loss")
	check(is_equal_approx(hit.armor_absorbed, armor - target.armor), "armor display reads actual loss")
	check(is_equal_approx(hit.shield_absorbed, shield - target.barrier), "shield display reads actual loss")
	var after := Vector3(target.hp, target.armor, target.barrier)
	ui._on_events(damages)
	check(after == Vector3(target.hp, target.armor, target.barrier), "UI never changes settled resources")
	var card: PartyMemberCard = ui.enemy_panel.cards[0] if side == 0 else ui.ally_panel.cards[0]
	var effect: HitFeedback = card.hit_effects.back()
	effect.set_process(false)
	var values := {"hp":float(hit.value), "armor":float(hit.armor_absorbed), "shield":float(hit.shield_absorbed)}
	for key: String in values:
		var expected: bool = values[key] > 0 or key == "hp" and values.armor == 0 and values.shield == 0
		check(effect.damage_labels.has(key) == expected, "only changed resource shown: " + key)
		if expected:
			var displayed := str(ceili(values[key])) if key == "hp" else EffectSystem.number_text(values[key])
			var label: Label = effect.damage_labels[key]
			check(label.text == (displayed if critical else "-" + displayed), "displayed loss for " + key)
			check(label.get_theme_font_size("font_size") == (45 if critical else 30), "loss font for " + key)
			if critical:
				var row := label.get_parent()
				var font := label.get_theme_font("font")
				var mark := row.get_child(0)
				check(mark is HitFeedback.CriticalMark and row.get_child_count() == 2, "critical mark replaces the sign")
				check(mark.width == font.get_string_size("-", HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x, "mark keeps the size-60 minus width")
				check(row.get_combined_minimum_size().x == mark.width + label.get_combined_minimum_size().x, "critical row reserves only the mark and digits")
	return effect

func check_break_audio(game: GameManager, ui: Control) -> void:
	var sounds: Array[String] = []
	var collect := func(kind: String):
		if GameAudio.BREAKS.has(kind): sounds.append(kind)
	ui.game_audio.sound_played.connect(collect)
	var target := game.enemies[0]
	var shield := {"kind":"shield_broken", "resource":"barrier", "target_id":target.id, "at_usec":11}
	var armor := {"kind":"armor_reduced", "armor_depleted":true, "target_id":target.id, "at_usec":11}
	var batch: Array[Dictionary] = [armor, shield, shield]
	ui._present_events(batch)
	check(sounds == ["defense_break"], "same target/time plays only the paired file, even if armor is first")
	sounds.clear()
	batch = [shield, armor]
	armor.at_usec = 12
	ui._present_events(batch)
	check(sounds == ["barrier_break", "armor_break"], "different contacts in a single batch stay separate")
	sounds.clear()
	armor.at_usec = 11
	armor.kind = "armor_only"
	armor.target_id = game.party[0].id
	ui._present_events(batch)
	check(sounds.size() == 2 and sounds.has("barrier_break") and sounds.has("armor_break"), "do not pair different targets")
	sounds.clear()
	shield.resource = "thunder_shield"
	armor.armor_depleted = false
	ui._present_events(batch)
	check(sounds.is_empty(), "special shield and partial armor loss stay silent")
	target.armor = 2
	target.barrier = 2
	game.simulation.drain_events()
	game.simulation.t01.damage(game.party[0], target, 12, "穿刺", "", 20, {"kind":"preview", "label":"测试攻击"}, false, {"allowance":100.0})
	ui._present_events(game.simulation.drain_events())
	check(sounds == ["defense_break"], "actual shield loss and damage mark produce one paired sound")
	ui.game_audio.sound_played.disconnect(collect)

func check_misses(game: GameManager, ui: Control) -> void:
	var sounds: Array[String] = []
	ui.game_audio.sound_played.connect(func(kind: String): sounds.append(kind))
	var weapon := game.registry.get_item("base.map_item.t01_0005")
	for side in 2:
		var owner: PartyMemberState = game.party[0] if side == 0 else game.enemies[0]
		var target: PartyMemberState = game.enemies[0] if side == 0 else game.party[0]
		var source_card: PartyMemberCard = ui.ally_panel.cards[0] if side == 0 else ui.enemy_panel.cards[0]
		var target_card: PartyMemberCard = ui.enemy_panel.cards[0] if side == 0 else ui.ally_panel.cards[0]
		var source_effects := source_card.hit_effects.size()
		var target_effects := target_card.hit_effects.size()
		game.simulation.t01.forced_rolls = [1.0]
		var result := game.simulation.t01.attack_item(owner, target, weapon, weapon.effects_for("on_activate")[0], 0, {"kind": "active"})
		check(not result.hit, "attack resolves as a miss")
		var events := game.simulation.drain_events()
		game.presentation_events.emit(events)
		check(source_card.hit_effects.size() == source_effects, "no popup on the attacker")
		check(target_card.hit_effects.size() == target_effects + 1, "exactly one popup on the target")
		if target_card.hit_effects.size() <= target_effects:
			continue
		var effect: HitFeedback = target_card.hit_effects.back()
		var label := effect._numbers.get_child(0) as Label
		check(effect._numbers.get_child_count() == 1 and label.text == "miss", "only lowercase miss is shown")
		check(label.get_child_count() == 0, "ordinary misses have no talisman moons")
		check(label.get_theme_color("font_color") == Color.WHITE, "miss text is white")
		check(not effect.show_slash and effect.damage_labels.is_empty(), "no slash or damage value for a miss")
	check(sounds.is_empty(), "misses do not play impact audio")
	await settle()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + "/miss-2560.png")
	for panel in [ui.ally_panel, ui.enemy_panel]:
		if panel.cards[0].hit_effects.is_empty():
			continue
		var effect: HitFeedback = panel.cards[0].hit_effects.back()
		var origin := effect._numbers.position
		effect._process(0.4)
		check(effect._numbers.position.y > origin.y and effect._numbers.modulate.a < 1, "miss drifts and fades like damage")
		effect._process(0.5)
		check(effect.is_queued_for_deletion(), "miss popup is removed after the usual lifetime")

func check_bifeng(game: GameManager, ui: Control) -> void:
	var sounds: Array[String] = []
	ui.game_audio.sound_played.connect(func(kind: String): sounds.append(kind))
	var sim := game.simulation
	var id := "base.map_item.talisman_bifengfu"
	for panel in [ui.ally_panel, ui.enemy_panel]:
		clear_hits(ui)
		var target: PartyMemberState = panel.members[0]
		var card: PartyMemberCard = panel.cards[0]
		target.temporary_effects[id] = {"talisman":true, "family":id, "name":"避锋符", "kind":"avoid_attack", "charges":2, "until":sim.state.time_usec+10000000}
		for remaining in [1,0]:
			check(sim.talismans.block(target, sim.state.time_usec), "guard actually spent a charge")
			game.presentation_events.emit(sim.drain_events())
			check(target.temporary_effects.get(id,{}).get("charges",0) == remaining, "charge count after block")
			var hit: HitFeedback = card.hit_effects.back()
			var label: Label = hit._numbers.get_child(0)
			check(label.text == "miss" and label.get_child_count() == 1 and label.get_child(0) is HitFeedback.BifengMoons, "one moon pair on the original miss label")
			check(not hit.show_slash and hit.impact_sprite == null and hit.element_impact == null, "block has no attack animation")
		check(not target.temporary_effects.has(id) and not sim.talismans.block(target, sim.state.time_usec), "spent guard is gone")
		check(card.hit_effects.size() == 2, "one popup per block")
		var dx := card.hit_effects[1]._numbers.position.x - card.hit_effects[0]._numbers.position.x
		check(absf(dx) >= 120, "simultaneous moon pairs leave room for each other")
	check(sounds.size() == 4 and sounds.count("talisman_block") == 4, "one dedicated guard sound per block, no hit sound")
	clear_hits(ui)

func check_resource_numbers(game: GameManager, ui: Control) -> void:
	clear_hits(ui)
	for side in 2:
		var target: PartyMemberState = game.enemies[0] if side == 0 else game.party[0]
		var source: PartyMemberState = game.party[0] if side == 0 else game.enemies[0]
		var card: PartyMemberCard = ui.enemy_panel.cards[0] if side == 0 else ui.ally_panel.cards[0]
		var hit := actual_hit(game, ui, side, 50, 0, 0, 18)
		target.spirit = 20
		target.stamina = 20
		game.simulation.cultivation.resource_tick(target, "枯脉", {}, 6, source, 0)
		game.presentation_events.emit(game.simulation.drain_events())
		card.show_drain("spirit", 0)
		check(card.hit_effects.size() == 3, "one HP, one spirit and one stamina loss on victim only")
		if card.hit_effects.size() != 3: continue
		for index in [1, 2]:
			var effect := card.hit_effects[index]
			effect.set_process(false)
			var key: String = ["hp","spirit","stamina"][index]
			check(not effect.show_slash and effect.damage_labels.has(key), "silent drain without slash: " + key)
			if not effect.damage_labels.has(key): continue
			var label: Label = effect.damage_labels[key]
			check(label.text == "-" + EffectSystem.number_text(20 - target.get(key)), "actual loss: " + key)
	await settle()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		var portrait: Control = ui.ally_panel.cards[0].portrait
		var center := portrait.get_global_transform_with_canvas() * (portrait.size * 0.5)
		shot.get_region(Rect2i(Vector2i(center)-Vector2i(242,211),Vector2i(484,422))).save_png(OUT + "/resource-numbers-20261212.png")

func check_badge_clearance(ui: Control) -> void:
	for panel in [ui.ally_panel, ui.enemy_panel]:
		var card: PartyMemberCard = panel.cards[0]
		var badge := card.armor_badge.get_global_rect()
		var sides := {}
		for seed_no in range(1, 41):
			clear_hits(ui)
			card._number_layout.rng.seed = seed_no
			var hit := card.show_hit(20, 0, 0, false, true)
			card.place_loss(hit)
			var box := hit.number_bounds()
			sides[box.get_center().x > hit.size.x * 0.5] = true
			var path := hit.get_global_transform() * box.expand(box.end + HitFeedback.NumberLayout.FALL)
			check(not path.intersects(badge), "fall path avoids armor badge on either portrait")
		check(sides.size() == 2, "both arcs still available")
	clear_hits(ui)

func check_side_numbers(ui: Control) -> void:
	clear_hits(ui)
	var enemy: PartyMemberCard = ui.enemy_panel.cards[0]
	var target: String = ui.enemy_panel.members[0].id
	var spell := {"side":0, "target_id":target, "item_id":"base.spell.fire_03", "at_usec":0, "record_action_id":1}
	var events: Array[Dictionary] = [
		spell.merged({"kind":"damage", "value":12.0}),
		spell.merged({"kind":"spell_impact"}),
		{"kind":"damage", "side":0, "target_id":target, "value":7.0, "derived_effect":CultivationLibrary.THUNDER_STRIKE},
		{"kind":"damage", "side":0, "target_id":target, "value":3.0, "derived_effect":CultivationLibrary.THUNDER_CHAIN},
		{"kind":"resource_drained", "target_id":target, "resource":"spirit", "value":6.0},
	]
	ui._present_events(events)
	var occupied: Array[Rect2] = []
	var left := 0
	for hit in enemy.hit_effects:
		var box := hit.number_bounds()
		var offset := box.get_center().x / enemy.portrait.size.x - 0.5
		check(absf(offset) > 0.25, "enemy spell, follow-up and drain stay off the face")
		if offset < 0: left += 1
		for other in occupied:
			check(not box.intersects(other), "concurrent enemy losses remain separate")
		occupied.append(box)
	check(occupied.size() == 4 and left == 2, "four losses share the two enemy arcs")
	clear_hits(ui)
	var card: PartyMemberCard = ui.ally_panel.cards[0]
	card.show_hit(10.0, 0.0, 0.0, false, true)
	card.show_drain("spirit", 6.0)
	card.show_miss()
	var effects := card.hit_effects
	check(effects[0].slot_index == 2 and effects[1].slot_index == 1, "hit and accompanying drain leave the spell center clear")
	check(effects[2].slot_index == 0, "third event uses the remaining column")
	effects[1].queue_free()
	card.show_hit(7.0)
	check(card.hit_effects.back().slot_index == 1, "reuse the free column, not a live number")
	clear_hits(ui)
	card.show_hit(8.0)
	check(card.hit_effects[0].slot_index == 0, "ally default slot remains centered")

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.get_node("GameSettings").apply_values({"background_pause":false, "background_mute":false})
	root.content_scale_size = Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var scene = load("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.use_saved_loadout = true
	game.loadout_save_path = ""
	game.enemy_id = "base.enemy.taibeishiling"
	var ui = scene.get_node("MainUI")
	ui.defer_battle_music = true
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	await settle()
	check(game.startup_error.is_empty(), "actual battle scene starts")
	if not game.startup_error.is_empty(): quit(1); return
	for side in 2:
		for pools in [Vector3(50,0,0), Vector3(50,30,0), Vector3(50,0,30), Vector3(50,3.5,2.5), Vector3(3,0,0)]:
			clear_hits(ui)
			actual_hit(game,ui,side,pools.x,pools.y,pools.z,20)
			await settle()
	for resolution in [Vector2i(1920,1080), Vector2i(2560,1440)]:
		root.size = resolution
		clear_hits(ui)
		await settle()
		check_badge_clearance(ui)
		for side in 2:
			var effect := actual_hit(game,ui,side,50,3.5,2.5,20)
			await settle()
			var labels: Array = effect.damage_labels.values()
			for i in labels.size():
				for j in range(i+1,labels.size()):
					check(not labels[i].get_global_rect().intersects(labels[j].get_global_rect()), "split hit labels do not overlap")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUT + "/split-%d.png" % resolution.x)
	var first: HitFeedback = ui.enemy_panel.cards[0].hit_effects.back()
	var origin := first._numbers.position
	first._process(0.4)
	check(first._numbers.position.y > origin.y and first._numbers.modulate.a < 1, "all numbers move and fade together")
	first._process(0.5)
	check(first.is_queued_for_deletion(), "feedback cleans up after original lifetime")
	clear_hits(ui)
	for side in 2:
		var split := actual_hit(game,ui,side,50,3.5,2.5,20,true)
		var attached := actual_hit(game,ui,side,50,0,0,5)
		await settle()
		check(split.damage_labels.size()==3, "a critical loss can span three pools")
		check(not split.number_bounds().intersects(attached.number_bounds()), "three critical rows leave room for the attached loss")
		check(split._numbers.get_global_rect().position.y >= 0, "critical rows stay on screen")
	var zero := HitFeedback.new()
	root.add_child(zero)
	zero.configure(0)
	check(zero.damage_labels.size() == 1 and zero.damage_label.text == "-0", "all-zero hit retains existing feedback")
	zero.queue_free()
	await check_resource_numbers(game, ui)
	check_side_numbers(ui)
	clear_hits(ui)
	check_break_audio(game, ui)
	clear_hits(ui)
	await check_misses(game, ui)
	check_bifeng(game, ui)
	scene.queue_free()
	await settle()
	print("DEFENSE HIT FEEDBACK: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
