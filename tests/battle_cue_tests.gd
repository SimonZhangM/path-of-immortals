extends SceneTree
## Exercise the actual presentation batches, including two casts in one update.
const EXPECTED := {
	"metal_03": ["base.spell.metal_03"],
	"thunder_05": ["base.spell.thunder_05", "thunder_shield"],
	"fire_05": ["base.spell.fire_05", "base.spell.fire_05"],
	"wind_05": ["base.spell.wind_05"],
}
var heard: Array[String] = []
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(cues: Array, reason: String) -> void:
	if cues != heard:
		failures += 1
		push_error("%s expected %s, heard %s" % [reason, cues, heard])
	heard.clear()

func run() -> void:
	for stream: AudioStreamWAV in GameAudio.COMBAT_CUES.values():
		if stream.format != AudioStreamWAV.FORMAT_16_BITS or stream.mix_rate != 48000 or not stream.stereo \
				or stream.loop_mode != AudioStreamWAV.LOOP_DISABLED or stream.get_length() <= 0:
			failures += 1
			push_error("Expected a non-looping stereo PCM master: " + stream.resource_path)
	await check_spell_mix()
	await check_first_rank_cues()
	for spell in EXPECTED:
		var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
		var game: GameManager = scene.get_node("GameManager")
		var ui = scene.get_node("MainUI")
		game.preview_spell_id = "base.spell." + spell
		ui.defer_battle_music = true
		root.add_child(scene)
		game.set_process(false)
		game.restart()
		game.start_battle()
		game.set_speed(2)
		game.simulation.timeline.set_mode("preview.weapon", false)
		if spell != "wind_05": game.simulation.timeline.set_all(game.enemies[0], false)
		ui.game_audio.sound_played.connect(func(kind):
			# Another wolf organ can land an ordinary attack after a dodge.
			if kind in GameAudio.COMBAT_CUES or kind == "magic": heard.append(kind))
		game._process(6.0)
		expect(EXPECTED[spell], spell)
		if spell == "fire_05":
			check_consumables(game, ui)
		scene.queue_free()
		await process_frame
	print("Battle cue checks: ", failures, " failures")
	quit(1 if failures else 0)

func check_first_rank_cues() -> void:
	for spell: String in ["base.spell.water_05", "base.spell.earth_05"]:
		var water := spell == "base.spell.water_05"
		var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
		var game: GameManager = scene.get_node("GameManager")
		var ui = scene.get_node("MainUI")
		game.preview_spell_id = spell
		if water:
			game.preview_branch = "回流"
			game.enemy_id = "base.enemy.xianlinglingdiao"
		ui.defer_battle_music = true
		root.add_child(scene)
		game.set_process(false)
		game.restart()
		game.start_battle()
		game.set_speed(1)
		var sim := game.simulation
		sim.timeline.set_mode("preview.weapon", false)
		sim.timeline.set_all(game.enemies[0], false)
		var audio: GameAudio = ui.game_audio
		audio.sound_played.connect(func(kind: String):
			if kind in [spell, "restore", "magic"]: heard.append(kind))
		if water:
			sim.t01.forced_rolls.assign([0.0, 0.99])
			game._process(4.333332)
			expect([], "no drain sound before contact")
			game._process(0.000001)
			heard.sort()
			expect([spell, "restore"], "one water impact and one actual return")
		else:
			game._process(7.999999)
			expect([], "guard waits for paid activation")
			game._process(0.000001)
			expect([spell], "guard formed")
			game._process(8.0)
			expect([], "ready cooldown cannot duplicate a stored guard")
			sim.t01.forced_rolls.assign([0.0, 0.99])
			var used := sim.timeline.request("preview.enemy_sword")
			assert(used)
			game._process(0)
			expect([spell], "spent guard immediately refills once")
		scene.queue_free()
		await process_frame

