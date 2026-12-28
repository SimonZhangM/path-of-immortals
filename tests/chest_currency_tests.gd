extends "res://tests/save_actions_tests.gd"
const Rewards = preload("res://scripts/map/map_chest_rewards.gd")
var ui_clicks := 0

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/chest-currency-20261202/"
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"registry loads")
	var made := preload("res://scripts/entry/new_game_state.gd").create({"full_name":"陈予","surname":"陈","given_name":"予","gender":"female","root_selection":{"elements":["wood"]}},registry)
	check(made.error.is_empty(),"clean new-character fixture: "+made.error)
	if not made.error.is_empty(): quit(1); return
	var state: MapLoadoutState = made.state
	var initial := state.snapshot()
	initial.quests[QuestState.ID].story = QuestStory.migrated({"counts":initial.quests[QuestState.ID].counts})
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261202
	var path := directory+"working.json"
	var base_event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/xiyuanyaopo_chest_n05.json"))
	var all_events: Array[Dictionary] = []
	if OS.get_environment("POI_REWARD_TESTS")=="full":
		all_events = check_chest_rules(state,initial,base_event,path,rng)
		check(state.restore(initial).is_empty(),"reset after chest rules")
	check(Rewards.ensure_offer(state,base_event,"",rng).is_empty(),"prepare one chest for selection")
	var expected_items := Rewards.items(state,base_event)
	# Live selection -> committed small receipt -> confirmation only; captures requested stage two.
	state.set_map_location("base.map.quyu.xiyuanyaopo",base_event.point_id)
	check(MapLoadoutStore.save(state,path).is_empty(),"live fixture saved")
	var map = load("res://scenes/maps/xiyuanyaopo.tscn").instantiate()
	map.inventory_save_path = path
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	await settle()
	check(map.startup_error.is_empty(),"live herb slope starts: "+map.startup_error)
	map._ensure_event_views()
	map.event_state.active_id = base_event.id
	map.event_state._active_snapshot = Rewards.current_event(map.loadout,base_event)
	map.event_state.phase = "chest_observation"
	map.travel.paused = true
	map.chest_observation_dialog.present(map.event_state.active_event())
	var opening := []
	var audio := root.get_node("UiButtonAudio")
	audio.cue_played.connect(func(kind): opening.append(kind))
	audio.click_played.connect(func(): opening.append(&"click"))
	map.chest_observation_dialog.open_button.pressed.emit()
	await settle()
	check(opening == [&"chest"], "opening the persisted offer plays the latch once without a second click")
	if not all_events.is_empty():
		for event: Dictionary in all_events:
			var shown := event.duplicate(true)
			shown.reward_id = base_event.reward_id
			var shown_records: Array[Dictionary] = [map.loadout.records[expected_items[0]],map.loadout.records[expected_items[1]]]
			map.chest_dialog.present_choices(shown,shown_records,map.inventory_catalog.category_names,map.loadout)
			await settle()
			check(map.chest_dialog.location_description.get_visible_line_count()==map.chest_dialog.location_description.get_line_count(),"result text fits: "+event.id)
		map._show_chest_choices(map.event_state.active_event())
		await settle()
	await click(map.chest_dialog.cards[0])
	check(map.chest_dialog.selected_index==0,"mouse selects one item")
	if DisplayServer.get_name()!="headless": await capture("chest-stage2-1920x1080")
	var old_items: int = map.loadout.carried_owned().values().count(expected_items[0])
	var coins: int = map.loadout.spirit_stones
	var amount := Rewards.spirit_stones(map.loadout,base_event)
	root.get_node("UiButtonAudio").click_played.connect(func(): ui_clicks += 1)
	await click(map.chest_dialog.accept_button)
	check(ui_clicks==1 and root.get_node("UiButtonAudio").player.playing,"successful chest collection plays one persistent click")
	check(map.event_state.phase=="chest_reward" and map.reward_dialog.visible and not map.chest_dialog.visible,"collect opens small receipt")
	check(map.reward_dialog.change_cards.size()==2 and map.reward_dialog.change_cards[1].entry.quantity==amount,"receipt shows selected item and exact cash")
	check(map.reward_dialog.accept_button.get_node("AcceptCaption").text=="确认" and not map.reward_dialog.close_button.visible and not map.reward_dialog.close_as_accept,"receipt has one confirm and no close/cancel")
	check(amount>0 and map.loadout.spirit_stones==coins+amount,"cash already committed once")
	check(map.loadout.carried_owned().values().count(expected_items[0])==old_items+1,"selected item awarded once")
	if DisplayServer.get_name()!="headless": await capture("chest-receipt-1920x1080")
	var before: Dictionary = map.loadout.snapshot()
	map._cancel_chest()
	check(map.reward_dialog.visible and map.loadout.snapshot()==before,"cancel cannot skip confirmation or alter reward")
	await click(map.reward_dialog.accept_button)
	check(ui_clicks==2 and root.get_node("UiButtonAudio").player.playing and not map.reward_dialog.pick_sound.playing,"confirming the receipt plays one more UI click without a pickup sound")
	check(map.loadout.carried_owned().values().count(expected_items[0])==old_items+1,"confirmation does not award the item again")
	check(not map.reward_dialog.visible and not map.event_state.is_active() and not map.travel.paused and map.loadout.spirit_stones==coins+amount,"confirmation closes to map without second payment")
	map.deactivate_location(); map.free()
	var result := {"checks":checks,"failures":failures}
	FileAccess.open(directory+"validation.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("CHEST_CURRENCY "+JSON.stringify(result))
	quit(1 if failures else 0)

func check_chest_rules(state: MapLoadoutState, initial: Dictionary, base_event: Dictionary, path: String, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var ranges := {"下品":[8,10],"凡品":[16,20],"良品":[25,30]}
	for quality: String in ranges:
		check(state.restore(initial).is_empty(),"reset isolated inventory")
		var event := base_event.duplicate(true)
		event.quality_mode = "fixed"
		event.quality = quality
		check(Rewards.configuration_error(state,event).is_empty(),quality+" reward pool valid")
		check(MapEventRegistry.new().configure([event],[event.point_id]).is_empty(),quality+" accepted by event registry")
		check(Rewards.ensure_offer(state,event,path,rng).is_empty(),"create two items and cash")
		var offer: Dictionary = state.chest_offers[event.reward_id].duplicate(true)
		check(offer.items.all(func(id):return state.records[id].quality==quality),"both choices use chest quality")
		check(offer.spirit_stones>=ranges[quality][0] and offer.spirit_stones<=ranges[quality][1],"cash within specified inclusive range")
		# Persistence, overflow and refresh share the same code across grades.
		if quality!=base_event.quality: continue
		check(Rewards.ensure_offer(state,event,path,rng).is_empty() and state.chest_offers[event.reward_id]==offer,"reopening preserves full offer")
		var loaded: MapLoadoutState = MapLoadoutStore.candidate(state).state
		check(MapLoadoutStore.load_into(loaded,path).is_empty() and loaded.chest_offers[event.reward_id]==offer,"save/load preserves items and cash")
		var before := state.snapshot()
		check(not Rewards.claim(state,event,0,directory+"missing/fail.json").is_empty() and state.snapshot()==before,"failed save grants neither item nor cash")
		state.spirit_stones = MapLoadoutState.MAX_INTEGER
		var capped := state.snapshot()
		check(not Rewards.claim(state,event,0,path).is_empty() and state.snapshot()==capped,"integer-limit balance cannot partially claim item")
		check(state.restore(before).is_empty(),"restore claim fixture")
		var old_coins := state.spirit_stones
		var old_items: int = state.carried_owned().values().count(offer.items[0])
		check(Rewards.claim(state,event,0,path).is_empty(),"joint claim succeeds")
		check(state.spirit_stones==old_coins+int(offer.spirit_stones) and state.carried_owned().values().count(offer.items[0])==old_items+1,"one selected item plus rolled stones awarded")
		before = state.snapshot()
		check(not Rewards.claim(state,event,1,path).is_empty() and state.snapshot()==before,"other item and duplicate cash cannot be claimed")
		check(MapLoadoutStore.load_into(loaded,path).is_empty() and loaded.spirit_stones==state.spirit_stones,"receipt persists")
		check(state.advance_days(40,"base.test.chest.respawn").is_empty(),"advance original forty-day refresh")
		var next := Rewards.current_event(state,event)
		check(next.reward_id!=event.reward_id and Rewards.ensure_offer(state,next,path,rng).is_empty(),"next cycle creates fresh joint offer")
		old_coins = state.spirit_stones
		check(Rewards.claim(state,next,1,path).is_empty() and state.spirit_stones==old_coins+Rewards.spirit_stones(state,next),"refreshed chest also gives cash")
	# All live chest descriptions mention stones; no chest-grade text leaks.
	var all_events: Array[Dictionary] = []
	for filename in DirAccess.get_files_at("res://data/map_events"):
		if not filename.ends_with(".json"): continue
		var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/"+filename))
		if event.get("type")!="chest": continue
		all_events.append(event)
		check("灵石" in event.observation.result_description and not ranges.keys().any(func(q):return q in JSON.stringify(event.observation)),"natural cash description without chest grade: "+filename)
		check(Rewards.configuration_error(state,event).is_empty(),"live chest pool valid: "+filename)
	check(not all_events.is_empty(),"live chest events found")
	check(state.restore(initial).is_empty(),"legacy fixture reset")
	check(Rewards.ensure_offer(state,base_event,path,rng).is_empty(),"seed existing items")
	var expected_items := Rewards.items(state,base_event)
	var legacy := state.snapshot()
	legacy.chest_offers[base_event.reward_id] = {"version":2,"pool_id":base_event.pool_id,"items":expected_items}
	check(state.restore(legacy).is_empty(),"old pending pair loads without cash")
	var before := state.snapshot()
	check(not Rewards.ensure_offer(state,base_event,directory+"missing/fail.json",rng).is_empty() and state.snapshot()==before,"failed offer migration leaves old pair intact")
	check(Rewards.ensure_offer(state,base_event,path,rng).is_empty() and Rewards.items(state,base_event)==expected_items and Rewards.spirit_stones(state,base_event)>=8,"old pending pair retains its items and gains saved cash")
	return all_events
