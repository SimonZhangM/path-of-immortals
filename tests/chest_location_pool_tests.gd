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

func rng_for_pool(pool_id: String) -> RandomNumberGenerator:
	var rng:=RandomNumberGenerator.new()
	for seed_value in 256:
		rng.seed=seed_value
		if MapChestRewards.pool_for_roll(rng.randi_range(0,99)).id==pool_id:
			rng.seed=seed_value
			return rng
	check(false,"unreachable pool: "+pool_id)
	return rng

func check_shrine_weapons(state: MapLoadoutState, initial: Dictionary) -> void:
	var event := read_event("wumingjiuci_chest_n34")
	var pool := MapChestRewards.pool_definition("base.chest_pool.weapons")
	var path := OUT+"shrine.json"
	var rng := RandomNumberGenerator.new()
	rng.seed = 34
	for realm in [0,1,2]:
		fixture(state,initial,realm)
		var slots := MapChestRewards.candidates(state,event,pool)
		var all_weapons: Array = MapChestRewards.candidates(state,{"quality":"下品"},pool)[1]
		var two_cells: Array = all_weapons.filter(func(id): return state.records[id].footprint_rows * state.records[id].footprint_columns == 2)
		check(not two_cells.is_empty() and slots[0]==two_cells and slots[1]==all_weapons, "only the first option needs two cells, including both orientations")
		check(MapChestRewards.ensure_offer(state,event,path,rng).is_empty(), "open east court chest")
		var pair := MapChestRewards.items(state,event)
		var coins := MapChestRewards.spirit_stones(state,event)
		check(pair.size()==2 and pair[0]!=pair[1] and pair[0] in two_cells and pair[1] in all_weapons and coins>=8 and coins<=10, "two distinct low-grade weapons plus low-grade stones at every realm")
		check(MapLoadoutStore.load_into(state,path).is_empty() and MapChestRewards.ensure_offer(state,event,path,rng).is_empty() and MapChestRewards.items(state,event)==pair and MapChestRewards.spirit_stones(state,event)==coins, "reload preserves the offer")
		var before := state.snapshot()
		check(not MapChestRewards.claim(state,event,0,OUT+"missing/save.json").is_empty() and state.snapshot()==before,"failed receipt does not consume the chest")
		check(MapChestRewards.claim(state,event,realm%2,path).is_empty() and state.spirit_stones==int(before.get("spirit_stones",0))+coins,"claim either option")
		check(not MapChestRewards.claim(state,event,1-realm%2,path).is_empty(), "second claim rejected")
		check(WorldCalendar.advance(state.calendar,40,"test").is_empty(),"reach next chest cycle")
		var next := MapChestRewards.current_event(state,event)
		check(next.reward_id!=event.reward_id and MapChestRewards.ensure_offer(state,next,path,rng).is_empty() and MapChestRewards.items(state,next)[0] in two_cells, "guarantee repeats on refresh")
	fixture(state,initial,0)
	var bad := event.duplicate(true)
	bad.first_slot_cells = 1.5
	check(not MapEventRegistry.new().configure([bad],[event.point_id]).is_empty(), "fractional footprint rejected")
	var legacy := state.snapshot()
	legacy.chest_offers={event.reward_id:{"version":3,"pool_id":pool.id,"items":["base.map_item.t01_0002","base.map_item.t01_0005"],"quality":"下品","spirit_stones":9}}
	check(state.restore(legacy).is_empty() and not MapChestRewards.claim(state,event,0,path).is_empty(), "read but reject stale one-cell pair")
	check(MapChestRewards.ensure_offer(state,event,path,rng).is_empty() and MapChestRewards.items(state,event)[1]=="base.map_item.t01_0005" and MapChestRewards.spirit_stones(state,event)==9, "repair only the invalid option")
	fixture(state,initial,0)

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
	check_shrine_weapons(state,initial)
	var rng:=RandomNumberGenerator.new()
	rng.seed=291129
	var generic:=read_event("qingshihewan_chest_n22")
	var artifact_pool:=MapChestRewards.pool_definition("base.chest_pool.artifacts")
	var counts: Dictionary={}
	for roll in 100:
		var id: String=MapChestRewards.pool_for_roll(roll).id
		counts[id]=int(counts.get(id,0))+1
	check(counts=={"base.chest_pool.equipment":50,"base.chest_pool.consumables":10,"base.chest_pool.artifacts":40} and MapChestRewards.pool_for_roll(100).is_empty(),"global 50/10/40 split excludes dedicated pools")
	var pill_pool:=MapChestRewards.pool_definition("base.chest_pool.consumables")
	check(pill_pool.slots==[["pill"],["pill"]] and artifact_pool.slots==[["artifact"],["artifact"]] and MapChestRewards.pool_definition("base.chest_pool.equipment").slots==[["weapon"],["armor"]],"two pills, two artifacts, or one weapon and one armor")
	var scaled := ["qingheyuan_chest_n13","qingheyuan_chest_n21","qingheyuan_chest_n25","baishacun_chest_n10","baishacun_chest_n19","hepandaotian_chest_n01","hepandaotian_chest_n02","hepandaotian_chest_n04"]
	for realm in [0,1,2]:
		fixture(state,initial,realm)
		var grade: String = ["下品","凡品","良品"][realm]
		var limits: Array = [[8,10],[16,20],[25,30]][realm]
		var sample:=read_event("hepandaotian_chest_n01")
		for pool_id: String in counts:
			var previous:=state.snapshot()
			var error:=MapChestRewards.ensure_offer(state,sample,"",rng_for_pool(pool_id))
			if grade=="良品" and pool_id==pill_pool.id and MapChestRewards.candidates(state,sample,pill_pool)[0].size()==1:
				check(error.contains("良品丹药") and state.snapshot()==previous,"incomplete pill pair leaves the entire chest unclaimed")
			else:
				check(error.is_empty() and state.chest_offers[sample.reward_id].pool_id==pool_id,"draw "+pool_id+" at "+grade)
				var pair:=MapChestRewards.items(state,sample)
				check(pair.size()==2 and pair[0]!=pair[1] and pair.all(func(id):return state.records[id].quality==grade and state.records[id].category!="throwable"),"distinct same-grade items without throwables")
			check(state.restore(previous).is_empty(),"restore before next pool")
		for name: String in scaled:
			var chest := read_event(name)
			check(MapChestRewards.reward_quality(state,chest)==grade and not chest.has("pool_id"),name+" follows realm with ordinary pools")
			check(MapChestRewards.ensure_offer(state,chest,"",rng_for_pool(artifact_pool.id)).is_empty(),name+" generates offer")
			var choices := MapChestRewards.items(state,chest)
			var stones := MapChestRewards.spirit_stones(state,chest)
			check(choices.size()==2 and choices[0]!=choices[1] and choices.all(func(id): return state.records[id].quality==grade),name+" offers two distinct "+grade+" items")
			check(stones>=limits[0] and stones<=limits[1],name+" grants one grade-specific stone amount")
		check(MapChestRewards.reward_quality(state,generic)=="下品","fixed chests do not scale with realm")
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
	var paddy:=read_event("hepandaotian_chest_n01")
	var pill: String=MapChestRewards.candidates(state,paddy,pill_pool)[0][0]
	var thrown: String=""
	for id: String in state.records:
		if state.records[id].category=="throwable" and state.records[id].quality=="凡品":
			thrown=id
			break
	legacy=state.snapshot()
	legacy.chest_offers={paddy.reward_id:{"version":3,"pool_id":pill_pool.id,"items":[thrown,pill],"quality":"凡品","spirit_stones":17}}
	check(not thrown.is_empty() and state.restore(legacy).is_empty(),"old mixed offer loads")
	before=state.snapshot()
	check(not MapChestRewards.claim(state,paddy,0,"").is_empty() and state.snapshot()==before,"stale throwable cannot be claimed")
	check(MapChestRewards.ensure_offer(state,paddy,"",rng).is_empty(),"mixed offer repaired on open")
	var repaired:=MapChestRewards.items(state,paddy)
	check(repaired.size()==2 and repaired[1]==pill and repaired[0]!=pill and state.records[repaired[0]].category=="pill" and MapChestRewards.spirit_stones(state,paddy)==17,"only throwable replaced, keeping pill and stones")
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
		var pending: Dictionary
		for realm in [0,1,2]:
			fixture(state,initial,realm)
			legacy=state.snapshot()
			legacy.chest_offers={event.reward_id:{"version":2,"pool_id":artifact_pool.id,"items":[GUIDE,other]} if realm==0 else pending}
			check(state.restore(legacy).is_empty(),"location old offer loads")
			var resolved:=MapChestRewards.current_event(state,event)
			check(resolved.has("pool_id")==(realm==0),"exclusive pool ends at qi")
			before=state.snapshot()
			check(not MapChestRewards.claim(state,event,1,"").is_empty() and state.snapshot()==before,"wrong-category legacy offer cannot be claimed")
			check(not MapChestRewards.ensure_offer(state,event,OUT+"missing/save.json",rng).is_empty() and state.snapshot()==before,"failed location migration is atomic")
			var path: String=OUT+pair[0]+"-%d.json"%realm
			check(MapChestRewards.ensure_offer(state,event,path,rng_for_pool(artifact_pool.id)).is_empty(),"location category offer created")
			var options:=MapChestRewards.items(state,event)
			pending=state.chest_offers[event.reward_id].duplicate(true)
			var pool:=MapChestRewards.pool_definition(pending.pool_id)
			var quality: String=["下品","凡品","良品"][realm]
			var limits: Array=[[8,10],[16,20],[25,30]][realm]
			check(pending.spirit_stones>=limits[0] and pending.spirit_stones<=limits[1],"current grade cash")
			check(pool.id==event.pool_id if realm==0 else pool.weight>0,"exclusive only while mortal")
			check(options.size()==2 and options[0]!=options[1] and options.all(func(id):return state.records[id].quality==quality),"distinct choices at current grade")
			for i in 2:
				check(state.records[options[i]].category in pool.slots[i],"choice matches resolved pool")
			check(MapChestRewards.ensure_offer(state,resolved,"",rng).is_empty() and state.chest_offers[event.reward_id]==pending,"location offer stable on reopen")
			var reload:=MapLoadoutStore.candidate(state)
			check(reload.error.is_empty() and MapLoadoutStore.load_into(reload.state,path).is_empty() and MapChestRewards.items(reload.state,event)==options,"location pool persists and reloads")
			if DisplayServer.get_name()!="headless" and realm==0: await preview(state,event,pair[0])
			check(MapChestRewards.claim(state,event,1,path).is_empty(),"selected location reward claimed")
			check(state.carried_owned().values().has(options[1]) and state.chest_cooldowns[event.reward_id].delay_days==40,"selected item granted with original forty-day cooldown")
			after_claim=state.snapshot()
			if realm==0:
				fixture(state,after_claim,1)
				check(MapChestRewards.current_event(state,event).reward_id==event.reward_id and state.chest_cooldowns==after_claim.chest_cooldowns,"breakthrough preserves claimed cycle and deadline")
				after_claim=state.snapshot()
			check(not MapChestRewards.ensure_offer(state,event,"",rng).is_empty() and state.snapshot()==after_claim,"claimed receipt not reset by new pool")
			check(WorldCalendar.advance(state.calendar,40,"test").is_empty(),"isolated next cycle")
			var next:=MapChestRewards.current_event(state,event)
			check(MapChestRewards.ensure_offer(state,next,"",rng_for_pool("base.chest_pool.equipment")).is_empty() and state.chest_offers[next.reward_id].pool_id=="base.chest_pool.equipment","respawn after qi draws from ordinary pools")
		for bad: Variant in ["base.chest_pool.missing",17,""]:
			var invalid:=event.duplicate(true)
			invalid.pool_id=bad
			check(not MapEventRegistry.new().configure([invalid],[event.point_id]).is_empty(),"bad explicit pool rejected before gameplay")
		var invalid_limit:=event.duplicate(true)
		invalid_limit.pool_until_realm_order=0
		check(not MapEventRegistry.new().configure([invalid_limit],[event.point_id]).is_empty(),"bad pool threshold rejected")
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
