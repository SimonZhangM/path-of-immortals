extends SceneTree

const RIVER := "base.map.quyu.qingshihewan"
const TOWN := "base.map.quyu.qingshizhen"
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Files = preload("res://scripts/entry/save_file.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
var path := "res://artifacts/location-resume-%d.json" % Time.get_ticks_usec()
var checks := 0

func _initialize() -> void: run.call_deferred()
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		push_error(label)
		quit(1)
func settle() -> void:
	for i in 5: await process_frame
func disk() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
func boot() -> Node:
	var entry = load("res://scenes/maps/session_start.tscn").instantiate()
	entry.inventory_save_path = path
	entry.defer_map_music = true
	root.add_child(entry)
	current_scene = entry
	while is_instance_valid(entry) or root.has_node("GameLoadingOverlay"): await process_frame
	var map := current_scene
	check(map != null and map.startup_error.is_empty(), "session starts from isolated save")
	map.set_process(false)
	return map
func dispose(node: Node) -> void:
	node.queue_free()
	await settle()

func run() -> void:
	create_timer(90).timeout.connect(func(): quit(2))
	root.get_node("GameSettings").apply_values({"background_pause":false, "auto_save":false, "quick_save":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/maps/session_start.tscn", "F5 uses location-aware entry")
	var map := await boot()
	check(map.travel.current_node_id == RIVER+".point.east_exit", "direct map entry without a previous location uses the river default")
	check(disk().map_location.point_id == map.travel.current_node_id, "first location saved")
	check(map.travel.request_destination(RIVER+".point.n15"), "frontier reachable")
	map.travel.advance(100)
	check(disk().map_location.point_id == RIVER+".point.n15", "arrival saved immediately")
	var preserved: Dictionary = disk()
	map.travel.request_destination(RIVER+".point.east_exit")
	map.travel.advance(0.01)
	check(map.travel.mode != "idle", "mid-edge fixture")
	await dispose(map)
	map = await boot()
	check(map.travel.current_node_id == RIVER+".point.n15" and map.travel.mode == "idle", "restart restores last reached node, not half edge")
	check(map.player.position == map.travel.node_positions[RIVER+".point.n15"], "sprite restored with travel")
	check(map.exploration.visited.has(RIVER+".point.n15") and not map.event_state.is_active(), "exploration retained without replaying arrival event")
	check(disk().owned_units == preserved.owned_units and disk().map_visited == preserved.map_visited, "inventory and exploration survive restart")
	map.travel.request_destination(RIVER+".point.east_exit")
	map.travel.advance(100)
	check(map.is_exit_open() and disk().map_location.point_id == RIVER+".point.east_exit", "revisited node also saves")
	await map._complete_exit()
	await settle()
	map = current_scene
	map.set_process(false)
	check(map.definition.id == TOWN and disk().map_location.map_id == TOWN, "actual cross-map commit saves town")
	check(disk().map_visited.get(TOWN, []) == [TOWN+".point.n25"], "town arrival records one visited node, not all visible nodes")
	check(disk().map_visited[RIVER] == preserved.map_visited[RIVER], "town arrival preserves river visits")
	check(map.exploration != null and map.travel.exploration_enabled, "town uses progressive exploration")
	for point: MapRoutePoint in map.content.get_node("Points").get_children():
		check(point.visible == map.exploration.revealed.has(point.point_id), "town visibility follows visited-node frontier")
	check(map.exploration.revealed.size() < map.travel.node_positions.size(), "unexplored town is not fully open")
	check(not map.is_exit_open(), "transition arrival does not immediately reopen exit")
	await dispose(map)
	map = await boot()
	check(map.definition.id == TOWN and map.travel.current_node_id == TOWN+".point.n25", "startup selects saved town, not fixed river scene")
	var town_neighbor := TOWN+".point.n24"
	check(not map.travel.request_destination(town_neighbor), "hidden town node cannot be selected before frontier is reached")
	check(map.travel.request_destination(TOWN+".point.n31"), "town frontier is reachable")
	map.travel.advance(0.01)
	check(disk().map_visited[TOWN] == [TOWN+".point.n25"], "mid-edge travel does not mark future nodes visited")
	map.travel.advance(100)
	check(map.exploration.revealed.has(town_neighbor), "town arrival reveals next node")
	check(map.travel.request_destination(town_neighbor), "newly revealed town node becomes reachable")
	map.travel.advance(100)
	check(disk().map_location.point_id == town_neighbor, "town saves each arrival")
	check(disk().map_visited[TOWN] == [TOWN+".point.n25", TOWN+".point.n31", town_neighbor], "town records intermediate and destination nodes without completing events")
	var town_visits: Dictionary = disk().map_visited.duplicate(true)
	var town_revision: int = map.loadout.revision
	map._visit_exploration(town_neighbor)
	map._visit_exploration(TOWN+".point.removed")
	check(map.loadout.revision == town_revision and disk().map_visited == town_visits, "duplicate and invalid visits do not change progress")
	await dispose(map)
	map = await boot()
	check(map.travel.current_node_id == town_neighbor and disk().map_visited == town_visits, "town restart preserves all recorded visits")
	# A legacy town checkpoint supplies the current arrival, not invented history.
	var old_town: Dictionary = map.loadout.snapshot()
	old_town.map_visited.erase(TOWN)
	check(map.loadout.restore(old_town).is_empty(), "legacy town save has no visit ledger")
	check(MapLoadoutStore.save(map.loadout,path).is_empty(), "write isolated legacy town save")
	map.deactivate_location()
	await dispose(map)
	map = await boot()
	check(disk().map_visited[TOWN] == [town_neighbor], "legacy town records restored checkpoint without granting default spawn or all nodes")
	check(disk().map_visited[RIVER] == town_visits[RIVER], "legacy town migration preserves other maps")
	var raw: Dictionary = map.loadout.snapshot()
	var bad := raw.duplicate(true)
	bad.map_location = {"map_id":TOWN,"point_id":RIVER+".point.n15"}
	check(not map.loadout.restore(bad).is_empty() and map.loadout.snapshot() == raw, "invalid location rejected atomically")
	var carried: Dictionary = map.loadout.storage.entries()[0]
	var reward: Dictionary = map.loadout.reward_candidate({"id":"base.map_reward.location_test","item_id":carried.item_id,"quantity":1})
	check(reward.error.is_empty() and reward.state.map_location == raw.map_location, "reward of a carried kind preserves location: " + reward.error)
	var before := FileAccess.get_file_as_string(path)
	var pending = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	pending.inventory_save_path = path
	pending.defer_map_music = true
	pending.defer_location_save = true
	pending.arrival_point_id = RIVER+".point.east_exit"
	root.add_child(pending)
	pending.set_process(false)
	check(pending.travel.current_node_id == pending.arrival_point_id, "explicit arrival beats saved location")
	check(FileAccess.get_file_as_string(path) == before, "preloaded destination does not overwrite saved location")
	await dispose(pending)
	check(FileAccess.get_file_as_string(path) == before, "discarding preload does not save")
	# Exercise the exact entry/return transition paths with an isolated battle view.
	var battle := Control.new()
	root.add_child(battle)
	var audio := GameAudio.new()
	battle.add_child(audio)
	var manager := GameManager.new()
	audio.configure(manager, true)
	manager.free()
	var presentation = root.get_node("MapPresentation")
	await presentation.change_battle_scene(map,battle,map,battle,true,audio)
	check(not map._location_active and disk().map_location == raw.map_location, "entering battle retains last map checkpoint")
	await dispose(map)
	var returned = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	returned.inventory_save_path = path
	returned.defer_map_music = true
	returned.defer_location_save = true
	returned.arrival_point_id = town_neighbor
	root.add_child(returned)
	await presentation.change_battle_scene(battle,returned,battle,returned,false,audio)
	check(returned._location_active and disk().map_location.point_id == town_neighbor, "battle return activates checkpoint")
	await dispose(battle)
	map = returned
	map.set_process(false)
	# A save failure leaves the previous file intact; retry writes the new checkpoint.
	map.inventory_save_path = "res://artifacts/no-such-location-dir/state.json"
	map.travel.request_destination(TOWN+".point.n31")
	map.travel.advance(100)
	map.travel.request_destination(TOWN+".point.n25")
	map.travel.advance(100)
	check(not map.location_save_error.is_empty() and disk().map_location.point_id == town_neighbor, "save failure keeps previous file")
	map.inventory_save_path = path
	map._save_location()
	check(map.location_save_error.is_empty() and disk().map_location.point_id == TOWN+".point.n25", "save retry persists location")
	# Legacy snapshots have no checkpoint and retain the original entry point.
	var legacy: Dictionary = map.loadout.snapshot()
	legacy.erase("map_location")
	check(map.loadout.restore(legacy).is_empty() and map.loadout.map_location.is_empty(), "old saves remain compatible")
	check(MapLoadoutStore.save(map.loadout,path).is_empty(), "write isolated old save")
	map.deactivate_location()
	await dispose(map)
	map = await boot()
	check(map.definition.id == RIVER and map.travel.current_node_id == RIVER+".point.east_exit", "old save starts at original default")
	var obsolete: Dictionary = map.loadout.snapshot()
	obsolete.map_location = {"map_id":RIVER,"point_id":RIVER+".point.removed"}
	check(map.loadout.restore(obsolete).is_empty(), "obsolete point is structurally valid")
	MapLoadoutStore.save(map.loadout,path)
	map.deactivate_location()
	await dispose(map)
	map = await boot()
	check(map.travel.current_node_id == RIVER+".point.east_exit", "obsolete point safely falls back")
	map.loadout.set_map_location("base.map.removed", "base.map.removed.point.start")
	MapLoadoutStore.save(map.loadout,path)
	map.deactivate_location()
	await dispose(map)
	map = await boot()
	check(map.definition.id == RIVER and disk().map_location.map_id == RIVER, "unknown map safely falls back and repairs checkpoint")
	map.travel.request_destination(RIVER+".point.n15")
	map.travel.advance(100)
	await dispose(map)
	# Simulate interrupted atomic rename using only this test's unique save.
	if FileAccess.file_exists(path+".bak"): DirAccess.remove_absolute(path+".bak")
	check(DirAccess.rename_absolute(path,path+".bak") == OK, "isolated backup fixture")
	map = await boot()
	check(map.travel.current_node_id == RIVER+".point.n15" and FileAccess.file_exists(path), "backup location restored and primary recovered")
	var fixture: Dictionary = map.loadout.snapshot()
	await dispose(map)
	MapLoadoutStore.SaveMetadata.stop()
	await check_route_writes(fixture)
	presentation.music.stop()
	presentation.music.stream = null
	await settle()
	print("MAP LOCATION: ",checks," checks passed; isolated files only")
	quit()

func check_route_writes(fixture: Dictionary) -> void:
	var directory := "user://route-commit-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory + "auto.json"
	Session.index_path = directory + "index.json"
	var working := Slots.working_path()
	var quick := Slots.quick_path()
	var incoming := fixture.duplicate(true)
	incoming.spirit_stones = 421
	incoming.map_location = {"map_id": TOWN, "point_id": TOWN + ".point.removed"}
	incoming.save_info = {"save_kind":"quick","playtime_ms":12345}
	var previous := fixture.duplicate(true)
	previous.spirit_stones = 217
	check(Files.write(quick,incoming) == OK and Files.write(working,previous) == OK and Files.write(working,fixture) == OK, "prepare distinct visible, working and backup slots")
	var source_hash := FileAccess.get_sha256(quick)
	var old_hash := FileAccess.get_sha256(working)
	var old_backup := FileAccess.get_sha256(working+".bak")
	# Test both the visible-slot adoption and a current working file's first landing save.
	for target: String in [quick, working]:
		check(Session.begin_resume(target) and DirAccess.make_dir_absolute(working+".tmp") == OK, "block original working path before ordinary router")
		var router = load("res://scenes/maps/session_start.tscn").instantiate()
		root.add_child(router)
		current_scene = router
		while is_instance_valid(router) or root.has_node("GameLoadingOverlay"): await process_frame
		var menu = current_scene
		check(menu.scene_file_path.ends_with("start_menu.tscn") and menu.error_label.text.contains("无法保存行囊") and menu.error_label.visible, "failed first write reaches menu with cause")
		check(Session.active_path.is_empty() and not Session.resume_requested and MapLoadoutStore.SaveMetadata.active_path.is_empty(), "failed map was never made playable")
		check(FileAccess.get_sha256(working) == old_hash and FileAccess.get_sha256(working+".bak") == old_backup and FileAccess.get_sha256(quick) == source_hash, "both working generations and source survive failure")
		check(DirAccess.remove_absolute(working+".tmp") == OK, "same working file unblocked")
		if target == quick:
			await dispose(menu)
			continue
		menu.continue_fallback_path = Slots.auto_path
		while menu.entrance.active: await process_frame
		menu._set_menu_visible(true)
		check(menu.continue_button.visible, "remaining quick checkpoint can be retried from the menu")
		menu.continue_button.pressed.emit()
		while is_instance_valid(menu) or root.has_node("GameLoadingOverlay"): await process_frame
	var restored = current_scene
	check(restored.loadout.spirit_stones == 421 and Session.active_path == working and restored.inventory_save_path == working, "menu retry adopts quick into working")
	check(Files.read(working).map_location == {"map_id":RIVER,"point_id":RIVER+".point.east_exit"} and restored.loadout.map_location == Files.read(working).map_location, "fallback landing committed with the character")
	check(FileAccess.get_sha256(quick) == source_hash and FileAccess.get_sha256(working+".bak") == old_hash and Files.read(working).save_info.playtime_ms == 12345, "one adoption preserves previous working file, visible source and inherited time")
	await dispose(restored)
	MapLoadoutStore.SaveMetadata.stop()
