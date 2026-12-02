extends SceneTree
const OUT := "res://artifacts/xiyuanyaopo-n21-20261129/"
const MAP := "base.map.quyu.xiyuanyaopo"
const POINT := MAP+".point.n21"
const EVENT := "base.map_event.xiyuanyaopo.gathering_n21"
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",message)
func settle() -> void:
	for i in 6: await process_frame
func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	MapLoadoutStore.GameSaveSession.index_path=OUT+"index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	var map=load("res://scenes/maps/xiyuanyaopo.tscn").instantiate()
	map.inventory_save_path=""
	map.defer_map_music=true
	root.add_child(map)
	await settle()
	check(map.startup_error.is_empty(),"actual map startup: "+map.startup_error)
	if not map.startup_error.is_empty(): quit(1); return
	map.set_process(false)
	check(map.travel.node_positions.size()==21 and map.content.get_node("Routes").get_child_count()==20,"21 nodes / 20 routes")
	var point=map.content.get_node("Points/N21")
	check(point.position.distance_to(Vector2(785.2385,412.7157))<0.01,"red dot on original path")
	check(point.location_note=="岩荫草丛" and point.get_node("Sign/EventIcon").texture==map.content.get_node("Points/N07/Sign/EventIcon").texture,"plant sign and place name")
	check(map.event_registry.by_point[POINT]==EVENT,"new node event mapping")
	var event: Dictionary=map.event_registry.events[EVENT]
	check(event.item_id=="base.material.zhixuecao" and event.trigger=="arrival","blood herb arrival event")
	check(map.event_registry.events.size()==11,"eleven events preserve existing")
	# Inspect authored topology independently of this empty test save's fog of war.
	map.travel.exploration_enabled=false
	var walk: Array=map.travel.shortest_path(MAP+".point.n09",MAP+".point.n10")
	check(walk.size()==2 and walk[0].to==POINT and walk[1].from==POINT,"N09 to N10 passes N21")
	check(map.travel.shortest_path(MAP+".point.n10",MAP+".point.n09").size()==2,"bidirectional connection")
	for id: String in map.travel.node_positions:
		check(id==MAP+".point.n01" or not map.travel.shortest_path(MAP+".point.n01",id).is_empty(),"exit reaches "+id)
	for name in ["R09_N09_N21","R20_N21_N10"]:
		var route=map.content.get_node("Routes/"+name)
		check(route.curve.get_point_position(0).distance_to(route.get_node(route.start_point).position)<0.01,"route start "+name)
		check(route.curve.get_point_position(route.curve.point_count-1).distance_to(route.get_node(route.end_point).position)<0.01,"route end "+name)
	verify_quest_gate(map)
	for p: MapRoutePoint in map.content.get_node("Points").get_children(): p.present_exploration(true,true)
	for r: MapRoute in map.content.get_node("Routes").get_children(): r.present_exploration(true,false,false,72)
	if DisplayServer.get_name()!="headless":
		map.zoom_factor=1.5
		map._fit_map()
		map.content.position=map.map_viewport.size*0.5-point.position*map.content.scale
		map._clamp_position()
		await settle()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT+"node.png")
	map.travel.current_node_id=POINT
	map.travel.map_position=point.position
	map.travel.stop_at_current_node()
	map.player.position=point.position
	check(map._try_start_event(POINT,"arrival",true),"arriving opens popup")
	await settle()
	var dialog: MapGatheringDialog=map.gathering_dialog
	check(dialog.heading.text=="岩荫草丛" and dialog.herb_name.text=="止血草","place and herb copy")
	check(dialog.location_illustration.texture.resource_path==event.presentation.illustration,"adopted user image")
	check(dialog.location_illustration.texture.get_image().has_mipmaps(),"image mipmaps")
	check(dialog.location_frame.z_index>dialog.location_illustration.z_index,"inner frame above illustration")
	for i in 3:
		dialog.select_method(i)
		check(not dialog.method_note.text.is_empty(),"three method notes "+str(i))
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT+"popup.png")
	map._cancel_gathering()
	if DisplayServer.get_name()=="headless":
		var state: MapLoadoutState=map.loadout
		var empty:=state.snapshot()
		empty.owned_units={}
		empty.placements=[]
		check(state.restore(empty).is_empty(),"isolated empty bag")
		check(MapGatheringRewards.prepare(state,event,"base.gathering.quick",OUT+"working.json",RandomNumberGenerator.new()).is_empty(),"new node collects")
		check(MapGatheringRewards.claim(state,event,OUT+"working.json").is_empty(),"new node grants herbs")
		var offer: Dictionary=state.gathering_offers[EVENT]
		check(offer.item_id=="base.material.zhixuecao" and state.has_reward(offer.id),"correct persistent harvest")
		check(MapGatheringRewards.depleted(state,event) and int(offer.ready_day)==WorldCalendar.current_day(state.calendar)+30,"new node follows 30 day rule")
		check(MapLoadoutStore.load_into(state,OUT+"working.json").is_empty() and MapGatheringRewards.depleted(state,event),"new receipt reloads")
		check(state.advance_days(30,"test.n21_30").is_empty(),"advance30")
		map._sync_calendar(false)
		check(not MapGatheringRewards.depleted(state,event) and not map.event_state.completed.has(EVENT),"new node restores")
	MapLoadoutStore.SaveMetadata.stop()
	map.queue_free()
	await settle()
	print("XIYUANYAOPO N21: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func verify_quest_gate(map: Node) -> void:
	var state: MapLoadoutState=map.loadout
	var fresh:=state.snapshot()
	fresh.quests[HerbQuest.ID]=HerbQuest.initial()
	fresh.narrative.flags[HerbQuest.ACCEPTED_FLAG]=true
	check(state.restore(fresh).is_empty(),"restore unaccepted quest with stale flag")
	check(not state.narrative.flags[HerbQuest.ACCEPTED_FLAG],"unaccepted quest removes stale unlock")
	check(map.sign_motion.signs[POINT].finished,"first visit hides herb sign")
	check(not map.event_state.target_available(POINT),"first visit has no resource target")
	check(not map._try_start_event(POINT,"arrival",true),"first visit cannot open gathering")
	map._on_encounter_changed(EVENT,false)
	check(map.sign_motion.signs[POINT].finished and not map.content.get_node("Points/N21/Sign").visible,"resource refresh cannot reveal quest-locked sign")
	var intro:=state.snapshot()
	intro.map_location=HerbQuest.data.clinic.duplicate(true)
	intro.quests[HerbQuest.ID].active="intro"
	intro.quests[HerbQuest.ID].line=HerbQuest.data.scenes.intro.lines.size()-1
	intro.quests[HerbQuest.ID].location=HerbQuest.data.clinic.duplicate(true)
	check(state.restore(intro).is_empty(),"restore unfinished introduction")
	check(not map.event_state.target_available(POINT) and map.sign_motion.signs[POINT].finished,"last line still locks source until dialogue ends")
	check(HerbQuest.command(state,OUT+"acceptance.json","advance").is_empty(),"finish actual introduction command")
	check(HerbQuest.accepted(state) and state.narrative.flags[HerbQuest.ACCEPTED_FLAG],"acceptance rebuilds access flag")
	check(map.event_state.target_available(POINT) and not map.sign_motion.signs[POINT].finished,"acceptance opens source and sign immediately")
	var old:=state.snapshot()
	old.map_location=fresh.map_location.duplicate(true)
	old.narrative.flags.erase(HerbQuest.ACCEPTED_FLAG)
	check(state.restore(old).is_empty(),"restore older accepted save without new flag")
	check(state.narrative.flags[HerbQuest.ACCEPTED_FLAG] and map.event_state.target_available(POINT),"older accepted save migrates access")
	var complete:=state.snapshot()
	complete.quests[HerbQuest.ID].completed=true
	complete.narrative.flags.erase(HerbQuest.ACCEPTED_FLAG)
	check(state.restore(complete).is_empty() and map.event_state.target_available(POINT),"completed task retains source access")
	check(state.restore(old).is_empty(),"restore accepted gathering fixture")
	check(HerbQuest.configuration_error().is_empty(),"dialogue speaker counts remain valid")
	var lines: String=" ".join(HerbQuest.data.scenes.intro.lines)
	check(lines.contains("青石河湾") and lines.contains("溪源药坡") and lines.contains("岩荫草丛"),"dialogue names both authored sources")
	check(HerbQuest.data.objectives[0].targets.size()==2,"both sources registered for cross-map guidance")
