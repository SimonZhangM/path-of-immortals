extends "res://tests/world_map_discovery_tests.gd"
## Static layout and rendering only; no mouse or story progression.

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	output = "res://artifacts/small-interaction-20261124"
	DirAccess.make_dir_recursive_absolute(output)
	save_path = output+"/isolated.json"
	MapLoadoutStore.GameSaveSession.index_path = output+"/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	var map := await boot("qinglanzong","base.map.quyu.qinglanzong.point.n33")
	current_scene = map
	var document := preload("res://scripts/map/map_story_document.gd").new()
	map.add_child(document)
	document.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var peak := preload("res://scripts/map/map_location_view.gd").new()
	map.add_child(peak)
	peak.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var event: Dictionary = map.event_registry.events["base.map_event.qinglanzong.yunlanfeng_view"]
	peak.present(event)
	var pages: Dictionary = QinglanDepartureQuest.data.scenes.letters.documents
	for resolution in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await settle()
		peak._show_detail(event.presentation.markers[0])
		await settle()
		check(peak.detail_panel.get_theme_stylebox("panel").texture.resource_path=="res://assets/UI-jiaohu-size-small.webp","peak retains small artwork")
		await screenshot("peak-%d"%resolution.x)
		peak.hide()
		document.present(pages["8"])
		await settle()
		var panel = document.panel
		var factor: float = resolution.x/2560.0
		check(panel.get_theme_stylebox("panel").texture.resource_path=="res://assets/UI-jiaohu-size-small.webp","ending uses small artwork")
		check(panel.size.is_equal_approx(Vector2(742,539)*factor),"original aspect and peak scale")
		check(panel.get_global_rect().get_center().distance_to(Vector2(resolution)/2)<1.5,"panel centered")
		check(document.action.text=="结束" and document.action.get_theme_stylebox("normal").texture.resource_path=="res://assets/UI-start-button1.webp","ending caption and seven-peak button")
		var title_size: int = document.title.get_theme_font_size("font_size")
		var ink: Vector2 = panel.ink_bounds(document.title.text,title_size)
		check(absf(document.title.position.y+(ink.x+ink.y)/2-128*factor)<1,"title ink centered between header edges")
		var gap: float = document.title.position.y+ink.x-77*factor
		var body_ink: Vector2 = panel.ink_bounds(document.body.text,document.body.get_theme_font_size("font_size"))
		check(absf(document.body.position.y+body_ink.x-179*factor-gap)<1,"body top shares title spacing")
		check(absf(document.body.position.x-70*factor-gap)<1,"body side shares title spacing")
		check(document.body.get_minimum_size().y<=document.body.size.y+1,"ending body fits")
		check(document.body.position.y+document.body.size.y<=document.action.position.y,"body avoids button %s: %s/%s"%[resolution,document.body.get_rect(),document.action.get_rect()])
		await screenshot("ending-%d"%resolution.x)
		for page in ["2","4"]:
			document.present(pages[page])
			await settle()
			check(document.body is RichTextLabel and document.panel.get_theme_stylebox("panel").texture.resource_path=="res://assets/UI-tanchuang-letter-bg.webp","letter uses parchment artwork")
			var letter_title_font := document.title.get_theme_font("font") as FontVariation
			check(letter_title_font!=null and letter_title_font.base_font is SystemFont and "KaiTi" in letter_title_font.base_font.font_names and is_equal_approx(letter_title_font.variation_embolden,0.7),"letter title uses explicitly emboldened KaiTi")
			check(document.body.get_theme_font("normal_font").resource_path.ends_with("HarmonyOS_Sans_SC_Regular.ttf"),"letter body uses Huawei font")
			check(document.action.size.is_equal_approx(preload("res://scripts/map/map_task_choice_style.gd").DEFAULT_SIZE*0.8),"letter button reduced to exactly 80 percent")
			check(document.body.get_content_height()<=document.body.size.y,"entire letter fits text area")
			check(is_equal_approx(document.panel.size.x/document.panel.size.y,1323.0/1189.0),"letter artwork keeps source aspect")
			await screenshot("letter-%s-%d"%[page,resolution.x])
		document.hide()
		peak.show()
	print("SMALL INTERACTION: %d checks; %d failures"%[checks,failures])
	map.queue_free()
	await settle()
	quit(1 if failures else 0)

func screenshot(label: String) -> void:
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output+"/"+label+".png")==OK,"render "+label)
