extends "res://tests/ali_spring_tests.gd"
## Short route with fruit, then the two gender-specific callbacks.
const FRUIT := "base.material.yanbilingyuan_shanlingguo"
const ROAD := "base.map.quyu.qinglanshandao"
const GUARD := ROAD+".point.n18"

func preview_travel(label: String) -> void:
	if not render: return
	await create_timer(0.65).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tmp/ali-travel-"+label+".png")

func check_memories() -> void:
	var history := state.narrative.duplicate(true)
	var scene := Q.event(Q.BRIDGE,"memory")
	Q.Memories.apply(scene,Q.Memories.select(scene,history))
	check("你不也躲得开" in scene.lines[60] and "疼不疼" in scene.female_lines["59"],"bridge remembers shielding the fox")
	history.map_dialogues.erase("base.map_event.ali.stone")
	check(Q.Memories.select(Q.event(Q.BRIDGE,"memory"),history).is_empty(),"no stone, no callback")
	for gender in ["male","female"]:
		history.identity.gender = gender
		for ate in [false,true]:
			for hugged in [false,true]:
				history.map_dialogues["base.map_event.ali.roast"] = -1 if ate else 5
				history.flags["base.story.ali.coast_hug"] = hugged
				var form := Q.event(ID,"form")
				var keys := Q.Memories.select(form,history)
				check(Q.Memories.valid(form,keys),"valid selection")
				Q.Memories.apply(form,keys)
				var text := "".join(form.lines)
				check(("烧鸡腿" in text)==ate and ("爪子太短" in text)==hugged,"only actual events are recalled")
				check(("抱得可好了" in text)==(hugged and gender=="female"),"gender-specific reply")
				check(form.lines[form.name_line].begins_with("我叫阿璃") and form.illustration.resume_line==form.name_line-1,"art ends before the name")
				check(form.female_lines[str(form.lines.find("小哥哥！"))]=="小姐姐！","address remains aligned")

func run() -> void:
	create_timer(75).timeout.connect(func(): quit(2))
	directory = "user://ali-travel-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	seed_quest_save(path,A.MAP,16)
	await switch_to("biluolingyuan",16)
	bind_fox()
	var fixture := state.snapshot()
	fixture.owned_units["test.fruit.1"] = FRUIT
	fixture.narrative.identity.gender = "female"
	fixture.narrative.map_dialogues = {"base.map_event.ali.roast":-1}
	fixture.narrative.flags["base.story.ali.coast_hug"] = true
	check(state.restore(fixture).is_empty() and MapLoadoutStore.save(state,path).is_empty(),"fruit and past events")
	await switch_to("qinglanshandao",38)
	for i in 10:
		if map.event_state.phase!="dialogue": break
		map._advance_dialogue()
	check(map.travel.request_destination(GUARD),"approach the guardian")
	map.travel.advance(30.0)
	check(map.event_state.active_id=="base.map_event.ali.stone","fruit does not interrupt rescue: "+map.event_state.active_id)
	if failures: quit(1); return
	for i in 7:
		if i==4:
			check(map.dialogue.picture.illustration.texture.resource_path.ends_with("ali-stone-female.png"),"female shield art")
			await preview_travel("stone")
		map._advance_dialogue()
	var panel: MapEncounterDialog = map.encounter_dialog
	check(panel.visible and panel.offer_button.visible and panel.offer_button.text=="给它水果" and not panel.fight_button.disabled,"all choices in the encounter")
	if failures: quit(1); return
	await preview_travel("encounter")
	var original: String = map.inventory_save_path
	map.inventory_save_path = directory+"missing/file.json"
	await click(panel.offer_button)
	map.inventory_save_path = original
	check(panel.visible and not panel.error_label.text.is_empty() and state.storage.quantities_by_item().get(FRUIT,0)==1,"failed save keeps the offer")
	await click(panel.offer_button)
	check(not panel.visible and map.event_state.phase=="dialogue" and "抛出一颗山灵果" in map.event_state.current_line(),"click directly starts departure")
	if failures: quit(1); return
	for i in 3: map._advance_dialogue()
	check(not map.travel.paused and not map.travel.hidden_points.has(ROAD+".point.n19") and not state.storage.quantities_by_item().has(FRUIT),"passage opens once")
	check_memories()
	if failures: quit(1); return
	await switch_to("biluolingyuan",16)
	arrive(36)
	advance_to("form",26)
	check("可在海边" in map.event_state.current_line(),"female version begins")
	advance_to("form",37)
	check("烧鸡腿" in map.event_state.current_line() and map.dialogue.picture.requested_visible,"meal callback and second picture")
	await switch_to("biluolingyuan",36)
	check(progress().line==37 and not Roster.transformed(state.narrative),"reload before adjusted name line")
	advance_to("form",45)
	check(map.dialogue.speaker_name.text=="少女" and not map.dialogue.picture.requested_visible,"name not yet spoken")
	advance_to("form",46)
	check(Roster.transformed(state.narrative),"name learned at new cursor")
	advance_to("form")
	check(progress().done==["form"] and not progress().has("memories"),"clean end of the expanded scene")
	print("ALI_TRAVEL ",checks," checks, ",failures," failures")
	map.deactivate_location()
	map.free()
	quit(1 if failures else 0)
