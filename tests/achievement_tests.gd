extends SceneTree
const A = preload("res://scripts/core/game_achievements.gd")
const Controller = preload("res://scripts/map/map_achievement_controller.gd")
const OUT := "res://artifacts/achievements-20261127/tests/"
var checks := 0
var failures := 0
var registry := ContentRegistry.new()
var state: MapLoadoutState

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func actor() -> PartyMemberState:
	var raw := registry.get_character("base.character.chen_yu").duplicate(true)
	raw.max_hp = 500
	raw.max_stamina = 300
	raw.max_spirit = 300
	raw.cultivation_rank = "base.cultivation.qi_refining"
	var member := PartyMemberState.new(raw, registry)
	member.board = null
	member.reset_resources()
	member.inventory = InventoryState.new(registry, Vector2i(8, 8))
	return member

func fresh() -> MapLoadoutState:
	registry=ContentRegistry.new()
	check(registry.load_base_content(),"fresh registry")
	var result := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(result.error.is_empty(),"create: "+result.error)
	var s: MapLoadoutState=result.state
	check(MapLoadoutStore.load_into(s,"").is_empty(),"initialize")
	s.is_test_save=false
	s.growth=CultivationGrowth.initial(0)
	s.growth.resources={"hp":4000,"stamina":3000,"spirit":0}
	s.achievements=A.initial()
	return s

