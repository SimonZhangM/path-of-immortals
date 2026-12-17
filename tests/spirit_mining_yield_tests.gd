extends SceneTree
const OUT := "res://artifacts/spirit-mining-yield-20261215/"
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
	# Find one seed per possible extra once, without creating game states or saves.
	var seeds := {}
	for seed_value in 32:
		rng.seed=seed_value
		seeds[rng.randi_range(0,1)]=seed_value
		if seeds.size()==2: break
	check(seeds.size()==2,"both random endpoints available")
	if seeds.size()!=2: quit(1); return
	var events: Array[Dictionary]=[]
	for node in [10,17]:
		var event: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/xiyuanyaopo_mining_n%d.json"%node))
		events.append(event)
		check(event.item_id==MapGatheringRewards.SPIRIT_STONE_ID,"currency node N%d"%node)
		for index in 3:
			var gain:=options.forecast(index,event.id)
			var label: String="N%d %s "%[node,gain.name]
			check(gain.total_min==(index+1)*4 and gain.total_max==(index+2)*4 and gain.days==index+1,label+"forecast")
			for extra in [0,1]:
				check(state.restore(initial).is_empty(),label+"reset")
				rng.seed=seeds[extra]
				var day:=WorldCalendar.current_day(state.calendar)
				var expected: int=(index+1+extra)*4
				var error:=MapGatheringRewards.prepare(state,event,gain.method_id,"",rng)
				var offer:=MapGatheringRewards.pending(state,event)
				check(error.is_empty() and offer.get("quantity")==expected and offer.get("yield_multiplier")==4,label+"yield %d "%expected+error)
				check(WorldCalendar.current_day(state.calendar)==day+index+1,label+"elapsed days")
				# Exercise the shared wallet path once per mine.
				if index==2 and extra==1:
					var before:=state.snapshot()
					check(MapGatheringRewards.claim(state,event,"").is_empty(),label+"claim")
					check(state.spirit_stones==before.spirit_stones+expected and state.snapshot().owned_units==before.owned_units,label+"currency only")
					var money:=state.spirit_stones
					check(MapGatheringRewards.claim(state,event,"").is_empty() and state.spirit_stones==money,label+"no duplicate")
	if OS.get_environment("POI_REWARD_TESTS")=="full":
		check_persistence(state,initial,events,options,rng)
	var ordinary:=options.forecast(2,"base.map_event.xiyuanyaopo.mining_n15")
	check(ordinary.total_min==6 and ordinary.total_max==8,"ordinary mining doubled")
	# Tool bonuses still apply to normal ore, never spirit-stone currency.
	var raw:=initial.duplicate(true)
	raw.growth=CultivationGrowth.initial(3)
	raw.erase("learning")
	raw.owned_units["test.spirit.tool"]="base.map_item.lieyan_linggao"
	check(state.restore(raw).is_empty(),"advanced-tool fixture")
	var ore:=Tools.forecast(options,2,state,state.records["base.material.cutiekuang"],"base.map_event.xiyuanyaopo.mining_n15")
	check(ore.total_min==36 and ore.total_max==48,"ordinary ore keeps tool bonus")
	var stone:=MapGatheringRewards.record_for(state.records,MapGatheringRewards.SPIRIT_STONE_ID)
	var stones:=Tools.forecast(options,2,state,stone,events[0].id)
	check(stones.total_min==12 and stones.total_max==16 and stones.tool.is_empty(),"currency does not stack tool bonus")
	# Validate the actual labels in headless runs too.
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
		for index in 3: check(dialog.yield_labels[index].text.contains("%d～%d"%[(index+1)*4,(index+2)*4]),"actual UI yield")
		check(dialog.value_labels[0].text.contains("12") and dialog.value_labels[1].text.contains("0或4"),"breakdown matches discrete yield")
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(OUT+event.id.get_file()+".png")==OK,"preview saved")
		dialog.hide()
	# Reusing the dialog resets the event-specific bonus.
	dialog.bind_herb(state.records["base.material.cutiekuang"],state)
	dialog.present("普通铁矿")
	check(dialog._forecast(2).total_max==48,"dialog reuse clears node modifier")
	dialog.queue_free()
	for i in 4: await process_frame
	print("SPIRIT MINING YIELD: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func check_persistence(state: MapLoadoutState, initial: Dictionary, events: Array[Dictionary], options: MapGatheringOptions, rng: RandomNumberGenerator) -> void:
	var mine:=events[0]
	var method: String=options.methods[2].id
	var path:=OUT+"working.json"
	var missing:=OUT+"missing/save.json"
	check(state.restore(initial).is_empty(),"reset persistence fixture")
	var before:=state.snapshot()
	check(not MapGatheringRewards.prepare(state,mine,method,missing,rng).is_empty() and state.snapshot()==before,"failed prepare atomic")
	check(MapGatheringRewards.prepare(state,mine,method,path,rng).is_empty(),"save pending result")
	var pending:=MapGatheringRewards.pending(state,mine)
	check(state.restore(initial).is_empty(),"clear pending before loading")
	check(MapLoadoutStore.load_into(state,path).is_empty() and MapGatheringRewards.pending(state,mine)==pending,"pending survives reload")
	before=state.snapshot()
	check(MapGatheringRewards.prepare(state,mine,method,"",rng).is_empty() and state.snapshot()==before,"reopen does not reroll or charge time")
	check(not MapGatheringRewards.claim(state,mine,missing).is_empty() and state.snapshot()==before,"failed claim atomic")
	var invalid:=pending.duplicate(true)
	invalid.quantity=14
	check(not MapGatheringRewards.validate_offers({mine.id:invalid},state.records),"non-discrete quantity rejected")
	invalid.quantity=12
	invalid.yield_multiplier=3
	check(not MapGatheringRewards.validate_offers({mine.id:invalid},state.records),"wrong multiplier rejected")
	# Preserve pre-multiplier rolls and both historical rates on these mines.
	for event in events:
		for multiplier in [1,2,4]:
			var legacy:=initial.duplicate(true)
			var offer:={"id":event.reward_prefix+".1","item_id":event.item_id,"quantity":3*multiplier,"method_id":method,"days":3}
			if multiplier>1: offer.yield_multiplier=multiplier
			legacy.gathering_offers={event.id:offer}
			check(state.restore(legacy).is_empty(),"legacy pending loads")
			var money:=state.spirit_stones
			check(MapGatheringRewards.prepare(state,event,method,"",rng).is_empty() and MapGatheringRewards.pending(state,event)==offer,"legacy pending preserved")
			check(MapGatheringRewards.claim(state,event,"").is_empty() and state.spirit_stones==money+offer.quantity,"legacy quantity credited unchanged")
			check(state.restore(state.snapshot()).is_empty() and MapGatheringRewards.depleted(state,event),"legacy receipt reloads depleted")
