extends SceneTree

const OUT := "res://artifacts/gathering-respawn-20261129/"
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",message)

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	AudioServer.set_bus_mute(0,true)
	MapLoadoutStore.GameSaveSession.index_path = OUT+"index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"registry loads")
	var made := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(made.error.is_empty(),"state config")
	var state: MapLoadoutState = made.state
	check(MapLoadoutStore.load_into(state,"").is_empty(),"isolated growth")
	var initial := state.snapshot()
	initial.owned_units = {}
	initial.placements = []
	var rng := RandomNumberGenerator.new()
	var waiting_snapshot := {}
	var herb := {}
	for suffix in ["gathering_n07","mining_n15","mining_n17"]:
		check(state.restore(initial).is_empty(),"reset "+suffix)
		var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/xiyuanyaopo_"+suffix+".json"))
		var method := "base.gathering.deep" if suffix.begins_with("gathering") else "base.gathering.mining_shallow"
		check(MapGatheringRewards.prepare(state,event,method,OUT+"working.json",rng).is_empty(),"prepare "+suffix)
		var pending := MapGatheringRewards.pending(state,event)
		check(not pending.has("ready_day"),"pending has no cooldown")
		check(state.advance_days(31,"test.pending_wait").is_empty(),"wait pending")
		check(MapGatheringRewards.pending(state,event)==pending,"pending quantity retained beyond 30 days")
		var before := state.snapshot()
		check(not MapGatheringRewards.claim(state,event,OUT+"missing/save.json").is_empty() and state.snapshot()==before,"failed claim atomic")
		var claim_day := WorldCalendar.current_day(state.calendar)
		var claim_error := MapGatheringRewards.claim(state,event,OUT+"working.json")
		check(claim_error.is_empty(),"claim "+suffix+": "+claim_error)
		if not claim_error.is_empty(): quit(1); return
		check(state.gathering_offers[event.id].ready_day==claim_day+30,"deadline 30 days from claim")
		check(MapGatheringRewards.depleted(state,event),"exhausted on claim")
		before = state.snapshot()
		check(MapGatheringRewards.claim(state,event,OUT+"working.json").is_empty() and state.snapshot()==before,"duplicate claim cannot extend wait or grant twice")
		check(state.advance_days(29,"test.wait29").is_empty(),"advance29")
		check(MapGatheringRewards.depleted(state,event),"day29 unavailable")
		before = state.snapshot()
		check(not MapGatheringRewards.prepare(state,event,method,OUT+"working.json",rng).is_empty() and state.snapshot()==before,"early collection rejected without costs")
		check(MapLoadoutStore.save(state,OUT+"working.json").is_empty(),"save waiting")
		check(MapLoadoutStore.load_into(state,OUT+"working.json").is_empty() and state.gathering_offers[event.id].ready_day==claim_day+30,"reload does not reset deadline")
		if suffix.begins_with("gathering"):
			waiting_snapshot = state.snapshot()
			herb = event
		check(state.advance_days(1,"test.wait30").is_empty(),"advance30")
		check(not MapGatheringRewards.depleted(state,event) and MapGatheringRewards.pending(state,event).is_empty(),"day30 available without replaying old loot")
		before = state.snapshot()
		check(not MapGatheringRewards.prepare(state,event,method,OUT+"missing/save.json",rng).is_empty() and state.snapshot()==before,"failed next cycle atomic")
		check(MapGatheringRewards.prepare(state,event,method,OUT+"working.json",rng).is_empty(),"next cycle prepares")
		var next := MapGatheringRewards.pending(state,event)
		check(next.id!=pending.id and state.has_reward(pending.id) and not next.has("ready_day"),"new receipt and old grant retained")
		check(MapGatheringRewards.claim(state,event,OUT+"working.json").is_empty(),"next cycle claims")
		check(state.gathering_offers[event.id].ready_day==WorldCalendar.current_day(state.calendar)+30,"next cycle deadline")
		# Legacy migration is written to working saves once, but snapshot sources stay untouched.
		var legacy := state.snapshot()
		legacy.gathering_offers[event.id].erase("ready_day")
		var legacy_path := OUT+"legacy.json"
		var file := FileAccess.open(legacy_path,FileAccess.WRITE)
		file.store_string(JSON.stringify(legacy)); file.close()
		check(MapLoadoutStore.load_into(state,legacy_path).is_empty(),"legacy adoption")
		var deadline: int = state.gathering_offers[event.id].ready_day
		var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(legacy_path))
		check(disk.gathering_offers[event.id].ready_day==deadline,"legacy deadline persisted")
		check(state.advance_days(5,"test.legacy5").is_empty() and MapLoadoutStore.save(state,legacy_path).is_empty(),"save legacy elapsed days")
		check(MapLoadoutStore.load_into(state,legacy_path).is_empty() and state.gathering_offers[event.id].ready_day==deadline,"legacy reload never extends wait")
		for invalid in [-1, 1.5, WorldCalendar.MAX_DAY+1, "30"]:
			var corrupt := state.snapshot()
			corrupt.gathering_offers[event.id].ready_day=invalid
			before=state.snapshot()
			check(not state.restore(corrupt).is_empty() and state.snapshot()==before,"bad deadline rejected atomically")
	# Actual map startup and calendar synchronization restore signs and event entry.
	var map = load("res://scenes/maps/xiyuanyaopo.tscn").instantiate()
	map.inventory_save_path=""
	map.defer_map_music=true
	root.add_child(map)
	for i in 6: await process_frame
	check(map.startup_error.is_empty(),"actual map startup")
	map.set_process(false)
	check(map.loadout.restore(waiting_snapshot).is_empty(),"map waiting state")
	map._sync_calendar(false)
	var sign: CanvasItem
	for point in map.content.get_node("Points").get_children():
		if point.point_id==herb.point_id: sign=point.get_node("Sign")
	check(map.event_state.completed.has(herb.id) and sign!=null and not sign.visible,"day29 map exhausted and sign hidden")
	check(map.loadout.advance_days(1,"test.map30").is_empty(),"map day30")
	map._sync_calendar(false)
	check(not map.event_state.completed.has(herb.id) and sign.visible,"day30 restores event and sign")
	var rebuilt := MapEventState.new(map.event_registry)
	check(not rebuilt.completed.has(herb.id),"map reconstruction keeps restored node")
	map.travel.current_node_id=herb.point_id
	map.travel.map_position=map.travel.node_positions[herb.point_id]
	map.travel.stop_at_current_node()
	map.player.position=map.travel.map_position
	check(map._start_registered_event(herb.point_id,"click",true) and map.event_state.phase=="gathering","restored node opens gathering")
	map._cancel_gathering()
	MapLoadoutStore.SaveMetadata.stop()
	map.queue_free()
	for i in 4: await process_frame
	print("GATHERING RESPAWN: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
