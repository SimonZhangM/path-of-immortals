extends "res://tests/map_battle_resource_tests.gd"

const SITE := "base.map.quyu.qingshihewan.point.n32"
const OUT := "res://artifacts/cultivation-feedback-live-20261217/"

func capture_sample(key: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+key+".png")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	create_timer(48).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	MapEventState.session_completed.clear()
	var map=load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path="user://feedback-%d.json" % Time.get_ticks_usec()
	map.arrival_point_id=POINT
	map.defer_optional_views=true
	root.add_child(map)
	current_scene=map
	await settle()
	check(map.startup_error.is_empty(),"map startup")
	var state: MapLoadoutState=map.loadout
	var source:=state.snapshot()
	source.growth=CultivationGrowth.initial(1)
	source.growth.resources={"hp":10000,"stamina":8000,"spirit":10000}
	source.growth.layer=3
	source.growth.progress=CultivationGrowth.target(source.growth)-1
	source.growth.experience=150
	source.placements=[]
	source.owned_units["test.guide"]="base.map_item.training_guide_stone"
	check(state.restore(source).is_empty(),"restore third layer fixture")
	check(map.growth_feedback==null,"restore never plays promotion")
	var battle:=await enter_battle(map)
	var game: GameManager=battle.get_node("GameManager")
	game.simulation._finish("victory",12_000_000)
	game._process(0)
	check(map.growth_feedback==null,"no effect over victory")
	map=await return_from(battle)
	check(map.growth_feedback!=null and map.growth_feedback.tier==0,"third to fourth on visible map")
	if map.growth_feedback!=null:
		var first=map.growth_feedback
		first.timeline.pause()
		check(first.reward_text=="历练 +25" and first.rank.ghost.text=="炼气·初" and map.status_header.hero_rank.text=="炼气·中","layer reward excludes combat experience")
		first.animate(1.32)
		await capture_sample("battle")
		first.timeline.custom_step(5.0)
		check(map.growth_feedback==null and map.player.material==null,"end restores appearance")
		check(map._layer_chime != null and map._layer_chime.playing and map._layer_chime.bus=="Effects","battle-return chime outlives visual")
	map.set_process(false)
	map.event_state.cancel_encounter()
	root.size=Vector2i(2560,1440)
	await settle()
	for sample in [[6,7,1],[9,10,2],[2,3,0],[3,5,1]]:
		var raw:=state.snapshot()
		raw.growth.layer=sample[1]
		raw.growth.progress=0
		check(state.restore(raw).is_empty(),"restore new layer")
		map.present_layer_gain(sample[0])
		check(map._layer_chime==null or not map._layer_chime.playing,"next layer retires previous sound before its first frame")
		var fx=map.growth_feedback
		fx.timeline.pause()
		check(fx.tier==sample[2],"tier follows last crossed boundary")
		check((fx.rank==null)==(sample[0]==2),"only replace changed phase")
		if sample[0]==3: check(fx.reward_text=="历练 +50","multiple layers in one notice")
		fx.animate(1.42)
		var settings = root.get_node("GameSettings")
		var initial: bool = settings.value("ui_particles")
		for enabled in [false, true, initial]:
			settings.apply_values({"ui_particles": enabled}, false)
			check(fx.front.visible==enabled and fx.base.visible==enabled and fx.halo.visible==enabled and fx.emblem.visible==enabled, "live particles follow setting")
			check(fx.title.visible and (fx.rank==null or fx.rank.glows.visible==enabled), "title retained and rank glow follows setting")
		if sample[0]==9:
			check(fx.title.position.y>200 and fx.stage_to=="炼气十层","full tenth layer caption")
			await capture_sample("last")
		fx.timeline.custom_step(5.0)
		await process_frame
		check(map._layer_chime != null and map._layer_chime.playing and map._layer_chime.stream==map.GrowthFeedback.CHIMES[sample[2]],"tier chime on map after visual")
	var update:=state.snapshot()
	update.growth.layer=6
	update.growth.progress=CultivationGrowth.target(update.growth)-1
	update.placements=[]
	update.narrative.flags[RiverQuest.CULTIVATION_UNLOCKED_FLAG]=true
	check(state.restore(update).is_empty(),"setup the training threshold")
	check(state.inventory.add_item("test.guide","base.map_item.training_guide_stone",Vector2i.ZERO),"equip guide")
	state.storage.take_one("test.guide")
	map.travel.current_node_id=SITE
	map.travel.map_position=map.travel.node_positions[SITE]
	map.travel.stop_at_current_node()
	check(map._start_registered_event(SITE,"arrival",true),"open training event")
	await settle()
	map._request_cultivation("cultivation",5)
	var session: MapCultivationSession=map.cultivation_session
	check(session!=null,"start a real training session: "+map.event_state.phase+" "+map.cultivation_dialog.notice.text)
	if session!=null:
		session.set_paused(false,WorldCalendar.current_day(state.calendar))
		session.advance(2.)
		check(state.growth.layer==7 and map.growth_feedback!=null,"committed training step emits notice: "+session.error)
		if map.growth_feedback!=null:
			var disc=map.growth_feedback
			disc.timeline.pause()
			check(disc.board and disc.rank.ghost.text=="炼气·中" and map.status_header.hero_rank.text=="炼气·后","disc and header change together")
			disc.animate(1.43)
			await capture_sample("disc")
			map._close_cultivation()
			disc.animate(1.72)
			check(disc.text_only and not disc.front.visible and not disc.behind.visible,"leaving training retires both particle layers")
			disc.timeline.custom_step(5.)
			check(map.growth_feedback==null,"no second map effect after training")
			check(map._layer_chime != null and map._layer_chime.playing,"training tail remains on map")
	map.deactivate_location()
	check(map._layer_chime != null and not map._layer_chime.playing,"map departure stops the tail")
	map.queue_free()
	await settle()
	print("Cultivation feedback: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
