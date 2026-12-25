class_name MapClinicDialog
extends "res://scripts/map/map_large_dialog.gd"

signal cancelled
signal dialogue_requested(action: String, topic: String)
signal treatment_requested
signal herb_quest_requested

# Clinic uses the shop-sized authored canvas, without a trading catalog or wallet.
const METRICS = preload("res://scripts/map/map_texture_metrics.gd")
const Settings = preload("res://scripts/settings/game_settings.gd")
const Playback = preload("res://scripts/dialogue/dialogue_playback.gd")
# Preserve the three topic slots when the baked-in frames leave the background.
const TOPIC_ROW_RECT := Rect2(624,745,806,44)
const TOPIC_SEPARATION := 29
const COMPACT_SEPARATION := 10
const TOPIC_WIDTH := (TOPIC_ROW_RECT.size.x-TOPIC_SEPARATION*2.0)/3.0
const TOPIC_ICON_RIGHT := [62.0,63.0,62.0]
const HALL_BACKGROUND := "res://assets/tanchuang-qinglanzong-3tangtongyong.webp"
const SECT_SHOP_BACKGROUND := "res://assets/tanchuang-tongyong-zongmenshangpu-chat.webp"
const HERBALIST_CHAT_BACKGROUND := "res://assets/tanchuang-tongyong-yaocaipu-chat.webp"
const BLACKSMITH_CHAT_BACKGROUND := "res://assets/tanchuang-tongyong-tiejiangp-chat.webp"
const GENERAL_SHOP_CHAT_BACKGROUND := "res://assets/tanchuang-tongyong-shangpu-chat.webp"
const ALCHEMY_CHAT_BACKGROUND := "res://assets/tanchuang-tongyong-liandanfang-chat.webp"
const INN_CHAT_BACKGROUND := "res://assets/tanchuang-tongyong-kezhan-chat.webp"
const MISSION_CHAT_BACKGROUND := "res://assets/tanchuang-qinglanzong-zongmenweituo-chat.webp"
const CLINIC_TREATMENT_BACKGROUND := "res://assets/tanchuang-tongyong-yiguan.webp"
const CLINIC_CHAT_BACKGROUND := "res://assets/tanchuang-tongyong-yiguan-chat.webp"
const MOTHER_HOME_BACKGROUND := "res://assets/tanchuang-baishacun-jia.png"
var canvas: Control
var backing: TextureRect
var illustration: TextureRect
var picture_frame: TextureRect
var title_icon: TextureRect
var inner_frame: TextureRect
var title_label: Label
var description_label: Label
var leave_button: Button
var treatment_tab: Button
var conversation_tab: Button
var herb_quest_button: Button
var treatment_content: MapClinicTreatmentView
var conversation_content: VBoxContainer
var conversation_options: HBoxContainer
var library: NpcDialogueLibrary
var dialogue_scroll: ScrollContainer
var dialogue_rows: VBoxContainer
var empty_conversation: Label
var continue_button: Button
var topic_continue_hint: Label
var dialogue_note: Label
var topic_buttons: Dictionary = {}
# Optional location action, outside the NPC's persistent conversation history.
var story_topic: Callable
# UI-only selection; moving between cards does not mark dialogue as read.
var _topic_cursor := 0
var _loadout: MapLoadoutState
var _status: MapPlayerStatus
var _view: Dictionary = {}
var _render_version := 0
var mode := "conversation"
var _presentation: Dictionary = {}
var _kai: SystemFont = preload("res://scripts/ui/ui_fonts.gd").kaiti()
var _hei: SystemFont = preload("res://scripts/ui/ui_fonts.gd").simhei()
var _topic_font: Font = preload("res://scripts/ui/ui_fonts.gd").harmony()
var _continue_pointer_down := false
var _continue_press_position := Vector2.ZERO
# Presentation only: reading the last greeting line does not reveal topic cards.
var _greeting_id := ""
var _topics_opened := false
var playback := Playback.new()
var feedback_audio := GameAudio.new()
var _displayed_speeches: Dictionary = {}
var _latest_row_counts: Dictionary = {}
var _command_error := ""

