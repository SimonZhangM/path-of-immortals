extends "res://tests/qingheyuan_tests.gd"

const POINT := "base.map.quyu.qinglanzong.point.n33"
const EVENT := "base.map_event.qinglanzong.home_rest"
const WAREHOUSE := "base.warehouse.qinglanzong.home"
const TOWN_WAREHOUSE := "base.warehouse.qingshizhen.home"

func click(control: Control) -> void:
	for down in [true,false]:
		var input:=InputEventMouseButton.new()
		input.position=control.get_global_rect().get_center()
		input.button_index=MOUSE_BUTTON_LEFT
		input.pressed=down
		root.push_input(input,true)
	await settle()

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output="res://artifacts/qinglanzong-home-service-20261123"
	DirAccess.make_dir_recursive_absolute(output)
	save_path=output+"/session-%d.json" % Time.get_ticks_usec()
	MapLoadoutStore.GameSaveSession.index_path=output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	var map:=await boot("qinglanzong",POINT)
	current_scene=map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	place(map,POINT)
	var town: Node=load("res://scenes/maps/qingshizhen_layout.tscn").instantiate()
	var source: Sprite2D=town.get_node("Points/N03/Sign")
	var sign: Sprite2D=map.content.get_node("Points/N33/Sign")
	check(sign.texture.atlas==source.texture.atlas and sign.texture.region==source.texture.region and sign.scale==source.scale and sign.position==source.position,"same round frame and geometry as town home")
	var icon: Sprite2D=sign.get_node("RestIcon")
	var source_icon: Sprite2D=source.get_node("RestIcon")
	check(icon.texture.atlas==source_icon.texture.atlas and icon.texture.region==source_icon.texture.region and icon.scale==source_icon.scale,"same home icon crop and scale")
	town.free()
	check(map.event_registry.by_point.get(POINT)==EVENT,"home event registered")
	check(not map._try_start_event(POINT,"arrival",true),"arrival does not auto-open")
	check(map._try_start_event(POINT,"click",true),"click opens home popup")
	var dialog: MapRestDialog=map.rest_dialog
	var original: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_home_rest.json"))
	check(dialog.backing.texture.atlas.resource_path==original.presentation.background and dialog.illustration.texture.resource_path=="res://assets/tanchuang-huifu-qinglanzong-wodezhusuo.webp","shared home background with adopted sect bedroom")
	check(dialog.rest_icon.visible and dialog.rest_icon.texture.atlas.resource_path=="res://assets/tanchuang-huifu-qinglanzong-wodezhusuo-small.webp","adopted bedroom small art")
	check(dialog.heading.text=="我的住所" and dialog.description.text.contains("青岚宗"),"local residence copy")
	check(dialog.percentage.text=="100%" and dialog.days.text=="1","same full recovery and one day")
	check(dialog.warehouse_button.visible and dialog.start_button.visible,"warehouse and rest actions visible")
	await capture("home-1080")
	await click(dialog.later_button)
	check(not map.event_state.is_active() and not dialog.visible,"cancel returns to map")
	check(map._try_start_event(POINT,"click",true),"reopen for warehouse")
	var day_before:=WorldCalendar.current_day(map.loadout.calendar)
	var original_town: Dictionary=map.loadout.warehouses.get(TOWN_WAREHOUSE,{}).duplicate()
	await click(dialog.warehouse_button)
	check(map.is_inventory_open() and map.inventory_screen.warehouse_id==WAREHOUSE and not dialog.visible,"warehouse button opens independent residence storage")
	var item: String=""
	for record: Dictionary in map.loadout.storage_records():
		if record.name=="火砂": item=record.id; break
	check(not item.is_empty(),"available fixture item")
	if item.is_empty(): quit(1); return
	map._transfer_warehouse(WAREHOUSE,item,false,false,1)
	check(map.loadout.warehouses.get(WAREHOUSE,{}).size()==1,"deposit uses new warehouse")
	check(map.loadout.warehouses.get(TOWN_WAREHOUSE,{})==original_town,"town warehouse unchanged")
	var candidate:=MapLoadoutStore.candidate(map.loadout)
	check(candidate.error.is_empty(),"warehouse reload candidate")
	if not candidate.error.is_empty(): quit(1); return
	check(MapLoadoutStore.load_into(candidate.state,save_path).is_empty() and candidate.state.warehouses.get(WAREHOUSE,{})==map.loadout.warehouses.get(WAREHOUSE,{}),"stored item persists")
	await capture("warehouse-1080")
	map._transfer_warehouse(WAREHOUSE,item,true,false,1)
	check(map.loadout.warehouses.get(WAREHOUSE,{}).is_empty(),"withdraw returns deposited item")
	check(WorldCalendar.current_day(map.loadout.calendar)==day_before,"warehouse costs no day")
	map._close_home_warehouse()
	check(not map.event_state.is_active() and not map.is_inventory_open(),"warehouse exit returns to map")
	check(map._try_start_event(POINT,"click",true),"reopen for rest")
	for resource in ["hp","stamina","spirit"]: map.player_status.set_resource(resource,0.25)
	await click(dialog.start_button)
	check(not dialog.visible and not map.player_status.needs_rest(),"rest button restores all resources")
	check(WorldCalendar.current_day(map.loadout.calendar)==day_before+1,"rest advances exactly one day")
	check(not map.event_state.completed.has(EVENT) and sign.visible,"home remains repeatable")
	check(map._try_start_event(POINT,"click",true) and not dialog.start_button.disabled,"full resources can still rest")
	map._cancel_rest()
	map.deactivate_location()
	map.queue_free()
	current_scene = null
	await settle()
	print("QINGLAN HOME: %d checks; %d failures" % [checks,failures])
	quit(1 if failures else 0)
