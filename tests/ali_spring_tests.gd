extends "res://tests/river_quest_tests.gd"
## Real maps, save slots, battle return and shrine travel in an isolated session.
const Q = preload("res://scripts/quests/mountain_side_quests.gd")
const A = Q.Ali
const ID := A.ID
const Roster = A.Roster
const Art = preload("res://scripts/dialogue/dialogue_illustration.gd")

func progress() -> Dictionary:
	return state.quests[ID]

func bind_fox() -> void:
	var start := state.snapshot()
	start.growth.realm = 1
	start.growth.layer = 1
	start.quests[Q.FOX].done = Q.FoxReturn.STEPS.duplicate()
	start.quests[Q.FOX].accepted_location = Q.data.quests[Q.FOX].accepted_location
	start.quests[OldLampQuest.ID].stage = "completed"
	start.quests[OldLampQuest.ID].accepted_location = OldLampQuest.data.accepted_location
	Roster.recruit(start.narrative,Roster.FOX)
	start.narrative.flags[RiverQuest.CULTIVATION_UNLOCKED_FLAG] = true
	for goal: Dictionary in QuestState.definition.objectives: start.quests[QuestState.ID].counts[goal.id] = goal.required
	start.quests[QuestState.ID].story = QuestStory.migrated({"counts":start.quests[QuestState.ID].counts})
	start.quests[RiverQuest.ID].accepted_location = RiverQuest.RIVER
	start.quests[RiverQuest.ID].done = ["traces","injured","entrance","root","mirror","fox_notice","fox_rescue","beasts_gone","fox_release","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book","closing"]
	var error := state.restore(start)
	check(error.is_empty(),"fixture "+error)
	var board: Dictionary = RiverQuest.data.scenes.gift_board.reward
	check(state.add_reward(board).is_empty() and state.select_board(board.item_id).is_empty(),"deploy fox for the story battle")
	state.companion_growth[Roster.FOX].progress = 49000
	check(MapLoadoutStore.save(state,path).is_empty(),"write initial session")

func advance_to(key: String, stop := -1) -> void:
	var i := 0
	check(progress().active==key,"expect "+key+" got "+str(progress().active))
	while not failures and progress().active==key and progress().line!=stop and not progress().reward_pending and i<72:
		var before: int = progress().line
		map._advance_dialogue()
		i += 1
		check(progress().active!=key or progress().line!=before or progress().reward_pending,"stalled at "+key+str(before)+" "+map.dialogue.error_label.text)
	if stop>=0: check(progress().line==stop,"reach "+key+str(stop))

func current_entry() -> Dictionary:
	for item: Dictionary in QuestTracking.entries(state):
		if item.id==ID: return item
	return {}

