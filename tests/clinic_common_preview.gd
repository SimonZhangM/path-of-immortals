extends SceneTree

const OUT := "res://artifacts/gathering-common-20261129/"
var failures := 0
var checks := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"registry")
	var made := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(made.error.is_empty(),"isolated state")
	var state: MapLoadoutState = made.state
	state.spirit_stones = 50
	var status := MapPlayerStatus.new()
	status.maxima = {"hp":100.0,"stamina":100.0,"spirit":100.0}
	status.resources = {"hp":35.0,"stamina":70.0,"spirit":70.0}
	var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_clinic.json"))
	var events := MapEventRegistry.new()
	check(events.configure([event],[event.point_id]).is_empty(),"actual clinic event validation")
	var library := NpcDialogueLibrary.new()
	check(library.load_file(event.dialogue).is_empty(),"clinic dialogue")
	check(DialogueJournal.visit(state.narrative,library,WorldCalendar.current_day(state.calendar)).is_empty(),"welcome fixture")
	var baseline := state.snapshot()
	var dialog := MapClinicDialog.new()
	root.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for resolution in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await process_frame
		dialog.present(event,state,status)
		for mode in ["conversation","treatment"]:
			dialog.set_mode(mode)
			dialog.playback.finish_reveal()
			for i in 4: await process_frame
			check(dialog.inner_frame.visible and dialog.inner_frame.z_index>dialog.illustration.z_index,"frame above illustration")
			check(dialog.inner_frame.get_rect().is_equal_approx(dialog.backing.get_rect()),"frame center and dimensions")
			check(not is_instance_valid(dialog.picture_frame),"old illustration frame absent")
			check(dialog.illustration.size.is_equal_approx(Vector2(747 * dialog.illustration.texture.get_size().aspect(),747)),"enlarged art")
			check(dialog.backing.texture.atlas.resource_path==(event.presentation.treatment_background if mode=="treatment" else event.presentation.background),"matching background")
			check(dialog.description_label.get_rect().end.y<dialog.conversation_tab.position.y,"description clears tabs")
			if mode=="treatment":
				check(dialog.treatment_content.fee_label.text=="5","fee layout reads unchanged rule")
				check(dialog.treatment_content.gain_label.text=="+65","recovery preview")
			else:
				check(dialog.dialogue_rows.get_child_count()>0,"actual dialogue shown")
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUT+"clinic-"+mode+"-%d.png"%resolution.y)
	check(state.snapshot()==baseline and status.resources.hp==35.0,"visual review does not treat or mutate state")
	dialog.queue_free()
	for i in 4: await process_frame
	print("CLINIC COMMON: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
