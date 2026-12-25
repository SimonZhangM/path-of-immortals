extends SceneTree

const Selection = preload("res://scripts/simulation/armor_type_selection.gd")
var registry: ContentRegistry = ContentRegistry.new()
var checks := 0
var failures := 0
var serial := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func _initialize() -> void: run.call_deferred()

func armor(kind: String, options := {}) -> Dictionary:
	serial += 1
	var id := "test.armor.weighted_%d" % serial
	var raw := {"id":id,"name":id,"type":"armor","category":"armor","tags":[],
		"size":[1,1],"quality":"下品","cooldown":1,"effects":[],"armor_type":kind,"armor_slot":"身甲"}
	raw.merge(options,true)
	registry._items[id] = ItemData.new(raw)
	registry._base_prices[id] = int(options.get("price",0))
	return {"instance_id":id,"item_id":id,"cell":Vector2i(serial,0)}

func recovery(kind: String, value: float, extra := {}) -> Dictionary:
	var result := {"trigger":"on_activate","effect":"barrier" if kind=="灵甲" else "restore_armor","value":value,"target":"self","gate":"always"}
	result.merge(extra,true)
	return result

func expect(entries: Array, kind: String, label: String) -> void:
	check(Selection.select(entries,registry)==kind,label)

func run() -> void:
	check(registry.load_base_content(),"base registry: " + str(registry.errors))
	var catalog := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(),"map item registry")
	if failures: quit(1); return
	var body_count := 0
	var part_count := 0
	for raw: Dictionary in catalog.state.records.values():
		if raw.category!="armor": continue
		var body: bool = raw.subcategory=="身甲"
		if body: body_count+=1
		else: part_count+=1
		check(raw.has("armor_type")==body and registry.item_base_price(raw.id)>0,"authored slot and price: "+raw.id)
		for stage in 3:
			var item := registry.get_item(raw.id,stage)
			check(item.armor_type==raw.get("armor_type","") and item.armor_slot==raw.subcategory,"stage retains slot and class: "+raw.id)
			check(T01Definition.runtime_error(T01Definition.item_record(item.combat)).is_empty(),"valid stage: "+raw.id)
		var invalid: Dictionary = raw.duplicate(true)
		invalid.armor_type = "重甲" if raw.get("armor_type","")!="重甲" else "轻甲"
		check(not T01Definition.Materials.validation_error(invalid).is_empty(), "reject stray or mismatched class: "+raw.id)
	check(body_count==18 and part_count==52, "body and accessory coverage")
	var crown := T01Definition.item_record(catalog.state.records["base.map_item.t01_0062"])
	crown.combat.paired_armor_bonus.recovery = 1
	check(not T01Definition.runtime_error(crown).is_empty(), "reject double recovery keys")
	crown.combat.paired_armor_bonus.erase("barrier_recovery")
	check(not T01Definition.runtime_error(crown).is_empty(), "reject armor recovery on a barrier crown")
	# Without any body armor (身甲/衣甲), helmets, shields, and limb guards always resolve as unarmored.
	var helm_only := armor("重甲",{"armor_slot":"头具","quality":"良品","armor_capacity":10})
	var shield_only := armor("重甲",{"armor_slot":"盾","size":[2,1],"quality":"良品","armor_capacity":10})
	var bracer_only := armor("轻甲",{"armor_slot":"护具·臂","quality":"良品","armor_capacity":10})
	var greave_only := armor("灵甲",{"armor_slot":"护具·腿","quality":"良品","barrier_capacity":10})
	expect([helm_only],"","helmet alone resolves as unarmored")
	expect([shield_only],"","shield alone resolves as unarmored")
	expect([helm_only,shield_only,bracer_only,greave_only],"","non-body armor pieces without 身甲 resolve as unarmored")
	var light := armor("轻甲",{"quality":"良品"})
	var heavy := armor("重甲",{"size":[2,1],"effects":[recovery("重甲",100)],"price":1000})
	expect([heavy,light],"轻甲","grade weighted total precedes count and rate")
	light = armor("轻甲",{"quality":"凡品"})
	heavy = armor("重甲",{"size":[2,1]})
	expect([light,heavy],"重甲","grade tie uses total weighted count")
	light = armor("轻甲",{"armor_slot":"身甲"})
	heavy = armor("重甲",{"size":[2,1],"armor_slot":"盾"})
	var arm := armor("轻甲",{"armor_slot":"护具·臂"})
	expect([heavy,arm,light],"轻甲","only body counts, even with stale typed parts")
	light = armor("轻甲",{"effects":[recovery("轻甲",2)],"cooldown":2,"armor_capacity":100,"price":100})
	heavy = armor("重甲",{"effects":[recovery("重甲",3)],"cooldown":2})
	expect([light,heavy],"重甲","fixed recovery per second before capacity and price")
	var spirit := armor("灵甲",{"effects":[recovery("灵甲",4)],"cooldown":2})
	expect([heavy,spirit],"灵甲","normal barrier recovery compared to armor recovery")
	light = armor("轻甲",{"armor_capacity":4,"price":100})
	spirit = armor("灵甲",{"barrier_capacity":5})
	expect([light,spirit],"灵甲","own barrier capacity before base price")
	light = armor("轻甲",{"price":2})
	heavy = armor("重甲",{"price":3})
	expect([light,heavy],"重甲","weighted base price")
	# Equal grade/count, totals rather than best single item; body weight applies to all metrics.
	light = armor("轻甲",{"size":[2,1],"effects":[recovery("轻甲",2)]})
	heavy = armor("重甲",{"effects":[recovery("重甲",3)]})
	var heavy2 := armor("重甲")
	expect([heavy,heavy2,light],"轻甲","weighted rates summed: 2*2 > 3+0")
	registry._items[light.item_id].effects.clear()
	registry._items[heavy.item_id].effects.clear()
	registry._items[light.item_id].armor_capacity=2
	registry._items[heavy.item_id].armor_capacity=3
	expect([heavy,heavy2,light],"轻甲","weighted capacities summed: 2*2 > 3+0")
	registry._items[light.item_id].armor_capacity=0
	registry._items[heavy.item_id].armor_capacity=0
	registry._base_prices[light.item_id]=2
	registry._base_prices[heavy.item_id]=3
	expect([heavy,heavy2,light],"轻甲","weighted prices summed: 2*2 > 3+0")
	light = armor("轻甲",{"effects":[recovery("轻甲",100,{"trigger":"on_attacked"}),recovery("轻甲",100,{"gate":"hit"})]})
	heavy = armor("重甲",{"effects":[recovery("重甲",1)]})
	expect([light,heavy],"重甲","conditional and reactive gains excluded")
	registry._items[heavy.item_id].cooldown_usec=0
	check(Selection.recovery_per_second(registry._items[heavy.item_id])==0,"zero cooldown gives no periodic recovery")
	light = armor("轻甲")
	heavy = armor("重甲")
	light.cell=Vector2i(0,1); heavy.cell=Vector2i(4,0)
	expect([light,heavy],"重甲","row order precedes column, independent of insertion")
	heavy.cell=Vector2i(1,1)
	expect([heavy,light],"轻甲","same row scans left to right")
	check(Selection.select([light,heavy],registry,light.instance_id)=="重甲","removed entry excluded")
	expect([],"","empty equipment leaves innate fallback to caller")
	var cloth := registry.get_item("base.map_item.coarse_cloth_armor")
	var enhanced := registry.get_item(cloth.id,1)
	check(enhanced.quality_level==cloth.quality_level,"enhancement does not increase grade score")
	check(Selection.recovery_per_second(enhanced)>Selection.recovery_per_second(cloth) and enhanced.armor_capacity>cloth.armor_capacity,"authored enhancement changes fixed rate and capacity")
	var copy := armor("重甲",{"size":[1,2],"armor_slot":"身甲","effects":cloth.effects,"cooldown":float(cloth.cooldown_usec)/1000000,"armor_capacity":cloth.armor_capacity})
	var cloth_entry := {"instance_id":"cloth","item_id":cloth.id,"cell":Vector2i(3,0),"enhancement_level":1}
	expect([copy,cloth_entry],"轻甲","selection resolves actual enhanced entry")
	var player := PartyMemberState.new(registry.get_character("base.character.chen_yu"),registry)
	var enemy := PartyMemberState.new(registry.get_enemy(GameManager.ENEMY_ID),registry)
	player.inventory=InventoryState.new(registry,Vector2i(6,6))
	enemy.inventory=InventoryState.new(registry,Vector2i(6,6))
	light=armor("轻甲",{"armor_slot":"身甲"})
	heavy=armor("重甲",{"size":[2,1],"armor_slot":"盾"})
	for actor: PartyMemberState in [player,enemy]:
		check(actor.inventory.add_item(actor.id+"shield",heavy.item_id,Vector2i.ZERO),"equip shield")
		check(actor.inventory.add_item(actor.id+"body",light.item_id,Vector2i(0,1)),"equip body")
	var sim := BattleSimulation.new([player],[enemy],registry)
	check(player.armor_type=="轻甲" and not player.armor_choice_required,"battle ignores heavier shields")
	check(enemy.armor_type=="轻甲","enemy retains prior body tie rule")
	check(sim.start(),"battle startup accepts new selection")
	sim.advance(0.5)
	player.armor_choice="重甲"
	sim.t01.refresh_equipment(player)
	check(player.armor_type=="轻甲","stale manual choice cannot override result")
	player.inventory.take(player.id+"body")
	sim.t01.refresh_equipment(player)
	check(player.armor_type=="无甲","removing body armor while shield remains restores unarmored")
	player.inventory.take(player.id+"shield")
	sim.t01.refresh_equipment(player)
	check(player.armor_type==String(player.definition.get("innate_armor_type","无甲")),"empty board restores innate type")
	print("Armor type selection: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
