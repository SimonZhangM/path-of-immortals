extends "res://tests/introduction_page_preview.gd"

func click(button: Control) -> void:
	await super.click(button)
	while current_scene.page_transition.active: await process_frame

func enter_name(form: Control, value: String) -> void:
	await click(form.name_input)
	form.name_input.select_all()
	var erase := InputEventKey.new()
	erase.keycode = KEY_BACKSPACE
	erase.pressed = true
	root.push_input(erase, true)
	for character in value:
		var event := InputEventKey.new()
		event.unicode = character.unicode_at(0)
		event.pressed = true
		root.push_input(event, true)
	await settle()

func run() -> void:
	create_timer(25).timeout.connect(func(): quit(2))
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var page = PAGE.instantiate()
	root.add_child(page)
	current_scene = page
	await settle()
	check(not page.primary_button.disabled, "page one remains enabled")
	await click(page.primary_button)
	check(not page.primary_button.disabled, "page two remains enabled")
	await click(page.primary_button)
	var form = page.identity_form
	check(page.primary_button.disabled, "both empty disables button")
	check(page.primary_button.material.get_shader_parameter("disabled"), "disabled artwork uses grayscale")
	await click(page.primary_button)
	page._continue()
	check(page.current_page == 3, "mouse and command cannot advance")
	await enter_name(form, "陆青玄")
	check(page.primary_button.disabled, "name alone insufficient")
	await enter_name(form, "")
	await click(form.gender_buttons[0])
	check(page.primary_button.disabled, "gender alone insufficient")
	await enter_name(form, " 　 ")
	check(page.primary_button.disabled, "whitespace not a name")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(DIR + "page3-required-disabled.png")
	await enter_name(form, "陆3")
	check(page.primary_button.disabled, "digits cannot form a name")
	await enter_name(form, "陆")
	check(not page.primary_button.disabled and page.creation_draft.surname == "陆" and page.creation_draft.given_name == "", "one-character manual name is valid")
	await enter_name(form, "欧阳清远")
	check(form.name_input.text == "欧阳清" and page.creation_draft.surname == "欧" and page.creation_draft.given_name == "阳清", "field caps length and manual split uses first character")
	await enter_name(form, "陆青玄")
	check(not page.primary_button.disabled, "name and gender enable immediately")
	check(not page.primary_button.material.get_shader_parameter("disabled"), "valid artwork returns gold")
	await click(page.primary_button)
	check(page.current_page == 4, "valid entry reaches page four")
	await click(page.progress_dots[2])
	await enter_name(form, "")
	check(page.primary_button.disabled and page.progress_dots[3].disabled, "clearing name disables both routes")
	await click(page.progress_dots[3])
	page._revisit_page(4)
	check(page.current_page == 3, "visited dot cannot bypass required identity")
	await click(form.dice_button)
	check(page.primary_button.disabled, "empty remains blocked during dice roll")
	while form.is_rolling: await process_frame
	check(not page.primary_button.disabled and not page.progress_dots[3].disabled, "random name completion re-enables entry")
	await click(page.progress_dots[3])
	check(page.current_page == 4, "valid visited dot works")
	var factory = preload("res://scripts/entry/new_game_state.gd")
	var details := {"full_name":"欧阳清远", "gender":"female", "root_selection":{"elements":["wood"]}}
	check(factory.create(details, null).error.contains("姓名"), "factory rejects an overlong full name")
	for full: String in ["陆", "欧阳清"]:
		var registry := ContentRegistry.new()
		check(registry.load_base_content(), "load fresh character catalog")
		details.full_name = full
		var created: Dictionary = factory.create(details, registry)
		check(created.error.is_empty(), "formal creation accepts %s: %s" % [full, created.error])
		if not created.error.is_empty(): continue
		var saved: Dictionary = created.state.snapshot().narrative
		check(saved.identity.surname == full.left(1) and saved.identity.given_name == full.substr(1) and DialogueJournal.valid_record(saved), "manual split survives in the saved identity: " + str(saved.identity))
	details.surname = "欧阳"
	details.given_name = "清"
	var compound_registry := ContentRegistry.new()
	check(compound_registry.load_base_content(), "load fresh catalog for compound surname")
	var random_compound: Dictionary = factory.create(details, compound_registry)
	check(random_compound.error.is_empty() and random_compound.state.narrative.identity.surname == "欧阳", "factory preserves explicit random compound surname: " + random_compound.error)
	print("IDENTITY REQUIRED: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