func go_to_battle(reload_midway: bool) -> void:
	var roars: Array[int] = []
	var watch_roar := func(node: Node):
		if node is AudioStreamPlayer and node.stream!=null and node.stream.resource_path=="res://assets/ambience/abyss-dragon.wav":
			roars.append(map.event_state.line_index)
	node_added.connect(watch_roar)
	var destination := A.MAP+".point.n07" if reload_midway else A.SHORE
	check(map.travel.request_destination(destination),"walk toward shore or distant rest site")
	if reload_midway:
		check(map.travel.mode=="run","distant target starts a run")
		state.spirit_stones += 2 # A change after departure must not alter the retry slot.
	map.travel.advance(60.0)
	check(progress().active=="shadow" and map.travel.current_node_id==A.POOL and map.travel.paused,"R39 halfway")
	if failures: return
	var edge: Dictionary = map.travel.adjacency[A.POOL][0]
	check(map.travel.map_position.is_equal_approx(edge.curve.sample_baked(edge.length*0.5)),"curve midpoint")
	if reload_midway:
		advance_to("shadow",5)
		var halfway: Vector2 = map.travel.map_position
		await switch_to("biluolingyuan",36)
		check(progress().line==5 and map.travel.paused and map.travel.map_position.is_equal_approx(halfway),"restore R39 dialogue")
	advance_to("shadow",7)
	check(roars.is_empty(),"quiet until the guardian surfaces")
	map._advance_dialogue()
	var roar := map.get_node_or_null("TransitionCue") as AudioStreamPlayer
	check(progress().line==8 and "潭水轰然分开" in map.dialogue.text_label.get_parsed_text() and roars==[8],"roar starts with the emergence narration")
	check(roar!=null and roar.playing and roar.bus==&"Effects" and is_equal_approx(roar.volume_db,-7.0),"original dragon sound plays immediately")
	if failures: return
	map.mountain_side_controller.present()
	if reload_midway:
		await switch_to("biluolingyuan",36)
		check(progress().line==8 and not map.has_node("TransitionCue"),"restoring the emergence does not replay the roar")
	advance_to("shadow",9)
	check(current_entry().people.size()==2 and QuestTracking.targets(current_entry()).is_empty(),"guardian revealed, shore marker removed")
	advance_to("shadow",13)
	if failures: return
	if reload_midway:
		var prior := FileAccess.get_file_as_bytes(Slots.quick_path())
		root.get_node("GameSettings").apply_values({"quick_save":false},false)
		check(A.checkpoint(state,path).is_empty() and prior==FileAccess.get_file_as_bytes(Slots.quick_path()),"disabled autosave leaves 01 intact")
		root.get_node("GameSettings").apply_values({"quick_save":true},false)
		var draw := MapLoadoutStore.candidate(state)
		check(not A.settle(draw.state,"defeat","retreat").is_empty() and A.battle_ready(draw.state),"retreat cannot settle the guardian encounter")
		check(A.settle(draw.state,"draw","draw").is_empty() and A.saved(draw.state).outcome=="withdraw","draw takes the non-victory opening")
	var presentation := root.get_node("MapPresentation")
	var had_popups := map.encounter_dialog != null
	map._advance_dialogue()
	check(presentation.transitioning and current_scene==map and not map.can_process(),"warning immediately starts the outgoing fade")
	check(had_popups or map.encounter_dialog==null,"direct entry skips optional encounter views")
	for i in 500:
		if current_scene!=map and not presentation.transitioning: break
		await process_frame
	node_added.disconnect(watch_roar)
	check(roars==[8],"no extra roar on refresh, further dialogue or battle entry")
	check(current_scene!=map,"forced battle "+map.dialogue.error_label.text)

func outcome(result: String) -> void:
	var game: GameManager = current_scene.get_node("GameManager")
	var flow = current_scene.get_node("MapBattleReturn")
	var ui = current_scene.get_node("MainUI")
	game.set_process(false)
	check(game.enemy_id=="base.enemy.tanyingmuqiu" and flow.retreat_point_id==A.POOL,"direct story battle")
	check(game.simulation.state.phase==GameState.Phase.PREPARATION and ui._retreat_button.disabled and not game.request_retreat(),"no preparation retreat")
	check(not (await flow.return_to_map()).is_empty() and current_scene!=map and A.battle_ready(state),"preparation cannot skip the battle via map return")
	check(game._followers.any(func(c):return c.definition.name=="阿璃" and c.definition.portrait.ends_with("-lianqi-zhuji.png")),"human battle member")
	var quick := MapLoadoutStore.candidate(state)
	var problem := MapLoadoutStore.load_into(quick.state,Slots.quick_path())
	check(problem.is_empty() and A.saved(quick.state).done==["form"] and A.saved(quick.state).active=="" and quick.state.map_location.point_id==A.POOL,"clean N36 quick slot "+problem)
	check(quick.state.companion_growth[Roster.FOX].progress == 49000, "Story checkpoint keeps pre-battle companion progress")
	if failures: return
	if result=="victory": check(quick.state.spirit_stones+2==state.spirit_stones,"departure delta through manual reload")
	game.start_battle()
	check(ui._retreat_button.disabled and not game.request_retreat() and not game.simulation.request_retreat() and game.simulation.state.retreat_at_usec<0,"no retreat or countdown after starting")
	var victim := game.enemies[0] if result=="victory" else game.party[0]
	var attacker := game.party[0] if result=="victory" else game.enemies[0]
	game.simulation.t01.direct_hp(victim,victim.hp,attacker,game.simulation.state.time_usec,"test")
	game._process(.1)
	check(game.simulation.state.finish_reason==result and flow.reward_error.is_empty(),"settle "+result+" "+flow.reward_error)
	if result == "victory":
		check(game.loot_companion_caption == "阿璃　修为 +64（升至二层）", "Named companion reward")
	else:
		check(game.loot_companion_caption.is_empty(), "No reward after defeat")
	if failures: return
	var issue: String = await flow.return_to_map()
	await settle()
	check(issue.is_empty() and current_scene==map and map.travel.current_node_id==A.POOL,"land on pool "+issue)
	check(state.battle_rewards.size()==int(result=="victory") and not state.encounter_cooldowns.has(A.BATTLE),"loot and respawn "+result)
	var companion: Dictionary = state.companion_growth[Roster.FOX]
	check((companion.layer == 2 and companion.progress == 5400) if result == "victory" else (companion.layer == 1 and companion.progress == 49000), "Story reward belongs to the winning branch only")
	check(progress().active=="mirror" and progress().outcome==result,"correct branch "+result)
	if failures: return
	var ev := Q.current_event(state,ID)
	var offset := 8 if result=="defeat" else 0
	check(Art.page_at(ev.illustration,4+offset)==0 and Art.page_at(ev.illustration,7+offset)==-1 and Art.page_at(ev.illustration,14+offset)==1,"mirror cut points")
	if result=="defeat":
		check(state.growth.resources.hp==100 and "小姐姐" in DialogueJournal.render_event_line(ev,1,state.narrative),"1 HP and female voice")
		check("向你汇聚" in ev.lines[9],"defeat line")
		advance_to("mirror",3)
		await switch_to("biluolingyuan",36)
		check(progress().line==3 and progress().active=="mirror","resume on palm tap")
	advance_to("mirror")
	await spring_view()
	if failures: return
	check(state.records["base.map_item.broken_mirror"].description.count("一线淡青")==1,"mirror retains the mark")
	check(A.target(state)==A.SPRING and map.travel.route_checkpoints.get(A.ROUTE,{}).is_empty(),"free passage")
	check(map.travel.request_destination(A.SHORE),"can leave N36")
	map.travel.advance(40.0)
	check(map.travel.current_node_id==A.SHORE and not map.event_state.is_active(),"no repeat battle")
	check(MapLoadoutStore.load_into(quick.state,Slots.quick_path()).is_empty() and A.saved(quick.state).done==["form"],"battle return preserves 01")

