extends SceneTree

const Special = preload("res://scripts/presentation/battle_special_status_view.gd")
const OUTPUT := "res://artifacts/status-frame-design/polarity"

func _initialize() -> void:
	run.call_deferred()

func settle() -> void:
	for i in 8: await process_frame

func run() -> void:
	create_timer(35).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.get_node("GameSettings").apply_values({"background_pause": false})
	var scene = load("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.use_saved_loadout = false
	game.loadout_save_path = ""
	game.enemy_id = "base.enemy.shilianmukui"
	game.battle_seed_override = BattleSimulation.DEFAULT_RANDOM_SEED
	root.add_child(scene)
	game.set_process(false)
	await settle()
	assert(game.startup_error.is_empty())
	var ui = scene.get_node("MainUI")
	var ally: BattleStatusIcons = ui.ally_panel.status_icons
	var enemy: BattleStatusIcons = ui.enemy_panel.status_icons
	var definitions := ItemTooltip.status_keyword_definitions()
	definitions.append_array(Special.definitions().values())
	for grid: BattleStatusIcons in [ally, enemy]:
		assert(grid.slots.size() == definitions.size())
		for entry: Dictionary in definitions:
			var slot: Control = grid.slots[entry.name]
			var frame: ColorRect = slot.get_node("Frame")
			var palette: Dictionary = entry.frame
			assert(BattleStatusIcons.GLOW_SHAPES.has(palette.shape))
			assert(palette.base.is_valid_html_color() and palette.glow.is_valid_html_color())
			assert(frame.material.get_shader_parameter("base_color") == Color(palette.base))
			assert(frame.material.get_shader_parameter("glow_color") == Color(palette.glow))
			var rim := BattleStatusIcons.BUFF_RIM if entry.kind == "buff" else BattleStatusIcons.DEBUFF_RIM
			assert(frame.material.get_shader_parameter("rim_color") == rim)
			assert(frame.material.get_shader_parameter("glow_shape") == BattleStatusIcons.GLOW_SHAPES.find(palette.shape))
			assert(frame.get_index() < slot.get_node("Icon").get_index())
			assert(frame.mouse_filter == Control.MOUSE_FILTER_IGNORE)

	# The left grid exercises dense layouts; the right grid shows only active states.
	ally.show_all_for_testing = true
	var target: PartyMemberState = game.enemies[0]
	target.definition = target.definition.duplicate(true)
	target.definition.status_capacity = 40
	game.simulation.t01.apply_status(game.party[0], "灼烧", 6, target, 0)
	game.simulation.t01.apply_status(target, "生机", 6, target, 0)
	game.simulation.t01.apply_status(target, "灼烧", 12, game.party[0], 0)
	game.simulation.t01.paralyze(target, 0)
	ally.refresh(game.party[0])
	enemy.refresh(target)
	await settle()
	assert(BattleStatusIcons.BUFF_RIM != BattleStatusIcons.DEBUFF_RIM)
	assert(ally.counts["灼烧"].text == "6" and enemy.counts["生机"].text == "6")
	assert(enemy.counts["灼烧"].text == "12")
	var single: Panel = enemy.slots["生机"].badge_backing
	var double_digit: Panel = enemy.slots["灼烧"].badge_backing
	assert(single.is_visible_in_tree() and double_digit.is_visible_in_tree())
	assert(single.size.x < double_digit.size.x and single.size.y == double_digit.size.y)
	assert(single.get_rect().end == double_digit.get_rect().end)
	assert(enemy.slots["麻痹"].visible and not enemy.counts["麻痹"].visible)
	assert(not enemy.slots["麻痹"].badge_backing.visible)
	assert(not enemy.slots["定身"].visible)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	for resolution: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = resolution
		await settle()
		for slot: Control in ally.get_children():
			assert(slot.is_visible_in_tree() and slot.size == Vector2(34, 34))
			assert(slot.get_node("Frame").size == slot.size)
			assert(slot.get_node("Icon").get_rect() == Rect2(2, 2, 30, 30))
		assert(ally.get_child(7).position.y == ally.get_child(0).position.y)
		assert(ally.get_child(8).position == Vector2(0, 37))
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var screen := root.get_texture().get_image()
			for grid: BattleStatusIcons in [ally, enemy]:
				var bounds := grid.get_viewport_transform() * grid.get_global_transform() * Rect2(Vector2.ZERO, grid.size)
				var region := Rect2i(bounds.grow(8)).intersection(Rect2i(Vector2i.ZERO, screen.get_size()))
				assert(Rect2i(Vector2i.ZERO, screen.get_size()).encloses(Rect2i(bounds)))
				var side := "all" if grid == ally else "active"
				assert(screen.get_region(region).save_png("%s/frames-%s-%d.png" % [OUTPUT, side, resolution.y]) == OK)
	game.simulation.t01.consume(target, "灼烧", 6)
	enemy.refresh(target)
	assert(enemy.counts["灼烧"].text == "6" and double_digit.size == single.size)
	game.simulation.t01.consume(target, "灼烧", 6)
	enemy.refresh(target)
	assert(not double_digit.visible)
	enemy.show_all_for_testing = true
	enemy.refresh(target)
	await settle()
	var enemy_bounds := enemy.get_viewport_transform() * enemy.get_global_transform() * Rect2(Vector2.ZERO, enemy.size)
	assert(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(enemy_bounds))
	scene.queue_free()
	await settle()
	print("STATUS FRAMES: both teams, %d configured frames, eight-column wrap and active badges passed" % definitions.size())
	quit()
