class_name MapRewardDialog
extends Control
## Story receipts use the main confirmation only; do not append deferral links below it.

signal accept_requested
signal cancel_requested

const DESIGN_SIZE := Vector2(540, 540)
const CONTENT_WIDTH := 480.0
const ACTION_SIZE := Vector2(CONTENT_WIDTH / 3.0, 57.6)
const ACTION_BOTTOM_GAP := 64.2
const RewardTile = preload("res://scripts/map/map_reward_item_tile.gd")
var canvas: Control
var backing: TextureRect
var shade: ColorRect
var _display_height := DESIGN_SIZE.y
var heading: Label
var card: VBoxContainer
var accept_button: TextureButton
var close_button: Button
var close_as_accept := false
var close_as_cancel := false
var error_label: Label
var pick_sound: AudioStreamPlayer
var change_cards: Array[Control] = []
var completion_pending := false
var completion_item_id := ""

func _init() -> void:
	name = "MapRewardDialog"
	# Place the full-screen shade above the map header/plaque (30) and tracker (19).
	z_index = 44
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()
	shade = ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.03, 0.65)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.size = DESIGN_SIZE
	add_child(canvas)
	backing = TextureRect.new()
	backing.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backing.size = DESIGN_SIZE
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(backing)
	heading = _label("获得物品", Rect2(100, 62, 340, 62), 32, Color("f9f8c8"))
	heading.name = "RewardHeading"
	accept_button = TextureButton.new()
	accept_button.name = "AcceptReward"
	accept_button.texture_normal = load("res://assets/button-queren.webp")
	accept_button.ignore_texture_size = true
	accept_button.stretch_mode = TextureButton.STRETCH_SCALE
	accept_button.size = ACTION_SIZE
	accept_button.position = Vector2((DESIGN_SIZE.x - ACTION_SIZE.x) * 0.5, DESIGN_SIZE.y - ACTION_BOTTOM_GAP - ACTION_SIZE.y)
	accept_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accept_button.focus_mode = Control.FOCUS_NONE
	accept_button.pressed.connect(func(): accept_requested.emit())
	canvas.add_child(accept_button)
	close_button = Button.new()
	close_button.text = "×"
	close_button.size = Vector2(36,36)
	close_button.add_theme_font_size_override("font_size",28)
	close_button.add_theme_color_override("font_color",Color("f9f8c8"))
	close_button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_button.pressed.connect(request_close)
	canvas.add_child(close_button)
	close_button.hide()
	var caption := _label("收下", Rect2(Vector2.ZERO, accept_button.size), 26, Color.WHITE, accept_button)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.name = "AcceptCaption"
	error_label = _label("", Rect2(50, 395, 440, 22), 17, Color("ffb9a8"))
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pick_sound = AudioStreamPlayer.new()
	preload("res://scripts/settings/game_settings.gd").ensure_audio_buses()
	pick_sound.bus = "Effects"
	pick_sound.stream = GameAudio.STREAMS.pick
	pick_sound.volume_db = -4
	add_child(pick_sound)
	resized.connect(_layout)
	use_small_reward_art(MapExitDialog.DESIGN_SIZE.y)

func use_small_reward_art(display_height: float) -> void:
	# Shared default for received-item interactions, including gathered materials.
	_display_height = display_height
	var source: Texture2D = load("res://assets/UI-jiaohu-size-s.webp")
	var atlas := AtlasTexture.new()
	atlas.atlas = source
	atlas.region = preload("res://scripts/map/map_texture_metrics.gd").inspect(source).visible_rect
	backing.texture = atlas
	var factor := DESIGN_SIZE.y / atlas.get_height()
	backing.size = atlas.get_size() * factor
	backing.position = (DESIGN_SIZE - backing.size) * 0.5
	# Center the retained heading between the new top inner edge and divider.
	var title_center := backing.position.y + ((48.0 + 162.0) * 0.5 - atlas.region.position.y) * factor
	heading.position.y = title_center - heading.size.y * 0.5 + 5.0
	_layout()

func _label(text: String, rect: Rect2, font_size: int, color: Color, parent: Control = null) -> Label:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := preload("res://scripts/ui/ui_fonts.gd").simhei()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	(canvas if parent == null else parent).add_child(label)
	return label

