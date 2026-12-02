extends SceneTree

const OUT := "res://artifacts/gathering-common-20261129/"
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func fits(label: Label) -> bool:
	var paragraph := TextParagraph.new()
	paragraph.width = label.size.x
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(label.text,label.get_theme_font("font"),label.get_theme_font_size("font_size"))
	return paragraph.get_size().y+maxi(0,paragraph.get_line_count()-1)*label.get_theme_constant("line_spacing")<=label.size.y+1

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name+".png")

func run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"registry")
	var made := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(made.error.is_empty(),"isolated model")
	var model: MapLoadoutState = made.state
	var baseline := model.snapshot()
	var count := 0
	var herb := MapGatheringDialog.new()
	var mining := MapGatheringDialog.new("res://data/ui/mining_options.json")
	for dialog in [herb,mining]:
		root.add_child(dialog)
		dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for resolution in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await process_frame
		for path in DirAccess.get_files_at("res://data/map_events"):
			if not path.ends_with(".json"): continue
			var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/"+path))
			if event.get("type") != "gathering": continue
			var record := MapGatheringRewards.record_for(model.records,event.item_id)
			var dialog := mining if MapGatheringOptions.path_for_record(record).contains("mining") else herb
			herb.hide()
			mining.hide()
			dialog.bind_herb(record,model,event.get("presentation",{}),event.id)
			dialog.present(event.title)
			for i in 3: await process_frame
			count += 1
			check(dialog.options.background.contains("tanchuang-tongyong-"),path+" template")
			check(dialog.location_frame.get_meta("source_rect")==dialog.FRAME and dialog.location_frame.z_index>dialog.location_illustration.z_index,path+" inner frame")
			check(fits(dialog.location_description),path+" location text fits")
			check(dialog.heading.get_theme_font("font").get_string_size(dialog.heading.text,HORIZONTAL_ALIGNMENT_LEFT,-1,dialog.heading.get_theme_font_size("font_size")).x<=dialog.heading.size.x,path+" title fits")
			check(dialog.location_description.get_rect().position.x>dialog.heading.get_rect().end.x and dialog.location_description.get_rect().end.x<dialog.later_button.position.x,path+" header separation")
			for index in 3:
				dialog.select_method(index)
				await process_frame
				check(fits(dialog.method_note),path+" method note fits")
				for label in dialog.value_labels:
					check(label.get_content_height()<=label.size.y+1,path+" forecast fits")
				if path in ["qingheyuan_gathering_n17.json","xiyuanyaopo_mining_n10.json"] and index==2:
					await shot(path.trim_suffix(".json")+"-%d"%resolution.y)
			if event.presentation.get("illustration","").is_empty() and dialog._location.get("illustration","").is_empty():
				check(not dialog.location_illustration.visible and dialog.location_frame.visible,"empty art keeps inner frame")
	herb.queue_free()
	mining.queue_free()
	for i in 3: await process_frame
	check(model.snapshot()==baseline,"static preview preserves gameplay state")
	print("GATHERING COMMON: %d layouts, %d checks, %d failures"%[count,checks,failures])
	quit(1 if failures else 0)

