extends "res://tests/rest_first_visit_tests.gd"

func event_from(suffix: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/xiyuanyaopo_"+suffix+".json"))

func all_nodes(state: MapLoadoutState) -> void:
	var count := 0
	for filename in DirAccess.get_files_at("res://data/map_events"):
		if not filename.ends_with(".json"): continue
		var event: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/"+filename))
		if not event is Dictionary or event.get("type") != "gathering": continue
		var events := MapEventRegistry.new()
		check(events.configure([event],[event.point_id]).is_empty(),"configured gathering: "+filename)
		var runtime := MapEventState.new(events,{},{})
		runtime.gathering_introduced = func(id: String): return state.gathering_introduced.has(id)
		runtime.gathering_started.connect(func(id: String): MapGatheringRewards.mark_introduced(state,id))
		check(runtime.try_start(event.point_id,event.point_id,true,event.get("trigger","click")),"initial introduction: "+filename)
		runtime.close_gathering()
		check(not runtime.try_start(event.point_id,event.point_id,true,"arrival",true),"repeat suppressed even if discovery says first: "+filename)
		check(runtime.target_available(event.point_id),"known node remains available to tracking: "+filename)
		check(runtime.try_start(event.point_id,event.point_id,true,"click"),"manual reopen: "+filename)
		runtime.close_gathering()
		check(runtime.try_start(event.point_id,event.point_id,true,"arrival",false,true),"explicit story can reopen: "+filename)
		runtime.close_gathering()
		count += 1
	check(count > 20,"global gathering coverage")
	print("ALL GATHERING NODES: ",count)

func pass_through(map: Node, event: Dictionary) -> void:
	# Use the actual map's two edges around this node, excluding alternative
	# paths in the test fixture so that arriving at the middle node is certain.
	var edges: Array = map.travel.adjacency[event.point_id]
	if edges.size()<2: return
	var original: Dictionary = map.travel.adjacency.duplicate(true)
	var first: String = edges[0].to
	var last: String = edges[1].to
	for id: String in map.travel.adjacency:
		var kept: Array = []
		for edge: Dictionary in original[id]:
			if (id==event.point_id and edge.to in [first,last]) or (id in [first,last] and edge.to==event.point_id): kept.append(edge)
		map.travel.adjacency[id] = kept
	place(map,first)
	map.travel.exploration_enabled=false
	check(map.travel.request_destination(last),"route through known gathering")
	map.travel.advance(1000)
	check(map.travel.current_node_id==last and map.event_state.active_id!=event.id,"known gathering does not interrupt path (at %s, active %s)"%[map.travel.current_node_id,map.event_state.active_id])
	map.travel.adjacency=original
	if map.event_state.phase=="gathering": map._cancel_gathering()
	if map.event_state.phase=="encounter": map._retreat_encounter()
	if map.event_state.phase=="rest": map._cancel_rest()
	if map.event_state.phase in ["chest","chest_observation"]: map._cancel_chest()

func story_exception() -> void:
	var shrine: Node=await open_map("wumingjiuci")
	var ready: Dictionary=shrine.loadout.snapshot()
	for id: String in ready.quests[QuestState.ID].counts: ready.quests[QuestState.ID].counts[id]=1
	ready.quests[QuestState.ID].story=QuestStory.migrated({"counts":ready.quests[QuestState.ID].counts})
	ready.quests[RiverQuest.ID].done=["traces","injured","entrance"]
	check(shrine.loadout.restore(ready).is_empty(),"isolated root-discovery story fixture")
	var event: Dictionary=shrine.event_registry.events["base.map_event.wumingjiuci.gathering_n31"]
	MapGatheringRewards.mark_introduced(shrine.loadout,event.id)
	place(shrine,event.point_id)
	shrine._on_node_arrived(event.point_id)
	check(RiverQuest.story(shrine.loadout).active=="root_discovery" and (shrine.gathering_dialog==null or not shrine.gathering_dialog.visible),"story takes priority despite prior introduction")
	for unused in 12:
		if RiverQuest.story(shrine.loadout).active!="root_discovery": break
		shrine._advance_dialogue()
		await process_frame
	check(shrine.event_state.active_id==event.id and shrine.gathering_dialog.visible,"story completion explicitly opens known gathering")
	shrine._cancel_gathering()
	shrine._on_node_arrived(event.point_id)
	check(not shrine.event_state.is_active(),"completed story does not cause repeated gathering")
	await close_map(shrine)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	directory="res://artifacts/gathering-first-cycle-20261201/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Session.index_path=directory+"index.json"
	Slots.auto_path=directory+"auto.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	root.get_node("GameSettings").set_application_focus(true)
	var map: Node = await open_map("xiyuanyaopo")
	if not map.startup_error.is_empty(): quit(1); return
	var baseline: Dictionary=map.loadout.snapshot()
	baseline.owned_units={}
	baseline.placements=[]
	all_nodes(map.loadout)
	check(map.loadout.restore(baseline).is_empty(),"reset independent global coverage")
	var events: Array[Dictionary]=[]
	for suffix in ["gathering_n07","mining_n15","mining_n17"]:
		var event := event_from(suffix)
		events.append(event)
		var day := WorldCalendar.current_day(map.loadout.calendar)
		approach(map,event)
		check(map.event_state.active_id==event.id and map.gathering_dialog.visible and map.travel.paused,"first arrival pauses: "+suffix)
		map._cancel_gathering()
		check(not map.event_state.is_active() and not map.travel.paused,"cancel resumes")
		check(WorldCalendar.current_day(map.loadout.calendar)==day and not map.loadout.gathering_offers.has(event.id),"cancel consumes no days and no harvest")
		var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(map.inventory_save_path))
		check(saved.get("gathering_introduced",{}).has(event.id),"introduction already saved before gathering")
		approach(map,event)
		check(not map.event_state.is_active() and not map.travel.paused,"second arrival passes without harvesting")
		check(map.loadout.advance_days(31,"test.uncut."+suffix).is_empty(),"advance unharvested days")
		map._sync_calendar(false)
		approach(map,event)
		check(not map.event_state.is_active(),"time alone cannot reset an unharvested introduction")
		check(map._try_start_event(event.point_id,"click",true),"manual gathering opens")
		map._cancel_gathering()
		await pass_through(map,event)
	map._save_location()
	await close_map(map)
	MapEventState.begin_session()
	map=await open_map("xiyuanyaopo")
	for event in events:
		approach(map,event)
		check(not map.event_state.is_active(),"saved cancel remains quiet after scene/session reload")
		var method := "base.gathering.quick" if event.item_id=="base.material.kuaiye" else "base.gathering.mining_shallow"
		check(map._try_start_event(event.point_id,"click",true),"manual open before harvest")
		check(MapGatheringRewards.prepare(map.loadout,event,method,map.inventory_save_path,RandomNumberGenerator.new()).is_empty(),"prepare actual harvest")
		var pending: Dictionary=map.loadout.snapshot()
		var failed_before: Dictionary=map.loadout.snapshot()
		check(not MapGatheringRewards.claim(map.loadout,event,directory+"missing/fail.json").is_empty() and map.loadout.snapshot()==failed_before,"failed claim does not reset introduction")
		map.event_state.close_gathering()
		map.gathering_dialog.hide()
		map.travel.paused=false
		approach(map,event)
		check(not map.event_state.is_active(),"pending unclaimed harvest does not auto reopen")
		check(map._try_start_event(event.point_id,"click",true) and map.event_state.phase=="gathering_reward","manual click resumes exact pending harvest")
		map._accept_gathering()
		check(not map.loadout.gathering_introduced.has(event.id) and MapGatheringRewards.depleted(map.loadout,event),"claim resets next introduction but depletion blocks it")
		var cooldown: Dictionary=map.loadout.snapshot()
		check(map.loadout.advance_days(29,"test.wait29."+event.id).is_empty(),"advance29")
		map._sync_calendar(false)
		approach(map,event)
		check(not map.event_state.is_active(),"day29 remains depleted")
		check(map.loadout.advance_days(1,"test.wait30."+event.id).is_empty(),"advance30")
		map._sync_calendar(false)
		map._save_location()
		await close_map(map)
		MapEventState.begin_session()
		map=await open_map("xiyuanyaopo")
		approach(map,event)
		check(map.gathering_dialog.visible and map.event_state.active_id==event.id,"restored resource introduces once after reload")
		map._cancel_gathering()
		approach(map,event)
		check(not map.event_state.is_active() and not map.travel.paused,"second visit in refreshed cycle passes without gathering")
		check(map._try_start_event(event.point_id,"click",true),"refreshed known node manually opens")
		map._cancel_gathering()
		var current: Dictionary=map.loadout.snapshot()
		check(map.loadout.restore(cooldown).is_empty() and not map.loadout.gathering_introduced.has(event.id),"older cooldown snapshot restores its own cycle")
		pending.erase("gathering_introduced")
		check(map.loadout.restore(pending).is_empty() and map.loadout.gathering_introduced.has(event.id),"legacy pending result proves introduction")
		check(map.loadout.restore(current).is_empty(),"restore current cycle")
		for invalid in [[],{event.id:false},{event.id:1},{"bad":true}]:
			var corrupt: Dictionary=current.duplicate(true)
			corrupt.gathering_introduced=invalid
			check(not map.loadout.restore(corrupt).is_empty() and map.loadout.snapshot()==current,"corrupt introduction rejected atomically")
		map._sync_calendar(false)
	# A new/older save must not inherit another save's seen nodes.
	check(map.loadout.restore(baseline).is_empty() and map.loadout.gathering_introduced.is_empty(),"independent save resets introductions")
	map._sync_calendar(false)
	approach(map,events[0])
	check(map.event_state.active_id==events[0].id,"independent save gets its own first arrival")
	map._cancel_gathering()
	MapLoadoutStore.SaveMetadata.stop()
	await close_map(map)
	await story_exception()
	print("GATHERING FIRST CYCLE: %d checks; %d failures; %s"%[checks,failures,directory])
	quit(1 if failures else 0)
