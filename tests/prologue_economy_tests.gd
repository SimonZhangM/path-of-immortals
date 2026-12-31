extends "res://tests/river_quest_tests.gd"
const Patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")
const Bounty = preload("res://scripts/quests/river_bounty_quest.gd")

func complete_main_one(raw: Dictionary) -> void:
	for goal: Dictionary in QuestState.definition.objectives: raw.quests[QuestState.ID].counts[goal.id] = int(goal.required)
	raw.quests[QuestState.ID].story = QuestStory.migrated({"counts":raw.quests[QuestState.ID].counts})

func finish_patrol() -> void:
	for i in 10:
		var saved := Patrol.story(state)
		if saved.active.is_empty() or saved.choice_pending or saved.reward_pending: return
		check(Patrol.command(state,path,"advance").is_empty(),"patrol dialogue advances")
	check(false,"patrol dialogue terminates")

func patrol_entry() -> Dictionary:
	for row: Dictionary in QuestTracking.entries(state):
		if row.id==Patrol.ID: return row
	return {}

func run() -> void:
	preload("res://tests/fixtures/legacy_patrol.gd").enable()
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/prologue-economy-20261202/check-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	render = DisplayServer.get_name()!="headless"
	seed_quest_save(path,RiverQuest.TOWN,17)
	await switch_to("qingshizhen",17)
	if not map.startup_error.is_empty(): quit(1); return
	var fresh := state.snapshot()
	var seller: MapLoadoutState = MapLoadoutStore.candidate(state).state
	var herb := "base.material.kuaiye"
	var pharmacy := MapShop.new()
	check(pharmacy.load_catalog("res://data/shops/qingshizhen_herbalist.json",seller).is_empty(),"load actual pharmacy")
	check(seller.add_reward({"id":"base.map_reward.test.high_balance_sale","item_id":herb,"quantity":2}).is_empty(),"seller has two herbs")
	seller.spirit_stones = 1000000000
	var sale_path := directory+"sale.json"
	var proceeds := pharmacy.pricing.sell_unit_price(herb)
	check(proceeds>0 and pharmacy.sell(seller,herb,1,sale_path).is_empty() and MapLoadoutStore.load_into(seller,sale_path).is_empty() and seller.spirit_stones==1000000000+proceeds,"pharmacy sale across one billion survives reload")
	seller.spirit_stones = MapLoadoutState.MAX_INTEGER
	var sale_before := seller.snapshot()
	check(not pharmacy.sell(seller,herb,1,sale_path).is_empty() and seller.snapshot()==sale_before,"integer overflow preserves the herb and balance")
	var legacy := fresh.duplicate(true)
	legacy.quests.erase(Patrol.ID)
	check(state.restore(legacy).is_empty() and Patrol.story(state)==Patrol.initial(),"old saves get empty patrol only")
	check(Patrol.configuration_error().is_empty(),"patrol configuration valid")
	check(not Patrol.available(state) and patrol_entry().is_empty(),"no patrol on a new character")
	Patrol.record_victory(state,Patrol.data.eligible_events[0].event_id)
	check(Patrol.story(state).victories.is_empty(),"unaccepted victories do not count")
	var fixture := fresh.duplicate(true)
	complete_main_one(fixture)
	fixture.quests[QuestState.ID].counts.deliver = 0
	fixture.spirit_stones = 1000000001-int(QuestState.definition.rewards[0].quantity)
	for goal: Dictionary in QuestState.definition.objectives:
		if goal.has("item_id"):
			for i in 3: fixture.owned_units["test.economy."+goal.id+str(i)] = goal.item_id
	check(state.restore(fixture).is_empty(),"main-one delivery fixture")
	var before := state.snapshot()
	check(QuestState.settle_delivery(state).is_empty() and state.spirit_stones==1000000001,"delivery can cross the former cap")
	check(state.restore(fixture).is_empty(),"restore unclaimed fixture")
	state.spirit_stones = 0
	check(QuestState.settle_delivery(state).is_empty() and state.spirit_stones==12 and state.quests[QuestState.ID].counts.deliver==1,"main-one delivers twelve")
	check(QuestState.settle_delivery(state).is_empty() and state.spirit_stones==12,"main-one cannot pay twice")
	state.set_map_location(Patrol.board().map_id,Patrol.board().point_id)
	var street: Dictionary = map.river_bounty_controller.signs.entries[Patrol.board().point_id]
	state.growth.progress = CultivationGrowth.target(state.growth)
	check(not is_instance_valid(street.overlay) or not street.overlay.visible,"no patrol marker at full mortal cultivation")
	check(not Patrol.command(state,path,"begin","notice").is_empty(),"main-one delivery does not unlock patrol")
	var qi := state.snapshot()
	qi.growth.realm = 1
	qi.growth.progress = 0
	check(state.restore(qi).is_empty() and is_instance_valid(street.overlay) and street.overlay.visible,"first Qi layer shows the street marker")
	check(Patrol.command(state,path,"begin","notice").is_empty(),"notice begins at board")
	finish_patrol()
	check(Patrol.command(state,path,"choose_later").is_empty(),"decline patrol")
	finish_patrol()
	check(not Patrol.accepted(state) and Patrol.available(state),"decline preserves offer")
	check(Patrol.command(state,path,"begin","notice").is_empty(),"reopen offer")
	finish_patrol()
	check(Patrol.command(state,path,"choose_yes").is_empty(),"accept patrol")
	finish_patrol()
	check(Patrol.accepted(state) and patrol_entry().objectives[0].current==0,"accepted task shows progress")
	var accepted := state.snapshot()
	Patrol.record_victory(state,MerchantRoadQuest.data.battle.id)
	Patrol.record_victory(state,QinglanDepartureQuest.data.battle.id)
	check(Patrol.story(state).victories.is_empty(),"story and training encounters excluded")
	Patrol.record_victory(state,Patrol.data.eligible_events[0].event_id)
	Patrol.record_victory(state,Patrol.data.eligible_events[0].event_id)
	check(Patrol.story(state).victories.size()==1,"same location counts once")
	Patrol.record_victory(state,Patrol.data.eligible_events[1].event_id)
	Patrol.record_victory(state,Patrol.data.eligible_events[2].event_id)
	check(Patrol.ready(state) and patrol_entry().objectives[1].targets[0]==Patrol.board(),"three distinct wins point back to board")
	check(MapLoadoutStore.save(state,path).is_empty(),"save patrol progress")
	var reloaded: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(reloaded,path).is_empty() and Patrol.ready(reloaded),"saved patrol progress reloads")
	check(Patrol.command(state,path,"begin","delivery").is_empty(),"return to claim")
	finish_patrol()
	before = state.snapshot()
	check(not Patrol.command(state,directory+"missing/fail.json","accept").is_empty() and state.snapshot()==before,"failed save does not issue patrol payment")
	var coins := state.spirit_stones
	check(Patrol.command(state,path,"accept").is_empty() and state.spirit_stones==coins+20,"patrol pays twenty")
	check(Patrol.command(state,path,"accept").is_empty() and state.spirit_stones==coins+20 and not Patrol.available(state),"patrol cannot pay twice this month")
	check(state.advance_days(30,"base.test.economy.month").is_empty(),"advance calendar")
	check(state.restore(state.snapshot()).is_empty() and Patrol.available(state) and not Patrol.accepted(state),"next month offers a fresh unaccepted patrol")
	check(state.restore(accepted).is_empty(),"restore unclaimed patrol fixture")
	Patrol.record_victory(state,Patrol.data.eligible_events[0].event_id)
	check(state.advance_days(30,"base.test.economy.month").is_empty() and state.restore(state.snapshot()).is_empty() and Patrol.story(state).victories.is_empty(),"partial previous-month progress expires")
	# Shared board must preserve both offers and route actual mouse input.
	fixture = accepted.duplicate(true)
	fixture.quests[Patrol.ID] = Patrol.initial()
	fixture.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	fixture.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	var merchant: Dictionary = fixture.quests[MerchantRoadQuest.ID]
	merchant.merge({"accepted_location":RiverQuest.TOWN,"stage":"escorting","town_talk_done":true,"active":"shop_return","line":MerchantRoadQuest.data.scenes.shop_return.lines.size()-1,"location":MerchantRoadQuest.data.shop.duplicate(true),"reward_pending":true},true)
	fixture.map_location = MerchantRoadQuest.data.shop.duplicate(true)
	check(state.restore(fixture).is_empty(),"merchant reward fixture")
	coins = state.spirit_stones
	check(MerchantRoadQuest.command(state,path,"accept").is_empty() and state.spirit_stones==coins+50,"merchant pays fifty through real settlement")
	var board_fixture := state.snapshot()
	arrive(37)
	check(map.river_bounty_controller.notice_choices.visible,"both board offers open selection")
	await settle()
	await shot("notice-choice")
	await click(map.river_bounty_controller.notice_choices.get_child(0))
	check(Bounty.story(state).active=="notice","first button selects original bounty")
	for i in 15:
		if Bounty.story(state).choice_pending: break
		map._advance_dialogue()
	await settle()
	await click(map.river_bounty_controller.choices.get_child(1))
	for i in 15:
		if Bounty.story(state).active.is_empty(): break
		map._advance_dialogue()
	check(not map.travel.paused and not Bounty.accepted(state),"declining original bounty releases map: "+str(Bounty.story(state))+" event="+map.event_state.active_id)
	map._try_start_event(Patrol.board().point_id,"click",true)
	await settle()
	await click(map.river_bounty_controller.notice_choices.get_child(1))
	map._advance_dialogue()
	check(map.river_bounty_controller.choices.visible,"patrol button opens acceptance")
	await settle()
	await click(map.river_bounty_controller.choices.get_child(0))
	map._advance_dialogue()
	check(Patrol.accepted(state) and not map.travel.paused,"patrol accepts via real interface: "+str(Patrol.story(state))+" event="+map.event_state.active_id)
	# Main-two new currency uses the common reward card; completed old saves stay completed.
	fixture = board_fixture.duplicate(true)
	fixture.quests[MerchantRoadQuest.ID] = MerchantRoadQuest.initial()
	fixture.quests[RiverQuest.ID].done.erase("closing")
	fixture.quests[RiverQuest.ID].merge({"active":"closing","line":1,"location":{"map_id":RiverQuest.TOWN,"point_id":RiverQuest.TOWN+".point.n32"}},true)
	fixture.map_location = fixture.quests[RiverQuest.ID].location.duplicate(true)
	check(state.restore(fixture).is_empty(),"main-two closing fixture")
	check(RiverQuest.command(state,path,"advance").is_empty() and RiverQuest.story(state).reward_pending,"closing pauses for twelve-stone gift")
	var pending_cash := state.snapshot()
	for starting_balance: int in [999999989,1000000000,9007199254740991,9007199254740992,9007199254740993]:
		state.spirit_stones = starting_balance
		check(MapLoadoutStore.save(state,path).is_empty() and MapLoadoutStore.load_into(state,path).is_empty() and state.spirit_stones==starting_balance,"exact starting balance %d"%starting_balance)
		check(RiverQuest.command(state,path,"accept").is_empty(),"high balance can receive twelve")
		check(MapLoadoutStore.load_into(state,path).is_empty() and state.spirit_stones==starting_balance+12 and state.has_reward(RiverQuest.data.scenes.closing.reward.id),"written balance and one receipt survive load")
		var checkpoint := Files.read(Slots.quick_path())
		var quick := MapLoadoutStore.candidate_from_snapshot(state,checkpoint)
		check(not checkpoint.is_empty() and quick.error.is_empty() and quick.state.spirit_stones==starting_balance+12,"quick save retains exact balance")
		check(RiverQuest.command(state,path,"accept").is_empty() and state.spirit_stones==starting_balance+12,"repeated confirmation cannot pay twice")
		check(state.restore(pending_cash).is_empty(),"restore independent pending payment")
	map.river_story_controller.present()
	check(map.reward_dialog.visible and map.reward_dialog.card.entry.quantity==12,"closing uses currency reward view")
	await shot("river-thanks")
	before = state.snapshot()
	check(not RiverQuest.command(state,directory+"missing/fail.json","accept").is_empty() and state.snapshot()==before,"failed gift save preserves wallet")
	coins = state.spirit_stones
	await click(map.reward_dialog.accept_button)
	check(state.spirit_stones==coins+12 and not RiverQuest.story(state).reward_pending,"closing gift settles once")
	check(RiverQuest.command(state,path,"accept").is_empty() and state.spirit_stones==coins+12,"gift repeated confirmation harmless")
	for i in 10:
		if RiverQuest.story(state).active.is_empty(): break
		if RiverQuest.awaiting_experience(state): map._accept_reward()
		else: map._advance_dialogue()
	check(RiverQuest.done(state,"closing"),"main-two continues and completes after receipt")
	check(state.restore(board_fixture).is_empty(),"old completed closing restores without new receipt")
	coins = state.spirit_stones
	check(RiverQuest.command(state,path,"accept").is_empty() and state.spirit_stones==coins and RiverQuest.arrival(state,RiverQuest.TOWN,RiverQuest.TOWN+".point.n32").is_empty(),"completed old save does not reopen or receive new cash")
	# Actual battle settlement is the only integration that supplies patrol victories.
	map.deactivate_location(); map.free(); map = null
	for source in [["qingshihewan_encounter_n17","n12"],["qingshihewan_cliff_encounter","n30"]]:
		check(state.restore(accepted).is_empty() and MapLoadoutStore.save(state,path).is_empty(),"prepare accepted battle save")
		var scene = load("res://scenes/main/main.tscn").instantiate()
		var manager: GameManager = scene.get_node("GameManager")
		manager.loadout_save_path = path
		var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/%s.json"%source[0]))
		manager.enemy_id = event.enemy_id
		root.add_child(scene)
		manager.set_process(false)
		check(manager.startup_error.is_empty(),"actual battle fixture starts")
		var flow = load("res://scripts/map/map_battle_return.gd").new()
		flow.manager = manager
		var registry := MapEventRegistry.new()
		check(registry.configure([event],[event.point_id]).is_empty(),"ordinary encounter configured")
		flow.events = MapEventState.new(registry,{})
		flow.event_id = event.id
		flow.save_path = path
		check(event.point_id.ends_with(source[1]) and event.enemy_id=="base.enemy.chisong_liaozhu","tusk encounter source matches the quest marker")
		flow._loot_rolls = [.99,0.0,.99,.99,.99]
		for outcome in ["defeat","retreat"]:
			manager.simulation._finish(outcome,0)
			flow._recorded = false
			flow._record_result()
			check(manager._durable_snapshot.quests[Patrol.ID].victories.is_empty(),outcome+" does not count patrol")
		manager.simulation._finish("victory",0)
		before = manager._durable_snapshot.duplicate(true)
		flow.save_path = directory+"missing/fail.json"
		check(not flow._award_victory().is_empty() and manager._durable_snapshot.quests[Patrol.ID]==before.quests[Patrol.ID],"battle save failure cannot publish patrol win")
		flow.save_path = path
		check(flow._award_victory().is_empty() and manager._durable_snapshot.quests[Patrol.ID].victories==[event.id],"saved ordinary victory records one patrol location")
		check(flow._award_victory().is_empty() and manager._durable_snapshot.quests[Patrol.ID].victories==[event.id],"battle receipt retry does not duplicate patrol progress")
		var tusk := "base.material.cslz_tusk"
		var old_count: int = before.owned_units.values().count(tusk)
		check(MapLoadoutStore.load_into(state,path).is_empty() and state.snapshot().owned_units.values().count(tusk)==old_count+1,"exactly one tusk persisted at "+source[1])
		check(Patrol.story(state).victories==[event.id] and state.encounter_cooldowns.has(event.id),"victory and cooldown share the loot save")
		flow.free(); scene.free()
	var result := {"checks":checks,"failures":failures,"directory":directory}
	FileAccess.open(directory+"validation.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("PROLOGUE_ECONOMY "+JSON.stringify(result))
	quit(1 if failures else 0)
