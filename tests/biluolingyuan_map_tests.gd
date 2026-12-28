extends "res://tests/river_quest_tests.gd"

const ROAD := "base.map.quyu.qinglanshandao"
const CAVE := "base.map.quyu.biluolingyuan"
const SHRINE := "base.map.quyu.wumingjiuci"
const GUARD := "base.map_event.qinglanshandao.encounter_n18"

func cross(target: String) -> bool:
	var today := WorldCalendar.current_day(state.calendar)
	if not map.is_exit_open(): map._try_open_exit(map.travel.current_node_id)
	check(map.is_exit_open() and not map.exit_dialog.confirm_button.disabled, "available crossing to "+target)
	if failures: return false
	await map._complete_exit()
	map = current_scene
	state = map.loadout
	await settle()
	check(map.travel.current_node_id == target and not map.is_exit_open(), "arrival without bounce: "+target)
	check(WorldCalendar.current_day(state.calendar) == today+1, "one day per crossing")
	if map.is_exit_open(): print("BILUO transfer error: ",map.exit_dialog.error_label.text)
	return failures == 0

func check_nodes() -> void:
	var entrance := CAVE+".point.n05"
	var row := Catalog.new().describe(path,1)
	check(row.location=="碧落灵渊" and row.picture=="res://assets/map-worldmap-suolue-biluolingyuan.png","save uses the interior thumbnail")
	map._present_world_map()
	check(map.world_map.player_location_id=="base.world_location.qinglanshandao" and map.world_map.player_world_position==map.world_map.world_position_for(ROAD),"world view centers on the entrance")
	var panel: Control = map.world_map.sidebar
	check(panel.location_name.text==row.location and panel.picture.texture==load(row.picture),"interior details at the shared marker")
	check(panel.location_title.visible and panel.location_title.texture.atlas==load("res://assets/map-worldmap-title-biluolingyuan.png"),"interior gold title")
	check(map.status_header.map_title.texture.atlas==load("res://assets/map-title-biluolingyuan-complete.png"),"interior hanging plaque")
	var progress: Dictionary = map.world_map.catalog.region_progress("base.world_region.qinglanshanlu",{CAVE:[entrance]})
	check(progress.visited==1,"interior exploration in the mountain region")
	map.set_world_map_open(false)
	var navigation := preload("res://scripts/quests/quest_navigation.gd").new()
	check(navigation.exit_toward(CAVE,SHRINE).get("point_id")==entrance,"guide out through the mountains")
	check(navigation.exit_toward(SHRINE,CAVE).get("point_id")==SHRINE+".point.n01","no shortcut from the shrine")
	var shrine_exit: Dictionary = navigation.definitions[SHRINE].exits.filter(func(e): return e.point_id==SHRINE+".point.n26").front()
	check(shrine_exit.target_point==CAVE+".point.n06" and not map._exit_lock_hint(shrine_exit).is_empty(),"shrine gate locked")
	check(not preload("res://scripts/map/world_map_catalog.gd").music_for_map(CAVE).is_empty(),"travel music")
	var encounters := {
		26:"翠针灵蜂", 27:"刃尾岩蜥", 28:"鸣泉灵蟾",
		30:"鸣泉灵蟾", 31:"刃尾岩蜥", 32:"翠针灵蜂",
		33:"刃尾岩蜥", 34:"翠针灵蜂", 35:"鸣泉灵蟾"
	}
	check(map.travel.node_positions.size()==35 and map.content.get_node("Routes").get_child_count()==38,"layout counts")
	for removed in [CAVE+".point.n15", CAVE+".point.n29"]:
		check(not map.travel.node_positions.has(removed) and MapEventRegistry.encounter_at(removed).is_empty(), "retired point: "+removed)
	check(map.content.has_node("Routes/R11_N14_N03"), "west bank remains connected without a stop")
	check(map.travel.request_destination(CAVE+".point.n11"),"first trail revealed at entrance")
	map.travel.advance(30.0)
	check(map.travel.current_node_id==CAVE+".point.n11","walk into cave")
	map.travel.exploration_enabled = false
	var south_path := CAVE+".point.n37"
	check(not map.event_registry.by_point.has(south_path) and not map.content.has_node("Points/N37/Sign"),"ordinary stop on the south wall")
	var south: Array = map.travel.shortest_path(CAVE+".point.n11",CAVE+".point.n17")
	check(south.map(func(edge): return edge.to)==[south_path,CAVE+".point.n27",CAVE+".point.n17"],"south path passes the new stop before the lizard")
	var branch := CAVE+".point.n36"
	var shore := CAVE+".point.n16"
	check(map.travel.shortest_path(shore,branch).size()==1 and map.travel.shortest_path(branch,shore).size()==1,"short spur to the pool and back")
	check(map.travel.adjacency[branch].size()==1 and map.travel.shortest_path(shore,CAVE+".point.n07").size()==1,"the boss is a dead end off the south shore path")
	for point: String in map.travel.node_positions:
		if point!=entrance: check(not map.travel.shortest_path(entrance,point).is_empty(),"reachable: "+point)
	map.travel.exploration_enabled = true
	arrive(6)
	check(not map.is_exit_open() and map._try_open_exit(CAVE+".point.n06"),"array opens on request only")
	check(not map.is_exit_open() and map.event_state.phase=="dialogue","dormant array conceals destination")
	map._advance_dialogue()
	check(MapEventRegistry.encounter_at(branch).is_empty() and not map.content.has_node("Points/N36/Sign"),"no wild spawn or enemy sign at pool")
	var materials := ["jinwenjue","baisuihua","fuzhangguo","lingyu"]
	for i in range(1,5):
		arrive(i)
		var event: Dictionary = map.event_state.active_event()
		var item := "base.material."+str(materials[i-1])
		check(map.event_state.phase=="gathering" and event.get("item_id")==item,"gathering: "+item)
		check(not event.presentation.illustration.is_empty() and map.gathering_dialog.location_illustration.texture==load(event.presentation.illustration),"gathering scene: "+item)
		if failures: return
		map._cancel_gathering()
		var before: int = state.storage.quantities_by_item().get(item,0)
		var method := "base.gathering.mining_shallow" if i==4 else "base.gathering.quick"
		var error := MapGatheringRewards.prepare(state,event,method,path,RandomNumberGenerator.new())
		if error.is_empty(): error = MapGatheringRewards.claim(state,event,path)
		check(error.is_empty() and state.storage.quantities_by_item().get(item,0)>before,"bag: "+item+" "+error)
	arrive(7)
	check(map.event_state.phase=="rest" and map.rest_dialog.visible,"rest by pool")
	check(map.rest_dialog.illustration.texture==load("res://assets/tanchuang-huifu-biluolingyuan-lingtannanan.png"),"poolside rest scene")
	check(map.rest_dialog.rest_icon.texture.atlas==load("res://assets/tanchuang-huifu-biluolingyuan-lingtannanan-mid.png"),"poolside rest icon")
	map._cancel_rest()
	for i in range(8,11):
		arrive(i)
		check(map.event_state.phase=="chest_observation" and map.event_state.active_event().get("quality_mode")=="player_realm","realm chest %d"%i)
		map._open_chest()
		check(map.event_state.phase=="chest" and map.chest_dialog.visible,"open chest %d"%i)
		map._cancel_chest()
	var picture_number := 0
	for i in encounters:
		picture_number += 1
		var point_id := CAVE+".point.n%02d"%i
		var event := MapEventRegistry.encounter_at(point_id)
		arrive(i)
		var dialog: MapEncounterDialog = map.encounter_dialog
		check(dialog.visible and not dialog.fight_button.disabled and dialog.enemy_name.text == encounters[i], "active encounter "+point_id)
		check(dialog.loot_slots.size() == 4 and event.get("respawn_days") == 20, "drops and respawn "+point_id)
		var image: Texture2D = dialog.location_illustration.texture
		var expected := "res://assets/battle-biluolingyuan-%02d-N%d.png" % [picture_number,i]
		check(image != null and image.resource_path == expected, "location-specific encounter art "+point_id)
		map._retreat_encounter()
		var landing: String = map.travel.current_node_id
		check(not map.travel.paused and map.travel.adjacency[point_id].any(func(edge): return edge.to == landing), "retreat to adjacent point "+point_id)
		check(map.event_state.target_available(point_id), "retreat leaves enemy available "+point_id)