func spring_view() -> void:
	var presentation := root.get_node("MapPresentation")
	var dew := preload("res://scripts/map/biluolingyuan/spirit/dew.gd").ORIGIN
	var last: int = A.data.quests[ID].scenes.vision.lines.size()-1
	advance_to("vision",last)
	check(not presentation.transitioning and map.dialogue.visible,"show the last instruction before moving")
	if failures: return
	var visited := state.map_visited.duplicate(true)
	var zoom: float = map.zoom_factor
	var initial_scale: Vector2 = map.content.scale
	var fixed_scale := true
	var feet: Vector2 = map.travel.map_position
	map._advance_dialogue()
	check(presentation.transitioning and map.event_state.phase=="spring_view" and map.travel.paused,"lock travel for the spring view")
	check(not map.can_save_timed_checkpoint() and not map.can_use_region_header_action(),"no input during the pan")
	var hold := 0.
	while presentation.transitioning:
		await process_frame
		if map.content.scale!=initial_scale or map.zoom_factor!=zoom: fixed_scale = false
		var glimpse: Variant = map._sight.material.get_shader_parameter("glimpse")
		# The fog can be almost clear a frame before the pan reaches the edge.
		# Measure the stationary interval only once the full reveal is reached.
		if glimpse == null or glimpse.z != 1.0: continue
		if hold==0.:
			var center: Vector2 = map.map_viewport.size * .5
			var destination: Vector2 = map._bounded_position(center-dew*initial_scale)
			check(map.content.position.is_equal_approx(destination) and Rect2(Vector2.ZERO,map.map_viewport.size).has_point(map.content.transform*dew),"show the suspended drop within the map bounds, expected %s got %s" % [destination,map.content.position])
			check(not map._sight.in_range(dew) and Vector2(glimpse.x,glimpse.y)==dew,"only the mist opens at the spring")
			check(map.quest_tracker_controller.markers.modulate.a==0. and map.travel.paused,"clear the markers and keep travel locked")
		hold += root.get_process_delta_time()
	check(fixed_scale,"keep player zoom throughout both pans and the hold")
	check(absf(hold-3.)<.15,"three stationary seconds, got "+str(hold))
	var body: Vector2 = map.player.transform * map.player.offset
	var scale: float = map._fit_scale() * zoom
	check(map.content.position.is_equal_approx(map._bounded_position(map.map_viewport.size*.5-body*scale)) and is_equal_approx(map.content.scale.x,scale),"return to the player at the prior zoom")
	check(map._sight.material.get_shader_parameter("glimpse").z==0. and map.quest_tracker_controller.markers.modulate.a==1.,"restore normal sight and markers")
	check(not map.travel.paused and not map.event_state.is_active() and feet==map.travel.map_position and visited==state.map_visited,"no travel or exploration credit")

