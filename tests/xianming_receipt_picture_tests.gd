extends "res://tests/mountain_side_quests_tests.gd"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory="res://artifacts/xianming-receipt-picture-20261129/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path=directory+"auto.json"
	Session.index_path=directory+"session.json"
	Session.clear_selection()
	path=Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	seed_quest_save(path,RiverQuest.TOWN,34)
	await switch_to("qingshizhen",34)
	var fixture:=state.snapshot()
	var saved: Dictionary=fixture.quests[Q.NAME]
	saved.accepted_location=Q.data.quests[Q.NAME].accepted_location
	saved.done=["intro","help"]
	saved.active="confront"
	saved.line=Q.data.quests[Q.NAME].scenes.confront.transfer.line
	saved.location=Q.data.quests[Q.NAME].scenes.confront.location.duplicate(true)
	saved.reward_pending=true
	fixture.spirit_stones=5
	check(state.restore(fixture).is_empty(),"pending thanks fixture")
	map.mountain_side_controller.current_id=Q.NAME
	map.mountain_side_controller.present()
	await settle()
	check(map.reward_dialog.visible and map.reward_dialog.accept_button.get_node("AcceptCaption").text=="收下","thanks only accept action")
	check(map.reward_dialog.canvas.get_children().filter(func(child): return child is BaseButton and child.visible).size()==1,"no later action on thanks")
	check(not map.reward_dialog.close_button.visible and not map.reward_dialog.close_as_accept,"no alternate close action")
	map.reward_dialog.request_close()
	check(Q.story(state,Q.NAME).reward_pending and state.spirit_stones==5,"close cannot skip or claim thanks")
	await click(map.reward_dialog.accept_button)
	check(state.spirit_stones==11 and not Q.story(state,Q.NAME).reward_pending,"click accepts exactly six stones")
	check("confront" in Q.story(state,Q.NAME).transfers,"receipt transaction recorded")
	var coins:=state.spirit_stones
	check(isolated_command(Q.NAME,"accept").is_empty() and state.spirit_stones==coins,"repeat receipt cannot duplicate gift")
	finish_side(Q.NAME)
	await create_timer(0.6).timeout
	for sponsored: bool in [false,true]:
		var scene: Dictionary=Q.data.quests[Q.NAME].scenes.snacks
		var event:=Q.event(Q.NAME,"snacks",false,sponsored)
		var start:=int(event.illustration.start_line)
		check(start==(25 if sponsored else 16) and event.lines[start]=="（云舒拆开纸包，挑了一块完整的递过来。）" and event.line_speakers[start]=="base.map_player.chen_yu","branch picture tied to exact observed action")
		var snack:=state.snapshot()
		snack.map_location=scene.location.duplicate(true)
		var row:=Q.initial()
		row.accepted_location=Q.data.quests[Q.NAME].accepted_location
		row.active="snacks"
		row.location=scene.location.duplicate(true)
		row.done=["intro","help","confront"]
		row.transfers=["confront"]
		snack.spirit_stones=0 if sponsored else 1
		snack.quests[Q.NAME]=row
		check(state.restore(snack).is_empty(),"snack branch fixture")
		map.mountain_side_controller.current_id=Q.NAME
		map.mountain_side_controller.present()
		await create_timer(0.6).timeout
		check(not map.dialogue.picture.visible,"no picture at snack introduction")
		# The two branches diverge only after confirming payment.
		finish_side(Q.NAME,false)
		check(Q.story(state,Q.NAME).reward_pending,"sharing waits for payment")
		map._accept_reward()
		check(("snacks" in Q.story(state,Q.NAME).sponsored_transfers)==sponsored and state.spirit_stones==0,"expected payer")
		snack=state.snapshot()
		snack.quests[Q.NAME].line=start-1
		check(state.restore(snack).is_empty(),"line before sharing fixture")
		map.mountain_side_controller.present()
		check(not map.dialogue.picture.visible,"picture hidden before sharing")
		map._advance_dialogue()
		check(Q.story(state,Q.NAME).line==start and map.dialogue.picture.visible,"picture enters on sharing line")
		check(map.dialogue.picture.illustration.texture.resource_path.ends_with("map-event-z7-4.webp"),"correct snack image")
		check(MapLoadoutStore.save(state,path).is_empty(),"save at image reveal")
		await switch_to("qingshizhen",9)
		check(Q.story(state,Q.NAME).line==start and map.dialogue.picture.visible,"reload at sharing line keeps image")
		map._advance_dialogue()
		check(map.dialogue.picture.visible,"picture remains after sharing")
		var old_end:=21 if not sponsored else 30
		for i in range(start+1,old_end): map._advance_dialogue()
		check(Q.story(state,Q.NAME).line==old_end,"old closing line reached")
		check(not Q.completed(state,Q.NAME),"old final line now continues into closing dialogue")
		map._advance_dialogue()
		check(Q.story(state,Q.NAME).active=="snacks" and Q.current_event(state,Q.NAME).lines[Q.story(state,Q.NAME).line]=="你倒是会挑，确实好吃。","new closing begins after tasting")
		var balance:=state.spirit_stones
		finish_side(Q.NAME)
		check(Q.completed(state,Q.NAME) and not Q.xie_away(state),"last new line completes task and restores Xie")
		check(state.spirit_stones==balance and state.map_location.point_id.ends_with(".n09"),"closing adds no payment or automatic travel")
		await create_timer(0.6).timeout
	Meta.stop()
	map.deactivate_location()
	map.free()
	await settle()
	print("Xianming receipt/picture: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
