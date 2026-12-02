extends "res://tests/achievement_tests.gd"
const Transaction = preload("res://scripts/map/map_enhancement_transaction.gd")
const Metadata = preload("res://scripts/entry/save_metadata.gd")
var map

func transaction_checks() -> void:
	state=fresh()
	var bag := state.snapshot()
	bag.owned_units = {}
	bag.placements = []
	check(state.restore(bag).is_empty(),"prepare empty bag for gathering receipts")
	var event := {"id":"base.map_event.achievement.herb","item_id":"base.material.zhixuecao","reward_prefix":"base.map_reward.achievement.herb"}
	var options:=MapGatheringOptions.new()
	check(options.load_options(MapGatheringOptions.path_for_record(state.records[event.item_id])).is_empty(),"gathering options")
	var rng:=RandomNumberGenerator.new();rng.seed=7
	var path:=OUT+"transactions.json"
	check(MapGatheringRewards.prepare(state,event,options.methods[0].id,path,rng).is_empty(),"prepare herb")
	var amount:=int(state.gathering_offers[event.id].quantity)
	var before:=state.snapshot()
	check(not MapGatheringRewards.claim(state,event,OUT+"missing/herb.json").is_empty(),"claim failed save")
	check(state.snapshot()==before and state.achievements.counters.herbs==0,"failed claim no counter or inventory")
	check(MapGatheringRewards.claim(state,event,path).is_empty(),"actual herb receipt")
	check(state.achievements.counters.herbs==amount,"only actual delivered count")
	check(MapGatheringRewards.claim(state,event,path).is_empty() and state.achievements.counters.herbs==amount,"receipt cannot count twice")
	event={"id":"base.map_event.achievement.ore","item_id":"base.material.cutiekuang","reward_prefix":"base.map_reward.achievement.ore"}
	options=MapGatheringOptions.new();options.load_options(MapGatheringOptions.path_for_record(state.records[event.item_id]))
	check(MapGatheringRewards.prepare(state,event,options.methods[0].id,path,rng).is_empty(),"prepare ore")
	amount=int(state.gathering_offers[event.id].quantity)
	check(MapGatheringRewards.claim(state,event,path).is_empty() and state.achievements.counters.minerals==amount,"actual ore receipt")
	var id:="base.map_item.t01_0005"
	var material: String=EquipmentEnhancement.recipe(id).material_options[0].material_id
	var raw:=state.snapshot();raw.placements=[];raw.spirit_stones=1000
	for i in 6: raw.owned_units["ach.equipment."+str(i)]=id
	for i in 30: raw.owned_units["ach.ore."+str(i)]=material
	check(state.restore(raw).is_empty(),"equipment fixture")
	for i in [0,3]:
		check(Transaction.execute(state,"ach.equipment."+str(i),["ach.equipment."+str(i+1),"ach.equipment."+str(i+2)],material,0,path).is_empty(),"enhance to1")
	check(state.achievements.sets.enhanced_kinds.is_empty(),"stage1 no credit")
	before=state.snapshot()
	check(not Transaction.execute(state,"ach.equipment.0",["ach.equipment.3"],material,1,OUT+"missing/enhance.json").is_empty(),"enhance failed save")
	check(state.snapshot()==before,"enhance counter and costs atomic")
	check(Transaction.execute(state,"ach.equipment.0",["ach.equipment.3"],material,1,path).is_empty(),"enhance to2")
	check(state.achievements.sets.enhanced_kinds=={id:true},"counts base equipment identity")
	A.add_kind(state,"enhanced_kinds",id)
	check(state.achievements.sets.enhanced_kinds.size()==1,"same kind stays1")
	check(MapLoadoutStore.load_into(state,path).is_empty() and state.achievements.sets.enhanced_kinds.has(id),"enhancement ledger persists")