func array_view(offer: int, scene: Dictionary) -> void:
	var presentation := root.get_node("MapPresentation")
	var gate := preload("res://scripts/map/biluolingyuan/spirit/gate.gd").CENTER
	var scale: Vector2 = map.content.scale
	var visited := state.map_visited.duplicate(true)
	check(presentation.transitioning and map.travel.paused and map.event_state.phase=="spring_view","lock on raising the jade")
	map._advance_dialogue()
	check(progress().line==offer+1 and not map.dialogue.next_marker.visible,"cannot skip the first response")
	var held := 0.
	var lit := 0.
	var fixed := true
	while presentation.transitioning:
		await process_frame
		if map.content.scale!=scale or not map.travel.paused or map.travel.current_node_id!=A.SPRING: fixed = false
		var echo: Node2D = map.content.get_node_or_null("JadeEcho")
		if echo!=null and echo.visible: lit += minf(root.get_process_delta_time(),.075)
		var view: Variant = map._sight.material.get_shader_parameter("glimpse")
		if view!=null and view.z==1.:
			if held==0.:
				check(Vector2(view.x,view.y)==gate and not map._sight.in_range(gate),"reveal only the distant array")
				check(map.content.position.is_equal_approx(map._bounded_position(map.map_viewport.size*.5-gate*scale)),"array in view")
			held += minf(root.get_process_delta_time(),.075)
	check(fixed and absf(held-3.)<.15 and absf(lit-3.)<.15,"three seconds at unchanged zoom, hold %s lit %s" % [held,lit])
	check(progress().line==offer+2 and "那座石台" in map.dialogue.text_label.get_parsed_text(),"automatic handoff to Ali")
	check(map.travel.paused and map.dialogue.backdrop.self_modulate.a==0. and state.map_visited==visited,"stay at the spring while showing the array")
	var framed: Vector2 = map.content.position
	await switch_to("biluolingyuan",35)
	check(not progress().reward_pending and progress().line==offer+2 and state.owns_item(Q.data.quests[ID].item_reward.item_id),"accepted gift survives reload")
	check(map.content.get_node("Background/BareRoot").visible,"bare root survives reload")
	check(not presentation.transitioning and map.content.position.is_equal_approx(framed),"resume at array without another pan")
	advance_to("spring",int(scene.array_lift_line))
	map._advance_dialogue()
	check(presentation.transitioning and progress().line==scene.array_lift_line and "再托起玉" in map.dialogue.text_label.get_parsed_text(),"cannot skip the second lift")
	lit = 0.
	while presentation.transitioning:
		await process_frame
		if not map.content.position.is_equal_approx(framed) or not map.travel.paused: fixed = false
		var echo: Node2D = map.content.get_node_or_null("JadeEcho")
		if echo!=null and echo.visible: lit += minf(root.get_process_delta_time(),.075)
	check(fixed and absf(lit-3.)<.15 and progress().line==scene.array_lift_line+1,"second three-second pulse leads to the guardian: "+str(lit))
	advance_to("spring",scene.lines.size()-1)
	check(map.content.position.is_equal_approx(framed) and map.travel.paused and "香火气" in map.dialogue.text_label.get_parsed_text(),"hold until last line")
	if failures: return
	map._advance_dialogue()
	check(presentation.transitioning and map.travel.paused and not map.dialogue.visible,"return before unlocking")
	while presentation.transitioning: await process_frame
	var body: Vector2 = map.player.transform * map.player.offset
	check(map.content.position.is_equal_approx(map._bounded_position(map.map_viewport.size*.5-body*scale)) and map.content.scale==scale and map.travel.current_node_id==A.SPRING,"return to the player at N35")
	check(not map.travel.paused and not map.event_state.is_active() and map._sight.material.get_shader_parameter("glimpse").z==0.,"restore travel and sight")
	check(map.dialogue.backdrop.self_modulate.a==1. and map.quest_tracker_controller.markers.modulate.a==1.,"restore backdrop and markers")

