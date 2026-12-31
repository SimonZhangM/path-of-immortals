extends "res://tests/ali_spring_tests.gd"
## Continue from the shrine without replaying the unrelated cavern battle.
const Depart = preload("res://scripts/quests/qinglan_departure_quest.gd")
const DECAYED := "res://assets/map-quyu-dongtian-shuaibai.png"
const RESTORED := "res://assets/map-quyu-dongtian-muling.png"
const DRY_THUMB := "res://assets/map-worldmap-suolue-dongtian.png"
const GREEN_THUMB := "res://assets/map-worldmap-suolue-dongtian-muling.png"
const GOLD_TITLE := "res://assets/map-worldmap-title-dongtian.png"
const PLAQUE := "res://assets/map-title-dongtian-complete.png"
const DRY_MUSIC := "res://assets/bgm-qiyundongtian-1.mp3"
const GREEN_MUSIC := "res://assets/bgm-qiyundongtian-2.mp3"
const SHRINE_MARKER := "base.world_location.wumingjiuci"
const GARDEN_MARKER := "base.world_location.dongtian"

func bridge() -> Dictionary:
	return state.quests[Q.BRIDGE]

func preview(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await settle()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tmp/bridge-breeze-"+label+".png")

func entry() -> Dictionary:
	for item: Dictionary in QuestTracking.entries(state):
		if item.id==Q.BRIDGE: return item
	return {}

func read_until(key: String, line: int) -> void:
	for i in 100:
		if bridge().active!=key or int(bridge().line)>=line: break
		map._advance_dialogue()
	check(bridge().active==key and bridge().line==line,"dialogue cursor "+key+" "+str(bridge()))

func check_picture(expected: String) -> void:
	var picture: MapEventPicture = map.dialogue.picture
	var actual := ""
	if picture.requested_visible:
		actual = picture.illustration.texture.resource_path
	var target := "" if expected.is_empty() else "res://assets/map-event-qiaoshangfengliang-"+expected+".png"
	check(actual==target,"%s[%d] expected %s, got %s"%[bridge().active,bridge().line,target,actual])

func revisit(target: String) -> void:
	# The last reload now centers the camera on N04, outside sight of N01.
	map.player.present(map.travel)
	map._recenter_step(1.0,map.content.position)
	map._select_destination(map.map_to_screen(map.travel.map_position))
	check(map.is_exit_open() and map._active_exit.target_point==target,"occupied node opens the matching passage")
	if failures: return
	await map._complete_exit()
	map = current_scene
	state = map.loadout
	await settle()
	check(state.map_location.point_id==target and not map.is_exit_open() and not map.event_state.is_active(),"no bounce or replay at "+target)

func garden_shows(texture: String) -> bool:
	for layer in ["Background","GatehouseRoof"]:
		var node = map.content.get_node(layer)
		if node.material!=null or node.texture.resource_path!=texture: return false
	return true

func garden_wind_active() -> bool:
	var foliage := map.content.get_node_or_null("Background/Breeze/LeafClusters") as MeshInstance2D
	if not foliage or not foliage.visible or foliage.texture.resource_path!=RESTORED: return false
	var cover = map.content.get_node("Parapets")
	return cover._tree.material!=null and cover._tree.material==cover._steps.material and cover.material==null

func plaque_shown() -> bool:
	var plaque: TextureRect = map.status_header.map_title
	return plaque.is_visible_in_tree() and plaque.modulate.a==1.0 and plaque.texture.atlas.resource_path==PLAQUE

func check_garden_card(expected: String) -> void:
	var sidebar: Control = map.world_map.sidebar
	check(sidebar.location_title.visible and not sidebar.location_name.visible and sidebar.location_title.texture.atlas.resource_path==GOLD_TITLE,"gold garden name")
	check(sidebar.picture.texture.resource_path==expected and entry().location.image==expected,"world and quest thumbnails agree")
	check(preload("res://scripts/entry/save_catalog.gd").new().describe(path,1).picture==expected,"saved garden thumbnail "+expected)

func bloom() -> void:
	var audio := root.get_node("MapPresentation")
	var light = map.dialogue.get_node_or_null("MirrorBreath")
	check(map.definition.music.is_empty() and audio.music_state=="leaving" and audio.playlist==[DRY_MUSIC],"the first glow fades out the dry garden track")
	check(bridge().line==0 and map.event_state.current_line().begins_with("（你一脚踏下最后一级石阶") and light!=null and light.is_visible_in_tree() and light.strength>0.0,"first line already lights the mirror")
	if failures: return
	var settings := root.get_node("GameSettings")
	settings.apply_values({"map_particles":false},false)
	check(not light.visible and not light.is_processing() and bridge().line==0,"particle switch does not advance the story")
	settings.apply_values({"map_particles":true},false)
	await create_timer(0.45).timeout
	check(audio.music.music_gain>0 and audio.music.music_gain<audio.MUSIC_VOLUME,"gradual fade independent of particle settings")
	var elapsed: float = light.clock
	map._advance_dialogue()
	check(light==map.dialogue.get_node("MirrorBreath") and light.visible and light.clock>=elapsed and bridge().line==1,"Ali's line keeps the same light")
	read_until("bloom",4)
	if failures: return
	await create_timer(1.2).timeout
	check(audio.music_state=="stopped" and not audio.music.playing,"the first track ends once and stays silent through the mirror dialogue")
	check(map.get_node("MapAmbience/Loop0").volume_linear>0 and not map.get_node("MapAmbience/Loop0").stream_paused,"cold wind continues in the gap")
	await switch_to("dongtian",4)
	check(map.definition.music.is_empty(),"a save during the light does not restart the first track")
	await audio.finish_loading_music(map.definition)
	check(not audio.music.playing,"ambience only on a mid-dialogue load")
	check(garden_shows(DECAYED) and not Q.garden_revived(state) and map.event_state.current_line()=="是潭里的木灵气！这回往外跑了！","still decayed while Ali speaks")
	var mix = map.get_node("MapAmbience")
	var wind: AudioStreamPlayer = mix.get_node("Loop0")
	var breeze: AudioStreamPlayer = mix.get_node("Loop2")
	check(mix._layers.size()==3 and breeze.stream.resource_path=="res://assets/ambience/bay-air.ogg","two cold winds and one soft breeze, no leaf loop")
	check(wind.playing and not breeze.playing and not mix.get_node("Call").playing,"cold wind only before the wave, including a reload")
	check_picture("4")
	light = map.dialogue.get_node_or_null("MirrorBreath")
	check(light!=null and light.visible and light.get_index()<map.dialogue.picture.get_index(),"resume with the glow underneath the painting")
	# Exercise a fully visible picture, not just its transparent first frame.
	await create_timer(0.65).timeout
	check(map.dialogue.picture.visible and map.dialogue.picture.modulate.a>0.99,"mirror on screen before the wave")
	if failures: return
	await preview("bridge")
	var focus: Vector2 = map.content.position
	var zoom: Vector2 = map.content.scale
	map._advance_dialogue()
	var wave: ShaderMaterial = map.content.get_node("Background").material
	check(audio.playlist==[GREEN_MUSIC] and audio.music_state=="resuming" and is_zero_approx(audio.music.music_gain),"second track begins silently with the first wave frame")
	check(wave!=null and wave==map.content.get_node("GatehouseRoof").material and wave.get_shader_parameter("origin_px")==map.travel.map_position,"both layers radiate from the player")
	check(map.event_state.phase=="spring_view" and not map.dialogue.visible and map.travel.paused,"clear view during revival")
	check(light==map.content.get_node_or_null("MirrorBreath") and light.is_visible_in_tree() and light.z_index>map.player.z_index,"mirror stays in front of the player as the picture closes")
	if failures: return
	map._advance_dialogue()
	check(bridge().line==5 and Q.garden_revived(state),"saved before playback and protected from skipping")
	await create_timer(1.5).timeout
	check(audio.music.music_gain>0 and audio.music.music_gain<audio.MUSIC_VOLUME,"music rises while the garden turns green")
	var radius := float(wave.get_shader_parameter("radius_px"))
	check(radius>0 and radius<map._source_size().x*0.5,"intermediate partial revival")
	var garden = map.content.get_node("Background/Breeze")
	check(not garden.is_processing() and not garden.visible and garden._active.is_empty(),"partial revival keeps the garden still despite the saved stage")
	check(light.visible and light.wave_progress>0 and light.wave_progress<1 and light.strength>0,"light follows the wave")
	check(wind.volume_linear>0 and breeze.volume_linear>0 and not mix.get_node("Call").playing,"cold wind gives way to a soft breeze, no birds at the stone bridge")
	check(is_equal_approx(mix._layers[2].weight ** 2, smoothstep(0.0,1.0,light.wave_progress)),"breeze follows the visible wave, not the already changed save")
	var farthest: Vector2 = map.travel.map_position.max(map._source_size()-map.travel.map_position)
	var plaque: TextureRect = map.status_header.map_title
	check(not plaque.visible,"no plaque during the wave")
	var early := false
	var fading := false
	while map.event_state.phase=="spring_view":
		if plaque.visible:
			var edge := float(wave.get_shader_parameter("radius_px"))-0.5*float(wave.get_shader_parameter("feather_px"))
			if edge < farthest.length()-0.01: early = true
			if plaque.modulate.a>0.0 and plaque.modulate.a<1.0: fading = true
		await process_frame
	check(not early and fading and plaque_shown(),"plaque fades in only after the last corner is green")
	check(audio.music_state=="playing" and is_equal_approx(audio.music.music_gain,audio.MUSIC_VOLUME),"restored garden music reaches normal gain")
	check(float(wave.get_shader_parameter("radius_px"))-0.5*float(wave.get_shader_parameter("feather_px"))>=farthest.length()-0.01,"soft edge passes last corner")
	check(garden_shows(RESTORED) and map.content.position.is_equal_approx(focus) and map.content.scale.is_equal_approx(zoom),"map and roof fully restored, original view")
	check(garden_wind_active() and garden._active.size()==1,"the wind and first petal start while the camera returns")
	settings.apply_values({"map_environment":false},false)
	check(not garden._leaves.visible and map.content.get_node("Parapets")._tree.material==null and not garden._active.is_empty(),"still foreground with petals enabled")
	settings.apply_values({"map_particles":false},false)
	check(garden._active.is_empty() and not garden.is_processing(),"the quiet garden stops updating")
	settings.apply_values({"map_environment":true},false)
	check(garden_wind_active() and garden._active.is_empty(),"wind without petals")
	settings.apply_values({"map_particles":true},false)
	check(not is_instance_valid(light),"the light has gone out before narration")
	check(not wind.playing and not mix.get_node("Loop1").playing and breeze.playing and not mix.get_node("Call").playing,"only a soft breeze at the bridge before narration")
	await preview("green")
	check(map.event_state.current_line().begins_with("碧光越过桥栏") and map.dialogue.visible and map.dialogue.speaker_name.text=="旁白","narration resumes after the wave")
	await switch_to("dongtian",4)
	check(garden_shows(RESTORED) and map.event_state.phase=="dialogue" and bridge().line==5 and map.dialogue.speaker_name.text=="旁白","restore the narrator after revival without replay")
	check(garden_wind_active(),"reload keeps wind on the garden and its foreground")
	check(not map.dialogue.has_node("MirrorBreath") and not map.content.has_node("MirrorBreath"),"no second light after restoration")
	check(plaque_shown(),"reload after the wave shows the plaque immediately")
	check(map.definition.music==[GREEN_MUSIC],"a restored save selects only the second track")
	mix = map.get_node("MapAmbience")
	check(not mix.get_node("Loop0").playing and not mix.get_node("Loop1").playing and mix.get_node("Loop2").playing and not mix.get_node("Call").playing,"restoring the bridge keeps only the breeze")
	map._advance_dialogue()
	check(bridge().active=="memory" and not Q.completed(state,Q.BRIDGE),"memory follows the wave without a step")
	check(not map.travel.request_destination(Q.GARDEN+".point.n05"),"pavilion locked during the vision")
	read_until("memory",22)
	check(map.dialogue.speaker_name.text=="纸鹤" and map.event_state.current_line()=="就差两行！","shared portrait keeps its own speaker")
	check_picture("6c")
	for line in range(25,37):
		read_until("memory",line)
		check_picture("")
	read_until("memory",37)
	check_picture("7c")
	read_until("memory",39)
	check_picture("7d")
	read_until("memory",49)
	check_picture("8a")
	read_until("memory",50)
	check_picture("9")
	var art: MapEventPicture = map.dialogue.picture
	var ripple := art._ripple
	check(ripple!=null and ripple.get_shader_parameter("previous_image").resource_path.ends_with("-8a.png"),"the crash ripples from the bridgehead meal")
	if ripple!=null:
		var motion := art._image_tween
		motion.pause()
		motion.custom_step(0.25)
		check(is_equal_approx(ripple.get_shader_parameter("progress"),0.5),"halfway through the half-second mirror transition")
		read_until("memory",51)
		check(art._image_tween==motion,"the next sentence does not restart the ripple")
		motion.custom_step(0.26)
		check(art.illustration.material==art._ruyi_clip and art._ripple==null and art.previous_illustration.texture==null,"the mirror gives way to the unmodified picture")
	read_until("memory",54)
	check_picture("")
	finish_garden_scene("memory")
	map._present_world_map()
	check_garden_card(GREEN_THUMB)
	await preview("world-green")
	map.set_world_map_open(false)

func finish_garden_scene(key: String) -> void:
	if failures: return
	read_until(key,Q.data.quests[Q.BRIDGE].scenes[key].lines.size()-1)
	if failures: return
	map._advance_dialogue()
	if key=="welcome":
		check(bridge().reward_pending and map.reward_dialog.card.entry.quantity==30,"experience precedes the return plan")
		map._accept_reward()
	check(key in bridge().done,"finished "+key)

func cross_arch() -> void:
	var west := Q.GARDEN+".point.n02"
	var steps := Vector2(2648,352.5)
	var crest := Vector2(2445,315)
	check(map.travel.request_destination(west),"start the first crossing")
	map.travel.advance(60.0)
	check(bridge().active=="arch" and bridge().line==0 and map.travel.paused and map.player.position.distance_to(steps)<1.0,"stop on the right-hand stairs even in a long frame")
	check(map.event_state.current_line().begins_with("（才上了几级石阶") and state.map_visited[Q.GARDEN]==[Q.GARDEN_ENTRY],"first line before the western landing")
	if failures: return
	map._advance_dialogue()
	check(map.event_state.current_line()=="快上来！" and map.travel.paused,"Ali calls before walking")
	await preview("arch-steps")
	await switch_to("dongtian",1)
	check(map.event_state.current_line()=="快上来！" and map.player.position.distance_to(steps)<1.0,"reload the second line on the stairs")
	map._advance_dialogue()
	check(not map.event_state.is_active() and not map.travel.paused and map.travel.destination_id==west,"resume the existing walk after two lines")
	map.travel.advance(0.1)
	check(not map.event_state.is_active() and map.travel.map_position.x<steps.x and map.travel.map_position.x>crest.x,"travel between the two marks without dialogue")
	if failures: return
	await switch_to("dongtian",1)
	check(not map.travel.paused and not map.event_state.is_active() and map.travel.destination_id==west,"reload while following Ali without repeating her call")
	map.travel.advance(60.0)
	check(map.travel.paused and map.player.position.distance_to(crest)<1.0 and map.event_state.current_line()=="（你赶到她身边，也愣住了。）","rejoin Ali at the marked crest")
	check(state.map_visited[Q.GARDEN]==[Q.GARDEN_ENTRY] and Q.garden_target(state)==west,"neither pause counts as an arrival")
	if failures: return
	await preview("arch-crest")
	read_until("arch",9)
	check_picture("2")
	await switch_to("dongtian",1)
	check(map.travel.paused and bridge().line==9 and map.player.position.distance_to(crest)<1.0,"restore the lantern dialogue at the crest")
	check_picture("2")
	read_until("arch",20)
	check(map.travel.map_position.distance_to(crest)<1.0 and map.event_state.current_line().ends_with("书案后头空无一人。"),"finish the bridge scene at the crest")
	check_picture("")
	finish_garden_scene("arch")
	map.travel.advance(60.0)
	check(state.map_location.point_id==west and not map.event_state.is_active() and not map.travel.paused,"land at N02 without replaying the scene")

func story_path() -> void:
	seed_quest_save(path,A.SHRINE,22)
	await switch_to("wumingjiuci",22)
	if failures: return
	map._present_world_map()
	check(map.world_map.player_location_id == SHRINE_MARKER and map.world_map.player_world_position == Vector2(2031,1731), "Shrine uses the eastern marker")
	check(not map.world_map.landmark_markers[GARDEN_MARKER].visible, "The shrine does not reveal the garden")
	map.set_world_map_open(false)
	bind_fox()
	check(not Q.scene_ready(state,Q.BRIDGE,"platform") and not map.exits_by_point.has(Q.DOOR),"closed before Ali's return")
	var legacy := state.snapshot()
	legacy.quests.erase(Q.BRIDGE)
	var previous: Dictionary = legacy.quests[A.ID]
	previous.accepted_location = Q.data.quests[A.ID].accepted_location
	previous.done = A.STEPS.duplicate()
	previous.transfers = ["spring"]
	previous.outcome = "victory"
	legacy.narrative.flags[Roster.HUMAN] = true
	legacy.narrative.flags[HomecomingQuest.COMPLETED_FLAG] = true
	legacy.quests[Depart.ID].dialogue_revision = 8
	legacy.quests[Depart.ID].accepted_location = Depart.data.legacy_mother_location
	legacy.narrative.flags[Depart.ACCEPTED_FLAG] = true
	legacy.quests[QinglanDepartureQuest.ID].done = ["mother","town_return","fox_basket","fox_falls"]
	var pharmacy: Dictionary = QinglanDepartureQuest.data.locations.pharmacy
	check(state.restore(legacy).is_empty() and bridge().done.is_empty(),"pre-bridge save migrates")
	check(not Depart.accepted(state) and not state.narrative.flags.get(Depart.ACCEPTED_FLAG,false) and "mother" in Depart.story(state).done,"meal receipt survives without early acceptance")
	check(state.add_reward(Q.data.quests[A.ID].item_reward).is_empty(),"keep the jade")
	check(MapLoadoutStore.save(state,path).is_empty(),"save previous ending")
	await switch_to("wumingjiuci",24)
	check(map.travel.request_destination(A.SHRINE+".point.n22"),"walk to the platform")
	map.travel.advance(60.0)
	check(bridge().active=="platform" and map.event_state.current_line()=="走在前头的阿璃忽然停了。她抬手往上一指。","N22 introduction")
	var face := map.dialogue.portrait.texture as AtlasTexture
	check(map.dialogue.speaker_name.text=="旁白" and face!=null and face.atlas.resource_path=="res://assets/ui-portrait-pangbai.webp","N22 narrator identity and portrait")
	if failures: return
	read_until("platform",7)
	await switch_to("wumingjiuci",22)
	check(entry().is_empty() and map.event_state.current_line()=="走近些瞧瞧。" and map.dialogue.speaker_name.text==DialogueJournal.full_name(state.narrative),"player identity returns before acceptance")
	map._advance_dialogue()
	check(entry().get("category")=="inheritance" and not map.travel.paused,"inheritance quest accepted after the line")
	if failures: return
	check(QuestTracking.targets(entry())[0].point_id==Q.DOOR and not map.exits_by_point.has(Q.DOOR),"door objective even with spider")
	map.set_task_open(true)
	map.task_screen.sidebar.select_category("side")
	check(not map.task_screen.task_list.cards.has(Q.BRIDGE),"the garden is outside the side category")
	map.task_screen.sidebar.select_category("inheritance")
	check(map.task_screen.task_list.cards.has(Q.BRIDGE),"inheritance journal contains the bridge")
	map.task_screen.task_list.select_task(Q.BRIDGE,true)
	await preview("task")
	map.set_task_open(false)
	var accepted := state.snapshot()
	check(map.travel.request_destination(Q.DOOR),"walk up to the sealed door")
	map.travel.advance(60.0)
	check(map.event_state.active_id==Q.DOOR_ENCOUNTER and bridge().active.is_empty(),"encounter first")
	if failures: return
	map._retreat_encounter()
	await settle()
	check(state.map_location.point_id==A.SHRINE+".point.n22" and bridge().active.is_empty(),"retreat does not replay N22 or open the door")
	arrive(23)
	check(map.event_state.resolve_encounter(Q.DOOR_ENCOUNTER,"victory"),"record victory")
	state.encounter_cooldowns[Q.DOOR_ENCOUNTER] = WorldCalendar.current_day(state.calendar)+20
	check(map.resume_after_battle(state.snapshot()).is_empty(),"restore winning encounter")
	await settle()
	check(bridge().active=="door" and map.event_state.current_line().begins_with("（门缝"),"post-battle dialogue without prior observation")
	if failures: return
	# The other branch has inspected the door and already defeated the spider.
	accepted.quests[RiverQuest.ID].done.append("stone_door")
	accepted.encounter_cooldowns = state.encounter_cooldowns.duplicate()
	check(state.restore(accepted).is_empty() and MapLoadoutStore.save(state,path).is_empty(),"earlier inspection")
	await switch_to("wumingjiuci",22)
	arrive(23)
	check(bridge().active=="door" and map.event_state.current_line().begins_with("上回来"),"cleared door and previous push")
	if failures: return
	read_until("door",4)
	check_picture("1")
	read_until("door",8)
	check_picture("")
	check(map.event_state.current_line()=="走，咱们上去瞧瞧。" and not Q.door_open(state),"last line remains pending")
	var ctrl = map.mountain_side_controller
	var target: Dictionary = ctrl._door_exit.duplicate()
	check(target.title=="前往 栖云洞天","the shrine passage names the garden")
	target.scene = "res://scenes/maps/not_a_map.tscn"
	await ctrl._enter_passage(target)
	check(Q.crossing_door(state) and not Q.door_open(state) and map.dialogue.error_label.visible,"failed transfer can retry")
	await switch_to("wumingjiuci",23)
	check(Q.crossing_door(state) and map.event_state.current_line()=="走，咱们上去瞧瞧。","reload last line")
	if failures: return
	var today := WorldCalendar.current_day(state.calendar)
	map._advance_dialogue()
	var until := Time.get_ticks_msec()+15000
	while (current_scene==map or root.get_node("MapPresentation").transitioning) and Time.get_ticks_msec()<until:
		await process_frame
	map = current_scene
	state = map.loadout
	await settle()
	check(state.map_location.point_id==Q.GARDEN_ENTRY and not map.is_exit_open() and Q.door_open(state) and not bridge().get("returned",false),"automatic first arrival, no return receipt yet")
	if failures: return
	check(garden_shows(DECAYED),"decayed garden")
	check(not map.content.get_node("Background/Breeze").is_processing() and not map.content.has_node("Background/Breeze/LeafClusters"),"no vegetation layer on first arrival")
	check(map.definition.music==[DRY_MUSIC] and root.get_node("MapPresentation").playlist==[DRY_MUSIC],"first arrival plays the dry garden track")
	check(not map.status_header.map_title.visible,"no plaque on arrival")
	check(QinglanDepartureQuest.arrival(state,pharmacy.map_id,pharmacy.point_id).is_empty(),"entering the garden cannot unlock farewells")
	await preview("entry")
	check(state.map_visited[Q.GARDEN]==[Q.GARDEN_ENTRY],"only the rightmost landing visited")
	check(not Q.completed(state,Q.BRIDGE) and QuestTracking.targets(entry())[0].point_id==Q.GARDEN+".point.n02","unfinished garden objective")
	check(not MapEventRegistry.is_unlocked(state,MapEventRegistry.encounter_at(Q.DOOR)),"first entry retires the encounter")
	map._present_world_map()
	check(map.world_map.player_location_id == GARDEN_MARKER and map.world_map.player_world_position == Vector2(2000,1728), "Garden keeps the original marker")
	check_garden_card(DRY_THUMB)
	await preview("world-dry")
	check(map.world_map.landmark_markers[SHRINE_MARKER].visible and map.world_map._location_details(SHRINE_MARKER).name=="无名旧祠","Shrine remains distinct while in garden")
	check(entry().location.name==map.definition.name and map.definition.name=="栖云洞天","garden name in journal")
	map.set_world_map_open(false)
	check(not map.status_header.map_title.visible,"closing the world map does not reveal the plaque")
	await cross_arch()
	if failures: return
	for n in [3,4,5,2,1]:
		var stop := Q.GARDEN+".point.n0"+str(n)
		if n!=1: check(QuestTracking.targets(entry())[0].point_id==stop,"next stop "+stop)
		check(map.travel.request_destination(stop),"walk to "+stop)
		map.travel.advance(60.0)
		check(state.map_location.point_id==stop,"arrive at "+stop)
		if failures: return
		if n==3: finish_garden_scene("court")
		elif n==4: await bloom()
		elif n==5:
			var cue: int = Q.data.quests[Q.BRIDGE].scenes.pavilion.reply_line
			read_until("pavilion",cue)
			await switch_to("dongtian",5)
			check_picture("11b")
			var ctrl_reply = map.mountain_side_controller
			map._advance_dialogue()
			check(bridge().line==cue and ctrl_reply.reply_row.visible and ctrl_reply.reply_row.get_child(0).text=="在呢！阿璃，回来啦？","player must answer the call after reload")
			await create_timer(0.65).timeout
			ctrl_reply._answer_reply()
			check(bridge().line==cue+1 and map.event_state.current_line()=="在呢！阿璃，回来啦？","answer once")
			check_picture("11b")
			read_until("pavilion",50)
			check_picture("11c")
			finish_garden_scene("pavilion")
		elif n==2:
			check(not state.narrative.flags.get(Q.BRIDGE_FINISHED,false),"not complete on arrival")
			read_until("welcome",9)
			check_picture("")
			read_until("welcome",10)
			var ending := "12b" if state.narrative.identity.gender=="female" else "12a"
			check_picture(ending)
			read_until("welcome",Q.data.quests[Q.BRIDGE].scenes.welcome.lines.size()-1)
			check_picture(ending)
			check(not state.narrative.flags.get("base.story.qinglan.departure_ready",false) and QinglanDepartureQuest.arrival(state,pharmacy.map_id,pharmacy.point_id).is_empty(),"last line must be acknowledged")
			finish_garden_scene("welcome")
			await switch_to("dongtian",2)
			check(not Depart.accepted(state) and not state.narrative.flags.get(Depart.READY_FLAG,false) and Depart.TRIP_ID not in state.quest_tracking.ids,"garden does not create main guidance")
			check(Depart.awaiting_plan(state),"the steps offer an independent conversation")
			check(entry().category=="inheritance" and entry().stage_id=="completed","completed garden stays in the inheritance category")
			check(Q.completed(state,Q.BRIDGE) and state.narrative.flags.get(Q.BRIDGE_FINISHED,false) and QuestTracking.targets(entry()).is_empty() and not entry().has_locked_next,"handhold commits once and clears guidance")
		if failures: return
	check(Depart.story(state).active=="return_plan" and map.travel.paused and not Depart.accepted(state),"plan on the steps before departing")
	if failures: return
	var plan: Dictionary = Depart.event("return_plan",state)
	check(plan.lines[1]=="等会儿出了前面那道门，就又是那座旧祠了。","the gate is still ahead")
	var heroine := state.narrative.duplicate(true)
	heroine.identity.gender = "female"
	check("藏着事" in DialogueJournal.render_event_line(plan,8,heroine) and "藏着事" not in plan.lines[8],"heroine notices the hesitation without naming it")
	for i in plan.lines.size()-1: map._advance_dialogue()
	await switch_to("dongtian",1)
	check(Depart.story(state).line==plan.lines.size()-1 and not Depart.accepted(state) and not state.narrative.flags.has(Depart.ACCEPTED_FLAG),"plan resumes before acceptance")
	map._advance_dialogue()
	check(not Depart.accepted(state) and not state.narrative.flags.get(Depart.ACCEPTED_FLAG,false) and not state.narrative.flags.get(Depart.READY_FLAG,false) and Depart.ID not in state.quest_tracking.ids,"the steps never start Qinglan")
	check("return_plan" in Depart.story(state).done and not Depart.awaiting_plan(state),"natural conversation only once")
	check(Depart.awaiting_exit(state) and Roster.human(state.narrative) and Depart.arrival(state,pharmacy.map_id,pharmacy.point_id).is_empty(),"shrine exit first")
	check(state.map_visited[Q.GARDEN].size()==5 and map.travel.shortest_path(Q.GARDEN_ENTRY,Q.GARDEN+".point.n05").size()==4,"pavilion extension")
	check(not map.event_state.is_active() and not map.is_exit_open(),"walking the garden never bounces")
	await revisit(Q.DOOR)
	if failures: return
	check(bridge().get("returned",false) and map.exits_by_point.has(Q.DOOR),"return makes N23 a normal exit")
	check(absf(map.content.get_node("Points/N23/PassageSign").position.y)>500,"occupied exit sign clears the player")
	check(WorldCalendar.current_day(state.calendar)==today,"same day through the doorway")
	state.encounter_cooldowns[Q.DOOR_ENCOUNTER] = today
	map._sync_calendar(false)
	check(not map.event_state.target_available(Q.DOOR) and RiverQuest.arrival(state,A.SHRINE,Q.DOOR,true).is_empty(),"no respawn or closed-door remark")
	check(map.content.get_node("Points/N23/PassageSign").visible and not map.content.get_node("Points/N23/Sign").visible,"exit sign replaces encounter")
	await preview("return")
	check(MapLoadoutStore.save(state,path).is_empty(),"save after respawn deadline")
	await switch_to("wumingjiuci",23)
	check(not map.event_state.target_available(Q.DOOR) and not map.event_state.is_active(),"permanent on reload")
	map._present_world_map()
	map.world_map.select_location(GARDEN_MARKER)
	check(map.world_map.selected_location_id == GARDEN_MARKER and map.world_map._location_details(GARDEN_MARKER).picture == GREEN_THUMB, "The restored garden can be browsed from the shrine")
	check(map.world_map.player_location_id == SHRINE_MARKER and map.world_map._location_details(SHRINE_MARKER).name=="无名旧祠", "Browsing does not move the player or change shrine details")
	map.set_world_map_open(false)
	await revisit(Q.GARDEN_ENTRY)
	check(garden_shows(RESTORED) and plaque_shown(),"re-entry keeps the entire garden restored with its plaque")
	check(garden_wind_active(),"returning through the stone gate restores the wind")
	check(map.definition.music==[GREEN_MUSIC] and root.get_node("MapPresentation").playlist==[GREEN_MUSIC],"re-entry from the shrine plays the restored track")
	await preview("revisit")
	check(state.storage.quantities_by_item().get(Q.data.quests[A.ID].item_reward.item_id,0)==1,"jade kept")
	await revisit(Q.DOOR)
	if failures: return
	await shrine_exit()

func shrine_exit() -> void:
	var gate: String = Depart.data.locations.shrine_exit.point_id
	var today_after_trip := WorldCalendar.current_day(state.calendar)+1
	var companion := state.companion_growth.duplicate(true)
	arrive(1)
	check(map.is_exit_open() and map.travel.current_node_id==gate and Depart.story(state).active.is_empty(),"no secret on arrival")
	if failures: return
	map._cancel_exit()
	check(not map.event_state.is_active() and Roster.human(state.narrative) and Depart.awaiting_exit(state),"cancel leaves Ali human")
	check(map._try_open_exit(gate),"confirm departure a second time")
	await map._complete_exit()
	check(Depart.story(state).active=="shrine_exit" and not map.is_exit_open() and map.travel.paused and Roster.human(state.narrative),"only the outbound confirmation starts the conversation")
	if failures: return
	var talk: Dictionary = Depart.event("shrine_exit",state)
	var heroine := state.narrative.duplicate(true)
	heroine.identity.gender = "female"
	check("石阶" in DialogueJournal.render_event_line(talk,4,heroine) and "小姐姐" in DialogueJournal.render_event_line(talk,1,heroine),"heroine recalls the steps")
	for i in 6:
		check(not map.dialogue.picture.requested_visible,"no ears before the narrator")
		map._advance_dialogue()
	await switch_to("wumingjiuci",1)
	check(Depart.story(state).line==6 and map.qinglan_departure_controller.owns_dialogue() and not map.is_exit_open(),"resume without prompting for the exit twice")
	if failures: return
	for i in range(6,talk.lines.size()-1):
		check(map.dialogue.picture.requested_visible==(i<18),"shrine illustration interval "+str(i))
		if i==6:
			check(map.dialogue.picture.illustration.texture.resource_path.ends_with("map-event-4-1a.png"),"shrine illustration on reload")
		map._advance_dialogue()
	check(Depart.crossing_shrine(state) and not state.narrative.flags.get(Roster.TRAVEL_AS_FOX,false),"last line retained until landing")
	var exit: Dictionary = map.exits_by_point[gate]
	var valid_scene: String = exit.scene
	exit.scene = "res://scenes/maps/absent_test_target.tscn"
	await map.qinglan_departure_controller._cross_shrine()
	check(Depart.crossing_shrine(state) and Roster.human(state.narrative),"failed crossing stays retryable")
	exit.scene = valid_scene
	map._advance_dialogue()
	var timeout := Time.get_ticks_msec()+15000
	while (current_scene==map or root.get_node("MapPresentation").transitioning) and Time.get_ticks_msec()<timeout:
		await process_frame
	map = current_scene
	state = map.loadout
	await settle()
	check(state.map_location==Depart.data.shrine_landing and "shrine_exit" in Depart.story(state).done and not Depart.awaiting_exit(state),"land once at river N02")
	check(not Depart.accepted(state) and Depart.ID not in state.quest_tracking.ids,"shrine exit does not start the chapter")
	if failures: return
	await switch_to("qingshihewan",2)
	check(Roster.transformed(state.narrative) and not Roster.human(state.narrative) and Q.accepted(state,A.ID) and Q.completed(state,A.ID),"fox appearance and original memories after reload")
	check(state.companion_growth==companion and Roster.joined(state.narrative,Roster.FOX),"same companion and cultivation")
	check(Roster.battle_members(state.narrative,[])==[Roster.FOX] and Depart.event("trial_passed",state).lines[2]==Depart.data.trial_rules.fox_passed_line,"fox travels and waits at the assessment")
	check(not QuestTracking.entries(state).any(func(row): return row.id in [Depart.ID,Depart.TRIP_ID]),"natural dialogue has no quest card")
	check(WorldCalendar.current_day(state.calendar)==today_after_trip and not map.event_state.is_active(),"one travel day, no replay")

	if failures==0: await river_lookback()

func river_lookback() -> void:
	var start := state.snapshot()
	var river: String = Depart.data.shrine_landing.map_id
	var before := state.quest_tracking.duplicate(true)
	check(Depart.story(state).get("river_lookback_pending",false),"shrine exit arms the scene across a reload")
	var legacy := Depart.story(state).duplicate(true)
	legacy.erase("river_lookback_pending")
	legacy.river_steps = 3
	check(Depart.valid(legacy) and Depart.normalized(legacy).get("river_lookback_pending",false),"an old count becomes pending")
	legacy.done.erase("return_plan")
	check(Depart.valid(legacy) and not Depart.normalized(legacy).has("river_lookback_pending"),"a count from before the garden cannot arm the scene")
	legacy.active = "river_lookback"
	legacy.location = {"map_id":river,"point_id":river+".point.n29"}
	legacy.line = 3
	check(Depart.valid(legacy) and Depart.normalized(legacy).line==3,"old in-progress scene at N29 remains valid")
	for n in [3,30,29,28]: state.visit_map_point(river,river+".point.n%02d"%n)
	var cliff := MapEventRegistry.encounter_at(river+".point.n30")
	state.encounter_cooldowns[cliff.id] = WorldCalendar.current_day(state.calendar)+1
	check(map.travel.request_destination(river+".point.n03"),"walk the first river edge")
	map.travel.advance(30)
	await switch_to("qingshihewan",3)
	for n in [2,3]:
		check(map.travel.request_destination(river+".point.n%02d"%n),"double back before the fork")
		map.travel.advance(30)
		if n==2: map._cancel_exit()
	check(map.travel.current_node_id==river+".point.n03" and Depart.story(state).active.is_empty() and not map.travel.paused,"three edges without reaching a target do not trigger")
	check(map.travel.request_destination(river+".point.n28"),"walk past the cleared cliff")
	map.travel.advance(60)
	check(map.travel.current_node_id==river+".point.n30" and map.travel.paused and Depart.story(state).active=="river_lookback","continuous travel pauses at N30 while the enemy is on cooldown")
	if failures: return
	for i in 6:
		check(map.dialogue.picture.requested_visible==(i in [3,4]),"empty path cut "+str(i))
		if i==3:
			await switch_to("qingshihewan",30)
			check(Depart.story(state).line==3 and map.dialogue.picture.illustration.texture.resource_path.ends_with("map-event-4-1b.png"),"empty path restored")
		map._advance_dialogue()
	check("river_lookback" in Depart.story(state).done and not map.travel.paused and state.quest_tracking==before,"lookback ends with original navigation")
	await switch_to("qingshihewan",30)
	check(not map.event_state.is_active() and not Depart.story(state).has("river_lookback_pending"),"lookback cannot repeat")
	for n in [5,30,31]:
		check(Depart.arrival(state,river,river+".point.n%02d"%n).is_empty(),"one scene shared across all three paths")
	for branch in [5,31]:
		check(state.restore(start).is_empty() and MapLoadoutStore.save(state,path).is_empty(),"reset to the shrine landing")
		MapEventState.begin_session()
		await switch_to("qingshihewan",2)
		for n in [3,branch]:
			check(map.travel.request_destination(river+".point.n%02d"%n),"enter branch "+str(n))
			map.travel.advance(30)
		check(Depart.story(state).active=="river_lookback" and map.travel.current_node_id==river+".point.n%02d"%branch,"lookback takes priority over rest or gathering")
	check(state.restore(start).is_empty() and MapLoadoutStore.save(state,path).is_empty(),"return to the live cliff encounter")
	MapEventState.begin_session()
	await switch_to("qingshihewan",2)
	for n in [3,30]:
		check(map.travel.request_destination(river+".point.n%02d"%n),"walk to the enemy")
		map.travel.advance(30)
	await settle()
	check(map.event_state.active_id==cliff.id and Depart.story(state).active.is_empty(),"N30 encounter comes first, got %s at %s (story %s)"%[map.event_state.active_id,map.travel.current_node_id,Depart.story(state).active])
	if failures: return
	map._retreat_encounter()
	await settle()
	check(map.travel.current_node_id==river+".point.n03" and Depart.story(state).active.is_empty() and Depart.story(state).river_lookback_pending,"backing away preserves the scene")
	check(map.travel.request_destination(cliff.point_id),"return to N30")
	map.travel.advance(30)
	check(map.event_state.resolve_encounter(cliff.id,"victory"),"win the cliff encounter")
	state.encounter_cooldowns[cliff.id] = WorldCalendar.current_day(state.calendar)+int(cliff.respawn_days)
	check(map.resume_after_battle(state.snapshot()).is_empty(),"resume at the cliff")
	await settle()
	check(Depart.story(state).active=="river_lookback" and map.travel.current_node_id==cliff.point_id,"victory triggers the scene without another step")

func run() -> void:
	create_timer(120).timeout.connect(func(): quit(2))
	directory = "user://bridge-breeze-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	await story_path()
	Meta.stop()
	if is_instance_valid(map):
		map.deactivate_location()
		map.free()
	root.get_node("MapPresentation").music.stop()
	print("BRIDGE_BREEZE ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