func map_checks() -> void:
	state=fresh()
	state.achievements.counters.kills=200
	A.reconcile(state)
	check(A.claim(state,"base.achievement.kills.1").is_empty(),"fixture claims damage")
	check(A.claim(state,"base.achievement.vitality.1").is_empty(),"fixture claims recovery")
	var path:=OUT+"map.json"
	check(MapLoadoutStore.save(state,path).is_empty(),"map fixture save")
	map=load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path=path
	map.defer_map_music=true
	root.add_child(map);current_scene=map
	map.set_process(false)
	for i in 5: await process_frame
	check(map.startup_error.is_empty(),"map startup: "+map.startup_error)
	if not map.startup_error.is_empty(): return
	check(map.player_status.character_definition.achievement_bonuses.damage_bp==200,"map receives earned stats")
	check(map.can_recover_achievements(),"free idle map eligible")
	var before:=int(map.loadout.growth.resources.hp)
	for i in 10: map.achievement_controller.advance(map,.1)
	check(map.loadout.growth.resources.hp>before,"real map recovery commits")
	check(is_equal_approx(map.player_status.resources.hp,map.loadout.growth.resources.hp/100.0),"HUD shares committed resource")
	for view in [map.dialogue,map.reward_dialog,map.chest_dialog,map.chest_observation_dialog,map.gathering_dialog,map.gathering_result,map.gathering_animation,map.rest_dialog,map.cultivation_dialog,map.cultivation_progress_dialog,map.shop_dialog,map.clinic_dialog,map.inn_dialog,map.encounter_dialog,map.exit_dialog]:
		if not is_instance_valid(view): continue
		view.show()
		check(not map.can_recover_achievements(),"blocks "+str(view.get_class()))
		before=int(map.loadout.growth.resources.hp)
		for i in 10: map.achievement_controller.advance(map,.1)
		check(map.loadout.growth.resources.hp==before,"no hidden recovery")
		view.hide()
	var custom:=Control.new();map.add_child(custom)
	check(not map.can_recover_achievements(),"future popup blocks automatically")
	custom.hide();check(map.can_recover_achievements(),"closing overlay restores eligibility")
	custom.queue_free()
	var host:=ItemTooltipHost.for_control(map)
	await process_frame
	host.tooltip=ItemTooltip.new();host.add_child(host.tooltip);host.tooltip.show()
	check(not map.can_recover_achievements(),"viewport tooltip blocks")
	host.dismiss()
	map.event_state.active_id="fixture.interaction"
	check(not map.can_recover_achievements(),"interaction blocks even without visible UI")
	map.event_state.active_id=""
	map.travel.paused=true;check(not map.can_recover_achievements(),"travel pause blocks");map.travel.paused=false
	root.get_tree().paused=true;check(not map.can_recover_achievements(),"tree pause blocks");root.get_tree().paused=false
	before=int(map.loadout.growth.resources.hp)
	map.achievement_controller.advance(map,60)
	check(map.loadout.growth.resources.hp==before,"long suspended frame has no catchup")
	var ledger_before: Dictionary=map.loadout.achievements.duplicate(true)
	map.inventory_save_path=OUT+"missing/recover.json"
	for i in 10: map.achievement_controller.advance(map,.1)
	check(map.loadout.growth.resources.hp==before and not map.achievement_controller.last_error.is_empty(),"failed recovery cannot publish resources")
	map.inventory_save_path=path
	map.achievement_controller.advance(map,.1)
	check(map.loadout.growth.resources.hp==before,"failed second not replayed")
	check(map.get_achievement_view().total==46,"tree API current completion total excludes future previews")
	# Fractional eligible time is persisted, never augmented by offline time.
	map.loadout.achievements.recovery_usec=400000
	check(MapLoadoutStore.save(map.loadout,path).is_empty(),"save partial second")
	check(MapLoadoutStore.load_into(map.loadout,path).is_empty() and map.loadout.achievements.recovery_usec==400000,"load only recorded fraction")
	Metadata.start(path);Metadata.base_ms=36000000
	map.achievement_controller._clock_seconds=30
	map.achievement_controller.advance(map,.1)
	check(not map.loadout.achievements.unlocked.has("base.achievement.playtime.1"),"active playtime awaits claim")
	check(map.achievement_controller.claim(map,"base.achievement.playtime.1").is_empty(),"active playtime can be claimed")
	Metadata.stop()
	check(ledger_before.counters.kills==map.loadout.achievements.counters.kills,"recovery does not touch combat statistics")

