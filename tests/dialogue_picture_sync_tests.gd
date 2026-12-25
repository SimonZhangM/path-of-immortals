extends SceneTree

const Q = preload("res://scripts/quests/mountain_side_quests.gd")
var checks := 0
var failures := 0
var dialogue: MapDialogue
const OUTPUT := "res://artifacts/dialogue-picture-smooth-20261129/"

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func body_matches(alpha: float, message: String) -> void:
	var matches := true
	for view in [dialogue.backdrop,dialogue.background,dialogue.portrait,dialogue.portrait_rim,dialogue.text_label,dialogue.speaker_name,dialogue.next_marker]:
		matches = matches and is_equal_approx(view.modulate.a,alpha)
	check(matches,message)

func step(seconds: float) -> void:
	var tween := dialogue.picture._group_tween
	if tween!=null:
		tween.pause()
		tween.custom_step(seconds)

func show_line(event: Dictionary, index := 0) -> void:
	dialogue.present(event,event.lines[index],event.line_speakers[index],"dialogue",index)
	dialogue.playback.finish_reveal()

func shot(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OUTPUT+label+".png")==OK,"save "+label)

func sample_fade(incoming: bool, seconds: float) -> void:
	# At 30 fps the full fade should progress in small, monotonic steps.
	var previous := dialogue.picture.modulate.a
	var smooth := true
	var synchronized := true
	for frame in ceili(seconds*30)+1:
		step(1.0/30.0)
		var alpha := dialogue.picture.modulate.a
		smooth = smooth and absf(alpha-previous)<0.16
		smooth = smooth and (alpha>=previous if incoming else alpha<=previous)
		synchronized = synchronized and is_equal_approx(dialogue.background.modulate.a,alpha)
		previous = alpha
	check(smooth,"30 fps fade advances smoothly in one direction")
	check(synchronized,"30 fps dialogue remains synchronized")
	check(is_equal_approx(previous,1.0 if incoming else 0.0),"30 fps fade reaches endpoint")

