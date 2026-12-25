extends SceneTree

const Files = preload("res://scripts/entry/save_file.gd")
const Slots = preload("res://scripts/entry/save_slot_policy.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const Meta = preload("res://scripts/entry/save_metadata.gd")
const PILL := "base.map_item.t01_0026"
var checks := 0
var failures: Array[String] = []
var directory := "res://artifacts/framework-repair-20261110/run-%d/" % Time.get_ticks_usec()
var registry: ContentRegistry = LegacyCombatFixture.SampleRegistry.new()

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)

func make_state() -> MapLoadoutState:
	var content := ContentRegistry.new()
	check(content.load_base_content(), "independent inventory registry loads")
	var created := MapLoadoutStore.create_state(content, content.get_board("base.board.bag"))
	check(created.error.is_empty(), "inventory configured: " + created.error)
	return created.state

func test_rules() -> void:
	check(registry.get_item("base.map_item.t01_0002") == null, "fresh base registry has no map inventory sentinel")
	var paid := 0
	for slug: String in ["biyetengling", "xiwenlingyuan", "taibeishiling", "lanlinglingsun", "qingfenglingtang", "yanbilingyuan_huguo", "yanbilingyuan_shouxue"]:
		var hero := PartyMemberState.new(registry.get_character(GameManager.PLAYER_ID), registry)
		var enemy := PartyMemberState.new(registry.get_enemy("base.enemy." + slug), registry)
		enemy.equip_definition_loadout()
		var sim := BattleSimulation.new([hero], [enemy], registry)
		check(sim.start() and sim.t01 != null, "current rules start without map: " + slug)
		for entry: Dictionary in enemy.inventory.get_instances():
			var item := registry.get_item(entry.item_id)
			for resource: String in ["stamina", "spirit"]:
				if item.get(resource + "_cost") <= 0: continue
				paid += 1
				enemy.stamina = enemy.maximum("stamina")
				enemy.spirit = enemy.maximum("spirit")
				enemy.set(resource, 0)
				check(not sim._can_activate(entry.instance_id), "insufficient " + resource + ": " + item.id)
				var before: int = sim.state.item_runtime[entry.instance_id].activation_count
				sim._activate({"instance_id":entry.instance_id, "version":sim._versions[entry.instance_id]}, 0)
				check(sim.state.item_runtime[entry.instance_id].activation_count == before and enemy.get(resource) == 0, "failed action has no effect/payment: " + item.id)
			if item.id == "base.organ.biyetengling_biwenlingye":
				enemy.spirit = item.spirit_cost - 0.1
				check(not sim._can_activate(entry.instance_id), "fraction below spirit fee rejected")
				enemy.spirit = item.spirit_cost
				check(sim._can_activate(entry.instance_id), "exact spirit fee accepted")
				sim._activate({"instance_id":entry.instance_id, "version":sim._versions[entry.instance_id]}, 0)
				check(enemy.spirit == 0 and sim.state.item_runtime[entry.instance_id].activation_count == 1, "exact spirit fee paid once")
	check(paid == 24, "all 24 current paid resource requirements covered")
	var player := PartyMemberState.new(registry.get_character(GameManager.PLAYER_ID), registry)
	var opponent := PartyMemberState.new(registry.get_enemy(GameManager.ENEMY_ID), registry)
	var library := registry.library
	registry.library = null
	var missing := BattleSimulation.new([player], [opponent], registry)
	check(not missing.start() and not missing.configuration_error.is_empty(), "missing current dependency refuses start")
	var error := missing.configuration_error
	check(not missing.start() and missing.configuration_error == error, "initialization error survives repeated start")
	var legacy := BattleSimulation.new([player], [opponent], registry, [], [], true)
	check(legacy.start() and legacy.t01 == null and legacy.state.legacy_fixed_defense, "explicit historical simulation remains available")
	registry.library = library
	var invalid := BattleSimulation.new([], [opponent], registry)
	check(not invalid.start() and not invalid.configuration_error.is_empty(), "invalid team rejected without calling current rule checks")

