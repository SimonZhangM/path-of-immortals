extends "res://tests/qinglan_departure_tests.gd"
const Outings = preload("res://scripts/quests/mountain_side_quests.gd")

func objective_ids() -> Array:
	return QuestTracking.objectives(task_entry()).map(func(row): return row.id)

func play(step: String) -> void:
	var location: Dictionary=Departure.data.locations[step]
	state.map_location=location.duplicate(true)
	var scene:=Departure.arrival(state,location.map_id,location.point_id)
	check(not scene.is_empty(),"scene available: "+step)
	if scene.is_empty(): return
	check(Departure.command(state,path,"begin",scene).is_empty(),"begin "+step)
	var guard:=0
	while not Departure.story(state).active.is_empty() and guard<50:
		check(Departure.command(state,path,"advance").is_empty(),"advance "+step)
		guard+=1
	check(guard<50,"scene ends: "+step)

func check_bag() -> void:
	var config: Dictionary=Departure.data.return_visit
	var pharmacy: Dictionary=Departure.data.scenes.pharmacy
	var bag: MapLoadoutState=MapLoadoutStore.candidate(state).state
	var held := {}
	for id: String in ["qingtenggen","kuaiye","xilutai","jinwenjue","ningluhua","shiruzhi"]:
		var grant := {"id":"base.map_reward.test."+id,"item_id":"base.material."+id,"quantity":1}
		check(bag.add_reward(grant).is_empty(),"stock "+id)
		grant.ready_day=5
		held[id]=grant
	var meds := Departure.ReturnVisit.pharmacy_visit(bag,config.herb_priority)
	check(meds.ids==config.herb_priority and meds.more and not meds.harvested,"four priority herbs, shop stock alone cannot prove harvest")
	var text := "".join(Departure.ReturnVisit.compose(pharmacy,config,meds).lines)
	check("石乳芝、凝露花" in text and "蕨叶" in text and "单搁的" in text and "这几包也给您" in text and "背面" not in text,"name-only label and extra packets")
	# Only the inspected copy has synthetic receipts. It never reaches a save.
	bag.gathering_offers=held
	meds=Departure.ReturnVisit.pharmacy_visit(bag,config.herb_priority)
	check(meds.harvested and "背面" in "".join(Departure.ReturnVisit.compose(pharmacy,config,meds).lines),"completed harvest records permit reverse of labels")
	for row: Array in [[[],"摊开","怎么了"],[["qingtenggen"],"青藤根","纸签"],[["kuaiye","xilutai"],"没洇","蕨叶"],[["qingtenggen","kuaiye"],"分得仔细","单搁的"]]:
		var ids: Array=row[0].map(func(id): return held[id].item_id)
		var variant := Departure.ReturnVisit.compose(pharmacy,config,{"ids":ids,"more":false,"harvested":false})
		text="".join(variant.lines)
		check(row[1] in text and row[2] not in text and "说吧。" in text and variant.line_speakers.size()==variant.lines.size(),"herb variant "+row[1])