func visit_locked_shrine() -> void:
	await switch_to("wumingjiuci",26)
	if not map.event_state.is_active(): map._select_destination(map.map_to_screen(map.travel.map_position))
	finish_scene("array")
	var exit: Dictionary = map.exits_by_point[A.LANDING]
	check(not map._exit_lock_hint(exit).is_empty() and not map._try_open_exit(A.LANDING),"inspecting the seven stones does not unlock travel")
	map._select_destination(map.map_to_screen(map.travel.map_position))
	check(not map.is_exit_open(),"no destination before the first crossing")
	finish_scene("array_again")
	var issue := await preload("res://scripts/map/map_transfer.gd").run(map,exit)
	check(not issue.is_empty() and current_scene==map,"unopened shrine cannot transfer directly")

func jade_and_return() -> void:
	arrive(35)
	check(map.event_state.active_id==A.TOAD and progress().active=="","guard before spring")
	check(map.encounter_dialog.enemy_description.text==map.event_state.active_event().dew_description,"dew above the pool before the gift")
	map._retreat_encounter()
	check(A.target(state)==A.SPRING and not state.has_reward(Q.data.quests[ID].item_reward.id),"no jade for retreat")
	state.growth.resources.hp = 3000
	map.player_status.set_resource("hp",30)
	arrive(35)
	await map._start_encounter_battle()
	if current_scene==map:
		check(false,"toad battle "+map.encounter_dialog.error_label.text)
		return
	var game: GameManager = current_scene.get_node("GameManager")
	var flow = current_scene.get_node("MapBattleReturn")
	game.set_process(false)
	check(game.allow_retreat and game.simulation.allow_retreat and not current_scene.get_node("MainUI")._retreat_button.disabled,"ordinary toad encounter retains retreat")
	game.start_battle()
	game.simulation.t01.direct_hp(game.enemies[0],game.enemies[0].hp,game.party[0],0,"test")
	game._process(.1)
	check((await flow.return_to_map()).is_empty(),"return to spring")
	await settle()
	var fall: int = A.data.quests[ID].scenes.spring.jade_fall_line
	advance_to("spring",fall-1)
	if failures: return
	var sparks: Node2D = map.content.get_node_or_null("Background/SpiritVein/Jade")
	check(not map.content.has_node("Background/BareRoot") and sparks!=null and sparks.visible,"drop still hangs and glows before the catch")
	map._advance_dialogue()
	check(progress().line==fall and "青露已坠入阿璃掌心" in map.dialogue.text_label.get_parsed_text(),"catch narration starts")
	check(map.content.get_node("Background/BareRoot").visible and not sparks.visible,"jade and particles vanish together on the first frame")
	check(not A.jade_collected(state) and not state.owns_item(Q.data.quests[ID].item_reward.item_id),"catch does not grant the jade")
	await switch_to("biluolingyuan",35)
	check(progress().line==fall and map.content.get_node("Background/BareRoot").visible and not map.content.has_node("Background/SpiritVein/Jade"),"restore the bare root during the catch")
	advance_to("spring")
	if failures: return
	var jade: Dictionary = Q.data.quests[ID].item_reward
	var scene := Q.current_event(state,ID)
	var offer: int = progress().line
	check(progress().reward_pending and map.reward_dialog.visible and scene.line_speakers[offer]=="base.enemy.tanyingmuqiu" and "你且收好" in scene.lines[offer] and "古镜" in scene.lines[offer],"receipt when the guardian entrusts the jade for the mirror")
	check(map.reward_dialog.heading.text=="获得物品" and map.reward_dialog.accept_button.get_node("AcceptCaption").text=="收下","explicit pickup")
	var tile: Dictionary = map.reward_dialog.card.entry
	check(tile.id==jade.item_id and tile.name=="碧灵玉" and tile.quantity==1 and tile.key_item and tile.category=="key" and tile.subcategory=="关键物品","one key item")
	map.reward_dialog.request_close()
	map._advance_dialogue()
	check(not map.reward_dialog.close_button.visible and map.reward_dialog.visible and not state.has_reward(jade.id) and not state.owns_item(jade.item_id),"no passive pickup")
	await switch_to("biluolingyuan",35)
	check(progress().reward_pending and map.reward_dialog.visible and not state.owns_item(jade.item_id),"jade receipt reload")
	check(map.content.get_node("Background/BareRoot").visible and not map.content.has_node("Background/SpiritVein/Jade"),"no hanging jade while the receipt is pending")
	var legacy := progress().duplicate(true)
	legacy.line = scene.lines.size()-1
	check(Q.valid(ID,legacy),"earlier end-of-scene receipt still loads")
	var conflict := MapLoadoutStore.candidate(state)
	conflict.state.granted_rewards[jade.id] = {"item_id":jade.item_id,"quantity":2}
	var warning := Q.command(conflict.state,directory+"conflict.json",ID,"accept")
	check("碧灵玉" in warning and A.saved(conflict.state).reward_pending,"receipt discrepancy stops the grant: "+warning)
	map.reward_dialog.accept_button.pressed.emit()
	check(not map.reward_dialog.visible and state.has_reward(jade.id) and progress().line==offer+1 and "托起碧灵玉" in scene.lines[progress().line],"thank the guardian after accepting")
	check(map.content.get_node("Background/BareRoot").visible,"root stays bare after accepting the jade")
	await array_view(offer,scene)
	check(A.target(state)==A.ARRAY and state.storage.quantities_by_item().get(jade.item_id,0)==1,"one jade after spring dialogue")
	if failures: return
	arrive(6)
	check(progress().line==1,"a familiar array skips the first observation")
	advance_to("array",12)
	var ctrl = map.mountain_side_controller
	ctrl._choose("defer")
	map._advance_dialogue()
	check(progress().deferred and not map.event_state.is_active(),"wait at array")
	await switch_to("biluolingyuan",6)
	ctrl = map.mountain_side_controller
	check(progress().deferred and not map.event_state.is_active(),"array waits across a reload")
	check(map._try_start_event(A.ARRAY,"click",true) and progress().line==12,"short second prompt")
	ctrl._choose("agree")
	check(A.crossing(state),"ready to enter")
	if failures: return
	var day := WorldCalendar.current_day(state.calendar)
	map._zoom_at(1., map.map_to_screen(map.player.position))
	var target: Dictionary = map.exits_by_point[A.ARRAY]
	var original: String = target.scene
	target.scene = "res://scenes/maps/not_a_map.tscn"
	await ctrl._enter_array()
	check(A.crossing(state) and not A.has_landed(state) and current_scene==map and map.dialogue.error_label.visible,"failed landing stays locked and retries on the same line")
	target.scene = original
	var zoom_changes: Array[float] = []
	var watch_zoom := func():
		if current_scene != null and zoom_changes.is_empty():
			if current_scene.zoom_factor != 1. or not is_equal_approx(current_scene.content.scale.x, current_scene._fit_scale()):
				zoom_changes.append(current_scene.content.scale.x)
	process_frame.connect(watch_zoom)
	await ctrl._enter_array()
	process_frame.disconnect(watch_zoom)
	map = current_scene
	state = map.loadout
	await settle()
	check(zoom_changes.is_empty() and map.zoom_factor == 1., "keep 100% zoom through departure, transfer and landing")
	check(state.map_location.point_id==A.LANDING and A.has_landed(state) and WorldCalendar.current_day(state.calendar)==day,"first landing recorded instantly")
	check(not map._try_open_exit(A.LANDING) and not A.can_return_to_cavern(state,A.ARRAY) and state.storage.quantities_by_item().get(jade.item_id,0)==1,"landing conversation takes priority and keeps jade")
	if failures: return
	check(RiverQuest.arrival(state,A.SHRINE,A.LANDING).is_empty(),"old observations yield to landing")
	advance_to("return",17)
	if failures: return
	check(map.dialogue.picture.requested_visible and map.dialogue.picture.illustration.texture.resource_path.ends_with("map-event-z17-7.png"),"hand at the shrine")
	check(map.mountain_side_controller.reply_row.visible and map.event_state.phase=="dialogue_paused","wait for invitation")
	map._advance_dialogue()
	check(progress().line==17,"no skipping")
	await create_timer(0.6).timeout
	map.mountain_side_controller._answer_reply()
	advance_to("return")
	check(progress().reward_pending and map.reward_dialog.card.entry.quantity==20,"experience offered at the shrine, separate from jade")
	map._accept_reward()
	check(Q.completed(state,ID) and current_entry().stage_id=="completed" and current_entry().category=="character","completed transformation stays in the character category")
	check(A.can_return_to_cavern(state,A.ARRAY) and not RiverQuest.allowed(state,"array_again"),"only shrine travel remains after the conversation")

