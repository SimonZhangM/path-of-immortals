extends SceneTree
const Session = preload("res://scripts/entry/game_save_session.gd")
const OUT := "res://artifacts/save05-gathering-20261129/"
var checks := 0
var failures := 0
var map: Control
var serial := 0

func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: "+label)
func settle() -> void:
	for unused in 4: await process_frame
func place(point_id: String) -> void:
	map.travel.current_node_id=point_id
	map.travel.map_position=map.travel.node_positions[point_id]
	map.travel.stop_at_current_node()
	map.player.position=map.travel.map_position
func sign_for(point_id: String) -> CanvasItem:
	for point in map.content.get_node("Points").get_children():
		if point.point_id==point_id: return point.get_node("Sign")
	return null
func load_snapshot(raw: Dictionary) -> void:
	serial+=1
	var path := OUT+"input-%d.json" % serial
	var manual:=raw.duplicate(true)
	manual.save_info=manual.get("save_info",{}).duplicate(true)
	manual.save_info.save_kind="manual"
	check(Session.Files.write(path,manual)==OK,"isolated snapshot written")
	var input_hash:=FileAccess.get_sha256(path)
	Session.clear_selection()
	var router = load("res://scripts/map/map_session_start.gd").new()
	router._started=true
	router.inventory_save_path=path
	router.defer_map_music=true
	root.add_child(router)
	await router._start_with_loading(true)
	await settle()
	map=current_scene
	check(map!=null and map.get("event_state")!=null and map.startup_error.is_empty(),"actual resume startup")
	if map==null or map.get("event_state")==null: quit(1); return
	map.set_process(false)
	map.quest_story_controller.set_process(false)
	check(FileAccess.get_sha256(path)==input_hash,"input snapshot not rewritten: "+path)
