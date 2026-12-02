extends "res://tests/save_actions_tests.gd"
## Static presentation verification only: no input, rewards, or live save writes.

func finish_picture_fades(picture: MapEventPicture) -> void:
	for tween: Tween in [picture._group_tween, picture._image_tween]:
		if tween != null and tween.is_valid():
			tween.pause()
			tween.custom_step(2.0)

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	directory = "res://artifacts/player-backgrounds-20261202/"
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory + "auto.json"
	Session.index_path = directory + "session.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	map.defer_location_save = true
	map.defer_optional_views = true
	root.add_child(map)
	current_scene = map
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(),"isolated actual map starts")
	map.set_character_open(true)
	var page: Control = map.character_screen
	for resolution: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		for gender: String in ["female","male",""]:
			if gender.is_empty(): map.loadout.narrative.identity.erase("gender")
			else: map.loadout.narrative.identity.gender = gender
			map.player_status.apply_identity(map.loadout.narrative)
			for stage: String in ["fanren","lianqi"]:
				map.player_status.cultivation_rank_id = "base.cultivation.mortal" if stage == "fanren" else "base.cultivation.qi_refining"
				map.player_status.rank_name = "凡人" if stage == "fanren" else "炼气·一层"
				map.player_status.growth = CultivationGrowth.initial(0 if stage == "fanren" else 1)
				var before: Dictionary = map.loadout.snapshot()
				map.player_status.changed.emit()
				await settle()
				var selected := "female" if gender == "female" else "male"
				var expected := "res://assets/ui-mianban-character-%s1-%s.webp" % [selected,stage]
				check(page.background_art.texture.resource_path == expected,"gender/rank selection: "+gender+" "+stage)
				check(page.background_art.texture.get_image().has_mipmaps(),"panel art uses mipmaps")
				check(page.background_art.size.x >= page.size.x and page.background_art.size.y >= page.size.y,"panel artwork covers viewport")
				check(map.loadout.snapshot() == before,"panel presentation preserves saved state")
				if not gender.is_empty() and DisplayServer.get_name() != "headless":
					await capture("%s-%s-%d" % [gender,stage,resolution.x])
			map.player_status.cultivation_rank_id = "base.cultivation.foundation_establishment"
			map.player_status.changed.emit()
			check(page.background_art.texture.resource_path.ends_with("%s1-lianqi.webp" % ("female" if gender == "female" else "male")),"higher rank retains matching gender fallback")
	map.set_character_open(false)
	# Exercise the actual display method without starting or settling a breakthrough.
	var screen = load("res://scripts/map/map_breakthrough_screen.gd").new()
	root.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.loadout = map.loadout
	screen.show()
	for resolution: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		for gender: String in ["female","male",""]:
			if gender.is_empty(): map.loadout.narrative.identity.erase("gender")
			else: map.loadout.narrative.identity.gender = gender
			var before: Dictionary = map.loadout.snapshot()
			screen.show_completion_illustration()
			await settle()
			var picture: MapEventPicture = screen.completion_illustration
			finish_picture_fades(picture)
			var expected := "res://assets/ui-mianban-character-%s1-fanren-tupo.webp" % ("female" if gender == "female" else "male")
			check(picture.illustration.texture.resource_path == expected,"first breakthrough selects current character gender")
			check(picture.illustration.texture.get_image().has_mipmaps(),"breakthrough art uses mipmaps")
			check(is_equal_approx(picture.fade_in_seconds,1.0) and is_equal_approx(picture.fade_out_seconds,1.0),"existing illustration fades retained")
			check(picture.get_global_rect().is_equal_approx(Rect2(Vector2.ZERO,Vector2(resolution))),"breakthrough illustration fills viewport")
			check(map.loadout.snapshot() == before,"illustration cannot settle or change saved progress")
			if not gender.is_empty() and DisplayServer.get_name() != "headless":
				await capture("%s-tupo-%d" % [gender,resolution.x])
	screen.queue_free()
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("PLAYER BACKGROUND ART: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