func _init(extra_topic := Callable()) -> void:
	story_topic = extra_topic
	name = "MapClinicDialog"
	z_index = 42
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED
	hide()
	var shade := ColorRect.new()
	shade.color = Color(0.01,0.02,0.03,0.65)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(canvas)
	backing = _image(FRAME,null)
	title_icon = _image(Rect2(624,114,66,64),null)
	title_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_icon.hide()
	inner_frame = _image(FRAME,null)
	inner_frame.z_index = 1
	inner_frame.hide()
	title_label = _label(Rect2(704,107,465,70),52,_hei)
	title_label.add_theme_color_override("font_color",MapGatheringDialog.INK)
	description_label = _label(Rect2(624,181,792,40),23,_kai)
	leave_button = _button("离开医馆",Rect2(1218,107,171,57),27)
	leave_button.pressed.connect(func(): cancelled.emit())
	conversation_tab = _button("交谈",Rect2(624,233,192,49),28)
	treatment_tab = _button("诊治",Rect2(828,233,185,49),28)
	treatment_tab.pressed.connect(func(): set_mode("treatment"))
	conversation_tab.pressed.connect(func(): set_mode("conversation"))
	herb_quest_button = _button("医馆备药",Rect2(1030,233,185,49),26)
	herb_quest_button.pressed.connect(func(): herb_quest_requested.emit())
	herb_quest_button.hide()
	treatment_content = MapClinicTreatmentView.new()
	_place(treatment_content,Rect2(674,315,706,504))
	treatment_content.confirmed.connect(func(): treatment_requested.emit())
	conversation_content = _content_area("ConversationContent")
	conversation_options = HBoxContainer.new()
	conversation_options.name = "ConversationOptions"
	conversation_options.mouse_filter = MOUSE_FILTER_IGNORE
	conversation_options.add_theme_constant_override("separation",TOPIC_SEPARATION)
	_place(conversation_options,TOPIC_ROW_RECT)
	dialogue_scroll = ScrollContainer.new()
	dialogue_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialogue_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	dialogue_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	conversation_content.add_child(dialogue_scroll)
	dialogue_rows = VBoxContainer.new()
	dialogue_rows.size_flags_horizontal = SIZE_EXPAND_FILL
	dialogue_rows.add_theme_constant_override("separation",5)
	dialogue_scroll.add_child(dialogue_rows)
	empty_conversation = Label.new()
	empty_conversation.text = "暂无可交谈的话题"
	empty_conversation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_conversation.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty_conversation.size_flags_vertical = SIZE_EXPAND_FILL
	empty_conversation.mouse_filter = MOUSE_FILTER_IGNORE
	empty_conversation.add_theme_font_override("font",_kai)
	empty_conversation.add_theme_font_size_override("font_size",23)
	empty_conversation.add_theme_color_override("font_color",Color("b8ad96"))
	empty_conversation.hide()
	conversation_content.add_child(empty_conversation)
	dialogue_note = _label(Rect2(624,714,624,26),18,_kai)
	continue_button = _button("点击继续 ▸",Rect2(1217,790,177,26),21)
	continue_button.add_theme_font_override("font",_kai)
	continue_button.pressed.connect(request_continue)
	topic_continue_hint = _label(Rect2(1217,790,177,26),21,_kai)
	topic_continue_hint.text = "点击话题继续"
	topic_continue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	topic_continue_hint.hide()
	for index in (4 if story_topic.is_valid() else 3):
		var slot := Control.new()
		slot.size_flags_horizontal = SIZE_EXPAND_FILL
		slot.visible = index<3
		conversation_options.add_child(slot)
		var button := _button("",Rect2(),21)
		button.reparent(slot)
		button.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		button.add_theme_font_override("font",_topic_font)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.add_theme_constant_override("outline_size",1)
		# Frame and icon share the button's visibility, including the greeting gate.
		var topic_frame := TextureRect.new()
		topic_frame.name = "TopicFrame"
		topic_frame.texture = load("res://assets/UI-dialo-topic.webp")
		topic_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		topic_frame.mouse_filter = MOUSE_FILTER_IGNORE
		topic_frame.show_behind_parent = true
		button.add_child(topic_frame)
		topic_frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		button.hide()
		# Leave the frame's speech icon clear on the left.
		button.add_theme_stylebox_override("normal",_topic_style(false))
		button.add_theme_stylebox_override("hover",_topic_style(true))
		button.pressed.connect(_activate_topic.bind(index))
		topic_buttons[index] = button
	resized.connect(_layout)
	add_child(feedback_audio)
	feedback_audio.configure_effects()

