extends SceneTree

const HOME := "base.warehouse.qingshizhen.home"
const SWORD := "base.map_item.qingshi_short_sword"
const Transfer := preload("res://scripts/map/map_warehouse_transfer.gd")
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func fixture(source: MapLoadoutState, count: int, exclude: Array = []) -> MapLoadoutState:
	var state: MapLoadoutState = MapLoadoutStore.candidate(source).state
	state.storage_capacity_rules = state.storage_capacity_rules.duplicate()
	state.storage_capacity_rules.test_capacity_override = 0
	var next := state.snapshot()
	next.board_id = "base.board.bag"
	next.placements = []
	next.formations = []
	next.owned_units = {}
	next.warehouses = {}
	next.bag_capacity = 100
	next.spirit_stones = 10000
	# These command fixtures require both boards and a duplicate incoming weapon;
	# do not rely on their accidental position in an ever-growing sorted catalog.
	var required: Array = ["base.map_item.bag_board", "base.map_item.qinglan_board_1", "base.map_item.t01_0002"].filter(func(id: String): return id not in exclude)
	var ids := state.records.keys()
	ids.sort()
	for id: String in ids:
		if id in exclude or id in required: continue
		if not MapLoadoutState.counts_toward_bag_capacity(state.registry.get_item(id)): continue
		next.owned_units["capacity."+id] = id
		if next.owned_units.size() == count - required.size(): break
	for id: String in required: next.owned_units["capacity."+id] = id
	check(state.restore(next).is_empty(), "isolated fixture hydration")
	return state

