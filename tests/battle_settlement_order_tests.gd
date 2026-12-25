extends "res://tests/cultivation_combat_tests.gd"

const SWORD := "base.map_item.qingshi_short_sword"
const PILL := "base.map_item.t01_0026"

class ResultCounter extends BattleSimulation:
	var result_checks := 0

	func _check_result(at_usec: int) -> void:
		result_checks += 1
		super._check_result(at_usec)

func run() -> void:
	check(registry.load_base_content(), "load registry")
	var catalog := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(), "load formal equipment")
	if failures.is_empty():
		check_preparation()
		check_equipment_recovery()
		check_lethal_order()
		check_status_kill()
		for deadline in ["retreat", "timeout"]: check_lethal_deadline(deadline)
		check_simultaneous_control_end()
		for command in ["manual", "auto", "all", "resume"]: check_command_kill(command)
		for control in [false, true]:
			check_simultaneous_restore(control)
			check_first_pill(control)
		for status in ["流血", "灼烧", "驱散"]: check_pool_refresh(status)
		for buff in ["轻灵", "坚韧"]: check_dispel_expiry(buff)
		check_falcon_dispel()
		for deferred in [false, true]:
			for remainder in [0, 1]: check_thunder_dispel(deferred, remainder)
		check_dispel_new_layers()
		for mode in ["manual", "empty", "freeze", "flight", "pause"]: check_batches(mode)
		check_after_impact()
		check_frozen_caster_in_flight()
		for caster_dies in [false, true]: check_lethal_during_flight(caster_dies)
		check_spell_after_spirit_recovery()
		check_last_resource_use()
		check_idle_draw_detection()
		for weapon_at in [8_300_000, 8_350_000, 8_400_000]: check_frost_lock_batch(weapon_at)
		for linked in [false, true]: check_cloth_recovery(linked)
		check_listener_injury()
		check_actual_injury_fee()
		for previous in [false, true]:
			for affordable in [false, true]: check_tax_injury(previous, affordable)
		for free_spell in [false, true]: check_union_injury(free_spell)
	print("SETTLEMENT ORDER: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

func check_preparation() -> void:
	var player := actor("player")
	check(player.inventory.add_item("pill", PILL, Vector2i.ZERO), "equip pill in preparation")
	var enemy := actor("enemy")
	check(enemy.inventory.add_item("sword", SWORD, Vector2i.ZERO), "equip enemy sword")
	var sim := BattleSimulation.new([player], [enemy], registry)
	player.hp -= 8
	sim._wake_items(0)
	check(not player.inventory.get_instance("pill").is_empty(), "ready pill waits throughout preparation")
	check(sim.start() and player.inventory.get_instance("pill").is_empty(), "ready pill activates on battle start")

func check_cloth_recovery(linked: bool) -> void:
	var wearer := actor("wearer")
	check(wearer.inventory.add_item("body", "base.map_item.coarse_cloth_armor", Vector2i(1, 1)), "equip cloth armor")
	check(wearer.inventory.add_item("arm", "base.map_item.t01_0014", Vector2i(0, 1)), "equip bracer")
	check(wearer.inventory.add_item("leg", "base.map_item.t01_0015", Vector2i(2 if linked else 3, 1)), "equip greaves")
	check(wearer.inventory.add_item("weapon", SWORD, Vector2i(5, 0)), "equip sword to spend recovered stamina")
	var sim := BattleSimulation.new([wearer], [actor("opponent")], registry)
	check(sim.start(), "ordinary encounter starts")
	check(not sim.timeline.has_future_action("body", 0), "full stamina needs no linked recovery")
	wearer.stamina = 0
	wearer.armor = wearer.maximum("armor")
	sim.advance(3.999999)
	if not linked:
		check(sim.state.result == "draw", "broken set and exhausted sword yield a draw")
		return
	check(not sim.state.is_finished() and wearer.stamina == 0, "wait for linked armor even at full armor")
	sim.advance(0.000001)
	check(wearer.stamina == 2, "linked body restores two stamina at four seconds")
	sim.advance(1.5)
	check(sim.state.item_runtime.weapon.activation_count == 1 and wearer.stamina == 0, "recovered stamina funds the 5.5s attack")

func check_listener_injury() -> void:
	var wearer := actor("wearer")
	var source := actor("source")
	learn(source, "base.cultivation_book.earth_03", 3, "伤深养韧")
	check(wearer.inventory.add_item("sleeve", "base.map_item.expansion_tingyuxiu", Vector2i.ZERO), "equip Tingyu sleeve")
	wearer.definition.innate_armor_capacity = 30
	check(wearer.inventory.add_item("case", "base.map_item.expansion_xukexia", Vector2i(1, 0)), "equip paid barrier-break listener")
	check(wearer.inventory.add_item("weapon", SWORD, Vector2i(3, 0)), "equip sword to keep encounter active")
	var sim := BattleSimulation.new([wearer], [source], registry)
	check(sim.start(), "start listener encounter")
	sim.timeline.set_mode("weapon", false)
	sim.advance(8.0)
	for payment in range(1, 5):
		var at := sim.state.time_usec
		sim.t01.apply_status(wearer, "重伤", 2, source, at)
		sim.advance(1.0)
		at = sim.state.time_usec
		wearer.barrier = 0
		wearer.armor = 0
		var fee := sim.t01.costs(wearer, sim._definitions["case"], at)
		var spirit_before := wearer.spirit
		wearer.spirit = 0
		sim.equipment.dispatch(wearer, "barrier_broken", at, {})
		check(wearer.armor == 0 and sim.cultivation.counters.get("source:injury", 0) == payment - 1, "unaffordable listener does not count")
		sim.equipment.dispatch(wearer, "spell", at, {})
		check(wearer.barrier == 3 and wearer.spirit == 0 and sim.cultivation.counters.get("source:injury", 0) == payment - 1, "free sleeve works without counting a payment")
		wearer.spirit = spirit_before
		sim.equipment.dispatch(wearer, "barrier_broken", at, {})
		check(fee.y > 1 and is_equal_approx(spirit_before - wearer.spirit, fee.y) and wearer.armor > 0, "listener pays and supplies armor")
		sim.equipment.dispatch(wearer, "barrier_broken", at, {})
		check(sim.cultivation.counters.get("source:injury", 0) == payment and sim.t01.layers(source, "坚韧") == int(payment == 4), "only actual listener payment counts once")
		sim.advance(8.0)

func check_actual_injury_fee() -> void:
	var sim := battle()
	var wearer: PartyMemberState = sim.state.teams[0][0]
	var source: PartyMemberState = sim.state.teams[1][0]
	learn(source, "base.cultivation_book.earth_03", 3, "伤深养韧")
	sim.advance(5.5)
	sim.t01.apply_status(wearer, "重伤", 2, source, sim.state.time_usec)
	sim.advance(1)
	wearer.temporary_effects.discount = {"talisman":true, "kind":"stamina_reduction", "value":0.96, "until":20_000_000}
	var before := wearer.stamina
	check(sim.timeline.request("weapon"), "request discounted attack")
	check(is_equal_approx(before - wearer.stamina, 0.2) and sim.cultivation.counters.get(source.id + ":injury",0) == 1, "rounded surcharge counts when the price actually rises")
	sim.advance(5.5)
	sim.t01.apply_status(wearer, "重伤", 1, source, sim.state.time_usec)
	sim.advance(1)
	before = wearer.stamina
	check(sim.timeline.request("weapon"), "request second discounted attack")
	check(is_equal_approx(before - wearer.stamina, 0.1) and sim.cultivation.counters.get(source.id + ":injury",0) == 1, "positive payment rounded to the same price gives no injury credit")

func check_tax_injury(previous: bool, affordable: bool) -> void:
	var sim := battle("base.spell.earth_07")
	var caster: PartyMemberState = sim.state.teams[0][0]
	var payer: PartyMemberState = sim.state.teams[1][0]
	learn(caster, "base.cultivation_book.earth_03", 3, "伤深养韧")
	learn(payer, "base.cultivation_book.earth_03", 3, "伤深养韧")
	sim.advance(9.0)
	# A different origin makes a post-tax lookup observably wrong.
	if previous: sim.t01.apply_status(payer, "重伤", 2, payer, sim.state.time_usec)
	sim.advance(1.0)
	var old_injury := sim.t01.active_injury(payer, sim.state.time_usec)
	check((old_injury > 0) == previous, "only the earlier injury is active when the price is set")
	var taxed_cost := 3.0 + old_injury
	payer.stamina = taxed_cost if affordable else taxed_cost - 0.1
	var before := payer.stamina
	sim.timeline.request("enemy_weapon")
	check(sim.state.item_runtime.enemy_weapon.activation_count == int(affordable) and is_equal_approx(before - payer.stamina, taxed_cost if affordable else 0.0), "only the affordable taxed weapon pays")
	check(sim.cultivation.status_source(payer, "重伤") == caster and sim.t01.layers(payer, "重伤") == old_injury + 3, "tax applies its new injury on either outcome")
	check(sim.cultivation.counters.get(caster.id + ":injury", 0) == 0 and sim.cultivation.counters.get(payer.id + ":injury", 0) == int(previous and affordable), "credit the source of the surcharge actually paid")

func check_union_injury(free_spell: bool) -> void:
	var sim := battle("base.spell.metal_08", "主兵")
	var payer: PartyMemberState = sim.state.teams[0][0]
	var source: PartyMemberState = sim.state.teams[1][0]
	learn(source, "base.cultivation_book.earth_03", 3, "伤深养韧")
	check(payer.inventory.add_item("second", SWORD, Vector2i(1,3)), "equip second participating sword")
	sim.attach(payer, 0, "second", false)
	sim.timeline.set_mode("second", false)
	sim.advance(5.0)
	sim.t01.apply_status(payer, "重伤", 2, source, sim.state.time_usec)
	sim.advance(1.0)
	if free_spell: payer.temporary_effects.discount = {"talisman":true, "kind":"spirit_reduction", "value":1.0, "until":20_000_000}
	payer.stamina = 10
	payer.spirit = 20
	check(sim.timeline.request("spell"), "union can activate with both participating swords")
	var paid := Vector2(10 - payer.stamina, 20 - payer.spirit)
	check(is_equal_approx(paid.x, 4.6) and (paid.y == 0 if free_spell else paid.y > sim._definitions.spell.spirit_cost), "union pays two separately rounded injured sword fees and the spell price: %s" % paid)
	check(sim.cultivation.counters.get(source.id + ":injury", 0) == 1, "one union credits once even when only the participating weapons cost more")

func check_equipment_recovery() -> void:
	var player := actor("player")
	check(player.inventory.add_item("skin", "base.organ.yanbilingyuan_yanwenyuanpi", Vector2i.ZERO), "equip periodic recovery")
	check(player.inventory.add_item("sword", SWORD, Vector2i(1, 0)), "equip sword alongside recovery")
	var sim := BattleSimulation.new([player], [actor("enemy")], registry)
	check(sim.start(), "start periodic recovery battle")
	sim.timeline.change_cd("sword", 6_000_000 - sim.timeline.remaining("sword"), 0)
	player.stamina = 0
	sim.advance(6)
	var events := sim.drain_events()
	check(events.any(func(e): return e.kind == "item_activation_failed" and e.reason == "insufficient_resources" and e.at_usec == 6_000_000), "active fee is checked before same-time equipment recovery")
	check(player.stamina == 6 and sim.state.item_runtime.sword.activation_count == 0, "later recovery preserves stamina for the next round")
	check(sim.timeline.remaining("sword") == 5_500_000, "unpaid weapon waits a full rotation")
	sim.advance(5.5)
	check(sim.state.item_runtime.sword.activation_count == 1, "next rotation can use recovered stamina")

func check_lethal_order() -> void:
	var player := actor("player")
	var enemy := actor("enemy")
	check(player.inventory.add_item("first", SWORD, Vector2i.ZERO), "place first sword")
	check(player.inventory.add_item("second", SWORD, Vector2i(1, 0)), "place second sword")
	check(player.inventory.add_item("pill", PILL, Vector2i(2, 0)), "place first-ready pill")
	var sim := BattleSimulation.new([player], [enemy], registry)
	check(sim.start(), "start lethal fixture")
	sim.advance(5.49)
	player.hp -= 8
	enemy.hp = 1
	var stamina_before := player.stamina
	var first_fee := sim.t01.costs(player, registry.get_item(SWORD), sim.state.time_usec)
	sim.t01.forced_rolls.assign([0.0, 0.9])
	sim.drain_events()
	sim.advance(0.01)
	var events := sim.drain_events()
	var actions := events.filter(func(e): return e.kind == "item_activated").map(func(e): return e.instance_id)
	check(actions == ["first"] and not player.inventory.get_instance("pill").is_empty(), "a lethal action preserves the subsequent pill and stops the second sword")
	check(is_equal_approx(stamina_before - player.stamina, first_fee.x), "only the lethal weapon pays")
	check(sim.state.result == "victory" and events.back().kind == "finished", "victory closes the lethal batch")

func check_status_kill() -> void:
	var sim := battle()
	var player: PartyMemberState = sim.state.teams[0][0]
	var enemy: PartyMemberState = sim.state.teams[1][0]
	sim.timeline.set_mode("weapon", true)
	sim.advance(4.5)
	enemy.hp = 1
	sim.t01.apply_status(enemy, "流血", 2, player, sim.state.time_usec)
	var initial := player.stamina
	sim.advance(1)
	check(sim.state.result == "victory" and sim.state.finished_at_usec == 5_500_000, "lethal status decides the due timestamp")
	check(sim.state.item_runtime.weapon.activation_count == 0 and player.stamina == initial, "no weapon or fee after lethal status")

func check_lethal_deadline(deadline: String) -> void:
	var player := actor("player")
	var enemy := actor("enemy")
	if deadline == "timeout": enemy.definition.battle_time_limit_seconds = 6
	check(player.inventory.add_item("weapon", SWORD, Vector2i.ZERO), "equip deadline weapon")
	var sim := BattleSimulation.new([player], [enemy], registry)
	check(sim.start(), "start " + deadline)
	sim.timeline.change_cd("weapon", 6_000_000 - sim.timeline.remaining("weapon"), 0)
	sim.advance(3)
	if deadline == "retreat": check(sim.request_retreat(), "schedule retreat at six seconds")
	enemy.hp = 1
	sim.t01.forced_rolls.assign([0.0, 0.9])
	sim.advance(3)
	check(sim.state.finish_reason == "victory" and sim.state.finished_at_usec == 6_000_000, "lethal hit precedes " + deadline)

func check_simultaneous_control_end() -> void:
	for paralysis_ends in [false, true]:
		var sim := battle()
		var player: PartyMemberState = sim.state.teams[0][0]
		sim.timeline.set_mode("weapon", true)
		sim.advance(4.5 if paralysis_ends else 5.0)
		var at := sim.state.time_usec
		sim.t01.paralyze(player, at)
		sim.timeline.apply_control(player, "weakness", "all", 5_500_000 - at, "test", at)
		sim.advance((5_500_000 - at) / 1e6)
		check(sim.timeline.remaining("weapon") == 5_500_000, "control update preserves a real rotation boundary")
		check(sim.state.item_runtime.weapon.activation_count == int(paralysis_ends), "paralysis endpoint with concurrent control expiry=" + str(paralysis_ends))

func check_command_kill(command: String) -> void:
	var sim := battle()
	var player: PartyMemberState = sim.state.teams[0][0]
	sim.advance(5.5)
	sim.state.teams[1][0].hp = 1
	sim.t01.forced_rolls.assign([0.0, 0.9])
	var manager := GameManager.new()
	manager.simulation = sim
	manager.party.assign([player])
	var events: Array = []
	manager.presentation_events.connect(func(batch): events.append_array(batch))
	match command:
		"manual": check(manager.activate_manual("weapon"), "manual command accepted")
		"auto": check(manager.set_item_automatic("weapon", true), "automatic command accepted")
		"all": manager.set_all_automatic(true)
		"resume":
			manager.toggle_pause()
			manager.set_item_automatic("weapon", true)
			manager.toggle_pause()
	check(sim.state.result == "victory" and sim.state.finished_at_usec == 5_500_000, command + " resolves lethal damage before return")
	check(events.filter(func(e): return e.kind == "finished").size() == 1, command + " publishes result immediately")
	manager._process(0.5)
	check(events.filter(func(e): return e.kind == "finished").size() == 1, command + " publishes only once")
	manager.free()

func check_simultaneous_restore(control: bool) -> void:
	var sim := battle()
	var player: PartyMemberState = sim.state.teams[0][0]
	sim.timeline.set_mode("weapon", true)
	sim.advance(4.5)
	player.stamina = 1
	check(sim.t01.apply_status(player, "润脉", 2, player, 4_500_000), "schedule resource recovery")
	if control: sim.timeline.apply_control(sim.state.teams[1][0], "freeze", "enemy_weapon", 1_000_000, "test", 4_500_000)
	sim.advance(1)
	check(sim.state.item_runtime.weapon.activation_count == 1 and player.stamina == 2, "recovery precedes the fee with control=" + str(control))

func check_first_pill(control: bool) -> void:
	var sim := battle()
	var player: PartyMemberState = sim.state.teams[0][0]
	sim.clock.paused = true
	check(player.inventory.add_item("pill", PILL, Vector2i.ZERO), "insert first-ready pill")
	sim.attach(player, 0, "pill", true)
	sim.clock.paused = false
	sim.advance(2.5)
	if control: sim.t01.paralyze(player, sim.state.time_usec)
	sim.advance(0.5)
	check(sim.timeline.remaining("pill", true) == 0 and sim.timeline.remaining("pill") == 0, "entry ending does not consume a rotation with paralysis=" + str(control))
	player.hp -= 8
	sim.advance(0.5)
	if control: check(player.inventory.get_instance("pill").is_empty(), "first pill can be used when paralysis ends")

func check_pool_refresh(status: String) -> void:
	for at_endpoint in [false, true]:
		var sim := battle()
		var player: PartyMemberState = sim.state.teams[0][0]
		var enemy: PartyMemberState = sim.state.teams[1][0]
		sim.t01.apply_status(enemy, status, 2, player, 0)
		if status == "驱散": sim.advance(1)
		var expiry: int = enemy.combat_statuses[status].expires
		var at := expiry if at_endpoint else expiry - 100_000
		sim.t01.apply_status(enemy, status, 1, player, at)
		check(sim.t01.layers(enemy, status) == (1 if at_endpoint else 3), status + " reapplication at endpoint=" + str(at_endpoint))

func check_dispel_expiry(buff: String) -> void:
	for at_endpoint in [false, true]:
		var sim := battle()
		var player: PartyMemberState = sim.state.teams[0][0]
		sim.t01.apply_status(player, "驱散", 2, sim.state.teams[1][0], 0)
		# The endpoint case deliberately applies before the queued expiry at 6s.
		sim.advance(5.999999 if at_endpoint else 5.9)
		var at := 6_000_000 if at_endpoint else 5_900_000
		sim.t01.apply_status(player, buff, 1, player, at)
		var opposed: bool = buff == "轻灵" and not at_endpoint
		check(sim.t01.layers(player, buff) == (0 if opposed else 1), "timely opposition for " + buff + " at endpoint=" + str(at_endpoint))
		var expected_dispel := 0 if at_endpoint else (1 if opposed else 2)
		check(sim.t01.layers(player, "驱散") == expected_dispel, "held dispel cannot wake after expiry for " + buff)
		if not at_endpoint:
			sim.advance(0.1)
			check(sim.t01.layers(player, "驱散") == (0 if opposed else 2), "original deadline after " + buff)
			sim.advance(0.9)
			check(sim.t01.layers(player, buff) == 0 and sim.t01.layers(player, "驱散") == (0 if opposed else 1), "only a surviving buff triggers removal one second later")

func check_falcon_dispel() -> void:
	var player := actor("player")
	learn(player, "base.cultivation_book.wind_05", 7)
	check(player.inventory.add_item("spell", "base.spell.wind_08", Vector2i.ZERO), "equip Qingfeng Dichen")
	var falcon := PartyMemberState.new(registry.get_enemy("base.enemy.lanlinglingsun"), registry)
	falcon.equip_definition_loadout()
	var sim := BattleSimulation.new([player], [falcon], registry)
	check(sim.start(), "start formal falcon encounter")
	sim.t01.forced_rolls.resize(120)
	sim.t01.forced_rolls.fill(0.1)
	sim.advance(10.4)
	check(sim.t01.layers(falcon, "驱散") == 8 and falcon.combat_statuses["驱散"].expires == 14_400_000, "wind spell establishes falcon deadline from contact at 8.4s")
	sim.advance(0.1)
	check(sim.t01.layers(falcon, "驱散") == 3 and sim.t01.layers(falcon, "轻灵") == 0, "wing buff offsets five layers")
	sim.advance(3.899999)
	check(sim.t01.layers(falcon, "驱散") == 3, "three layers survive until just before 14.4s")
	sim.advance(0.000001)
	check(sim.t01.layers(falcon, "驱散") == 0, "falcon loses remaining dispel at exactly 14.4s")

func check_thunder_dispel(deferred: bool, remainder: int) -> void:
	var sim := battle()
	var player: PartyMemberState = sim.state.teams[0][0]
	var enemy: PartyMemberState = sim.state.teams[1][0]
	sim.t01.apply_status(player, "驱散", 2, enemy, 0)
	sim.advance(5.9)
	var at := sim.state.time_usec
	if deferred:
		# One real hit breaks four weakened shields. Each break grants three
		# layers of 回蕴; conversion waits for the end of the whole attack.
		learn(player, "base.cultivation_book.thunder_03", 1, "回蕴")
		player.thunder_shields.assign([0.1, 0.1, 0.1, 0.1])
		sim.t01.apply_status(player, "雷印", 2 - remainder, enemy, at)
		sim.t01.forced_rolls.assign([0.0, 0.9])
		check(sim.timeline.request("enemy_weapon"), "enemy weapon triggers shield-break recharge")
	else:
		# Two opposing marks split a single grant across multiple chunks.
		sim.t01.apply_status(player, "雷印", 2, enemy, at)
		sim.t01.apply_status(player, "雷蕴", 12 + remainder, player, at)
	check(player.thunder_shields.size() == 1 and sim.t01.layers(player, "雷蕴") == remainder, "shield formation leaves the expected dispellable layers")
	sim.advance(0.1)
	var expected_dispel := 2 if remainder > 0 else 0
	check(sim.t01.layers(player, "驱散") == expected_dispel, "original dispel deadline, deferred=%s remainder=%d" % [deferred, remainder])
	sim.advance(0.9)
	check(sim.t01.layers(player, "驱散") == maxi(0, expected_dispel - remainder) and sim.t01.layers(player, "雷蕴") == 0, "dispel processes only surviving thunder after one second")
	check(player.thunder_shields.size() == 1, "formed shield survives dispel")

func check_dispel_new_layers() -> void:
	var sim := battle()
	var player: PartyMemberState = sim.state.teams[0][0]
	var enemy: PartyMemberState = sim.state.teams[1][0]
	sim.t01.apply_status(player, "驱散", 2, enemy, 0)
	sim.advance(5.9)
	sim.t01.apply_status(player, "驱散", 1, enemy, sim.state.time_usec)
	sim.advance(0.1)
	check(sim.t01.layers(player, "驱散") == 3, "new dispel layers wake the held remainder before expiry")
	sim.advance(0.9)
	check(player.combat_statuses["驱散"].expires == 11_900_000, "new layers get a fresh hold only after their one-second tick")

func check_batches(mode: String) -> void:
	var sim := battle("base.spell.fire_01")
	var player: PartyMemberState = sim.state.teams[0][0]
	sim.settlement_interval_usec = 500_000
	var in_flight := mode in ["flight", "pause"]
	if mode == "empty": player.spirit = 0
	if mode == "freeze": sim.timeline.apply_control(player, "freeze", "spell", 6_000_000, "test", 0)
	sim.timeline.set_mode("spell", mode != "manual")
	sim.timeline.change_cd("weapon", 4_200_000 - sim.timeline.remaining("weapon"), 0)
	sim.timeline.set_mode("weapon", true)
	sim.advance(4)
	sim.advance(0.3)
	check(sim.state.item_runtime.weapon.activation_count == 0, mode + " ordinary attack waits at 4.3")
	check(sim.cultivation.pending_impacts == int(in_flight), mode + " correct pending flight")
	if mode == "pause":
		var manager := GameManager.new()
		manager.simulation = sim
		manager.party.assign([player])
		manager.toggle_pause()
		check(sim.clock.paused and sim.state.time_usec == 4_300_000 and sim.state.item_runtime.weapon.activation_count == 1, "pause flushes 4.2 weapon")
		check(sim.cultivation.pending_impacts == 1, "pause preserves 4.4 impact")
		manager.toggle_pause()
		manager.free()
	sim.advance(0.1)
	check(sim.state.item_runtime.weapon.activation_count == int(in_flight) and sim.cultivation.pending_impacts == 0, mode + " only a real impact flushes 4.2 at 4.4")
	sim.advance(0.1)
	check(sim.state.item_runtime.weapon.activation_count == 1, mode + " weapon settled once by 4.5")

func check_after_impact() -> void:
	var sim := battle("base.spell.fire_01")
	sim.settlement_interval_usec = 500_000
	sim.timeline.set_mode("spell", true)
	sim.timeline.change_cd("weapon", 4_450_000 - sim.timeline.remaining("weapon"), 0)
	sim.timeline.set_mode("weapon", true)
	sim.advance(4)
	check(sim.cultivation.pending_impacts == 1, "launch before advancing across the impact")
	sim.advance(0.47)
	check(sim.cultivation.pending_impacts == 0 and sim.state.time_usec == 4_400_000, "settle only through the actual impact between batches")
	check(sim.state.item_runtime.weapon.activation_count == 0, "weapon due after impact waits")
	sim.advance(0.03)
	check(sim.state.item_runtime.weapon.activation_count == 1, "next regular batch settles the later weapon")

func check_frozen_caster_in_flight() -> void:
	var sim := battle("base.spell.fire_01")
	var player: PartyMemberState = sim.state.teams[0][0]
	var target: PartyMemberState = sim.state.teams[1][0]
	sim.settlement_interval_usec = 500_000
	sim.timeline.set_mode("spell", true)
	sim.advance(4.1, true)
	check(sim.cultivation.pending_impacts == 1, "one projectile before freezing the caster")
	sim.timeline.apply_control(player, "freeze", "all", 1_000_000, "test", sim.state.time_usec)
	var hp := target.hp
	sim.t01.forced_rolls.assign([0.0])
	sim.advance(0.299999)
	check(target.hp == hp and sim.cultivation.pending_impacts == 1, "frozen caster's projectile remains in flight")
	sim.advance(0.000001)
	var impacts := sim.drain_events().filter(func(e): return e.kind == "spell_impact")
	check(impacts.size() == 1 and impacts[0].at_usec == 4_400_000 and target.hp < hp and player.frozen_until > 4_400_000, "projectile lands once while caster remains frozen")

func check_lethal_during_flight(caster_dies: bool) -> void:
	var sim := battle("base.spell.fire_01")
	var victim: PartyMemberState = sim.state.teams[0 if caster_dies else 1][0]
	var weapon := "enemy_weapon" if caster_dies else "weapon"
	sim.settlement_interval_usec = 500_000
	sim.timeline.set_mode("spell", true)
	sim.timeline.change_cd(weapon, 4_200_000 - sim.timeline.remaining(weapon), 0)
	sim.timeline.set_mode(weapon, true)
	sim.advance(4)
	check(sim.cultivation.pending_impacts == 1, "spell launched before lethal weapon")
	victim.hp = 1
	sim.t01.forced_rolls.assign([0.0, 0.9])
	sim.advance(0.4)
	sim.advance(0.6)
	var events := sim.drain_events()
	check(sim.state.result == ("defeat" if caster_dies else "victory") and sim.state.finished_at_usec == 4_200_000, "weapon decides battle before contact")
	check(sim.queue.size() == 0 and sim._spell_deadlines.is_empty() and sim.cultivation.pending_impacts == 0, "finish clears pending projectile and deadlines")
	check(events.any(func(e): return e.kind == "spell_launch") and not events.any(func(e): return e.kind == "spell_impact" or (e.kind == "damage" and e.get("item_id") == "base.spell.fire_01")), "no spell damage or impact after lethal weapon")

func check_spell_after_spirit_recovery() -> void:
	var sim := battle("base.spell.fire_01")
	var player: PartyMemberState = sim.state.teams[0][0]
	player.spirit = 0
	sim.settlement_interval_usec = 500_000
	sim.timeline.set_mode("spell", true)
	sim.timeline.change_cd("weapon", 4_200_000 - sim.timeline.remaining("weapon"), 0)
	sim.timeline.set_mode("weapon", true)
	sim.advance(3.6, true)
	sim.t01.apply_status(player, "润脉", 8, player, sim.state.time_usec)
	sim.advance(0.8)
	check(sim.state.item_runtime.spell.activation_count == 0 and sim.state.item_runtime.weapon.activation_count == 0, "unfunded spell leaves ordinary weapon for the next batch")
	sim.advance(0.1)
	check(sim.state.item_runtime.weapon.activation_count == 1 and player.spirit == 0, "4.5 batch settles the ordinary weapon before recovery")
	sim.advance(0.499999)
	check(sim.state.item_runtime.spell.activation_count == 0, "ordinary recovery waits for its batch")
	sim.t01.forced_rolls.assign([0.0])
	sim.advance(0.000001)
	var events := sim.drain_events()
	var launches := events.filter(func(e): return e.kind == "spell_launch")
	var impacts := events.filter(func(e): return e.kind == "spell_impact")
	check(launches.size() == 1 and launches[0].at_usec == 4_600_000, "recovered spirit funds exactly one launch at the recovery timestamp")
	check(impacts.size() == 1 and impacts[0].at_usec == 5_000_000 and sim.cultivation.pending_impacts == 0, "subsequent arrival resolves in the same batch")

func check_frost_lock_batch(weapon_at: int) -> void:
	var sim := battle("base.spell.water_07")
	sim.settlement_interval_usec = 500_000
	sim.timeline.change_cd("spell", 150_000, 0)
	sim.timeline.set_mode("spell", true)
	sim.timeline.change_cd("weapon", weapon_at - sim.timeline.remaining("weapon"), 0)
	sim.timeline.set_mode("weapon", true)
	sim.t01.forced_rolls.assign([0.0, 0.9, 0.0, 0.9])
	sim.advance(8.15)
	check(sim.cultivation.pending_impacts == 1 and sim.state.time_usec == 8_150_000, "off-batch frost lock launch")
	sim.advance(0.199999)
	check(sim.state.item_runtime.weapon.activation_count == 0 and sim.cultivation.pending_impacts == 1, "no extra settlement before frost lock contact")
	sim.advance(0.000001)
	check(sim.state.item_runtime.weapon.activation_count == int(weapon_at <= 8_350_000), "only weapons due by contact settle at 8.35")
	sim.advance(0.15)
	var events := sim.drain_events()
	var impacts := events.filter(func(e): return e.kind == "spell_impact")
	var weapons := events.filter(func(e): return e.kind == "item_activated" and e.get("instance_id") == "weapon")
	check(impacts.size() == 1 and impacts[0].at_usec == 8_350_000 and weapons.size() == 1 and weapons[0].at_usec == weapon_at, "regular weapon and frost lock retain their individual timestamps")
	if weapon_at == 8_350_000 and weapons.size() == 1 and impacts.size() == 1:
		check(events.find(weapons[0]) < events.find(impacts[0]), "same-time weapon timer wakes the ready action before the queued arrival")

func check_last_resource_use() -> void:
	for manual in [false, true]:
		var player := actor("test.caster")
		learn(player, "base.cultivation_book.fire_04", 5)
		check(player.inventory.add_item("spell", "base.spell.fire_03", Vector2i.ZERO), "place spell first")
		check(player.inventory.add_item("seal", "base.map_item.talisman_chiyanfu", Vector2i(2,0)), "place manual seal")
		check(player.inventory.add_item("jug", "base.map_item.expansion_lixuehu", Vector2i(4,0)), "place recovery last")
		player.spirit = 0
		var sim := BattleSimulation.new([player], [actor("test.target")], registry)
		sim.settlement_interval_usec = 500_000
		sim.timeline.set_mode("jug", not manual)
		check(sim.start(), "same-time resources")
		sim.advance(8)
		if manual:
			# Preflight can pay. The earlier automatic spell wins the same wake.
			player.spirit = 10
			check(not sim.timeline.request("seal"), "manual seal loses resource contest")
			check(not sim.timeline.timers.seal.request, "failed command leaves no request")
			player.spirit = 10
			sim._wake_items(sim.state.time_usec)
			check(not player.inventory.get_instance("seal").is_empty(), "later recovery cannot consume the seal")
			check(sim.timeline.request("seal") and player.inventory.get_instance("seal").is_empty(), "fresh request consumes once")
		else:
			check(player.spirit == 4 and sim.state.item_runtime.spell.activation_count == 1, "later jug funds waiting spell immediately")
			sim._wake_items(sim.state.time_usec)
			var launches := sim.drain_events().filter(func(e): return e.kind == "spell_launch")
			check(launches.size() == 1 and launches[0].at_usec == 8_000_000, "resume cannot add a second cast")

func check_idle_draw_detection() -> void:
	for remove in [false, true]:
		var player := actor("test.idle")
		check(player.inventory.add_item("sword", SWORD, Vector2i.ZERO), "equip only attack")
		var sim := ResultCounter.new([player], [actor("test.opponent")], registry)
		sim.settlement_interval_usec = 500_000
		check(sim.start(), "idle encounter")
		var before := sim.result_checks
		for i in 60: sim.advance(1.0/60)
		check(sim.result_checks == before and not sim.state.is_finished(), "no per-frame draw scan")
		if remove: sim.detach("sword")
		else: player.stamina = 0
		sim.advance(0, true)
		check(sim.state.result == "draw" and sim.state.time_usec == 1_000_000, "edit or resource loss rechecks before time advances")
