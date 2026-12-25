extends SceneTree

var checks := 0
var failures := 0
var registry := ContentRegistry.new()
const P := "base.map_item."
# ID, per-trigger protection, capacity, base cooldown, entry ratio when worn alone.
const CASES := [
	["coarse_cloth_armor", [2,3,4], [4,5,6], 4.0, 0.5],
	["t01_0011", [3,4,5], [5,7,10], 6.0, 1.0],
	["old_iron_helmet", [1,1,2], [1,2,3], 3.5, 0.0],
	["round_wood_shield", [2,3,3], [1,2,3], 3.5, 0.0],
	["t01_0014", [1,1,2], [1,1,2], 3.5, 0.0],
	["t01_0015", [1,1,2], [1,2,3], 3.5, 0.0],
	["t01_0016", [1,2,2], [1,2,2], 3.5, 0.0],
	["t01_0017", [2,2,3], [2,2,3], 4.0, 0.0],
]

func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func actor(ident := "test.player") -> PartyMemberState:
	var raw := registry.get_character("base.character.chen_yu").duplicate(true)
	raw.id = ident
	raw.max_hp = 10000
	raw.max_stamina = 300
	raw.max_spirit = 300
	raw.cultivation_rank = "base.cultivation.qi_refining"
	var member := PartyMemberState.new(raw, registry)
	member.inventory = InventoryState.new(registry, Vector2i(8,8))
	return member

func equip(member: PartyMemberState, ident: String, code: String, cell: Vector2i, level := 0) -> void:
	check(member.inventory.add_item(ident, P + code, cell), "equip " + ident)
	member.inventory._instances[ident].units[0].enhancement_level = level

func battle(member: PartyMemberState) -> BattleSimulation:
	# Keep a harmlessly slow attacker equipped so the fixture remains in battle.
	equip(member, "test.keep", "t01_0005", Vector2i(7,7))
	return BattleSimulation.new([member], [actor("test.enemy")], registry)

func advance(sim: BattleSimulation, seconds: float) -> void:
	for i in ceili(seconds * 100): sim.advance(0.01)