func check_spell_mix() -> void:
	var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	var ui = scene.get_node("MainUI")
	game.preview_spell_id = "base.spell.thunder_03"
	game.enemy_id = "base.enemy.shilianmukui"
	ui.defer_battle_music = true
	root.add_child(scene)
	game.set_process(false)
	ui.set_process(false)
	await process_frame
	var audio: GameAudio = ui.game_audio
	audio.sound_played.connect(func(kind: String): heard.append(kind))
	for trial in ["both", "double_chain", "cancel", "miss"]:
		game.restart()
		game.start_battle()
		game.set_speed(1.0)
		var sim := game.simulation
		var enemy := game.enemies[0]
		sim.timeline.set_mode("preview.weapon", false)
		sim.timeline.set_all(enemy, false)
		sim.t01.forced_rolls.assign([1.0 if trial == "miss" else 0.0])
		game._process(7.9)
		if trial != "double_chain": sim.t01.apply_status(enemy, "雷印", 10, game.party[0], 7_900_000)
		if trial != "cancel": sim.t01.apply_status(enemy, "连环", 5, game.party[0], 7_900_000)
		game._process(.599999)
		expect([], trial + " silent before main impact")
		game._process(.500001)
		expect([] if trial == "miss" else ["base.spell.thunder_03"], trial + " no sound at derived launch")
		if trial == "cancel": sim.t01.consume(enemy, "雷印", 10)
		game._process(1.0)
		match trial:
			"both": expect([CultivationLibrary.THUNDER_STRIKE, CultivationLibrary.THUNDER_CHAIN], "strike then chain")
			"double_chain": expect([CultivationLibrary.THUNDER_CHAIN, CultivationLibrary.THUNDER_CHAIN], "two separate chains")
			_: expect([], trial + " no derived audio")
		await process_frame
	audio.stop_all()
	var common := {"kind":"spell_impact", "item_id":"base.spell.fire_02"}
	audio.play_spell(common)
	audio.play_spell(common)
	audio.play_spell({"kind":"spell_impact","item_id":"base.spell.water_02"})
	assert(audio._frame_spells.size() == 2)
	for voice in audio._frame_spells: assert(is_equal_approx(voice.volume_db, -8.0))
	audio.play_spell(common)
	expect(["magic","magic","base.spell.water_02","magic"], "three fallbacks keep all contacts")
	var group := audio._frame_spells.duplicate()
	assert(group.size() == 3 and group[0] != group[1] and group[1] != group[2] and group[0] != group[2])
	for voice in group: assert(is_equal_approx(voice.volume_db, -14.0))
	await process_frame
	audio.play_spell(common)
	assert(audio._frame_spells.size() == 1 and is_equal_approx(audio._frame_spells[0].volume_db, -8.0))
	for voice in group: assert(is_equal_approx(voice.volume_db, -14.0))
	expect(["magic"], "the next frame keeps its own gain")
	audio.stop_all()
	for voice in group: assert(not voice.playing and is_equal_approx(voice.volume_db, -8.0))
	scene.queue_free()
	await process_frame

func check_consumables(game: GameManager, ui: Control) -> void:
	var owner := game.party[0].id
	var used := {"kind":"pill_used", "at_usec":1, "owner_id":owner, "consumed":false}
	var ward := used.merged({"item_id":"base.map_item.talisman_bifengfu"})
	var block := {"kind":"miss", "target_id":owner, "at_usec":1, "talisman_blocked":true}
	var batch: Array[Dictionary] = [ward, block]
	ui._present_events(batch)
	expect(["talisman_block"], "immediate block replaces the opening")
	block.at_usec = 2
	ui._present_events(batch)
	expect(["talisman_use", "talisman_block"], "later block remains distinct")
	batch.clear()
	for id in ["talisman_yuzefu", "t01_0111", "talisman_chiyanfu", "detox_powder", "t01_0026"]:
		batch.append(used.merged({"item_id":"base.map_item." + id}))
	ui._present_events(batch)
	expect(["talisman_use", "pill_use", "pill_use"], "passive, projectile, instant talisman and two doses")
	var cues := preload("res://scripts/ui/battle_cue_batch.gd").new()
	var cast := {"item_id":"base.spell.fire_05", "owner_id":owner, "target_id":owner, "record_action_id":1}
	cues.collect(cast.merged({"kind":"status_applied", "status":"附炎", "value":4, "replay_added_layers":0}))
	cues.collect(cast.merged({"kind":"status_applied", "status":"附炎", "value":1, "record_mode":"derived"}))
	cues.play_activation(cast, ui.game_audio)
	expect([], "no ignition for capped layers or passive returns")
