extends SceneTree
## Focused 6-01 regression checks: exit/story arrival priority (A2), exit gates (A5),
## dirty revision preservation (A6), synthetic battle sign isolation (A7) and world-map shortcut input (A8).

var checks := 0
var failures := 0
var save_path := "res://artifacts/dispatch-gates-%d.json" % Time.get_ticks_usec()

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func settle() -> void:
	for i in 4:
		await process_frame

func _clean() -> void:
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + suffix))

func _run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)
	_clean()
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = save_path
	map.defer_map_music = true
	root.add_child(map)
	current_scene = map
	map.set_process(false)
	if map.river_story_controller != null: map.river_story_controller.set_process(false)
	if map.merchant_story_controller != null: map.merchant_story_controller.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "qingshihewan boots cleanly: " + map.startup_error)

	# A5: _try_open_exit enforces full-screen panels, transitioning and hidden_points.
	var exit_point := "base.map.quyu.qingshihewan.point.east_exit"
	map.travel.current_node_id = exit_point
	map.travel.map_position = map.travel.node_positions[exit_point]
	map.travel.mode = "idle"
	map.set_character_open(true)
	check(not map._try_open_exit(exit_point), "exit blocked while character panel is open")
	map.set_character_open(false)
	var presentation := root.get_node("MapPresentation")
	presentation.transitioning = true
	check(not map._try_open_exit(exit_point), "exit blocked during map transition")
	presentation.transitioning = false
	map.travel.hidden_points[exit_point] = true
	check(not map._try_open_exit(exit_point), "exit blocked for hidden point")
	map.travel.hidden_points.erase(exit_point)
	check(map._try_open_exit(exit_point), "exit opens when unblocked")
	map._cancel_exit()

	# A8: locked map_world_map shortcut key is not consumed (qingshizhen fresh save keeps world map locked).
	var town = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	town.inventory_save_path = save_path + ".town.json"
	town.defer_map_music = true
	town.defer_location_save = true
	root.add_child(town)
	town.set_process(false)
	if town.quest_story_controller != null: town.quest_story_controller.set_process(false)
	await settle()
	town.set_world_map_open(true)
	check(not town.is_world_map_open(), "locked world map stays closed")
	var test_key := InputEventKey.new()
	test_key.keycode = KEY_M
	test_key.physical_keycode = KEY_M
	test_key.pressed = true
	check(test_key.is_action_pressed("map_world_map"), "M maps to map_world_map")
	var listener := Node.new()
	var script := GDScript.new()
	script.source_code = "extends Node\nvar seen: Array\nfunc _unhandled_input(event):\n\tif event is InputEventKey and event.keycode == KEY_M: seen[0] = true\n"
	script.reload()
	listener.set_script(script)
	var unhandled_seen := [false]
	listener.seen = unhandled_seen
	root.add_child(listener)
	map.hide()
	root.push_input(test_key, true)
	check(not town.is_world_map_open() and unhandled_seen[0], "locked map_world_map key is not swallowed by _input")
	listener.queue_free()
	town.queue_free()
	map.show()
	await settle()

	# A6: no-op ensure_offer/prepare must NOT swallow prior dirty _saved_loadout_revision.
	var chest_point := "base.map.quyu.qingshihewan.point.n06"
	var chest_event: Dictionary = map.event_state.resolved_event(map.event_registry.by_point[chest_point])
	check(MapChestRewards.ensure_offer(map.loadout, chest_event, save_path, map._chest_rng).is_empty(), "seed chest offer on disk")
	map._saved_loadout_revision = map.loadout.revision
	map.loadout.revision += 1 # simulate unsaved dirty state
	var dirty_rev: int = map.loadout.revision
	map.travel.current_node_id = chest_point
	map.travel.map_position = map.travel.node_positions[chest_point]
	map.travel.mode = "idle"
	check(map._try_start_event(chest_point, "click", true), "open chest observation")
	map._open_chest()
	check(map._saved_loadout_revision != dirty_rev, "no-op ensure_offer preserves dirty _saved_loadout_revision")
	map._cancel_chest()
	check(map._save_loadout().is_empty() and map._saved_loadout_revision == map.loadout.revision, "subsequent save flushes dirty revision")

	# A7: synthetic battle _on_encounter_changed does NOT resurrect cooled-down ordinary N12 sign.
	var n12 := "base.map.quyu.qingshihewan.point.n12"
	var ordinary_id: String = map.event_registry.by_point[n12]
	map.event_state.completed[ordinary_id] = true
	map._sync_completed_signs(false)
	var sign_node: CanvasItem = map.content.get_node("Points/N12/Sign")
	check(not sign_node.visible, "cooled-down ordinary N12 sign starts hidden")
	map._on_encounter_changed(MerchantRoadQuest.data.battle.id, false)
	check(not sign_node.visible, "synthetic merchant battle signal cannot restore ordinary N12 sign")

	# A2: arriving at exit N02 with pending fox_release runs story instead of exit modal.
	var n02 := "base.map.quyu.qingshihewan.point.n02"
	var raw_fox: Dictionary = map.loadout.snapshot()
	raw_fox.quests[RiverQuest.ID].done = ["fox_notice", "fox_rescue"]
	check(map.loadout.restore(raw_fox).is_empty(), "seed fox_release ready state")
	map.travel.current_node_id = n02
	map.travel.map_position = map.travel.node_positions[n02]
	map.travel.mode = "idle"
	map._on_node_arrived(n02)
	check(not map.is_exit_open(), "exit modal does not preempt fox_release on N02 arrival")
	check(map.river_story_controller.owns_dialogue() and RiverQuest.story(map.loadout).active == "fox_release", "N02 arrival starts fox_release story")

	map.queue_free()
	await settle()
	_clean()
	print("MAP DISPATCH GATES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
