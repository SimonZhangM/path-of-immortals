extends MapRewardDialog

signal review_requested

var review_button: TextureButton
var scroll: ScrollContainer
var grid: GridContainer
var empty_label: Label
var practice_label: Label
var companion_label: Label
var loot_margin: MarginContainer
var _busy := false

func _init() -> void:
	super()
	name = "BattleRewardDialog"
	use_small_reward_art(MapExitDialog.DESIGN_SIZE.y)
	z_index = 44
	(get_child(0) as ColorRect).color = Color(0, 0, 0, 0.5)
	accept_button.position.x = 300
	accept_button.get_node("AcceptCaption").text = "离开"
	review_button = TextureButton.new()
	review_button.name = "ReviewBattle"
	review_button.texture_normal = load("res://assets/button-quxiao.webp")
	review_button.ignore_texture_size = true
	review_button.stretch_mode = TextureButton.STRETCH_SCALE
	review_button.size = ACTION_SIZE
	review_button.position = Vector2(80, accept_button.position.y)
	review_button.focus_mode = FOCUS_NONE
	review_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	canvas.add_child(review_button)
	var caption := _label("复盘", Rect2(Vector2.ZERO, ACTION_SIZE), 26, Color.WHITE, review_button)
	caption.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	review_button.pressed.connect(func(): review_requested.emit())
	for button: TextureButton in [accept_button,review_button]:
		button.set_meta("cursor_hover",func(_point: Vector2) -> int:
			return GameCursorManager.State.FORBIDDEN if button.disabled and not _busy else GameCursorManager.State.INTERACT)
	scroll = ScrollContainer.new()
	scroll.name = "LootScroll"
	scroll.position = Vector2(66, 155)
	scroll.size = Vector2(408, 244)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	preload("res://scripts/ui/ui_scrollbars.gd").apply(scroll)
	canvas.add_child(scroll)
	var margin := MarginContainer.new()
	loot_margin = margin
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_top", 16)
	# Offset the extra name gap so a single row keeps its artwork position.
	margin.add_theme_constant_override("margin_bottom", 14)
	scroll.add_child(margin)
	var center := CenterContainer.new()
	center.name = "LootCenter"
	margin.add_child(center)
	grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 28)
	center.add_child(grid)
	empty_label = _label("本次未获得物品", Rect2(66, 210, 408, 90), 24, Color("f9f8c8"))
	practice_label = _label("", Rect2(58, 355, 424, 38), 22, Color("f7dc95"))
	practice_label.name = "PrimaryBookPractice"
	companion_label = _label("", Rect2(48, 355, 444, 38), 22, Color("a7e8d4"))
	companion_label.name = "CompanionCultivation"
	error_label.position = Vector2(50, 388)
	error_label.add_theme_font_size_override("font_size", 13)

func present_loot(records: Array[Dictionary], _categories: Dictionary, error: String = "", practice_caption: String = "", companion_caption: String = "") -> void:
	practice_label.text = practice_caption
	practice_label.visible = error.is_empty() and not practice_caption.is_empty()
	companion_label.visible = error.is_empty() and not companion_caption.is_empty()
	companion_label.text = companion_caption
	var both := practice_label.visible and companion_label.visible
	practice_label.position.y = 323 if both else 355
	scroll.size.y = 166 if both else (198 if practice_label.visible or companion_label.visible else 244)
	loot_margin.add_theme_constant_override("margin_top", 4 if companion_label.visible else 16)
	loot_margin.add_theme_constant_override("margin_bottom", 4 if companion_label.visible else 14)
	grid.columns = clampi(records.size(), 1, 2)
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for record in records:
		var item_card := RewardTile.new()
		item_card.configure(record, (108.0 if both else 138.0) if companion_label.visible else 152.0)
		if companion_label.visible: item_card.add_theme_constant_override("separation", 6)
		grid.add_child(item_card)
	empty_label.visible = records.is_empty()
	empty_label.text = "物品结算未完成" if not error.is_empty() else "本次未获得物品"
	error_label.text = error
	scroll.scroll_vertical = 0
	set_busy(false)
	show()
	_layout()

func set_busy(busy: bool) -> void:
	_busy = busy
	accept_button.disabled = busy
	review_button.disabled = busy
