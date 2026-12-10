extends "res://tests/storage_capacity_limits_tests.gd"

func settle() -> void:
	for i in 8: await process_frame

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	current_scene = map
	await settle()
	check(map.startup_error.is_empty(), "isolated actual map starts")
	if DisplayServer.get_name() == "headless":
		capacity_checks(map.loadout)
		check_spell_warehouse_capacity(map.loadout)
	else:
		for resolution in [Vector2i(1920,1080), Vector2i(2560,1440)]:
			root.size = resolution
			var ui: MapInventoryScreen = map.inventory_screen
			ui.set_warehouse("")
			ui.show()
			await settle()
			var expected := ui.return_button.get_global_rect()
			var local_position := ui.return_button.position
			await capture("bag", resolution.x)
			ui.set_warehouse(HOME)
			await settle()
			check(ui.return_button.position.distance_to(local_position) < 0.1, "warehouse local footer equals bag")
			check(ui.return_button.get_global_rect().position.distance_to(expected.position) < 0.1, "warehouse screen footer equals bag")
			await capture("warehouse", resolution.x)
			ui.hide()
			map._ensure_task_view()
			map.task_screen.show()
			await settle()
			var task = map.task_screen
			check(absf(task.return_button.position.y - local_position.y) < 0.1, "task footer height equals bag")
			check(absf(task.return_button.get_global_rect().position.y - expected.position.y) < 0.1, "task screen footer height equals bag")
			check(absf(task.return_button.get_rect().get_center().x - task.left_panel.size.x * 0.5) < 0.1, "task button centered in its own wider sidebar")
			check(task.return_button.get_global_rect().size.distance_to(expected.size) < 0.1, "task button size retained")
			await capture("task", resolution.x)
			map.task_screen.hide()
	map.queue_free()
	await settle()
	print("STORAGE DEFAULTS / SIDEBAR: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func capture(label: String, width: int) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://artifacts/sidebar-%s-%d.png" % [label,width])

