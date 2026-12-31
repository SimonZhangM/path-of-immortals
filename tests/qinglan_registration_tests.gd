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

func prepare_starter_board(state: MapLoadoutState) -> void:
	# The normal map test catalog owns all six boards. Use real creation inventory.
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"load clean character catalog")
	var made := preload("res://scripts/entry/new_game_state.gd").create({
		"full_name":"林溪","gender":"female","root_selection":{"elements":["water"]}},registry)
	check(made.error.is_empty(),"create ordinary inventory: "+made.error)
	if not made.error.is_empty(): return
	var player: MapLoadoutState = made.state
	var gift: Dictionary = RiverQuest.data.scenes.gift_board.reward
	check(player.add_reward(gift).is_empty() and player.select_board(gift.item_id).is_empty(),"equip the clinic gift")
	var raw := player.snapshot()
	# The earlier gift also required acknowledging the river training notice.
	raw.narrative.flags[RiverQuest.CULTIVATION_UNLOCKED_FLAG] = true
	raw.growth = player._growth_for_rank("base.cultivation.qi_refining")
	raw.growth.roots = ["water"]
	raw.quests = state.quests.duplicate(true)
	raw.map_location = state.map_location.duplicate()
	check(state.restore(raw).is_empty() and not state.owns_item(Departure.registration_reward().item_id),"no second board at awakening")

func check_registration_board(state: MapLoadoutState) -> void:
	var reward := Departure.registration_reward()
	var raw := state.snapshot()
	var key := "reward.%s.0" % reward.id
	var branch: MapLoadoutState = MapLoadoutStore.candidate(state).state
	var bow := branch.registry.get_item("base.map_item.expansion_yizhengong")
	check(not branch.inventory.quality_error(bow).is_empty(),"Xiaolan still blocks good gear")
	check(branch.select_board(reward.item_id).is_empty() and branch.inventory.grid_size==Vector2i(4,4),"player can switch to Tingfeng")
	check(branch.inventory.higher_cell_limit==8 and branch.inventory.quality_error(bow).is_empty(),"good gear now fits the eight-cell quota")
	var equipped := branch.snapshot()
	equipped.granted_rewards.erase(reward.id)
	check(branch.restore(equipped).is_empty() and branch.board.id==equipped.board_id and branch.snapshot().owned_units==equipped.owned_units and branch.has_reward(reward.id),"already equipped board keeps its identity")
	var spent := raw.duplicate(true)
	spent.owned_units.erase(key)
	check(branch.restore(spent).is_empty() and not branch.owns_item(reward.item_id),"a recorded issue is never paid again after disposal")
	var old := raw.duplicate(true)
	old.quests[Departure.ID].dialogue_revision = 6
	old.granted_rewards.erase(reward.id)
	old.owned_units.erase(key)
	old.narrative.erase("milestone_days")
	check(branch.restore(old).is_empty() and branch.owns_item(reward.item_id) and branch.has_reward(reward.id),"old joined character receives missing board")
	check(not old.owned_units.has(key) and not branch.narrative.get("milestone_days",{}).has(Departure.JOINED_FLAG),"migration preserves source and history")
	check(branch.restore(branch.snapshot()).is_empty() and branch.snapshot().owned_units.values().count(reward.item_id)==1,"migration runs once")
	old.owned_units["test.existing.board"] = reward.item_id
	check(branch.restore(old).is_empty() and branch.snapshot().owned_units==old.owned_units,"a pre-existing copy keeps its unit id")
	old.warehouses = {branch.warehouse_rules.keys()[0]:{"test.existing.board":reward.item_id}}
	check(branch.restore(old).is_empty() and branch.has_reward(reward.id) and branch.warehouses==old.warehouses and branch.snapshot().owned_units==old.owned_units,"a warehoused board stays there without a second copy")
	raw.granted_rewards[reward.id].item_id = "base.map_item.qinglan_board_1"
	var before := branch.snapshot()
	check(not branch.restore(raw).is_empty() and branch.snapshot()==before,"conflicting reward is rejected without changing live state")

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
	check(false, "walk reaches %s: %s" % [point,map.diagnostic_context()])

