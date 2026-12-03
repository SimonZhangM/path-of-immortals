extends SceneTree

const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")
const SECT := "base.map.quyu.qinglanzong"
const REST := SECT+".point.n32"
var checks := 0
var failures := 0
var output := ""
var save_path := ""

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)
func settle() -> void:
	for i in 4: await process_frame
func boot(scene_name: String, point_id: String) -> Control:
	var map=load("res://scenes/maps/%s.tscn" % scene_name).instantiate()
	map.inventory_save_path=save_path
	map.defer_map_music=true
	map.defer_location_save=true
	map.defer_optional_views=true
	map.arrival_point_id=point_id
	root.add_child(map)
	map.set_process(false)
	if map.quest_story_controller!=null: map.quest_story_controller.set_process(false)
	if map.river_story_controller!=null: map.river_story_controller.set_process(false)
	check(map.startup_error.is_empty(),"scene startup: "+map.startup_error)
	await settle()
	return map
func place(map: Control, point_id: String) -> void:
	map.travel.stop_at_current_node()
	map.travel.current_node_id=point_id
	map.travel.map_position=map.travel.node_positions[point_id]
	map.travel.paused=false
	map.loadout.set_map_location(map.definition.id,point_id)
	map._visit_exploration(point_id)
	map.player.present(map.travel)
func capture(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await settle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output+"/"+label+".png")==OK,"capture "+label)

func run() -> void:
	create_timer(50).timeout.connect(func():quit(2))
	output="res://artifacts/qinglanzong-services-adopted-20261123"
	save_path=output+"/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path=output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(2560,1440)
	var map:=await boot("qinglanzong",REST)
	current_scene=map
	if not map.startup_error.is_empty():quit(1);return
	map.activate_location()
	check(map._try_start_event(REST,"click",true),"rest service initializes with adopted art")
	var event: Dictionary=map.event_registry.events["base.map_event.qinglanzong.rest_n32"]
	var rest: MapRestDialog=map.rest_dialog
	rest.present(event,true,map.loadout)
	check(rest.percentage.text=="100%" and rest.days.text=="1","full recovery and existing duration")
	check(rest.backing.texture.atlas.resource_path=="res://assets/tanchuang-tongyong-xiuxi-outdoor.webp","common outdoor background")
	check(rest.illustration.texture.resource_path==event.presentation.illustration,"approved main art")
	check(rest.title_icon.texture.atlas.resource_path==event.presentation.title_icon and rest.rest_icon.texture.atlas.resource_path==event.presentation.rest_icon,"approved title and middle art")
	check(rest.inner_frame.visible and rest.empty_title_icon.visible,"common inner frame and bespoke title logo cover")
	check(rest.illustration.get_meta("source_rect")==MapRestDialog.COMMON_ILLUSTRATION,"image aligns with recorded inner frame")
	check(rest.illustration.material is ShaderMaterial and is_equal_approx(rest.illustration.material.get_shader_parameter("draw_width"),rest.illustration.size.x),"fade uses displayed width")
	check(rest.food_button.visible,"common optional meal content retained")
	for path: String in [event.presentation.background,event.presentation.illustration,event.presentation.title_icon,event.presentation.rest_icon,"res://assets/tanchuang-qinglanzong-zongmenshangpu-boss.webp"]:
		var texture: Texture2D=load(path)
		check(texture.get_image().has_mipmaps(),"mipmaps: "+path)
	await capture("rest-adopted-2560")
	# Exercise the changed 100% recovery through the existing atomic transaction,
	# without retesting unchanged mouse routing or modifying real saves.
	var raw: Dictionary=map.loadout.snapshot()
	var saved:=Departure.initial()
	saved.accepted_location=Departure.data.accepted_location
	saved.done=["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro"]
	saved.token_received=true
	raw.quests[Departure.ID]=saved
	check(map.loadout.restore(raw).is_empty(),"isolated quest fixture")
	Departure.record_timeout(map.loadout,Departure.data.battle.id)
	for key: String in ["hp","stamina","spirit"]:
		map.player_status.resources[key]=map.player_status.maxima[key]*0.2
	var day_before:=WorldCalendar.current_day(map.loadout.calendar)
	var result:=MapTimeActions.rest(map.loadout,map.player_status,event,save_path)
	check(result.error.is_empty(),"100 percent transaction commits")
	for key: String in ["hp","stamina","spirit"]:
		check(is_equal_approx(map.player_status.resources[key],map.player_status.maxima[key]),"full resource: "+key)
	check(WorldCalendar.current_day(map.loadout.calendar)==day_before+1 and not Departure.needs_trial_rest(map.loadout),"duration and assessment rest handoff retained")
	var river: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshihewan_rest_n05.json"))
	rest.present(river,false,map.loadout)
	check(rest.inner_frame.visible and rest.illustration.material is ShaderMaterial and rest.illustration.get_meta("source_rect")==MapRestDialog.COMMON_ILLUSTRATION,"all rest scenes retain common frame and enlarged illustration")
	check(rest.percentage.text=="30%","other recovery rates unchanged")
	map._cancel_rest()
	place(map,SECT+".point.n05")
	check(map._try_start_event(SECT+".point.n05","click",true),"shop starts with adopted art")
	check(map.shop_dialog.illustration.texture!=null and map.shop_dialog.conversation_view.library.definition.id=="base.npc.tangyinghe","merchant art with approved Tang conversation")
	map.shop_dialog.set_selling(false)
	map.shop_dialog.set_category("material")
	await capture("shop-adopted-2560")
	FileAccess.open(output+"/validation.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"mouse_checks":false,"inner_frame":[76,82,1381,748],"illustration":[78,84,738,744],"fade_start":0.90},"\t"))
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("QINGLAN SERVICE ART: ",checks," checks; ",failures," failures")
	# Release the coroutine's resource references before the renderer shuts down.
	quit.call_deferred(1 if failures else 0)