func capacity_checks(source: MapLoadoutState) -> void:
	check(source.storage_capacity_limit() == 40, "bag default and legacy test override now 40")
	check(JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json")).bag_capacity == 40, "formal new game capacity 40")
	var fresh_registry := ContentRegistry.new()
	check(fresh_registry.load_base_content(), "fresh formal creation registry")
	var created := preload("res://scripts/entry/new_game_state.gd").create({"full_name":"陈玉", "surname":"陈", "given_name":"玉", "gender":"male", "root_selection":{"elements":["wood"]}}, fresh_registry)
	check(created.error.is_empty() and created.state.storage_capacity_limit() == 40 and not created.state.is_test_save, "actual formal character factory starts at 40: " + str(created.error))
	check(source.warehouse_capacity_limit(HOME) == 100, "home capacity 100")
	check(source.warehouse_capacity_limit("base.warehouse.qinglanzong.home") == 100, "sect residence capacity 100")
	var state := fixture(source, 50, [SWORD])
	check(state.set_bag_capacity(50).is_empty(), "50 kinds fit exactly")
	var raw := state.snapshot()
	raw.owned_units["warehouse.sword"] = SWORD
	raw.warehouses = {HOME:{"warehouse.sword":SWORD}}
	check(state.restore(raw).is_empty(), "warehouse boundary fixture")
	var before := state.snapshot()
	var preview := Transfer.preview(state,HOME,SWORD,true)
	check(not preview.blocked and preview.projected==51,"withdraw preview allows a 51st bag kind")
	check(Transfer.execute(state,HOME,SWORD,true,"").is_empty() and state.storage_used_slots()==51 and state.storage_blocks_running(),"51st bag kind enters real inventory and blocks running")
	check(state.set_bag_capacity(100).is_empty(), "future expansion to 100 supported")
	check(state.restore(state.snapshot()).is_empty() and state.storage_capacity_limit() == 100, "expanded capacity survives reload")
	var legacy := state.snapshot()
	legacy.erase("bag_capacity_version")
	check(state.restore(legacy).is_empty() and state.storage_capacity_limit() == 40, "old default 100 migrates once to 40")
	check(state.snapshot().owned_units == before.owned_units, "migration retains all owned units")
	state = fixture(source, 102)
	raw = state.snapshot()
	raw.bag_capacity = 50
	raw.warehouses = {HOME:{}}
	var ids: Array = raw.owned_units.keys()
	for i in 100: raw.warehouses[HOME][ids[i]] = raw.owned_units[ids[i]]
	check(state.restore(raw).is_empty(), "100 warehouse kinds fixture")
	var extra: String = raw.owned_units[ids[100]]
	before = state.snapshot()
	check(not Transfer.execute(state,HOME,extra,false,"").is_empty(), "101st warehouse kind rejected")
	check(state.snapshot() == before and Transfer.preview(state,HOME,extra,false).blocked, "warehouse rejection atomic and preview agrees")
	check(not Transfer.execute(state,HOME,"",false,"",true).is_empty(), "bulk deposit cannot bypass limit")
	var existing: String = raw.owned_units[ids[0]]
	raw.owned_units["same.kind"] = existing
	check(state.restore(raw).is_empty(), "stack fixture")
	check(Transfer.execute(state,HOME,existing,false,"").is_empty(), "same-kind stack accepted at 100")
	check(MapLoadoutState.warehouse_used_slots(state.warehouses[HOME]) == 100, "stack counts once")
	var removal := Transfer.perform(state,HOME,existing,true,"")
	check(removal.error.is_empty(), "withdraw frees warehouse slot")
	check(Transfer.execute(state,HOME,extra,false,"").is_empty(), "new kind fills freed slot")
	before = state.snapshot()
	check(not Transfer.undo_error(state,removal.receipt).is_empty(), "undo preview prevents 101st warehouse kind")
	check(not Transfer.undo(state,removal.receipt,"").is_empty() and state.snapshot() == before, "undo cannot bypass capacity")
	state = fixture(source, 105)
	legacy = state.snapshot()
	legacy.erase("bag_capacity_version")
	check(state.restore(legacy).is_empty() and state.storage_used_slots() == 105 and state.storage_capacity_limit() == 40, "legacy overfull bag loads without item loss")
	legacy.warehouses = {HOME:legacy.owned_units.duplicate()}
	check(state.restore(legacy).is_empty() and MapLoadoutState.warehouse_used_slots(state.warehouses[HOME]) == 105, "legacy overfull warehouse loads without loss")
	check(state.restore(state.snapshot(), true).is_empty(), "unchanged overfull state allowed")

func check_spell_warehouse_capacity(source: MapLoadoutState) -> void:
	const SPELL := "base.spell.fire_01"
	const LETTER := "base.map_item.yesongnian_letter"
	var state: MapLoadoutState = MapLoadoutStore.candidate(source).state
	var raw := state.snapshot()
	raw.board_id = "base.board.bag"
	raw.placements = []
	raw.unit_enhancements = {}
	raw.owned_units = {"bag": "base.map_item.bag_board", "sword": SWORD}
	# The legacy letter occupies one kind. Leave exactly one free slot.
	var stored := {"old.letter": LETTER}
	for id: String in state.records:
		if id in [SWORD, raw.owned_units.bag] or not MapLoadoutState.counts_toward_bag_capacity(state.registry.get_item(id)): continue
		stored["store." + id] = id
		if stored.size() == 99: break
	raw.warehouses = {HOME: stored}
	raw.owned_units.merge(stored)
	raw.growth = CultivationGrowth.initial(1)
	var learning := CultivationKnowledge.new()
	check(learning.record_achievement(state.registry.library, state.registry.library.spells[SPELL].book_id, 1, 1), "learn the first fire spell")
	raw.learning = learning.snapshot()
	check(state.restore(raw).is_empty(), "restore 99 warehouse kinds including a legacy key")
	var bag_slots := state.storage_used_slots()
	state.sync_learned_spells()
	var spell_unit := "learned." + SPELL
	check(state.carried_owned().get(spell_unit) == SPELL and state.storage_used_slots() == bag_slots, "learning grants a loose spell without using a bag slot")
	var info := Transfer.preview(state, HOME, spell_unit, false)
	check(info.used == 99 and info.projected == 100 and not info.blocked, "new spell uses the last warehouse slot")
	var before := state.snapshot()
	check(not Transfer.execute(state,HOME,"",false,"",true).is_empty() and state.snapshot() == before, "two new kinds cannot enter one free slot in bulk")
	check(Transfer.execute(state,HOME,"sword",false,"").is_empty(), "fill the last warehouse slot with the sword")
	var full := state.snapshot()
	check(Transfer.preview(state,HOME,spell_unit,false).blocked and not Transfer.execute(state,HOME,spell_unit,false,"").is_empty() and state.snapshot() == full, "a bag-exempt spell cannot enter a full warehouse as a new kind")
	check(Transfer.execute(state,HOME,"sword",true,"").is_empty(), "withdraw the sword to free one slot for the spell")
	check(Transfer.execute(state,HOME,spell_unit,false,"").is_empty() and state.warehouses[HOME].get(spell_unit) == SPELL, "single spell enters the last warehouse slot")
	state.sync_learned_spells()
	check(not state.carried_owned().has(spell_unit) and Transfer.preview(state, HOME, SWORD, false).blocked, "stored spell remains unique and warehouse is full")
	check(Transfer.execute(state,HOME,"old.letter",true,"").is_empty() and state.storage_used_slots() == bag_slots, "withdrawing a legacy key frees one warehouse slot and uses no bag slot")
	check(Transfer.execute(state,HOME,spell_unit,true,"").is_empty() and state.storage_used_slots() == bag_slots, "withdrawing a spell is bag-exempt")
	check(Transfer.execute(state,HOME,"",false,"",true).is_empty() and state.warehouses[HOME].get(spell_unit) == SPELL and state.warehouses[HOME].get("sword") == SWORD and state.carried_owned() == {"bag":raw.owned_units.bag, "old.letter":LETTER}, "bulk includes spells, retains keys and active board, and stops at 100")
