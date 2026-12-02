extends SceneTree
const OUT := "res://artifacts/player-level1-20261201/"
const COUNTS := {"male":{"idle":75,"walk":38,"run":22},"female":{"idle":105,"walk":46,"run":20}}
const FPS := {"idle":30.0,"walk":45.0,"run":35.0}
func fps_for(gender: String, action: String) -> float:
	return 35.0 if gender=="female" and action=="walk" else FPS[action]
var checks := 0
var failures := 0
var config: Dictionary
var packed: Dictionary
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
	var map = load("res://scenes/maps/"+name+".tscn").instantiate()
	map.inventory_save_path=save
	map.defer_map_music=true
	root.add_child(map)
	await settle()
	map.set_process(false)
	check(map.startup_error.is_empty(),"actual map startup: "+name)
	return map

func loop(player: MapPlayer, gender: String, action: String) -> void:
	player.play(action)
	await settle()
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	player.set_frame_and_progress(0,0)
	var observed := {0:true}
	var elapsed := [0]
	var start := Time.get_ticks_msec()
	var changed := func(): observed[player.frame]=true
	var looped := func():
		if elapsed[0]==0: elapsed[0]=Time.get_ticks_msec()-start
	player.frame_changed.connect(changed)
	player.animation_looped.connect(looped)
	var seconds: float = float(COUNTS[gender][action])/fps_for(gender,action)
	await create_timer(seconds+0.15).timeout
	player.frame_changed.disconnect(changed)
	player.animation_looped.disconnect(looped)
	check(observed.size()==COUNTS[gender][action] and elapsed[0]>0,"complete actual loop: "+gender+"/"+action)
	check(absf(elapsed[0]/1000.0-seconds)<0.15,"actual duration: "+gender+"/"+action)
	timing[gender+"/"+action]={"expected_seconds":seconds,"actual_ms":elapsed[0]}
	player.pause()

func preview(map: Node, resolution: Vector2i) -> void:
	root.size=resolution
	await settle()
	map.player.hide()
	var viewport: Rect2 = map.map_viewport.get_global_rect()
	var actors: Array[MapPlayer]=[]
	var labels:=CanvasLayer.new()
	root.add_child(labels)
	for row in 3:
		var action: String=["idle","walk","run"][row]
		for col in 2:
			var gender: String=["male","female"][col]
			var definition:=config.duplicate(true)
			var factor: float=map.definition.get("player_display_scale_multiplier",1.0)
			definition.display_scale*=factor
			var actor:=MapPlayer.new()
			check(actor.configure(definition,gender).is_empty(),"preview configure")
			map.content.add_child(actor)
			actor.play(action)
			actor.pause()
			var point:=viewport.position+Vector2(viewport.size.x*(0.42+col*0.16),viewport.size.y*(0.3+row*0.24))
			actor.position=map.content.get_global_transform_with_canvas().affine_inverse()*point
			var height: float=packed[gender][action].source_median_visible_height*actor.get_global_transform_with_canvas().get_scale().y
			var expected: float=106.4*factor*map.content.get_global_transform_with_canvas().get_scale().y
			check(absf(height-expected)<0.02,"actual map visible height: "+gender+"/"+action)
			actors.append(actor)
			var label:=Label.new()
			label.text=gender+" level1 "+action
			label.position=point+Vector2(-70,14)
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

func verify_future_levels() -> void:
	var fixture:=config.duplicate(true)
	# Distinct existing art is used ONLY in this fixture, never in production.
	var male: Dictionary=fixture.animations.duplicate(true)
	var female: Dictionary=fixture.animations_by_gender.female.duplicate(true)
	male.idle=male.walk.duplicate(true)
	female.idle=female.walk.duplicate(true)
	fixture.animations_by_level={"level2":{"male":male},"level3":{"female":female}}
	var actor:=MapPlayer.new()
	root.add_child(actor)
	check(actor.configure(fixture,"male",1).is_empty(),"level fixture configure")
	actor.position=Vector2(51,72)
	actor.play("idle")
	actor.set_frame_and_progress(15,0.5)
	actor.flip_h=false
	actor.pause()
	var phase: float=(actor.frame+actor.frame_progress)/actor.sprite_frames.get_frame_count("idle")
	check(actor.apply_appearance("male",2).is_empty() and actor.presentation_level==2,"supplied next realm selected")
	var texture: AtlasTexture=actor.sprite_frames.get_frame_texture("idle",0)
	check(texture.atlas.resource_path==male.idle.texture,"level-specific texture selected")
	check(actor.position==Vector2(51,72) and not actor.flip_h and not actor.is_playing(),"realm switch preserves position facing pause")
	check(absf((actor.frame+actor.frame_progress)/actor.sprite_frames.get_frame_count("idle")-phase)<0.0001,"realm switch preserves phase")
	var frames:=actor.sprite_frames
	check(actor.apply_appearance("male",6).is_empty() and actor.presentation_level==2 and actor.sprite_frames==frames,"missing later realm retains closest supplied lower level without reset")
	check(actor.apply_appearance("female",2).is_empty() and actor.presentation_level==1,"missing female variant falls back to female level1")
	check(actor.apply_appearance("female",6).is_empty() and actor.presentation_level==3,"gender and realm select supplied female set")
	fixture.animations_by_level.level3.female.erase("run")
	var invalid:=MapPlayer.new()
	check(not invalid.configure(fixture,"female",3).is_empty(),"incomplete higher-level action set rejected")
	invalid.free()
	actor.queue_free()
	await settle()

