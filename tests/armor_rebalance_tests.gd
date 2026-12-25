extends "res://tests/lower_grade_armor_tests.gd"

func run() -> void:
	check(registry.load_base_content(), "base content")
	var result := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(result.error.is_empty(), "actual item catalog")
	if not result.error.is_empty(): quit(1); return
	registry=result.state.registry
	for raw: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/inventory_items.json")):
		if raw.category!="armor" or raw.quality=="下品": continue
		for stage in 3: armor_version(raw,stage)
	for stage in 3: paired_defenses(stage)
	light_entry_boundaries()
	mixed_defense_entry()
	barrier_entry_units()
	for stage in 3: hit_armor(stage)
	event_boundaries()
	shield_boundaries()
	reflection_boundaries()
	disable_shield_recovery()
	print("ARMOR REBALANCE: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func armor_version(raw: Dictionary, stage: int) -> void:
	var member := actor()
	equip(member,"test.armor",raw.id.trim_prefix(P),Vector2i.ZERO,stage)
	var sim := battle(member)
	var item: ItemData=sim._definitions["test.armor"]
	var label: String=raw.name+"/"+str(stage)
	var body: bool=raw.subcategory=="身甲"
	var base: float = raw.cooldown if raw.cooldown > 0 else raw.get("equipment_rules",{}).get("icd",0)
	if body and base > 0:
		check(base == {"重甲":7,"轻甲":5,"灵甲":6}[raw.armor_type], "body cooldown "+label)
	var cfg := EquipmentMechanics.config(item)
	check(item.cooldown_usec==(roundi((base-stage*.5)*1e6) if raw.cooldown>0 else 0),"periodic cooldown "+label)
	if cfg.get("icd",0)>0: check(cfg.icd==base-stage*.5,"event interval "+label)
	var expected := 0.0
	for effect: Dictionary in item.effects_for("on_activate"):
		if effect.get("effect")=="restore_armor": expected+=float(effect.value)
	if cfg.get("op")=="restore_bonus":
		if cfg.condition=="low_armor": expected*=1.5
		if cfg.condition=="corner": expected+=3
	if not body: expected = 0
	elif item.armor_type in ["轻甲", "灵甲"]: expected *= 0.5
	if raw.id == P+"t01_0061":
		expected = [3,4,6][stage]
		check(item.armor_capacity == expected, "iron helmet capacity " + label)
	if cfg.get("op")=="opening_armor": expected=[16,18,21][stage]
	check(member.armor==0,"no preparation grant "+label)
	var spirit := member.spirit
	check(sim.start(),"start "+label+sim.configuration_error)
	check(member.armor==minf(expected,member.maximum("armor")),"opening amount and cap "+label)
	check(member.spirit==spirit,"opening armor has no periodic resource cost "+label)
	var status_count := 0
	for group: Array in T01Definition.STATUS_GROUPS.values():
		for status: String in group: status_count+=sim.t01.layers(member,status)
	check(status_count==0,"opening armor has no attached status "+label)
	member.armor=0
	var opening_barrier := member.barrier
	sim.equipment.grant_entry_defense("test.armor")
	check(member.armor==0 and member.barrier==opening_barrier,"no duplicate opening "+label)
	var wording := ItemTooltip.effect_text(item)
	if item.armor_type == "轻甲" and expected > 0:
		check(wording.contains("轻甲和灵甲一半"), "light entry wording " + label)
	check(not wording.contains("命中并暴击"),"current description "+label)
	if raw.cooldown>0 and cfg.get("op") not in ["listener","opening_armor"]:
		member.spirit = 0
		advance(sim,float(item.cooldown_usec)/1e6-.02)
		check(member.armor==0 and member.barrier==opening_barrier,"wait full first cycle "+label)
		advance(sim,.03)
		var armor_gain := 0.0
		for effect: Dictionary in item.effects_for("on_activate"):
			if effect.get("effect")=="restore_armor": armor_gain+=float(effect.value)
			if effect.get("effect")=="barrier":
				check(member.barrier == opening_barrier + effect.value and member.spirit == 0, "barrier without spirit "+label)
		if cfg.get("op")=="restore_bonus":
			if cfg.condition=="low_armor": armor_gain*=1.5
			if cfg.condition=="corner": armor_gain+=3
		check(member.armor==minf(armor_gain,member.maximum("armor")),"normal cycle retains full value "+label)

func paired_defenses(stage: int) -> void:
	# Distant bodies qualify once. Only the accessory cycles in the time window.
	for row in [
		# Accessory, body, accessory entry armor, cycle, status, armor/body, barrier/body.
		["t01_0061", "t01_0057", [3,4,6][stage], 3+stage, "", 5, 0],
		["t01_0073", "addition_qingtengjia", 4+stage, 4+stage, "", 4, 0],
		["t01_0081", "t01_0058", 3+stage, 3+stage, "", 4, 0],
		["t01_0062", "t01_0059", 0, 3+stage, "雷蕴", 0, 4],
		["t01_0063", "addition_liufengfayi", 0, 3+stage, "轻灵", 0, 4],
		["addition_shuiwenguan", "expansion_yinlingfayi", 0, 3+stage, "润脉", 0, 7],
	]:
		var member := actor()
		member.definition.cultivation_layer = 10
		equip(member, "part", row[0], Vector2i.ZERO, stage)
		equip(member, "body", row[1], Vector2i(3,0))
		equip(member, "second", row[1], Vector2i(5,0))
		var sim := battle(member)
		var label := str(row[0]) + "/" + str(stage)
		var shield: int = 2 * row[6] + (row[3] if row[6] > 0 else 0)
		check(sim.start() and member.armor == row[2] + 2*row[5] and member.barrier == shield, "paired opening " + label)
		check(member.combat_statuses.is_empty(), "no early pair status " + label)
		member.armor = 0
		member.spirit = 0
		advance(sim, (5.0 if row[4] == "" else 4.0) - stage*.5 + .01)
		if row[4] == "":
			check(member.armor == row[3], "paired armor cycle " + label)
		else:
			check(member.barrier == shield + row[3] and member.spirit == 0, "paired shield cycle " + label)
			check(sim.t01.layers(member, row[4]) == 1, "crown status " + label)
		for id in ["second", "body"]:
			member.inventory.take(id)
			sim.detach(id)
		var bonus := sim.t01.link_bonus(member)
		check(not bonus.recovery.has("part") and not bonus.barrier_recovery.has("part"), "bonus removed " + label)
		if row[0] == "t01_0073":
			sim.t01.on_attacked(member, 9_000_000)
			check(sim.t01.layers(member, "生机") == 2, "wood shoulder vitality " + label)

func light_entry_boundaries() -> void:
	var member := actor()
	equip(member,"test.body","coarse_cloth_armor",Vector2i(1,1))
	equip(member,"test.arm","t01_0014",Vector2i(0,1))
	equip(member,"test.leg","t01_0015",Vector2i(2,1))
	var sim := battle(member)
	check(sim.start() and member.armor==2.5,"cloth body grants 1.5 and limbs grant 0.5 each")
	member.armor=0
	var entry := member.inventory.take("test.body")
	sim.detach("test.body")
	entry.instance_id="test.renamed"
	check(member.inventory.put(entry,Vector2i(1,1))=="test.renamed","return light unit")
	sim.attach(member,0,"test.renamed",true)
	check(member.armor==0,"light renamed unit no duplicate")
	equip(member,"test.new","t01_0056",Vector2i(4,0))
	sim.attach(member,0,"test.new",true)
	check(member.armor==2,"light first midbattle insertion grants half of four")
	check(sim.t01.layers(member,"润脉")==0,"light insertion does not apply periodic buff")
	# Water cloth wins the fixed recovery rate tie-break (4/5 > 5/7).
	member=actor()
	equip(member,"test.light","t01_0056",Vector2i.ZERO)
	equip(member,"test.heavy","t01_0057",Vector2i(3,0))
	sim=battle(member)
	check(sim.start() and member.armor_type=="轻甲" and member.armor==4.5,"mixed bodies use one ratio")
	member=actor()
	equip(member,"robe","t01_0059",Vector2i.ZERO)
	equip(member,"helm","old_iron_helmet",Vector2i(2,0))
	equip(member,"guard","t01_0065",Vector2i(3,0))
	sim=battle(member)
	check(sim.start() and member.armor_type=="灵甲" and member.armor==1.5,"spirit body halves helmet and bracer grants")
	advance(sim,3.51)
	check(member.armor==2.5,"helmet still restores its full cycle")
	member=actor()
	equip(member,"robe","t01_0059",Vector2i.ZERO)
	equip(member,"helm","t01_0061",Vector2i(2,0))
	sim=battle(member)
	check(sim.start() and member.armor==3,"spirit body keeps the full special helmet grant")

func mixed_defense_entry() -> void:
	# Keep all three accessories fixed while changing only the body.
	for row in [["","无甲",0.0,0.0],["t01_0055","轻甲",4.5,0.5],["t01_0057","重甲",9.0,0.5],["t01_0059","灵甲",2.0,5.0]]:
		var member := actor()
		equip(member,"helm","old_iron_helmet",Vector2i(3,0))
		equip(member,"shield","t01_0075",Vector2i(4,0))
		equip(member,"leg","t01_0080",Vector2i(6,0))
		if row[0] != "": equip(member,"body",row[0],Vector2i.ZERO)
		var sim := battle(member)
		check(sim.start() and member.armor_type==row[1] and member.armor==row[2],"mixed entry armor "+row[1])
		check(member.barrier==row[3] and member.combat_statuses.is_empty(),"entry barrier only "+row[1])
		if row[1]=="轻甲":
			var enemy: PartyMemberState = sim.state.teams[1][0]
			for hit in [[1.0,0.2,0.7],[2.0,0.0,1.8]]:
				var result := sim.t01.damage(enemy,member,hit[0],"斩击","base.element.none",0,{"kind":"active"},true,{})
				check(member.barrier==hit[1] and result.armor_loss==hit[2],"half-point shield uses 30% then its remainder")
			sim.drain_events()
			var metrics: Dictionary = sim.replay.item("leg").metrics
			check(metrics.get("shield_generated")==0.5 and metrics.get("shield_absorbed")==0.5, "shield credited to actual source")

func barrier_entry_units() -> void:
	var member := actor()
	equip(member,"part","t01_0080",Vector2i.ZERO)
	var sim := battle(member)
	check(sim.start() and member.barrier==0, "unarmored first entry gives no shield")
	equip(member,"robe","t01_0059",Vector2i(4,0))
	sim.attach(member,0,"robe",true)
	check(member.barrier==4, "battle insertion gives robe shield without backfilling a previous part")
	var part := member.inventory.take("part")
	sim.detach("part")
	part.instance_id="renamed"
	check(member.inventory.put(part,Vector2i.ZERO)=="renamed","rename old part")
	sim.attach(member,0,"renamed",true)
	check(member.barrier==4, "unarmored entry was spent before changing body")
	equip(member,"new","t01_0080",Vector2i(1,0),2)
	sim.attach(member,0,"new",true)
	check(member.barrier==7 and sim.cultivation.barrier_from(member,P+"t01_0080")==3, "second physical copy grants its enhanced amount")
	sim.clock.paused=true
	var again := member.inventory.get_instance("new")
	sim.remember_paused_item("new",again.units)
	member.inventory.take("new")
	sim.detach("new")
	check(member.inventory.put(again,Vector2i(1,0))=="new","return in same pause")
	sim.attach(member,0,"new",true)
	check(member.barrier==7, "no repeat on paused return")
	sim.clock.paused=false
	check(sim.request_retreat(), "retreat with active entry barrier")
	advance(sim, 3.01)
	check(sim.state.is_finished() and member.barrier==0 and member.barrier_sources.is_empty(), "battle end clears shields and sources")
	sim = BattleSimulation.new([member], [actor("test.enemy")], registry)
	check(sim.start() and member.barrier==8, "new battle renews both physical copies and the robe")
	# Set the pool after placement to exercise zero room and partial overflow.
	for space: float in [0.0,0.5]:
		var id := "capped"+str(space)
		equip(member,id,"t01_0067",Vector2i(0,2 if space==0 else 3))
		var cap := T01CombatRules.barrier_capacity(member)
		sim.cultivation.add_barrier(member,cap-member.barrier-space,"fixture")
		sim.attach(member,0,id,true)
		check(member.barrier==cap,"first shield grant clamps to capacity")
		sim.drain_events()
		check(sim.replay.item(id).metrics.get("shield_generated",0)==space,"only actual grant in replay")
		sim.cultivation.spend_barrier(member,3)
		sim.equipment.grant_entry_defense(id)
		check(member.barrier==cap-3,"full or partial first grant not stored")

func hit_armor(stage: int) -> void:
	var member := actor()
	equip(member,"test.armor","expansion_cangfenglinyi",Vector2i.ZERO,stage)
	var sim := battle(member)
	var target: PartyMemberState=sim.state.teams[1][0]
	var item: ItemData=sim._definitions["test.keep"]
	var cfg := EquipmentMechanics.config(sim._definitions["test.armor"])
	check(cfg.event=="weapon_hit" and cfg.icd==7-stage*.5,"confirmed hit trigger and interval")
	check(sim.start() and member.armor==0,"event armor no entry grant")
	var at := roundi(cfg.icd*1e6)
	var source := sim.t01.item_source("test.keep")
	source.kind="active"
	sim.equipment.after_attack(member,target,item,source,{"hit":true},at-1,0,false)
	check(member.armor==0,"first hit waits full interval")
	sim.equipment.after_attack(member,target,item,source,{"hit":false},at,0,false)
	check(member.armor==0,"miss does not trigger")
	for kind in ["counter","derived","followup"]:
		var extra := source.duplicate(true); extra.kind=kind
		sim.equipment.after_attack(member,target,item,extra,{"hit":true},at,0,false)
		check(member.armor==0,"nonautonomous attack excluded "+kind)
	var spell_source := source.duplicate(true); spell_source.spell={}
	sim.equipment.after_attack(member,target,item,spell_source,{"hit":true},at,0,false)
	check(member.armor==0,"spell damage excluded")
	# Run the real attack pipeline with deterministic hit and noncritical rolls.
	sim.t01.forced_rolls=[0.0,0.99]
	var attack := sim.t01.attack_item(member,target,item,item.effects_for("on_activate")[0],at,source)
	check(attack.hit and not attack.critical and member.armor==[6,8,10][stage],"real noncritical weapon hit grants armor")
	sim.equipment.after_attack(member,target,item,source,{"hit":true},at,0,true)
	check(member.armor==[6,8,10][stage],"same-time/critical hit no repeat")
	member.armor=member.maximum("armor")
	sim.equipment.after_attack(member,target,item,source,{"hit":true},at*2,0,false)
	member.armor=0
	sim.equipment.after_attack(member,target,item,source,{"hit":true},at*2+1,0,false)
	check(member.armor==[6,8,10][stage],"full armor does not consume ready event")

func event_boundaries() -> void:
	for code in ["expansion_cangfenglinyi","expansion_huichaoruanjia","expansion_tingyuxiu","expansion_yaoluohuwan"]:
		for stage in 3:
			var member := actor()
			equip(member,"test.event",code,Vector2i.ZERO,stage)
			var sim := battle(member)
			check(sim.start(),"event fixture "+code)
			member.spirit = 0
			var cfg := EquipmentMechanics.config(sim._definitions["test.event"])
			var at := roundi(cfg.icd*1e6)
			sim.equipment.dispatch(member,cfg.event,at-1,{"amount":20})
			check(member.get(cfg.action)==0,"event initial interval "+code)
			sim.equipment.dispatch(member,cfg.event,at,{"amount":20})
			check(member.get(cfg.action)==cfg.power,"event at confirmed interval "+code)
			var before: float=member.get(cfg.action)
			sim.equipment.dispatch(member,cfg.event,at+1,{"amount":20})
			check(member.get(cfg.action)==before,"event shared lockout "+code)
	for reverse: bool in [false,true]:
		var member := actor()
		equip(member,"test.a","expansion_cangfenglinyi",Vector2i.ZERO,2 if reverse else 0)
		equip(member,"test.b","expansion_cangfenglinyi",Vector2i(3,0),0 if reverse else 2)
		var sim := battle(member)
		check(sim.start(),"two enhanced event armor pieces")
		sim.equipment.dispatch(member,"weapon_hit",5999999,{})
		check(member.armor==0,"shared event waits enhanced interval")
		sim.equipment.dispatch(member,"weapon_hit",6000000,{})
		check(member.armor==10,"strongest same-name hit armor at six seconds, order independent")

func shield_boundaries() -> void:
	for stage in 3:
		var member := actor()
		equip(member,"test.shield","expansion_baoguandun",Vector2i.ZERO,stage)
		member.definition.innate_armor_capacity=100
		var sim := battle(member)
		check(sim.start() and member.armor==[16,18,21][stage],"shield full declared opening with external capacity")
		member.armor=0
		advance(sim,5-stage*.5-.02)
		check(member.armor==0,"shield waits revised cooldown")
		advance(sim,.03)
		check(member.armor==[3,4,5][stage],"shield revised periodic grant")

func disable_shield_recovery() -> void:
	for early in [false, true]:
		var member := actor()
		equip(member, "shield", "expansion_huijidun", Vector2i.ZERO)
		var sim := battle(member)
		check(sim.start(), "shield disable fixture")
		sim.timeline.set_all(member, false)
		var enemy: PartyMemberState = sim.state.teams[1][0]
		var rt: Dictionary = sim.state.item_runtime.shield
		sim.advance(5.1, true)
		check(rt.prepared and rt.reflection_charged, "both responses armed")
		sim.timeline.apply_control(member, "disable", "items", 3_000_000, enemy.id, sim.state.time_usec)
		sim.advance(1 if early else 3, true)
		if early: sim.timeline.clear_control(member, "all", ["disable"], sim.state.time_usec)
		sim.advance(.1, true)
		var hp := enemy.hp
		sim.equipment.respond_to_hit(enemy, member, {"kind":"active"}, {"hp_loss":10.0}, sim.state.time_usec)
		check(enemy.hp == hp and sim.timeline.remaining("shield") == 4_900_000, "no early counter or reflection")
		sim.advance(4.9, true)
		check(rt.prepared and rt.reflection_charged, "both responses re-arm after the full cooldown")
		sim.t01.forced_rolls.assign([.01, .99])
		sim.equipment.respond_to_hit(enemy, member, {"kind":"active"}, {"hp_loss":10.0}, sim.state.time_usec)
		check(enemy.hp < hp - 1 and not rt.prepared and not rt.reflection_charged, "counter and reflection both used")

func reflection_boundaries() -> void:
	var member := actor()
	equip(member,"wood","round_wood_shield",Vector2i.ZERO)
	equip(member,"one","t01_0075",Vector2i(2,0))
	equip(member,"two","t01_0077",Vector2i(4,0))
	equip(member,"counter","expansion_huijidun",Vector2i(6,0))
	var sim := battle(member)
	check(sim.start(), "reflection fixture")
	var enemy: PartyMemberState = sim.state.teams[1][0]
	var states := sim.state.item_runtime
	check(not states.one.get("reflection_charged",false), "entry armor does not charge shields")
	advance(sim, 6.1)
	check(not states.wood.get("reflection_charged",false) and states.one.reflection_charged and states.two.reflection_charged and states.counter.reflection_charged, "only eligible shields charge")
	var weapon := registry.get_item(P+"t01_0005")
	var hit := {"value":40,"damage_type":"钝击"}
	var at := sim.state.time_usec
	sim.t01.forced_rolls = [.9999]
	sim.t01.attack_item(enemy,member,weapon,hit,at,{"kind":"active"})
	sim.t01.damage(enemy,member,1,"法术型","base.element.fire",at,{"kind":"dot"},false,{})
	check(states.one.reflection_charged and states.counter.reflection_charged,"miss and ongoing damage preserve energy")
	member.armor = 8
	member.barrier = 5
	var hp := enemy.hp
	var stamina := member.stamina
	sim.t01.forced_rolls = [.1,.8]
	var outcome := sim.t01.attack_item(enemy,member,weapon,hit,at,{"kind":"active"})
	var loss := sim.t01.q(outcome.armor_loss + outcome.hp_loss)
	check(member.barrier < 5 and outcome.armor_loss > 0 and outcome.hp_loss > 0 and outcome.effective > loss, "mixed hit loses barrier, armor and HP")
	var reflect := 2 * sim.t01.q(loss * .05) + sim.t01.q(loss * .10)
	var counter := 10 * EffectSystem.armor_multiplier("钝击", enemy.armor_type)
	check(is_equal_approx(hp-enemy.hp,reflect+counter), "each shield reflects armor and HP only, preserving the original counter")
	check(member.stamina == stamina-2 and not states.counter.prepared, "counter alone pays stamina")
	check(not states.one.reflection_charged and not states.two.reflection_charged and not states.counter.reflection_charged,"one charge cap even after two cycles")
	hp = enemy.hp
	sim.t01.forced_rolls = [.1,.8]
	sim.t01.attack_item(enemy,member,weapon,hit,at,{"kind":"active"})
	check(enemy.hp == hp,"cannot reflect twice without another cooldown")
	advance(sim,3.0)
	check(states.one.reflection_charged and not states.counter.reflection_charged,"each shield refills on its own cooldown")
