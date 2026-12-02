extends SceneTree

# Static rendering only: no pointer input, combat or player-save changes.
const OUT := "res://artifacts/encounter-information-20261130/"
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)

func prose_fits(label: Label) -> bool:
	if label.text.is_empty(): return true
	var paragraph := TextParagraph.new()
	paragraph.width = label.size.x
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(label.text,label.get_theme_font("font"),label.get_theme_font_size("font_size"))
	return paragraph.get_size().y+maxi(0,paragraph.get_line_count()-1)*label.get_theme_constant("line_spacing") <= label.size.y+1

func validate_information(dialog: MapEncounterDialog, context: String) -> void:
	var factor := dialog._frame_scale()
	var card := Rect2((Vector2(689,240)-dialog.FRAME.position)*factor,Vector2(660,202)*factor)
	var blocks: Array[Rect2] = [dialog.enemy_name.get_rect()]
	var tags := Rect2()
	for tag in dialog._tag_labels:
		if not tag.visible: continue
		tags = tag.get_rect() if tags.size == Vector2.ZERO else tags.merge(tag.get_rect())
	if tags.size != Vector2.ZERO: blocks.append(tags)
	if not dialog.enemy_description.text.is_empty(): blocks.append(dialog.enemy_description.get_rect())
	var gaps: Array[float] = []
	var last_y := card.position.y
	for block in blocks:
		check(card.grow(1).encloses(block),context+" block stays in information card")
		gaps.append(block.position.y-last_y)
		last_y = block.end.y
	gaps.append(card.end.y-last_y)
	check(gaps.min() >= 0 and gaps.max()-gaps.min() <= 2.0,context+" evenly spaced blocks")
	check(prose_fits(dialog.enemy_description),context+" complete prose")
	check(dialog.enemy_description.get_rect().end.y < dialog.loot_heading.position.y,context+" loot remains separate")
	for child in dialog.canvas.get_children():
		if child is Label:
			check(not child.visible or child.text != dialog.get_meta("location_prose"),context+" location sentence removed")
	if dialog.portrait.visible:
		check(absf(dialog.portrait.get_rect().get_center().y-card.get_center().y) <= 1,context+" portrait vertically centered")
		check(absf(dialog.portrait.size.x-132*1.05*factor) <= 0.51,context+" portrait grows five percent")
		check(dialog.portrait_frame.get_rect().get_center().distance_to(dialog.portrait.size*0.5) <= 1,context+" frame shares portrait center")
		check(is_equal_approx(dialog.portrait_frame.size.x/dialog.portrait.size.x,dialog.ENEMY_FRAMES.canvas_scale()),context+" frame shares portrait scale")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"registry loads")
	check(MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag")).error.is_empty(),"isolated item catalog loads")
	var dialog := MapEncounterDialog.new()
	root.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var count := 0
	var event_count := 0
	var enemies := {}
	var screenshots := {}
	for resolution in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await process_frame
		for path in DirAccess.get_files_at("res://data/map_events"):
			if not path.ends_with(".json"): continue
			var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/"+path))
			if event.get("type") != "encounter": continue
			if resolution.y == 1080: event_count += 1
			var ids: Array = event.get("enemy_sequence",[event.get("enemy_id","")])
			if event.get("pending_enemy",false): ids = [""]
			for enemy_id: String in ids:
				var enemy: PartyMemberState
				if not enemy_id.is_empty():
					enemy = PartyMemberState.new(registry.get_enemy(enemy_id),registry)
					enemy.equip_definition_loadout()
					enemies[enemy_id] = true
				dialog.set_meta("location_prose",event.description)
				dialog.present(event,enemy)
				for i in 3: await process_frame
				count += 1
				validate_information(dialog,path+"/"+enemy_id+"/%d"%resolution.y)
				var key := "pending" if enemy_id.is_empty() else enemy_id.get_slice(".",2)
				var screenshot := OUT+key+"-%d.png"%resolution.y
				if not screenshots.has(screenshot):
					screenshots[screenshot] = true
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(screenshot)
	dialog.queue_free()
	await process_frame
	var rest := MapRestDialog.new()
	root.add_child(rest)
	rest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rest_event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/diecuifeng_rest_n23.json"))
	for resolution in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		await process_frame
		rest.present(rest_event,true)
		for i in 3: await process_frame
		var texture: Texture2D = rest.rest_icon.texture.atlas
		check(texture.resource_path == "res://assets/tanchuang-huifu-diecuifeng-qingtancaoan-mid.webp","dedicated rest middle image")
		check(texture.get_image().has_mipmaps(),"middle image has mipmaps")
		check(rest.rest_icon.visible and rest.percentage.text == "30%" and rest.days.text == "1","rest artwork visible; recovery retained")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT+"qingtancaoan-%d.png"%resolution.y)
	rest.queue_free()
	for i in 4: await process_frame
	print("ENCOUNTER INFORMATION: %d events; %d enemies; %d layouts; %d checks; %d failures"%[event_count,enemies.size(),count,checks,failures])
	quit(0 if failures == 0 else 1)
