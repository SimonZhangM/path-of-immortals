extends SceneTree
## Focused reward tests. All state and saves are isolated; no mouse simulation.
const GUIDE := "base.map_item.training_guide_stone"
const OUT := "res://artifacts/chest-location-pools-20261129/"
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func fixture(state: MapLoadoutState, initial: Dictionary, realm: int) -> void:
	var raw:=initial.duplicate(true)
	raw.growth=CultivationGrowth.initial(realm)
	raw.erase("learning")
	check(state.restore(raw).is_empty(),"isolated realm fixture %d"%realm)

func read_event(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/"+name+".json"))

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path=OUT+"index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	AudioServer.set_bus_mute(0,true)
	var registry:=ContentRegistry.new()
	check(registry.load_base_content(),"content registry")
	var made:=MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(made.error.is_empty(),"isolated loadout")
	if not made.error.is_empty(): quit(1);return
	var state: MapLoadoutState=made.state
	var initial:=state.snapshot()
	var rng:=RandomNumberGenerator.new()
	rng.seed=291129
	var generic:=read_event("qingshihewan_chest_n22")
	var artifact_pool:=MapChestRewards.pool_definition("base.chest_pool.artifacts")
	var counts: Dictionary={}
	for roll in 100:
		var id: String=MapChestRewards.pool_for_roll(roll).id
		counts[id]=int(counts.get(id,0))+1
	check(counts=={"base.chest_pool.equipment":40,"base.chest_pool.consumables":40,"base.chest_pool.artifacts":20},"ordinary random weights unchanged; fixed pools excluded")
	for realm in [0,1]:
		fixture(state,initial,realm)
		for filename in DirAccess.get_files_at("res://data/map_events"):
			if not filename.ends_with(".json"): continue
			var event:=read_event(filename.get_basename())
			if event.get("type")!="chest": continue
			check(MapChestRewards.configuration_error(state,event).is_empty(),"valid chest at realm %d: %s"%[realm,filename])
		var slots:=MapChestRewards.candidates(state,generic,artifact_pool)
		check((GUIDE in slots[0])==(realm>=1) and (GUIDE in slots[1])==(realm>=1),"guide restricted in both chest slots until qi")
	fixture(state,initial,0)
	check(state.reward_candidate({"id":"base.map_reward.test.story_guide","item_id":GUIDE,"quantity":1}).error.is_empty(),"story gift remains available before qi")
	var other: String=MapChestRewards.candidates(state,generic,artifact_pool)[0][0]
	var legacy:=state.snapshot()
	legacy.chest_offers={generic.reward_id:{"version":2,"pool_id":artifact_pool.id,"items":[GUIDE,other]}}
	check(state.restore(legacy).is_empty(),"old guide offer remains loadable")
	var before:=state.snapshot()
	check(not MapChestRewards.claim(state,generic,0,"").is_empty() and state.snapshot()==before,"stale guide cannot be claimed while mortal")
	check(not MapChestRewards.ensure_offer(state,generic,OUT+"missing/save.json",rng).is_empty() and state.snapshot()==before,"failed migration save leaves offer intact")
	check(MapChestRewards.ensure_offer(state,generic,OUT+"mortal.json",rng).is_empty(),"mortal old offer repaired atomically")
	var safe:=MapChestRewards.items(state,generic)
	check(not GUIDE in safe and safe[1]==other and safe[0]!=safe[1],"only ineligible slot replaced; other choice retained")
	check(MapChestRewards.ensure_offer(state,generic,"",rng).is_empty() and MapChestRewards.items(state,generic)==safe,"valid offer stable on reopen")
	fixture(state,initial,1)
	legacy=state.snapshot()
	legacy.chest_offers={generic.reward_id:{"version":2,"pool_id":artifact_pool.id,"items":[GUIDE,other]}}
	check(state.restore(legacy).is_empty(),"qi legacy offer loads")
	check(MapChestRewards.ensure_offer(state,generic,"",rng).is_empty() and MapChestRewards.items(state,generic)[0]==GUIDE,"qi guide offer stays available")
	check(MapChestRewards.claim(state,generic,0,OUT+"qi.json").is_empty(),"qi guide can actually be claimed")
	var after_claim:=state.snapshot()
	check(not MapChestRewards.claim(state,generic,1,"").is_empty() and state.snapshot()==after_claim,"other choice cannot also be collected")
	for pair: Array in [["qingshihewan_chest_n27","weapon","weapons"],["qingshihewan_chest_n14","armor","armor"],["xiyuanyaopo_chest_n05","weapon","weapons"]]:
		var event:=read_event(pair[0])
		check(event.pool_id=="base.chest_pool."+pair[2],"location pool binding: "+pair[0])
		for realm in [0,1]:
			fixture(state,initial,realm)
			legacy=state.snapshot()
			legacy.chest_offers={event.reward_id:{"version":2,"pool_id":artifact_pool.id,"items":[GUIDE,other]}}
			check(state.restore(legacy).is_empty(),"location old offer loads")
			before=state.snapshot()
			check(not MapChestRewards.claim(state,event,1,"").is_empty() and state.snapshot()==before,"wrong-category legacy offer cannot be claimed")
			check(not MapChestRewards.ensure_offer(state,event,OUT+"missing/save.json",rng).is_empty() and state.snapshot()==before,"failed location migration is atomic")
			var path: String=OUT+pair[0]+"-%d.json"%realm
			check(MapChestRewards.ensure_offer(state,event,path,rng).is_empty(),"location category offer created")
			var options:=MapChestRewards.items(state,event)
			check(options.size()==2 and options[0]!=options[1] and options.all(func(id):return state.records[id].category==pair[1] and state.records[id].quality=="下品"),"two distinct lower-grade "+pair[1])
			check(MapChestRewards.ensure_offer(state,event,"",rng).is_empty() and MapChestRewards.items(state,event)==options,"fixed location offer stable on reopen")
			var reload:=MapLoadoutStore.candidate(state)
			check(reload.error.is_empty() and MapLoadoutStore.load_into(reload.state,path).is_empty() and MapChestRewards.items(reload.state,event)==options,"fixed pool persists and reloads")
			if DisplayServer.get_name()!="headless" and realm==0: await preview(state,event,pair[0])
			check(MapChestRewards.claim(state,event,1,path).is_empty(),"selected location reward claimed")
			check(state.carried_owned().values().has(options[1]) and state.chest_cooldowns[event.reward_id].delay_days==40,"selected item granted with original forty-day cooldown")
			after_claim=state.snapshot()
			check(not MapChestRewards.ensure_offer(state,event,"",rng).is_empty() and state.snapshot()==after_claim,"claimed receipt not reset by new pool")
			check(WorldCalendar.advance(state.calendar,40,"test").is_empty(),"isolated next cycle")
			var next:=MapChestRewards.current_event(state,event)
			check(MapChestRewards.ensure_offer(state,next,"",rng).is_empty() and MapChestRewards.items(state,next).all(func(id):return state.records[id].category==pair[1]),"respawn preserves dedicated category")
		for bad: Variant in ["base.chest_pool.missing",17,""]:
			var invalid:=event.duplicate(true)
			invalid.pool_id=bad
			check(not MapEventRegistry.new().configure([invalid],[event.point_id]).is_empty(),"bad explicit pool rejected before gameplay")
	# Minimal actual map startup confirms registry and event bindings; no traversal.
	var map=load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path="";map.defer_map_music=true
	root.add_child(map);map.set_process(false)
	for i in 8: await process_frame
	check(map.startup_error.is_empty(),"actual river map startup")
	check(map.event_registry.events["base.map_event.qingshihewan.chest_n27"].pool_id=="base.chest_pool.weapons" and map.event_registry.events["base.map_event.qingshihewan.chest_n14"].pool_id=="base.chest_pool.armor","actual map uses both configured pools")
	map.queue_free()
	for i in 8: await process_frame
	print("CHEST LOCATION POOLS: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func preview(state: MapLoadoutState,event: Dictionary,name: String) -> void:
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	var dialog:=preload("res://scripts/map/map_chest_dialog.gd").new()
	root.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var records: Array[Dictionary]=[]
	for id: String in MapChestRewards.items(state,event):
		var row: Dictionary=state.records[id].duplicate(true)
		row.quantity=1
		records.append(row)
	dialog.present_choices(event,records,{"weapon":"武器","armor":"防具"},state)
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OUT+name+".png")==OK,"render "+name)
	dialog.queue_free()
	for i in 4: await process_frame
