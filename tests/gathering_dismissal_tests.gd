extends "res://tests/save_actions_tests.gd"

var map: Control
var path := ""
var ui_clicks := 0

func load_map(point: String) -> void:
	if map!=null:
		Meta.stop()
		map.deactivate_location()
		map.free()
	MapEventState.session_completed.clear()
	map = load("res://scenes/maps/xiyuanyaopo.tscn").instantiate()
	map.inventory_save_path = path
	map.arrival_point_id = point
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	await settle()
	check(map.startup_error.is_empty(),"isolated slope map starts")
	map._try_start_event(point,"click",true)

func dismiss(kind: String) -> void:
	if kind=="button":
		var before := ui_clicks
		await click(map.gathering_result.accept_button)
		check(not map.gathering_result.pick_sound.playing,"no second local pickup sound")
		check(ui_clicks==before+1,"gathering pickup plays exactly one click")
		return
	for pressed in [true,false]:
		var event: InputEvent
		if kind=="escape":
			var key := InputEventKey.new()
			key.keycode = KEY_ESCAPE
			key.pressed = pressed
			event = key
		else:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_RIGHT
			mouse.position = Vector2(4,4)
			mouse.pressed = pressed
			event = mouse
		root.push_input(event,true)
		await process_frame
	await settle()

func prepare(event: Dictionary) -> Dictionary:
	var options := MapGatheringOptions.new()
	check(options.load_options(MapGatheringOptions.path_for_record(MapGatheringRewards.record_for(map.loadout.records,event.item_id))).is_empty(),"gathering options load")
	check(MapGatheringRewards.prepare(map.loadout,event,options.methods[0].id,path,RandomNumberGenerator.new()).is_empty(),"prepare saved harvest result")
	map._show_gathering_result()
	await settle()
	check(map.gathering_result.visible and map.event_state.phase=="gathering_reward","finished harvest presents result")
	return map.loadout.gathering_offers[event.id].duplicate(true)

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	directory = "res://artifacts/gathering-dismissal-20261102/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"quick_save":true})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.get_node("UiButtonAudio").click_played.connect(func(): ui_clicks += 1)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var herb: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/xiyuanyaopo_gathering_n13.json"))
	var ore: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/xiyuanyaopo_mining_n15.json"))
	await load_map(herb.point_id)
	await check_pickup(herb)
	map.travel.current_node_id = ore.point_id
	map._try_start_event(ore.point_id,"click",true)
	await check_pickup(ore)
	if OS.get_environment("POI_REWARD_TESTS")=="full":
		await check_recovery(herb,ore)
	Meta.stop()
	map.deactivate_location()
	map.free()
	await settle()
	print("GATHERING_DISMISSAL: %d checks; %d failures; %s"%[checks,failures,directory])
	quit(1 if failures else 0)

func check_pickup(event: Dictionary) -> void:
	var count_before: int = map.loadout.snapshot().owned_units.values().count(event.item_id)
	var offer := await prepare(event)
	await dismiss("button")
	check(map.loadout.has_reward(offer.id) and MapGatheringRewards.pending(map.loadout,event).is_empty(),"settled "+event.id)
	check(map.loadout.snapshot().owned_units.values().count(event.item_id)==count_before+int(offer.quantity),"exact quantity "+event.id)
	check(not map.event_state.is_active() and not map.gathering_result.visible and not map.travel.paused,"resume travel "+event.id)

func check_recovery(herb: Dictionary, ore: Dictionary) -> void:
	var receipt: Dictionary = map.loadout.gathering_offers[ore.id]
	check(Files.read(Slots.quick_path()).granted_rewards.has(receipt.id),"quick save includes receipt")
	var settled: Dictionary = map.loadout.snapshot()
	map._accept_gathering()
	check(map.loadout.snapshot()==settled,"duplicate acknowledgement changes nothing")
	await load_map(ore.point_id)
	check((map.gathering_result==null or not map.gathering_result.visible) and map.event_state.completed.has(ore.id),"mining reload preserves depletion before respawn")
	check(map.loadout.advance_days(MapRespawnRules.gathering_days(),"test.dismissal.ore.respawn").is_empty(),"advance ore respawn window")
	check(MapLoadoutStore.save(map.loadout,path).is_empty(),"save ore respawn window")
	await load_map(ore.point_id)
	check(not map.gathering_result.visible and map.event_state.phase=="gathering","mining reload after respawn reopens menu without replaying old result")
	var snapshot: Dictionary = map.loadout.snapshot()
	map._cancel_gathering()
	check(map.loadout.snapshot()==snapshot and not map.event_state.is_active(),"pre-gather cancel still consumes nothing")
	map._try_start_event(ore.point_id,"click",true)
	var count_before: int = map.loadout.snapshot().owned_units.values().count(ore.item_id)
	var mining_offer := await prepare(ore)
	var clicks := ui_clicks
	await dismiss("escape")
	check(ui_clicks==clicks+1 and map.loadout.has_reward(mining_offer.id),"escape settles mining once")
	check(map.loadout.snapshot().owned_units.values().count(ore.item_id)==count_before+int(mining_offer.quantity),"mining credits once")
	# Existing unacknowledged saves still deliver their exact pending roll once.
	map.travel.current_node_id = herb.point_id
	map._try_start_event(herb.point_id,"click",true)
	var offer: Dictionary = await prepare(herb)
	await load_map(herb.point_id)
	check(map.event_state.phase=="gathering_reward" and map.loadout.gathering_offers[herb.id]==offer,"interrupted old pending result survives reload")
	var before: Dictionary = map.loadout.snapshot()
	map.inventory_save_path = directory+"missing/fail.json"
	var clicks_before := ui_clicks
	await dismiss("escape")
	check(ui_clicks==clicks_before,"failed gathering claim stays silent")
	check(map.loadout.snapshot()==before and not map.loadout.has_reward(offer.id),"failed dismissal save changes no inventory or receipt")
	check(not map.event_state.is_active(),"failed settlement still permits leaving to resolve storage or save issue")
	map.inventory_save_path = path
	map._try_start_event(herb.point_id,"click",true)
	check(map.gathering_result.visible,"unsettled result can be retried")
	await dismiss("right")
	check(ui_clicks==clicks_before+1,"right click settles once")
	check(map.loadout.has_reward(offer.id),"retry settles same batch")
	var day_before := WorldCalendar.current_day(map.loadout.calendar)
	var neighbor: String = map.travel.adjacency[herb.point_id][0].to
	map.travel.current_node_id = neighbor
	map._on_node_arrived(neighbor)
	map.travel.current_node_id = herb.point_id
	map._on_node_arrived(herb.point_id)
	check(not map.gathering_result.visible and not map.event_state.is_active()," leave and return does not reopen loot")
	check(WorldCalendar.current_day(map.loadout.calendar)==day_before,"revisit consumes no additional days")