func test_growth() -> void:
	var state := make_state()
	var old := state.snapshot()
	var defaults := state.initial_growth()
	old.erase("growth")
	var input := old.duplicate(true)
	check(state.restore(old).is_empty(), "old missing growth restores before quest derivation")
	check(old == input, "migration leaves caller snapshot unchanged")
	check(CultivationGrowth.valid(state.growth) and not state.growth.is_empty(), "legacy growth is complete and valid")
	check(state.growth == defaults, "legacy defaults use the configured realm, full base resources and experience")
	old.growth = {}
	check(state.restore(old).is_empty(), "empty legacy growth also migrates")
	var explicit := CultivationGrowth.initial(1)
	explicit.resources = {"hp":1234, "stamina":567, "spirit":89}
	explicit.experience = 73
	check(state.restore(old, false, explicit).is_empty() and state.growth == explicit, "explicit prior player growth used for legacy save")
	var current := state.snapshot()
	check(state.restore(current, false, state.initial_growth()).is_empty() and state.growth == explicit, "current saved growth takes precedence over fallback")
	var before := state.snapshot()
	var before_rank := state.cultivation_rank_id
	var invalid := current.duplicate(true)
	invalid.growth = {"realm":0}
	check(not state.restore(invalid).is_empty() and state.snapshot() == before, "malformed nonempty growth rejected atomically")
	invalid = old.duplicate(true)
	invalid.board_id = "base.board.missing"
	check(not state.restore(invalid).is_empty() and state.snapshot() == before and state.cultivation_rank_id == before_rank, "later layout rejection rolls back growth/rank/learning")
	var legacy_path := directory + "legacy.json"
	check(Files.write(legacy_path, old) == OK, "legacy disk fixture written")
	check(MapLoadoutStore.load_into(state, legacy_path).is_empty(), "legacy store migration succeeds")
	check(state.growth == defaults and Files.read(legacy_path).growth == JSON.parse_string(JSON.stringify(defaults)), "writable legacy file uses the configured realm and balances after another character")
	check(state.restore(current).is_empty(), "return to the explicit character before loading the read-only slot")
	old.erase("growth")
	check(Files.write(Slots.quick_path(), old) == OK, "read-only legacy fixture")
	var frozen := FileAccess.get_sha256(Slots.quick_path())
	check(MapLoadoutStore.load_into(state, Slots.quick_path()).is_empty() and state.growth == defaults and FileAccess.get_sha256(Slots.quick_path()) == frozen, "read-only legacy file uses independent defaults without rewriting")
	var fresh := make_state()
	check(MapLoadoutStore.load_into(fresh, "").is_empty() and not fresh.growth.is_empty(), "empty-path entry uses shared growth defaults")

func test_restore_isolation() -> void:
	var state := make_state()
	var book := "base.cultivation_book.fire_04"
	state.cultivation_rank_id = "base.cultivation.qi_refining"
	check(state.knowledge.record_achievement(state.registry.library,book,1,1), "learn a book before initializing growth")
	var candidate := MapLoadoutStore.candidate(state)
	check(candidate.error.is_empty() and candidate.state.cultivation_rank_id == state.cultivation_rank_id and candidate.state.knowledge.level(book) == 1, "same-character transaction retains explicit realm and learned book")
	var raw := state.snapshot()
	raw.growth = CultivationGrowth.initial(1)
	check(state.restore(raw).is_empty() and state.knowledge.level(book) == 1, "establish learned first character")
	state.knowledge.practice[book] = 12
	state.knowledge.primary_book_id = book
	var original := state.snapshot()
	var old := original.duplicate(true)
	old.erase("learning")
	old.growth = CultivationGrowth.initial(0)
	old.spirit_stones = 431
	var empty := CultivationKnowledge.new().snapshot()
	var notices := [0,0,0]
	var live := state.knowledge
	live.changed.connect(func(): notices[0] += 1)
	state.changed.connect(func(): notices[1] += 1)
	state.formations_changed.connect(func(): notices[2] += 1)
	var invalid := old.duplicate(true)
	invalid.board_id = "base.board.missing"
	check(not state.restore(invalid).is_empty() and notices == [0,0,0] and state.snapshot() == original, "invalid direct legacy restore leaves the first character intact")
	check(state.restore(old).is_empty() and state.knowledge == live and live.snapshot() == empty and notices == [1,1,1], "direct legacy restore clears all learning and publishes once")
	check(state.restore(state.snapshot()).is_empty(), "cleared mortal ledger can be loaded again")
	check(state.restore(original).is_empty(), "restore first character before migration write failure")
	var before_migration := state.snapshot()
	var path := directory + "atomic-legacy.json"
	old.erase("learning")
	old.growth = {}
	check(Files.write(path, original) == OK and Files.write(path, old) == OK, "stage legacy primary and distinct backup")
	var primary := FileAccess.get_file_as_bytes(path)
	var backup := FileAccess.get_file_as_bytes(path+".bak")
	var revision := state.revision
	notices.fill(0)
	check(DirAccess.make_dir_absolute(path+".tmp") == OK, "block migration write")
	check(not MapLoadoutStore.load_into(state,path).is_empty() and state.snapshot() == before_migration and state.revision == revision and notices == [0,0,0], "failed migration publishes no state or signals")
	check(FileAccess.get_file_as_bytes(path) == primary and FileAccess.get_file_as_bytes(path+".bak") == backup, "failed migration preserves both files")
	check(DirAccess.remove_absolute(path+".tmp") == OK, "unblock same file")
	notices.fill(0)
	check(MapLoadoutStore.load_into(state,path).is_empty() and notices == [1,1,1] and state.knowledge == live and live.snapshot() == empty, "migration retry publishes once to original observers")
	check(state.cultivation_rank_id == state.registry.get_character("base.character.chen_yu").cultivation_rank and state.spirit_stones == 431 and Files.read(path).learning == JSON.parse_string(JSON.stringify(empty)), "retry persists second character only")