func verify_revision_limit(source: MapLoadoutState) -> void:
	const Policy = preload("res://scripts/entry/save_slot_policy.gd")
	const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
	var old_auto: String = Policy.auto_path
	Policy.auto_path = output+"/isolated-auto.json"
	var working := Policy.working_path()
	var branch: MapLoadoutState = MapLoadoutStore.candidate(source).state
	branch.narrative.story_revision = 999999998
	check(Departure.command(branch,working,"advance").is_empty() and branch.narrative.story_revision==1000000000,"both membership facts fit exactly")
	check(MapLoadoutStore.load_into(branch,working).is_empty() and branch.narrative.story_revision==1000000000,"restoring membership is idempotent at the limit")
	var legacy := branch.snapshot()
	legacy.narrative.flags.erase(Departure.JOINED_FLAG)
	legacy.narrative.flags.erase(Departure.IDENTITY_FLAG)
	legacy.narrative.story_revision = 999999999
	var committed := branch.snapshot()
	check(not branch.restore(legacy).is_empty() and branch.snapshot()==committed,"over-limit reconstruction cannot replace the live state")
	check(branch.restore(source.snapshot()).is_empty(),"return to final line")
	branch.narrative.story_revision = 999999999
	check(MapLoadoutStore.save(branch,working).is_empty() and MapLoadoutStore.load_into(branch,working).is_empty(),"one revision left is a legal save")
	var before := branch.snapshot()
	var live_hash := FileAccess.get_sha256(working)
	var quick_hash := FileAccess.get_sha256(Policy.quick_path())
	var queued := Checkpoints.pending_quick.duplicate(true)
	check(not quick_hash.is_empty(),"successful registration has a quick snapshot")
	var quick: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Policy.quick_path()))
	var reward := Departure.registration_reward()
	check(quick.owned_units.values().count(reward.item_id)==1 and MapLoadoutState.receipt_matches(quick.granted_rewards.get(reward.id),reward) and quick.narrative.flags.get(Departure.IDENTITY_FLAG,false),"quick slot contains the same grant and identity")
	check(not Departure.command(branch,working,"advance").is_empty() and branch.snapshot()==before,"reject both membership facts together")
	check(FileAccess.get_sha256(working)==live_hash and FileAccess.get_sha256(Policy.quick_path())==quick_hash and queued==Checkpoints.pending_quick,"overflow leaves both files and retry queue alone")
	check(MapLoadoutStore.load_into(branch,working).is_empty() and Departure.story(branch).active=="registration","original final line can still be loaded")
	Policy.auto_path = old_auto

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
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false,"quick_save":true,"auto_save":false})
	root.get_node("GameSettings").set_application_focus(true)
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
	check(map.content.get_node("Points/N07").position.is_equal_approx(Vector2(1248,1621)), "registration uses the relocated hall N07")
	for scene in Departure.SETTLEMENT_SCENES:
		var entry: Dictionary = Departure.data.scenes[scene]
		for i in entry.lines.size():
			if scene=="registration" and i==11:
				check(entry.line_speakers[i]=="base.npc.shenyanzhou" and entry.lines[i].contains("亲哥"), "Shen introduces his brother in person")
			elif entry.lines[i].begins_with("（"):
				check(entry.line_speakers[i]=="base.map_player.chen_yu", "scene observation uses player speaker")
		check(not str(entry.lines).contains("不用一直跟着我") and not str(entry.lines).contains("师弟"), "requested farewell and gender-neutral wording")
	check(str(Departure.data.scenes.residence.lines).contains("吐纳接着练") and str(Departure.data.scenes.residence.lines).contains("下回带来。医馆里答应过你的"), "Shen gives cultivation reminders")
	check(Departure.data.scenes.registration.lines[14].contains("叶掌柜和苏大夫") and Departure.data.scenes.registration.lines[15].contains("一定把话带到"), "the two recipients are explicitly entrusted")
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
	old_raw.quests[Departure.ID].dialogue_revision = 5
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
	prepare_starter_board(map.loadout)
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
	var reward := Departure.registration_reward()
	check(not map.loadout.owns_item(reward.item_id) and Departure.display_entry(map.loadout,{}).rewards==Departure.data.rewards,"passing the trial alone grants and reveals no board")
	# Follow the real route to the hall, revealing the return route in the same
	# way a player does; teleport-only fixtures leave its intervening edges hidden.
	place(map,TRIAL)
	for point: String in [OLD_HOUSE,SECT+".point.n04",SECT+".point.n06",HALL]:
		await walk_to(map,point)
		if map.travel.current_node_id!=point: quit(1); return
	check(Departure.story(map.loadout).active=="registration", "actual hall arrival starts registration")
	if Departure.story(map.loadout).active!="registration": quit(1); return
	check(map.travel.shortest_path(HALL,HOUSE).is_empty(), "residence stays closed until registration completes")
	check(map._try_start_event(HALL,"click",true), "actual hall interaction starts registration")
	check(Departure.story(map.loadout).active=="registration", "correct hall dialogue")
	for i in 3: map._advance_dialogue()
	check(map.dialogue.picture.visible and map.dialogue.picture.illustration.texture.resource_path=="res://assets/map-event-4-10a.webp", "registration displays adopted illustration")
	map.player.present(map.travel)
	await capture("01-registration")
	map = await reload_map(map)
	check(Departure.story(map.loadout).active=="registration" and Departure.story(map.loadout).line==3, "registration resumes exact line after disk reload")
	var old_line := Departure.story(map.loadout).duplicate(true)
	old_line.dialogue_revision = 6
	for i in 16:
		old_line.line = i
		var resumed := Departure.normalized(old_line)
		check(Departure.valid(old_line) and resumed.line==(i if i<4 else i+1) and resumed==Departure.normalized(resumed),"v6 registration preserves position "+str(i))
	map._advance_dialogue()
	var handoff := Departure.event("registration",map.loadout)
	check(handoff.lines[4].contains("听风") and handoff.line_speakers[4]=="base.npc.fangzhili","registrar explains the board with the identity token")
	for i in range(Departure.story(map.loadout).line,handoff.lines.size()-1): map._advance_dialogue()
	check(Departure.story(map.loadout).line==handoff.lines.size()-1,"ready to finish registration")
	verify_revision_limit(map.loadout)
	finish_failure(map)
	check(not map.loadout.has_reward(reward.id) and not map.loadout.owns_item(reward.item_id) and (map.reward_dialog==null or not map.reward_dialog.visible),"failed registration shows and grants nothing")
	map._advance_dialogue()
	check("registration" in Departure.story(map.loadout).done, "registration saved once")
	check(Departure.story(map.loadout).message_entrusted, "the brother's request persists with registration")
	check(map.loadout.narrative.flags.get(Departure.JOINED_FLAG,false) and map.loadout.narrative.flags.get(Departure.IDENTITY_FLAG,false), "membership and separate identity receipt saved together")
	check(Departure.story(map.loadout).token_received, "recommendation token remains separate")
	var expected: Dictionary = before_story.owned_units.duplicate()
	expected["reward.%s.0" % reward.id] = reward.item_id
	check(map.loadout.spirit_stones==before_story.spirit_stones and map.loadout.snapshot().owned_units==expected, "exactly one board and no currency change")
	check(map.loadout.board.id==before_story.board_id and map.loadout.snapshot().placements==before_story.placements,"receiving the board preserves the current layout")
	check(map.reward_dialog!=null and map.reward_dialog.visible and map.reward_dialog.card.entry.id==reward.item_id and map.reward_dialog.card.quantity_label.text=="+1","receipt shows the issued board")
	if map.reward_dialog==null or not map.reward_dialog.visible: quit(1); return
	var stored := disk()
	check(stored.owned_units==expected and MapLoadoutState.receipt_matches(stored.granted_rewards.get(reward.id),reward),"receipt and board already on disk")
	check(Departure.display_entry(map.loadout,{}).rewards[-1].badge_text=="已收","task panel shows collected reward")
	map._advance_dialogue()
	check(map.reward_dialog.visible and map.event_state.phase=="reward" and map.travel.paused,"delayed advance cannot dismiss the receipt or release movement")
	map.reward_dialog.accept_button.pressed.emit()
	check(not map.reward_dialog.visible and not map.event_state.is_active() and map.loadout.snapshot().owned_units==expected,"confirmation only closes")
	check_registration_board(map.loadout)
	target(map,HOUSE)
	check(map.travel.current_node_id==HALL and map.travel.mode=="idle", "registration leaves player at hall without auto movement")
	map.travel.advance(10.0)
	check(map.travel.current_node_id==HALL and map.travel.mode=="idle", "waiting after dialogue causes no movement")
	check(not Departure.command(map.loadout,save_path,"begin","registration").is_empty(), "duplicate registration cannot start")
	check(not Departure.command(map.loadout,save_path,"begin","residence").is_empty(), "residence cannot start while still at hall")
	# Registration reload stays at N07; the player chooses when to travel to N33.
	map = await reload_map(map)
	check(Departure.story(map.loadout).active.is_empty() and map.travel.current_node_id==HALL, "post-registration reload stays at last reached node without replay")
	check(map.loadout.snapshot().owned_units==expected and map.loadout.has_reward(reward.id),"reload does not pay twice")
	target(map,HOUSE)
	var home_path: Array[Dictionary] = map.travel.shortest_path(HALL,HOUSE)
	check(home_path.map(func(edge: Dictionary): return edge.to) == [SECT+".point.n06",SECT+".point.n04",HOUSE], "the revealed way home branches at N04")
	await walk_to(map,OLD_HOUSE)
	check(Departure.story(map.loadout).active.is_empty(), "old N03 no longer starts settlement")
	check(map.travel.request_destination(HOUSE), "residence remains reachable after reload")
	for i in 80:
		map.travel.advance(10.0)
		await settle()
		if map.travel.current_node_id==HOUSE: break
	check(map.travel.current_node_id==HOUSE and Departure.story(map.loadout).active=="residence", "real route arrival starts residence story")
	if Departure.story(map.loadout).active!="residence": quit(1); return
	check(map.dialogue.picture.requested_visible, "the room is already visible in the new first line")
	for i in 6: map._advance_dialogue()
	check(map.dialogue.picture.visible and map.dialogue.picture.illustration.texture.resource_path=="res://assets/map-event-4-10b.webp", "home illustration shows inside N33")
	map.player.present(map.travel)
	await capture("02-cultivation-reminder")
	map = await reload_map(map)
	check(Departure.story(map.loadout).active=="residence" and Departure.story(map.loadout).line==6, "residence resumes exact reminder after reload")
	for i in 3: map._advance_dialogue()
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