func model_checks() -> void:
	check(A.validation_error().is_empty(),"catalog validates")
	var full := A.initial()
	var count := 0
	for row: Dictionary in A.catalog().entries:
		for tier: Dictionary in row.tiers:
			count+=1
			full.unlocked[tier.id]={"day":0,"legacy":false}
	check(count==69 and A.catalog().entries.size()==22,"22 series/69 tiers")
	check(A.valid(full),"full ledger")
	# Keep the authored future totals checked separately from currently active rewards.
	var designed := {}
	for key in A.BONUSES: designed[key] = 0
	for row: Dictionary in A.catalog().entries:
		for tier: Dictionary in row.tiers:
			for key: String in tier.reward: designed[key] += int(tier.reward[key])
	var bonuses := A.bonuses(full)
	var expected := {"hp_flat":90,"stamina_flat":130,"spirit_flat":85,"resource_bp":900,"cultivation_bp":1000,"experience_bp":1000,"damage_bp":2000,"crit_bp":300,"evasion_bp":450,"alchemy_bp":1000,"hp_regen_bp":10,"stamina_regen_bp":10,"spirit_regen_bp":10}
	check(designed==expected,"all-future total bonuses")
	expected.merge({"spirit_flat":30,"resource_bp":0,"cultivation_bp":500,"experience_bp":300,"crit_bp":100,"evasion_bp":300},true)
	check(bonuses==expected and A.has_inactive_receipts(full),"unpublished receipts never contribute")
	check(is_equal_approx(A.alchemy_extra_chance(full,.1),.2),"alchemy 10%+10pp=20%")
	check(A.maxima(state.growth,full).spirit==0,"mortal spirit stays zero")
	var qi := CultivationGrowth.initial(1)
	var bare := CultivationGrowth.maxima(qi)
	var maximum := A.maxima(qi,full)
	for key in ["hp","stamina","spirit"]:
		check(maximum[key]==bare[key]+expected[key+"_flat"],"bare-base bonus "+key)
	var broken := full.duplicate(true);broken.counters.kills=-1
	check(not A.valid(broken),"reject negative counter")
	broken=full.duplicate(true);broken.counters.kills=1.5
	check(not A.valid(broken),"reject fractional counter")
	broken=full.duplicate(true);broken.unlocked["unknown"]={}
	check(not A.valid(broken),"reject unknown achievement")
	broken=full.duplicate(true);broken.recovery_fraction.hp=10000
	check(not A.valid(broken),"fraction bound")
	var before := state.snapshot()
	var invalid := before.duplicate(true);invalid.achievements=broken
	check(not state.restore(invalid).is_empty() and state.snapshot()==before,"bad ledger restore is atomic")
	var legacy := before.duplicate(true);legacy.erase("achievements");legacy.save_info={"playtime_ms":36000000}
	check(state.restore(legacy).is_empty(),"old save migrates")
	check(state.achievements.counters.playtime_ms==36000000 and state.achievements.counters.kills==0,"old history only from recorded clock")
	check(not state.achievements.unlocked.has("base.achievement.playtime.1"),"old time waits for explicit claim")
	state=fresh()
	state.achievements.counters.kills=200
	A.reconcile(state)
	check(A.bonuses(state.achievements).damage_bp==0,"qualified counters do not auto-award")
	check(A.claim(state,"base.achievement.vitality.1").is_empty(),"claim ordinary-kill recovery")
	check(A.claim(state,"base.achievement.kills.1").is_empty(),"claim first damage tier")
	check(A.bonuses(state.achievements).hp_regen_bp==10 and A.bonuses(state.achievements).evasion_bp==0,"200 ordinary kills unlock recovery independently")
	check(A.bonuses(state.achievements).damage_bp==200,"first damage tier")
	state.achievements.counters.kills=10000;A.reconcile(state)
	before=state.snapshot()
	check(not A.claim(state,"base.achievement.kills.2").is_empty() and state.snapshot()==before,"completed card still requires advance")
	for tier_number in range(2,6):
		check(A.advance_tier(state,"base.achievement.kills.%d"%(tier_number-1)).is_empty(),"advance completed damage card")
		check(A.claim(state,"base.achievement.kills.%d"%tier_number).is_empty(),"claim later damage tier")
	check(A.bonuses(state.achievements).damage_bp==2000,"five damage tiers total20%")
	var saved := state.snapshot()
	check(MapLoadoutStore.save(state,OUT+"ledger.json").is_empty(),"save ledger")
	check(MapLoadoutStore.load_into(state,OUT+"ledger.json").is_empty(),"reload ledger")
	check(state.achievements==saved.achievements and A.bonuses(state.achievements).damage_bp==2000,"no repeated bonus on reload")
	state=fresh();state.achievements.counters.herbs=100
	before=state.snapshot()
	var observer:=state.achievements
	check(not MapLoadoutStore.save(state,OUT+"missing/file.json").is_empty(),"failed write")
	check(state.snapshot()==before,"failed write cannot publish unlock")
	check(observer.unlocked==before.achievements.unlocked,"failed write cannot mutate shared observer ledger")
	state=fresh();state.is_test_save=true;state.growth.realm=5
	A.add(state,"kills",10000);A.reconcile(state)
	check(state.achievements.counters.kills==10000 and state.achievements.unlocked.is_empty(),"test saves count progress but still require explicit claim")
	check(A.claim(state,"base.achievement.kills.1").is_empty(),"test saves can claim")
	A.add_kind(state,"enemy_kinds","test.species")
	check(state.achievements.sets.enemy_kinds.has("test.species"),"test saves count distinct kinds")
	check(A.reconcile(state,36000000) and state.achievements.counters.playtime_ms==36000000,"test saves track playtime")
	check(A.advance_tier(state,"base.achievement.kills.1").is_empty(),"test saves can advance claimed tier")
	check(A.claim(state,"base.achievement.vitality.1").is_empty() and A.recover_second(state,A.maxima(state.growth,state.achievements)),"test saves receive claimed recovery effect")
	state=fresh()
	var enemies := [registry.get_enemy("base.enemy.chisong_liaozhu")]
	check(A.record_battle(state,"battle1",enemies,true,10000000),"record victory")
	check(not A.record_battle(state,"battle1",enemies,true,10000000),"duplicate victory rejected")
	check(state.achievements.counters.kills==1 and state.achievements.counters.flawless_kills==1,"qualified flawless kill")
	A.record_battle(state,"dummy",[registry.get_enemy("base.enemy.shilianmukui")],true,40000000)
	check(state.achievements.counters.kills==1 and state.achievements.trial_best_usec==40000000,"dummy only stores best time")
	A.record_battle(state,"variants",[registry.get_enemy("base.enemy.yanbilingyuan_shouxue"),registry.get_enemy("base.enemy.yanbilingyuan_huguo")],false,100)
	check(state.achievements.sets.enemy_kinds.size()==2,"same species variants deduplicate")
	state.achievements=full.duplicate(true)
	var total := 0
	for i in 100: total+=A.experience(state,1)
	check(total==103 and state.achievements.experience_remainder==0,"small experience awards retain fractions")
	total=0
	for i in 100: total+=A.cultivation(state,1)
	check(total==105 and state.achievements.cultivation_remainder==0,"sub-cent cultivation bonus retained")
	var today:=WorldCalendar.current_day(state.calendar)
	state.lodging_bonus={"source_id":"base.lodging.qingshizhen.standard","percent":10,"start_day":today,"expires_day":today+10}
	check(A.cultivation(state,100)==115,"lodging10% plus achievement5% additive")
	check(A.record_alchemy(state,2,"batch1") and not A.record_alchemy(state,2,"batch1"),"future alchemy counts actual pills exactly once")
	var view := A.view(state,true)
	check(view.total==47 and view.effect_count==12,"only 47 current tiers enter denominator")
	view.entries[0].title="changed"
	check(A.catalog().entries[0].title!="changed","view detached from definitions")
	state=fresh();state.achievements=full.duplicate(true)
	state.growth.realm=1;state.growth.resources={"hp":0,"stamina":0,"spirit":0}
	for i in 10: A.recover_second(state,{"hp":67,"stamina":53,"spirit":29})
	check(state.growth.resources=={"hp":67,"stamina":53,"spirit":29},"regen fractional cents retained across10sec")
	state.growth.resources.hp=6699
	A.recover_second(state,{"hp":67,"stamina":53,"spirit":29})
	check(state.growth.resources.hp==6700 and state.achievements.recovery_fraction.hp==0,"cap discards overflow")
	state.growth.realm=0;state.growth.resources.spirit=0
	A.recover_second(state,{"hp":67,"stamina":53,"spirit":29})
	check(state.growth.resources.spirit==0,"mortal regen remains0")

