extends "res://tests/map_shop_tests.gd"
const Model = preload("res://scripts/map/map_enhancement_model.gd")
const OUT := "res://artifacts/consumables-20261202/"

func run() -> void:
	AudioServer.set_bus_mute(0,true)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED;root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	var map=load("res://scenes/maps/qinglanzong.tscn").instantiate()
	map.inventory_save_path="";map.defer_map_music=true
	root.add_child(map);map.set_process(false);await settle()
	var raw:Dictionary=map.loadout.snapshot()
	raw.placements=[];raw.owned_units={"preview.paper":"base.map_item.talisman_chiyanfu"};raw.unit_enhancements={"preview.paper":1};raw.warehouses={}
	check(map.loadout.restore(raw).is_empty(),"preview fixture")
	var point:="base.map.quyu.qinglanzong.point.n05"
	map.travel.current_node_id=point;map.travel.mode="idle"
	check(map._try_start_event(point,"click",true),"preview shop startup")
	await settle()
	map.shop_dialog.set_crafting()
	var panel:Control=map.shop_dialog.crafting_panel
	panel.result_record=Model.bag_units(map.loadout,false,"sect")[0]
	panel.result_record.batch_count=20
	panel.refresh()
	for resolution in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size=resolution;await settle();await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT+"batch-caption-%d.png"%resolution.x)
		var caption:Label=panel.slot_bodies[3].get_child(2)
		check(caption.text=="强化1 · 20张","complete stage and batch caption")
		check(caption.get_theme_font("font").get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.get_theme_font_size("font_size")).x<=caption.size.x,"caption fits actual width")
	map._close_shop();map.queue_free();await settle()
	print("BATCH CAPTION PREVIEW: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
