extends "res://tests/river_quest_tests.gd"
## Static text-layout preview only; no pointer or gameplay input.

func preview(event: Dictionary, index: int, label: String) -> void:
	var registry := MapEventRegistry.new()
	registry.events[event.id] = event
	check(map.dialogue.prepare(registry).is_empty(),"prepare preview resources: "+label)
	for resolution: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		var text := DialogueJournal.render_text(event.lines[index],state.narrative)
		map.dialogue.present(event,text,event.line_speakers[index],"dialogue",index)
		await create_timer(2.1 if event.get("illustration",{}).has("root_display") else 0.3).timeout
		await settle()
		check(map.dialogue.text_label.get_parsed_text()==text,"correct revised line displayed: "+label)
		check(map.dialogue.text_label.get_content_height()<=map.dialogue.text_label.size.y+1,"text fits: "+label+"/"+str(resolution.x))
		await shot(label+"-"+str(resolution.x))

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	directory = "res://artifacts/dialogue-revision-20261127/preview/"
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	await switch_to("qinglanzong",1)
	if not map.startup_error.is_empty(): quit(1); return
	var raw := state.snapshot()
	raw.growth.roots = ["metal","wood","water","wind","thunder"]
	check(state.restore(raw).is_empty(),"preview roots fixture")
	var roots := QinglanDepartureQuest.event("root_test_5",state)
	for i in roots.lines.size():
		if roots.lines[i].begins_with("对。灵根是你感应"):
			await preview(roots,i,"root-teaching")
	var side := MountainSideQuests.event(MountainSideQuests.NAME,"intro")
	for i in side.lines.size():
		if side.lines[i].begins_with("（他始终不肯说"):
			await preview(side,i,"uncertain-introduction")
	var registration := QinglanDepartureQuest.event("registration",state)
	for i in registration.lines.size():
		if registration.lines[i].begins_with("当时看他伤得重"):
			await preview(registration,i,"registration-thanks")
	Meta.stop()
	map.deactivate_location()
	map.free()
	await settle()
	print("DIALOGUE STATIC PREVIEW: %d checks; %d failures; %s"%[checks,failures,directory])
	quit(1 if failures else 0)