func test_backup_sources() -> void:
	var state := make_state()
	var fallback := state.snapshot()
	fallback.growth = CultivationGrowth.initial(1)
	fallback.spirit_stones = 327
	for readonly in [false,true]:
		var path := Slots.auto_path if readonly else directory + "backup-source.json"
		check(Files.write(path+".bak", fallback) == OK, "create lone readable backup")
		var backup_hash := FileAccess.get_sha256(path+".bak")
		check(MapLoadoutStore.load_into(state, path).is_empty() and state.spirit_stones == 327, "load the sole backup")
		check(FileAccess.file_exists(path) != readonly and FileAccess.get_sha256(path+".bak") == backup_hash, "only writable primary is repaired")
		var before := state.snapshot()
		var revision := state.revision
		var notices := [0,0,0]
		var on_change := func(): notices[0] += 1
		var on_learn := func(): notices[1] += 1
		var on_forms := func(): notices[2] += 1
		state.changed.connect(on_change)
		state.knowledge.changed.connect(on_learn)
		state.formations_changed.connect(on_forms)
		var invalid := fallback.duplicate(true)
		invalid.board_id = "base.board.invalid"
		for text: String in ["{", JSON.stringify(invalid)]:
			var file := FileAccess.open(path,FileAccess.WRITE)
			file.store_string(text)
			file.close()
			check(not MapLoadoutStore.load_into(state,path).is_empty() and state.snapshot() == before and state.revision == revision and notices == [0,0,0], "bad existing primary rejects without reading the valid backup into the model")
			check(FileAccess.get_file_as_string(path) == text and FileAccess.get_sha256(path+".bak") == backup_hash, "bad primary and good backup both retained")
		state.changed.disconnect(on_change)
		state.knowledge.changed.disconnect(on_learn)
		state.formations_changed.disconnect(on_forms)
		# Later suites also use the reserved automatic path in this isolated directory.
		if readonly:
			check(DirAccess.remove_absolute(path) == OK and DirAccess.remove_absolute(path+".bak") == OK, "release isolated auto slot")

