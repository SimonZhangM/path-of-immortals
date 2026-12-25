extends "res://tests/equipment_expansion_tests.gd"

func with_items(items: Array) -> BattleSimulation:
	var p := actor()
	for index in items.size():
		check(p.inventory.add_item("capacity.%d" % index, items[index], Vector2i(index * 2, 0)), "equip "+items[index])
	check(p.inventory.add_item("keep", "base.map_item.t01_0005", Vector2i(7,7)), "keep battle active")
	var enemy := actor()
	enemy.id = "capacity.enemy"
	return BattleSimulation.new([p],[enemy],registry)

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	check(registry.load_base_content(), "load base")
	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(made.error.is_empty(), "load catalog: "+made.error)
	if not made.error.is_empty(): quit(1); return
	loadout = made.state
	var ids: Array[String] = []
	for record: Dictionary in loadout.records.values():
		if record.category == "armor" and record.get("barrier_capacity",0)>0: ids.append(record.id)
	check(ids.size() == 18, "all barrier defenses, including untyped accessories")
	for id: String in ids:
		var base: ItemData = registry.get_item(id)
		check(base.armor_capacity == 0 and base.barrier_capacity > 0, "capacity resource: "+id)
		check(ItemTooltip.effect_text(base).contains("灵盾") and not ItemTooltip.effect_text(base).contains("护甲上限"), "tooltip: "+id)
		var attributes := preload("res://scripts/map/map_enhancement_model.gd").attributes(loadout.records[id])
		check(attributes.any(func(a): return a.key == "barrier_capacity" and a.label == "灵盾上限"), "enhancement label: "+id)
		for stage in 3:
			var effective := registry.get_item(id, stage)
			var record := EquipmentEnhancement.record(loadout.records[id], stage)
			check(record.armor_gain == 0, "barrier not mirrored as armor: "+id)
			check(effective.armor_capacity == 0 and effective.barrier_capacity == record.barrier_capacity, "enhanced capacity: "+id+str(stage))
			var sim := with_items([id])
			var p: PartyMemberState = sim.state.teams[0][0]
			if stage > 0:
				sim.detach("capacity.0")
				p.inventory._instances["capacity.0"].units[0].enhancement_level = stage
				sim.attach(p,0,"capacity.0",false)
			check(sim.start(), "start: "+id)
			check(p.maximum("armor") == 0 and T01CombatRules.barrier_capacity(p) == 20+effective.barrier_capacity, "effective pools: "+id+str(stage))
			var amount := 0.0
			for effect: Dictionary in effective.effects_for("on_activate"):
				if effect.effect == "barrier": amount += effect.value
			check(p.armor == 0 and p.barrier == (amount if effective.armor_slot=="身甲" else 0.0), "only periodic amounts with a body grant current shield")
			check(ItemTooltip.effect_text(effective).contains("首次上阵按每轮回盾量") == (amount>0), "periodic shield tooltip "+id)
			check(not p.has_defense_item("armor") and p.has_defense_item("barrier"), "only shield row relevant: "+id)
			var totals := preload("res://scripts/map/map_buff_bonuses.gd").sum_sources({}, {}, [record])
			check(totals.armor == 0 and totals.shield == effective.barrier_capacity, "sidebar totals: "+id)
		var recipe := EquipmentEnhancement.recipe(id)
		check(recipe.display_attributes.all(func(a): return a.key != "armor_capacity"), "recipe label migrated: "+id)
	var sim := with_items([PREFIX+"yinlingfayi"])
	check(sim.start(), "periodic shield starts")
	var p: PartyMemberState = sim.state.teams[0][0]
	advance(sim,6.1)
	check(p.barrier == 14 and p.armor == 0, "opening plus one regular shield cycle")
	sim.cultivation.add_barrier(p,100,"capacity.test")
	check(p.barrier == 28, "recovery clamps at expanded shield cap")
	sim.detach("capacity.0")
	p.inventory.take("capacity.0")
	check(p.barrier == 20 and T01CombatRules.barrier_capacity(p) == 20, "removal truncates shield to remaining cap")
	check(not p.has_defense_item("barrier"), "removed source hides row despite residual shield")
	sim = with_items([PREFIX+"xuanshajin",PREFIX+"tingyuxiu",PREFIX+"xubobi"])
	check(sim.start(), "combined capacity starts")
	p = sim.state.teams[0][0]
	check(T01CombatRules.barrier_capacity(p) == 37 and p.maximum("armor") == 0, "two armor contributions plus existing passive")
	await preview_rows()
	print("SPIRIT ARMOR: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func preview_rows() -> void:
	root.size = Vector2i(1920,1080)
	root.content_scale_size = Vector2i.ZERO
	var cases := [[],[PREFIX+"baoguandun"],[PREFIX+"xuanshajin"],[PREFIX+"baoguandun",PREFIX+"yinlingfayi"]]
	var labels := ["无防御来源", "仅护甲", "仅灵盾", "护甲与灵盾"]
	for index in cases.size():
		var sim := with_items(cases[index])
		check(sim.start(), "UI case starts")
		var p: PartyMemberState = sim.state.teams[0][0]
		var card := PartyMemberCard.new()
		root.add_child(card)
		card.configure(index,p)
		card.position = Vector2(100+index*450,300)
		card.refresh(p)
		check(card.armor_status.visible == (index in [1,3]), "armor visibility "+labels[index])
		check(card.barrier_status.visible == (index in [2,3]), "shield visibility "+labels[index])
		check(card.armor_status.icon.is_visible_in_tree() == card.armor_status.visible, "armor icon follows row")
		check(card.barrier_status.bar.is_visible_in_tree() == card.barrier_status.visible, "shield bar follows row")
		var title := Label.new()
		title.text = labels[index]
		title.position = Vector2(100+index*450,245)
		root.add_child(title)
	# Enemy and player share the same source-based visibility rule.
	var enemy := PartyMemberState.new(registry.get_enemy("base.enemy.chisong_liaozhu"),registry)
	enemy.equip_definition_loadout()
	check(enemy.has_defense_item("armor") and not enemy.has_defense_item("barrier"), "enemy organ armor only")
	for frame in 8: await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/spirit-armor-capacity-20261117/defense-rows.png")
