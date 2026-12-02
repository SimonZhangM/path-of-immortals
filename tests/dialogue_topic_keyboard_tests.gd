extends "res://tests/river_quest_tests.gd"

func key(code: Key, echo := false, physical := false) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	if not physical: event.keycode=code
	event.pressed=true
	event.echo=echo
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)
	await settle()

func show_topics(view: MapClinicDialog) -> void:
	var steps:=0
	while view._available_topic_indices().is_empty() and steps<40:
		await key(KEY_SPACE)
		steps+=1
	check(steps<40,"welcome exposes topic cards")

func seen_total(npc: String) -> int:
	var total:=0
	for number in state.narrative.npcs[npc].seen.values(): total+=int(number)
	return total

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory="res://artifacts/dialogue-topic-keyboard-20261129/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path=directory+"auto.json"
	Session.index_path=directory+"session.json"
	Session.clear_selection()
	path=Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	for spec: Array in [["qingshizhen",32,"clinic"],["qingshizhen",16,"shop"],["qingshizhen",13,"inn"],["qinglanzong",19,"clinic"]]:
		await switch_to(spec[0],spec[1])
		map.set_process(false)
		check(map._try_start_event(map.travel.current_node_id,"click",true),"open actual dialogue host "+str(spec))
		var view: MapClinicDialog
		if spec[2]=="shop": view=map.shop_dialog.conversation_view
		elif spec[2]=="inn": view=map.inn_dialog
		else: view=map.clinic_dialog
		check(view!=null and view.is_visible_in_tree(),"common topic view visible")
		if view==null: quit(1); return
		await show_topics(view)
		var npc: String=view.library.definition.id
		check(view._topic_cursor==0,"first topic selected by default "+npc)
		check(view.topic_buttons[0].get_theme_stylebox("normal").bg_color.a>0 and view.topic_buttons[1].get_theme_stylebox("normal").bg_color.a==0,"only first default highlight")
		var before: Dictionary=state.narrative.duplicate(true)
		await key(KEY_RIGHT)
		check(view._topic_cursor==1 and state.narrative==before,"right selects card without reading topic")
		await key(KEY_RIGHT,true)
		check(view._topic_cursor==1,"held arrow ignored")
		await key(KEY_LEFT,false,true)
		check(view._topic_cursor==0,"physical left key supported")
		await key(KEY_LEFT)
		check(view._topic_cursor==2,"left wraps to last topic")
		await key(KEY_RIGHT)
		check(view._topic_cursor==0 and state.narrative==before,"right wraps without narrative mutation")
		var total:=seen_total(npc)
		await key(KEY_SPACE)
		check(view._view.selected==view._view.topics[0].id and seen_total(npc)==total+1,"space confirms default topic exactly once")
		before=state.narrative.duplicate(true)
		await key(KEY_SPACE,true)
		check(state.narrative==before,"held space does not read more")
		await key(KEY_RIGHT)
		before=state.narrative.duplicate(true)
		var target: String=view._view.topics[1].id
		await key(KEY_SPACE,false,true)
		check(view._view.selected==target and state.narrative!=before,"physical space confirms highlighted topic")
		await click(view.topic_buttons[2])
		check(view._topic_cursor==2 and view._view.selected==view._view.topics[2].id,"mouse topic click synchronizes keyboard cursor")
		if spec[0]=="qingshizhen" and spec[1]==32:
			if DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png(directory+"topic-selected.png")==OK,"capture selected third topic")
			await click(view.treatment_tab)
			before=state.narrative.duplicate(true)
			await key(KEY_RIGHT)
			await key(KEY_SPACE)
			check(state.narrative==before and view.mode=="treatment","treatment ignores topic keys")
		await click(view.leave_button)
		check(not map.event_state.is_active(),"leave dialogue")
		check(map._try_start_event(map.travel.current_node_id,"click",true),"reopen host")
		if spec[2]=="shop": view=map.shop_dialog.conversation_view
		elif spec[2]=="inn": view=map.inn_dialog
		else: view=map.clinic_dialog
		await show_topics(view)
		check(view._topic_cursor==0,"reopening defaults to first topic")
		await click(view.leave_button)
	Meta.stop()
	map.deactivate_location()
	map.free()
	await settle()
	print("Dialogue topic keyboard: %d checks, %d failures; %s"%[checks,failures,directory])
	quit(1 if failures else 0)
