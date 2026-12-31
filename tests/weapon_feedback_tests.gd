extends SceneTree

var checks := 0
var heard: Array[String] = []
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	assert(ok, message)
func settle() -> void:
	for i in 5: await process_frame
func capture(label: String) -> void:
	await settle()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/weapon-feedback-" + label + ".png")

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920,1080)
	var scene = preload("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.use_saved_loadout = false
	root.add_child(scene)
	game.set_process(false)
	check(game.startup_error.is_empty(), "real battle startup")
	var created := MapLoadoutStore.create_state(game.registry, game.registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "register current map item catalog")
	var ui = scene.get_node("MainUI")
	var bag: InventoryView = ui.ally_panel.bags[0]
	for board in ui.ally_panel.bags + ui.enemy_panel.bags: board.set_process(false)
	game.companions.clear()
	game.enemy_companions.clear()
	var owner: PartyMemberState = game.party[0]
	owner.inventory = InventoryState.new(game.registry, Vector2i(3,3))
	check(owner.inventory.add_item("test.hammer", "base.map_item.short_iron_hammer", Vector2i.ZERO), "hammer fixture")
	owner.definition.max_stamina = 500
	owner.definition.max_hp = 10000
	game.enemies[0].definition.max_hp = 10000
	game.restart()
	game.start_battle()
	await settle()
	bag = ui.ally_panel.bags[0]
	for board in ui.ally_panel.bags + ui.enemy_panel.bags: board.set_process(false)
	var sim: BattleSimulation = game.simulation
	check(sim.state.phase == GameState.Phase.BATTLE, "battle starts")
	check_thunder_mix(ui.game_audio)
	check_contact_pitch(ui.game_audio)
	check_critical_mix(game.registry, ui.game_audio)
	ui.game_audio.sound_played.connect(func(kind: String): heard.append(kind))
	var cue_lengths := {"pierce": 0.140, "chase_pierce": 0.108, "throwable": 0.175}
	for cue in cue_lengths:
		var stab := ui.game_audio.players[cue].stream as AudioStreamWAV
		var seconds: float = cue_lengths[cue]
		check(stab != null and stab.stereo and stab.mix_rate == 44100 and stab.format == AudioStreamWAV.FORMAT_16_BITS, "contact PCM: " + cue)
		check(stab.loop_mode == AudioStreamWAV.LOOP_DISABLED and absf(stab.get_length() - seconds) < 0.0001, "contact duration: " + cue)
	for kind in ["pierce","throwable","blunt","magic","bow","whip"]:
		check(ui.game_audio.players[kind].stream.get_length() > 0, "audio decodes: " + kind)
	for row in [["base.map_item.hunting_bow","pierce"],["base.map_item.short_iron_hammer","blunt"],["base.map_item.t01_0111","throwable"],["base.map_item.qingshi_short_sword","hit"]]:
		check(GameAudio.impact_kind({"item_id":row[0],"damage_type":"穿刺"},game.registry) == row[1], "routing " + row[0])
	check(GameAudio.impact_kind({"damage_type":"法术型"},game.registry) == "magic", "magic damage routing")
	# Real activation produces the afterimage even if its hit is subsequently dodged.
	sim.drain_events()
	sim.t01.activate("test.hammer", 0)
	game.presentation_events.emit(sim.drain_events())
	bag._process(0)
	check(bag._weapon_feedback.has("test.hammer") and not bag._pulses.has("test.hammer"), "weapon replaces old white pulse")
	var fx = bag._weapon_feedback["test.hammer"]
	var base_rect: Rect2 = bag._artworks["test.hammer"].get_rect()
	check(fx.ghost.modulate.a == 0.5 and fx.ghost.scale == Vector2.ONE, "starts at full size, half alpha")
	await capture("success-start")
	bag._process(0.4)
	check(fx.ghost.scale == Vector2(1.5,1.5) and fx.ghost.modulate.a == 0.25, "halfway scale and opacity")
	check(bag._artworks["test.hammer"].get_rect().is_equal_approx(base_rect), "weapon itself stays fixed")
	await capture("success-half")
	bag._process(0.399)
	check(fx.ghost.scale.x > 1.99 and fx.ghost.modulate.a < 0.001, "finishes near double size and transparent")
	bag._process(0.002)
	check(bag._weapon_feedback.is_empty() and sim.state.time_usec == 0, "0.8 presentation seconds; no simulation advancement")
	# Ordinary exhausted CD is one discrete failure, with no hit/activation or payment.
	sim.drain_events()
	owner.stamina = 0
	sim.timeline.timers["test.hammer"].cd = 0.0
	sim.timeline.wake(0)
	var failed := sim.drain_events()
	check(failed.filter(func(e): return e.kind == "item_activation_failed").size() == 1, "insufficient resource failure once")
	check(not failed.any(func(e): return e.kind in ["item_activated","damage"]), "no false activation or hit")
	check(owner.stamina == 0 and sim.timeline.timers["test.hammer"].cd > 0, "failed cycle mechanics unchanged")
	heard.clear()
	game.presentation_events.emit(failed)
	bag._process(0)
	check(heard.is_empty(), "failure is silent")
	fx = bag._weapon_feedback["test.hammer"]
	check(fx.failed and not fx.ghost.visible, "failure selects red rim instead of ghost")
	bag._process(0.0666667)
	check(bag._artworks["test.hammer"].position.x > base_rect.position.x, "shake right")
	await capture("failed")
	check(is_equal_approx(fx.rim.border_color.a,0.5), "red rim is half transparent")
	bag._process(0.1333333)
	check(bag._artworks["test.hammer"].position.x < base_rect.position.x, "shake left")
	sim.timeline.wake(0)
	check(not sim.drain_events().any(func(e): return e.kind == "item_activation_failed"), "no frame polling duplicates")
	bag._process(0.61)
	check(bag._weapon_feedback.is_empty() and bag._artworks["test.hammer"].get_rect().is_equal_approx(base_rect), "failure ends and original position restored")
	# Next-round blocking and paralysis emit the same explicit failed-cycle event.
	owner.stamina = 500
	check(sim.timeline.block_next_round("test.hammer",0), "block token")
	sim.timeline.timers["test.hammer"].cd = 0.0
	sim.timeline.wake(0)
	check(sim.drain_events().any(func(e): return e.kind == "item_activation_failed" and e.reason == "round_blocked"), "blocked cycle feedback")
	owner.paralyzed_until = 1000000
	sim.timeline.timers["test.hammer"].cd = 0.0
	sim.timeline.event({"id":"test.hammer","token":sim.timeline.timers["test.hammer"].token},0)
	check(sim.drain_events().any(func(e): return e.kind == "item_activation_failed" and e.reason == "paralyzed"), "paralysis feedback")
	owner.paralyzed_until = 0
	# Multiple packets from one physical hit play one correctly classified impact.
	var source := {"item_id":"base.map_item.hunting_bow","instance_id":"test.bow","owner_id":owner.id,"side":0}
	sim.t01.damage(owner, game.enemies[0], 3, "法术型", "base.element.none", 0, source, true, {})
	sim.t01.damage(owner, game.enemies[0], 3, "穿刺", "base.element.none", 0, source, true, {})
	heard.clear()
	game.presentation_events.emit(sim.drain_events())
	check(heard == ["bow"], "one arrow impact even when attached damage arrives first")
	var impacts: Array[HitFeedback] = ui.enemy_panel.cards[0].hit_effects
	var first := impacts[-2]
	var second := impacts[-1]
	check(first.impact_sprite != null and second.impact_sprite == null, "one piercing sprite for both damage packets")
	check(not first.show_slash and not second.show_slash, "no old flash under piercing packets")
	check(first.slot_index != second.slot_index and first.damage_label != null and second.damage_label != null, "both losses remain visible")
	check(first.impact_sprite.texture == HitFeedback.PIERCE_SHEET and first.impact_sprite.position == first.size * 0.5, "production atlas centered")
	for i in 7:
		first._process(i / 30.0 + 0.00001 - first.elapsed)
		check(first.impact_sprite.frame == i and first.impact_sprite.visible, "pierce cel %d" % i)
	first._process(HitFeedback.SLASH_DURATION - first.elapsed)
	check(not first.impact_sprite.visible and not first.is_queued_for_deletion(), "pierce finishes before number")
	for hit in impacts: hit.queue_free()
	sim.t01.damage(owner, game.enemies[0], 3, "法术型", "base.element.fire", 0, source, true, {})
	var critical_source := source.merged({"critical":true,"primary":true})
	sim.t01.damage(owner, game.enemies[0], 6, "穿刺", "base.element.none", 0, critical_source, true, {})
	heard.clear()
	game.presentation_events.emit(sim.drain_events())
	impacts = ui.enemy_panel.cards[0].hit_effects
	check(heard == ["bow","critical"], "one accent even when the attached hit arrives first")
	check(impacts[-2].damage_label.get_theme_font_size("font_size") == 30 and impacts[-1].damage_label.get_theme_font_size("font_size") == 45, "only the critical damage is enlarged by 50%")
	check(not impacts[-2].number_bounds().intersects(impacts[-1].number_bounds()), "critical and attached numbers stay apart")
	var enemy_card: PartyMemberCard = ui.enemy_panel.cards[0]
	var arrow := impacts[-2]
	var number := impacts[-1]
	arrow._process(0.02)
	check(arrow._recoil != null and number._recoil == null, "the first hit carries the only recoil")
	var shift: Vector2 = enemy_card.portrait.material.get_shader_parameter("offset_uv")
	check(shift.length() > 0.044 and shift.normalized().dot(Vector2.RIGHT.rotated(arrow.impact_sprite.rotation)) > 0.999, "critical pierce follows the arrow even with an earlier attachment")
	arrow._process(0.03)
	number._process(0.05)
	check(arrow._numbers.scale == Vector2.ONE and number._numbers.scale.is_equal_approx(Vector2.ONE * 1.2), "only critical digits and mark pop together")
	number._process(0.08)
	arrow._process(0.08)
	check(number._numbers.scale == Vector2.ONE and enemy_card.portrait.material == null, "pierce and pulse return to rest")
	var reverse := {"item_id":"base.map_item.hunting_bow","instance_id":"test.reverse"}
	sim.t01.damage(game.enemies[0],owner,3,"穿刺","base.element.none",0,reverse,true,{})
	game.presentation_events.emit(sim.drain_events())
	var incoming: HitFeedback = ui.ally_panel.cards[0].hit_effects.back()
	check(incoming.impact_sprite != null and cos(incoming.impact_sprite.rotation) < 0 and incoming.slot_index == 2, "enemy thrust from the right")
	for row in [["base.map_item.t01_0111","穿刺","throwable",HitFeedback.PIERCE_SHEET],
			["base.map_item.short_iron_hammer","钝击","blunt",HitFeedback.BLUNT_SHEET],
			["base.spell.metal_01","法术型","magic",null]]:
		source.item_id = row[0]
		sim.t01.damage(owner,game.enemies[0],3,row[1],"base.element.none",0,source,true,{})
		heard.clear()
		game.presentation_events.emit(sim.drain_events())
		check(heard == [row[2]], "actual impact dispatch " + row[2])
		var fx_hit: HitFeedback = ui.enemy_panel.cards[0].hit_effects.back()
		var sheet := fx_hit.impact_sprite.texture if fx_hit.impact_sprite != null else null
		check(sheet == row[3], "correct impact sheet for " + row[0])
	# Slash: mixed packets share an arc. Keep the second number and mirror enemy arcs.
	var blade := {"item_id":"base.map_item.qingshi_short_sword","instance_id":"test.sword"}
	for effect in ui.enemy_panel.cards[0].hit_effects:
		if is_instance_valid(effect): effect.queue_free()
	sim.t01.damage(owner,game.enemies[0],2,"法术型","base.element.fire",0,blade,true,{})
	sim.t01.damage(owner,game.enemies[0],4,"斩击","base.element.none",0,blade,true,{})
	heard.clear()
	game.presentation_events.emit(sim.drain_events())
	impacts = ui.enemy_panel.cards[0].hit_effects
	check(impacts.size() == 2 and heard == ["hit"], "two losses, one slash sound")
	var cut := impacts[0]
	check(cut.impact_sprite.texture == HitFeedback.SLASH_SHEET and not cut.show_slash, "slash sheet replaces diagonal flash")
	check(cut.slot_index == 2 and impacts[1].slot_index == 1, "slash leaves center clear")
	check(impacts[1].impact_sprite == null and not impacts[1].show_slash, "attached damage has no duplicate visual")
	check(not cut.impact_sprite.flip_h and is_equal_approx(cut.impact_sprite.rotation,deg_to_rad(-13.0)), "approved slash orientation")
	for i in 7:
		cut._process(i / 30.0 + 0.00001 - cut.elapsed)
		check(cut.impact_sprite.visible and cut.impact_sprite.frame == i, "slash cel %d" % i)
	cut._process(HitFeedback.SLASH_DURATION - cut.elapsed)
	check(not cut.impact_sprite.visible and not cut.is_queued_for_deletion(), "slash ends before number")
	sim.t01.damage(owner,game.enemies[0],4,"斩击","base.element.none",0,blade.merged({"critical":true,"primary":true}),true,{})
	game.presentation_events.emit(sim.drain_events())
	var strong_cut: HitFeedback = enemy_card.hit_effects.back()
	strong_cut._process(0.05)
	var roll: float = enemy_card.portrait.material.get_shader_parameter("roll")
	var start_y := strong_cut._numbers.position.y
	strong_cut._process(1.0 / 60.0)
	check(roll > 0.119 and is_equal_approx(roll,enemy_card.portrait.material.get_shader_parameter("roll")), "critical slash holds its stronger turn for one frame")
	check(strong_cut.impact_sprite.frame == 1 and strong_cut._numbers.position.y > start_y, "the blade stops but not the digits")
	strong_cut._process(1.0 / 60.0)
	check(strong_cut.impact_sprite.frame == 2, "the blade resumes")
	strong_cut._process(0.22)
	check(enemy_card.portrait.material == null, "the enemy returns to the original material")
	var dart := {"item_id":"base.map_item.t01_0112","instance_id":"test.dart"}
	sim.t01.damage(game.enemies[0],owner,3,"斩击","base.element.none",0,dart,true,{})
	heard.clear()
	game.presentation_events.emit(sim.drain_events())
	var mirrored: HitFeedback = ui.ally_panel.cards[0].hit_effects.back()
	check(mirrored.impact_sprite.texture == HitFeedback.SLASH_SHEET and heard == ["throwable"], "cutting throwable retains audio")
	check(mirrored.impact_sprite.flip_h and is_equal_approx(mirrored.impact_sprite.rotation,deg_to_rad(13.0)) and mirrored.slot_index == 1, "mirrored slash and number")
	# Blunt hits pin the base of the stroke below the cell midpoint.
	for effect in ui.enemy_panel.cards[0].hit_effects + ui.ally_panel.cards[0].hit_effects:
		if is_instance_valid(effect): effect.queue_free()
	var hammer := {"item_id":"base.map_item.short_iron_hammer","instance_id":"test.hammer"}
	sim.t01.damage(owner,game.enemies[0],2,"法术型","base.element.fire",0,hammer,true,{})
	sim.t01.damage(owner,game.enemies[0],6,"钝击","base.element.none",0,hammer,true,{})
	heard.clear()
	game.presentation_events.emit(sim.drain_events())
	impacts = ui.enemy_panel.cards[0].hit_effects
	check(impacts.size() == 2 and heard == ["blunt"], "two losses, one blunt cue")
	var slam := impacts[0]
	var sprite := slam.impact_sprite
	check(sprite.texture == HitFeedback.BLUNT_SHEET and not slam.show_slash, "blunt replaces old flash")
	check(not sprite.flip_h and sprite.rotation == 0 and sprite.offset == Vector2(0,-128), "blunt v2 orientation and pin")
	check(sprite.position == slam.size * 0.5 and is_equal_approx(sprite.scale.x * 364.0,slam.size.x * 0.47), "approved blunt scale and position")
	check(slam.slot_index == 2 and impacts[1].slot_index == 1, "blunt contact remains clear")
	check(impacts[1].impact_sprite == null and not impacts[1].show_slash, "no second impact for attached damage")
	for i in 7:
		slam._process((i + int(i > 1)) / 30.0 + 0.00001 - slam.elapsed)
		check(sprite.visible and sprite.frame == i, "blunt cel %d" % i)
		if i == 1:
			slam._process(2.0 / 60.0)
			check(sprite.frame == 1, "normal hammer holds its second cel two extra frames")
	slam._process(HitFeedback.SLASH_DURATION + 2.0 / 60.0 - slam.elapsed)
	check(not sprite.visible and not slam.is_queued_for_deletion(), "blunt ends before number")
	sim.t01.damage(owner,game.enemies[0],6,"钝击","base.element.none",0,hammer.merged({"critical":true,"primary":true}),true,{})
	game.presentation_events.emit(sim.drain_events())
	var heavy: HitFeedback = enemy_card.hit_effects.back()
	for tick in range(1,18):
		heavy._process(tick / 60.0 - heavy.elapsed)
		var cel: int = heavy.impact_sprite.frame if heavy.impact_sprite.visible else -1
		check(cel == [0,1,1,1,1,1,2,2,3,3,4,4,5,5,6,6,-1][tick-1], "critical hammer holds three extra frames without skipping cells")
		if tick == 4:
			var press: Vector2 = enemy_card.portrait.material.get_shader_parameter("offset_uv")
			check(press.y > 0.041 and press.y < 0.043, "critical hammer presses the portrait 20% further")
	var ball := {"item_id":"base.map_item.t01_0113","instance_id":"test.ball"}
	sim.t01.damage(game.enemies[0],owner,3,"钝击","base.element.none",0,ball,true,{})
	heard.clear()
	game.presentation_events.emit(sim.drain_events())
	var thrown: HitFeedback = ui.ally_panel.cards[0].hit_effects.back()
	check(thrown.impact_sprite.texture == HitFeedback.BLUNT_SHEET and heard == ["throwable"], "blunt throwable retains audio")
	check(thrown.impact_sprite.flip_h and thrown.impact_sprite.offset == sprite.offset and thrown.slot_index == 1, "mirrored blunt preserves pin and swaps number side")
	# The source determines the element, even when attached damage settles first.
	check(cut.element_impact == null and slam.element_impact == null, "a fire packet alone grants no affinity")
	for effect in ui.enemy_panel.cards[0].hit_effects:
		if is_instance_valid(effect): effect.queue_free()
	var spear := {"item_id":"base.map_item.t01_0054","instance_id":"test.spear"}
	sim.t01.damage(owner,game.enemies[0],2,"法术型","base.element.water",0,spear,true,{})
	sim.t01.damage(owner,game.enemies[0],3,"穿刺","base.element.fire",0,spear,true,{})
	heard.clear()
	game.presentation_events.emit(sim.drain_events())
	impacts = ui.enemy_panel.cards[0].hit_effects
	check(impacts.size()==2 and heard==["pierce"], "one thrust sound, both losses")
	var thrust := impacts[0]
	check(thrust.element_impact.element=="base.element.fire" and thrust.element_impact.auxiliary, "confirmed fire source")
	check(thrust.impact_sprite.texture==HitFeedback.PIERCE_SHEET and thrust.element_impact.get_index()<thrust.impact_sprite.get_index(), "flames under thrust")
	check(impacts[1].element_impact==null and not impacts[1].show_slash, "no second set of sparks")
	thrust._process(0.23)
	check(not thrust.impact_sprite.visible and thrust.element_impact.visible, "embers outlast spear")
	thrust._process(0.07)
	check(not thrust.element_impact.visible and thrust.damage_label.visible, "embers finish before label")
	var sand := {"item_id":"base.map_item.t01_0115","instance_id":"test.sand"}
	sim.t01.damage(game.enemies[0],owner,3,"法术型","base.element.fire",0,sand,true,{})
	heard.clear()
	game.presentation_events.emit(sim.drain_events())
	var grain: HitFeedback = ui.ally_panel.cards[0].hit_effects.back()
	check(grain.element_impact.element=="base.element.fire" and not grain.element_impact.auxiliary, "standalone fire")
	check(not grain.show_slash and grain.impact_sprite==null and heard==["throwable"], "no duplicate flash or sound")
	check(grain.element_impact.scale.x < 0, "reverse fire is mirrored")
	check(HitFeedback.ElementImpact.for_item(game.registry.get_item("base.map_item.t01_0043"))=="", "unassigned thunder spear stays physical")
	check(HitFeedback.ElementImpact.for_item(game.registry.get_item("base.spell.fire_01"))=="", "spell excluded")
	check_element_combinations(ui.enemy_panel.cards[0])
	check_water_fire_slash(game, ui)
	check_ordinary_magic(game, ui)
	check_bow_whip(game, ui)
	check_moon_slash(game, ui)
	# Miss and UI reset must not produce failure/lingering effects.
	sim._definitions["test.hammer"].combat.hit_chance = -100.0
	sim.t01.activate("test.hammer",0)
	var missed := sim.drain_events()
	check(missed.any(func(e): return e.kind == "miss") and not missed.any(func(e): return e.kind == "item_activation_failed"), "miss is not failure")
	heard.clear()
	game.presentation_events.emit(missed)
	check(heard.is_empty() and not bag._weapon_feedback["test.hammer"].failed, "miss has activation ghost but no hit sound")
	var miss: HitFeedback = ui.enemy_panel.cards[0].hit_effects.back()
	check(miss.impact_sprite == null and miss.element_impact == null and not miss.show_slash, "no impact animation on miss")
	bag.show_cooldown_badges = false
	check(bag._weapon_feedback.is_empty(), "review removes effect")
	bag.show_cooldown_badges = true
	game.presentation_events.emit(missed)
	game.restart()
	check(bag._weapon_feedback.is_empty(), "restart removes effect")
	scene.queue_free()
	await settle()
	await check_chase_and_pause()
	print("PASS: ", checks, " weapon audio/effect checks; static renders, no mouse or saves")
	quit()

func check_chase_and_pause() -> void:
	var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	var ui = scene.get_node("MainUI")
	game.use_saved_loadout = false
	game.preview_spell_id = "base.spell.wind_06"
	game.enemy_id = "base.enemy.shilianmukui"
	root.add_child(scene)
	game.set_process(false)
	ui.set_process(false)
	var hero := game.party[0]
	hero.inventory = InventoryState.new(game.registry, hero.board.grid_size)
	check(hero.inventory.add_item("preview.spell", game.preview_spell_id, Vector2i.ZERO), "prepare chase")
	check(hero.inventory.add_item("preview.weapon", "base.map_item.t01_0006", Vector2i(0,1)), "equip spear")
	for fps in [30, 60]:
		game.restart()
		game.start_battle()
		game.set_speed(1)
		var sim := game.simulation
		sim.timeline.set_mode("preview.weapon", false)
		sim.timeline.set_all(game.enemies[0], false)
		sim.t01.forced_rolls.assign([0.0, 0.9, 0.0])
		await settle()
		game._process(11.0)
		game.set_speed(2)
		var card: PartyMemberCard = ui.enemy_panel.cards[0]
		check(sim.timeline.request("preview.weapon"), "release prepared spear")
		game._process(0.0)
		var hit := card.hit_effects[0]
		hit.set_process(false)
		hit._process(0.0)
		var dt: float = 1.0 / fps
		var axis := Vector2.RIGHT.rotated(hit.impact_sprite.rotation)
		check(card.portrait.material != null, "2x pierce keeps a forward pose at %d fps" % fps)
		var shift: Vector2 = card.portrait.material.get_shader_parameter("offset_uv")
		check(shift.dot(axis) > 0.036 and hit.impact_sprite.frame == 1, "full extension and painted strike coincide")
		var pos := hit._numbers.position
		var cel := hit.impact_sprite.frame
		game.pause_battle()
		hit._process(1.0)
		check(not hit.is_queued_for_deletion() and hit._numbers.position == pos and hit.impact_sprite.frame == cel, "pause outlasts floater lifetime")
		check(card.portrait.material.get_shader_parameter("offset_uv") == shift, "pause holds the same pose")
		game.toggle_pause()
		await process_frame
		game._process(dt)
		hit._process(dt)
		var back: Vector2 = card.portrait.material.get_shader_parameter("offset_uv") if card.portrait.material != null else Vector2.ZERO
		check(back.dot(axis) <= 0.0, "portrait releases between fast hits")
		game._process((hit.chase_at_usec + 108_000 - sim.clock.time_usec) / 2_000_000.0)
		check(card.hit_effects.size() == 1, "no early follow-up")
		await process_frame
		game._process(0.001)
		hit._process(dt)
		check(card.hit_effects.size() == 2 and card.hit_effects[1].chase_at_usec == hit.chase_at_usec + 110_000, "follow-up remains on time")
		check(card.portrait.material.get_shader_parameter("offset_uv").dot(axis) > 0.036, "second hit pushes again")
		check(not hit.impact_sprite.visible and hit._numbers.position.y > pos.y, "opener clears and numbers resume")
	scene.queue_free()
	await settle()

func check_bow_whip(game: GameManager, ui: Node) -> void:
	for row in [["hunting_bow","穿刺","bow","chase_pierce"], ["t01_0009","钝击","whip","chase_blunt"]]:
		var item_id: String = "base.map_item." + row[0]
		var source := {"item_id":item_id,"instance_id":"test.contact","owner_id":game.party[0].id,"side":0}
		var sim := game.simulation
		sim.drain_events()
		sim.t01.damage(game.party[0],game.enemies[0],1,row[1],"base.element.none",0,source,true,{})
		var events := sim.drain_events()
		heard.clear()
		game.presentation_events.emit(events)
		check(heard == [row[2]], "ordinary weapon cue " + item_id)
		for event in events: event.rapid_followup = true
		heard.clear()
		game.presentation_events.emit(events)
		check(heard == [row[3]], "follow-up keeps short cue " + item_id)
		for blocked in [false,true]:
			heard.clear()
			var misses: Array[Dictionary] = [{"kind":"miss","target_id":game.enemies[0].id,"item_id":item_id,"talisman_blocked":blocked}]
			ui._present_events(misses)
			check(heard == (["talisman_block"] if blocked else []), "only a real block plays its own cue " + item_id)

func check_moon_slash(game: GameManager, ui: Node) -> void:
	var audio: GameAudio = ui.game_audio
	audio.stop_all()
	var hit := {"kind":"damage", "trait_id":HitFeedback.MOON_SLASH, "side":0,
		"owner_id":"test.ali", "target_id":game.enemies[0].id, "at_usec":5000000,
		"damage_type":"斩击", "element":"base.element.none", "value":0.0, "armor_absorbed":5.0}
	var contacts: Array[Dictionary] = [hit, hit.merged({"value":1.0, "armor_absorbed":0.0}, true)]
	heard.clear()
	ui._present_events(contacts)
	var voice: AudioStreamPlayer = audio.players[HitFeedback.MOON_SLASH]
	check(heard == [HitFeedback.MOON_SLASH] and voice.playing and not audio.players.hit.playing, "one moon sound across packets, no weapon slash")
	check(voice.volume_db == -8 and voice.pitch_scale == 1.0 and absf(voice.stream.get_length() - 0.392) < 0.0001, "unpitched moon master")
	heard.clear()
	var misses: Array[Dictionary] = [hit.merged({"kind":"miss"}, true)]
	ui._present_events(misses)
	check(heard.is_empty(), "no moon slash on miss")

func check_contact_pitch(audio: GameAudio) -> void:
	audio._hit_rng.seed = 6407
	for kind in ["hit", "pierce", "blunt", "bow", "whip"]:
		audio.stop_all()
		audio.play(kind)
		var first: AudioStreamPlayer = audio.players[kind]
		var pitch := first.pitch_scale
		audio.play(kind)
		var second: AudioStreamPlayer = audio._voices[kind].back()
		check(first != second and first.pitch_scale == pitch and pitch != second.pitch_scale, "independent overlapping pitch " + kind)
		check(pitch >= 0.96 and pitch <= 1.04 and second.pitch_scale >= 0.96 and second.pitch_scale <= 1.04, "pitch range " + kind)
	for kind in ["chase_hit", "chase_pierce", "chase_blunt", "throwable", "magic", GameAudio.THUNDER, "wolf_claw"]:
		audio.play(kind)
		check(audio.players[kind].pitch_scale == 1.0, "fixed pitch " + kind)
	audio.stop_all()

func check_critical_mix(registry: ContentRegistry, audio: GameAudio) -> void:
	for row in [["qingshi_short_sword", "critical_slash", -8], ["short_iron_hammer", "critical", -5],
			["hunting_bow", "critical", -8], ["t01_0009", "critical", -8], ["t01_0006", "critical", -5]]:
		audio.stop_all()
		var weapon := registry.get_item("base.map_item." + row[0])
		audio.play_battle_hit({}, weapon, false, true)
		check(audio.players[row[1]].playing and audio.players[row[1]].volume_db == row[2], "critical accent for " + row[0])
		audio.stop_all()
		audio.play_battle_hit({}, weapon, true, true)
		check(audio.players.critical.volume_db == -11, "short accent on chase")
		audio.play_battle_hit({}, weapon, true, true, true)
		check(audio._voices.critical.back().volume_db == -14 and audio.players.critical.volume_db == -11, "break lowers only the new voice")
	audio.stop_all()

func check_thunder_mix(audio: GameAudio) -> void:
	for kind in ["hit", "pierce"]:
		for thunder_first in [false, true]:
			audio.stop_all()
			audio.play(GameAudio.THUNDER if thunder_first else kind)
			check(audio.players[kind].volume_db == -8 and audio.players[GameAudio.THUNDER].volume_db == -8, "isolated attack at baseline")
			audio.play(kind if thunder_first else GameAudio.THUNDER)
			check(audio.players[kind].volume_db == -11 and audio.players[GameAudio.THUNDER].volume_db == -6, "overlap in either order")
			audio.play("blunt")
			audio.play("chase_pierce")
			check(audio.players.blunt.volume_db == -8 and audio.players.chase_pierce.volume_db == -8, "secondary cues unaffected")
	audio.stop_all()
	audio.play("hit")
	audio.players.hit.seek(0.35)
	audio.play(GameAudio.THUNDER)
	check(audio.players.hit.volume_db == -8 and audio.players[GameAudio.THUNDER].volume_db == -8, "ignore quiet tails")
	audio.play("hit")
	check(audio.players.hit.volume_db == -8 and audio.players[GameAudio.THUNDER].volume_db == -6, "only the new slash overlaps")
	audio.stop_all()

func check_ordinary_magic(game: GameManager, ui: Control) -> void:
	# The first packet is attached fire, even for an otherwise physical strike.
	for row in [
		["base.map_item.t01_0087", "法术型", "magic"],
		["base.map_item.talisman_chiyanfu", "法术型", "magic"],
		["base.map_item.throwable_shuangxizhu", "法术型", "throwable"],
		["base.organ.qingfenglingtang_jinfeng", "法术型", "magic"],
		["base.map_item.talisman_guanjiafu", "穿刺", "pierce"],
		["base.organ.yanbilingyuan_lianbizhongchui", "钝击", "ape_slam"],
		["base.organ.shanlang_claw", "斩击", "wolf_claw"],
		["base.organ.cishu_claw", "斩击", "hit"]
	]:
		var enemy: bool = row[0].begins_with("base.organ.")
		var card: PartyMemberCard = (ui.ally_panel if enemy else ui.enemy_panel).cards[0]
		var fire := {"kind":"damage", "item_id":row[0], "instance_id":"test.attached", "at_usec":500000,
			"side":int(enemy), "owner_id":game.enemies[0].id if enemy else game.party[0].id,
			"target_id":game.party[0].id if enemy else game.enemies[0].id,
			"element":"base.element.fire", "damage_type":"法术型", "value":3.0}
		var main := fire.merged({"damage_type":row[1], "element":"base.element.none", "value":12.0}, true)
		var pair: Array[Dictionary] = [fire, main]
		heard.clear()
		ui._present_events(pair)
		var first := card.hit_effects[-2]
		var second := card.hit_effects[-1]
		check(heard == [row[2]], "primary attack sound " + row[0])
		check(first.impact_sprite != null and first.impact_sprite.texture == HitFeedback.IMPACT_SHEETS[row[1]], "primary contact " + row[0])
		check(second.impact_sprite == null and not first.show_slash and not second.show_slash, "one contact, no diagonal flash")
		check(first.damage_label.text == "-3" and second.damage_label.text == "-12", "both amounts retained")
		if row[1] == "法术型":
			var star := first.impact_sprite
			check(star.position == first.size * 0.5 and star.scale.is_equal_approx(Vector2.ONE * (first.size.x / 540.0)), "approved star placement")
			first._process(0.2)
			check(star.visible and star.frame == 6, "last painted cel")
			first._process(0.03)
			check(not star.visible and first.damage_label.visible, "star ends before the number")

func check_water_fire_slash(game: GameManager, ui: Control) -> void:
	var id := "base.map_item.expansion_liangyifenren"
	var item := game.registry.get_item(id)
	var water := {"kind":"damage", "item_id":id, "instance_id":"test.dual", "at_usec":6500000,
		"record_action_id":21, "owner_id":game.party[0].id, "side":0, "target_id":game.enemies[0].id,
		"element":"base.element.water", "primary":true, "damage_type":"斩击", "value":8.0}
	var fire := water.duplicate()
	fire.element = "base.element.fire"
	var pair: Array[Dictionary] = [fire, water]
	check(not HitFeedback.ElementImpact.supports("water_fire_slash"), "paired style is not an eighth element")
	for level in 3:
		check(HitFeedback.ElementImpact.water_fire_slash(EquipmentEnhancement.item(item, level), water, pair), "paired slash at level %d" % level)
	check(not HitFeedback.ElementImpact.water_fire_slash(item, water, [water]), "single component has no pair")
	for field in ["at_usec", "record_action_id", "target_id", "instance_id", "owner_id", "item_id", "damage_type", "primary"]:
		var other := fire.duplicate()
		other.erase(field)
		check(not HitFeedback.ElementImpact.water_fire_slash(item, water, [water, other]), "unrelated fire component excluded by " + field)
	check(not HitFeedback.ElementImpact.water_fire_slash(game.registry.get_item("base.map_item.qingshi_short_sword"), water, pair), "other swords keep their own effects")
	for side in 2:
		for part in pair:
			part.side = side
			part.owner_id = game.party[0].id if side == 0 else game.enemies[0].id
			part.target_id = game.enemies[0].id if side == 0 else game.party[0].id
		heard.clear()
		ui._present_events(pair)
		var card: PartyMemberCard = (ui.enemy_panel if side == 0 else ui.ally_panel).cards[0]
		var cut := card.hit_effects[-2]
		var other := card.hit_effects[-1]
		check(heard == ["hit"] and cut.impact_sprite.texture == HitFeedback.SLASH_SHEET, "one slash and sound")
		check(cut.element_impact.element=="base.element.water" and cut.secondary_impact.element=="base.element.fire", "water and fire under one blade")
		check(cut.element_impact.get_index()<cut.impact_sprite.get_index() and cut.secondary_impact.get_index()<cut.impact_sprite.get_index(), "blade on top")
		check((cut.element_impact.position.x<cut.secondary_impact.position.x)==(side==0), "mirror split offsets")
		check(other.impact_sprite==null and other.element_impact==null and other.secondary_impact==null and other.damage_label!=null, "second amount only")
		cut._process(0.30)
		check(not cut.element_impact.visible and not cut.secondary_impact.visible and cut.damage_label.visible, "both layers finish together")

func check_element_combinations(card: PartyMemberCard) -> void:
	# Exercise the same portrait path without giving any real equipment a new affinity.
	for other in card.hit_effects:
		if is_instance_valid(other): other.queue_free()
	for name in ["metal","wood","water","fire","earth","wind","thunder"]:
		var element: String = "base.element." + name
		check(HitFeedback.ElementImpact.supports(element), "registered " + element)
		for kind: String in HitFeedback.IMPACT_SHEETS:
			card.show_hit(3,0,0,false,true,kind,Vector2(1,-0.5),element)
			var hit: HitFeedback = card.hit_effects.back()
			check(hit.impact_sprite.texture == HitFeedback.IMPACT_SHEETS[kind] and not hit.show_slash, "preserve " + kind)
			check(hit.element_impact.element == element and hit.element_impact.auxiliary, kind + " with " + element)
			hit._process(0.30)
			check(not hit.element_impact.visible and not hit.impact_sprite.visible and hit.damage_label.visible, "clean finish")
			hit.queue_free()
	check(not HitFeedback.ElementImpact.supports("base.element.none"), "neutral has no auxiliary layer")