func cultivation_checks() -> void:
	var s: MapLoadoutState=map.loadout
	var raw:=s.snapshot()
	raw.growth=CultivationGrowth.initial(1);raw.growth.resources={"hp":7000,"stamina":10000,"spirit":10000}
	raw.learning={"version":1,"learned":{},"practice":{}}
	raw.placements=[];raw.owned_units["ach.guide"]="base.map_item.training_guide_stone"
	raw.achievements=A.initial();raw.is_test_save=false
	check(s.restore(raw).is_empty(),"cultivation fixture")
	s.storage.take_one("ach.guide")
	check(s.inventory.add_item("ach.guide","base.map_item.training_guide_stone",Vector2i.ZERO),"equip guide")
	var event: Dictionary=map.event_registry.events["base.map_event.qingshihewan.cultivation_n32"]
	var session:=MapCultivationSession.new()
	check(session.begin(event,"cultivation",5,WorldCalendar.current_day(s.calendar)) and session.bind(s,map.player_status,""),"bind ordinary cultivation")
	session.set_paused(false,0);session.advance(1.5,true)
	check(session.error.is_empty() and s.achievements.counters.training_usec==1500000,"actual ordinary simulation time")
	session.set_paused(true,0);session.advance(10,true)
	check(s.achievements.counters.training_usec==1500000,"paused time excluded")
	session.set_paused(false,0)
	session.direct_resource_cultivation=true;session.calendar_day_seconds=10
	session.advance(1,true)
	check(s.achievements.counters.training_usec==1500000,"breakthrough excluded")
	session.direct_resource_cultivation=false;session.calendar_day_seconds=60;session.save_path=OUT+"missing/train.json"
	var before:=s.snapshot()
	session.advance(1,true)
	check(not session.error.is_empty() and s.snapshot()==before,"failed training statistic atomic")
	session.finish(0)
	# Real three-book progress, independently of held book or technical skill.
	var ids: Array=[]
	for id: String in A.catalog().book_ids:
		if s.registry.library.books[id].element=="metal": ids.append(id)
	for id: String in ids.slice(0,3): s.knowledge.record_achievement(s.registry.library,id,1,1)
	check(MapLoadoutStore.save(s,map.inventory_save_path).is_empty(),"book progress commit")
	check(not s.achievements.unlocked.has("base.achievement.depth.1"),"real book depth awaits claim")
	check(map.achievement_controller.claim(map,"base.achievement.depth.1").is_empty(),"real book depth can be claimed")
	check(not s.achievements.unlocked.has("base.achievement.mastery.1"),"realm cap not book mastery")

func settlement_checks() -> void:
	var s: MapLoadoutState=map.loadout
	s.achievements=A.initial();s.achievements.counters.kills=99
	s.achievements.counters.flawless_kills=9
	check(MapLoadoutStore.save(s,map.inventory_save_path).is_empty(),"prebattle persisted")
	var game:=GameManager.new()
	game.use_saved_loadout=true;game.loadout_save_path=map.inventory_save_path
	game.player_snapshot=map.player_status.battle_snapshot()
	game.enemy_id="base.enemy.chisong_liaozhu"
	root.add_child(game);game.set_process(false)
	check(game.startup_error.is_empty(),"saved battle startup: "+game.startup_error)
	if not game.startup_error.is_empty(): game.queue_free();return
	check(game.party[0].definition.achievement_bonuses.damage_bp==0,"new kill reward absent at battle start")
	var flow=load("res://scripts/map/map_battle_return.gd").new()
	flow.manager=game;flow.player_status=map.player_status;flow.events=map.event_state
	flow.event_id="base.map_event.qingshihewan.cliff_encounter";flow.save_path=OUT+"missing/victory.json"
	game.add_child(flow)
	game.start_battle();game.simulation._finish("victory",10000000)
	flow._record_result()
	check(not flow.reward_error.is_empty(),"victory save failure visible")
	check(game._durable_snapshot.achievements.counters.kills==99,"failed victory no kill")
	flow.save_path=map.inventory_save_path;flow._record_result()
	check(flow.reward_error.is_empty(),"victory retry")
	check(game._durable_snapshot.achievements.counters.kills==100 and game._durable_snapshot.achievements.counters.flawless_kills==10,"real settlement updates kills and flawless")
	check(game.party[0].definition.achievement_bonuses.damage_bp==0 and map.player_status.character_definition.achievement_bonuses.damage_bp==0,"battle qualification grants no bonus before claim")
	flow._record_result()
	check(game._durable_snapshot.achievements.counters.kills==100,"repeat result harmless")
	var settled: Dictionary=game._durable_snapshot.duplicate(true)
	check(flow._award_victory().is_empty() and game._durable_snapshot==settled,"replayed receipt cannot repeat XP or cultivation")
	check(MapLoadoutStore.load_into(s,map.inventory_save_path).is_empty() and s.achievements.counters.kills==100,"settlement saved")
	game.queue_free()

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	root.get_node("SavePlaytime").set_process(false)
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path=OUT+"index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	AudioServer.set_bus_mute(0,true)
	transaction_checks()
	await map_checks()
	if is_instance_valid(map) and map.startup_error.is_empty():
		cultivation_checks()
		settlement_checks()
	if is_instance_valid(map): map.queue_free()
	await process_frame
	print("ACHIEVEMENT INTEGRATION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