func test_legacy_learning() -> void:
	var state := make_state()
	var spell := "base.spell.fire_01"
	var book: String = state.registry.library.spells[spell].book_id
	var path := directory + "sidecar-main.json"
	var source := CultivationKnowledge.new()
	check(source.record_achievement(state.registry.library, book, 1, 1), "prepare a learned spell requiring cultivation")
	var raw := state.snapshot()
	raw.growth = CultivationGrowth.initial(1)
	raw.erase("learning")
	for id: String in raw.owned_units.keys():
		if raw.owned_units[id] == spell: raw.owned_units.erase(id)
	check(CultivationStore.save(source, path+".cultivation.json").is_empty(), "write legacy learning sidecar")
	check(Files.write(path, raw) == OK, "write matching main save")
	state.cultivation_rank_id = "base.cultivation.mortal"
	var notices: Array = []
	var observe := func(): notices.append([state.knowledge.level(book), state.cultivation_rank_id])
	state.knowledge.changed.connect(observe)
	var error := MapLoadoutStore.load_into(state, path)
	check(error.is_empty() and state.knowledge.level(book) == 1, "sidecar uses the incoming realm: " + error)
	check(notices.size() == 1 and notices[0] == [1, CultivationGrowth.rank_id(raw.growth)], "a committed load publishes one matching learning notification")
	check(Files.read(path).get("learning", {}).get("learned", {}).get(book, {}).get("level", 0) == 1, "working file embeds migrated learning")
	check(Files.read(path).owned_units.values().count(spell) == 1, "sidecar migration persists one spell without manual sync")
	var unit := "learned." + spell
	check(state.carried_owned().get(unit) == spell and state.selection_record(unit).get("id") == spell, "new spell is immediately selectable by unit id")
	state.sync_learned_spells()
	check(state.storage.entries().filter(func(e): return e.item_id == spell).size() == 1 and state.snapshot().owned_units.get(unit) == spell, "repeated learning sync keeps one spell unit")
	var before := state.snapshot()
	var wrong := raw.duplicate(true)
	wrong.board_id = "base.board.missing"
	var other := CultivationKnowledge.new()
	check(other.acquire(state.registry.library, "base.cultivation_book.water_01") and CultivationStore.save(other,path+".cultivation.json").is_empty(), "different sidecar ready for invalid main file")
	check(Files.write(path, wrong) == OK, "write invalid main fixture")
	var hash_before := FileAccess.get_sha256(path)
	notices.clear()
	check(not MapLoadoutStore.load_into(state, path).is_empty() and notices.is_empty() and state.snapshot() == before and FileAccess.get_sha256(path) == hash_before, "invalid main cannot publish sidecar learning or mutate the live state or disk")
	wrong.learning = other.snapshot()
	notices.clear()
	check(not state.restore(wrong).is_empty() and notices.is_empty() and state.snapshot() == before, "rejected embedded learning never notifies observers")
	var empty_slot := directory + "legacy-empty.json"
	check(Files.write(empty_slot, raw) == OK and MapLoadoutStore.load_into(state, empty_slot).is_empty() and state.knowledge.learned.is_empty(), "another legacy slot without a sidecar does not inherit the prior slot's spells")
	var embedded := raw.duplicate(true)
	embedded.learning = source.snapshot()
	check(Files.write(path, embedded) == OK and MapLoadoutStore.load_into(state,path).is_empty() and state.knowledge.level(book) == 1, "embedded learning takes precedence over a different sidecar")
	state.knowledge.changed.disconnect(observe)

func test_key_equipment_restore() -> void:
	var state := make_state()
	var raw := state.snapshot()
	raw.placements = []
	for item_id: String in ["base.map_item.warm_jade","base.map_item.training_guide_stone"]:
		var unit := "test.key." + item_id
		raw.owned_units[unit] = item_id
		raw.placements.append({"instance_id":unit, "item_id":item_id, "cell":[raw.placements.size(),0], "unit_ids":[unit]})
	for realm in [0,1,0]:
		raw.growth = CultivationGrowth.initial(realm)
		check(state.restore(raw).is_empty() and state.inventory.get_instances().size() == 2, "both formal key artifacts retain their saved cells when changing realm")