func return_from_shrine() -> void:
	await switch_to("wumingjiuci",26)
	check(not map.is_exit_open() and not map.event_state.is_active(),"restoring N26 does not replay or transfer")
	var day := WorldCalendar.current_day(state.calendar)
	var jade: String = A.data.quests[ID].item_reward.item_id
	var exit: Dictionary = map.exits_by_point[A.LANDING].duplicate(true)
	check(exit.trigger=="click" and not exit.navigation_enabled and exit.target_point==A.ARRAY,"manual destination is the cavern array only")
	exit.target_point = A.ENTRANCE
	check(not map._exit_lock_hint(exit).is_empty(),"another landing point is blocked")
	if failures: return
	var pointer: Vector2 = map.map_to_screen(map.travel.map_position)
	map._select_destination(pointer)
	check(map.is_exit_open() and not map.exit_dialog.confirm_button.disabled and map._active_exit.target_point==A.ARRAY,"click N26 to confirm cavern travel")
	map._cancel_exit()
	check(not map.is_exit_open() and not map.travel.paused and state.map_location.point_id==A.LANDING,"cancel stays at N26")
	if failures: return
	map._select_destination(pointer)
	var zoom: float = map.zoom_factor
	await map._complete_exit()
	map = current_scene
	state = map.loadout
	await settle()
	check(map.definition.id==A.MAP and map.travel.current_node_id==A.ARRAY and state.map_location.point_id==A.ARRAY,"N26 sends the player to N06")
	check(map.zoom_factor==zoom and not map.is_exit_open() and not map.event_state.is_active(),"keep zoom without replay or bounce")
	check(WorldCalendar.current_day(state.calendar)==day and state.storage.quantities_by_item().get(jade,0)==1 and Q.completed(state,ID),"instant travel keeps jade and completed quest")