func bonus_save_checks() -> void:
	var player := fresh()
	var day := WorldCalendar.current_day(player.calendar)
	var room := {"source_id":"base.lodging.qingshizhen.standard","percent":10,"start_day":day,"expires_day":day+10}
	var meal := {"item_id":"base.food.qingcha","start_day":day,"expires_day":day+1}
	player.lodging_bonus = room.duplicate()
	player.food_bonus = meal.duplicate()
	var file := OUT+"bonus.json"
	check(MapLoadoutStore.save(player,file).is_empty(),"save valid timed bonuses")
	var good := player.snapshot()
	var digest := FileAccess.get_sha256(file)
	for change: Dictionary in [{"source_id":"base.lodging.ghost"},{"percent":1000000},{"expires_day":day+300},{"start_day":day+4,"expires_day":day+14}]:
		player.lodging_bonus = room.duplicate()
		player.lodging_bonus.merge(change,true)
		check(not MapLoadoutStore.save(player,file).is_empty() and FileAccess.get_sha256(file)==digest and player.cultivation_bonus_percent()==0,"invalid room cannot affect gains or overwrite save")
	player.lodging_bonus = room.duplicate()
	player.food_bonus = {"item_id":meal.item_id,"start_day":day+4,"expires_day":day+5}
	check(not MapLoadoutStore.save(player,file).is_empty() and FileAccess.get_sha256(file)==digest,"future meal cannot be saved")
	check(player.restore(good).is_empty(),"reset live model")
	var raw := good.duplicate(true)
	raw.lodging_bonus.percent = 1000000
	raw.achievements.unlocked["base.achievement.realm.5"] = {"day":day,"legacy":true}
	raw.achievements.unlocked["base.achievement.kills.1"] = {"day":day,"legacy":true}
	var writer := FileAccess.open(file,FileAccess.WRITE)
	writer.store_string(JSON.stringify(raw))
	writer.close()
	digest = FileAccess.get_sha256(file)
	var backup := file+".before-bonus-"+digest.left(16)+".bak"
	check(MapLoadoutStore.load_into(player,file).is_empty(),"repair isolated invalid bonus")
	check(player.lodging_bonus.is_empty() and player.food_bonus==meal and not player.bonus_load_notice.is_empty(),"only the damaged bonus is removed, with notice")
	check(player.achievements.unlocked==raw.achievements.unlocked and A.bonuses(player.achievements).resource_bp==0 and A.bonuses(player.achievements).damage_bp==200,"preserve both receipts but only pay released rewards")
	check(MapLoadoutStore.save(player,file).is_empty() and FileAccess.get_sha256(backup)==digest,"original remains recoverable after rolling backup is replaced")
	check(MapLoadoutStore.load_into(player,file).is_empty() and player.achievements.unlocked==raw.achievements.unlocked,"quarantined receipt round trips")
	raw = good.duplicate(true)
	raw.food_bonus.start_day += 4
	raw.food_bonus.expires_day += 4
	writer = FileAccess.open(file,FileAccess.WRITE)
	writer.store_string(JSON.stringify(raw))
	writer.close()
	check(MapLoadoutStore.load_into(player,file).is_empty() and player.food_bonus.is_empty() and player.lodging_bonus==room,"future meal removed independently")
	check(player.advance_days(4,"test.food").is_empty() and MapFood.modifiers(player).is_empty(),"future meal never activates")

