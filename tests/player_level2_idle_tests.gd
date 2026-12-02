extends SceneTree

const OUT := "res://artifacts/player-level2-idle-20261201/"
const COUNTS := {"male":90,"female":67}
var checks := 0
var failures := 0
var config: Dictionary
var packed: Dictionary
var base_packed: Dictionary
var timing := {}

func _initialize() -> void: run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func settle() -> void:
	for i in 4: await process_frame

func new_map(name: String, save := "") -> Node:
	var map=load("res://scenes/maps/"+name+".tscn").instantiate()
	map.inventory_save_path=save
	map.defer_map_music=true
	root.add_child(map)
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(),"map startup: "+name)
	return map

func loop(player: MapPlayer, gender: String) -> void:
	player.play("idle")
	await settle()
	await RenderingServer.frame_post_draw
	player.set_frame_and_progress(0,0)
	var observed := {0:true}
	var elapsed := [0]
	var start := Time.get_ticks_msec()
	var changed := func(): observed[player.frame]=true
	var looped := func():
		if elapsed[0]==0: elapsed[0]=Time.get_ticks_msec()-start
	player.frame_changed.connect(changed)
	player.animation_looped.connect(looped)
	var seconds: float=float(COUNTS[gender])/30.0
	await create_timer(seconds+0.15).timeout
	player.frame_changed.disconnect(changed)
	player.animation_looped.disconnect(looped)
	check(observed.size()==COUNTS[gender],"all real playback frames: "+gender)
	check(elapsed[0]>0 and absf(elapsed[0]/1000.0-seconds)<0.15,"loop duration: "+gender)
	timing[gender]={"expected_seconds":seconds,"actual_ms":elapsed[0],"observed_frames":observed.size()}
	player.pause()

func preview(map: Node, resolution: Vector2i) -> void:
	root.size=resolution
	await settle()
	map.player.hide()
	var viewport: Rect2=map.map_viewport.get_global_rect()
	var actors: Array[MapPlayer]=[]
	var labels:=CanvasLayer.new()
	root.add_child(labels)
	for row in 2:
		for col in 2:
			var gender: String=["male","female"][col]
			var level:=row+1
			var definition:=config.duplicate(true)
			var factor: float=map.definition.get("player_display_scale_multiplier",1.0)
			definition.display_scale*=factor
			var actor:=MapPlayer.new()
			check(actor.configure(definition,gender,level).is_empty(),"preview configure")
			map.content.add_child(actor)
			actor.pause()
			var point:=viewport.position+Vector2(viewport.size.x*(0.42+col*0.18),viewport.size.y*(0.36+row*0.32))
			actor.position=map.content.get_global_transform_with_canvas().affine_inverse()*point
			var median: float=packed[gender].source_median_visible_height if level==2 else base_packed[gender].idle.source_median_visible_height
			var height: float=median*actor.get_global_transform_with_canvas().get_scale().y
			var expected: float=106.4*factor*map.content.get_global_transform_with_canvas().get_scale().y
			check(absf(height-expected)<0.02,"rendered level/gender size")
			actors.append(actor)
			var label:=Label.new()
			label.text=gender+" level%d idle"%level
			label.position=point+Vector2(-75,14)
			label.add_theme_font_size_override("font_size",18)
			label.add_theme_color_override("font_outline_color",Color.BLACK)
			label.add_theme_constant_override("outline_size",5)
			labels.add_child(label)
	await settle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OUT+"%s-%d.png"%[map.definition_path.get_file().get_basename(),resolution.x])==OK,"preview saved")
	for actor in actors:actor.queue_free()
	labels.queue_free()
	map.player.show()
	await settle()

