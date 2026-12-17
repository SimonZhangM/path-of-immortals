extends "res://tests/qingheyuan_tests.gd"
## Main 4-10: real map arrival, atomic chapter receipts and persisted dialogue.
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")
const SECT := "base.map.quyu.qinglanzong"
const HALL := SECT + ".point.n07"
const HOUSE := SECT + ".point.n33"
const OLD_HOUSE := SECT + ".point.n03"
const TRIAL := SECT + ".point.n31"
const PRIOR := ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed"]

func capture(label: String) -> void:
	await create_timer(MapEventPicture.FADE_IN_SECONDS+0.05).timeout
	await super.capture(label)

func fixture(map: Control, steps: Array) -> void:
	var raw: Dictionary = map.loadout.snapshot()
	var saved := Departure.initial()
	saved.accepted_location = Departure.data.accepted_location
	saved.done = steps.duplicate()
	saved.token_received = true
	raw.quests[Departure.ID] = saved
	for flag in [Departure.JOINED_FLAG,Departure.IDENTITY_FLAG,Departure.RESIDENCE_FLAG]: raw.narrative.flags.erase(flag)
	check(map.loadout.restore(raw).is_empty(), "chapter fixture restores")
	map.qinglan_departure_controller.finish()

func finish_story(map: Control) -> void:
	for i in 30:
		if Departure.story(map.loadout).active.is_empty(): return
		map._advance_dialogue()
	check(false, "finite story")

func target(map: Control, point: String) -> void:
	var entry := Departure.display_entry(map.loadout,{})
	var targets := QuestTracking.targets(entry)
	check(targets.size()==1 and targets[0].point_id==point, "task navigation targets " + point)
	check(Departure.marker_points(map.loadout,SECT)==[point], "one main marker at " + point)

func reload_map(map: Control) -> Control:
	map.deactivate_location()
	map.queue_free()
	await settle()
	var next := await boot("qinglanzong")
	current_scene = next
	next.activate_location()
	await settle()
	return next

func walk_to(map: Control, point: String) -> void:
	check(map.travel.request_destination(point), "revealed route can walk to " + point)
	for i in 40:
		map.travel.advance(5.0)
		await settle()
		if map.travel.current_node_id==point: return
	check(false, "walk reaches " + point)