func activity_checks() -> void:
	var s := fresh()
	var snapshot := s.snapshot()
	snapshot.owned_units = {}
	snapshot.placements = []
	var pill := "base.map_item.hemostatic_pill"
	snapshot.owned_units["alchemy.8.0"] = pill
	snapshot.owned_units["alchemy.8.1"] = pill
	snapshot.owned_units["shop.9.0"] = "base.map_item.sinew_pill"
	snapshot.battle_rewards = {"old-ape":{"enemy_id":"base.enemy.yanbilingyuan_shouxue", "drops":[A.FRUIT_DROP]}}
	snapshot.granted_rewards = snapshot.get("granted_rewards", {})
	for receipt_id in ["0.travel_medicine","0.road_repairs","2.night_medicine"]:
		snapshot.granted_rewards["base.map_reward.tudimiao."+receipt_id] = {"item_id":pill,"quantity":1}
	for key in ["brewed_kinds","quick_ape","aid_months"]: snapshot.achievements.sets.erase(key)
	check(s.restore(snapshot).is_empty(), "load pre-expansion activity ledger")
	check(s.achievements.sets.brewed_kinds.keys()==[pill], "only self-brewed stock reinstates a distinct pill")
	check(s.achievements.sets.aid_months.size()==2, "two unique old aid months")
	check(A.claim(s,"base.achievement.swift_ape.1").is_empty(), "recorded unconsumed fruit qualifies either ape")
	var aid = preload("res://scripts/map/tudimiao_mutual_aid.gd")
	var row: Dictionary = aid.entries[0]
	check(s.advance_days(3*30,"test.aid.month").is_empty(), "advance to distinct aid month")
	var funding_error := s.add_reward({"id":"base.map_reward.activity_fixture","item_id":row.requirements[0].item_id,"quantity":4})
	check(funding_error.is_empty(), "fund third aid month: "+funding_error)
	var delivery: Dictionary = aid.deliver(s,"",0,0,aid.month(s))
	check(delivery.error.is_empty(), "real delivery adds third month: "+str(delivery.error))
	check(A.claim(s,"base.achievement.village_aid.1").is_empty(), "third aid month unlocks first tier")
	var n := 0
	for recipe: Dictionary in preload("res://scripts/map/map_alchemy.gd").recipes():
		n += 1
		A.record_alchemy(s, 3, "test.%d"%n, recipe.output_item_id)
	check(s.achievements.sets.brewed_kinds.size()==19, "22 successful recipes give 19 distinct products")
	check(A.claim(s,"base.achievement.pill_variety.1").is_empty(),"claim first distinct pill tier")
	check(not A.claim(s,"base.achievement.pill_variety.3").is_empty(), "twentieth product tier remains unavailable")
	var bonuses := A.bonuses(s.achievements)
	check(bonuses.spirit_flat==5 and bonuses.hp_flat==5 and bonuses.crit_bp==50, "claimed activity rewards stack")
	var loaded := MapLoadoutStore.candidate(s)
	check(loaded.error.is_empty() and loaded.state.achievements==s.achievements, "no replay or loss of migrated and new activity")
	var panel := preload("res://scripts/map/map_achievement_panel.gd").new()
	root.add_child(panel)
	panel.present(A.view(s))
	var series_by_tab := {"battle":"swift_ape","craft":"pill_variety","people":"village_aid"}
	for tab: String in series_by_tab:
		panel.select_category(tab)
		check(panel.cards.has("base.achievement."+series_by_tab[tab]+".1"),"activity card in "+tab)
	check(A.advance_tier(s,"base.achievement.pill_variety.1").is_empty(),"advance first distinct pill tier")
	check(A.claim(s,"base.achievement.pill_variety.2").is_empty() and A.bonuses(s.achievements).spirit_flat==10,"second distinct pill tier stacks")
	check(A.advance_tier(s,"base.achievement.pill_variety.2").is_empty(),"advance second distinct pill tier")
	panel.present(A.view(s))
	panel.select_category("craft")
	var locked: Control = panel.cards["base.achievement.pill_variety.3"]
	check(locked.has_node("FutureAvailability") and locked.ready_button.disabled,"twentieth product tier shown as future")
	panel.queue_free()

