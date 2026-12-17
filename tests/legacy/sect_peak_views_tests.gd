extends "res://tests/changqingfeng_view_tests.gd"

const PEAKS := {
	"yunlanfeng": ["n15",["宗主居所","宗门大殿","藏经阁","议事殿","值守弟子"]],
	"bilanfeng": ["n23",["传功厅","水系修炼场","灵泉","观澜亭","传功教习"]],
	"liuyunfeng": ["n13",["传承殿","剑修演武场","身法试炼场","演武教习","剑意碑"]],
	"baicaofeng": ["n27",["丹房","药堂","药园","管园弟子","晾药架"]],
	"yunzhuanfeng": ["n21",["传承殿","制符坊","成符展架","静思亭","制符弟子"]],
	"lingqifeng": ["n10",["育兽堂","灵兽园","育兽弟子","听瀑亭","巡园弟子"]],
}

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	output = "res://artifacts/peak-views-20261121"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output+"/session.json"
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	var map := await boot("qinglanzong","base.map.quyu.qinglanzong.point.n15")
	if not map.startup_error.is_empty(): quit(1); return
	check(map.event_registry.events.size()==7,"six additional peaks plus original Changqing")
	check(map.travel.node_positions.size()==29 and map.content.get_node("Routes").get_child_count()==31,"current sect nodes and routes retained")
	check(not map.event_registry.by_point.has("base.map.quyu.qinglanzong.point.n26"),"unassigned N26 remains unassigned")
	var completed: Dictionary = map.event_state.completed.duplicate(true)
	var group := OS.get_environment("PEAK_VIEWS_GROUP")
	var peak_names: Array = PEAKS.keys()
	if group=="1": peak_names=peak_names.slice(0,3)
	elif group=="2": peak_names=peak_names.slice(3,6)
	for peak: String in peak_names:
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qinglanzong_"+peak+"_view.json"))
		var point: String = "base.map.quyu.qinglanzong.point."+PEAKS[peak][0]
		check(raw.point_id==point and map.event_registry.by_point[point]==raw.id,"correct point binding "+peak)
		check(raw.presentation.markers.size()<=5,"at most five points "+peak)
		var texts: Array = raw.presentation.markers.map(func(m): return m.text)
		check(texts==PEAKS[peak][1],"required locations "+peak)
		var background := load(raw.presentation.background) as Texture2D
		check(background.get_size()==Vector2(1963,1233) and background.get_image().has_mipmaps(),"original art and mipmaps "+peak)
		if peak=="yunlanfeng":
			var registry := MapEventRegistry.new()
			for variant in ["missing_text","bad_rect","ambiguous","bad_plate"]:
				var bad := raw.duplicate(true)
				match variant:
					"missing_text": bad.presentation.markers[0].inspect.description=""
					"bad_rect": bad.presentation.markers[0].button_rect=[1960,0,50,50]
					"ambiguous": bad.presentation.markers[0].rest={}
					"bad_plate": bad.presentation.markers[0].plate_rect=[0,-1,200,50]
				check(not registry.configure([bad],[point]).is_empty(),"reject "+variant)
		for dimensions: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
			root.size = dimensions
			await settle()
			place(map,point)
			# The fixture teleports between distant points while map processing is off.
			# Bring the destination into the viewport before exercising its real hit test.
			map.content.position = map.map_viewport.size*0.5-map.travel.node_positions[point]*map.content.scale
			map._clamp_position()
			check(not map._try_start_event(point,"click",false),"cannot open while travelling "+peak)
			map._select_destination(map.map_to_screen(map.travel.node_positions[point]))
			await settle()
			var view: Control = map.location_view
			check(map.event_state.phase=="location_view" and view.visible and map.travel.paused,"occupied node opens and pauses "+peak)
			if map.event_state.phase!="location_view": quit(1); return
			check(view.labels.title.text==raw.title and view.marker_buttons.size()==5,"correct scene and five click targets "+peak)
			check(Rect2(Vector2.ZERO,Vector2(dimensions)).encloses(view.canvas.get_global_rect()),"full frame visible "+peak+str(dimensions.x))
			for marker: Dictionary in raw.presentation.markers:
				var label: Label = view.labels[marker.id]
				var lines: int = marker.text.length() if marker.get("vertical_text",false) else 1
				check(label.get_theme_font("font").resource_path=="res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf" and label.get_line_count()==lines,"Harmony caption direction "+marker.id)
				check(label.get_theme_font("font").get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x<=label.size.x,"caption fits "+marker.id)
			await capture(peak+"-"+str(dimensions.x))
			var day := WorldCalendar.current_day(map.loadout.calendar)
			var revision: int = map.loadout.revision
			var marker_index := 0
			for marker: Dictionary in raw.presentation.markers:
				# All 30 actual button/close hits at 1080p, one per scene at 2K.
				if dimensions.x==2560 and marker_index>0: break
				await click_at(view.marker_buttons[marker.id].get_global_rect().get_center())
				check(view.detail_layer.visible and view.detail_title.text==marker.text and view.detail_body.text==marker.inspect.description,"clicked correct description "+marker.id)
				check(map.event_state.phase=="location_view" and map.travel.paused and view.visible,"description keeps parent paused")
				check(Rect2(Vector2.ZERO,Vector2(dimensions)).encloses(view.detail_panel.get_global_rect()),"description fits viewport")
				# Overlay blocks clicks through to the parent return button.
				await click_at(view.return_button.get_global_rect().get_center())
				check(view.detail_layer.visible and view.visible,"detail blocks parent return")
				if peak=="yunlanfeng" and marker_index==0:
					await capture("description-"+str(dimensions.x))
				if dimensions.x==2560:
					await key(KEY_ESCAPE)
				else:
					await click_at(view.detail_close.get_global_rect().get_center())
				check(not view.detail_layer.visible and view.visible and map.event_state.phase=="location_view","close detail keeps peak")
				marker_index+=1
			check(WorldCalendar.current_day(map.loadout.calendar)==day and map.loadout.revision==revision,"inspection has no gameplay mutation")
			await click_at(view.return_button.get_global_rect().get_center())
			check(not view.visible and not map.event_state.is_active() and not map.travel.paused and map.travel.current_node_id==point,"return retains original node "+peak)
	# Right click pops just the description, then the scene.
	place(map,"base.map.quyu.qinglanzong.point.n10")
	check(map._try_start_event("base.map.quyu.qinglanzong.point.n10","arrival",true),"arrival can reopen")
	await click_at(map.location_view.marker_buttons.values()[0].get_global_rect().get_center())
	for step in 2:
		var right := InputEventMouseButton.new()
		right.button_index=MOUSE_BUTTON_RIGHT
		right.pressed=true
		Input.parse_input_event(right)
		await settle()
		check(map.location_view.visible==(step==0) and not map.location_view.detail_layer.visible,"right click closes one layer")
		var release := InputEventMouseButton.new()
		release.button_index=MOUSE_BUTTON_RIGHT
		Input.parse_input_event(release)
		await settle()
	# Initial visits show scenery at the former recovery site as well.
	place(map,POINT)
	check(map._try_start_event(POINT,"click",true),"original Changqing opens")
	check(map.location_view.labels.size()==8 and map.location_view.icons.size()==6,"original six markers preserved")
	await click_at(map.location_view.marker_buttons["base.location_marker.changqingfeng.recovery"].get_global_rect().get_center())
	check(map.event_state.phase=="location_view" and map.location_view.detail_layer.visible and (map.rest_dialog==null or not map.rest_dialog.visible),"former recovery site shows first-visit text")
	await key(KEY_ESCAPE)
	check(map.event_state.phase=="location_view" and map.location_view.visible and not map.location_view.detail_layer.visible,"inspection Escape returns to original scene")
	await key(KEY_ESCAPE)
	check(not map.location_view.visible and not map.event_state.is_active(),"scene Escape closes normally")
	check(map.event_state.completed==completed,"scene inspection never completes events")
	FileAccess.open(output+"/validation-"+group+".json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"peaks":peak_names,"markers":peak_names.size()*5,"resolutions":[[1920,1080],[2560,1440]]},"\t"))
	print("SECT PEAK VIEWS: %d checks, %d failures"%[checks,failures])
	map.deactivate_location()
	map.queue_free()
	await settle()
	quit(1 if failures else 0)
