extends SceneTree

const Files = preload("res://scripts/entry/save_file.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
var checks := 0
var failures: Array[String] = []
var directory := "res://artifacts/battle-loadout-20261110/run-%d/" % Time.get_ticks_usec()
var path := directory + "loadout.json"

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)

func stored(game: GameManager, item_id: String) -> String:
	for entry: Dictionary in game.storage.entries():
		if entry.item_id == item_id: return entry.instance_id
	return ""

func open_battle() -> GameManager:
	var game := GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = path
	root.add_child(game)
	game.set_process(false)
	check(game.startup_error.is_empty(), "saved battle entry initializes")
	return game

func check_reload(game: GameManager) -> void:
	var next := open_battle()
	check(next.party[0].board.id == game.party[0].board.id, "next battle uses selected board")
	check(next._durable_snapshot.placements == game._durable_snapshot.placements, "next battle reads latest saved placements")
	for entry: Dictionary in game.party[0].inventory.get_instances():
		# A consumed leading unit changes the durable stack ID on reload.
		var restored := next.party[0].inventory.get_instance(entry.units[0].id)
		check(not restored.is_empty() and restored.cell == entry.cell and restored.units.map(func(unit: Dictionary): return unit.id) == entry.units.map(func(unit: Dictionary): return unit.id), "next battle restores live item location and units")
	next.free()