func test_sessions() -> void:
	var state := make_state()
	state.growth = state.initial_growth()
	for path: String in [Slots.auto_path, Slots.quick_path(), directory + "manual.json"]:
		var raw := state.snapshot()
		if path == Slots.auto_path: raw.erase("growth")
		raw.save_info = {"save_kind":"manual" if path.ends_with("manual.json") else "auto", "playtime_ms":4321, "playtime_complete":false}
		check(Files.write(path, raw) == OK, "snapshot fixture written")
		var hash_before := FileAccess.get_sha256(path)
		Session.clear_selection()
		var game := GameManager.new()
		game.use_saved_loadout = true
		game.loadout_save_path = path
		root.add_child(game)
		game.set_process(false)
		check(game.startup_error.is_empty() and game.simulation != null, "standalone snapshot entry initializes")
		check(game.loadout_save_path == Slots.working_path() and Session.active_path == Slots.working_path(), "standalone publishes writable session")
		var saved := Files.read(Slots.working_path())
		check(not saved.get("growth", {}).is_empty(), "legacy/current source has valid growth before entering battle")
		check(saved.save_info.save_kind == "session" and saved.save_info.playtime_ms == 4321, "session keeps source metadata")
		var entry: Dictionary = game.storage.entries()[0]
		game.storage.take_one(entry.instance_id)
		check(game.persist_consumption(), "standalone consumption can commit")
		check(FileAccess.get_sha256(path) == hash_before, "source snapshot remains byte-identical")
		game.free()
	var working_hash := FileAccess.get_sha256(Slots.working_path())
	var adopted := MapLoadoutStore.adopt_session(state, Slots.working_path())
	check(adopted.error.is_empty() and FileAccess.get_sha256(Slots.working_path()) == working_hash, "existing session not overwritten by adoption")
	var live := GameManager.new()
	live.use_saved_loadout = true
	live.loadout_save_path = Slots.auto_path
	root.add_child(live)
	live.set_process(false)
	check(live.startup_error.is_empty() and live.loadout_save_path == Slots.working_path(), "active session retained across battle entry")
	check(FileAccess.get_sha256(Slots.working_path()) == working_hash, "battle entry does not replace active session with older snapshot")
	live.free()
	# An obstructed temporary file fails before replacing the existing working file.
	var blocker := Slots.working_path() + ".tmp"
	check(DirAccess.make_dir_absolute(blocker) == OK, "create deterministic write obstruction")
	Session.active_path = "previous-session"
	adopted = MapLoadoutStore.adopt_session(state, Slots.auto_path)
	check(not adopted.error.is_empty() and adopted.path == Slots.auto_path and Session.active_path == "previous-session", "failed adoption does not publish path")
	check(FileAccess.get_sha256(Slots.working_path()) == working_hash, "failed adoption preserves previous session")
	check(DirAccess.remove_absolute(blocker) == OK, "remove test obstruction")
	Session.clear_selection()

