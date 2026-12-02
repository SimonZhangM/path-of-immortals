extends "res://tests/enhancement_flow_tests.gd"

const OUTPUT := "res://artifacts/enhancement-auxiliary/"
const ARTIFACT := "base.map_item.t01_0020"

func select_main(panel: Control, unit_id: String) -> void:
	await click(panel.slot_buttons[0])
	await choose(panel, unit_id)

func check_hint(panel: Control, expected: String, auto_enabled: bool, start_enabled: bool) -> void:
	check(panel.auxiliary_hint.is_visible_in_tree() and panel.auxiliary_hint.text == expected, expected)
	check(panel.automatic_button.disabled != auto_enabled, expected + " automatic button")
	check(panel.start_button.disabled != start_enabled, expected + " start button")
	check((panel.start_button.self_modulate == Color.WHITE) == start_enabled, expected + " start brightness")

func picture(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OUTPUT + label + ".png") == OK, "capture " + label)

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "map loads")
	var state: MapLoadoutState = map.loadout
	var seed := state.snapshot()
	seed.placements = []
	seed.owned_units = {"a": DAGGER, "b": DAGGER, "c": DAGGER, "d": DAGGER, "e": DAGGER,
		"relic.a": ARTIFACT, "relic.b": ARTIFACT, "talisman": "base.map_item.talisman_chiyanfu"}
	seed.unit_enhancements = {"d": 1, "e": 1}
	seed.warehouses = {}
	seed.spirit_stones = 100
	for index in 10: seed.owned_units["ore.%d" % index] = ORE
	check(state.restore(seed).is_empty(), "isolated inventory")
	map.inventory_save_path = OUTPUT + "fixture-save.json"
	map.travel.current_node_id = "base.map.quyu.qingshizhen.point.n23"
	map.travel.mode = "idle"
	check(map._try_start_event(map.travel.current_node_id, "click", true), "open blacksmith")
	var dialog: MapShopDialog = map.shop_dialog
	dialog.conversation_view.canvas.get_node("ShopCraftTab").pressed.emit()
	await settle()
	var panel := dialog.crafting_panel
	check(panel.is_visible_in_tree(), "blacksmith enhancement page")
	check(not panel.auxiliary_hint.visible and panel.start_button.disabled, "empty input")
	await select_main(panel, "a")
	check_hint(panel, "辅材 0/2", true, false)
	var before := state.snapshot()
	await click(panel.start_button)
	check(state.snapshot() == before and not panel.status_label.visible, "disabled click causes no transaction")
	await click(panel.slot_buttons[2])
	await choose(panel, "b")
	check_hint(panel, "辅材 1/2", true, false)
	await click(panel.automatic_button)
	check_hint(panel, "辅材 2/2", false, true)
	check(panel.auxiliaries[1].get("unit_id") == "b" and panel.auxiliaries[0].get("unit_id") == "c", "fill around manual selection")
	await picture("ready")
	var fewer := state.snapshot()
	fewer.owned_units.erase("b")
	check(state.restore(fewer).is_empty(), "one matching auxiliary left")
	panel.refresh()
	check_hint(panel, "辅材 1/2 · 还缺1件", false, false)
	await select_main(panel, "a")
	check_hint(panel, "辅材 0/2 · 还缺1件", true, false)
	await picture("short-one")
	await click(panel.automatic_button)
	check_hint(panel, "辅材 1/2 · 还缺1件", false, false)
	fewer.owned_units.erase("c")
	check(state.restore(fewer).is_empty(), "main and other-stage units only")
	panel.refresh()
	check_hint(panel, "辅材 0/2 · 还缺2件", false, false)
	root.size = Vector2i(2560, 1440)
	await settle()
	await select_main(panel, "d")
	check_hint(panel, "辅材 0/1", true, false)
	check(panel.second_slot_shade.visible and not panel.slot_buttons[2].visible, "unused second slot")
	await picture("second-stage")
	await click(panel.automatic_button)
	check_hint(panel, "辅材 1/1", false, true)
	await click(panel.start_button)
	if panel.effect.running: await panel.effect.finished
	await settle()
	check(state.unit_enhancements.get("d") == 2 and not panel.auxiliary_hint.visible, "commit hides used inputs and counter")
	map._close_shop()
	map.travel.current_node_id = "base.map.quyu.qingshizhen.point.n01"
	check(map._try_start_event(map.travel.current_node_id, "click", true), "open sect shop")
	dialog.conversation_view.canvas.get_node("ShopCraftTab").pressed.emit()
	await settle()
	await select_main(panel, "relic.a")
	check_hint(panel, "辅材 0/2 · 还缺1件", true, false)
	await select_main(panel, "talisman")
	check(panel.batch_quantity.visible and panel.auxiliary_label.text == "无需辅装" and not panel.auxiliary_hint.visible and not panel.automatic_button.visible and not panel.start_button.disabled, "batch talismans bypass auxiliary selection")
	map._close_shop()
	map.queue_free()
	await settle()
	print("ENHANCEMENT AUXILIARIES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
