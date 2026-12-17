extends "res://tests/qingheyuan_tests.gd"
## Adopted artwork plus opt-in realm quality; isolated state, no mouse input.

func set_realm(state: MapLoadoutState, realm: int) -> void:
	var raw := state.snapshot()
	raw.growth = CultivationGrowth.initial(realm)
	raw.erase("learning")
	check(state.restore(raw).is_empty(), "isolated realm fixture %d" % realm)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/qingheyuan-art-integration-20261119"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/session_%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.active_path = ""
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	var map := await boot("qingheyuan")
	if not map.startup_error.is_empty(): quit(1); return
	var rng := RandomNumberGenerator.new()
	rng.seed = 1911
	var base_snapshot: Dictionary = map.loadout.snapshot()
	var nodes := {13:"linxishigen",21:"hualishuying",25:"tianweishicong"}
	for n: int in nodes:
		check(map.loadout.restore(base_snapshot).is_empty(), "independent chest fixture")
		var event: Dictionary = map.event_registry.events["base.map_event.qingheyuan.chest_n%d" % n]
		check(event.quality_mode == "player_realm", "opt-in realm grade")
		for pair: Array in [["illustration",1],["result_illustration",2],["chest_image",0]]:
			var path := "res://assets/tanchuang-baoxiang-qingheyuan-%s%d.webp" % [nodes[n],pair[1]]
			check(event.presentation[pair[0]] == path, "correct chest artwork binding")
			var texture: Texture2D = load(path)
			check(texture.get_image().has_mipmaps(), "adopted chest mipmaps")
			if pair[1] == 0: check(texture.get_image().detect_alpha()!=Image.ALPHA_NONE, "body retains transparency")
		set_realm(map.loadout,0)
		var mortal := MapChestRewards.current_event(map.loadout,event)
		check(mortal.quality=="下品", "mortal uses lower grade")
		check(MapChestRewards.ensure_offer(map.loadout,mortal,save_path,rng).is_empty(), "mortal offer saves")
		check(MapChestRewards.items(map.loadout,mortal).all(func(id):return map.loadout.records[id].quality=="下品"), "actual mortal candidates")
		var old_items := MapChestRewards.items(map.loadout,mortal)
		check(MapChestRewards.ensure_offer(map.loadout,mortal,save_path,rng).is_empty() and MapChestRewards.items(map.loadout,mortal)==old_items, "same realm reopen stable")
		set_realm(map.loadout,1)
		check(not MapChestRewards.claim(map.loadout,mortal,0,save_path).is_empty(), "stale old-grade offer cannot be claimed after rank change")
		var qi := MapChestRewards.current_event(map.loadout,event)
		check(qi.quality=="凡品", "qi uses ordinary grade")
		var before: Dictionary = map.loadout.snapshot()
		check(not MapChestRewards.ensure_offer(map.loadout,qi,"res://missing-parent/no-save.json",rng).is_empty() and map.loadout.snapshot()==before,"failed save preserves old choices")
		check(MapChestRewards.ensure_offer(map.loadout,qi,save_path,rng).is_empty(), "old unclaimed choices upgraded")
		check(MapChestRewards.items(map.loadout,qi).all(func(id):return map.loadout.records[id].quality=="凡品"), "actual qi candidates")
		var choices := MapChestRewards.items(map.loadout,qi)
		set_realm(map.loadout,5)
		check(MapChestRewards.current_event(map.loadout,event).quality=="凡品", "higher realms use current available ceiling")
		check(MapChestRewards.ensure_offer(map.loadout,qi,save_path,rng).is_empty() and choices==MapChestRewards.items(map.loadout,qi), "same grade does not reroll")
		var fixed := event.duplicate(true)
		fixed.erase("quality_mode")
		fixed.quality = "下品"
		check(MapChestRewards.current_event(map.loadout,fixed).quality=="下品", "other fixed-grade chests unchanged")
		check(MapChestRewards.claim(map.loadout,qi,0,save_path).is_empty(), "current-grade reward claimed")
		check(map.loadout.carried_owned().values().has(choices[0]), "selected item actually awarded")
		var cooldown: Dictionary = map.loadout.chest_cooldowns[event.reward_id].duplicate(true)
		set_realm(map.loadout,0)
		check(not MapChestRewards.ensure_offer(map.loadout,MapChestRewards.current_event(map.loadout,event),save_path,rng).is_empty(), "rank change does not reopen claimed chest")
		check(map.loadout.chest_cooldowns[event.reward_id]==cooldown and int(cooldown.delay_days)==40, "receipt and forty-day cooldown retained")
		check(MapLoadoutStore.save(map.loadout,save_path).is_empty(), "save post-rank-change fixture")
		var restored := MapLoadoutStore.candidate(map.loadout)
		check(restored.error.is_empty() and MapLoadoutStore.load_into(restored.state,save_path).is_empty(), "reload isolated save")
		check(restored.state.has_reward(qi.reward_id) and restored.state.chest_cooldowns[event.reward_id]==cooldown, "reload retains receipt and cooldown")
		# Advance only the fixture to the existing deadline; next cycle resolves current rank.
		check(WorldCalendar.advance(map.loadout.calendar,40,"test").is_empty(), "advance fixture to respawn")
		var next := MapChestRewards.current_event(map.loadout,event)
		check(next.reward_id!=qi.reward_id and next.quality=="下品", "new cycle follows current realm")
		check(MapChestRewards.ensure_offer(map.loadout,next,save_path,rng).is_empty(), "respawn generates current-grade offer")
		# Show the existing actual dialogs without virtual mouse or another claim.
		check(map.loadout.restore(base_snapshot).is_empty(), "restore rendering fixture")
		place(map,FIELD+".point.n%02d" % n)
		map._fit_map()
		check(map._try_start_event(map.travel.current_node_id,"arrival",true), "actual observation starts")
		check(map.chest_observation_dialog.location_illustration.texture.resource_path==event.presentation.illustration, "observation displays adopted closed scene")
		check(map.chest_observation_dialog.chest_image.texture.resource_path==event.presentation.chest_image, "observation displays matching body")
		await capture("chest-n%d-closed" % n)
		map._open_chest()
		check(map.chest_dialog.location_illustration.texture.resource_path==event.presentation.result_illustration,"result displays adopted open scene")
		await capture("chest-n%d-open" % n)
		map._cancel_chest()
	for n: int in [17,26]:
		place(map,FIELD+".point.n%02d" % n)
		check(map._try_start_event(map.travel.current_node_id,"arrival",true), "resource popup starts")
		var event: Dictionary=map.event_state.active_event()
		var texture: Texture2D=map.gathering_dialog.location_illustration.texture
		check(texture.resource_path==event.presentation.illustration and texture.get_image().has_mipmaps(), "resource scene and mipmaps")
		check(event.item_id==("base.material.zhixuecao" if n==17 else "base.material.cutiekuang"), "resource unchanged")
		await capture("herb" if n==17 else "ore")
		map._cancel_gathering()
	map.queue_free()
	await settle()
	print("QINGHEYUAN POPUP ART: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
