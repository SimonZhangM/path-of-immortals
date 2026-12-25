extends "res://tests/save_actions_tests.gd"
## Exercise real opening, tracker picking and exploration. Keep tutorial data
## isolated from player saves by running under the project test launcher.
const Memory = preload("res://scripts/ui/guide_memory.gd")
const NewGame = preload("res://scripts/entry/new_game_state.gd")
const ROLE := {"full_name":"林溪","gender":"female","root_selection":{"elements":["water"]}}

func run() -> void:
	create_timer(60).timeout.connect(func(): quit(2))
	directory = "user://guide_test/"
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"last.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	var settings := root.get_node("GameSettings")
	settings.apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false,"beginner_guides":true},false)
	settings.set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"base content")
	var created := NewGame.create(ROLE,registry)
	check(created.error.is_empty(),"create guide character")
	if failures: quit(1); return
	var state: MapLoadoutState = created.state
	var path := Slots.quick_path()
	check(not state.guide_id.is_empty() and Files.write(path,state.snapshot())==OK,"new character opts into guides")
	check(Session.begin_resume(path),"launch with loading cover")
	if failures: quit(1); return
	var router = load("res://scripts/map/map_session_start.gd").new()
	router.defer_map_music = true
	root.add_child(router)
	while current_scene == null: await process_frame
	var map = current_scene
	var guide = map.guides
	check(map.startup_error.is_empty() and guide != null and map.loadout.guide_id == state.guide_id,"restore guide identity")
	if failures: quit(1); return
	await settle()
	check(guide.key.is_empty() and map.quest_story_controller.waiting_idle,"no tour during opening wait")
	var deadline := Time.get_ticks_msec()+4000
	while not map.dialogue.visible and Time.get_ticks_msec()<deadline: await process_frame
	check(map.dialogue.visible and guide.key.is_empty(),"first wake line")
	map._advance_dialogue()
	await settle()
	check(map.dialogue.visible and guide.key.is_empty(),"second wake line")
	map._advance_dialogue()
	# The last story illustration fades away before controls return.
	deadline = Time.get_ticks_msec()+3000
	while guide.key.is_empty() and Time.get_ticks_msec()<deadline: await process_frame
	await settle()
	check(guide.key=="region" and guide._pages.size()==5,"tour after dialogue")
	if failures: quit(1); return
	await click(map.status_header.bars.stamina.get_parent())
	await settle()
	check(guide.page==1,"select the resource section directly")
	await click(guide._card.find_child("Dismiss",true,false))
	await settle()
	check(guide.key.is_empty() and guide.memory.available("route"),"dismiss this tour only")
	var roads: Dictionary = map.travel.revealed_routes.duplicate()
	await click(map.quest_tracker_controller.tracker.cards[0])
	await settle()
	check(guide.key=="route" and guide._step.point_id.ends_with(".n06") and guide._areas.size()==1,"independent route hint after closing tour")
	check(map.travel.current_node_id.ends_with(".n03") and map.travel.mode=="idle","locate without walking")
	check(map.travel.revealed_routes==roads and not map.travel.request_destination(QuestStory.data.shop.point_id),"no unexplored shortcut")
	if failures: quit(1); return
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = guide._areas[0].get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)
	await settle()
	check(guide.key.is_empty(),"moving dismisses route hint")
	map.travel.advance(15)
	check(map.travel.current_node_id==guide.STEP and not guide.memory.available("route"),"reach N06 through highlight")
	settings.apply_values({"beginner_guides":false},false)
	map.set_inventory_open(true)
	await settle()
	check(guide.key.is_empty() and not guide.memory.enabled(),"disabled during play")
	map.set_inventory_open(false)
	await settle()
	settings.apply_values({"beginner_guides":true},false)
	var saved := Memory.new(state.guide_id)
	check(saved.available("bag") and not saved.available("region") and not saved.available("route"),"closed and learned records survive re-enable and reload")
	var fresh := ContentRegistry.new()
	check(fresh.load_base_content(),"new character loads its own catalog")
	var other := NewGame.create(ROLE,fresh)
	check(other.error.is_empty() and other.state.guide_id!=state.guide_id and Memory.new(other.state.guide_id).available("region"),"separate same-name character "+other.error)
	var legacy := state.snapshot()
	legacy.erase("guide_id")
	check(state.restore(legacy).is_empty() and not Memory.new(state.guide_id).enabled() and not state.snapshot().has("guide_id"),"no retroactive guides")
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("BEGINNER_GUIDES: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)
