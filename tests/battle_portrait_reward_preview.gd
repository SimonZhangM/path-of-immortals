extends SceneTree

const PLAYER_FRAMES = preload("res://scripts/presentation/player_portrait_frames.gd")
const ENEMY_FRAMES = preload("res://scripts/presentation/enemy_portrait_frames.gd")
var checks := 0
var failures := 0
var portraits_only := "--portraits-only" in OS.get_cmdline_user_args()

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
func settle() -> void:
	for i in 6: await process_frame

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	var scene: Node = load("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.use_saved_loadout = true
	game.loadout_save_path = ""
	game.enemy_id = "base.enemy.huiji_shanlang"
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	await settle()
	check(game.startup_error.is_empty(), "actual battle startup: " + game.startup_error)
	if not game.startup_error.is_empty(): quit(1); return
	var ui = scene.get_node("MainUI")
	var player: PartyMemberCard = ui.ally_panel.cards[0]
	var enemy: PartyMemberCard = ui.enemy_panel.cards[0]
	var rewards = ui.victory_rewards
	var story := MapRewardDialog.new()
	story.use_small_reward_art(MapExitDialog.DESIGN_SIZE.y)
	ui.add_child(story)
	story.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var categories: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json")).categories
	var records: Array[Dictionary] = []
	for raw: Dictionary in game._durable_loadout.records.values():
		if raw.name == "山狼利爪":
			var copy := raw.duplicate(true)
			copy.quantity = 1
			records.append(copy)
	if not portraits_only:
		check(records.size() == 1, "wolf claw reward fixture from actual catalog")
		check(GameAudio.STREAMS.magic.resource_path == "res://assets/sfx-magic.ogg" and GameAudio.STREAMS.magic.get_length() > 0, "replacement magic Ogg decodes at current path")
	for dimensions in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = dimensions
		story._layout()
		await settle()
		var display_scale := player.portrait.get_global_transform().get_scale().x
		var enemy_visible_diameter: float = PartyMemberCard.ENEMY_PORTRAIT_CANVAS_SIZE * display_scale * 2.0 * ENEMY_FRAMES.geometry.portrait_radius / ENEMY_FRAMES.geometry.portrait_canvas_size
		for rank in ["mortal","qi_refining","foundation","golden_core","nascent_soul","spirit_transformation"]:
			game.party[0].set_cultivation_rank("base.cultivation." + rank)
			player.refresh(game.party[0])
			await settle()
			var player_rect := player.portrait.get_global_rect()
			check(is_equal_approx(player_rect.size.x,enemy_visible_diameter*1.1),rank+" portrait circle enlarged ten percent")
			var base_scale: float = enemy_visible_diameter / PLAYER_FRAMES.PORTRAIT_SOURCE_SIZE
			var original_center := player._portrait_slot.get_global_transform() * (player._portrait_slot.size * 0.5 + Vector2(0,player.portrait_vertical_offset))
			var old_bottom: float = original_center.y + (PLAYER_FRAMES.SOURCE_SIZE.y-PLAYER_FRAMES.SOURCE_CENTER.y)*base_scale
			check(is_equal_approx(player.portrait_frame.get_global_rect().end.y,old_bottom),rank+" original frame bottom stays fixed")
			check(is_equal_approx(player_rect.get_center().x,player._portrait_slot.get_global_rect().get_center().x),rank+" horizontal center retained")
			check(is_equal_approx(player.nameplate.get_global_rect().get_center().y,enemy.nameplate.get_global_rect().get_center().y),rank+" nameplates aligned")
			check(player.name_label.text == game.party[0].definition.name,rank+" name without realm suffix")
			var source_scale: float = player.portrait.size.x / PLAYER_FRAMES.PORTRAIT_SOURCE_SIZE
			check(player.portrait_frame.size.is_equal_approx(PLAYER_FRAMES.SOURCE_SIZE*source_scale),rank+" frame scales with portrait")
			check((player.portrait_frame.position+PLAYER_FRAMES.SOURCE_CENTER*source_scale).is_equal_approx(player.portrait.get_rect().get_center()),rank+" frame circle centered")
			var player_bounds := player.portrait_alignment_rect()
			var enemy_bounds := enemy.visible_frame_rect()
			check(is_equal_approx(player_bounds.position.y,enemy_bounds.position.y) and is_equal_approx(player_bounds.end.y,enemy_bounds.end.y),rank+" enemy frame visible endpoints aligned")
			if rank=="golden_core" and DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://artifacts/battle-portraits-enlarged-golden-%d.png" % dimensions.x)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://artifacts/battle-portraits-aligned-%d.png" % dimensions.x)
		if portraits_only: continue
		for count in [0,1,2,5]:
			var batch: Array[Dictionary] = []
			for i in count: batch.append(records[0].duplicate(true))
			rewards.present_loot(batch,categories)
			await settle()
			check(rewards.backing.texture.atlas.resource_path == story.backing.texture.atlas.resource_path,"same story reward skin")
			check(rewards.backing.get_global_rect().is_equal_approx(story.backing.get_global_rect()),"same story reward height and center")
			check(rewards.heading.position.is_equal_approx(story.heading.position),"same heading position")
			check(rewards.accept_button.get_node("AcceptCaption").text == "离开" and rewards.review_button != null,"battle actions retained")
			check(rewards.grid.get_child_count() == count and rewards.empty_label.visible == (count==0),"empty and multiple loot layouts")
			check(rewards.scroll.get_rect().end.y < rewards.accept_button.position.y,"loot viewport above actions")
			if count == 1:
				var item = rewards.grid.get_child(0)
				check(is_equal_approx(item.size.x,152),"single card matches warm jade size")
				check(rewards.scroll.get_global_rect().encloses(item.get_global_rect()),"single card fits without clipping")
				check(item.quantity_label.get_global_rect().end.y < rewards.scroll.get_global_rect().end.y,"quantity badge fully visible")
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://artifacts/battle-reward-small-%d-%d.png" % [dimensions.x,count])
			rewards.hide()
	story.queue_free()
	scene.queue_free()
	await settle()
	print("Battle portrait/reward preview: %d checks, %d failures. No mouse, simulation or durable save." % [checks,failures])
	quit(1 if failures else 0)
