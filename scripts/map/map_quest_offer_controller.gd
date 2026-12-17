extends "res://scripts/map/map_quest_story_controller.gd"
## A pending offer keeps its last line and illustration while the player decides.
const ChoiceStyle = preload("res://scripts/map/map_task_choice_style.gd")
var choices: HBoxContainer
var choice_error: Label

func _ensure_offer() -> void:
	if choices!=null: return
	choices = ChoiceStyle.create_row(map.dialogue)
	choices.z_index = 45
	choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(choices)
	for accepting in [true,false]:
		var button := Button.new()
		ChoiceStyle.apply(button)
		button.get_theme_stylebox("focus").modulate_color = Color(1.2,1.2,1.2)
		button.pressed.connect(choose.bind(accepting))
		choices.add_child(button)
	choice_error = Label.new()
	choice_error.mouse_filter = Control.MOUSE_FILTER_IGNORE
	choice_error.z_index = choices.z_index
	choice_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	choice_error.add_theme_font_override("font",ChoiceStyle.FONT)
	choice_error.add_theme_font_size_override("font_size",17)
	choice_error.add_theme_color_override("font_color",Color("ffb9a8"))
	choice_error.add_theme_color_override("font_outline_color",Color("101721"))
	choice_error.add_theme_constant_override("outline_size",5)
	choice_error.hide()
	map.add_child(choice_error)
	map.resized.connect(_layout_offer)
	map.dialogue.resized.connect(_layout_offer)
	map.dialogue.picture.layout_changed.connect(_layout_offer)

func _layout_offer() -> void:
	if not choices.visible: return
	ChoiceStyle.layout(choices,map)
	choice_error.scale = choices.scale
	choice_error.size = choice_error.get_combined_minimum_size()
	choice_error.position = Vector2((map.size.x-choice_error.size.x*choices.scale.x)*0.5,choices.position.y-(choice_error.size.y+4)*choices.scale.y)

func _show_offer() -> void:
	_ensure_offer()
	map.event_state.phase = "dialogue_paused"
	choices.get_child(0).text = model.data.choice_accept
	choices.get_child(1).text = model.data.choice_defer
	choices.show()
	_layout_offer()
	choices.get_child(0).grab_focus()

func _hide_offer() -> void:
	if choices==null: return
	choices.hide()
	choice_error.hide()
	choice_error.text = ""

func choose(accepting: bool) -> void:
	if choices==null or not choices.visible or not model.story(map.loadout).choice_pending: return
	var error: String = model.command(map.loadout,map.inventory_save_path,"choose_yes" if accepting else "choose_later")
	if not error.is_empty():
		choice_error.text = error
		choice_error.show()
		_layout_offer()
		return
	_hide_offer()
	present()

func handle_choice_input(event: InputEvent) -> bool:
	if choices==null or not choices.visible: return handle_recovery_input(event)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		map.get_viewport().set_input_as_handled()
		if event.pressed: choose(false)
		return true
	if not event is InputEventKey: return false
	map.get_viewport().set_input_as_handled()
	if not event.pressed or event.echo: return true
	# The system menu takes Escape first. Other keys must not advance dialogue.
	var on_second: bool = choices.get_child(1).has_focus()
	match event.keycode:
		KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB:
			choices.get_child(0 if on_second else 1).grab_focus()
		KEY_SPACE,KEY_ENTER,KEY_KP_ENTER: choose(not on_second)
		KEY_ESCAPE: choose(false)
	return true

func finish() -> void:
	_hide_offer()
	super.finish()