func other_stories() -> void:
	var c := MapLoadoutStore.candidate(state)
	check(c.error.is_empty(),"can restore final record")
	if failures: return
	var actor: MapLoadoutState = c.state
	var slash := Q.FoxReturn.first_slash_event(Q.data.quests[Q.FOX],Q.data.presentation,actor.narrative)
	check("手指" in slash.lines[0] and slash.line_speakers[1]=="base.npc.ali","human moon slash retelling")
	var chapter := QinglanDepartureQuest.story(actor)
	chapter.accepted_location = QinglanDepartureQuest.data.accepted_location
	chapter.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test"]
	chapter.token_received = true
	var place: Dictionary = QinglanDepartureQuest.data.locations.trial_intro
	actor.set_map_location(place.map_id,place.point_id)
	var issue := QinglanDepartureQuest.command(actor,directory+"trial.json","begin","trial_intro")
	check(issue.is_empty(),"trial with Ali "+issue)
	var event := QinglanDepartureQuest.event("trial_intro",actor)
	check(event.line_speakers.has("base.npc.ali") and "阿璃" in event.lines[4],"human trial dialogue")
	check("阿璃" in QinglanDepartureQuest.event("trial_passed",actor).lines[2],"human greeting after trial")
	check("又暖了" in QinglanDepartureQuest.event("letters",actor).lines[-2],"mirror is familiar at lights-out")
	var speech := Q.event(ID,"mirror")
	chapter = QinglanDepartureQuest.story(actor)
	chapter.done.append("letters")
	A.adapt(speech,{"active":"mirror","outcome":"victory"},actor)
	check("写完信" in speech.lines[6],"letters before the pool")
	var male := actor.narrative.duplicate(true)
	male.identity.gender = "male"
	var loss := Q.event(ID,"mirror")
	A.adapt(loss,{"active":"mirror","outcome":"defeat"},actor)
	check("小哥哥" in DialogueJournal.render_event_line(loss,1,male) and "他都站不稳" in DialogueJournal.render_event_line(loss,7,male),"male defeat")
	var old := Q.event(ID,"return")
	RiverQuest.story(actor).done.erase("array")
	A.adapt(old,{"active":"return"},actor)
	check(old.lines[2]==old.unseen,"first view of seven stones")
	old = Q.event(ID,"return")
	RiverQuest.story(actor).done.append("array")
	A.adapt(old,{"active":"return"},actor)
	check("上回" in old.lines[2],"previous visit to seven stones")