func check_gate_lead(base: Dictionary) -> void:
	const CHAT := Departure.GATE_CHAT
	check(state.growth.realm==0,"mortal fixture")
	arrive(7)
	check(map.event_state.active_id=="base.map_event.town.mortal" and "信牌" not in map.event_state.current_line(),"mortal is simply turned away")
	map._advance_dialogue()
	check(not state.narrative.flags.has(Departure.GUARD_ASKED),"no inquiry flag before qi")
	var before := base.duplicate(true)
	before.quests[Departure.ID] = Departure.initial()
	before.quests[Departure.ID].done = ["mother"]
	before.quest_tracking.ids = [Departure.TRIP_ID]
	var issue := state.restore(before)
	check(issue.is_empty(),"before the garden: "+issue)
	if not issue.is_empty(): return
	var shop: String = Departure.data.locations.outpost.point_id
	check(Departure.town_remark(state,shop).is_empty(),"no mention of the token without asking")
	arrive(7)
	check(map.event_state.active_id=="base.map_event.town.guard_denied","qi traveller may ask")
	map._advance_dialogue()
	map._advance_dialogue()
	arrive(1)
	check(map.event_state.active_id=="base.map_event.town.herbs" and "叶伯" in map.event_state.current_line(),"herbs before the pass")
	map._advance_dialogue()
	check(Departure.town_remark(state,shop).is_empty() and Departure.arrival(state,RiverQuest.TOWN,shop).is_empty(),"shop available with no early handover")
	var library := NpcDialogueLibrary.new()
	check(library.load_file("res://data/dialogues/xieyunshu.json").is_empty(),"shop chat loads")
	if failures: return
	check(NpcDialogueActions.command(state,library,"visit",path).is_empty(),"visit counter")
	for i in 10:
		if DialogueJournal.welcome_finished(state.narrative,library): break
		check(NpcDialogueActions.command(state,library,"advance",path).is_empty(),"introductions before chat")
	check(DialogueJournal.next_segment(state.narrative,library,"chat",state.map_visited)==CHAT,"special chat available")
	var expired := state.narrative.duplicate(true)
	expired.flags[Departure.ACCEPTED_FLAG] = true
	check(DialogueJournal.next_segment(expired,library,"chat",state.map_visited)!=CHAT,"old chat retires on actual departure")
	check(NpcDialogueActions.command(state,library,"select",path,"chat").is_empty(),"select chat")
	for i in library.segments[CHAT].lines.size()-1:
		check(NpcDialogueActions.command(state,library,"advance",path).is_empty(),"shop talk")
	check(CHAT in state.narrative.npcs[library.definition.id].done and not Departure.story(state).token_received,"no pass from casual chat")

	check(Departure.town_remark(state,Departure.data.locations.town_guard.point_id).id.ends_with(".again"),"repeat question stays brief")
	var after := state.snapshot()
	finish_garden_fixture(after)
	check(state.restore(after).is_empty() and Departure.arrival(state,RiverQuest.TOWN,shop)=="outpost_known","return to the same clerk")
	check(Departure.event("outpost_known",state).lines[0]==Departure.data.town_pass.asked_openings.after_chat,"remember previous chat")

