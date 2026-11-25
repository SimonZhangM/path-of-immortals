extends "res://tests/item_selection_tooltip_tests.gd"

func run() -> void:
	create_timer(40).timeout.connect(func(): quit(2))
	if DisplayServer.get_name() != "headless":
		quit(2)
		return
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(2560, 1440)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	for paused in [false, true]:
		await removal_checks(paused)
	print("BATTLE ITEM HOVER REMOVAL: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)

func stock(game: GameManager, item_id: String) -> String:
	for entry: Dictionary in game.storage.entries():
		if entry.item_id == item_id: return entry.instance_id
	return ""

func removal_checks(paused: bool) -> void:
	var scene = load("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.use_saved_loadout = true
	game.loadout_save_path = ""
	game.enemy_id = "base.enemy.chisong_liaozhu"
	root.add_child(scene)
	game.set_process(false)
	check(game.startup_error.is_empty(), "in-memory battle initialized")
	check(game.equip(stock(game, "base.map_item.short_iron_hammer"), 0, Vector2i.ZERO), "equip hammer")
	check(game.equip(stock(game, "base.map_item.t01_0005"), 0, Vector2i(1, 0)), "equip dagger")
	var bag: InventoryState = game.party[0].inventory
	check(bag.add_item("test.second_hammer", "base.map_item.short_iron_hammer", Vector2i(2, 0)), "second independent hammer fixture")
	game.simulation.attach(game.party[0], 0, "test.second_hammer", false)
	if paused:
		game.start_battle()
		game.pause_battle()
	game.set_adjustment(true)
	await settle()
	var board: InventoryView = scene.get_node("MainUI").ally_panel.bags[0]
	var host := ItemTooltipHost.for_control(board)
	var first := board.get_global_transform_with_canvas() * board.cell_center(Vector2i.ZERO)
	var second := board.get_global_transform_with_canvas() * board.cell_center(Vector2i(1, 0))
	var duplicate := board.get_global_transform_with_canvas() * board.cell_center(Vector2i(2, 0))
	await hover(first)
	check(is_instance_valid(host.tooltip) and host.source == board, "initial board hover")
	# A click closes the tooltip without removing the item. Staying on that
	# item must not reopen it, but an independent copy is a new hover target.
	await click(first)
	await hover(first)
	check(not is_instance_valid(host.tooltip), "same dismissed item remains suppressed")
	await hover(duplicate)
	check(is_instance_valid(host.tooltip) and host.source == board, "same-type independent item can open tooltip")
	await hover(first)
	check(is_instance_valid(host.tooltip), "return to first item rearms hover")
	# Do not process an empty-cell frame between removal and the next item.
	button(first, MOUSE_BUTTON_RIGHT, true)
	button(first, MOUSE_BUTTON_RIGHT, false)
	motion(second)
	await create_timer(0.65).timeout
	await settle()
	check(bag.item_at(Vector2i.ZERO).is_empty(), "right click actually removes first item")
	check(is_instance_valid(host.tooltip) and host.source == board, "next item tooltip opens without leaving board")
	check(host.source_key == board._tooltip_key_at(board.cell_center(Vector2i(1, 0))), "tooltip belongs to remaining dagger")
	button(second, MOUSE_BUTTON_RIGHT, true)
	button(second, MOUSE_BUTTON_RIGHT, false)
	motion(duplicate)
	await create_timer(0.65).timeout
	await settle()
	check(bag.item_at(Vector2i(1, 0)).is_empty(), "second consecutive removal succeeds")
	check(is_instance_valid(host.tooltip) and host.source == board, "hover still works after consecutive removal")
	# An empty cell inside the same Control also counts as leaving an item.
	await click(duplicate)
	motion(first)
	await settle()
	await hover(duplicate)
	check(is_instance_valid(host.tooltip), "empty cell rearms same item hover")
	scene.queue_free()
	await settle()