func check_choice_entrances(event: Dictionary, plain: Dictionary) -> void:
	var row = preload("res://scripts/map/map_task_choice_style.gd").create_row(dialogue)
	root.add_child(row)
	show_line(event)
	row.show()
	check(is_zero_approx(row.modulate.a),"joint choice starts transparent with picture")
	step(0.25)
	check(is_equal_approx(row.modulate.a,0.5) and is_equal_approx(row.modulate.a,dialogue.background.modulate.a),"choice, picture and dialogue share exact midpoint")
	row.show()
	check(is_equal_approx(row.modulate.a,0.5),"refresh does not replay choice entrance")
	step(0.251)
	check(is_equal_approx(row.modulate.a,1.0),"joint choice finishes with picture")
	row.hide()
	row.show()
	check(is_zero_approx(row.modulate.a) and row._entrance!=null,"choice introduced after picture starts its own fade")
	var tween: Tween = row._entrance
	tween.pause()
	tween.custom_step(0.25)
	check(is_equal_approx(row.modulate.a,0.5) and is_equal_approx(dialogue.picture.modulate.a,1.0),"late choice uses same sine midpoint without refading picture")
	# Resuming the dialogue-bound tween must still honor a system-menu pause.
	dialogue.process_mode = Node.PROCESS_MODE_DISABLED
	tween.play()
	await create_timer(0.12).timeout
	check(is_equal_approx(row.modulate.a,0.5),"system menu pause also freezes late choice entrance")
	tween.pause()
	dialogue.process_mode = Node.PROCESS_MODE_INHERIT
	tween.custom_step(0.251)
	check(is_equal_approx(row.modulate.a,1.0),"late choice finishes in half a second")
	row.hide()
	row.show()
	tween = row._entrance
	row.hide()
	check(not tween.is_valid(),"hiding choice cancels unfinished entrance")
	dialogue.dismiss()
	step(0.501)
	show_line(plain)
	row.show()
	check(is_equal_approx(row.modulate.a,1.0),"no-picture choice keeps immediate appearance")
	row.hide()
	dialogue.dismiss()
	dialogue.picture.fade_in_seconds = 1.0
	show_line(event)
	row.show()
	step(0.5)
	check(is_equal_approx(row.modulate.a,0.5),"choice follows custom picture duration")
	row.stop_entrance()
	check(not row._following_picture and row._entrance==null,"outgoing trial fade can take over without competing tween")
	row.free()
	dialogue.dismiss()
	step(0.501)
	dialogue.picture.fade_in_seconds = MapEventPicture.FADE_IN_SECONDS

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	var backdrop := ColorRect.new()
	backdrop.color = Color("344044")
	root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialogue = MapDialogue.new()
	root.add_child(dialogue)
	dialogue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var event := Q.event(Q.QINGHE,"invite")
	# Legacy events without dismiss_together must use the same shared exit.
	event.presentation.erase("dismiss_together")
	var delayed := event.duplicate(true)
	delayed.id += ".delayed"
	delayed.illustration.start_line = 2
	var plain := event.duplicate(true)
	plain.id += ".plain"
	plain.erase("illustration")
	var changed := Q.event(Q.YUNSHU,"invite")
	var registry := MapEventRegistry.new()
	for item: Dictionary in [event,delayed,plain,changed]: registry.events[item.id] = item
	check(dialogue.prepare(registry).is_empty(),"real outing artwork loads")
	show_line(event)
	body_matches(0,"joint entry begins transparent")
	step(MapEventPicture.FADE_IN_SECONDS*0.5)
	check(is_equal_approx(dialogue.picture.modulate.a,0.5),"entry midpoint")
	body_matches(0.5,"all dialogue elements share entry midpoint")
	show_line(event,1)
	body_matches(0.5,"early next line does not reset opacity")
	await shot("entry-midpoint")
	step(MapEventPicture.FADE_IN_SECONDS*0.5+0.001)
	body_matches(1,"joint entry completes")
	await shot("fully-visible")
	dialogue.dismiss()
	step(MapEventPicture.FADE_OUT_SECONDS*0.5)
	body_matches(0.5,"legacy event shares exit midpoint")
	await shot("exit-midpoint")
	show_line(event)
	body_matches(0.5,"reopen during exit preserves opacity")
	step(MapEventPicture.FADE_IN_SECONDS*0.5+0.001)
	body_matches(1,"reopen completes together")
	show_line(changed)
	body_matches(1,"image crossfade leaves dialogue opaque")
	check(dialogue.picture._image_tween!=null,"changed artwork crossfades")
	dialogue.dismiss()
	step(MapEventPicture.FADE_OUT_SECONDS+0.001)
	check(not dialogue.visible and not dialogue.picture.visible,"exit hides both")
	show_line(delayed)
	body_matches(1,"authored opening without image stays opaque")
	check(not dialogue.picture.visible,"delayed image is absent")
	show_line(delayed,2)
	body_matches(1,"late image never fades existing dialogue out")
	step(MapEventPicture.FADE_IN_SECONDS*0.5)
	body_matches(1,"late image entry keeps dialogue visible")
	check(is_equal_approx(dialogue.picture.modulate.a,0.5),"late image alone fades in")
	step(MapEventPicture.FADE_IN_SECONDS*0.5+0.001)
	dialogue.dismiss()
	step(MapEventPicture.FADE_OUT_SECONDS*0.5)
	body_matches(0.5,"late-image scene still exits together")
	step(MapEventPicture.FADE_OUT_SECONDS*0.5+0.001)
	show_line(plain)
	body_matches(1,"plain dialogue remains opaque")
	check(not dialogue.picture.visible,"plain dialogue has no stale image")
	dialogue.dismiss()
	check(not dialogue.visible,"plain dialogue dismisses immediately")
	dialogue.picture.fade_in_seconds = 1.0
	dialogue.picture.fade_out_seconds = 1.0
	show_line(event)
	step(0.5)
	body_matches(0.5,"custom entry duration stays synchronized")
	step(0.501)
	dialogue.dismiss()
	step(0.5)
	body_matches(0.5,"custom exit duration stays synchronized")
	step(0.501)
	check(not dialogue.visible,"custom exit completes")
	dialogue.picture.fade_in_seconds = MapEventPicture.FADE_IN_SECONDS
	dialogue.picture.fade_out_seconds = MapEventPicture.FADE_OUT_SECONDS
	show_line(event)
	step(MapEventPicture.FADE_IN_SECONDS*0.25)
	var entry_tween := dialogue.picture._group_tween
	var prior_alpha := dialogue.picture.modulate.a
	show_line(changed)
	check(dialogue.picture._group_tween==entry_tween,"same-frame image change preserves entry tween")
	body_matches(prior_alpha,"image change preserves current opacity")
	step(MapEventPicture.FADE_IN_SECONDS*0.25)
	body_matches(0.5,"image change preserves entry timing and easing")
	var image_tween := dialogue.picture._image_tween
	image_tween.pause()
	image_tween.custom_step(MapEventPicture.CROSSFADE_SECONDS*0.25)
	check(dialogue.picture.illustration.modulate.a>0 and dialogue.picture.illustration.modulate.a<0.25,"image crossfade starts gently")
	image_tween.custom_step(MapEventPicture.CROSSFADE_SECONDS)
	step(MapEventPicture.FADE_IN_SECONDS*0.5+0.001)
	dialogue.dismiss()
	sample_fade(false,MapEventPicture.FADE_OUT_SECONDS)
	show_line(event)
	sample_fade(true,MapEventPicture.FADE_IN_SECONDS)
	dialogue.dismiss()
	step(MapEventPicture.FADE_OUT_SECONDS+0.001)
	await check_choice_entrances(event,plain)
	dialogue.free()
	backdrop.free()
	await process_frame
	print("Dialogue picture sync: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