func unload_map() -> void:
	MapLoadoutStore.SaveMetadata.stop()
	map.queue_free()
	await settle()
	map=null

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	DirAccess.make_dir_recursive_absolute(OUT)
	Session.index_path=OUT+"index.json"
	Session.Slots.auto_path=OUT+"auto.json"
	Session.clear_selection()
	var source := OS.get_environment("GATHERING_SAVE_FIXTURE")
	var raw: Dictionary
	if not source.is_empty(): raw=Session.Files.read(source)
	else:
		var registry:=ContentRegistry.new()
		check(registry.load_base_content(),"fixture registry")
		var state: MapLoadoutState=MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag")).state
		var rng:=RandomNumberGenerator.new()
		for node in ["07","13"]:
			var event: Dictionary=Session.Files.read("res://data/map_events/xiyuanyaopo_gathering_n%s.json" % node)
			check(MapGatheringRewards.prepare(state,event,"base.gathering.deep",OUT+"fixture.json",rng).is_empty(),"fixture harvest")
			check(MapGatheringRewards.claim(state,event,OUT+"fixture.json").is_empty(),"fixture claim")
		raw=state.snapshot()
		raw.map_location={"map_id":"base.map.quyu.xiyuanyaopo","point_id":"base.map.quyu.xiyuanyaopo.point.n17"}
	var untouched:=raw.duplicate(true)
	# Simulate stale depletion from a different loaded timeline, including an unharvested point.
	MapEventState.session_completed["base.map_event.xiyuanyaopo.gathering_n12"]=true
	await load_snapshot(raw)
	var harvested: Array[Dictionary]=[]
	for event: Dictionary in map.event_registry.events.values():
		if event.type!="gathering" or not MapEventRegistry.is_unlocked(map.loadout, event): continue
		var depleted:=MapGatheringRewards.depleted(map.loadout,event)
		check(map.event_state.completed.has(event.id)==depleted,"saved depletion: "+event.id)
		check(sign_for(event.point_id).visible!=depleted,"sign matches receipt: "+event.id)
		place(event.point_id)
		check(map._start_registered_event(event.point_id,"click",true)!=depleted,"popup matches receipt: "+event.id)
		if depleted:
			harvested.append(event)
			var before: Dictionary=map.loadout.snapshot()
			check(not MapGatheringRewards.prepare(map.loadout,event,"base.gathering.deep",OUT+"working.json",RandomNumberGenerator.new()).is_empty(),"direct duplicate collection rejected")
			check(map.loadout.snapshot()==before,"rejected collection leaves time and inventory unchanged")
		else: map._cancel_gathering()
	check(harvested.size()==2,"save 05 has two harvested herb nodes")
	for key: String in raw.quests[QuestState.ID].counts:
		check(int(map.loadout.quests[QuestState.ID].counts[key])==int(raw.quests[QuestState.ID].counts[key]),"quest count preserved: "+key)
	# Reconstructing a normal map must keep the same exhausted points.
	var ordinary:=MapEventState.new(map.event_registry)
	for event: Dictionary in harvested:
		check(ordinary.completed.has(event.id),"map travel retains saved depletion")
	# Both ore items and spirit-stone currency use the same persisted depletion rule.
	var mines: Array[Dictionary]=[]
	var pending_offers: Dictionary={}
	var rng:=RandomNumberGenerator.new()
	for node in ["15","17"]:
		var mine: Dictionary=map.event_registry.events["base.map_event.xiyuanyaopo.mining_n"+node]
		mines.append(mine)
		check(MapGatheringRewards.prepare(map.loadout,mine,"base.gathering.mining_shallow",OUT+"working.json",rng).is_empty(),"prepare unmined node: "+node)
		pending_offers[mine.id]=MapGatheringRewards.pending(map.loadout,mine)
		check(not pending_offers[mine.id].is_empty() and not MapGatheringRewards.depleted(map.loadout,mine),"unclaimed result remains available: "+node)
	var pending: Dictionary=map.loadout.snapshot()
	for mine: Dictionary in mines:
		var before: Dictionary=map.loadout.snapshot()
		check(not MapGatheringRewards.claim(map.loadout,mine,OUT+"missing/save.json").is_empty() and map.loadout.snapshot()==before,"failed claim does not exhaust node: "+mine.id)
		check(MapGatheringRewards.claim(map.loadout,mine,OUT+"working.json").is_empty(),"claim mining result: "+mine.id)
		check(MapGatheringRewards.depleted(map.loadout,mine) and map.event_state.completed.has(mine.id),"successful claim exhausts mine: "+mine.id)
	var claimed: Dictionary=map.loadout.snapshot()
	await unload_map()
	await load_snapshot(claimed)
	for mine: Dictionary in mines:
		check(map.event_state.completed.has(mine.id) and not sign_for(mine.point_id).visible,"mine exhaustion survives reload: "+mine.id)
		var before: Dictionary=map.loadout.snapshot()
		check(not MapGatheringRewards.prepare(map.loadout,mine,"base.gathering.mining_shallow",OUT+"working.json",rng).is_empty() and before==map.loadout.snapshot(),"depleted mine cannot charge days or grant again")
	# Restoring a pending snapshot must undo newer depletion without losing or rerolling loot.
	check(map.loadout.restore(pending).is_empty(),"restore earlier pending snapshot")
	map._sync_calendar(false)
	for mine: Dictionary in mines:
		check(not map.event_state.completed.has(mine.id),"pending snapshot clears later exhaustion: "+mine.id)
		place(mine.point_id)
		check(map._start_registered_event(mine.point_id,"click",true) and map.event_state.phase=="gathering_reward","pending reward resumes directly")
		check(MapGatheringRewards.pending(map.loadout,mine)==pending_offers[mine.id],"pending quantity and receipt unchanged")
		# Test navigation without acknowledging the result; normal dismissal claims it.
		map.event_state.close_gathering()
		map.gathering_result.hide()
	await unload_map()
	# A genuine earlier timeline has no harvest offers or receipts, even if herbs were bought.
	var earlier:=untouched.duplicate(true)
	for event: Dictionary in harvested:
		var offer: Dictionary=earlier.gathering_offers[event.id]
		earlier.granted_rewards.erase(offer.id)
		earlier.gathering_offers.erase(event.id)
	await load_snapshot(earlier)
	for event: Dictionary in harvested:
		check(not map.event_state.completed.has(event.id) and sign_for(event.point_id).visible,"earlier save restores unharvested sign")
		place(event.point_id)
		check(map._start_registered_event(event.point_id,"click",true) and map.event_state.phase=="gathering","earlier save allows collection")
		map._cancel_gathering()
	for mine: Dictionary in mines:
		check(not map.event_state.completed.has(mine.id) and sign_for(mine.point_id).visible,"pre-mining snapshot restores mine sign")
		place(mine.point_id)
		check(map._start_registered_event(mine.point_id,"click",true) and map.event_state.phase=="gathering","pre-mining snapshot permits mining")
		map._cancel_gathering()
	check(raw==untouched,"source fixture kept unchanged")
	await unload_map()
	print("Gathering save depletion: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
