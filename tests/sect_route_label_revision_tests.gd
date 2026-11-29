extends "res://tests/changqingfeng_view_tests.gd"

const SECT := "base.map.quyu.qinglanzong"

func run() -> void:
	output="res://artifacts/sect-routes-labels-20261121"
	DirAccess.make_dir_recursive_absolute(output)
	save_path=output+"/session.json"
	MapLoadoutStore.GameSaveSession.index_path=output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(1920,1080)
	var visual_only := OS.get_environment("SECT_LABEL_VISUAL_ONLY")=="1"
	var map := await boot("qinglanzong",SECT+".point.n15")
	if not map.startup_error.is_empty(): quit(1); return
	if not visual_only:
		var points: Node=map.content.get_node("Points")
		var routes: Node=map.content.get_node("Routes")
		check(points.get_child_count()==27 and routes.get_child_count()==29,"27 nodes and 29 curves including the Lingqi shortcut")
		check(not points.has_node("N16") and not points.has_node("N25"),"retired terminal pins removed")
		check(points.get_node("N15").position==Vector2(2125,598),"red circle position retained")
		check(points.get_node("N15/Sign/LocationIcon").texture.atlas.resource_path.ends_with("map-icon-qinglanzong-zongmen-dadian.webp"),"plaza sign moved to red circle")
		check(points.get_node("N24").location_note=="观测所" and points.get_node("N24/Sign/LocationIcon").texture.atlas.resource_path.ends_with("map-icon-qinglanzong-guancesuo.webp"),"left blue circle becomes observatory")
		check(points.get_node("N28").position==Vector2(1529,859) and points.get_node("N29").position==Vector2(2547,800),"two blue circles calibrated")
		check(not points.get_node("N28").has_node("Sign") and not points.get_node("N29").has_node("Sign"),"new road points remain ordinary")
		var edges: Array[Dictionary]=[]
		var ids: Array[String]=[]
		for route: MapRoute in routes.get_children():
			ids.append(route.route_id)
			var a: MapRoutePoint=route.get_node(route.start_point)
			var b: MapRoutePoint=route.get_node(route.end_point)
			edges.append({"id":route.route_id,"from":a.point_id,"to":b.point_id,"curve":route.curve})
		check(not ids.has(SECT+".route.r24") and not ids.has(SECT+".route.r26") and ids.has(SECT+".route.r29") and ids.has(SECT+".route.r30"),"route IDs kept stable with retired gaps")
		var travel := MapTravelState.new()
		check(travel.configure(map.travel.node_positions,edges,SECT+".point.n01",100,180).is_empty(),"all curve endpoints valid")
		for point: String in travel.node_positions:
			check(point==SECT+".point.n01" or not travel.shortest_path(SECT+".point.n01",point).is_empty(),"graph connected "+point)
		for pair in [["n12","n22","n28"],["n14","n23","n29"]]:
			var path: Array[Dictionary]=travel.shortest_path(SECT+".point."+pair[0],SECT+".point."+pair[1])
			check(path.size()==2 and path[0].to==SECT+".point."+pair[2],"inserted point is on original road")
			travel.current_node_id=SECT+".point."+pair[0]
			travel.map_position=travel.node_positions[travel.current_node_id]
			check(travel.request_destination(SECT+".point."+pair[1]),"request connected destination")
			for step in 100:
				travel.advance(1.0)
				if travel.mode=="idle": break
			check(travel.current_node_id==SECT+".point."+pair[1],"actual traversal crosses new point")
		for pair in [["n16","n15"],["n25","n24"]]:
			var candidate: Dictionary=MapLoadoutStore.candidate(map.loadout)
			var raw: Dictionary=map.loadout.snapshot()
			raw.map_location={"map_id":SECT,"point_id":SECT+".point."+pair[0]}
			raw.map_previous_location=raw.map_location.duplicate()
			check(candidate.error.is_empty() and candidate.state.restore(raw).is_empty(),"old save loads "+pair[0])
			check(candidate.state.map_location.point_id==SECT+".point."+pair[1] and candidate.state.map_previous_location.point_id==SECT+".point."+pair[1],"old current and previous location remapped")
		# A single direct input check for the moved scene entry.
		map._select_destination(map.map_to_screen(map.travel.node_positions[SECT+".point.n15"]))
		check(map.event_state.active_event().get("id","")=="base.map_event.qinglanzong.yunlanfeng_view" and map.location_view.visible,"red-circle click opens Yunlan")
		await click_at(map.location_view.return_button.get_global_rect().get_center())
		check(not map.event_state.is_active() and map.travel.current_node_id==SECT+".point.n15","returns to red circle")
		for point: MapRoutePoint in points.get_children(): point.present_exploration(true,true)
		for route: MapRoute in routes.get_children(): route.present_exploration(true,false,false,72)
		map.content.scale=Vector2.ONE*0.85
		map.content.position=Vector2(-720,-100)
		map._clamp_position()
		await capture("sect-north-routes-1920")
	else:
		place(map,SECT+".point.n14")
		for point: MapRoutePoint in map.content.get_node("Points").get_children(): point.present_exploration(true,true)
		for route: MapRoute in map.content.get_node("Routes").get_children(): route.present_exploration(true,false,false,72)
		map.content.scale=Vector2.ONE*0.85
		map.content.position=Vector2(-720,-100)
		map._clamp_position()
		await capture("sect-north-routes-1920")
		map.location_view=preload("res://scripts/map/map_location_view.gd").new()
		map.add_child(map.location_view)
		map.location_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var reused := 0
	var integrated := 0
	var pending := 0
	var raw_people: Dictionary
	for slug in ["yunlanfeng","bilanfeng","liuyunfeng","baicaofeng","yunzhuanfeng","lingqifeng","changqingfeng"]:
		var raw: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qinglanzong_"+slug+"_view.json"))
		for marker: Dictionary in raw.presentation.markers:
			if slug!="changqingfeng":
				if marker.get("icon_pending",false):
					pending+=1
					check(marker.icon=="","pending socket has no obsolete icon")
				elif marker.icon.begins_with("res://assets/UI-map-qinglanzong-changqingfeng-"):
					reused+=1
					check(marker.icon.begins_with("res://assets/UI-map-qinglanzong-changqingfeng-"),"reused only approved Changqing family")
				else:
					integrated+=1
					check(marker.icon.begins_with("res://assets/UI-map-qinglanzong-"+slug+"-") and ResourceLoader.exists(marker.icon),"new icon belongs to current peak")
		for dimensions: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
			root.size=dimensions
			map.location_view.present(raw)
			await settle()
			var view: Control=map.location_view
			for marker: Dictionary in raw.presentation.markers:
				var plate: TextureRect=view.plates[marker.id]
				check(plate.texture.resource_path==marker.plate_image and plate.texture.get_image().has_mipmaps(),"specified plate texture and mipmap")
				check(is_equal_approx(plate.rotation,deg_to_rad(float(marker.plate_rotation))),"clockwise portrait rotation only")
				var label: Label=view.labels[marker.id]
				var source: Rect2=label.get_meta("source_rect")
				var factor: float=view.canvas.size.x/1963.0
				check(label.size.y<=source.size.y*factor+1.1,"caption height fits "+marker.id+str(dimensions.x))
				check(label.get_theme_font("font").get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_CENTER,-1,label.get_theme_font_size("font_size")).x<=label.size.x,"caption width fits")
				check(view.icons.has(marker.id)!=bool(marker.get("icon_pending",false)),"pending slots hidden without removing plates")
			await capture(slug+"-"+str(dimensions.x))
		if slug=="lingqifeng": raw_people=raw
	check(reused==14 and integrated==16 and pending==0,"14 reused slots and 16 integrated new icons; none pending")
	if not visual_only:
		# One actual click on a newly vertical person target, no repeated tests for every label.
		map.location_view.present(raw_people)
		await settle()
		var person: String="base.location_marker.lingqifeng.keeper"
		await click_at(map.location_view.marker_buttons[person].get_global_rect().get_center())
		check(map.location_view.detail_layer.visible and map.location_view.detail_title.text=="育兽弟子","vertical person target opens unchanged content")
		await click_at(map.location_view.detail_close.get_global_rect().get_center())
		check(not map.location_view.detail_layer.visible,"person detail returns to scene")
	FileAccess.open(output+("/visual-validation.json" if visual_only else "/validation.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"pending_icons":pending,"reused_slots":reused,"map_nodes":27,"map_routes":28},"\t"))
	print("SECT ROUTE LABEL REVISION: %d checks, %d failures"%[checks,failures])
	map.deactivate_location()
	map.queue_free()
	await settle()
	quit(1 if failures else 0)