func test_consumption_retry() -> void:
	var state := make_state()
	state.growth = state.initial_growth()
	var unit_id := ""
	var remaining_id := ""
	check(state.add_reward({"id":"base.map_reward.stack_test","item_id":PILL,"quantity":1}).is_empty(), "grant a second healing pill")
	for entry: Dictionary in state.storage.entries():
		if entry.item_id == PILL:
			unit_id = entry.units[0].id
			remaining_id = entry.units[1].id
			check(state.place(state.drag_data("storage", entry.instance_id, 2), Vector2i.ZERO), "place two healing pills in one cell")
			break
	check(not unit_id.is_empty(), "consumable exists")
	var path := directory + "consumption.json"
	check(MapLoadoutStore.save(state, path).is_empty(), "consumption fixture committed")
	var game := GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = path
	root.add_child(game)
	game.set_process(false)
	check(game.startup_error.is_empty(), "consumption manager ready")
	game.start_battle()
	game.party[0].hp -= 20
	var before := game._durable_snapshot.duplicate(true)
	var disk_hash := FileAccess.get_sha256(path)
	var blocker := path + ".tmp"
	check(DirAccess.make_dir_absolute(blocker) == OK, "block real save destination")
	game.set_speed(1.0)
	game._process(0.5)
	var live := game.party[0].inventory.get_instance(unit_id)
	check(live.get("units", []).size() == 1 and live.units[0].id == remaining_id, "one unit remains under the running stack's timer")
	check(not game._pending_consumption.is_empty() and game.simulation.clock.paused and not game.consumption_save_error.is_empty(), "failed save latches pause and pending snapshot")
	check(game._durable_snapshot == before and FileAccess.get_sha256(path) == disk_hash, "failed save preserves committed state")
	var at := game.simulation.state.time_usec
	var hp := game.party[0].hp
	var pending := game._pending_consumption.duplicate(true)
	game.toggle_pause()
	game.play_normal()
	game.restart()
	game.start_battle()
	check(game.simulation.clock.paused and game._pending_consumption == pending, "all resume/start entries remain blocked while retry fails")
	check(not game.can_edit_inventory() and not game.request_retreat(), "inventory and retreat cannot bypass pending save")
	game._process(20)
	check(game.simulation.state.time_usec == at and game.party[0].hp == hp, "blocked simulation does not advance or replay effect")
	check(DirAccess.remove_absolute(blocker) == OK, "restore write access")
	game.toggle_pause()
	check(not game.simulation.clock.paused and game._pending_consumption.is_empty() and game.consumption_save_error.is_empty(), "successful retry releases pause")
	check(game.simulation.state.time_usec == at and game.party[0].hp == hp, "retry does not replay consumed pill")
	var saved := Files.read(path)
	check(saved.owned_units.size() == before.owned_units.size()-1 and not saved.owned_units.has(unit_id), "one and only one unit removed durably")
	check(saved.placements.all(func(row: Dictionary): return unit_id not in row.unit_ids), "consumed placement removed durably")
	check(saved.placements.any(func(row: Dictionary): return row.instance_id == remaining_id and row.unit_ids == [remaining_id]), "saved stack is keyed by its surviving unit")
	var reloaded := make_state()
	check(MapLoadoutStore.load_into(reloaded, path).is_empty() and reloaded.inventory.item_at(Vector2i.ZERO) == remaining_id, "a fresh load restores the remaining pill")
	var committed := FileAccess.get_sha256(path)
	check(game.persist_consumption() and FileAccess.get_sha256(path) == committed, "repeat commit is idempotent")
	game.toggle_pause()
	check(game.simulation.clock.paused, "ordinary pause still works")
	game.toggle_pause()
	game._process(0.5)
	check(not game.simulation.clock.paused and game.simulation.state.time_usec > at, "ordinary resume still advances")
	game.restart()
	check(game.record_book_acquired("base.cultivation_book.metal_04"), "preparation knowledge saves after a running stack has changed head")
	check(Files.read(path).placements == saved.placements, "knowledge save preserves the surviving unit")
	game.free()