func present(record: Dictionary, _category_name: String, handover := false, dim_background := true, closing_accepts := false, closing_cancels := false) -> void:
	_clear_changes()
	accept_button.set_meta(UiButtonAudio.SILENT_CLICK, false)
	close_as_accept = closing_accepts
	close_as_cancel = closing_cancels and not closing_accepts
	close_button.visible = close_as_accept or close_as_cancel
	shade.visible = dim_background
	heading.text = "交出" if handover else "获得物品"
	accept_button.get_node("AcceptCaption").text = "确认" if handover else "收下"
	if card != null:
		canvas.remove_child(card)
		card.queue_free()
	card = RewardTile.new()
	card.configure(record,152.0,UiFonts.simsun() if handover else UiFonts.HARMONY)
	if handover: card.quantity_label.text = "−%d" % int(record.get("quantity",1))
	card.size = card.get_combined_minimum_size()
	card.position = Vector2((DESIGN_SIZE.x - card.size.x) * 0.5, 171)
	canvas.add_child(card)
	error_label.text = ""
	accept_button.disabled = false
	show()
	_layout()

# This is a pending grant, unlike present_changes(). Only the quest command
# may publish the award and the corresponding resource feedback on confirm.
func present_completion(record: Dictionary, dim_background := true, growth: Dictionary = {}, experience := 0) -> void:
	present(record,"",false,dim_background)
	completion_pending = true
	heading.text = "任务奖励"
	var item_id: String = record.get("id","")
	if not item_id.begins_with("base.currency."): completion_item_id = item_id
	accept_button.get_node("AcceptCaption").text = "确认"
	if experience>0:
		# Preserve the main card's tooltip and the single confirmation for both grants.
		var extra := RewardTile.new()
		var xp := _experience_record(growth,experience)
		extra.configure(xp)
		extra.quantity_label.visible = xp.quantity>0
		extra.size = extra.get_combined_minimum_size()
		var gap := 32.0
		card.position.x = (DESIGN_SIZE.x-card.size.x-gap-extra.size.x)*0.5
		extra.position = card.position + Vector2(card.size.x+gap,0)
		canvas.add_child(extra)
		change_cards.append(extra)

func _experience_record(growth: Dictionary, amount: int) -> Dictionary:
	var credit := CultivationGrowth.experience_credit(growth,amount)
	return {"id":"base.currency.experience","name":"历练" if credit>0 else "历练已达上限",
		"icon":"res://assets/UI-player-status-exp.webp","quantity":credit}

func present_experience(growth: Dictionary, amount: int) -> void:
	var xp := _experience_record(growth,amount)
	present_completion(xp)
	card.quantity_label.visible = xp.quantity>0

# Completions have their own cue after the saved resource increase is known.
func play_transfer_pick() -> void:
	if not completion_pending: pick_sound.play()

func _clear_changes() -> void:
	completion_pending = false
	completion_item_id = ""
	for tile: Control in change_cards:
		canvas.remove_child(tile)
		tile.queue_free()
	change_cards.clear()

func present_changes(changes: Array, silent_confirmation := false) -> void:
	# A receipt for an already committed exchange. Confirmation never grants items.
	_clear_changes()
	accept_button.set_meta(UiButtonAudio.SILENT_CLICK, silent_confirmation)
	if card != null:
		canvas.remove_child(card)
		card.queue_free()
		card = null
	close_as_accept = true
	close_as_cancel = false
	close_button.show()
	shade.show()
	heading.text = "获得物品"
	accept_button.get_node("AcceptCaption").text = "确认"
	error_label.text = ""
	accept_button.disabled = false
	var edge := 126.0
	var spacing := 18.0
	var total := changes.size() * edge + (changes.size() - 1) * spacing
	for i in changes.size():
		var row: Dictionary = changes[i].duplicate(true)
		var quantity := int(row.quantity)
		row.quantity = absi(quantity)
		var tile := RewardTile.new()
		tile.configure(row, edge)
		tile.name_label.add_theme_font_size_override("font_size", 24)
		tile.custom_minimum_size.x = edge
		tile.quantity_label.text = ("−" if quantity < 0 else "+") + str(absi(quantity))
		tile.position = Vector2((DESIGN_SIZE.x - total) * 0.5 + i * (edge + spacing), 175)
		canvas.add_child(tile)
		change_cards.append(tile)
	show()
	_layout()

func _layout() -> void:
	var factor := minf(size.x / 1920.0, size.y / 1080.0) * _display_height / DESIGN_SIZE.y
	canvas.scale = Vector2.ONE * factor
	canvas.position = (size - DESIGN_SIZE * factor) * 0.5
	close_button.position = backing.position+Vector2(backing.size.x-52,20)

func request_close() -> void:
	if not visible or accept_button.disabled:
		return
	if close_as_cancel:
		cancel_requested.emit()
	elif close_as_accept:
		accept_requested.emit()

func _gui_input(_event: InputEvent) -> void:
	# Background clicks never advance the receipt.
	accept_event()
