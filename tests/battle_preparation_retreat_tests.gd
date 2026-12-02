extends SceneTree

const MAP := "base.map.quyu.diecuifeng"
const ENCOUNTER_POINT := MAP + ".point.n07"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func click(button: Control) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var path := "user://test-preparation-retreat-%d.json" % Time.get_ticks_usec()
	var map = load("res://scenes/maps/diecuifeng.tscn").instantiate()
	map.inventory_save_path = path
	map.arrival_point_id = MAP + ".point.n05"
	root.add_child(map)
	current_scene = map
	for frame in 5: await process_frame
	check(map.startup_error.is_empty(), "map starts")
	map.travel.exploration_enabled = false
	check(map.travel.request_destination(ENCOUNTER_POINT), "adjacent encounter is reachable")
	map.travel.advance(1000)
	check(map.encounter_dialog.visible, "encounter reached by travel")
	if not map.encounter_dialog.visible:
		quit(1)
		return
	var event_id: String = map.event_state.active_id
	var approach: String = map.travel.last_arrival.from
	var resources: Dictionary = map.player_status.resources.duplicate()
	var receipts: Dictionary = map.loadout.battle_rewards.duplicate(true)
	var cooldowns: Dictionary = map.loadout.encounter_cooldowns.duplicate()
	map._confirm_encounter()
	var presentation := root.get_node("MapPresentation")
	while current_scene == map or presentation.transitioning: await process_frame
	var battle := current_scene
	var game: GameManager = battle.get_node("GameManager")
	var ui = battle.get_node("MainUI")
	var flow = battle.get_node("MapBattleReturn")
	var state := game.simulation.state
	check(state.phase == GameState.Phase.PREPARATION and not ui._retreat_button.disabled, "preparation enables retreat")
	check(flow.retreat_point_id == approach, "return targets the actual approach")
	var started := []
	game.battle_started.connect(func(): started.append(true))
	var loadout := game._durable_snapshot.duplicate(true)
	flow.save_path = path.path_join("missing.json")
	click(ui._retreat_button)
	check(current_scene == battle and ui._preparation_exit_error.is_visible_in_tree(), "save failure stays in preparation with a visible error")
	check(map.event_state.active_id == event_id and not ui._retreat_button.disabled, "failed departure can be retried")
	flow.save_path = path
	click(ui._retreat_button)
	check(presentation.transitioning and not ui._retreat_dialog.visible and not ui._countdown.visible, "one click returns directly without a result or countdown")
	while current_scene == battle or presentation.transitioning: await process_frame
	check(started.is_empty() and state.result.is_empty() and state.time_usec == 0 and state.retreat_at_usec < 0, "no battle or retreat timer started")
	check(current_scene == map and map.travel.current_node_id == approach and not map.travel.paused, "original map resumed at previous node")
	check(not map.event_state.is_active() and not map.event_state.completed.has(event_id), "encounter closed and enemy still alive")
	check(map.player_status.resources == resources, "resources preserved")
	check(MapLoadoutStore.load_into(map.loadout, path).is_empty(), "returned save loads")
	var saved: Dictionary = map.loadout.snapshot()
	check(saved.map_location.point_id == approach and map.loadout.map_previous_location.is_empty(), "saved at the retreat point")
	check(map.loadout.battle_rewards == receipts and map.loadout.encounter_cooldowns == cooldowns, "no victory receipt or respawn cooldown")
	check(saved.owned_units == loadout.owned_units and saved.placements == loadout.placements, "inventory and board preserved")
	check(saved.growth.get("experience",0) == loadout.growth.get("experience",0) and saved.growth.progress == loadout.growth.progress, "no battle rewards")
	map.travel.exploration_enabled = false
	check(map.travel.request_destination(ENCOUNTER_POINT), "return route stays open")
	map.travel.advance(1000)
	check(map.encounter_dialog.visible and map.event_state.active_id == event_id, "same enemy can be challenged immediately")
	map.deactivate_location()
	map.queue_free()
	for frame in 5: await process_frame
	presentation.music.stop()
	MapLoadoutStore.SaveMetadata.stop()
	print("PREPARATION RETREAT: map entry, failed save, retry, immediate return and re-encounter; %d failures" % failures)
	quit(1 if failures else 0)
