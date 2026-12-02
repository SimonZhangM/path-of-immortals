extends SceneTree

const OUTPUT := "res://artifacts/battle-frame-fixed-baseline-20261129"
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func settle() -> void:
	for i in 8: await process_frame

func positions(card: PartyMemberCard, artwork := false) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for control: Control in [card.nameplate, card.resources, card.defense_resources, card.stat_bars.hp, card.stat_bars.stamina, card.stat_bars.spirit]:
		result.append(control.get_global_rect())
	if artwork:
		result.append(card.portrait.get_global_rect())
		result.append(card.portrait_frame.get_global_rect())
	return result

func same(before: Array[Rect2], after: Array[Rect2], message: String) -> void:
	for i in before.size(): check(before[i].is_equal_approx(after[i]), message + " element " + str(i))

func aligned(player: PartyMemberCard, enemy: PartyMemberCard) -> void:
	var a := player.portrait_alignment_rect()
	var b := enemy.visible_frame_rect()
	check(absf(a.position.y-b.position.y)<0.1, "visible frame tops align")
	check(absf(a.end.y-b.end.y)<0.1, "visible frame bottoms align")
	check(is_equal_approx(enemy.portrait.scale.x,enemy.portrait.scale.y), "uniform enemy scaling")
	check(enemy.portrait_frame.get_global_rect().get_center().is_equal_approx(enemy.portrait.get_global_rect().get_center()), "portrait and frame share center")

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	for enemy_id: String in ["qingling_yanzhi", "yanfu_duzhu"]:
		var scene = load("res://scenes/main/main.tscn").instantiate()
		var game: GameManager = scene.get_node("GameManager")
		game.use_saved_loadout = true
		game.loadout_save_path = ""
		game.enemy_id = "base.enemy."+enemy_id
		scene.process_mode = Node.PROCESS_MODE_DISABLED
		var ui = scene.get_node("MainUI")
		ui.defer_battle_music = true
		root.add_child(scene)
		check(game.startup_error.is_empty(), "battle startup")
		if not game.startup_error.is_empty(): quit(1); return
		for resolution: Vector2i in [Vector2i(1920,1080), Vector2i(2560,1440)]:
			root.size = resolution
			game.restart()
			await settle()
			var player: PartyMemberCard = ui.ally_panel.cards[0]
			var enemy: PartyMemberCard = ui.enemy_panel.cards[0]
			var mortal_layout: Array[Rect2] = []
			for rank: String in ["mortal", "qi_refining", "spirit_transformation"]:
				game.party[0].set_cultivation_rank("base.cultivation."+rank)
				player.refresh(game.party[0])
				await settle()
				aligned(player,enemy)
				if rank == "mortal":
					mortal_layout = positions(enemy,true)
				else:
					same(mortal_layout,positions(enemy,true),"realm decorations never change enemy geometry")
				for card: PartyMemberCard in [player,enemy]:
					check(card.resources.position.is_equal_approx(Vector2(8,61)),"status rows use latest cumulative offset")
					check(is_equal_approx(card.defense_resources.position.x,8),"defense rows share horizontal offset")
				# Recreate the old artwork transform, then prove the fitting does not
				# affect either nameplate or any resource container/bar.
				enemy.portrait.scale = Vector2.ONE
				enemy.portrait.position = Vector2(-18,-18+enemy.portrait_vertical_offset)
				var player_before := positions(player,true)
				var enemy_before := positions(enemy)
				var center_x := enemy.portrait.get_global_rect().get_center().x
				ui._align_portrait_frames()
				same(player_before,positions(player,true),"player unchanged")
				same(enemy_before,positions(enemy),"enemy status and name unchanged")
				check(is_equal_approx(center_x,enemy.portrait.get_global_rect().get_center().x),"enemy horizontal center fixed")
				aligned(player,enemy)
				var fitted := positions(enemy,true)
				for i in 5: ui._align_portrait_frames()
				same(fitted,positions(enemy,true),"no accumulated drift")
				game.start_battle()
				ui._refresh()
				await settle()
				same(fitted,positions(enemy,true),"battle layout stable")
				ui._set_replay(true)
				await settle()
				same(fitted,positions(enemy,true),"replay layout stable")
				if DisplayServer.get_name() != "headless" and enemy_id == "qingling_yanzhi" and rank != "qi_refining":
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(OUTPUT+"/%s-%d.png"%[rank,resolution.x])
				ui._set_replay(false)
				await settle()
				same(fitted,positions(enemy,true),"leaving replay stable")
				print(enemy_id," ",rank," ",resolution," frame bounds: ",player.visible_frame_rect()," / ",enemy.visible_frame_rect())
		scene.queue_free()
		await settle()
	print("BATTLE FRAME ALIGNMENT: ",checks," checks; ",failures," failures")
	quit(1 if failures else 0)