func test_quest_capacity(source: MapLoadoutState) -> void:
	var state := fixture(source,100,["base.map_item.training_guide_stone",SWORD])
	var quest_ids := ["base.map_item.yesongnian_letter", "base.map_item.broken_mirror", "base.book.yinqijue", "base.map_item.warm_jade", "base.map_item.ancient_tree_leaf", "base.map_item.fishing_net", "base.map_item.toolkit"]
	for item_id: String in quest_ids:
		var reward := {"id":"base.map_reward.capacity_quest_"+str(quest_ids.find(item_id)),"item_id":item_id,"quantity":3}
		check(MapLoadoutStore.claim_reward(state,reward,"").is_empty(),"full bag accepts quest reward "+item_id)
		check(state.storage_used_slots()==100 and not state.storage_over_capacity(),"quest stack consumes no capacity "+item_id)
		check(state.storage_records().any(func(record: Dictionary): return record.id==item_id and record.quantity==3),"quest items remain visible "+item_id)
	var letter: String = quest_ids[0]
	check(not Transfer.execute(state,HOME,letter,false,"").is_empty(),"key stack deposit blocked")
	var legacy := state.snapshot()
	if not legacy.has("warehouses"): legacy.warehouses = {}
	legacy.warehouses[HOME] = {}
	for unit_id: String in legacy.owned_units:
		if legacy.owned_units[unit_id] == letter: legacy.warehouses[HOME][unit_id] = letter
	check(state.restore(legacy).is_empty(), "legacy warehouse keys remain recoverable")
	var preview := Transfer.preview(state,HOME,letter,true)
	check(preview.projected==100 and not preview.blocked and preview.sufficient,"quest withdrawal preview consumes no capacity")
	check(Transfer.execute(state,HOME,letter,true,"").is_empty() and state.storage_used_slots()==100,"full bag accepts quest withdrawal")
	check(MapLoadoutStore.save(state,"res://artifacts/capacity-quest-items.json").is_empty(),"quest fixture saved")
	check(MapLoadoutStore.load_into(state,"res://artifacts/capacity-quest-items.json").is_empty() and state.storage_used_slots()==100,"saved quest items retain capacity exemption")
	var before := state.snapshot()
	var ordinary := {"id":"base.map_reward.capacity_ordinary_control","item_id":SWORD,"quantity":1}
	check(MapLoadoutStore.claim_reward(state,ordinary,"").is_empty() and state.storage_used_slots()==101 and state.has_reward(ordinary.id),"ordinary reward enters an overfull bag")
	check(state.restore(before).is_empty(),"restore fixture for guide protection")
	var next := state.snapshot()
	next.growth=CultivationGrowth.initial(0)
	next.learning=CultivationKnowledge.new().snapshot()
	next.owned_units["capacity.quest.guide"]="base.map_item.training_guide_stone"
	var error := state.restore(next)
	check(error.is_empty(),"mortal guide fixture restores "+error)
	check(state.storage_used_slots()==100,"mortal quest guide consumes no capacity "+str(state.storage_used_slots()))
	next=state.snapshot()
	next.growth=CultivationGrowth.initial(1)
	error=state.restore(next)
	check(error.is_empty(),"unlocked guide fixture restores "+error)
	check(not state.records["base.map_item.training_guide_stone"].key_item and MapLoadoutState.counts_toward_bag_capacity(state.registry.get_item("base.map_item.training_guide_stone")) and state.storage_over_capacity(),"unlocked ordinary guide consumes capacity")

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(2560,1440)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	check(map.startup_error.is_empty(), "map starts with new capacity rules")
	var source: MapLoadoutState = map.loadout
	if OS.get_environment("QUEST_CAPACITY_ONLY")=="1":
		test_quest_capacity(source)
		for script_path: String in ["old_bench_quest_tests", "fishing_net_quest_tests", "deer_rest_quest_tests", "river_clinic_tests"]:
			check(load("res://tests/"+script_path+".gd")!=null,"updated task expectations parse "+script_path)
		map.queue_free()
		for index in 8: await process_frame
		print("QUEST CAPACITY: %d checks, %d failures; isolated state" % [checks,failures])
		quit(1 if failures else 0)
		return
	check(source.storage_capacity_limit()==40, "configured default capacity is 40; remaining fixtures test expanded 100")
	test_quest_capacity(source)
	var state := fixture(source,100,[SWORD])
	check(not state.storage_over_capacity(), "100 is not overcapacity")
	var next := state.snapshot()
	next.owned_units["warehouse.sword"] = SWORD
	next.warehouses = {HOME:{"warehouse.sword":SWORD}}
	check(state.restore(next).is_empty(), "warehouse fixture")
	var before := state.snapshot()
	check(not Transfer.preview(state,HOME,SWORD,true).blocked, "withdraw preview allows a new bag kind")
	check(Transfer.execute(state,HOME,SWORD,true,"").is_empty() and state.storage_used_slots()==101 and state.snapshot().owned_units==before.owned_units, "withdraw a new kind into a full bag")
	check(state.restore(before).is_empty() and Transfer.execute(state,HOME,"",true,"",true).is_empty() and state.storage_used_slots()==101, "bulk withdrawal allows overflow")
	check(state.restore(before).is_empty(), "restore full purchase fixture")
	var shop := MapShop.new()
	check(shop.load_catalog("res://data/shops/qingshizhen_shop.json",state).is_empty(), "shop loads")
	state.shop_stocks[shop.definition.id]={"month":MapShop.Stock.month(state.calendar),"items":[SWORD],"sold":[],"material_purchases":{}}
	var purchase_path := "user://full-bag-purchase.json"
	check(shop.purchase(state,SWORD,1,purchase_path).is_empty(), "new kind purchased at capacity")
	check(MapLoadoutStore.load_into(state,purchase_path).is_empty() and state.storage_used_slots()==101 and state.carried_owned().values().count(SWORD)==1, "purchased unit survives reload in the bag")
	check(state.purchase_serial==int(before.purchase_serial)+1 and state.spirit_stones==int(before.spirit_stones)-shop.buy_unit_price(SWORD) and shop.available_quantity(state,SWORD)==0, "one payment, one transaction and one stock deduction")
	check(state.restore(before).is_empty(), "reset for warehouse undo")
	var existing: String = state.storage.entries()[0].item_id
	next = state.snapshot()
	next.owned_units["warehouse.same"] = existing
	next.warehouses[HOME]["warehouse.same"] = existing
	check(state.restore(next).is_empty(), "same-kind warehouse fixture")
	check(Transfer.execute(state,HOME,existing,true,"",false,1).is_empty(), "existing kind stacks at capacity")
	check(state.storage_used_slots()==100, "stack counts only once")
	var result := Transfer.perform(state,HOME,existing,false,"")
	check(result.error.is_empty() and state.storage_used_slots()==99, "deposit frees one kind")
	check(Transfer.execute(state,HOME,SWORD,true,"").is_empty() and state.storage_used_slots()==100, "withdraw into freed slot")
	before = state.snapshot()
	check(Transfer.undo_error(state,result.receipt).is_empty() and Transfer.undo(state,result.receipt,"").is_empty(), "undo returns a kind even above the limit")
	check(state.storage_used_slots()==101 and state.snapshot().owned_units==before.owned_units, "undo preserves exact ownership")
	state = fixture(source,105)
	var owned: Dictionary = state.snapshot().owned_units.duplicate()
	for index in 5:
		var item: String = state.storage.entries()[0].item_id
		check(Transfer.execute(state,HOME,item,false,"").is_empty(), "legacy overflow can be deposited")
	check(state.storage_used_slots()==100 and state.snapshot().owned_units==owned, "legacy cleanup loses no units")
	check(MapLoadoutStore.save(state,"res://artifacts/capacity-isolated.json").is_empty(), "save organized state")
	var reloaded: MapLoadoutState = MapLoadoutStore.candidate(source).state
	check(MapLoadoutStore.load_into(reloaded,"res://artifacts/capacity-isolated.json").is_empty(), "reload organized state")
	check(Transfer.execute(reloaded,HOME,"",true,"",true).is_empty() and reloaded.storage_used_slots()==105 and reloaded.snapshot().owned_units==owned, "withdraw all after reload preserves every unit")

	# Returning a fully equipped kind raises the bag count, including during swaps.
	state = fixture(source,100,[SWORD])
	check(state.save_formation("空阵型",state.formation_icons[0],"",false,false).is_empty(), "empty formation")
	var empty_id: String = state.formations[0].id
	next = state.snapshot()
	next.owned_units["equipped.sword"] = SWORD
	next.placements = [{"instance_id":"equipped.sword","item_id":SWORD,"unit_ids":["equipped.sword"],"cell":[0,0]}]
	check(state.restore(next).is_empty(), "equipped fixture")
	before = state.snapshot()
	check(state.take_back(state.drag_data("board","equipped.sword")) and state.storage_used_slots()==101 and state.snapshot().owned_units==before.owned_units, "unequip can overfill without losing the sword")
	check(state.restore(before).is_empty() and state.apply_formation(empty_id).is_empty() and state.storage_used_slots()==101, "applying an empty formation can overfill")
	check(state.restore(before).is_empty(), "restore equipped fixture")
	var knife := "base.map_item.t01_0002"
	next = state.snapshot()
	next.owned_units["extra.knife"] = knife
	check(state.restore(next).is_empty(), "swap stack fixture")
	var knife_entry: Dictionary = state.storage.entries().filter(func(row: Dictionary): return row.item_id==knife)[0]
	before = state.snapshot()
	check(state.place(state.drag_data("storage",knife_entry.instance_id),Vector2i.ZERO) and state.storage_used_slots()==101 and state.snapshot().owned_units==before.owned_units, "swap returns displaced sword even with spare knives in the bag")
	check(state.restore(before).is_empty() and state.select_board("base.map_item.qinglan_board_1").is_empty(), "larger board retains layout")
	check(state.place(state.drag_data("board","equipped.sword"),Vector2i(3,0)), "place sword beyond small board")
	before = state.snapshot()
	check(state.select_board("base.map_item.bag_board").is_empty() and state.storage_used_slots()==101 and state.snapshot().owned_units==before.owned_units, "smaller board returns overflow to bag")
	check(state.restore(before).is_empty(), "restore battle preparation fixture")
	var battle_path := "res://artifacts/capacity-battle.json"
	check(MapLoadoutStore.save(state,battle_path).is_empty(), "isolated battle fixture saved")
	var game := GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = battle_path
	root.add_child(game)
	game.set_process(false)
	check(game.startup_error.is_empty(), "battle manager starts")
	check(game.can_unequip(0,"equipped.sword") and game.unequip(0,"equipped.sword"), "battle unequip into full bag")
	check(game.equip("equipped.sword",0,Vector2i(3,0)), "return same sword to board")
	check(game.equip(knife_entry.instance_id,0,Vector2i(3,0)) and game.storage.quantities_by_item().get(SWORD,0)==1, "battle swap returns sword while retaining other knife")
	check(game.change_board("capacity.base.map_item.bag_board") and game.party[0].board.id=="base.board.bag", "battle board change returns displaced equipment")
	game.queue_free()
	await process_frame

	# Victory drops also enter the bag immediately; the loaded map disables running.
	var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshihewan_cliff_encounter.json"))
	var enemy := source.registry.get_enemy(event.enemy_id)
	var loot_ids: Array = []
	var rolls: Array = []
	for row: Dictionary in enemy.loot: loot_ids.append(row.item_id); rolls.append(0.0)
	state = fixture(source,100,loot_ids)
	var loot := BattleLoot.candidate(state,enemy,"capacity.battle",rolls)
	check(loot.error.is_empty() and not loot.drops.is_empty(), "victory prepares all earned drops")
	check(state.restore(loot.snapshot).is_empty() and state.storage_over_capacity(), "victory can exceed capacity without losing loot")
	var count: int = state.snapshot().owned_units.size()
	var retry := BattleLoot.candidate(state,enemy,"capacity.battle",rolls)
	check(retry.snapshot.owned_units.size()==count, "victory retry never duplicates loot")
	var before_victory := fixture(source,100,loot_ids)
	check(MapLoadoutStore.save(before_victory,battle_path).is_empty(), "full bag victory fixture")
	game = GameManager.new()
	game.use_saved_loadout = true
	game.enemy_id = enemy.id
	game.loadout_save_path = battle_path
	root.add_child(game)
	game.set_process(false)
	check(game.startup_error.is_empty(), "full bag battle starts")
	game.start_battle()
	game.simulation._finish("victory", 0)
	var flow = load("res://scripts/map/map_battle_return.gd").new()
	flow.manager = game
	flow._loot_rolls = rolls
	flow.event_id = event.id
	flow.point_id = event.point_id
	flow.save_path = battle_path
	var event_registry := MapEventRegistry.new()
	check(event_registry.configure([event], [event.point_id]).is_empty(), "full bag victory uses registered boar encounter")
	flow.events = MapEventState.new(event_registry,{}, {})
	check(flow._award_victory().is_empty(), "full bag victory completes without blocking result")
	check(game.loot_summary.contains("只能行走"), "victory explains overloaded movement")
	check(game._durable_snapshot.encounter_cooldowns.has(flow.event_id), "victory still records respawn deadline")
	var earned: Dictionary = game._durable_snapshot.owned_units.duplicate()
	check(game.persist_consumption() and game._durable_snapshot.owned_units==earned, "return persistence retains overflow loot")
	flow.free()
	game.queue_free()
	await process_frame
	check(map.loadout.restore(state.snapshot()).is_empty(), "map accepts overfull battle return")
	check(not map.travel.running_allowed, "loaded overfull bag disables map running")
	# Follow a multi-edge path so the same journey normally qualifies for running.
	map.travel.exploration_enabled = false
	for target: String in map.travel.node_positions:
		if map.travel.shortest_path(map.travel.current_node_id,target).size()>1:
			map.travel.request_destination(target)
			break
	var start_position: Vector2 = map.travel.map_position
	map.travel.advance(0.025)
	check(map.travel.mode=="walk" and map.travel.map_position!=start_position,"overloaded player can keep walking on a long route")
	for row: String in loot_ids: map.loadout.transfer_warehouse(HOME,row,false)
	check(map.loadout.storage_used_slots()==100 and map.travel.running_allowed and map.travel.mode=="run", "organizing to exactly 100 restores running on the same route")
	map.inventory_screen.set_warehouse(HOME)
	map.inventory_screen.show()
	for index in 8: await process_frame
	var ui: MapInventoryScreen = map.inventory_screen
	check(ui.storage_capacity.displayed_capacity()==Vector2i(100,100), "bag shows actual count and limit")
	check(ui.warehouse_pane.storage_capacity.displayed_capacity()==Vector2i(loot_ids.size(),100), "warehouse shows actual count")
	ui.catalog.set_filter("search","不存在的物品")
	for index in 4: await process_frame
	check(ui.storage_capacity.displayed_capacity()==Vector2i(100,100), "filter does not affect occupancy")
	ui.catalog.set_filter("search","")
	if DisplayServer.get_name() != "headless":
		for index in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/storage-capacity-actual.png")
	map.queue_free()
	for index in 8: await process_frame
	print("STORAGE CAPACITY: %d checks, %d failures; isolated state" % [checks,failures])
	quit(1 if failures else 0)