func battle_checks() -> void:
	var p:=actor();var e:=actor();e.id="test.enemy";e.definition.id=e.id
	p.hp=420
	check(p.inventory.add_item("keep","base.map_item.t01_0005",Vector2i.ZERO),"battle weapon")
	var sim:=BattleSimulation.new([p],[e],registry)
	for id: String in sim.timeline.timers: sim.timeline.set_mode(id,false)
	check(sim.start(),"battle starts")
	check(p.combat_hp_loss==0,"preexisting injury allowed")
	p.hp-=1;p.hp+=1
	check(p.combat_hp_loss==1,"healing cannot erase loss")
	p.combat_hp_loss=0
	p.definition.achievement_bonuses={"damage_bp":2000,"crit_bp":250,"evasion_bp":450}
	e.definition.innate_armor_type="轻甲"
	e.armor_type_sources.clear()
	for kind in ["active","counter","followup","dot","reflection"]:
		check(sim.t01.adjusted_damage(p,e,100,"法术型","base.element.none",0,{"kind":kind},kind=="active")==120,"all damage "+kind)
	check(sim.t01.adjusted_damage(p,e,120,"法术型","base.element.none",0,{"kind":"followup","adjusted":true},false)==120,"derived damage not doubled")
	var old:=e.hp
	sim.t01.direct_hp(e,10,p,0,"毒蚀")
	check(is_equal_approx(old-e.hp,12),"poison direct hp boosted")
	old=e.hp
	sim.t01.direct_hp(e,10,p,0,"毒蚀",.3)
	check(is_equal_approx(old-e.hp,15),"poison specialization and achievement are additive")
	sim.t01.direct_hp(p,2,p,0,"气血消耗")
	check(p.combat_hp_loss==2,"self cost not boosted and invalidates flawless")
	check(is_equal_approx(sim.cultivation.hit_chance(e,p,.9,"base.element.none",0),.855),"weapon base minus4.5pp")
	check(is_equal_approx(sim.cultivation.hit_chance(e,p,.95,"base.element.fire",0),.905),"spell retains its own base")
	p.combat_hp_loss=0;p.armor=100;p.armor_capacity_sources["fixture"]=100
	sim.t01.damage(e,p,1,"钝击","base.element.none",0,{"kind":"active"},true,{})
	check(p.combat_hp_loss==0,"armor absorbed attack stays flawless")
	# Roll .06 falls between the base5% and achievement7.5% weapon crit.
	e.armor=0;e.definition.innate_armor_type="轻甲"
	sim.t01.forced_rolls.assign([0.0,.06,.99,.99,.99])
	var hit:=sim.t01.attack_item(p,e,registry.get_item("base.map_item.t01_0005"),{"value":10,"damage_type":"钝击"},0,{"kind":"active"})
	check(hit.get("critical",false),"weapon crit uses additive percentage points")

