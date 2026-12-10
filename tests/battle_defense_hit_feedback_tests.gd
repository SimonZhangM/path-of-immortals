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

func actual_hit(game: GameManager, ui: Control, side: int, hp: float, armor: float, shield: float, amount: float) -> HitFeedback:
	var owner: PartyMemberState = game.party[0] if side == 0 else game.enemies[0]
	var target: PartyMemberState = game.enemies[0] if side == 0 else game.party[0]
	target.hp = hp
	target.armor = armor
	target.barrier = shield
	game.simulation.drain_events()
	game.simulation.t01.damage(owner, target, amount, "穿刺", "", 0, {"kind":"preview", "label":"测试攻击"}, false, {"allowance":100.0})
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
			check(effect.damage_labels[key].text == "-" + displayed, "displayed loss for " + key)
	return effect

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
		for side in 2:
			var effect := actual_hit(game,ui,side,50,3.5,2.5,20)
			await settle()
			check(effect.damage_labels.armor.get_theme_color("font_color") == Color.WHITE, "white armor number")
			check(effect.damage_labels.shield.get_theme_color("font_color") == ui.ally_panel.cards[0].barrier_status.bar.tint, "shield number matches shield bar")
			check(effect.damage_label.get_theme_color("font_color") == HitFeedback.HP_COLOR, "HP color preserved")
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
	var zero := HitFeedback.new()
	root.add_child(zero)
	zero.configure(0)
	check(zero.damage_labels.size() == 1 and zero.damage_label.text == "-0", "all-zero hit retains existing feedback")
	zero.queue_free()
	clear_hits(ui)
	await check_misses(game, ui)
	scene.queue_free()
	await settle()
	print("DEFENSE HIT FEEDBACK: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
