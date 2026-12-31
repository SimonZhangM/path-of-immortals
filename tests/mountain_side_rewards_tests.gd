extends "res://tests/river_quest_tests.gd"
const Q = preload("res://scripts/quests/mountain_side_quests.gd")

func ending_fixture(id: String, scene: String, done: Array, transfers: Array) -> Dictionary:
	var fixture := state.snapshot()
	var saved := Q.initial()
	saved.accepted_location = Q.data.quests[id].accepted_location
	saved.done = done
	saved.transfers = transfers
	saved.active = scene
	saved.line = Q.event(id,scene).lines.size()-1
	saved.location = Q.data.quests[id].scenes[scene].location.duplicate(true)
	fixture.map_location = saved.location.duplicate(true)
	fixture.quests[id] = saved
	return fixture

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/mountain-side-rewards-20261119/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	seed_quest_save(path,RiverQuest.TOWN,10)
	await switch_to("qingshizhen",10)
	check(Q.configuration_error().is_empty(),"reward data valid")
	check(not Q.dock_travel_unlocked(state),"dock travel initially locked")
	var fixture := ending_fixture(Q.PARCEL,"deliver",["intro","meet","parcel"],["parcel","deliver"])
	fixture.spirit_stones = 10
	check(state.restore(fixture).is_empty(),"pending parcel ending fixture")
	var before := state.snapshot()
	check(not Q.command(state,directory+"missing/save.json",Q.PARCEL,"advance").is_empty(),"failed save rejected")
	check(state.snapshot()==before,"failed save grants neither money nor completion")
	var capped := fixture.duplicate(true)
	capped.spirit_stones = MapLoadoutState.MAX_INTEGER
	check(state.restore(capped).is_empty(),"capped wallet fixture")
	before = state.snapshot()
	check(not Q.command(state,path,Q.PARCEL,"advance").is_empty() and state.snapshot()==before,"integer overflow keeps ending pending")
	check(state.restore(fixture).is_empty(),"restore ending")
	check(Q.command(state,path,Q.PARCEL,"advance").is_empty() and Q.story(state,Q.PARCEL).reward_pending and not Q.completed(state,Q.PARCEL) and state.spirit_stones==10,"thanks need confirmation after the handover")
	check(MapLoadoutStore.load_into(state,path).is_empty() and Q.story(state,Q.PARCEL).reward_pending,"restore pending thanks")
	before = state.snapshot()
	check(not Q.command(state,directory+"missing/save.json",Q.PARCEL,"accept").is_empty() and state.snapshot()==before,"failed confirmation is retryable")
	check(Q.command(state,path,Q.PARCEL,"accept").is_empty(),"finish parcel reward")
	check(state.spirit_stones==16 and Q.completed(state,Q.PARCEL) and state.growth.experience==fixture.growth.experience+20,"six coins and twenty experience together")
	var receipt: String = Q.data.quests[Q.PARCEL].completion_reward.id
	check(state.has_reward(receipt),"durable reward receipt")
	check(not Q.scene_ready(state,Q.PARCEL,"reward_claim"),"new completion has no catch-up prompt")
	var settled := state.snapshot()
	check(Q.command(state,path,Q.PARCEL,"advance").is_empty() and state.snapshot()==settled,"repeat advance is inert")
	check(state.restore(JSON.parse_string(JSON.stringify(settled))).is_empty() and state.has_reward(receipt),"receipt survives JSON reload")
	var legacy := settled.duplicate(true)
	legacy.granted_rewards.erase(receipt)
	legacy.spirit_stones = 10
	check(state.restore(legacy).is_empty(),"legacy completed unpaid fixture")
	check(Q.scene_ready(state,Q.PARCEL,"reward_claim"),"legacy completion offers catch-up")
	check(Q.command(state,path,Q.PARCEL,"begin","reward_claim").is_empty(),"begin catch-up thanks")
	check(state.spirit_stones==10,"dialogue start grants nothing")
	for line in Q.data.quests[Q.PARCEL].scenes.reward_claim.lines:
		check(Q.command(state,path,Q.PARCEL,"advance").is_empty(),"read catch-up line")
	check(Q.story(state,Q.PARCEL).reward_pending and state.spirit_stones==10 and Q.command(state,path,Q.PARCEL,"accept").is_empty(),"confirm catch-up once")
	check(state.spirit_stones==16 and state.has_reward(receipt) and state.growth.experience==settled.growth.experience,"legacy gets exactly six coins without experience twice")
	check(not Q.scene_ready(state,Q.PARCEL,"reward_claim"),"catch-up cannot repeat")
	for key: String in ["confront","snacks"]:
		var done: Array = ["intro","help"] if key=="confront" else ["intro","help","confront"]
		var transfers: Array = [] if key=="confront" else ["confront"]
		fixture = ending_fixture(Q.NAME,key,done,transfers)
		fixture.quests[Q.NAME].line = Q.data.quests[Q.NAME].scenes[key].transfer.line
		fixture.quests[Q.NAME].reward_pending = true
		fixture.spirit_stones = 10
		check(state.restore(fixture).is_empty(),"Yunshu transfer fixture "+key)
		check(Q.command(state,path,Q.NAME,"accept").is_empty(),"Yunshu transfer "+key)
		check(state.spirit_stones==(16 if key=="confront" else 9),"separate gift and snack amounts "+key)
	fixture = ending_fixture(Q.NAME,"snacks",["intro","help","confront"],["confront","snacks"])
	check(state.restore(fixture).is_empty(),"snack bill already settled")
	check(Q.command(state,path,Q.NAME,"advance").is_empty() and Q.story(state,Q.NAME).reward_pending,"last line offers experience after the snack bill")
	check(Q.command(state,path,Q.NAME,"accept").is_empty() and Q.completed(state,Q.NAME) and state.growth.experience==fixture.growth.experience+10 and state.spirit_stones==fixture.spirit_stones,"ten experience without another payment")
	settled = state.snapshot()
	check(Q.command(state,path,Q.NAME,"accept").is_empty() and state.snapshot()==settled,"no repeated payment or experience")
	fixture = ending_fixture(Q.MARKS,"compile",["intro","explain","mine","shore"],[])
	for mark: String in Q.data.quests[Q.MARKS].marks:
		fixture.quests[Q.MARKS].records[mark] = {"status":"interpreted" if mark=="landing" else "observed","observed_at":0}
	check(state.restore(fixture).is_empty(),"record ending fixture")
	check(not Q.dock_travel_unlocked(state),"not unlocked before ending")
	before = state.snapshot()
	check(not Q.command(state,directory+"missing/save.json",Q.MARKS,"advance").is_empty() and state.snapshot()==before,"failed save does not unlock")
	check(Q.command(state,path,Q.MARKS,"advance").is_empty() and Q.story(state,Q.MARKS).reward_pending and not Q.dock_travel_unlocked(state),"wait before unlocking travel")
	check(Q.command(state,path,Q.MARKS,"accept").is_empty() and state.growth.experience==before.growth.experience+50,"finish record quest with fifty experience")
	check(Q.dock_travel_unlocked(state) and state.narrative.flags.get(Q.data.quests[Q.MARKS].completion_unlock,false),"completion records dock entitlement")
	legacy = state.snapshot()
	legacy.narrative.flags.erase(Q.data.quests[Q.MARKS].completion_unlock)
	check(state.restore(legacy).is_empty() and Q.dock_travel_unlocked(state),"old completed record implies entitlement")
	if render:
		var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/task_list.json"))
		map._ensure_task_view()
		map.task_screen.show()
		for id: String in [Q.PARCEL,Q.MARKS]:
			var presentation: Dictionary = catalog.display_entries.filter(func(x: Dictionary): return x.id==id)[0]
			var entry := Q.display_entry(state,presentation)
			map.task_screen.task_list.set_entries([entry])
			map.task_screen.task_list.select_task(id)
			await shot(id.get_slice(".",2)+"-reward")
	Meta.stop()
	map.deactivate_location()
	map.free()
	print("Mountain side rewards: %d checks, %d failures; artifacts: %s"%[checks,failures,directory])
	quit(1 if failures else 0)
