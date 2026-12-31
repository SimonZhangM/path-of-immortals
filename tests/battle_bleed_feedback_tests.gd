extends "res://tests/battle_defense_hit_feedback_tests.gd"
## Scheduled status losses on both teams, including mixed-pool fire damage.
const BLEED_OUT := "res://artifacts/battle-bleed-feedback-20261201"

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.get_node("GameSettings").apply_values({"background_pause":false, "background_mute":false})
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BLEED_OUT))
	var scene = preload("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.use_saved_loadout = true
	game.loadout_save_path = ""
	game.enemy_id = "base.enemy.taibeishiling"
	var ui = scene.get_node("MainUI")
	ui.defer_battle_music = true
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	await settle()
	check(game.startup_error.is_empty(), "battle fixture starts")
	if not game.startup_error.is_empty(): quit(1); return
	var sounds: Array[String] = []
	ui.game_audio.sound_played.connect(func(kind): sounds.append(kind))
	for side in 2:
		var source: PartyMemberState = game.party[0] if side == 0 else game.enemies[0]
		var target: PartyMemberState = game.enemies[0] if side == 0 else game.party[0]
		var card: PartyMemberCard = ui.enemy_panel.cards[0] if side == 0 else ui.ally_panel.cards[0]
		target.hp = 30
		target.armor = 7
		target.barrier = 8
		target.combat_statuses.clear()
		game.simulation.drain_events()
		check(game.simulation.t01.apply_status(target,"流血",2,source,0), "bleeding applied")
		ui._on_events(game.simulation.drain_events())
		check(card.hit_effects.is_empty() and sounds.is_empty(), "application alone has no damage feedback or sound")
		for tick in [1,2]:
			if tick == 2: target.hp = 0.6
			var before := Vector3(target.hp,target.armor,target.barrier)
			game.simulation.t01.tick_status({"member":target,"status":"流血"}, tick * 1_000_000)
			var events := game.simulation.drain_events()
			var damage := events.filter(func(event): return event.kind == "status_damage")
			check(damage.size() == 1, "one real bleed event per tick")
			if damage.is_empty(): continue
			var loss := before.x - target.hp
			check(is_equal_approx(damage[0].value,loss) and loss > 0, "settled actual HP loss")
			var after := Vector3(target.hp,target.armor,target.barrier)
			ui._on_events(events)
			check(after == Vector3(target.hp,target.armor,target.barrier), "UI does not mutate resources")
			check(target.armor == before.y and target.barrier == before.z, "bleed leaves defense pools untouched")
			check(card.hit_effects.size() == tick, "exactly one visual per tick on correct target")
			var effect: HitFeedback = card.hit_effects.back()
			effect.set_process(false)
			check(effect.damage_labels.size() == 1 and effect.damage_label.text == str(ceili(loss)), "HP-only whole-number loss text")
			var row := effect.damage_label.get_parent()
			var grid: BattleStatusIcons = ui.enemy_panel.status_icons if side == 0 else ui.ally_panel.status_icons
			check(row is HBoxContainer and row.get_child_count() == 3 and row.get_child(0).text == "-" and row.get_child(1).texture == grid.icon_texture("流血") and row.get_child(2) == effect.damage_label, "minus, original bleeding art, number")
			check(effect.damage_label.get_theme_color("font_color") == HitFeedback.HP_COLOR and not effect.show_slash and effect._recoil == null, "red number without slash or recoil")
			check(sounds.is_empty(), "bleeding never dispatches audio")
			if tick == 2: check(effect.damage_label.text == "1" and is_equal_approx(loss, 0.6) and target.hp == 0, "fractional lethal tick displays one and settles exact remaining HP")
		var count_before := card.hit_effects.size()
		game.simulation.t01.direct_hp(target,2,source,3_000_000,"流血")
		ui._on_events(game.simulation.drain_events())
		check(card.hit_effects.size() == count_before and sounds.is_empty(), "zero HP loss has no number or sound")
	for resolution in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await settle()
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(BLEED_OUT + "/bleed-%d.png" % resolution.x)
	var last: HitFeedback = ui.ally_panel.cards[0].hit_effects.back()
	var origin := last._numbers.position
	last._process(0.4)
	check(last._numbers.position.y > origin.y and last._numbers.modulate.a < 1, "silent number retains float and fade")
	last._process(0.5)
	check(last.is_queued_for_deletion(), "silent number cleans up")
	clear_hits(ui)
	var direct := actual_hit(game,ui,0,30,3,2,12)
	# actual_hit passes only damage events, including armor_depleted but not shield_broken.
	check(direct.show_slash and direct.status_icon == null and sounds == ["armor_break","pierce"], "armor break and ordinary hit retain their own sounds")
	for side in 2:
		var target: PartyMemberState = game.party[0] if side == 0 else game.enemies[0]
		var source: PartyMemberState = game.enemies[0] if side == 0 else game.party[0]
		var panel: TeamPanel = ui.ally_panel if side == 0 else ui.enemy_panel
		var card: PartyMemberCard = panel.cards[0]
		for word in ["毒蚀", "灼烧", "枯脉"]:
			clear_hits(ui)
			sounds.clear()
			target.hp = 30
			target.armor = 1
			target.barrier = 1
			target.spirit = 10
			target.stamina = 10
			target.combat_statuses.clear()
			var rules := game.simulation.t01
			check(rules.apply_status(target, word, 6, source, 4_000_000), word+" applied")
			ui._on_events(game.simulation.drain_events())
			check(card.hit_effects.is_empty(), "application has no damage number")
			rules.tick_status({"member":target, "status":word}, 5_000_000)
			ui._on_events(game.simulation.drain_events())
			await settle()
			check(card.hit_effects.size() == (2 if word == "枯脉" else 1), word+" actual loss groups")
			for hit in card.hit_effects:
				check(hit.status_icon == panel.status_icons.icon_texture(word) and not hit.show_slash and hit.impact_sprite == null and hit._recoil == null, word+" icon without contact or recoil")
				if word == "灼烧": check(hit.damage_labels.size() == 3, "burn shows separate shield, armor and HP")
				for key in hit.damage_labels:
					var label: Label = hit.damage_labels[key]
					var row := label.get_parent()
					check(row is HBoxContainer and row.get_child(0).text == "-" and row.get_child(1).texture == hit.status_icon and row.get_child(2) == label, word+" icon between minus and "+key)
					var original := 32 if key in ["armor","shield"] else 35
					var ink := CooldownRing.ink_vertical_bounds(label.get_theme_font("font"), label.text, original)
					var icon_mid: float = row.get_child(1).get_rect().get_center().y
					for part: Label in [row.get_child(0), label]:
						var font := part.get_theme_font("font")
						var bounds := CooldownRing.ink_vertical_bounds(font, part.text, 30)
						var center := part.position.y + font.get_ascent(30) + (bounds.x + bounds.y) * .5
						check(absf(center - icon_mid) < .01, word+" icon and ink center: "+key)
			check(sounds == (["defense_break"] if word == "灼烧" else []), "only the actual simultaneous defense break has a sound")
	scene.queue_free()
	await settle()
	print("BLEED FEEDBACK: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
