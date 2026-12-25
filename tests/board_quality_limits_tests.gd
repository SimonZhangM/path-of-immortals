extends SceneTree

var registry := ContentRegistry.new()
var checks := 0
var failures := 0
const P := "base.map_item."
const BAG := "base.board.bag"
const SWORD := P + "t01_0028"
const GOOD := P + "talisman_bifengfu"

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void: run.call_deferred()

func run() -> void:
	create_timer(30).timeout.connect(func(): quit(2))
	check(registry.load_base_content(), "content")
	var created := MapLoadoutStore.create_state(registry,registry.get_board(BAG))
	check(created.error.is_empty(), "catalog: " + created.error)
	if failures: quit(1); return
	var state: MapLoadoutState = created.state
	registry = state.registry
	check_limits()
	check_placement(state)
	check_switch_and_restore(state)
	check_test_board_access(state)
	print("BOARD QUALITY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check_limits() -> void:
	# Use one-cell fixtures even for grades with no published player gear yet.
	var records: Array[Dictionary] = []
	for grade: String in MapItemQuality.QUALITIES:
		var raw := registry.get_item(P+"t01_0002").raw_data.duplicate(true)
		raw.id = "fixture." + grade
		raw.quality = grade
		records.append(raw)
	var content := registry.with_item_overrides(records)
	var caps := [4,6,8,10,12,15,18]
	for i in caps.size():
		var board := content.get_board(BAG if i == 0 else "base.board.qinglan_%d" % i)
		var bag := InventoryState.for_board(content,board)
		var grade := maxi(1,i)
		check(board.quality_level == grade and bag.max_item_level == grade+1 and bag.higher_cell_limit == caps[i],board.id)
		if grade+1 < records.size():
			check(not bag.add_item("too high",records[grade+1].id,Vector2i.ZERO), "grade ceiling even on empty board")
		for n in int(caps[i]):
			check(bag.add_item("piece%d" % n,records[grade].id,Vector2i(n % bag.grid_size.x, n / bag.grid_size.x)), "within quota")
		var cell := bag.grid_size - Vector2i.ONE
		check(not bag.add_item("full",records[grade].id,cell) and bag.higher_cells_used()==caps[i],"next cell rejected")
		check(bag.add_item("normal",records[grade-1].id,cell),"same grade still allowed")
	var special := BoardLayout.plain()
	var rules := {"max_grade_steps":1,"higher_cell_ratio":0.5}
	check(not special.configure_quality({"quality":"下品","equipment_limits":{"higher_cells":17}},rules),"invalid special board")
	check(special.configure_quality({"quality":"下品","equipment_limits":{"max_quality":"良品","higher_cells":3}},rules),"valid special board")
	var boosted := InventoryState.for_board(content,special,1,2)
	check(boosted.max_item_level==4 and boosted.higher_cell_limit==5 and special.higher_cell_limit==3 and special.max_item_level==3, "instance modifiers stay local")

func check_placement(state: MapLoadoutState) -> void:
	var bag := InventoryState.for_board(registry,registry.get_board(BAG))
	check(bag.add_item("spell","base.spell.metal_01",Vector2i.ZERO) and bag.higher_cells_used()==1, "spell card uses grade quota")
	check(not bag.add_item("higher spell","base.spell.metal_02",Vector2i.ONE), "spell above board ceiling")
	bag.take("spell")
	check(bag.add_item("a",SWORD,Vector2i.ZERO) and bag.add_item("b",SWORD,Vector2i(1,0)), "two swords occupy four cells")
	check(bag.available_cells(P+"t01_0021").is_empty() and bag.higher_cells_used()==4, "no room for another higher item")
	check(bag.move_item("a",Vector2i(2,0)) and bag.higher_cells_used()==4,"moving is free")
	var incoming := state._unit("replace",P+"t01_0029")
	check(bag.replace_item(incoming,Vector2i(2,0)).get("instance_id")=="a" and bag.higher_cells_used()==4,"replace counts net footprint")
	check(bag.add_item("low",P+"t01_0002",Vector2i.ZERO),"low grade can fill remaining space")
	check(bag.replacement_target(state._unit("extra",SWORD),Vector2i.ZERO).is_empty(),"replacing low grade cannot exceed quota")
	var large := InventoryState.for_board(registry,registry.get_board("base.board.qinglan_2"))
	var stack := state._unit("first",GOOD)
	stack.units.append(state._unit("second",GOOD).units[0])
	check(not large.put(stack,Vector2i.ZERO).is_empty() and large.higher_cells_used()==1,"stack counts once")
	check(not large.put(state._unit("third",GOOD),Vector2i(1,0)).is_empty() and large.higher_cells_used()==2,"two stacks count separately")
	check(large.add_item("large",P+"expansion_panxijia",Vector2i(2,0)) and large.higher_cells_used()==6,"two by two adds four")
	check(large.refit(registry.get_board(BAG)).overflow.size()==3,"grade overflow, including entire stacks")

func check_switch_and_restore(state: MapLoadoutState) -> void:
	var raw := state.snapshot()
	raw.growth = CultivationGrowth.initial(1)
	raw.growth.resources = {"hp":10000,"stamina":10000,"spirit":10000}
	raw.board_id = "base.board.qinglan_2"
	raw.placements = []
	for i in 3:
		var id := "test.sword.%d" % i
		raw.owned_units[id] = SWORD
		raw.placements.append({"instance_id":id,"item_id":SWORD,"cell":[i,0]})
	raw.owned_units["test.good"] = GOOD
	raw.placements.append({"instance_id":"test.good","item_id":GOOD,"cell":[0,2]})
	check(state.restore(raw).is_empty() and state.inventory.higher_cells_used()==1,"valid formation")
	check(state.save_formation("阵型",state.formation_icons[0]).is_empty(),"save formation")
	var old := state.snapshot()
	check(state.select_board(P+"bag_board").is_empty(),"switch to bag")
	var before := state.snapshot()
	check(before.owned_units==old.owned_units and state.inventory.higher_cells_used()==4 and before.placements.size()==2,"switch returns all overflow")
	check(not state.apply_formation(state.formations[0].id).is_empty() and before==state.snapshot(),"reject illegal formation atomically")
	check(not state.can_place(state.drag_data("storage","test.sword.2"),Vector2i(2,0)), "map preview rejects overflow")
	check(not state.equip_random("test.sword.2") and before==state.snapshot(),"right click leaves inventory intact")
	old.board_id = BAG
	check(state.restore(old).is_empty() and state.snapshot().placements==before.placements and state.snapshot().owned_units==before.owned_units,"legacy save migrates without loss")
	check(state.select_board(P+"qinglan_board_2").is_empty() and state.apply_formation(state.formations[0].id).is_empty() and state.inventory.occupied_cells()==7, "original formation remains reusable")

func check_test_board_access(state: MapLoadoutState) -> void:
	var raw := state.snapshot()
	var high := P + "qinglan_board_6"
	raw.is_test_save = true
	check(state.restore(raw).is_empty() and not state.can_use_item(high), "test identity alone keeps board rank limits")
	raw.test_allow_all_boards = true
	check(state.restore(raw).is_empty() and state.select_board(high).is_empty(), "opted-in test save can switch above its rank")
	var equipped := state.snapshot()
	check(equipped.get("test_allow_all_boards", false) and MapLoadoutStore.candidate(state).error.is_empty(), "equipped board survives a fresh restore")
	var normal := equipped.duplicate()
	normal.is_test_save = false
	check(not state.restore(normal).is_empty() and state.snapshot() == equipped, "failed normal restore cannot inherit test privileges or change the active save")
	raw.is_test_save = false
	check(state.restore(raw).is_empty() and not state.can_use_item(high) and not state.snapshot().has("test_allow_all_boards"), "normal save discards the override")
