extends SceneTree
## Presentation-only checks. Real loadouts, 0.5 s batches, deterministic rolls.
const HAMMER := "base.organ.yanbilingyuan_lianbizhongchui"
const GUARD := "base.map_item.talisman_bifengfu"
var checks := 0
var failures := 0
var game: GameManager
var ui
var card: PartyMemberCard
var sounds: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func prepare(rolls := [0.0,0.99,0.0,0.99]) -> void:
	game.restart()
	game.start_battle()
	card = ui.ally_panel.cards[0]
	game.set_speed(1)
	var sim := game.simulation
	var enemy := game.enemies[0]
	sim.timeline.set_all(enemy,false)
	for entry: Dictionary in enemy.inventory.get_instances():
		if entry.item_id == HAMMER: sim.timeline.set_mode(entry.instance_id,true)
	sim.t01.forced_rolls.assign(rolls)
	game._process(8.0)
	sounds.clear()

func step(seconds: float) -> void:
	game._process(seconds)
	ui._process(seconds)

func run() -> void:
	create_timer(40).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	var scene := preload("res://scenes/main/main.tscn").instantiate()
	game = scene.get_node("GameManager")
	game.use_saved_loadout = false
	game.enemy_id = "base.enemy.yanbilingyuan_huguo"
	root.add_child(scene)
	game.set_process(false)
	ui = scene.get_node("MainUI")
	ui.set_process(false)
	ui.game_audio.sound_played.connect(func(kind): sounds.append(kind))
	for speed in [0.5,1.0,2.0]:
		prepare()
		game.set_speed(speed)
		step(0.5/speed)
		var remaining := game.party[0].hp
		var rows: Array = ui._battle_log.rows.filter(func(r): return r.item_id==HAMMER)
		check(rows.size()==2 and rows[0].at_usec==8200000 and rows[1].at_usec==8500000, "log contains both timestamps immediately")
		check(card.hit_effects.size()==1 and sounds==["ape_slam"], "first strike only")
		step(0.299/speed)
		check(sounds.size()==1, "second strike not early")
		step(0.001/speed)
		check(card.hit_effects.size()==2 and sounds==["ape_slam","ape_slam"], "two sounds and contacts")
		check(card.hit_effects[0].impact_sprite.modulate.a==0 and card.hit_effects[1].impact_sprite.modulate.a==1, "trim only the first impact")
		step(0.1)
		check(game.party[0].hp==remaining and sounds.size()==2 and ui._battle_log.rows.filter(func(r): return r.item_id==HAMMER).size()==2,"no replay of state or log")
	prepare()
	step(0.5)
	game.pause_battle()
	step(1.0)
	check(sounds==["ape_slam"],"pause holds pending second contact")
	game.toggle_pause()
	game.set_speed(2)
	step(0.15)
	check(sounds==["ape_slam","ape_slam"],"resume follows new speed")
	prepare()
	step(0.5)
	game.pause_battle()
	check(game.set_adjustment(true),"open board")
	game.toggle_pause()
	step(0.35)
	check(sounds==["ape_slam"],"no stale cue after board adjustment")
	prepare()
	step(0.5)
	game.restart()
	game.start_battle()
	step(0.4)
	check(sounds.count("ape_slam")==1 and ui._multi_hits._pending.is_empty(),"restart clears pending")
	prepare()
	step(0.2)
	game.pause_battle()
	check(sounds==["ape_slam"], "flush delivers opener")
	game.toggle_pause()
	step(0.3)
	check(sounds==["ape_slam","ape_slam"], "separate batches get no extra delay")
	prepare([0.0,0.99,0.99999])
	step(0.5)
	check(card.hit_effects.size()==1,"second miss waits")
	step(0.3)
	check(card.hit_effects.size()==2 and card.hit_effects[1]._numbers.get_child(0).text=="miss" and sounds==["ape_slam"],"second miss silent")
	prepare([0.0,0.0])
	var hero := game.party[0]
	hero.temporary_effects[GUARD]={"talisman":true,"family":GUARD,"name":"避锋符","kind":"avoid_attack","charges":2,"until":10000000}
	step(0.5)
	check(not hero.temporary_effects.has(GUARD) and card.hit_effects.size()==1,"both charges settled immediately")
	step(0.3)
	check(card.hit_effects.size()==2 and sounds==["talisman_block","talisman_block"],"one sound per successful block")
	for hit in card.hit_effects:
		check(hit._numbers.get_child(0).get_child(0) is HitFeedback.BifengMoons,"one silver pair per block")
	for lethal_hp in [1.0,15.0]:
		prepare()
		hero.hp=lethal_hp
		step(0.5)
		step(0.5)
		var expected := 1 if lethal_hp==1.0 else 2
		check(game.simulation.state.is_finished() and sounds.size()==expected and card.hit_effects.size()==expected and ui._multi_hits._pending.is_empty(), "only settled hits, no post-result replay")
	scene.queue_free()
	await process_frame
	await process_frame
	print("MULTI HIT: ",checks," checks, ",failures," failures")
	quit(int(failures>0))