func check_slope_departure(base: Dictionary) -> void:
	var start := base.duplicate(true)
	var journey: Dictionary = start.quests[Departure.ID]
	journey.accepted_location = ""
	journey.done.append_array(["town_return","fox_basket"])
	var fox: Dictionary = start.quests[Outings.FOX]
	fox.done = Outings.FoxReturn.STEPS.duplicate()
	fox.accepted_location = Outings.data.quests[Outings.FOX].accepted_location
	Outings.Ali.Roster.recruit(start.narrative,Outings.Ali.Roster.FOX)
	start.quest_tracking.ids = [Departure.TRIP_ID]
	check(state.restore(start).is_empty(),"returning with the fox")
	var herb := "base.material.zhixuecao"
	check(state.add_reward({"id":"base.map_reward.test.herb","item_id":herb,"quantity":1}).is_empty(),"herb from another source")
	var pharmacy: Dictionary = Departure.data.locations.pharmacy
	check(not Departure.ready_to_say_goodbye(state) and Departure.arrival(state,RiverQuest.TOWN,pharmacy.point_id)=="","no farewell with herbs before visiting the slope together")
	var slope: String = Departure.data.locations.fox_falls.map_id
	state.set_map_location(slope,slope+".point.n01")
	state.set_map_location(RiverQuest.TOWN,pharmacy.point_id)
	var warehouse: String = state.warehouse_rules.keys()[0]
	for item: Dictionary in Departure.ReturnVisit.herbs:
		if state.storage.quantities_by_item().get(item.id,0)>0:
			check(state.transfer_warehouse(warehouse,item.id,false).is_empty(),"leave herbs in storage")
	check(Departure.visited_slope_with_fox(state) and not Departure.ready_to_say_goodbye(state),"stored herbs are not carried")
	for step in ["pharmacy","clinic","outpost"]:
		check(Departure.arrival(state,RiverQuest.TOWN,Departure.data.locations[step].point_id)=="","no empty-handed opening: "+step)
	check(Departure.town_remark(state,pharmacy.point_id).get("id","").ends_with(".empty"),"empty bag hint")
	check(state.transfer_warehouse(warehouse,herb,true,false,1).is_empty(),"one carried herb")
	check(not Departure.accepted(state) and Departure.ready_to_say_goodbye(state),"first talk starts the chapter")
	var ready := state.snapshot()
	for step in ["outpost","clinic"]:
		play(step)
		check(Departure.accepted(state) and not Outings.accepted(state,Outings.SPRING),"other first stop without transformation: "+step)
		check(state.restore(ready).is_empty(),"restore before choosing first stop")
	check(Departure.command(state,path,"begin","pharmacy").is_empty(),"start directly at Ye's pharmacy")
	var scene := Departure.event("pharmacy",state)
	check("止血草" in "".join(scene.lines) and "小狐狸" in "".join(scene.lines),"herb and fox in the scene")
	check(Departure.accepted(state) and Departure.story(state).accepted_location=="青石镇" and state.quest_tracking.ids==[Departure.ID],"accepted in town")
	check(MapLoadoutStore.load_into(state,path).is_empty() and Departure.event("pharmacy",state).lines==scene.lines,"resume farewell with original lines")
	for i in scene.lines.size(): check(Departure.command(state,path,"advance").is_empty(),"continue Ye farewell")
	check(state.storage.quantities_by_item().get(herb,0)==1,"no ingredient cost")
	check(state.transfer_warehouse(warehouse,herb,false).is_empty(),"store the last herb")
	play("clinic")
	play("outpost")
	play("town_guard")
	check(Departure.town_cleared(state) and not Outings.accepted(state,Outings.BRIDGE),"full passage without garden or second herb check")
	check(Departure.arrival(state,slope,Departure.data.locations.fox_falls.point_id)=="fox_falls","optional cave still opens after permission")
	var late := state.snapshot()
	late.quests[Departure.ID].done.append_array(["mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed","registration","residence"])
	late.quests[Outings.SPRING].done = Outings.Ali.STEPS.duplicate()
	late.quests[Outings.SPRING].accepted_location = Outings.data.quests[Outings.SPRING].accepted_location
	late.quests[Outings.SPRING].transfers = ["spring"]
	late.quests[Outings.SPRING].outcome = "victory"
	late.narrative.flags[Outings.Ali.Roster.HUMAN] = true
	check(state.restore(late).is_empty(),"generating the optional garden after registration")
	if failures: return
	var exit: Dictionary = Departure.data.cavern_exit
	var landing: Dictionary = Departure.data.cavern_landing
	state.set_map_location(exit.map_id,exit.point_id)
	var route := {"point_id":exit.point_id,"target_point":landing.point_id}
	check(Departure.command(state,path,"leave_shrine","shrine_exit",route).is_empty(),"leaving from the spring before the garden")
	var talk := Departure.event("shrine_exit",state)
	check(not talk.has("illustration") and "石阶" not in talk.female_lines["4"] and "洞口" in talk.lines[0],"alternate exit without shrine art or a recalled conversation")
	for i in talk.lines.size()-1:
		check(Departure.command(state,path,"advance").is_empty(),"continue at the cavern")
	check(MapLoadoutStore.load_into(state,path).is_empty() and Departure.crossing_shrine(state),"reload before leaving")
	state.set_map_location(landing.map_id,landing.point_id)
	check(Departure.land_from_shrine(state).is_empty() and not Outings.Ali.Roster.human(state.narrative),"travel as fox on the mountain")
	check(not Departure.story(state).has("river_lookback_pending"),"mountain arrival does not arm the river scene")
	state.set_map_location(exit.map_id,exit.point_id)
	check(Outings.Ali.Roster.human(state.narrative) and not Departure.shrine_trip(state,route),"human again without replaying the conversation")
	late = state.snapshot()
	late.quests[Outings.BRIDGE].accepted_location = Outings.data.quests[Outings.BRIDGE].accepted_location
	late.quests[Outings.BRIDGE].done = Outings.GARDEN_STEPS.duplicate()
	late.narrative.flags[Outings.BRIDGE_FINISHED] = true
	check(state.restore(late).is_empty(),"later garden after registration")
	if failures: return
	var day: int = Departure.story(state).accepted_at
	var old_tracking := state.quest_tracking.duplicate(true)
	var updated: int = Departure.story(state).updated_at
	check(state.advance_days(1,"base.test.late_garden").is_empty(),"later day")
	check("上回" in Departure.event("return_plan",state).lines[6],"remember the earlier exit")
	play("return_plan")
	check(Departure.story(state).updated_at==updated,"the side story must not redate the main story")
	state.set_map_location(Departure.data.shrine_landing.map_id,Departure.data.shrine_landing.point_id)
	check(not Outings.Ali.Roster.human(state.narrative) and Departure.story(state).get("river_lookback_pending",false),"change exit and arm river lookback")
	check(Departure.story(state).accepted_at==day and state.quest_tracking==old_tracking and Departure.town_cleared(state),"late conversation preserves enrollment, tracking and pass")