func check_battle(n: int, result: String) -> void:
	var point := CAVE+".point.n%d"%n
	var event := MapEventRegistry.encounter_at(point)
	var before := state.battle_rewards.size()
	arrive(n)
	await map._start_encounter_battle()
	check(current_scene != map, "enter "+point+" "+map.encounter_dialog.error_label.text)
	if failures: return
	var game: GameManager = current_scene.get_node("GameManager")
	var flow = current_scene.get_node("MapBattleReturn")
	game.set_process(false)
	check(game.enemy_id == event.enemy_id and game.simulation.state.phase == GameState.Phase.PREPARATION, "prepare "+point)
	var ui = current_scene.get_node("MainUI")
	check(ui.get_node("BattleBackground").texture.resource_path == game.enemies[0].definition.presentation.battle_background, "assigned battle scene "+point)
	game.start_battle()
	check(game.simulation.state.phase == GameState.Phase.BATTLE, "start "+point)
	if failures: return
	var won := result == "victory"
	if result == "retreat":
		check(game.request_retreat(), "request retreat")
		game._process(3)
	else:
		# Only the fourth (core) roll succeeds. Use the ordinary victory transaction.
		flow._loot_rolls.assign([.33, .33, .33, .329])
		var victim := game.enemies[0] if won else game.party[0]
		var attacker := game.party[0] if won else game.enemies[0]
		game.simulation.t01.direct_hp(victim, victim.hp, attacker, game.simulation.state.time_usec, "test")
		game._process(.1)
	check(game.simulation.state.finish_reason == result and flow.reward_error.is_empty(), "settle "+point+" "+result+" "+flow.reward_error)
	if failures: return
	var landing: String = point if won else flow.retreat_point_id
	var receipt: String = flow._battle_id
	var core: String = game.enemies[0].definition.loot[3].item_id
	var issue: String = await flow.return_to_map()
	check(issue.is_empty() and current_scene == map and map.travel.current_node_id == landing, "return "+point+" "+issue)
	check(state.battle_rewards.size() == before + int(won) and map.event_state.target_available(point) != won, "settled exactly once "+point)
	var ledger := state.achievements
	check(ledger.receipts.has("battle:" + receipt) == won, "achievement receipt only for victory "+point)
	check(ledger.counters.kills == before + int(won) and ledger.counters.flawless_kills == before + int(won), "one flawless kill per win "+point)
	if won:
		check(ledger.sets.enemy_kinds.has(event.enemy_id), "species registered "+event.enemy_id)
		check(state.battle_rewards.get(receipt,{}).get("drops") == [core], "core received "+core)
		check(state.encounter_cooldowns.get(event.id) == WorldCalendar.current_day(state.calendar) + 20, "independent deadline "+point)

