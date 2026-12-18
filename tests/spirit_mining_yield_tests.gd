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
	for node in [17,22]:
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
	for node in ["02", "03", "04"]:
		var cave: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/pangenyouku_mining_n%s.json" % node))
		check(cave.item_id == MapGatheringRewards.SPIRIT_STONE_ID, "cave currency node N" + node)
		events.append(cave)
	var stone := MapGatheringRewards.record_for(state.records,MapGatheringRewards.SPIRIT_STONE_ID)
	var raw:=initial.duplicate(true)
	raw.erase("learning")
	raw.owned_units["test.spirit.low"] = "base.map_item.wutie_kuanggao"
	raw.owned_units["test.spirit.high"] = "base.map_item.lieyan_linggao"
	for realm in [1, 3]:
		raw.growth = CultivationGrowth.initial(realm)
		var factor := 2 if realm == 1 else 6
		var pick: String = raw.owned_units["test.spirit.low" if realm == 1 else "test.spirit.high"]
		for event in events:
			check(state.restore(raw).is_empty(), "reset tool fixture")
			var rate := 4 if event.id.begins_with("base.map_event.xiyuanyaopo.") else 2
			var gain := Tools.forecast(options, 2, state, stone, event.id)
			check(gain.tool.get("id") == pick and gain.total_min == 3 * rate * factor and gain.total_max == 4 * rate * factor, event.title + " best usable pick")
			rng.seed = seeds[1]
			var before := state.snapshot()
			check(MapGatheringRewards.prepare(state,event,gain.method_id,"",rng).is_empty(), event.title + " prepare with pick")
			var offer := MapGatheringRewards.pending(state,event)
			check(offer.get("tool_id") == pick and offer.get("base_quantity") == 4 * rate and offer.get("quantity") == gain.total_max, event.title + " pick applied once")
			check(MapGatheringRewards.claim(state,event,"").is_empty() and state.spirit_stones == before.spirit_stones + gain.total_max and state.snapshot().owned_units == before.owned_units, event.title + " boosted wallet credit")
	check(state.restore(raw).is_empty(),"advanced-tool fixture")
	var ore:=Tools.forecast(options,2,state,state.records["base.material.cutiekuang"],"base.map_event.xiyuanyaopo.mining_n15")
	check(ore.total_min==36 and ore.total_max==48,"ordinary ore keeps tool bonus")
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
		var step := 6 * options.yield_multiplier_for(event.id)
		for index in 3:
			check(dialog.yield_labels[index].text.contains("%d～%d"%[(index+1)*step,(index+2)*step]),"actual UI yield")
		check(dialog.value_labels[3].text.contains("裂岩灵镐"), "selected mining tool")
		check(dialog.value_labels[0].text.contains(str(3 * step)) and dialog.value_labels[1].text.contains("0或%d" % step),"breakdown matches discrete yield")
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
	var with_pick := initial.duplicate(true)
	with_pick.growth = CultivationGrowth.initial(3)
	with_pick.erase("learning")
	with_pick.owned_units["test.spirit.high"] = "base.map_item.lieyan_linggao"
	check(state.restore(with_pick).is_empty(),"reset persistence fixture")
	var before:=state.snapshot()
	check(not MapGatheringRewards.prepare(state,mine,method,missing,rng).is_empty() and state.snapshot()==before,"failed prepare atomic")
	check(MapGatheringRewards.prepare(state,mine,method,path,rng).is_empty(),"save pending result")
	var pending:=MapGatheringRewards.pending(state,mine)
	check(state.restore(initial).is_empty(),"clear pending before loading")
	check(MapLoadoutStore.load_into(state,path).is_empty() and MapGatheringRewards.pending(state,mine)==pending,"pending survives reload")
	var removed := state.snapshot()
	removed.owned_units.erase("test.spirit.high")
	check(state.restore(removed).is_empty() and pending.get("quantity") in [72,96] and MapGatheringRewards.pending(state,mine)==pending,"pending bonus survives removal of pick")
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
	var west: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/xiyuanyaopo_mining_n10.json"))
	for event: Dictionary in [mine,west]:
		for multiplier in [1,2,4]:
			var legacy:=with_pick.duplicate(true)
			var offer:={"id":event.reward_prefix+".1","item_id":MapGatheringRewards.SPIRIT_STONE_ID,"quantity":3*multiplier,"method_id":method,"days":3}
			if multiplier>1: offer.yield_multiplier=multiplier
			legacy.gathering_offers={event.id:offer}
			check(state.restore(legacy).is_empty(),"legacy pending loads")
			var money:=state.spirit_stones
			check(MapGatheringRewards.prepare(state,event,method,"",rng).is_empty() and MapGatheringRewards.pending(state,event)==offer,"legacy pending preserved")
			check(MapGatheringRewards.claim(state,event,"").is_empty() and state.spirit_stones==money+offer.quantity,"legacy quantity credited unchanged")
			check(state.restore(state.snapshot()).is_empty() and MapGatheringRewards.depleted(state,event),"legacy receipt reloads depleted")
			if event.id!=west.id: continue
			check(state.advance_days(29,"test.west.wait").is_empty() and MapGatheringRewards.depleted(state,west),"old N10 receipt retains cooldown")
			check(state.advance_days(1,"test.west.ready").is_empty() and MapGatheringRewards.prepare(state,west,method,"",rng).is_empty(),"N10 ready after 30 days")
			var next:=MapGatheringRewards.pending(state,west)
			check(next.get("item_id")=="base.material.jianshi" and next.get("quantity") in [36,48],"N10 now produces boosted ordinary ore")
			next.yield_multiplier=4
			next.quantity=12
			check(not MapGatheringRewards.validate_offers({west.id:next},state.records),"N10 legacy rate is currency-only")