func run() -> void:
	create_timer(140).timeout.connect(func(): quit(2))
	directory = "user://ali-spring-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false,"quick_save":true})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	seed_quest_save(path,A.MAP,16)
	await switch_to("biluolingyuan",16)
	if failures: quit(1); return
	check(A.target(state)=="" and MapEventRegistry.encounter_at(A.POOL).is_empty(),"no fox no battle")
	bind_fox()
	if failures: quit(1); return
	check(A.target(state).is_empty() and current_entry().is_empty() and A.POOL not in MountainSideQuests.marker_points(state,A.MAP),"no early quest or pool marker")
	await visit_locked_shrine()
	if failures: quit(1); return
	await switch_to("biluolingyuan",5)
	check(map.event_state.active_id=="base.map_event.ali.observe.intro","fox leads at cave entry")
	map._advance_dialogue()
	state.encounter_cooldowns[A.TOAD] = WorldCalendar.current_day(state.calendar)+20
	map._sync_calendar(false)
	arrive(35)
	check(map.event_state.active_id=="base.map_event.ali.observe.spring","early dew")
	map._advance_dialogue()
	state.encounter_cooldowns[A.TOAD] = WorldCalendar.current_day(state.calendar)
	map._sync_calendar(false)
	arrive(6)
	check(map._try_start_event(A.ARRAY,"click",true) and not map.is_exit_open(),"inspect dormant array")
	map._advance_dialogue()
	map._ensure_companion_view()
	check(map.companion_screen.profile.name=="小狐狸","initial form")
	arrive(36)
	for line in [3,6]:
		advance_to("form",line)
		if failures: quit(1); return
		var face := map.dialogue.portrait.texture as AtlasTexture
		check(map.dialogue.speaker_name.text=="？？？" and map.dialogue.portrait.visible and face!=null and face.atlas.resource_path=="res://assets/ui-portrait-pangbai.webp","unseen voice uses narrator portrait")
	check(current_entry().is_empty(),"voice alone does not start the chapter")
	advance_to("form",7)
	check(current_entry().get("category")=="character" and current_entry().people[0].name=="少女" and state.quest_tracking.ids==[A.ID],"human reveal starts chapter without naming Ali")
	advance_to("form",10)
	check(map.dialogue.picture.requested_visible and map.dialogue.picture.illustration.texture.resource_path.ends_with("map-event-z17-1a.png"),"human reveal art")
	check(map.dialogue.speaker_name.text=="少女" and map.dialogue.portrait.visible and map.dialogue.portrait.texture.atlas.resource_path==A.data.speakers["base.npc.ali.girl"].portrait,"girl portrait after reveal")
	advance_to("form",37)
	check(current_entry().people[0].name=="少女","no early name")
	advance_to("form",38)
	check(current_entry().people.size()==1 and Roster.human(state.narrative),"name revealed")
	advance_to("form")
	if failures: quit(1); return
	map._ensure_companion_view()
	check(map.companion_screen.profile.name=="阿璃","companion page refresh")
	check(map.companion_screen.progress.value == 49000,"Changing form keeps fox progress")
	await settle()
	if map.guides!=null: map.guides.memory.remember("task")
	map.set_task_open(true)
	check(map.is_task_open(),"open task panel")
	if not map.is_task_open(): quit(1); return
	map.task_screen.sidebar.select_category("side")
	check(not map.task_screen.task_list.cards.has(ID),"the transformation is outside the side category")
	map.task_screen.sidebar.select_category("character")
	map.task_screen.task_list.select_task(ID)
	check(map.task_screen.task_list.cards.has(ID) and map.task_screen.task_list.selected_task_id==ID,"select Ali's character quest")
	map.set_task_open(false)
	var base := state.snapshot()
	for result in ["victory","defeat"]:
		if result=="defeat":
			check(state.restore(base).is_empty(),"reset isolated branch")
			map._place_after_encounter(A.POOL)
			check(MapLoadoutStore.save(state,path).is_empty(),"save branch")
		await go_to_battle(result=="victory")
		if failures: quit(1); return
		await outcome(result)
		if failures: quit(1); return
	await jade_and_return()
	if not failures: other_stories()
	if not failures: await return_from_shrine()
	if not failures:
		check(map._try_open_exit(A.ARRAY) and map.event_state.active_id=="base.map_event.ali.observe.silent","array dormant on revisit")
		map._advance_dialogue()
		state.encounter_cooldowns[A.TOAD] = WorldCalendar.current_day(state.calendar)
		map._sync_calendar(false)
		arrive(35)
		check(map.event_state.active_id==A.TOAD and map.content.get_node("Background/BareRoot").visible,"respawn restores only the toad")
		check(map.encounter_dialog.location_illustration.get_node("BareRoot").visible,"no jade in the returning toad illustration")
		map._retreat_encounter()
		arrive(28)
		check(map.encounter_dialog.visible and not map.encounter_dialog.location_illustration.get_node("BareRoot").visible,"other encounters reuse the unmodified illustration panel")
	Meta.stop()
	map.deactivate_location()
	map.free()
	root.get_node("MapPresentation").music.stop()
	print("ALI_SPRING ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
