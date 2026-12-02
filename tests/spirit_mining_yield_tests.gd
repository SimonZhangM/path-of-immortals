extends SceneTree
const OUT := "res://artifacts/spirit-mining-yield-20261129/"
const Tools = preload("res://scripts/map/map_gathering_tools.gd")
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUT)
	root.get_node("SavePlaytime").set_process(false)
	AudioServer.set_bus_mute(0,true)
	MapLoadoutStore.GameSaveSession.index_path=OUT+"index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	var registry:=ContentRegistry.new()
	check(registry.load_base_content(),"registry")
	var made:=MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(made.error.is_empty(),"state")
	var state: MapLoadoutState=made.state
	var initial:=state.snapshot()
	var options:=MapGatheringOptions.new()
	check(options.load_options("res://data/ui/mining_options.json").is_empty(),"options")
	var rng:=RandomNumberGenerator.new()
	var baseline_rng:=RandomNumberGenerator.new()
	var events: Array[Dictionary]=[]
	for node in [10,17]:
		var event: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/xiyuanyaopo_mining_n%d.json"%node))
		events.append(event)
		var record:=MapGatheringRewards.record_for(state.records,event.item_id)
		check(event.item_id==MapGatheringRewards.SPIRIT_STONE_ID,"currency node")
		for index in 3:
			var gain:=Tools.forecast(options,index,state,record,event.id)
			check(gain.total_min==(index+1)*2 and gain.total_max==(index+2)*2 and gain.days==index+1,"doubled preview and unchanged time")
			var seen: Dictionary={}
			for seed_value in 8:
				check(state.restore(initial).is_empty(),"reset isolated fixture")
				rng.seed=seed_value
				baseline_rng.seed=seed_value
				var expected: int=(index+1+baseline_rng.randi_range(0,1))*2
				var day:=WorldCalendar.current_day(state.calendar)
				var snapshot:=state.snapshot()
				check(not MapGatheringRewards.prepare(state,event,gain.method_id,OUT+"missing/save.json",rng).is_empty() and state.snapshot()==snapshot,"failed prepare atomic")
				rng.seed=seed_value
				check(MapGatheringRewards.prepare(state,event,gain.method_id,OUT+"working.json",rng).is_empty(),"prepare")
				var offer:=MapGatheringRewards.pending(state,event)
				check(offer.get("quantity")==expected and offer.get("yield_multiplier")==2,"original random result doubled exactly")
				seen[expected]=true
				check(WorldCalendar.current_day(state.calendar)==day+index+1,"charged original days once")
				check(MapGatheringRewards.prepare(state,event,gain.method_id,"",rng).is_empty() and MapGatheringRewards.pending(state,event)==offer,"reopen does not reroll")
				var restored:=MapLoadoutStore.candidate(state)
				check(restored.error.is_empty() and MapLoadoutStore.load_into(restored.state,OUT+"working.json").is_empty(),"pending saved result reloads")
				var before:=state.snapshot()
				check(not MapGatheringRewards.claim(state,event,OUT+"missing/save.json").is_empty() and state.snapshot()==before,"failed claim atomic")
				check(MapGatheringRewards.claim(state,event,"").is_empty(),"claim")
				check(state.spirit_stones==int(before.spirit_stones)+expected and state.snapshot().owned_units==before.owned_units,"exact currency credit without bag item")
				var money:=state.spirit_stones
				check(MapGatheringRewards.claim(state,event,"").is_empty() and state.spirit_stones==money,"duplicate claim gives nothing")
				var tampered: Dictionary=before.gathering_offers.duplicate(true)
				tampered[event.id].quantity+=1
				check(not MapGatheringRewards.validate_offers(tampered,state.records),"odd doubled quantity rejected")
				tampered=before.gathering_offers.duplicate(true)
				tampered[event.id].yield_multiplier=3
				check(not MapGatheringRewards.validate_offers(tampered,state.records),"wrong multiplier rejected")
			check(seen.size()==2,"both random endpoints covered")
			# Old pending batches have no multiplier snapshot and remain claimable as-is.
			for old_quantity in [index+1,index+2]:
				var legacy:=initial.duplicate(true)
				legacy.gathering_offers={event.id:{"id":event.reward_prefix+".1","item_id":event.item_id,"quantity":old_quantity,"method_id":gain.method_id,"days":index+1}}
				check(state.restore(legacy).is_empty(),"legacy pending loads")
				var pending:=MapGatheringRewards.pending(state,event)
				check(MapGatheringRewards.prepare(state,event,gain.method_id,"",rng).is_empty() and MapGatheringRewards.pending(state,event)==pending,"legacy pending preserved")
				var money:=state.spirit_stones
				check(MapGatheringRewards.claim(state,event,"").is_empty() and state.spirit_stones==money+old_quantity,"legacy quantity credited once")
	# Unconfigured currency nodes and ordinary ore retain their original baseline.
	for id in ["base.map_event.xiyuanyaopo.mining_n15","base.map_event.qingshihewan.mining_n19","base.map_event.test.currency"]:
		for index in 3:
			var forecast:=options.forecast(index,id)
			check(forecast.total_min==index+1 and forecast.total_max==index+2,"other nodes unchanged")
	# Tool bonuses still apply to normal ore, never spirit-stone currency.
	var raw:=initial.duplicate(true)
	raw.growth=CultivationGrowth.initial(3)
	raw.erase("learning")
	raw.owned_units["test.spirit.tool"]="base.map_item.lieyan_linggao"
	check(state.restore(raw).is_empty(),"advanced-tool fixture")
	var ore:=Tools.forecast(options,2,state,state.records["base.material.cutiekuang"],"base.map_event.xiyuanyaopo.mining_n15")
	check(ore.total_min==18 and ore.total_max==24,"ordinary ore keeps tool bonus")
	var stone:=MapGatheringRewards.record_for(state.records,MapGatheringRewards.SPIRIT_STONE_ID)
	var stones:=Tools.forecast(options,2,state,stone,events[0].id)
	check(stones.total_min==6 and stones.total_max==8 and stones.tool.is_empty(),"currency does not stack tool bonus")
	if DisplayServer.get_name()!="headless":
		root.content_scale_size=Vector2i.ZERO
		root.size=Vector2i(1920,1080)
		var dialog:=MapGatheringDialog.new("res://data/ui/mining_options.json")
		root.add_child(dialog)
		dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for event in events:
			dialog.bind_herb(stone,state,event.presentation,event.id)
			dialog.present(event.title)
			dialog.select_method(2)
			for i in 4: await process_frame
			for index in 3: check(dialog.yield_labels[index].text.contains("%d～%d"%[(index+1)*2,(index+2)*2]),"actual UI yield")
			check(dialog.value_labels[0].text.contains("6") and dialog.value_labels[1].text.contains("0或2"),"breakdown matches discrete yield")
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(OUT+event.id.get_file()+".png")==OK,"preview saved")
			dialog.hide()
		# Reusing the dialog resets the event-specific bonus.
		dialog.bind_herb(state.records["base.material.cutiekuang"],state)
		dialog.present("普通铁矿")
		check(dialog._forecast(2).total_max==24,"dialog reuse clears node modifier")
		dialog.queue_free()
		for i in 4: await process_frame
	print("SPIRIT MINING YIELD: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
