extends SceneTree

var checks := 0
var failures := 0
var retreats := 0
const OUT := "res://artifacts/encounter-common-20261129/"

func _initialize() -> void: run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)

func prose_fits(label: Label) -> bool:
	var paragraph := TextParagraph.new()
	paragraph.width = label.size.x
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(label.text,label.get_theme_font("font"),label.get_theme_font_size("font_size"))
	return paragraph.get_size().y + maxi(0,paragraph.get_line_count()-1)*label.get_theme_constant("line_spacing") <= label.size.y+1

func click_at(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	root.push_input(motion,true)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame

func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"registry")
	check(MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag")).error.is_empty(),"isolated state")
	var dialog := MapEncounterDialog.new()
	root.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.retreat_requested.connect(func(): retreats += 1)
	var paths := DirAccess.get_files_at("res://data/map_events")
	var count := 0
	for resolution in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await process_frame
		for path in paths:
			if not path.ends_with(".json"): continue
			var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/"+path))
			if event.get("type") != "encounter": continue
			var enemy: PartyMemberState
			if not event.get("pending_enemy",false):
				var enemy_id: String = event.get("enemy_id","")
				if enemy_id.is_empty(): enemy_id = event.get("enemy_sequence",[])[0]
				enemy = PartyMemberState.new(registry.get_enemy(enemy_id),registry)
				enemy.equip_definition_loadout()
			dialog.present(event,enemy)
			for i in 3: await process_frame
			count += 1
			check(dialog.backing.texture.atlas.resource_path.ends_with("tanchuang-tongyong-zaoyuzhan.webp"),path+" common background")
			check(dialog.location_frame.get_rect().is_equal_approx(dialog.backing.get_rect()),path+" frame alignment")
			check(dialog.location_frame.z_index > dialog.location_illustration.z_index,path+" frame overlay")
			check(prose_fits(dialog.enemy_description),path+" enemy prose fits")
			check(dialog.enemy_description.get_rect().end.y < dialog.loot_heading.position.y,path+" loot separation")
			for label in dialog.loot_names:
				check(label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x <= label.size.x,path+" loot name fits")
			if path in ["qingshihewan_encounter_n12.json","wumingjiuci_encounter_n28.json","diecuifeng_encounter_n02.json","qinglanshandao_encounter_n04.json","wumingjiuci_encounter_n30.json"]:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(OUT+path.trim_suffix(".json")+"-%d.png"%resolution.y)
		# Only the newly added upper leave affordance receives virtual mouse input.
		await click_at(dialog.later_button.get_global_rect().get_center())
		check(retreats == (1 if resolution.y == 1080 else 2),"upper leave signal")
		dialog.set_busy(true)
		await click_at(dialog.later_button.get_global_rect().get_center())
		check(retreats == (1 if resolution.y == 1080 else 2),"busy leave blocked")
		dialog.set_busy(false)
	dialog.queue_free()
	for i in 4: await process_frame
	print("ENCOUNTER COMMON: %d layouts; %d checks; %d failures"%[count,checks,failures])
	quit(0 if failures == 0 else 1)