func run() -> void:
	check(registry.load_base_content(), "base registry")
	var result := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(result.error.is_empty(), "load current catalog: " + result.error)
	if not result.error.is_empty(): quit(1); return
	registry = result.state.registry
	for row in CASES:
		for level in 3:
			var member := actor()
			equip(member, "test.armor", row[0], Vector2i.ZERO, level)
			var sim := battle(member)
			var item: ItemData = sim._definitions["test.armor"]
			var cd: float = row[3] - [0.0,0.5,1.0][level]
			var gain: int = row[1][level]
			var label: String = row[0] + "/" + str(level)
			check(item.cooldown_usec == roundi(cd * 1e6), "cooldown " + label)
			check(item.armor_capacity == row[2][level], "capacity " + label)
			check(item.effects_for("on_activate")[0].value == gain, "protection " + label)
			check(item.stamina_cost == 0 and item.combat.get("spirit_cost",0) == 0, "free " + label)
			check(member.armor == 0, "preparation grants nothing " + label)
			check(sim.start(), "start " + label + sim.configuration_error)
			var cloth: bool = row[0] == "coarse_cloth_armor"
			var opening: float = gain * row[4]
			check(member.armor == minf(opening,member.maximum("armor")), "opening armor " + label)
			var text := ItemTooltip.effect_text(item)
			check(text.begins_with("防护：护甲上限增加%d点。 每次触发提供%d点护甲。\n上阵：" % [row[2][level],gain]), "tooltip protection " + label)
			check(text.split("\n")[1].contains("重甲全额，轻甲和灵甲一半，无甲不提供"), "tooltip initial grant " + label)
			if cloth:
				check(text.contains("套装：粗布甲＋布护臂、布护腿。套件需与身甲相邻。\n联动：阵盘成套时，护甲上限额外增加2点，且身甲每次触发额外回复1点护甲，恢复2点体力。"), "cloth set " + label)
			var last_line: String = text.split("\n")[-1]
			check(last_line.begins_with("冷却：") and last_line.trim_prefix("冷却：").trim_suffix("秒。").to_float() == cd, "tooltip cooldown " + label)
			member.armor = 0
			advance(sim, cd - 0.02)
			check(member.armor == 0, "no early periodic grant " + label)
			advance(sim, 0.03)
			check(member.armor == minf(gain, member.maximum("armor")), "periodic gain " + label)
	physical_units()
	set_and_legacy()
	iron_helmet_pair(result.state)
	check(not EquipmentMechanics.validation_error({"equipment_rules":{"op":"entry_armor"}}).is_empty(), "reject missing power")
	check(not EquipmentMechanics.validation_error({"equipment_rules":{"op":"entry_armor","power":-1}}).is_empty(), "reject negative power")
	print("LOWER GRADE ARMOR: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func iron_helmet_pair(loadout: MapLoadoutState) -> void:
	for stage in 3:
		var member := actor()
		equip(member,"helmet","old_iron_helmet",Vector2i(5,4),stage)
		equip(member,"iron","t01_0011",Vector2i.ZERO)
		var sim := battle(member)
		var gain: int = [2,2,3][stage]
		check(member.maximum("armor") == 7 + stage, "remote iron armor raises helmet capacity once")
		check(sim.start() and member.armor == 3 + gain, "helmet uses paired recovery at opening")
		member.armor = 0
		advance(sim, 3.51 - stage * 0.5)
		check(member.armor == gain, "paired helmet periodic gain")
		sim.detach("iron")
		member.inventory.take("iron")
		check(member.maximum("armor") == 1 + stage and member.armor == mini(gain,1 + stage), "unpair clamps to new capacity")
		member.armor = 0
		sim.t01.activate("helmet",sim.state.time_usec)
		check(member.armor == gain - 1, "unpaired helmet returns to normal")
	var member := actor()
	equip(member,"body","t01_0011",Vector2i(1,1))
	equip(member,"arm","t01_0016",Vector2i(0,1))
	equip(member,"leg","t01_0017",Vector2i(2,1))
	var sim := battle(member)
	check(sim.start() and member.armor == 8, "iron trio before helmet")
	equip(member,"helmet","old_iron_helmet",Vector2i(5,4))
	sim.attach(member,0,"helmet",true)
	check(member.maximum("armor") == 13 and member.armor == 10, "inserted helmet adds two alongside the iron trio")
	equip(member,"extra","t01_0011",Vector2i(6,0))
	sim.attach(member,0,"extra",true)
	var bonus := sim.t01.link_bonus(member)
	check(bonus.capacity == 4 and bonus.recovery == {"body":2,"helmet":1}, "duplicate iron does not multiply the helmet trait")
	check(sim.t01.link_bonus(member,"helmet").capacity == 3, "excluding helmet retains the trio")
	var preview_inventory := loadout.inventory
	loadout.inventory = member.inventory
	check(loadout.buff_bonus_totals().armor == member.maximum("armor"), "loadout and battle capacity match")
	loadout.inventory = preview_inventory
	member = actor()
	equip(member,"helmet","old_iron_helmet",Vector2i.ZERO)
	equip(member,"other","t01_0057",Vector2i(2,0))
	sim = battle(member)
	check(sim.start() and member.armor == 6 and sim.t01.link_bonus(member).capacity == 0, "other heavy armor cannot enable the trait")
	member.armor = 0
	equip(member,"iron","t01_0011",Vector2i(5,0))
	sim.attach(member,0,"iron",true)
	check(member.armor == 3 and sim.t01.link_bonus(member).capacity == 1, "late iron armor does not repeat helmet entry")
	advance(sim,3.51)
	check(member.armor == 5, "late iron armor improves the next helmet trigger")

func physical_units() -> void:
	var member := actor()
	equip(member,"test.first","t01_0011",Vector2i.ZERO)
	equip(member,"test.second","t01_0011",Vector2i(2,0),2)
	var sim := battle(member)
	check(sim.start(),"duplicate bodies start")
	check(member.armor == 8,"same definition grants per physical unit and enhancement")
	check(not sim.start() and member.armor == 8,"start cannot repeat")
	member.armor = 0
	check(member.inventory.move_item("test.first",Vector2i(4,0)),"move armor")
	sim.attach(member,0,"test.first",false)
	check(member.armor == 0,"moving and refresh do not grant again")
	var entry := member.inventory.take("test.first")
	sim.detach("test.first")
	entry.instance_id = "test.renamed"
	check(member.inventory.put(entry,Vector2i.ZERO) == "test.renamed","restore unit under new instance")
	sim.attach(member,0,"test.renamed",true)
	check(member.armor == 0,"stable unit dedup after rename")
	equip(member,"test.new","t01_0017",Vector2i(4,0),2)
	sim.attach(member,0,"test.new",true)
	check(member.armor == 3,"first insertion grants immediately at enhanced protection")
	member.armor = 0
	sim.clock.paused = true
	entry = member.inventory.get_instance("test.new")
	sim.remember_paused_item("test.new",entry.units)
	member.inventory.take("test.new")
	sim.detach("test.new")
	check(not member.inventory.put(entry,Vector2i(4,0)).is_empty(),"paused reinsert")
	sim.attach(member,0,"test.new",true)
	check(member.armor == 0,"paused return cannot repeat initial grant")
	# A full pool consumes the one-time grant instead of storing it.
	member.armor = member.maximum("armor")
	member.definition.innate_armor_capacity = member.maximum("armor") + 100
	equip(member,"test.capped","t01_0016",Vector2i(5,0))
	sim.t01.refresh_equipment(member)
	member.armor = member.maximum("armor")
	sim.attach(member,0,"test.capped",true)
	check(member.armor == member.maximum("armor"),"initial grant is capped")
	member.armor = 0
	sim.equipment.grant_entry_defense("test.capped")
	check(member.armor == 0,"capped amount not banked")
	var next := BattleSimulation.new([member],[actor("test.enemy")],registry)
	check(next.start() and member.armor == 12,"next battle resets physical grant eligibility")
	# Applies symmetrically when an enemy equips the same definition.
	var enemy := actor("test.other_enemy")
	equip(enemy,"enemy.armor","t01_0011",Vector2i.ZERO,1)
	var attacker := actor()
	check(attacker.inventory.add_item("attacker.weapon", "base.map_item.t01_0005", Vector2i.ZERO), "keep armor fixture in battle")
	var other := BattleSimulation.new([attacker],[enemy],registry)
	check(other.start() and other.state.phase == GameState.Phase.BATTLE, "enemy armor checked during battle")
	check(enemy.armor == 4,"enemy uses same entry rule")

func set_and_legacy() -> void:
	var member := actor()
	equip(member,"test.body","t01_0011",Vector2i(1,1))
	equip(member,"test.arm","t01_0016",Vector2i(0,1))
	equip(member,"test.leg","t01_0017",Vector2i(2,1))
	var sim := battle(member)
	check(sim.start(),"iron set starts")
	check(member.armor == 8 and member.maximum("armor") == 11,"initial grant includes current set bonus")
	member.armor = 0
	advance(sim,6.01)
	check(member.armor == 8,"periodic set adds body bonus two, arm one, leg two")
	# A body first inserted into an already deployed set receives the same grant.
	member = actor()
	equip(member,"test.arm","t01_0016",Vector2i(0,1))
	equip(member,"test.leg","t01_0017",Vector2i(2,1))
	sim = battle(member)
	check(sim.start() and member.armor==0,"unarmored parts have no opening")
	member.armor = 0
	equip(member,"test.body","t01_0011",Vector2i(1,1))
	sim.attach(member,0,"test.body",true)
	check(member.armor == 5,"first inserted body includes newly completed set bonus")
	member.armor = 0
	sim.equipment.grant_entry_defense("test.body")
	check(member.armor == 0,"linked initial grant remains once per physical item")
	advance(sim,9.01)
	check(member.armor == 11,"normal insertion and periodic cooldown continue after linked initial grant")
	member.armor = 0
	var arm := member.inventory.take("test.arm")
	sim.detach("test.arm")
	check(member.inventory.put(arm,Vector2i(0,1))=="test.arm","return unarmored first-entry part")
	sim.attach(member,0,"test.arm",true)
	check(member.armor == 0,"zero-ratio entry already spent before equipping body")
	member = actor()
	equip(member,"test.shield","expansion_baoguandun",Vector2i.ZERO)
	equip(member,"test.shield2","expansion_baoguandun",Vector2i(3,0),2)
	sim = battle(member)
	check(sim.start() and member.armor == 21 and member.maximum("armor") == 21,"opening shields respect the total armor cap")
	member = actor()
	member.definition.innate_armor_capacity = 100
	equip(member,"test.shield","expansion_baoguandun",Vector2i.ZERO)
	equip(member,"test.shield2","expansion_baoguandun",Vector2i(3,0),2)
	sim = battle(member)
	check(sim.start() and member.armor == 16 + 21,"opening shields stack at their individual enhancement levels")
	member.armor = 0
	advance(sim,4.01)
	check(member.armor == 5,"enhanced shield keeps its own cooldown")
	advance(sim,1.0)
	check(member.armor == 8,"both shields continue independent periodic grants")
	member.armor = 0
	equip(member,"test.shield3","expansion_baoguandun",Vector2i(5,0))
	sim.attach(member,0,"test.shield3",true)
	check(member.armor == 0,"legacy shield has no insertion grant")
	for raw: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/inventory_items.json")):
		if raw.category != "armor" or raw.quality == "下品": continue
		check(raw.get("equipment_rules",{}).get("op","") != "entry_armor","higher grade unchanged: " + raw.id)
