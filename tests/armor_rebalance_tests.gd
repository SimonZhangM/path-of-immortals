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
	light_entry_boundaries()
	for stage in 3: hit_armor(stage)
	event_boundaries()
	shield_boundaries()
	print("ARMOR REBALANCE: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func armor_version(raw: Dictionary, stage: int) -> void:
	var member := actor()
	equip(member,"test.armor",raw.id.trim_prefix(P),Vector2i.ZERO,stage)
	var sim := battle(member)
	var item: ItemData=sim._definitions["test.armor"]
	var label: String=raw.name+"/"+str(stage)
	var body: bool=raw.subcategory=="身甲"
	var base: float={"重甲":7 if body else 5,"轻甲":5 if body else 3,"灵甲":6 if body else 4}[raw.armor_type]
	var cfg := EquipmentMechanics.config(item)
	check(item.cooldown_usec==(roundi((base-stage*.5)*1e6) if raw.cooldown>0 else 0),"periodic cooldown "+label)
	if cfg.get("icd",0)>0: check(cfg.icd==base-stage*.5,"event interval "+label)
	var expected := 0.0
	for effect: Dictionary in item.effects_for("on_activate"):
		if effect.get("effect")=="restore_armor": expected+=float(effect.value)
	if cfg.get("op")=="restore_bonus":
		if cfg.condition=="low_armor": expected*=1.5
		if cfg.condition=="corner": expected+=3
	if item.armor_type=="轻甲": expected=roundf(expected*.5)
	if item.armor_type=="灵甲": expected=0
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
	sim.equipment.grant_entry_armor("test.armor")
	check(member.armor==0,"no duplicate opening "+label)
	var wording := ItemTooltip.effect_text(item)
	check(not wording.contains("命中并暴击"),"current description "+label)
	if raw.cooldown>0 and cfg.get("op") not in ["listener","opening_armor"]:
		advance(sim,float(item.cooldown_usec)/1e6-.02)
		check(member.armor==0,"wait full first cycle "+label)
		advance(sim,.03)
		var armor_gain := 0.0
		for effect: Dictionary in item.effects_for("on_activate"):
			if effect.get("effect")=="restore_armor": armor_gain+=float(effect.value)
		if cfg.get("op")=="restore_bonus":
			if cfg.condition=="low_armor": armor_gain*=1.5
			if cfg.condition=="corner": armor_gain+=3
		check(member.armor==minf(armor_gain,member.maximum("armor")),"normal cycle retains full value "+label)

func light_entry_boundaries() -> void:
	var member := actor()
	equip(member,"test.body","coarse_cloth_armor",Vector2i(1,1))
	equip(member,"test.arm","t01_0014",Vector2i(0,1))
	equip(member,"test.leg","t01_0015",Vector2i(2,1))
	var sim := battle(member)
	check(sim.start() and member.armor==4,"cloth set rounds 3/2 to 2, limbs each round .5 to 1")
	member.armor=0
	var entry := member.inventory.take("test.body")
	sim.detach("test.body")
	entry.instance_id="test.renamed"
	check(member.inventory.put(entry,Vector2i(1,1))=="test.renamed","return light unit")
	sim.attach(member,0,"test.renamed",true)
	check(member.armor==0,"light renamed unit no duplicate")
	equip(member,"test.new","t01_0056",Vector2i(4,0))
	sim.attach(member,0,"test.new",true)
	check(member.armor==2,"light first midbattle insertion rounds 3/2 to 2")
	check(sim.t01.layers(member,"润脉")==0,"light insertion does not apply periodic buff")
	# Mixed loadout follows each piece, not the character's dominant class.
	member=actor()
	equip(member,"test.light","t01_0056",Vector2i.ZERO)
	equip(member,"test.heavy","t01_0057",Vector2i(3,0))
	sim=battle(member)
	check(sim.start() and member.armor==6,"mixed classes: light 2 plus heavy 4")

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