func _place(control: Control, rect: Rect2) -> void:
	canvas.add_child(control)
	control.position = rect.position-FRAME.position
	control.size = rect.size

func _content_area(node_name: String) -> VBoxContainer:
	var content := VBoxContainer.new()
	content.name = node_name
	content.mouse_filter = MOUSE_FILTER_IGNORE
	_place(content,Rect2(624,308,806,399))
	return content

func _image(rect: Rect2, texture: Texture2D) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = MOUSE_FILTER_IGNORE
	_place(image,rect)
	return image

func _label(rect: Rect2, font_size: int, font: Font) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color("f8ecc8"))
	_place(label,rect)
	return label

func _button(text: String, rect: Rect2, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font",_hei)
	button.add_theme_font_size_override("font_size",font_size)
	for state_name in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state_name,Color("f8ecc8"))
	for kind in ["normal","hover","pressed","disabled","focus"]:
		button.add_theme_stylebox_override(kind,StyleBoxEmpty.new())
	_place(button,rect)
	return button

func _style_tab(button: Button, selected: bool) -> void:
	button.add_theme_color_override("font_color",Color("fff4c9") if selected else Color("e5dcc5"))
	button.add_theme_color_override("font_hover_color",Color("fffbea"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.92,0.73,0.35,0.28)
	style.border_color = Color("ffe4a1")
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.shadow_color = Color(1.0,0.78,0.35,0.17)
	style.shadow_size = 5
	button.add_theme_stylebox_override("normal",style if selected else StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover",style)

func present(event: Dictionary, loadout: MapLoadoutState = null, status: MapPlayerStatus = null) -> void:
	_topic_cursor = 0
	_continue_pointer_down = false
	_greeting_id = ""
	_topics_opened = false
	_command_error = ""
	_loadout = loadout
	_status = status
	herb_quest_button.visible = loadout!=null and event.get("id","")==HerbQuest.data.clinic_event and HerbQuest.clinic_available(loadout)
	treatment_content.configure(event.get("treatment",{}),loadout,status)
	_view = {"rows":[],"topics":[],"can_continue":false,"selected":"welcome"}
	for child: Node in dialogue_rows.get_children(): child.free()
	for button: Button in topic_buttons.values():
		button.hide()
		button.disabled = false
		button.modulate = Color.WHITE
	empty_conversation.hide()
	dialogue_scroll.show()
	dialogue_note.text = ""
	dialogue_note.add_theme_color_override("font_color",Color("f8ecc8"))
	library = null
	if event.has("dialogue"):
		library = NpcDialogueLibrary.new()
		var error := library.load_file(event.dialogue)
		if not error.is_empty():
			dialogue_note.text = error
			library = null
	_presentation = event.presentation.duplicate(true)
	var hall_layout: bool = _presentation.background==HALL_BACKGROUND
	var sect_layout: bool = _presentation.background in [SECT_SHOP_BACKGROUND,MISSION_CHAT_BACKGROUND]
	var common_shop_layout: bool = sect_layout or _presentation.background in [HERBALIST_CHAT_BACKGROUND,BLACKSMITH_CHAT_BACKGROUND,GENERAL_SHOP_CHAT_BACKGROUND,INN_CHAT_BACKGROUND,ALCHEMY_CHAT_BACKGROUND]
	var clinic_layout: bool = _presentation.get("treatment_background","")==CLINIC_TREATMENT_BACKGROUND
	var expanded_layout := _presentation.has("inner_frame")
	title_icon.visible = hall_layout or (sect_layout and _presentation.has("title_icon"))
	inner_frame.visible = expanded_layout
	if title_icon.visible:
		var logo_path := str(_presentation.get("title_icon",""))
		if not logo_path.is_empty() and ResourceLoader.exists(logo_path):
			var logo_tex := load(logo_path) as Texture2D
			if logo_tex != null:
				var logo := AtlasTexture.new()
				logo.atlas = logo_tex
				logo.region = METRICS.solid_rect(logo.atlas).grow(1).intersection(Rect2(Vector2.ZERO,logo.atlas.get_size()))
				title_icon.texture = logo
	if expanded_layout:
		var inner_path := str(_presentation.get("inner_frame",""))
		if not inner_path.is_empty() and ResourceLoader.exists(inner_path):
			var inner_tex := load(inner_path) as Texture2D
			if inner_tex != null:
				var inner := AtlasTexture.new()
				inner.atlas = inner_tex
				inner.region = FRAME
				inner_frame.texture = inner
	description_label.position = Vector2(624,204 if hall_layout else (197 if common_shop_layout else 181))-FRAME.position
	leave_button.position = Vector2(1218,121 if hall_layout or sect_layout else 107)-FRAME.position
	leave_button.size = Vector2(171,57)
	if _presentation.background in [SECT_SHOP_BACKGROUND,HERBALIST_CHAT_BACKGROUND,BLACKSMITH_CHAT_BACKGROUND,GENERAL_SHOP_CHAT_BACKGROUND,INN_CHAT_BACKGROUND,ALCHEMY_CHAT_BACKGROUND,MOTHER_HOME_BACKGROUND]:
		# These headers share the same painted exit frame.
		leave_button.position.y = 111-FRAME.position.y
	if clinic_layout:
		leave_button.position = Vector2(1216,110)-FRAME.position
		leave_button.size = Vector2(178,58)
		description_label.position.y = 188-FRAME.position.y
	# Match the shop exit's subtle text feedback; the authored background owns its frame.
	leave_button.add_theme_color_override("font_hover_color",Color("fffbea") if hall_layout else Color("f8ecc8"))
	leave_button.add_theme_color_override("font_hover_pressed_color",Color("e5c985") if hall_layout else Color("f8ecc8"))
	leave_button.add_theme_color_override("font_pressed_color",Color("e5c985") if hall_layout else Color("f8ecc8"))
	var simple_chat: bool = _presentation.get("simple_chat",false)
	var upper_topics: bool = simple_chat and not hall_layout
	conversation_tab.visible = not simple_chat
	conversation_options.position = (Vector2(624,233) if upper_topics else TOPIC_ROW_RECT.position)-FRAME.position
	conversation_options.size = Vector2(594,49) if upper_topics else TOPIC_ROW_RECT.size
	conversation_options.add_theme_constant_override("separation",12 if upper_topics else TOPIC_SEPARATION)
	for button: Button in topic_buttons.values():
		button.get_node("TopicFrame").visible = not upper_topics
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER if upper_topics else HORIZONTAL_ALIGNMENT_LEFT
	treatment_tab.visible = event.type!="conversation"
	if library!=null and _presentation.has("conversation_portrait"):
		library.definition.portrait = _presentation.conversation_portrait
		library.definition.erase("portrait_region")
	if is_instance_valid(illustration): illustration.free()
	if is_instance_valid(picture_frame): picture_frame.free()
	if expanded_layout:
		var scene_art := load(_presentation.illustration) as Texture2D
		illustration = _image(framed_illustration_rect(scene_art),scene_art)
		illustration.z_index = 0
		illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		illustration.clip_contents = true
		var fade := ShaderMaterial.new()
		fade.shader = preload("res://scripts/map/map_rest_illustration.gdshader")
		fade.set_shader_parameter("draw_width",illustration.size.x)
		illustration.material = fade
	elif not _presentation.frame.is_empty():
		var frame_path := str(_presentation.frame)
		var frame_src := load(frame_path) as Texture2D if ResourceLoader.exists(frame_path) else null
		if frame_src != null:
			var frame_texture := AtlasTexture.new()
			frame_texture.atlas = frame_src
			frame_texture.region = METRICS.inspect(frame_texture.atlas).visible_rect
			var rect := Rect2(Vector2(349,451)-frame_texture.get_size()*0.5,frame_texture.get_size())
			var ill_path := str(_presentation.get("illustration",""))
			illustration = _image(rect.grow(-5),load(ill_path) as Texture2D if not ill_path.is_empty() and ResourceLoader.exists(ill_path) else null)
			illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			illustration.clip_contents = true
			picture_frame = _image(rect,frame_texture)
	elif simple_chat and not _presentation.illustration.is_empty():
		# These halls use the complete square portrait, without inventing a full-body scene.
		illustration = _image(Rect2(98,200,502,502),load(_presentation.illustration))
		illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_label.text = event.title
	title_label.position.y = float(_presentation.get("title_center_y",133.0))+1.0-title_label.size.y*0.5-FRAME.position.y
	description_label.text = event.description
	# Hall identity and location introduction occupy two lines; fit the longest line.
	var font_size := 23
	while font_size>16 and _kai.get_multiline_string_size(event.description,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>792:
		font_size -= 1
	description_label.add_theme_font_size_override("font_size",font_size)
	# Resize after text changes so the previous multiline minimum cannot hold a legacy label open.
	description_label.size.y = 72 if hall_layout else (32 if common_shop_layout else 40)
	leave_button.text = event.leave_label
	set_mode("conversation")
	sync_busy()
	show()
	_layout()
	refresh_dialogue()

func is_busy() -> bool:
	return treatment_content.busy

func sync_busy() -> void:
	var locked := is_busy()
	leave_button.disabled = locked
	conversation_tab.disabled = locked
	treatment_tab.disabled = locked
	herb_quest_button.disabled = locked or (herb_quest_button.visible and MountainSideQuests.clinic_letter_pending(_loadout))

func set_mode(value: String) -> void:
	if is_busy() or value not in ["conversation","treatment"]: return
	_continue_pointer_down = false
	playback.suspend()
	mode = value
	if _presentation.get("treatment_background","")==CLINIC_TREATMENT_BACKGROUND:
		# The new common chat header aligns with treatment; retain the older artwork's offset.
		var common_chat: bool = _presentation.get("background","")==CLINIC_CHAT_BACKGROUND
		var header_offset := 0.0 if mode=="treatment" or common_chat else -9.0
		title_label.position.y = float(_presentation.get("title_center_y",133.0))+header_offset+1.0-title_label.size.y*0.5-FRAME.position.y
		leave_button.position.y = (110.0 if mode=="treatment" else (111.0 if common_chat else 106.0))-FRAME.position.y
	treatment_content.visible = mode=="treatment"
	if mode=="treatment": treatment_content.refresh()
	conversation_content.visible = mode=="conversation"
	conversation_options.visible = mode=="conversation"
	dialogue_note.visible = mode=="conversation"
	_refresh_continue_hint()
	_style_tab(treatment_tab,mode=="treatment")
	_style_tab(conversation_tab,mode=="conversation")
	var path: String = _presentation.get("treatment_background",_presentation.get("background","")) if mode=="treatment" else _presentation.get("background","")
	if not path.is_empty() and ResourceLoader.exists(path):
		var bg_tex := load(path) as Texture2D
		if bg_tex != null:
			var atlas := AtlasTexture.new()
			atlas.atlas = bg_tex
			atlas.region = FRAME
			backing.texture = atlas
	if mode=="conversation" and visible: dialogue_requested.emit("after_treatment","")

func _topic_style(selected: bool, left_margin: float = 72.5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.9,0.72,0.32,0.16 if selected else 0)
	style.border_color = Color("ffe4a1")
	style.set_border_width_all(1 if selected else 0)
	style.set_corner_radius_all(5)
	style.content_margin_left = left_margin
	style.content_margin_right = 4
	return style

func refresh_dialogue(error := "", action := "") -> void:
	# Layout refreshes and switching shop tabs must not silently retry a failed save.
	if not error.is_empty() or not action.is_empty(): _command_error = error
	if library==null:
		var labels: Array = _presentation.get("topic_placeholders",[])
		if not labels.is_empty():
			dialogue_scroll.hide()
			empty_conversation.show()
			for index: int in topic_buttons:
				var button: Button = topic_buttons[index]
				button.visible = index<labels.size()
				if not button.visible: continue
				button.text = labels[index]
				button.disabled = true
				button.modulate.a = 0.55
				button.add_theme_font_size_override("font_size",21)
				button.add_theme_stylebox_override("disabled",_topic_style(false))
				if button.has_node("Unread"): button.get_node("Unread").hide()
			_refresh_continue_hint()
		return
	if _loadout==null or _status==null: return
	var journal_error := ""
	if _loadout.narrative.npcs.has(library.definition.id): journal_error = library.journal_error(_loadout.narrative.npcs[library.definition.id])
	_view = DialogueJournal.view(_loadout.narrative,library,_loadout.map_visited,WorldCalendar.current_day(_loadout.calendar)) if journal_error.is_empty() else {"rows":[],"topics":[],"can_continue":false,"selected":"welcome"}
	if not _view.topics.is_empty() and MountainSideQuests.chess_chat_ready(_loadout,library):
		for topic: Dictionary in _view.topics:
			if topic.id=="chat": topic.new = true
	var compact := false
	if story_topic.is_valid():
		if not _view.topics.is_empty():
			var extra: Dictionary = story_topic.call(_loadout)
			if not extra.is_empty(): _view.topics.append(extra)
		compact = _view.topics.size()==4
		topic_buttons[3].get_parent().visible = compact
		conversation_options.add_theme_constant_override("separation",COMPACT_SEPARATION if compact else TOPIC_SEPARATION)
		if _topic_cursor>=_view.topics.size(): _topic_cursor = 0
	var greeting_id := ""
	if _view.selected in ["welcome","greeting"] and not _view.rows.is_empty():
		greeting_id = _view.rows[0].segment_id
	if greeting_id!=_greeting_id or _view.can_continue: _topics_opened = false
	_greeting_id = greeting_id
	for child: Node in dialogue_rows.get_children(): child.free()
	# The cursor can point into an earlier block after a story interruption.
	# Keep journal order intact and target that speech for both reveal and scroll.
	var npc: Dictionary = _loadout.narrative.npcs.get(library.definition.id,{})
	if herb_quest_button.visible: herb_quest_button.disabled = is_busy() or MountainSideQuests.clinic_letter_pending(_loadout)
	var context_key := "%s|%s" % [library.definition.id,_view.selected]
	var appended: bool = _latest_row_counts.has(context_key) and _view.rows.size()>int(_latest_row_counts[context_key])
	var cursor: String = npc.get("cursor",{}).get(_view.selected,"")
	var focus_index: int = _view.rows.size()-1
	if not cursor.is_empty() and (_view.can_continue or appended):
		for i in range(focus_index,-1,-1):
			if _view.rows[i].segment_id==cursor:
				focus_index = i
				break
	var latest_labels: Array[Label] = []
	var focus_bubble := -1
	for row_index in _view.rows.size():
		var row: Dictionary = _view.rows[row_index]
		var lines := DialogueBubble.wrap(row.text)
		for start in range(0,lines.size(),3):
			var bubble := DialogueBubble.new()
			bubble.configure(row.speaker,lines.slice(start,start+3),library,_status,DialogueJournal.full_name(_loadout.narrative))
			dialogue_rows.add_child(bubble)
			if row_index==focus_index:
				latest_labels.append(bubble.text_label)
				focus_bubble = bubble.get_index()
	var speech_key := context_key
	if focus_index>=0:
		var speech: Dictionary = _view.rows[focus_index]
		var count: int = npc.seen.get(speech.segment_id,_view.rows.size())
		speech_key += "|%d|%s" % [count,str(speech)]
	var history := false
	for topic: Dictionary in _view.topics:
		if topic.id==_view.selected: history = bool(topic.get("history",false))
	# Reopening a finished visit should not animate its last line as new speech.
	if cursor==library.definition.get("visit_story","") and cursor in npc.get("done",[]): history = true
	# The final line may already count as history when first drawn.
	playback.begin(latest_labels,str(Settings.value("dialogue_speed","medium")),(not history or appended) and not _displayed_speeches.has(speech_key))
	_displayed_speeches[speech_key] = true
	_latest_row_counts[context_key] = _view.rows.size()
	for index: int in topic_buttons:
		var button: Button = topic_buttons[index]
		button.visible = index<_view.topics.size() and not _waiting_to_open_topics()
		if not button.visible: continue
		var topic: Dictionary = _view.topics[index]
		button.text = topic.label
		var font_size := 21
		var icon_right := 48.0 if compact else float(TOPIC_ICON_RIGHT[index])
		var left_margin := icon_right+_topic_font.get_string_size("汉",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x*0.5
		var simple_chat: bool = _presentation.get("simple_chat",false) and _presentation.background!=HALL_BACKGROUND
		var topic_width := 190.0 if simple_chat else TOPIC_WIDTH
		if compact: topic_width = (TOPIC_ROW_RECT.size.x-COMPACT_SEPARATION*3.0)/4.0
		if simple_chat: left_margin = 8.0
		var min_size := 14 if compact else 16
		while font_size>min_size and _topic_font.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>topic_width-left_margin-4:
			font_size -= 1
			left_margin = 8.0 if simple_chat else icon_right+_topic_font.get_string_size("汉",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x*0.5
		button.add_theme_font_size_override("font_size",font_size)
		button.add_theme_stylebox_override("normal",_topic_style(index==_topic_cursor,left_margin))
		for state_name in ["hover","pressed","hover_pressed"]:
			button.add_theme_stylebox_override(state_name,_topic_style(true,left_margin))
		var badge := button.get_node_or_null("Unread") as Label
		if badge==null:
			badge = Label.new()
			badge.name = "Unread"
			badge.text = "新"
			badge.mouse_filter = MOUSE_FILTER_IGNORE
			badge.add_theme_font_override("font",_kai)
			badge.add_theme_font_size_override("font_size",15)
			badge.add_theme_color_override("font_color",Color.WHITE)
			button.add_child(badge)
			badge.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
			badge.position = Vector2(26,4)
		badge.position = Vector2(8,4) if simple_chat else Vector2(18 if compact else 26,4)
		badge.visible = topic.new
	_refresh_continue_hint()
	dialogue_note.text = ""
	dialogue_note.add_theme_color_override("font_color",Color("f8ecc8"))
	for id: String in npc.get("done",[]):
		var segment: Dictionary = library.segments.get(id,{})
		if segment.get("topic","")!=_view.selected: continue
		for clue: String in segment.get("clues",[]):
			if _loadout.narrative.clues.has(clue): dialogue_note.text = "已记下线索："+_loadout.narrative.clues[clue]
	if not _command_error.is_empty() or not journal_error.is_empty():
		dialogue_note.text = journal_error if not journal_error.is_empty() else _command_error
		dialogue_note.add_theme_color_override("font_color",Color("ffaaa0"))
	_render_version += 1
	_scroll_to_latest.call_deferred(_render_version,focus_bubble)

func _available_topic_indices() -> Array[int]:
	var indices: Array[int] = []
	if library==null or mode!="conversation" or _waiting_to_open_topics(): return indices
	for index: int in topic_buttons:
		var button: Button = topic_buttons[index]
		if index<_view.get("topics",[]).size() and button.is_visible_in_tree() and not button.disabled:
			indices.append(index)
	return indices

func _select_topic_card(index: int) -> void:
	_topic_cursor = index
	for slot: int in topic_buttons:
		var button: Button = topic_buttons[slot]
		var style := button.get_theme_stylebox("normal")
		button.add_theme_stylebox_override("normal",_topic_style(slot==index,style.content_margin_left))

func _activate_topic(index: int) -> void:
	if index not in _available_topic_indices(): return
	_select_topic_card(index)
	var topic_id: String = _view.topics[index].id
	var continue_current: bool = _view.get("can_continue",false) and not _view.topics[index].new
	if topic_id==_view.get("selected","") and (continue_current or playback.is_revealing()):
		request_continue()
	else:
		playback.suspend()
		dialogue_requested.emit("select",topic_id)

func _scroll_to_latest(version: int, index: int) -> void:
	if not is_inside_tree() or version!=_render_version or index<0: return
	var cb := _apply_scroll_to_latest.bind(version,index)
	if not get_tree().process_frame.is_connected(cb):
		get_tree().process_frame.connect(cb, CONNECT_ONE_SHOT)

func _apply_scroll_to_latest(version: int, index: int) -> void:
	if not is_inside_tree() or version!=_render_version or index>=dialogue_rows.get_child_count(): return
	var bubble := dialogue_rows.get_child(index) as Control
	dialogue_scroll.scroll_vertical = maxi(0,ceili(bubble.get_rect().end.y-dialogue_scroll.size.y))

func _refresh_continue_hint() -> void:
	var reading: bool = _view.get("can_continue",false)
	var opening := _waiting_to_open_topics()
	continue_button.text = "" if playback.is_revealing() else ("点击开启话题" if opening else "点击继续 ▸")
	continue_button.visible = mode=="conversation" and (reading or opening or playback.is_revealing())
	var pending_topic := false
	for topic: Dictionary in _view.get("topics",[]):
		if topic.id==_view.get("selected","") and not topic.get("history",true):
			pending_topic = true
	topic_continue_hint.visible = mode=="conversation" and not reading and not opening and not playback.is_revealing() and pending_topic

func _waiting_to_open_topics() -> bool:
	return not _greeting_id.is_empty() and not _topics_opened and not _view.get("can_continue",false) and not _view.get("topics",[]).is_empty()

func _layout() -> void:
	var factor := _frame_scale()
	canvas.size = FRAME.size
	canvas.scale = Vector2.ONE*factor
	canvas.position = ((size-FRAME.size*factor)*0.5).round()

func _gui_input(_event: InputEvent) -> void:
	accept_event()

func request_continue() -> void:
	if not is_visible_in_tree() or mode!="conversation": return
	if playback.finish_reveal():
		_refresh_continue_hint()
		return
	playback.suspend()
	if _waiting_to_open_topics():
		_topics_opened = true
		refresh_dialogue()
	elif _view.get("can_continue",false):
		dialogue_requested.emit("advance","")

func _process(delta: float) -> void:
	if not is_visible_in_tree() or mode!="conversation" or get_tree().paused:
		playback.suspend()
		return
	var was_revealing := playback.is_revealing()
	var automatic := _command_error.is_empty() and bool(Settings.value("dialogue_auto",false)) and bool(_view.get("can_continue",false))
	if playback.advance(delta,str(Settings.value("dialogue_speed","medium")),automatic):
		# A continuous speech may progress; opening/selecting a topic, treatment
		# and other player choices never use this automated path.
		dialogue_requested.emit("advance","")
	elif was_revealing and not playback.is_revealing():
		_refresh_continue_hint()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT or what==NOTIFICATION_VISIBILITY_CHANGED:
		_continue_pointer_down = false
		playback.suspend()

# Called by the modal controller before GUI delivery, so even the scroll area
# and illustrations can advance. Native buttons retain their own input path.
func handle_continue_input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or mode!="conversation": return false
	if event is InputEventKey:
		var code: Key = event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
		var indices := _available_topic_indices()
		if code in [KEY_LEFT,KEY_RIGHT] and not indices.is_empty():
			if event.pressed and not event.echo:
				var current := maxi(0,indices.find(_topic_cursor))
				var step := -1 if code==KEY_LEFT else 1
				_select_topic_card(indices[posmod(current+step,indices.size())])
			return true
		if event.is_action("dialogue_continue", true):
			if event.pressed and not event.echo:
				if not indices.is_empty():
					_activate_topic(_topic_cursor if _topic_cursor in indices else indices[0])
				else: request_continue()
			return true
		return false
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT: return false
	var eligible := canvas.get_global_rect().has_point(event.position) and not _over_button(canvas,event.position)
	if event.pressed:
		_continue_pointer_down = eligible and (playback.is_revealing() or _view.get("can_continue",false) or _waiting_to_open_topics())
		_continue_press_position = event.position
		return _continue_pointer_down
	var was_down := _continue_pointer_down
	_continue_pointer_down = false
	if was_down and eligible and event.position.distance_to(_continue_press_position)<=6.0:
		request_continue()
	return was_down

func _over_button(node: Node, point: Vector2) -> bool:
	if node is Control and not node.is_visible_in_tree(): return false
	if node is BaseButton and node.get_global_rect().has_point(point): return true
	for child: Node in node.get_children():
		if _over_button(child,point): return true
	return false