func test_preparation_and_finished_save_order() -> void:
	var state := make_state()
	state.growth = CultivationGrowth.initial(2)
	state.is_test_save = true # Exercise the test-only stage grant after a blocked save.
	state.growth.experience = 50
	state.spirit_stones = 50
	var book := "base.cultivation_book.metal_04"
	for stage in [1, 2]:
		check(state.knowledge.record_achievement(state.registry.library, book, stage, 2), "prepare achieved stages")
	var path := directory + "save-order.json"
	check(MapLoadoutStore.save(state, path).is_empty(), "write preparation fixture")
	var game := GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = path
	root.add_child(game)
	game.set_process(false)
	var unit_id := "owned." + PILL + ".0"
	var blocker := path + ".tmp"
	var old_hash := FileAccess.get_sha256(path)
	check(DirAccess.make_dir_absolute(blocker) == OK, "block layout save")
	check(game.equip(unit_id, 0, Vector2i.ZERO) and not game._pending_consumption.is_empty(), "placement is live and waiting to save")
	check(DirAccess.remove_absolute(blocker) == OK, "restore writes before knowledge command")
	var learning := game.party[0].knowledge.snapshot()
	check(not game.choose_cultivation_branch(book, 2, "剑锋"), "branch cannot overtake pending layout")
	check(not game.record_cultivation_achievement(book, 3), "stage cannot overtake pending layout")
	var other_book := "base.cultivation_book.water_01"
	check(game.registry.library.books.has(other_book) and not game.record_book_acquired(other_book), "book acquisition cannot overtake pending layout")
	check(game.party[0].knowledge.snapshot() == learning and FileAccess.get_sha256(path) == old_hash, "blocked commands change neither knowledge nor disk")
	check(game.persist_consumption(), "retry layout before recording knowledge")
	check(game.choose_cultivation_branch(book, 2, "剑锋") and game.record_cultivation_achievement(book, 3), "knowledge commands succeed after commit")
	var saved := Files.read(path)
	check(saved.placements.any(func(row: Dictionary): return unit_id in row.unit_ids), "knowledge save retains new placement")
	check(saved.learning.learned[book].branches.get("2") == "剑锋" and saved.learning.learned[book].level == 3, "layout and subsequent knowledge are durable together")
	check(saved.growth.experience == 0 and saved.spirit_stones == 0, "preparation respects the same enhancement costs")
	check(DirAccess.make_dir_absolute(blocker) == OK and game.move_item(0, unit_id, Vector2i(1, 0)), "hold a second preparation edit")
	check(not game._pending_consumption.is_empty() and DirAccess.remove_absolute(blocker) == OK, "unblock the pending placement immediately before start")
	game.start_battle()
	var started_layout: Array = Files.read(path).placements
	check(game._pending_consumption.is_empty() and started_layout.any(func(row: Dictionary): return row.instance_id == unit_id and Vector2i(int(row.cell[0]), int(row.cell[1])) == Vector2i(1, 0)), "start committed the moved placement")
	game._process(0.5)
	check(game.simulation.state.phase == GameState.Phase.BATTLE and not game.simulation.clock.paused and game.simulation.state.time_usec > 0, "start itself retries and advances simulation time")
	game.free()

	# One advance delivers both the real 8.5s pill use and the 9s trial deadline.
	game = GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = path
	root.add_child(game)
	game.set_process(false)
	game.simulation.time_limit_usec = 9_000_000
	game.set_speed(1.0)
	game.start_battle()
	game.party[0].hp -= 20
	check(DirAccess.make_dir_absolute(blocker) == OK, "block final consumption save")
	game._process(9.0)
	check(game.simulation.state.finish_reason == "timeout" and not game._pending_consumption.is_empty() and game.party[0].inventory.get_instance(unit_id).is_empty(), "one batch finishes with an uncommitted consumed pill")
	var exits: Array[int] = []
	game.battle_exit_requested.connect(func(): exits.append(game.simulation.state.time_usec))
	game.request_battle_exit()
	check(exits.is_empty() and Files.read(path).owned_units.has(unit_id), "no exit signal while final consumption is unsaved")
	check(DirAccess.remove_absolute(blocker) == OK, "restore writes before exit retry")
	game.request_battle_exit()
	saved = Files.read(path)
	check(exits.size() == 1 and not saved.owned_units.has(unit_id) and saved.learning.learned[book].level == 3, "exit retries and commits the final consumption with knowledge intact")
	game.free()

func test_enemy_catalog() -> void:
	var production := ContentRegistry.new()
	check(production.load_base_content(), "production enemy catalog loads")
	for sample: ContentRegistry in [LegacyCombatFixture.SampleRegistry.new(), LegacyCombatFixture.registry()]:
		check(sample.load_base_content(), "test catalog loads")
		var ids := sample.enemy_ids()
		check(ids.size() == production.enemy_ids().size() and ids.all(production.has_enemy), "tests share only production enemies")
		var result := MapLoadoutStore.create_state(sample, sample.get_board("base.board.bag"))
		check(result.error.is_empty(), "fixture inventory accepts all enemies: " + result.error)
	# A missing rule must still block startup. Only this process sees the temporary gap.
	var rules: Dictionary = MapLoadoutState.Achievements.catalog().enemy_rules
	for id: String in production.enemy_ids():
		check(rules.has(id), "registered rule " + id)
		if not rules.has(id): continue
		var rule: Dictionary = rules[id]
		rules.erase(id)
		var error := MapLoadoutState.Achievements.registry_error(production)
		rules[id] = rule
		check(error.contains(id), "missing achievement rule rejected: " + id)

func run() -> void:
	test_enemy_catalog()
	create_timer(45).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory + "auto.json"
	Session.index_path = directory + "session.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	AudioServer.set_bus_mute(0, true)
	check(registry.load_base_content(), "base registry loads")
	test_rules()
	test_growth()
	test_legacy_learning()
	test_restore_isolation()
	test_backup_sources()
	test_key_equipment_restore()
	test_sessions()
	test_consumption_retry()
	test_preparation_and_finished_save_order()
	Meta.stop()
	Session.clear_selection()
	Files.write(directory + "validation.json", {"checks":checks, "failures":failures})
	print("FRAMEWORK BOUNDARIES: %d checks, %d failures; %s" % [checks, failures.size(), directory])
	quit(0 if failures.is_empty() else 1)
