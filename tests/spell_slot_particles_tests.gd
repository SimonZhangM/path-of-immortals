extends SceneTree

const ID := "preview.spell"
const OUTPUT := "res://artifacts/spell-slot-particles/elements"
const RELEASE_FRAMES := 21 # 0.84 seconds at 25 fps, including the clear frame after the burst.
var board: InventoryView
var game: GameManager
var region: Rect2i
var element := "wood"

func _initialize() -> void:
	run.call_deferred()

func capture(mode: String, index: int) -> void:
	if DisplayServer.get_name() == "headless": return
	board.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.get_region(region).save_png("%s/%s/%s-%02d.png" % [OUTPUT, element, mode, index]) == OK)

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	root.size = Vector2i(2560, 1440)
	root.get_node("GameSettings").apply_values({"background_pause": false})
	AudioServer.set_bus_mute(0, true)
	var scene = preload("res://scenes/main/cultivation_preview.tscn").instantiate()
	game = scene.get_node("GameManager")
	if OS.has_environment("SPELL_SLOT_PREVIEW_ELEMENT"):
		element = OS.get_environment("SPELL_SLOT_PREVIEW_ELEMENT")
	assert(element in ["metal", "wood", "water", "fire", "earth", "wind", "thunder"])
	game.preview_spell_id = "base.spell.%s_01" % element
	game.preview_branch = ""
	game.enemy_id = "base.enemy.shilianmukui"
	game.battle_seed_override = BattleSimulation.DEFAULT_RANDOM_SEED
	root.add_child(scene)
	game.set_process(false)
	assert(game.startup_error.is_empty())
	assert(game.registry.get_item(game.preview_spell_id).element == "base.element." + element)
	game.start_battle()
	game.set_speed(1)
	assert(game.set_item_automatic("preview.weapon", false))
	var sim := game.simulation
	var ui = scene.get_node("MainUI")
	board = ui.ally_panel.bags[0]
	var opposing: InventoryView = ui.enemy_panel.bags[0]
	board.set_process(false)
	for i in 5: await process_frame
	var art: Control = board._artworks[ID]
	var bounds := art.get_viewport_transform() * art.get_global_transform() * Rect2(Vector2.ZERO, art.size)
	region = Rect2i(bounds.grow(52.0))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT.path_join(element)))
	var cd := sim.timeline.full_cd(ID) / 1_000_000.0
	game._process(cd - 0.24)
	for i in 6:
		assert(board._spell_bursts.is_empty())
		await capture("automatic", i)
		game._process(0.04)
		board._process(0.04)
	assert(board._spell_bursts.has(ID) and opposing._spell_bursts.is_empty())
	assert(not sim.state.item_runtime[ID].manual_spell_ready)
	for i in RELEASE_FRAMES:
		await capture("automatic", 6 + i)
		game._process(0.04)
		board._process(0.04)
	assert(board._spell_bursts.is_empty())

	assert(game.set_item_automatic(ID, false))
	assert(not game.activate_manual(ID))
	game._process(cd)
	var runtime: Dictionary = sim.state.item_runtime[ID]
	assert(runtime.manual_spell_ready and board._spell_bursts.is_empty())
	var owner := game.party[0]
	var spirit := owner.spirit
	owner.spirit = 0
	sim.timeline.wake(sim.state.time_usec)
	assert(not runtime.manual_spell_ready and not game.activate_manual(ID))
	owner.spirit = spirit
	sim.timeline.wake(sim.state.time_usec)
	assert(runtime.manual_spell_ready)

	for i in 20:
		assert(runtime.manual_spell_ready and board._spell_bursts.is_empty())
		await capture("manual", i)
		game._process(0.04)
		board._process(0.04)
	var activations := int(runtime.activation_count)
	assert(game.activate_manual(ID))
	assert(not runtime.manual_spell_ready and runtime.activation_count == activations + 1)
	assert(board._spell_bursts.has(ID) and not game.activate_manual(ID))
	for i in RELEASE_FRAMES:
		await capture("manual", 20 + i)
		game._process(0.04)
		board._process(0.04)
	assert(board._spell_bursts.is_empty())
	scene.queue_free()
	for i in 4: await process_frame
	print("SPELL SLOT PARTICLES [%s]: auto cast, manual ready hold, resource loss, confirmed cast and expiry passed" % element)
	quit()