func enemy_history_checks() -> void:
	var s := fresh()
	check(not A.registry_error(registry, {}).is_empty(), "an empty reload cannot fall back to cached rules")
	var rules: Dictionary = A.catalog().enemy_rules
	var crab := "base.enemy.libeilingxie"
	var removed: Dictionary = rules[crab]
	rules.erase(crab)
	check(A.registry_error(registry).contains(crab), "unclassified enemy blocks registration")
	rules[crab] = removed
	check(s.achievements.version == A.LEDGER_VERSION, "new ledger starts current")
	var legacy := s.snapshot()
	legacy.achievements.version = 1
	legacy.achievements.counters.kills = 91
	legacy.achievements.counters.flawless_kills = 9
	legacy.battle_rewards = {}
	for enemy_id: String in A.V1_MISSING_ENEMIES:
		legacy.battle_rewards[enemy_id] = {"enemy_id": enemy_id, "drops": []}
		legacy.achievements.receipts["battle:" + enemy_id] = true
		check(rules[enemy_id] == {"counts": true, "can_attack": true, "species": enemy_id}, "ordinary species: " + enemy_id)
	legacy.battle_rewards["again"] = {"enemy_id": crab, "drops": []}
	legacy.achievements.receipts["battle:again"] = true
	legacy.battle_rewards["known"] = {"enemy_id": "base.enemy.chisong_liaozhu", "drops": []}
	legacy.achievements.receipts["battle:known"] = true
	legacy.battle_rewards["loot_only"] = {"enemy_id": crab, "drops": []}
	legacy.achievements.receipts["battle:other_id"] = true
	var path := "user://enemy-history.json"
	var files := preload("res://scripts/entry/save_file.gd")
	check(files.write(path, legacy) == OK, "write legacy fixture")
	var before := s.snapshot()
	var hash_before := FileAccess.get_sha256(path)
	var blocker := ProjectSettings.globalize_path(path + ".tmp")
	check(DirAccess.make_dir_absolute(blocker) == OK, "block migration write")
	check(not MapLoadoutStore.load_into(s, path).is_empty(), "migration requires durable write")
	check(before == s.snapshot() and hash_before == FileAccess.get_sha256(path), "failed migration preserves disk and live state")
	check(DirAccess.remove_absolute(blocker) == OK, "unblock migration")
	check(MapLoadoutStore.load_into(s, path).is_empty(), "retry v1 migration")
	check(files.read(path).achievements.version == A.LEDGER_VERSION, "write upgraded version on load")
	check(s.achievements.counters.kills == 100 and s.achievements.sets.enemy_kinds.size() == 8, "matched battles only, one kind per species")
	check(s.achievements.counters.flawless_kills == 9 and s.achievements.unlocked.is_empty(), "no inferred flawless kill or claim")
	var upgraded := FileAccess.get_sha256(path)
	check(MapLoadoutStore.load_into(s, path).is_empty() and s.achievements.counters.kills == 100 and upgraded == FileAccess.get_sha256(path), "reload does not replay or rewrite")
	check(not A.record_battle(s, "again", [registry.get_enemy(crab)], true, 1), "duplicate still suppressed")
	s.battle_rewards["new_win"] = {"enemy_id": crab, "drops": []}
	check(A.record_battle(s, "new_win", [registry.get_enemy(crab)], true, 1), "new victory after migration")
	check(MapLoadoutStore.save(s, path).is_empty() and MapLoadoutStore.load_into(s, path).is_empty(), "persist mixed history")
	check(s.achievements.counters.kills == 101 and s.achievements.counters.flawless_kills == 10 and s.achievements.sets.enemy_kinds.size() == 8, "fresh win counted exactly once")
	legacy.save_info = {"save_kind": "manual"}
	check(files.write(path, legacy) == OK, "prepare manual snapshot")
	hash_before = FileAccess.get_sha256(path)
	check(MapLoadoutStore.load_into(s, path).is_empty() and s.achievements.counters.kills == 100 and hash_before == FileAccess.get_sha256(path), "manual snapshot migrates in memory only")
	legacy.achievements.version = 999
	check(not s.restore(legacy).is_empty(), "future ledger rejected")
	legacy.erase("achievements")
	check(s.restore(legacy).is_empty() and s.achievements.counters.kills == 0, "no historical kill without achievement receipt")

