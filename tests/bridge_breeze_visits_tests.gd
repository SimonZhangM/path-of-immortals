extends "res://tests/bridge_breeze_tests.gd"
## Start at the last line on the bridge. The return walk must not replay the quest.
const STOPS := {3:"bench",4:"seedling",5:"tea",6:"pool",7:"flowers",8:"hoops",9:"waterside"}

const CHAT := "base.map_event.dongtian."

func finish_chat(id: String, count: int) -> void:
	for i in range(map.event_state.line_index,count):
		if map.event_state.active_id!=id: break
		map._advance_dialogue()
	check(state.narrative.get("map_dialogues",{}).get(id)==-1,"heard only in the dialogue log "+id)

func stop_id(n: int) -> String:
	return Q.GARDEN+".point.n%02d"%n

func watch_opening() -> void:
	var seen: Array[int] = []
	var captured := 0
	var halfway := {}
	var order: Array[int] = []
	var arrival: Array[int] = []
	var zoom: float = map.zoom_factor
	var deadline := Time.get_ticks_msec()+13000
	var original: Array = state.map_visited[Q.GARDEN].duplicate()
	var roads: Array = map.content.get_node("Routes").get_children().slice(4)
	while map.event_state.phase=="spring_view" and Time.get_ticks_msec()<deadline:
		var wave := 0
		for road: MapRoute in roads:
			var n := int(road.route_id.right(2))
			if not road.visible: continue
			wave = maxi(wave,mini(3,n-4))
			if n not in order: order.append(n)
			if road.reveal_ratio>0.15 and road.reveal_ratio<0.8: halfway[n] = true
			var point: MapRoutePoint = road.get_node(road.end_point)
			if point.visible and n not in arrival:
				check(point.material is ShaderMaterial and road.reveal_ratio>=0.83,"gray dot follows the leading edge "+str(n))
				arrival.append(n)
		if wave>0 and wave not in seen:
			seen.append(wave)
			var bounds := Rect2(roads[wave-1].curve.get_point_position(0),Vector2.ZERO)
			for road: MapRoute in roads:
				if wave!=mini(3,int(road.route_id.right(2))-4): continue
				check(road.visible,"parallel branches shown in their wave")
				for point in road.curve.get_baked_points(): bounds=bounds.expand(point)
			var center: Vector2 = map.map_viewport.size*0.5
			var expected: Vector2 = map._bounded_position(center-bounds.get_center()*map.content.scale)
			check(map.content.position.distance_to(expected)<1.0,"center on wave "+str(wave))
			check(map.travel.paused and map.travel.current_node_id==stop_id(2) and state.map_location.point_id==stop_id(2),"locked at N02")
		if wave>captured and DisplayServer.get_name()!="headless" and roads[wave-1].reveal_ratio>=0.68:
			captured = wave
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://tmp/bridge-breeze-return-wave-%d.png"%wave)
		await process_frame
	check(seen==[1,2,3] and order==[5,6,7,8] and halfway.size()==4 and arrival.size()==4,"three waves and four progressive paths "+str(order))
	check(not map.event_state.is_active() and not map.travel.paused and is_equal_approx(map.content.scale.x,map._fit_scale()*zoom),"control and zoom restored")
	check(original==state.map_visited[Q.GARDEN],"camera never grants a visit")
	for n in [6,7,8,9]:
		var point: MapRoutePoint=map.content.get_node("Points/N%02d"%n)
		check(point.visible and point.material is ShaderMaterial and point.self_modulate.a==1.0 and map.travel.revealed_points.has(stop_id(n)),"gray reachable point "+str(n))
		check(not map.travel.shortest_path(stop_id(2),stop_id(n)).is_empty(),"path from bridge "+str(n))
	for point: MapRoutePoint in map.content.get_node("Points").get_children():
		var mark := point.get_node_or_null("QuestSign") as Sprite2D
		check(mark==null or not mark.visible,"no exclamation mark "+point.point_id)

