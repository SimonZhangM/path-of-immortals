extends SceneTree

var clicks := 0
var checks := 0

func _initialize() -> void: run.call_deferred()
func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		push_error(message)
		quit(1)
func settle() -> void:
	for i in 4: await process_frame
func pointer(point: Vector2, down: bool) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)
func click(button: BaseButton) -> void:
	var center := button.get_global_rect().get_center()
	pointer(center,true)
	pointer(center,false)
	await settle()

func run() -> void:
	create_timer(25).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(2560,1440)
	var audio := root.get_node("UiButtonAudio")
	audio.click_played.connect(func(): clicks += 1)
	check(audio.player.stream.resource_path == "res://assets/click.ogg" and not audio.player.stream.loop, "global click uses non-looping user asset")
	check(audio.player.stream.get_length() > 0, "click asset decodes")
	if DisplayServer.get_name() == "headless":
		# Only the changed audio hookup needs native button input checks.
		var host := Control.new()
		host.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(host)
		host.size = Vector2(600,600)
		for button: BaseButton in [Button.new(),TextureButton.new(),CheckBox.new(),BattleActionButton.new()]:
			button.position = Vector2(60,60)
			button.custom_minimum_size = Vector2(200,80)
			button.size = Vector2(200,80)
			host.add_child(button)
			await settle()
			var before := clicks
			await click(button)
			check(clicks == before+1, "each button subtype plays exactly once")
			button.disabled = true
			await click(button)
			check(clicks == before+1, "disabled button is silent")
			button.disabled = false
			pointer(button.get_global_rect().get_center(),true)
			pointer(Vector2(500,500),false)
			await settle()
			check(clicks == before+1, "cancelled pointer press is silent")
			button.queue_free()
			await settle()
		var closing := Button.new()
		closing.position = Vector2(60,60)
		closing.size = Vector2(200,80)
		closing.pressed.connect(func(): closing.disabled = true)
		host.add_child(closing)
		paused = true
		var before := clicks
		await click(closing)
		check(clicks == before+1, "self-disabling action still sounds while gameplay is paused")
		paused = false
		closing.disabled = false
		host.remove_child(closing)
		host.add_child(closing)
		await click(closing)
		check(clicks == before+2, "reentering tree does not double connect")
		host.queue_free()
		await settle()
	var scene = load("res://scenes/maps/gathering_preview.tscn").instantiate()
	root.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await settle()
	var dialog: MapGatheringDialog = scene.dialog
	for item_id: String in dialog.options.locations:
		var location: Dictionary = dialog.options.locations[item_id]
		dialog.bind_herb(scene.model.records[item_id],scene.model)
		dialog.present(location.title)
		await settle()
		check(dialog.location_description.text == location.description and dialog.method_note.text.is_empty(), "location description matches; no stale note before choice")
		if location.has("illustration"):
			check(dialog.location_illustration.visible and dialog.location_frame.visible and dialog.location_illustration.texture.resource_path == location.illustration, "matching herb illustration")
		else:
			check(not dialog.location_illustration.visible and dialog.location_frame.visible and dialog.location_illustration.texture == null, "unreleased herb has no stale scene image")
		check(dialog.location_description.get_global_rect().position.x > dialog.heading.get_global_rect().end.x, "description is to right of title")
		var factor := dialog._frame_scale()
		var divider_y := dialog.canvas.global_position.y+(184-dialog.FRAME.position.y)*factor
		check(dialog.location_description.get_global_rect().end.y < divider_y, "wrapped description stays above divider")
		check(dialog.location_description.get_global_rect().end.x < dialog.later_button.get_global_rect().position.x, "description avoids later button")
		for index in 3:
			dialog.select_method(index)
			await settle()
			check(dialog.method_note.text == location.notes[dialog.options.methods[index].id], "note follows selected method")
			check(not dialog._geometry.any(func(control): return control is RichTextLabel and control.get_parsed_text().begins_with("预计合计")), "total summary removed")
			check(dialog.method_note.get_global_rect().end.y < dialog.canvas.global_position.y+(484-32)*factor, "note stays inside forecast frame")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://artifacts/gathering-copy-%s.png" % item_id.get_slice(".",2))
	if DisplayServer.get_name() == "headless":
		dialog.present("潮湿溪石")
		await settle()
		var before := clicks
		await click(dialog.method_cards[0])
		check(clicks == before+1 and dialog.selected_index == 0, "real gathering choice sounds once")
		await click(dialog.action_buttons[0])
		check(clicks == before+2 and scene.result_dialog.visible, "gather button sounds once on opening reward dialog")
		await click(scene.result_dialog.accept_button)
		check(clicks == before+3, "reward accept sounds once")
		dialog.present("潮湿溪石")
		await settle()
		await click(dialog.later_button)
		check(clicks == before+4 and not dialog.visible, "later button sounds once and closes")
	if DisplayServer.get_name() == "headless":
		await check_locations(scene)
	scene.queue_free()
	await settle()
	audio.player.stop()
	print("GATHERING COPY / GLOBAL CLICK: ",checks," checks passed; no player save used")
	quit()

func check_locations(scene: Control) -> void:
	var maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/session_maps.json"))
	var ore := MapGatheringDialog.new("res://data/ui/mining_options.json")
	scene.add_child(ore)
	ore.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var events := []
	for id: String in maps.scenes:
		var path := "res://data/maps/%s.json" % id.get_slice(".",3)
		var region: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for file: String in region.get("event_files", []):
			var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
			if event.get("type") == "gathering": events.append(event)
	check(not events.is_empty(), "registered gathering points found")
	for dimensions in [Vector2i(1920,1080), Vector2i(3840,2160)]:
		root.size = dimensions
		await settle()
		for event: Dictionary in events:
			var record := MapGatheringRewards.record_for(scene.model.records, event.item_id)
			var dialog: MapGatheringDialog = ore if record.get("category") == "mineral" else scene.dialog
			dialog.bind_herb(record,scene.model,event.presentation,event.id)
			dialog.present(event.title)
			var label := dialog.location_description
			var factor := dialog._frame_scale()
			check(event.title.length()==4 and dialog.heading.get_theme_font_size("font_size")==roundi(44*factor), event.id+" four-character title at design size")
			check(label.get_theme_font_size("font_size")==roundi(23*factor) and not label.text.is_empty() and label.get_line_count()<=label.get_visible_line_count(), event.id+" full description without shrinking")
			check(dialog.heading.get_rect().end.x<label.position.x and label.get_rect().end.x<dialog.later_button.position.x, event.id+" clear text gaps")
			check(dialog.method_note.text.is_empty(),event.id+" no stale selection")
			for index in 3:
				dialog.select_method(index)
				var note := dialog.method_note
				check(not note.text.is_empty() and note.get_line_count()<=note.get_visible_line_count(), event.id+" complete selected method note")
				check(note.get_rect().end.y < (dialog.FORECAST_FRAME.end.y-dialog.FRAME.position.y)*factor, event.id+" note within frame")
			dialog.hide()