func check_achievement_progress() -> void:
	# Nine ordinary encounters share three species. The guardian is a separate story battle.
	var expected := {"kills":9, "vitality":9, "species":3, "flawless":9, "bosses":0}
	var progress := {}
	for entry: Dictionary in map.get_achievement_view().entries:
		var key: String = entry.id.trim_prefix("base.achievement.")
		if expected.has(key): progress[key] = entry.current
		if key == "flawless":
			check(not entry.tiers[0].ready and not entry.tiers[0].completed, "nine wins do not unlock the tenth")
	check(progress == expected, "ancient tree progress after all nine encounters: "+str(progress))
	var copy: MapLoadoutState = MapLoadoutStore.candidate(state).state
	copy.achievements = MapLoadoutState.Achievements.initial()
	check(MapLoadoutStore.load_into(copy, path).is_empty(), "reload cave achievements")
	check(copy.achievements.counters.kills == 9 and copy.achievements.counters.flawless_kills == 9, "saved win counts")
	check(copy.achievements.sets.enemy_kinds == state.achievements.sets.enemy_kinds and copy.achievements.sets.strong_enemies.is_empty(), "saved species and challenge eligibility")

func numbered_layout(region: String, area: Rect2i, filename: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = area.size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var layout: Node2D = load("res://scenes/maps/"+region+"_layout.tscn").instantiate()
	layout.position = -Vector2(area.position)
	viewport.add_child(layout)
	for point in layout.get_node("Points").get_children():
		var label := Label.new()
		label.text = point.name
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = point.position+Vector2(-42,17)
		label.size = Vector2(84,34)
		label.z_index = 99
		label.add_theme_font_size_override("font_size",23)
		label.add_theme_color_override("font_outline_color",Color("171407"))
		label.add_theme_constant_override("outline_size",7)
		layout.add_child(label)
	await process_frame
	await RenderingServer.frame_post_draw
	var folder := "res://artifacts/biluolingyuan-20261227/"
	DirAccess.make_dir_recursive_absolute(folder)
	check(viewport.get_texture().get_image().save_png(folder+filename)==OK,"save "+filename)
	viewport.free()

func run() -> void:
	create_timer(100).timeout.connect(func(): quit(2))
	directory = "user://biluolingyuan-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	seed_quest_save(path,ROAD,18)
	await switch_to("qinglanshandao",18)
	if failures: quit(1); return
	state.encounter_cooldowns[GUARD] = WorldCalendar.current_day(state.calendar)+20
	map._sync_calendar(false)
	map.river_story_controller.refresh()
	map._place_after_encounter(ROAD+".point.n19")
	if not await cross(CAVE+".point.n05"): quit(1); return
	if DisplayServer.get_name()!="headless":
		await numbered_layout("biluolingyuan",Rect2i(0,0,2670,1780),"numbers.png")
		await numbered_layout("wumingjiuci",Rect2i(240,110,670,462),"shrine.png")
	check_nodes()
	if failures: quit(1); return
	for result in ["retreat", "defeat"]:
		await check_battle(26, result)
		if failures: quit(1); return
	for n in [26,27,28,30,31,32,33,34,35]:
		await check_battle(n, "victory")
		if failures: quit(1); return
	check_achievement_progress()
	check(state.advance_days(19,"base.test.wait").is_empty(),"wait 19 days")
	map._sync_calendar(false)
	check(not map.event_state.target_available(CAVE+".point.n26"),"ordinary enemy still absent")
	check(state.advance_days(1,"base.test.wait").is_empty(),"guard respawns while exploring")
	map._sync_calendar(false)
	check(map.event_state.target_available(CAVE+".point.n26") and not map.event_registry.by_point.has(CAVE+".point.n36"), "only ordinary enemies respawn on day 20")
	arrive(5)
	if not await cross(ROAD+".point.n19"): quit(1); return
	check(map.travel.hidden_points.has(ROAD+".point.n19"),"guard has returned")
	check(map.travel.request_destination(ROAD+".point.n18"),"can still leave the cave mouth")
	map.travel.advance(30.0)
	check(map.travel.current_node_id==ROAD+".point.n18" and map.encounter_dialog.visible,"return triggers guard")
	map._retreat_encounter()
	check(map.travel.current_node_id==ROAD+".point.n38" and not map.travel.request_destination(ROAD+".point.n19"),"bypass leads back to the coast without reopening gate")
	Meta.stop()
	map.deactivate_location()
	map.free()
	root.get_node("MapPresentation").music.stop()
	print("BILUO: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