func run() -> void:
	root.get_node("SavePlaytime").set_process(false)
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path=OUT+"index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	check(registry.load_base_content(),"registry")
	state=fresh()
	realm_reward_checks()
	model_checks()
	bonus_save_checks()
	activity_checks()
	enemy_history_checks()
	battle_checks()
	print("ACHIEVEMENTS: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func realm_reward_checks() -> void:
	var card = preload("res://scripts/map/map_achievement_card.gd")
	var reward: Dictionary=A.catalog().entries[0].tiers[0].reward
	check(reward.size()==3 and reward.get("hp_flat")==10 and reward.get("stamina_flat")==10 and reward.get("spirit_flat")==10,"first qi reward is three fixed tens")
	check(card.reward_text(reward)=="三项上限+10","compact card reward copy")
	check(card.reward_text({"resource_bp":100})=="三项上限+1%","later percentage rewards unchanged")
	check(card.reward_text({"hp_flat":15})=="气血上限+15","single-resource reward unchanged")
	var qi := fresh()
	qi.growth=CultivationGrowth.initial(1)
	var resources: Dictionary=qi.growth.resources.duplicate(true)
	var bare := A.maxima(qi.growth,qi.achievements)
	check(A.claim(qi,"base.achievement.realm.1").is_empty(),"claim new first qi reward")
	for key in ["hp","stamina","spirit"]:
		check(A.maxima(qi.growth,qi.achievements)[key]==bare[key]+10,"fixed maximum increase: "+key)
	check(A.bonuses(qi.achievements).resource_bp==0 and qi.growth.resources==resources,"no old percent or free resource refill")
	check(not A.claim(qi,"base.achievement.realm.1").is_empty(),"cannot claim reward twice")
	check(MapLoadoutStore.save(qi,OUT+"realm-fixed.json").is_empty(),"save claimed ledger")
	check(MapLoadoutStore.load_into(qi,OUT+"realm-fixed.json").is_empty(),"reload existing claimed ledger")
	for key in ["hp","stamina","spirit"]:
		check(A.maxima(qi.growth,qi.achievements)[key]==bare[key]+10,"existing claimed ID uses updated reward once: "+key)
	var gathering := fresh()
	gathering.growth=CultivationGrowth.initial(1)
	gathering.achievements.counters.herbs=100
	gathering.achievements.counters.minerals=100
	check(A.claim(gathering,"base.achievement.herbs.1").is_empty(),"claim first herb reward")
	check(A.bonuses(gathering.achievements).spirit_flat==5 and A.bonuses(gathering.achievements).stamina_flat==0,"herbs grant spirit instead of stamina")
	check(A.claim(gathering,"base.achievement.minerals.1").is_empty(),"claim first mineral reward")
	var bonus := A.bonuses(gathering.achievements)
	check(bonus.hp_flat==0 and bonus.stamina_flat==5 and bonus.spirit_flat==5,"minerals grant stamina instead of health")
	for row: Dictionary in A.catalog().entries:
		if row.id=="base.achievement.herbs": check(card.reward_text(row.tiers[0].reward)=="灵力上限+5","herb card reward copy")
		if row.id=="base.achievement.minerals": check(card.reward_text(row.tiers[0].reward)=="体力上限+5","mineral card reward copy")
	check(MapLoadoutStore.save(gathering,OUT+"gathering-fixed.json").is_empty(),"save gathering claims")
	check(MapLoadoutStore.load_into(gathering,OUT+"gathering-fixed.json").is_empty(),"reload gathering claims")
	check(A.bonuses(gathering.achievements)==bonus,"claimed gathering IDs retain updated bonuses on reload")