func finish_failure(map: Control) -> void:
	var before: Dictionary = map.loadout.snapshot()
	var old_path: String = map.inventory_save_path
	# A file cannot be used as a parent directory; this never touches player data.
	map.inventory_save_path = output + "/blocked/child.json"
	map._advance_dialogue()
	check(map.loadout.snapshot()==before, "failed final-line save rolls back all chapter facts")
	check(map.travel.destination_id!=HOUSE and map.travel.mode=="idle", "failed save starts no escorted walk")
	check(not map.loadout.narrative.flags.get(Departure.JOINED_FLAG,false), "failed save grants no membership")
	map.inventory_save_path = old_path

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/qinglan-registration-art-20261123"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output + "/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1920,1080)
	var blocker := FileAccess.open(output + "/blocked", FileAccess.WRITE)
	blocker.store_string("isolated failed-save fixture")
	blocker.close()
	var map := await boot("qinglanzong",HALL)
	current_scene = map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	check(Departure.configuration_error().is_empty(), "new scenes and locations validate")
	check(map.content.get_node("Points/N33").position.is_equal_approx(Vector2(710,1982)), "red-box home uses N33")
	check(map.content.get_node("Points/N07").position.is_equal_approx(Vector2(1208,1624)), "registration uses existing hall N07")
	for scene in Departure.SETTLEMENT_SCENES:
		var entry: Dictionary = Departure.data.scenes[scene]
		for i in entry.lines.size():
			if scene=="registration" and i==8:
				check(entry.line_speakers[i]=="base.npc.shenyanzhou" and entry.lines[i].contains("亲哥"), "Shen introduces his brother in person")
			elif entry.lines[i].begins_with("（"):
				check(entry.line_speakers[i]=="base.map_player.chen_yu", "scene observation uses player speaker")
		check(not str(entry.lines).contains("不用一直跟着我") and not str(entry.lines).contains("师弟"), "requested farewell and gender-neutral wording")
	check(str(Departure.data.scenes.residence.lines).contains("吐纳接着练") and str(Departure.data.scenes.residence.lines).contains("把《引气诀》也带来"), "Shen gives cultivation reminders")
	# Validate the three adopted textures and render the assessment introduction.
	for file: String in ["4-9","4-10a","4-10b"]:
		var texture := load("res://assets/map-event-"+file+".webp") as Texture2D
		check(texture!=null and texture.get_size()==Vector2(1337,752), "adopted image dimensions " + file)
		check(texture.get_image().has_mipmaps(), "story texture has mipmaps " + file)
	fixture(map,PRIOR.slice(0,8))
	place(map,TRIAL)
	check(map.qinglan_departure_controller.try_arrival(TRIAL), "assessment intro opens")
	check(map.dialogue.picture.visible and map.dialogue.picture.illustration.texture.resource_path=="res://assets/map-event-4-9.webp", "assessment uses adopted image")
	await capture("00-assessment")
	# An old in-progress residence save retains its line and player location.
	fixture(map,PRIOR+["registration"])
	place(map,OLD_HOUSE)
	var old_raw: Dictionary = map.loadout.snapshot()
	old_raw.quests[Departure.ID].active = "residence"
	old_raw.quests[Departure.ID].line = 7
	old_raw.quests[Departure.ID].location = {"map_id":SECT,"point_id":OLD_HOUSE}
	check(map.loadout.restore(old_raw).is_empty(), "old N03 active residence save remains loadable")
	check(map.loadout.map_location.point_id==OLD_HOUSE and Departure.story(map.loadout).line==7, "migration keeps player and read position")
	check(Departure.story(map.loadout).location.point_id==HOUSE, "old dialogue resumes at new home")
	check(not map.qinglan_departure_controller.try_arrival(OLD_HOUSE), "migration does not auto-play at old node")
	target(map,HOUSE)
	place(map,HOUSE)
	check(map.qinglan_departure_controller.try_arrival(HOUSE) and Departure.story(map.loadout).line==7, "new home resumes preserved line")
	# Prerequisites and legacy 4-9 saves.
	fixture(map,PRIOR.slice(0,9))
	place(map,HALL)
	check(Departure.arrival(map.loadout,SECT,HALL).is_empty(), "no registration before actual battle victory")
	check(not Departure.command(map.loadout,save_path,"begin","registration").is_empty(), "direct begin cannot bypass assessment")
	Departure.story(map.loadout).trial_needs_rest = true
	check(Departure.arrival(map.loadout,SECT,HALL).is_empty(), "timeout cannot register")
	fixture(map,PRIOR.slice(0,10))
	target(map,TRIAL)
	check(Departure.arrival(map.loadout,SECT,HALL).is_empty(), "assessment result dialogue must finish first")
	place(map,TRIAL)
	check(map.qinglan_departure_controller.try_arrival(TRIAL), "passed result resumes on trial platform")
	finish_story(map)
	target(map,HALL)
	var legacy := Departure.story(map.loadout).duplicate(true)
	legacy.erase("route_resume")
	legacy.erase("trial_needs_rest")
	check(Departure.valid(legacy), "older completed 4-9 save validates")
	check(Departure.normalized(legacy).active.is_empty(), "migration does not invent an active scene")
	place(map,HOUSE)
	check(not map.qinglan_departure_controller.try_arrival(HOUSE,true), "early residence visit cannot skip registration")
	var invalid := Departure.story(map.loadout).duplicate(true)
	invalid.done.append("residence")
	check(not Departure.valid(invalid), "out-of-order residence receipt is rejected")
	var before_story: Dictionary = map.loadout.snapshot()
	# Follow the real route to the hall, revealing the return route in the same
	# way a player does; teleport-only fixtures leave its intervening edges hidden.
	place(map,TRIAL)
	for point: String in [OLD_HOUSE,SECT+".point.n04",SECT+".point.n06",HALL]: await walk_to(map,point)
	check(Departure.story(map.loadout).active=="registration", "actual hall arrival starts registration")
	check(map._try_start_event(HALL,"click",true), "actual hall interaction starts registration")
	check(Departure.story(map.loadout).active=="registration", "correct hall dialogue")
	for i in 3: map._advance_dialogue()
	check(map.dialogue.picture.visible and map.dialogue.picture.illustration.texture.resource_path=="res://assets/map-event-4-10a.webp", "registration displays adopted illustration")
	map.player.present(map.travel)
	await capture("01-registration")
	map = await reload_map(map)
	check(Departure.story(map.loadout).active=="registration" and Departure.story(map.loadout).line==3, "registration resumes exact line after disk reload")
	while Departure.story(map.loadout).line<Departure.data.scenes.registration.lines.size()-1: map._advance_dialogue()
	finish_failure(map)
	map._advance_dialogue()
	check("registration" in Departure.story(map.loadout).done, "registration saved once")
	check(map.loadout.narrative.flags.get(Departure.JOINED_FLAG,false) and map.loadout.narrative.flags.get(Departure.IDENTITY_FLAG,false), "membership and separate identity receipt saved together")
	check(Departure.story(map.loadout).token_received, "recommendation token remains separate")
	check(map.loadout.spirit_stones==before_story.spirit_stones and map.loadout.snapshot().owned_units==before_story.owned_units, "no unapproved coin or inventory rewards")
	target(map,HOUSE)
	check(map.travel.current_node_id==HALL and map.travel.mode=="idle", "registration leaves player at hall without auto movement")
	map.travel.advance(10.0)
	check(map.travel.current_node_id==HALL and map.travel.mode=="idle", "waiting after dialogue causes no movement")
	check(not Departure.command(map.loadout,save_path,"begin","registration").is_empty(), "duplicate registration cannot start")
	check(not Departure.command(map.loadout,save_path,"begin","residence").is_empty(), "residence cannot start while still at hall")
	# Registration reload stays at N07; the player chooses when to travel to N33.
	map = await reload_map(map)
	check(Departure.story(map.loadout).active.is_empty() and map.travel.current_node_id==HALL, "post-registration reload stays at last reached node without replay")
	target(map,HOUSE)
	await walk_to(map,OLD_HOUSE)
	check(Departure.story(map.loadout).active.is_empty(), "old N03 no longer starts settlement")
	check(map.travel.request_destination(HOUSE), "residence remains reachable after reload")
	for i in 80:
		map.travel.advance(10.0)
		await settle()
		if map.travel.current_node_id==HOUSE: break
	check(map.travel.current_node_id==HOUSE and Departure.story(map.loadout).active=="residence", "real route arrival starts residence story")
	if Departure.story(map.loadout).active!="residence": quit(1); return
	check(not map.dialogue.picture.visible, "outside-door lines keep map visible")
	for i in 7: map._advance_dialogue()
	check(map.dialogue.picture.visible and map.dialogue.picture.illustration.texture.resource_path=="res://assets/map-event-4-10b.webp", "home illustration shows inside N33")
	map.player.present(map.travel)
	await capture("02-cultivation-reminder")
	map = await reload_map(map)
	check(Departure.story(map.loadout).active=="residence" and Departure.story(map.loadout).line==7, "residence resumes exact reminder after reload")
	while Departure.story(map.loadout).line<11: map._advance_dialogue()
	await create_timer(MapEventPicture.FADE_OUT_SECONDS+0.05).timeout
	check(not map.dialogue.picture.requested_visible, "Shen illustration fades out once he leaves")
	var settled_before: Dictionary = map.loadout.snapshot()
	finish_story(map)
	var entry := Departure.display_entry(map.loadout,{})
	check(entry.stage_id=="settled" and entry.has_locked_next, "4-10 settled; 4-11 and whole quest remain unfinished")
	check(QuestTracking.targets(entry).size()==7 and Departure.marker_points(map.loadout,SECT).size()==7, "settlement exposes the seven unvisited peak targets")
	check(map.loadout.narrative.flags.get(Departure.RESIDENCE_FLAG,false), "residence receipt saved")
	check(map.loadout.snapshot().owned_units==settled_before.owned_units and map.loadout.spirit_stones==settled_before.spirit_stones, "settlement grants no extra items or currency")
	check(map.loadout.calendar==settled_before.calendar and map.loadout.growth==settled_before.growth, "residence dialogue does not advance time or cultivation")
	for id: String in settled_before.quests:
		if id!=Departure.ID: check(map.loadout.quests[id]==settled_before.quests[id], "other quest preserved " + id)
	check(Departure.valid(Departure.story(map.loadout)), "new completed stages validate")
	map = await reload_map(map)
	check(Departure.story(map.loadout).active.is_empty() and "residence" in Departure.story(map.loadout).done, "settlement survives reload without replay")
	check(not map.qinglan_departure_controller.try_arrival(HOUSE,true), "residence is one-shot")
	place(map,HALL)
	check(not map.qinglan_departure_controller.try_arrival(HALL,true), "registration remains one-shot")
	var raw: Dictionary = map.loadout.snapshot()
	for flag in [Departure.JOINED_FLAG,Departure.IDENTITY_FLAG,Departure.RESIDENCE_FLAG]: raw.narrative.flags.erase(flag)
	check(map.loadout.restore(raw).is_empty(), "authoritative completed stages restore")
	for flag in [Departure.JOINED_FLAG,Departure.IDENTITY_FLAG,Departure.RESIDENCE_FLAG]:
		check(map.loadout.narrative.flags.get(flag,false), "receipt reconstructs story fact " + flag)
	print("QINGLAN REGISTRATION: %d checks; %d failures" % [checks,failures])
	map.deactivate_location()
	map.queue_free()
	await settle()
	quit(1 if failures else 0)