func run() -> void:
	if not OS.get_environment("APPDATA").contains("player-level1-20261201"):
		push_error("Use isolated player-level1-20261201 APPDATA/LOCALAPPDATA.")
		quit(2)
		return
	create_timer(55).timeout.connect(func():push_error("level animation verification timed out");quit(2))
	config=JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/player.json"))
	packed=JSON.parse_string(FileAccess.get_file_as_string("res://output/animations/player-level1-adoption-20261201/adoption.json"))
	var map=await new_map("qingshihewan")
	# This fixture verifies the base set even after higher-realm art is supplied.
	map.loadout.growth.realm=0
	map.loadout.growth.layer=1
	map.loadout.changed.emit()
	var player: MapPlayer=map.player
	check(player.presentation_gender=="male" and player.presentation_level==1,"old/default save uses male level1")
	check(map.travel.walk_speed==200 and map.travel.run_speed==360,"travel speeds retained")
	for gender: String in COUNTS:
		map.loadout.narrative.identity.gender=gender
		map.loadout.changed.emit()
		check(player.presentation_gender==gender and player.presentation_level==1,"saved identity and unavailable realm select current level1")
		var entries: Dictionary=config.animations if gender=="male" else config.animations_by_gender.female
		for action: String in FPS:
			var entry: Dictionary=entries[action]
			var record: Dictionary=packed[gender][action]
			var frames:=player.sprite_frames
			check(entry.texture=="res://assets/UI-player-%s-level1-%s-%d.webp"%[gender,action,COUNTS[gender][action]],"current named texture")
			check(frames.get_frame_count(action)==COUNTS[gender][action],"full frame count")
			check(frames.get_animation_speed(action)==fps_for(gender,action) and frames.get_animation_loop(action),"current rate and infinite loop")
			var sheet: Texture2D=load(entry.texture)
			var decoded:=sheet.get_image()
			check(decoded.has_mipmaps(),"mipmap import")
			var soft:=false
			var first: AtlasTexture=frames.get_frame_texture(action,0)
			var image:=decoded.get_region(Rect2i(first.region))
			for y in image.get_height():
				for x in image.get_width():
					var a:=image.get_pixel(x,y).a
					if a>0 and a<1:soft=true;break
				if soft:break
			check(soft,"PNG semi-transparent edge imported")
			for i in COUNTS[gender][action]:
				var frame: AtlasTexture=frames.get_frame_texture(action,i)
				var r: Array=entry.frame_regions[int(entry.frame_order[i])-1]
				check(frame.atlas==sheet and frame.region==Rect2(r[0],r[1],r[2],r[3]) and frames.get_frame_duration(action,i)==1.0,"ordered frame %s/%s:%d"%[gender,action,i])
			player.play(action)
			var ground: float=record.source_foot_anchor[1]-record.crop_rect_xyxy[1]
			check(is_zero_approx(ground-entry.frame_size[1]*.5+player.offset.y) and is_zero_approx(player.offset.x),"fixed centred foot pivot")
			check(is_equal_approx(float(record.source_median_visible_height)*player.scale.y,106.4),"same established visible height")
			await loop(player,gender,action)
		var previous_frames:=player.sprite_frames
		var previous_frame:=player.frame
		map.loadout.changed.emit()
		check(player.sprite_frames==previous_frames and player.frame==previous_frame and not player.is_playing(),"ordinary updates do not reset animation")
	# Save and restore female mortal identity, using isolated storage.
	check(MapLoadoutStore.save(map.loadout,OUT+"female-save.json").is_empty(),"isolated save")
	var catalog: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/session_maps.json"))
	for scene: String in catalog.scenes.values():
		var name:=scene.get_file().get_basename()
		var definition: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/"+name+".json"))
		var factor: float=definition.get("player_display_scale_multiplier",1.0)
		if name=="baishacun":check(is_equal_approx(factor,(2.0/3.0)*1.1),"Baishacun prior size retained")
		for gender: String in COUNTS:
			for action: String in FPS:
				var entry: Dictionary=config.animations[action] if gender=="male" else config.animations_by_gender.female[action]
				check(is_equal_approx(float(packed[gender][action].source_median_visible_height)*float(entry.display_frame_height)/float(entry.frame_size[1])*factor,106.4*factor),"nine-map uniform size")
	await verify_future_levels()
	if DisplayServer.get_name()!="headless":
		await preview(map,Vector2i(1920,1080))
		await preview(map,Vector2i(2560,1440))
	map.queue_free()
	await settle()
	var village=await new_map("baishacun",OUT+"female-save.json")
	check(village.player.presentation_gender=="female" and village.player.presentation_level==1,"saved female loads renamed current idle in another map")
	check(village.player.sprite_frames.get_frame_count("idle")==105,"new female idle loaded from actual save")
	if DisplayServer.get_name()!="headless":
		await preview(village,Vector2i(1920,1080))
		await preview(village,Vector2i(2560,1440))
	village.queue_free()
	await settle()
	var file:=FileAccess.open(OUT+"result.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"timing":timing},"\t"))
	file.close()
	print("PLAYER LEVEL ANIMATIONS: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