func check_early_pass(fixture: Dictionary) -> void:
	for first in ["pharmacy","clinic"]:
		check(state.restore(fixture).is_empty(),"early pass fixture")
		play("outpost")
		check(Departure.has_town_token(state) and not Departure.can_present_token(state) and objective_ids()==["pharmacy","clinic"],"holding a real pass does not authorize travel")
		arrive(7)
		check(map.event_state.active_id=="base.map_event.town.both" and "叶伯" in map.event_state.current_line() and "清禾" in map.event_state.current_line(),"remember both friends")
		map._advance_dialogue()
		play(first)
		var last := "clinic" if first=="pharmacy" else "pharmacy"
		arrive(7)
		check(map.event_state.active_id=="base.map_event.town."+last and objective_ids()==[last] and not Departure.town_cleared(state),"remember only the remaining friend")
		map._advance_dialogue()
		play(last)
		check(objective_ids()==["town_guard"] and Departure.can_present_token(state),"no second trip for the pass")
		play("town_guard")
		check(Departure.town_cleared(state) and state.storage.quantities_by_item()[Departure.data.town_pass.reward.item_id]==1,"one pass survives inspection")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory="user://qinglan-farewell-order-20261129/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	Slots.auto_path=directory+"auto.json"; Session.index_path=directory+"session.json"; Session.clear_selection()
	path=Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	seed_quest_save(path,"base.map.quyu.qingshizhen",11)
	await switch_to("qingshizhen",11)
	check_bag()
	var fixture:=state.snapshot()
	fixture.growth.realm=1
	fixture.growth.layer=1
	fixture.narrative.flags[HomecomingQuest.FIRST_QI_FLAG]=true
	fixture.narrative.flags[HomecomingQuest.COMPLETED_FLAG]=true
	fixture.quests[Departure.ID]=Departure.initial()
	fixture.quests[Departure.ID].accepted_location=Departure.data.accepted_location
	fixture.quests[Departure.ID].done=["mother"]
	fixture.quests[Outings.QINGHE]=Outings.initial()
	fixture.quest_tracking.ids=[Departure.ID]
	check_gate_lead(fixture)
	if failures: quit(1); return
	check_slope_departure(fixture)
	if failures: quit(1); return
	finish_garden_fixture(fixture)
	check_early_pass(fixture)
	if failures: quit(1); return
	for order: Array in [["clinic","pharmacy"],["pharmacy","clinic"]]:
		check(state.restore(fixture).is_empty(),"reset parallel farewell fixture")
		check(not task_entry().people.has(Departure.data.people.outpost),"unknown guide is not shown before introductions")
		check(objective_ids()==["pharmacy","clinic"],"both farewells shown in parallel, Xie hidden")
		check(Departure.arrival(state,RiverQuest.TOWN,Departure.data.locations.outpost.point_id)=="outpost_new","direct outpost visit allowed")
		check(not Outings.available(state,Outings.QINGHE),"outing locked before farewells")
		play(order[0])
		check(objective_ids()==[order[1]],"only remaining farewell tracked")
		check(Departure.arrival(state,RiverQuest.TOWN,Departure.data.locations.outpost.point_id)=="outpost_new","can also ask after one farewell")
		check(not Outings.available(state,Outings.QINGHE),"clinic alone cannot unlock outing")
		play(order[1])
		check(objective_ids()==["outpost"] and task_entry().stage_id=="outpost","both farewells reveal Xie objective")
		check(not Outings.available(state,Outings.QINGHE),"both farewells alone still cannot unlock outing")
		state.map_location=Departure.data.locations.outpost.duplicate(true)
		var scene:=Departure.arrival(state,RiverQuest.TOWN,state.map_location.point_id)
		check(Departure.command(state,path,"begin",scene).is_empty(),"begin final Xie conversation")
		check(not Outings.available(state,Outings.QINGHE),"starting Xie conversation is insufficient")
		while Departure.story(state).line<Departure.event(scene,state).lines.size()-1:
			check(Departure.command(state,path,"advance").is_empty(),"advance Xie to last line")
		check(not Outings.available(state,Outings.QINGHE),"last Xie line must finish first")
		check(Departure.command(state,path,"advance").is_empty(),"finish Xie")
		check(Departure.farewells_done(Departure.story(state)) and not Outings.available(state,Outings.QINGHE),"all three farewells precede the outing")
		check(not Outings.scene_ready(state,Outings.QINGHE,"invite"),"no invitation before settling in")
		check(Departure.story(state).token_received and task_entry().stage_id=="check_token" and Departure.has_town_token(state),"real token received")
		check(objective_ids()==["town_guard"] and not Departure.town_cleared(state),"guard before road")
		play("town_guard")
		check(Departure.town_cleared(state) and task_entry().stage_id=="road","guard returns the token")
		var loaded: MapLoadoutState=MapLoadoutStore.candidate(state).state
		check(MapLoadoutStore.load_into(loaded,path).is_empty() and not Outings.available(loaded,Outings.QINGHE),"reload preserves the return gate")
		loaded.map_location=Departure.data.locations.road_departure.duplicate(true)
		check(Departure.command(loaded,path,"begin","road_departure").is_empty(),"start out of town after receiving token")
		var road := Departure.event("road_departure",loaded)
		check(("书" in road.lines[1])==Departure.has_guide_book(loaded) and road.lines[-3]=="还有你。" and road.lines[-1]=="齐啦。走吧。","count the fox last and only mention a received book")
		var other := Departure.ReturnVisit.compose(Departure.data.scenes.road_departure,Departure.data.return_visit,{"book":not Departure.has_guide_book(loaded)})
		check(other.lines[1]!=road.lines[1] and other.lines.slice(2)==road.lines.slice(2),"book status only changes list of belongings")
	var with_token:=fixture.duplicate(true)
	with_token.quests[Departure.ID].done.append("outpost")
	with_token.quests[Departure.ID].token_received=true
	check(state.restore(with_token).is_empty(),"early token save restores")
	var rows: Array=task_entry().objectives
	check(rows.size()==3 and rows[2].id=="outpost" and rows[2].completed and task_entry().people.has(Departure.data.people.outpost),"old token shows receipt and known guide alongside incomplete farewells")
	# Existing early outpost cursors stay readable.
	var old:=fixture.duplicate(true)
	old.quests[Departure.ID].merge({"active":"outpost_new","line":1,"location":Departure.data.locations.outpost.duplicate(true)},true)
	check(state.restore(old).is_empty() and Departure.arrival(state,RiverQuest.TOWN,Departure.data.locations.outpost.point_id)=="outpost_new","legacy active outpost dialogue resumes")
	map.deactivate_location(); map.free(); state=null
	await settle()
	print("QINGLAN FAREWELL ORDER: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