func check_preparation_limit(state: MapLoadoutState) -> void:
	var seed := state.snapshot()
	seed.owned_units["test.pendant"] = "base.map_item.expansion_canglingpei"
	seed.placements = []
	seed.growth = CultivationGrowth.initial(5)
	check(state.restore(seed).is_empty() and state.select_board("base.map_item.qinglan_board_6").is_empty(), "prepare high board")
	var base := int(MapLoadoutState.Achievements.maxima(state.growth, state.achievements).spirit)
	state.growth.resources.spirit = (base + state.board.resource_bonus("spirit")) * 100
	state.growth.resources.stamina = 1234
	check(MapLoadoutStore.save(state, path).is_empty(), "save full spirit and fractional stamina")
	var game := open_battle()
	var member := game.party[0]
	check(member.spirit > base + 20 and game.equip(stored(game, "base.map_item.expansion_canglingpei"), 0, Vector2i.ZERO), "combat capacity equipped before shrinking")
	var blocker := path + ".tmp"
	var digest := FileAccess.get_sha256(path)
	check(DirAccess.make_dir_absolute(blocker) == OK, "obstruct board save")
	check(game.change_board(stored(game, "base.map_item.bag_board")), "shrink live board")
	check(member.spirit == base and member.maximum("spirit") == base + 20, "preparation clamps to map limit even before save retry")
	game.start_battle()
	check(game.can_retry_inventory_save() and FileAccess.get_sha256(path) == digest, "failed shrink save blocks start and preserves original")
	check(DirAccess.remove_absolute(blocker) == OK and game.persist_consumption(), "retry shrink save")
	check(game.change_board(stored(game, "base.map_item.qinglan_board_6")), "grow again")
	var loaded := open_battle()
	game.start_battle()
	loaded.start_battle()
	check(member.spirit == base and loaded.party[0].spirit == member.spirit, "no refill and identical starting spirit after reload")
	check(member.stamina == 12.34 and loaded.party[0].stamina == member.stamina, "unaffected fractional resource preserved")
	game.simulation.t01.restore(member, "spirit", 1000.0, 0)
	check(member.spirit == base + member.board.resource_bonus("spirit") + 20, "in-battle restoration can still fill pendant capacity")
	loaded.free()
	game.free()

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(directory)
	Session.clear_selection()
	Session.index_path = directory + "session.json"
	root.get_node("SavePlaytime").set_process(false)
	var content := ContentRegistry.new()
	check(content.load_base_content(), "base content loads")
	var created := MapLoadoutStore.create_state(content, content.get_board("base.board.bag"))
	check(created.error.is_empty(), "inventory fixture created")
	var seed: Dictionary = created.state.snapshot()
	seed.owned_units["test.extra_pill"] = "base.map_item.t01_0026"
	check(created.state.restore(seed).is_empty(), "seed second consumable unit")
	check(MapLoadoutStore.save(created.state, path).is_empty(), "isolated initial save")
	var game := open_battle()
	var original := game._durable_snapshot.duplicate(true)
	game.set_adjustment(true)
	var sword := stored(game, "base.map_item.qingshi_short_sword")
	var bow := stored(game, "base.map_item.hunting_bow")
	var big := stored(game, "base.map_item.qinglan_board_6")
	var bag := stored(game, "base.map_item.bag_board")
	check(game.equip(sword, 0, Vector2i.ZERO), "preparation equip succeeds")
	check(game.change_board(big), "preparation equips larger board")
	check(game.equip(bow, 0, Vector2i(5, 4)), "large board outer placement succeeds")
	check_reload(game)
	check(game.change_board(bag), "preparation equips smaller board")
	check(game.party[0].inventory.get_instance(bow).is_empty() and stored(game, "base.map_item.hunting_bow") == bow, "overflow returns to bag")
	check_reload(game)
	game.start_battle()
	game.pause_battle()
	game.set_adjustment(true)
	check(game.move_item(0, sword, Vector2i(1, 0)), "battle item move succeeds")
	check_reload(game)
	check(game.equip(bow, 0, Vector2i.ZERO), "battle equip succeeds")
	check(game.move_item(0, sword, Vector2i.ZERO), "occupied same-size swap succeeds")
	check_reload(game)
	check(game.unequip(0, bow), "battle return to bag succeeds")
	var runtime: Dictionary = game.simulation.state.item_runtime[sword].duplicate(true)
	var timer: Dictionary = game.simulation.timeline.timers[sword].duplicate(true)
	var locked_hash := FileAccess.get_sha256(path)
	check(not game.change_board(big) and FileAccess.get_sha256(path) == locked_hash, "paused board request cannot write the save")
	check(game.simulation.state.item_runtime[sword] == runtime and game.simulation.timeline.timers[sword] == timer, "rejection keeps live cooldown and runtime")
	check_reload(game)
	for key: String in ["owned_units", "formations", "warehouses", "quests", "battle_rewards", "growth"]:
		check(game._durable_snapshot.get(key) == original.get(key), "layout save preserves " + key)
	var before := game._durable_snapshot.duplicate(true)
	var hash_before := FileAccess.get_sha256(path)
	check(not game.move_item(0, sword, Vector2i(99, 99)) and FileAccess.get_sha256(path) == hash_before, "rejected edit does not save")
	var blocker := path + ".tmp"
	check(DirAccess.make_dir_absolute(blocker) == OK, "obstruct save for retry check")
	check(game.move_item(0, sword, Vector2i(2, 0)), "successful live edit retained on write failure")
	check(game.simulation.clock.paused and not game.can_edit_inventory() and not game._pending_consumption.is_empty(), "failed layout save freezes battle and further edits")
	check(game._durable_snapshot == before and FileAccess.get_sha256(path) == hash_before, "failed save preserves committed file")
	check(not game.request_retreat(), "cannot exit with unsaved layout")
	check(DirAccess.remove_absolute(blocker) == OK, "remove save obstruction")
	check(game.persist_consumption() and game._pending_consumption.is_empty(), "retry commits frozen latest layout")
	check_reload(game)
	# Consuming an owned unit must not revert the newly saved board/placements.
	var entry: Dictionary = game.storage.get_entry(stored(game, "base.map_item.hunting_bow"))
	var consumed: String = entry.units[0].id
	game.storage.take_one(entry.instance_id)
	var layout: Array = game._durable_snapshot.placements.duplicate(true)
	check(game.persist_consumption() and not game._durable_snapshot.owned_units.has(consumed), "consumption still persists")
	check(game._durable_snapshot.placements == layout, "consumption retains latest layout")
	check(game.request_retreat(), "retreat succeeds after saved adjustment")
	check_reload(game)
	game.free()
	game = open_battle()
	game.set_adjustment(true)
	check(game.unequip(0, sword), "next battle can replace prior equipment")
	var pill := stored(game, "base.map_item.t01_0026")
	check(game.equip(pill, 0, Vector2i.ZERO, 2), "equip two consumable units")
	check_reload(game)
	var doses: Array = game.party[0].inventory.get_instance(pill).units
	game.party[0].hp = game.party[0].maximum("hp")
	game.start_battle()
	game.pause_battle()
	game.set_adjustment(true)
	check(game.unequip(0, pill, true), "split the unused tail in one pause")
	check(game.equip(stored(game, "base.map_item.t01_0026"), 0, Vector2i.ZERO), "merge the same dose back")
	game.party[0].hp -= 20
	game.play_normal()
	game._process(0.5)
	check(game.party[0].inventory.get_instance(pill).get("units", []).size() == 1, "real simulation consumes one equipped unit")
	var row := game.simulation.replay.item(pill)
	check(row.on_board and row.entry == game.party[0].inventory.get_instance(pill), "replay shows the remaining stack")
	check(row.unit_ids == [doses[0].id, doses[1].id], "replay tracks both physical units in order")
	check(game._durable_snapshot.placements[0].unit_ids.size() == 1 and not game._durable_snapshot.owned_units.has(pill), "latest saved stack loses exactly consumed unit")
	check_reload(game)
	game.pause_battle()
	game.set_adjustment(true)
	check(game.unequip(0, pill), "remove surviving stack")
	var remaining := stored(game, "base.map_item.t01_0026")
	check(remaining == doses[1].id and game.equip(remaining, 0, Vector2i.ZERO), "re-equip using surviving unit identity")
	check(game.request_retreat(), "publish adjusted board")
	var history := game.simulation.replay.item(pill)
	var active := game.simulation.replay.item(remaining)
	check(not history.on_board and history.unit_ids == row.unit_ids and history.metrics == row.metrics, "old group retains its single use")
	check(active.get("on_board", false) and active.unit_ids == [remaining] and active.metrics.is_empty(), "new stack does not inherit the use")
	check_reload(game)
	game.free()
	check_preparation_limit(created.state)
	Session.clear_selection()
	Files.write(directory + "validation.json", {"checks": checks, "failures": failures})
	print("BATTLE LOADOUT: %d checks, %d failures; %s" % [checks, failures.size(), directory])
	quit(0 if failures.is_empty() else 1)