func run() -> void:
	if not OS.get_environment("APPDATA").contains("player-level2-idle-20261201") or not OS.get_environment("LOCALAPPDATA").contains("player-level2-idle-20261201") or DisplayServer.get_name()=="headless":
		push_error("Use isolated player-level2-idle-20261201 APPDATA/LOCALAPPDATA and -Render.")
		quit(2)
		return
	create_timer(55).timeout.connect(func():push_error("level2 verification timed out");quit(2))
	config=JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/player.json"))
	packed=JSON.parse_string(FileAccess.get_file_as_string("res://output/animations/player-level2-idle-adoption-20261201/adoption.json"))
	base_packed=JSON.parse_string(FileAccess.get_file_as_string("res://output/animations/player-level1-adoption-20261201/adoption.json"))
	var map=await new_map("qingshihewan")
	var player: MapPlayer=map.player
	check(map.travel.walk_speed==200 and map.travel.run_speed==360,"travel speed unchanged")
	for gender: String in COUNTS:
		map.loadout.narrative.identity.gender=gender
		map.loadout.growth.realm=0
		map.loadout.growth.layer=1
		map.loadout.changed.emit()
		check(player.presentation_gender==gender and player.presentation_level==1,"mortal uses original level1")
		player.play("idle")
		player.set_frame_and_progress(15,0.5)
		player.flip_h=true
		player.pause()
		var position:=player.position
		var phase: float=(player.frame+player.frame_progress)/player.sprite_frames.get_frame_count("idle")
		map.loadout.growth.realm=1
		map.loadout.changed.emit()
		check(player.presentation_gender==gender and player.presentation_level==2,"Qi realm change selects level2")
		check(player.position==position and player.flip_h and player.animation==&"idle" and not player.is_playing(),"realm change preserves position facing action pause")
		check(absf((player.frame+player.frame_progress)/player.sprite_frames.get_frame_count("idle")-phase)<0.0001,"realm change preserves phase")
		var entry: Dictionary=config.animations_by_level.level2[gender].idle
		var frames:=player.sprite_frames
		check(frames.get_frame_count("idle")==COUNTS[gender] and frames.get_animation_speed("idle")==30.0 and frames.get_animation_loop("idle"),"new idle count rate loop")
		var sheet: Texture2D=load(entry.texture)
		check(sheet.get_image().has_mipmaps(),"level2 mipmaps imported")
		for i in COUNTS[gender]:
			var texture: AtlasTexture=frames.get_frame_texture("idle",i)
			var r: Array=entry.frame_regions[int(entry.frame_order[i])-1]
			check(texture.atlas==sheet and texture.region==Rect2(r[0],r[1],r[2],r[3]) and frames.get_frame_duration("idle",i)==1.0,"level2 frame slice %s:%d"%[gender,i])
		var ground: float=packed[gender].source_foot_anchor[1]-packed[gender].crop_rect_xyxy[1]
		check(is_zero_approx(ground-entry.frame_size[1]*.5+player.offset.y) and is_zero_approx(player.offset.x),"fixed foot pivot")
		check(is_equal_approx(float(packed[gender].source_median_visible_height)*player.scale.y,106.4),"established visible height")
		for action in ["walk","run"]:
			var motion: Dictionary=config.animations_by_level.level2[gender][action]
			var first: AtlasTexture=frames.get_frame_texture(action,0)
			check(first.atlas.resource_path==motion.texture and frames.get_animation_speed(action)==(30.0 if action=="walk" and gender=="male" else 35.0),"current walk/run texture and rate")
		await loop(player,gender)
		map.loadout.changed.emit()
		check(player.sprite_frames==frames and not player.is_playing(),"ordinary update preserves playback")
		check(MapLoadoutStore.save(map.loadout,OUT+gender+"-save.json").is_empty(),"isolated Qi save")
		map.loadout.growth.realm=5
		map.loadout.changed.emit()
		check(player.presentation_level==2 and player.sprite_frames==frames,"higher realm without art retains level2")
	var catalog: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/session_maps.json"))
	for scene: String in catalog.scenes.values():
		var name:=scene.get_file().get_basename()
		var definition: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/"+name+".json"))
		var factor: float=definition.get("player_display_scale_multiplier",1.0)
		if name=="baishacun":check(is_equal_approx(factor,(2.0/3.0)*1.1),"village scale retained")
		for gender: String in COUNTS:
			var entry: Dictionary=config.animations_by_level.level2[gender].idle
			check(is_equal_approx(float(packed[gender].source_median_visible_height)*float(entry.display_frame_height)/float(entry.frame_size[1])*factor,106.4*factor),"nine-map level2 size")
	await preview(map,Vector2i(1920,1080))
	await preview(map,Vector2i(2560,1440))
	map.queue_free()
	await settle()
	for gender: String in COUNTS:
		var village=await new_map("baishacun",OUT+gender+"-save.json")
		check(village.player.presentation_gender==gender and village.player.presentation_level==2 and village.player.sprite_frames.get_frame_count("idle")==COUNTS[gender],"Qi save reload selects correct new idle")
		if gender=="female":
			await preview(village,Vector2i(1920,1080))
			await preview(village,Vector2i(2560,1440))
		village.queue_free()
		await settle()
	var file:=FileAccess.open(OUT+"result.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"timing":timing},"\t"))
	file.close()
	print("PLAYER LEVEL2 IDLE: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
