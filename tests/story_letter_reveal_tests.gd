extends SceneTree

const Document = preload("res://scripts/map/map_story_document.gd")
const OUTPUT := "res://artifacts/story-letter-reveal-20261201/"
var checks := 0
var failures := 0
var confirmations := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func shot(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OUTPUT+label+".png")==OK,"capture "+label)

func skip_page(doc: Control, key: bool, on_button := false) -> void:
	for pressed in [true,false]:
		if key:
			var space := InputEventKey.new()
			space.keycode = KEY_SPACE
			space.pressed = pressed
			root.push_input(space,true)
		else:
			var click := InputEventMouseButton.new()
			click.position = doc.action.get_global_rect().get_center() if on_button else doc.body.get_global_rect().get_center()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			root.push_input(click,true)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var doc := Document.new()
	root.add_child(doc)
	doc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	doc.continued.connect(func(): confirmations += 1)
	var letters := QinglanDepartureQuest.event("letters")
	var pages: Dictionary = letters.documents
	for key: String in ["3","6"]:
		var page: Dictionary = pages[key]
		doc.present(page,true)
		var tween: Tween = doc._reveal_tween
		tween.pause()
		check(doc.panel.modulate.a==0 and doc.title.visible_characters==0 and doc.body.visible_characters==0,"blank transparent letter starts "+key)
		doc.action.pressed.emit()
		check(confirmations==0 and not doc.can_continue(),"early confirmation blocked")
		tween.custom_step(0.25)
		check(is_equal_approx(doc.panel.modulate.a,0.5) and doc.title.visible_characters==0,"paper fades before text")
		await shot(key+"-paper")
		doc.present(page,true)
		check(doc._reveal_tween==tween and is_equal_approx(doc.panel.modulate.a,0.5),"same-page refresh preserves animation")
		tween.custom_step(0.251)
		tween.custom_step(0.12)
		check(doc.title.visible_characters>0 and doc.title.visible_characters<doc.title.text.length() and doc.body.visible_characters==0,"title writes before body")
		tween.custom_step(doc.title.text.length()/Document.LETTER_CHARACTERS_PER_SECOND-0.12+0.001)
		tween.custom_step(0.8)
		check(doc.body.visible_characters>0 and doc.body.visible_characters<doc.body.get_total_character_count() and doc.action.modulate.a==0,"body writes with button hidden")
		await shot(key+"-writing")
		tween.custom_step(doc.body.get_total_character_count()/Document.LETTER_CHARACTERS_PER_SECOND-0.8+0.001)
		tween.custom_step(0.25)
		check(doc.body.visible_characters==doc.body.get_total_character_count() and doc.action.modulate.a>0 and doc.action.modulate.a<1 and not doc.can_continue(),"button fades only after all text")
		doc.action.pressed.emit()
		check(confirmations==0,"button fade cannot skip letter")
		tween.custom_step(0.3)
		check(doc.can_continue() and doc.action.modulate.a==1 and doc.title.visible_characters==-1 and doc.body.visible_characters==-1,"full letter ready")
		await shot(key+"-complete")
		doc.hide()
	for phase in ["paper","body","button"]:
		doc.present(pages["3"],true)
		var writing: Tween = doc._reveal_tween
		writing.pause()
		await process_frame
		if phase=="body": writing.custom_step(1.5)
		if phase=="button":
			writing.custom_step(0.75+(doc.title.text.length()+doc.body.get_total_character_count())/Document.LETTER_CHARACTERS_PER_SECOND)
		skip_page(doc,phase=="paper",phase=="button")
		await process_frame
		check(not writing.is_valid() and doc.can_continue() and confirmations==0,"skip without confirming "+phase)
		check(doc.panel.modulate.a==1 and doc.title.visible_characters==-1 and doc.body.visible_characters==-1 and doc.action.modulate.a==1,"all page content visible "+phase)
		doc.hide()
	# Immediate item reading and the small prologue ending retain their behavior.
	doc.present(pages["3"])
	check(doc.can_continue() and doc._reveal_tween==null and doc.body.visible_characters==-1,"non-story reading stays immediate")
	doc.present(pages["11"],true)
	check(doc.can_continue() and doc.action.text=="结束" and doc._reveal_tween==null,"small ending does not animate")
	doc.present(pages["6"],true)
	var canceled: Tween = doc._reveal_tween
	doc.hide()
	check(not canceled.is_valid() and doc._reveal_tween==null,"hide cancels obsolete animation")
	doc.present(pages["3"],true)
	doc._reveal_tween.custom_step(60)
	doc.action.pressed.emit()
	check(confirmations==1,"ready button confirms once")
	doc.queue_free()
	# The last confirmation plays the shared click. Drain it before SceneTree quits.
	var audio: AudioStreamPlayer = root.get_node("UiButtonAudio").player
	audio.stop()
	await create_timer(0.1).timeout
	print("STORY_LETTER_REVEAL: %d checks; %d failures"%[checks,failures])
	quit(1 if failures else 0)