func story_path() -> void:
	seed_quest_save(path,Q.GARDEN,2)
	await switch_to("dongtian",2)
	if failures: return
	bind_fox()
	var start := state.snapshot()
	var spring: Dictionary = start.quests[A.ID]
	spring.accepted_location = Q.data.quests[A.ID].accepted_location
	spring.done = A.STEPS.duplicate()
	spring.transfers = ["spring"]
	spring.outcome = "victory"
	start.narrative.flags[Roster.HUMAN] = true
	start.narrative.flags[HomecomingQuest.COMPLETED_FLAG] = true
	start.quests[Depart.ID].done = ["mother","town_return","fox_basket","fox_falls"]
	var garden: Dictionary = start.quests[Q.BRIDGE]
	garden.accepted_location = Q.data.quests[Q.BRIDGE].accepted_location
	garden.done = Q.GARDEN_STEPS.slice(0,-1)
	garden.active = "welcome"
	garden.line = Q.data.quests[Q.BRIDGE].scenes.welcome.lines.size()-1
	garden.location = Q.data.quests[Q.BRIDGE].scenes.welcome.location.duplicate()
	start.map_location = garden.location.duplicate()
	start.map_visited[Q.GARDEN] = [stop_id(1),stop_id(2),stop_id(3),stop_id(4),stop_id(5)]
	var issue := state.restore(start)
	check(issue.is_empty(),"reunion fixture "+issue)
	if failures: return
	check(MapLoadoutStore.save(state,path).is_empty(),"save last line")
	await switch_to("dongtian",2)
	map._advance_dialogue()
	check(bridge().reward_pending,"final claim")
	for n: int in STOPS:
		check(not map.mountain_side_controller._route_chats.available(state,stop_id(n)),"no early chat "+str(n))
		if n>5: check(map.travel.hidden_points.has(stop_id(n)),"closed branch "+str(n))
	map._accept_reward()
	await watch_opening()
	if failures: return
	await preview("return-open")
	var xp := int(state.growth.experience)
	var after_reward := state.snapshot()
	var journal := entry()
	var records := state.quests.duplicate(true)
	var tracking := state.quest_tracking.duplicate(true)
	check(Q.completed(state,Q.BRIDGE) and Q.garden_target(state).is_empty(),"no new task")
	check(not map.mountain_side_controller.try_arrival(stop_id(2),true),"no chat at reunion")
	check(map.player.route_depth.is_valid(),"the player uses the garden foreground")
	# A single click should run five conversations and resume each leg.
	map._select_destination(map.map_to_screen(map.travel.node_positions[stop_id(8)]))
	check(map.travel.destination_id==stop_id(8),"select the distant ring field immediately")
	for n in [3,4,5,9,8,7,6]:
		var point := stop_id(n)
		var key: String = CHAT+STOPS[n]
		check(map.mountain_side_controller._route_chats.available(state,point),"opened after the ending "+point)
		if n in [7,6]: check(map.travel.request_destination(point),"can reach "+point)
		map.travel.advance(60)
		check(map.travel.current_node_id==point and map.travel.paused and map.event_state.active_id==key,"arrive and pause "+key+" actual "+map.event_state.active_id)
		check(map.content.get_node("Points/N%02d"%n).material==null,"real arrival restores color "+point)
		if failures: return
		var event: Dictionary = map.event_state.active_event()
		check(state.quests==records,"no active quest scene even during chat "+key)
		check(not map.dialogue.picture.requested_visible and map.dialogue.visible,"chat over the map")
		for gender in ["male","female"]:
			var narrator := state.narrative.duplicate(true)
			narrator.identity.gender = gender
			for i in event.lines.size():
				var line := DialogueJournal.render_event_line(event,i,narrator)
				check(not line.is_empty() and ("小哥哥" if gender=="female" else "小姐姐") not in line,"gender and line "+key)
		if n==4:
			var lower: Array = map.travel.shortest_path(stop_id(7),stop_id(8))
			check(lower.size()==2 and lower[0].to==stop_id(9) and lower[1].from==stop_id(9),"both paths open via the landing")
			for branch in [7,8]:
				check(map.travel.revealed_points.has(stop_id(branch)),"lower path revealed "+str(branch))
			map._advance_dialogue()
			await switch_to("dongtian",n)
			check(map.event_state.active_id==key and map.event_state.line_index==1 and map.dialogue.visible,"resume exact line")
		finish_chat(key,event.lines.size())
		check(not map.travel.paused and not map.event_state.is_active() and (map.reward_dialog==null or not map.reward_dialog.visible),"end chat "+key)
		if n in [3,4,5,9]:
			check(map.travel.destination_id==stop_id(8) and map.travel.mode!="idle","continue the same journey "+key)
		else:
			check(map.travel.mode=="idle","stop at chosen destination")
		check(not state.narrative.has("map_dialogue_destination"),"transient destination cleared")
		check(not map.mountain_side_controller.try_arrival(point,true),"no repeat "+key)
		check(state.quests==records,"no quest writes "+key)
		if failures: return
	check(state.narrative.map_dialogues.size()==STOPS.size(),"seven independent map conversations")
	check(entry()==journal and tracking==state.quest_tracking and state.growth.experience==xp,"reward, completion and tracking unchanged")
	check(Depart.awaiting_plan(state) and map.travel.request_destination(Q.GARDEN_ENTRY),"the steps remain reachable")
	map.travel.advance(60)
	check(Depart.story(state).active=="return_plan","only N01 starts the departure")
	if failures: return
	# A later visit in an older save can start on an unheard point in fox form.
	var revisit_story: Dictionary = after_reward.quests[Depart.ID]
	revisit_story.done.append_array(["return_plan","shrine_exit"])
	after_reward.quests[Q.BRIDGE].returned = true
	after_reward.narrative.flags[Roster.TRAVEL_AS_FOX] = true
	after_reward.map_location = {"map_id":Q.GARDEN,"point_id":stop_id(3)}
	check(state.restore(after_reward).is_empty() and MapLoadoutStore.save(state,path).is_empty(),"old garden save")
	await switch_to("dongtian",3)
	check(not map.event_state.is_active() and not Roster.human(state.narrative),"loading alone does not start a new chat")
	map.player.present(map.travel)
	map._recenter_step(1.0,map.content.position)
	map._select_destination(map.map_to_screen(map.travel.map_position))
	check(map.event_state.active_id==CHAT+"bench" and Roster.human(state.narrative),"click the occupied bench to chat")
	if failures: return
	finish_chat(CHAT+"bench",map.event_state.active_event().lines.size())
	await switch_to("dongtian",3)
	check(not map.event_state.is_active() and Roster.human(state.narrative),"keep the private form and receipt across reload")
	check(map.travel.request_destination(Q.GARDEN_ENTRY),"leave again")
	map.travel.advance(60)
	check(not map.event_state.is_active() and Depart.story(state).active.is_empty(),"do not repeat the plan")
	var visit: MapLoadoutState = MapLoadoutStore.candidate(state).state
	visit.set_map_location(A.SHRINE,Q.DOOR)
	check(Q.land_at_door(visit).is_empty() and not Roster.human(visit.narrative),"restore the incoming fox form outside")
	visit.set_map_location(Q.GARDEN,Q.GARDEN_ENTRY)
	check(Q.land_at_door(visit).is_empty() and Roster.human(visit.narrative),"a later garden visit permits human form")
