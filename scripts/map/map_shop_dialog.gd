class_name MapShopDialog
extends "res://scripts/map/map_large_dialog.gd"

signal cancelled
signal purchase_requested(item_id: String, quantity: int)
signal sale_requested(item_id: String, quantity: int)
signal dialogue_requested(action: String, topic: String)
signal benefit_tooltip_shown
signal alchemy_recipe_selection_requested

const GOLD := Color("f3d58c")
const DISCOUNT_INK := Color("86e79a")
const SimpleTooltip := preload("res://scripts/ui/simple_tooltip.gd")
const METRICS = preload("res://scripts/map/map_texture_metrics.gd")
const EnhancementPanel = preload("res://scripts/map/map_enhancement_panel.gd")
const AlchemyPanel = preload("res://scripts/map/map_alchemy_panel.gd")
const AlchemyRecipePicker = preload("res://scripts/map/map_alchemy_recipe_picker.gd")
const AlchemyRitual = preload("res://scripts/map/alchemy_fx/ritual.gd")
# Source-canvas slots retain the original eight positions. Future products reuse these
# positions by page, never add a ninth slot or individual item-specific geometry.
const SLOT_SIZE := Vector2(118,166)
const SLOT_ORIGIN := Vector2(634,375)
const SLOT_STEP := Vector2(136,180)
const TRADE_BUTTON_RECT := Rect2(1206,722,200,58)
# Native 1536x901 sect-shop template. Keep this second-frame footprint when
# replacing the backing; a future transparent trim must draw above the portrait.
const SECT_BACKGROUND := "res://assets/tanchuang-tongyong-zongmenshangpu-business.webp"
const HERBALIST_BACKGROUND := "res://assets/tanchuang-tongyong-yaocaipu-jiaoyi.webp"
const BLACKSMITH_BACKGROUND := "res://assets/tanchuang-tongyong-tiejiangp-jiaoyi.webp"
const GENERAL_SHOP_BACKGROUND := "res://assets/tanchuang-tongyong-shangpu-jiaoyi.webp"
const ALCHEMY_BACKGROUND := "res://assets/tanchuang-tongyong-liandanfang-jiaoyi.webp"
const SECT_INNER_FRAME := Rect2(76,82,1381,748)
const COMMON_DESCRIPTION := Rect2(624,197,792,32)
# On all three sect backdrops the divider ends at y=185 and the tabs start at y=232.
const SECT_HEADER_CENTER_Y := (185.0 + 232.0) * 0.5
var canvas: Control
var backing: TextureRect
var inner_frame: TextureRect
var illustration: TextureRect
var picture_frame: TextureRect
var title_label: Label
var description_label: Label
var leave_button: Button
var sell_button: Button
var buy_tab: Button
var craft_tab: Button
var crafting_panel: EnhancementPanel
var alchemy_panel: AlchemyPanel
var alchemy_picker: AlchemyRecipePicker
var _alchemy_ritual: AlchemyRitual
var pill_function_filter: OptionButton
var pill_function := ""
var trade_controls: Array[CanvasItem] = []
var filters: Dictionary = {}
var slots: Array[Button] = []
var slot_frames: Array[TextureRect] = []
var slot_contents: Array[Control] = []
var details: VBoxContainer
var detail_scroll: ScrollContainer
var previous_button: Button
var next_button: Button
var page_label: Label
var minus_button: TextureButton
var plus_button: TextureButton
var buy_button: TextureButton
var buy_label: Label
var quantity_label: Label
var price_label: Label
var total_label: Label
var balance_label: Label
var balance_caption: Label
var balance_row: HBoxContainer
var apprentice_badge: PanelContainer
var apprentice_label: Label
var message: Label
var empty_label: Label
var shop: MapShop
var state: MapLoadoutState
var category := ""
var page := 0
var selected_id := ""
var selected_storage_id := ""
var quantity := 1
var busy := false
var selling := false
var crafting := false
var conversing := false
var conversation_tab: Button
var conversation_view: MapClinicDialog
var _presentation: Dictionary = {}
var _visible_products: Array = []
var _kai: SystemFont = preload("res://scripts/ui/ui_fonts.gd").kaiti()
var _song: SystemFont = preload("res://scripts/ui/ui_fonts.gd").simsun()
var _hei: SystemFont = preload("res://scripts/ui/ui_fonts.gd").simhei()
var purchase_confirmation: MapExitDialog
var sale_confirmation: MapExitDialog
var trade_audio := GameAudio.new()
var _quick_purchase: Dictionary = {}
var _pending_sale: Dictionary = {}

func _init() -> void:
	name = "MapShopDialog"
	z_index = 42
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED
	hide()
	purchase_confirmation = MapExitDialog.new()
	purchase_confirmation.name = "QuickPurchaseConfirmation"
	purchase_confirmation.confirm_button.set_meta(UiButtonAudio.SILENT_CLICK, true)
	purchase_confirmation.z_index = 60
	purchase_confirmation.confirmed.connect(_confirm_quick_purchase)
	purchase_confirmation.cancelled.connect(_cancel_quick_purchase)
	sale_confirmation = MapExitDialog.new()
	sale_confirmation.name = "EnhancedSaleConfirmation"
	sale_confirmation.confirm_button.set_meta(UiButtonAudio.SILENT_CLICK, true)
	sale_confirmation.z_index = 60
	sale_confirmation.confirmed.connect(_confirm_enhanced_sale)
	sale_confirmation.cancelled.connect(_cancel_enhanced_sale)
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			_cancel_quick_purchase()
			_cancel_enhanced_sale()
		if not is_visible_in_tree() and is_instance_valid(alchemy_picker): alchemy_picker.hide()
	)
	var shade := ColorRect.new()
	shade.color = Color(0.01,0.02,0.03,0.65)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(trade_audio)
	trade_audio.configure_effects()
	add_child(purchase_confirmation)
	purchase_confirmation.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(sale_confirmation)
	sale_confirmation.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	canvas = Control.new()
	canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(canvas)
	backing = _image(canvas,FRAME, null)
	inner_frame = _image(canvas,FRAME,null)
	inner_frame.z_index = 1
	inner_frame.hide()
	title_label = _label(canvas,"",Rect2(704,107,465,70),52)
	title_label.add_theme_font_override("font",_hei)
	title_label.add_theme_color_override("font_color",MapGatheringDialog.INK)
	description_label = _label(canvas,"",Rect2(624,181,792,40),23)
	leave_button = _button("离开商铺",Rect2(1218,107,171,57),27)
	leave_button.add_theme_font_override("font",_hei)
	_style_leave_button(leave_button)
	leave_button.pressed.connect(func(): if not busy: cancelled.emit())
	# Match the reduced mode frames in the updated source artwork.
	buy_tab = _button("购买",Rect2(624,233,192,49),28)
	_style_tab(buy_tab,true)
	buy_tab.pressed.connect(func(): set_selling(false))
	sell_button = _button("出售",Rect2(828,233,185,49),28)
	_style_tab(sell_button,false)
	sell_button.pressed.connect(func(): set_selling(true))
	craft_tab = _button("打造",Rect2(1025,233,191,49),28)
	_style_tab(craft_tab,false)
	craft_tab.pressed.connect(set_crafting)
	craft_tab.hide()
	conversation_tab = _button("交谈",Rect2(624,233,192,49),28)
	conversation_tab.hide()
	conversation_tab.pressed.connect(set_conversation)
	var trade_start := canvas.get_child_count()
	for index in MapShop.PAGE_SIZE:
		var origin := SLOT_ORIGIN + Vector2(index%4,index/4)*SLOT_STEP
		var frame := _image(canvas,Rect2(origin,SLOT_SIZE),load("res://assets/tanchuang-jiaoyi-shangpinbiankuang.webp"))
		frame.hide()
		slot_frames.append(frame)
		var holder := Control.new()
		holder.mouse_filter = MOUSE_FILTER_IGNORE
		_place(holder,Rect2(origin,SLOT_SIZE))
		slot_contents.append(holder)
		var button := _button("",Rect2(origin,SLOT_SIZE),20)
		button.name = "ProductSlot%d" % index
		button.add_theme_stylebox_override("hover",_selection_box(false))
		button.pressed.connect(func(): select_slot(index))
		slots.append(button)
	empty_label = _label(canvas,"暂无商品",Rect2(634,490,526,50),24,true)
	empty_label.hide()
	previous_button = _button("",Rect2(814,752,31,31),20)
	next_button = _button("",Rect2(948,752,31,31),20)
	previous_button.pressed.connect(func(): change_page(-1))
	next_button.pressed.connect(func(): change_page(1))
	page_label = _label(canvas,"1 / 1",Rect2(851,747,91,40),24,true)
	detail_scroll = ScrollContainer.new()
	detail_scroll.name = "ShopDetailScroll"
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_place(detail_scroll,Rect2(1199,320,216,286))
	details = VBoxContainer.new()
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation",10)
	detail_scroll.add_child(details)
	for row in [["单价",624],["数量",655],["总价",685]]:
		_label(canvas,row[0],Rect2(1210,row[1],42,29),21).add_theme_color_override("font_color",GOLD)
	price_label = _price_row(Rect2(1258,624,145,29))
	total_label = _price_row(Rect2(1258,685,145,29))
	# Keep the midpoint fixed while reducing the clear 92px gap by 20%.
	minus_button = _texture_button("res://assets/tanchuang-jiaoyi-jianshao.webp",Rect2(1269.2,656,28,28))
	plus_button = _texture_button("res://assets/tanchuang-jiaoyi-zengjia.webp",Rect2(1370.8,656,28,28))
	for button: TextureButton in [minus_button,plus_button]:
		_add_quantity_hover(button)
	for y in [657.0,683.0]:
		var line := Line2D.new()
		line.name = "QuantityRail%d" % int(y)
		line.width = 1.0
		line.default_color = Color("a68e5b")
		line.points = PackedVector2Array([Vector2(1297.2,y)-FRAME.position,Vector2(1370.8,y)-FRAME.position])
		canvas.add_child(line)
	minus_button.pressed.connect(func(): change_quantity(-1))
	plus_button.pressed.connect(func(): change_quantity(1))
	quantity_label = _label(canvas,"1",Rect2(1289,655,90,29),23,true)
	buy_button = _texture_button("res://assets/tanchuang-baoxiang-dakai1.webp",TRADE_BUTTON_RECT)
	buy_button.set_meta(UiButtonAudio.SILENT_CLICK, true)
	buy_button.texture_hover = _trimmed("res://assets/tanchuang-baoxiang-dakai2.webp")
	buy_button.texture_pressed = buy_button.texture_hover
	_match_purchase_art()
	buy_label = _label(canvas,"购买",TRADE_BUTTON_RECT,30,true)
	buy_label.add_theme_color_override("font_color",Color.WHITE)
	buy_button.mouse_entered.connect(_refresh_buy_color)
	buy_button.mouse_exited.connect(_refresh_buy_color)
	buy_button.pressed.connect(func():
		if busy or crafting or buy_button.disabled or selected_id.is_empty(): return
		if selling: _request_sale()
		else: purchase_requested.emit(selected_id,quantity)
	)
	for child: CanvasItem in canvas.get_children().slice(trade_start): trade_controls.append(child)
	balance_row = HBoxContainer.new()
	balance_row.name = "ShopBalance"
	balance_row.mouse_filter = MOUSE_FILTER_IGNORE
	balance_row.alignment = BoxContainer.ALIGNMENT_END
	balance_row.add_theme_constant_override("separation",4)
	_place(balance_row,Rect2(1224,260,192,28))
	balance_caption = _label(balance_row,"持有灵石：",Rect2(),19)
	_coin(balance_row,"res://assets/tanchuang-jiaoyi-coin.webp",Vector2(18,22))
	(balance_row.get_child(1) as Control).size_flags_vertical = SIZE_SHRINK_CENTER
	balance_label = _label(balance_row,"",Rect2(),19)
	apprentice_badge = preload("res://scripts/ui/observed_tooltip_panel.gd").new()
	apprentice_badge.tooltip_shown.connect(func(): benefit_tooltip_shown.emit())
	apprentice_badge.name = "ApprenticeDiscount"
	apprentice_badge.mouse_filter = MOUSE_FILTER_STOP
	var benefit_style := StyleBoxFlat.new()
	benefit_style.bg_color = Color("133429")
	benefit_style.border_color = DISCOUNT_INK
	benefit_style.set_border_width_all(1)
	benefit_style.set_corner_radius_all(4)
	benefit_style.content_margin_left = 8
	benefit_style.content_margin_right = 8
	apprentice_badge.add_theme_stylebox_override("panel",benefit_style)
	SimpleTooltip.apply(apprentice_badge)
	_place(apprentice_badge,Rect2(1308.75,226.725,104.5,27.55))
	apprentice_label = _label(apprentice_badge,"",Rect2(),18,true)
	apprentice_label.add_theme_color_override("font_color",DISCOUNT_INK)
	apprentice_badge.hide()
	message = _label(canvas,"",Rect2(623,797,794,23),17,true)
	message.add_theme_color_override("font_color",Color("ebd6a9"))
	trade_controls.append(message)
	crafting_panel = EnhancementPanel.new()
	_place(crafting_panel,FRAME)
	crafting_panel.hide()
	alchemy_panel = AlchemyPanel.new()
	_place(alchemy_panel,FRAME)
	alchemy_panel.hide()
	alchemy_picker = AlchemyRecipePicker.new()
	add_child(alchemy_picker)
	alchemy_picker.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	alchemy_panel.recipe_selection_requested.connect(func():
		if state == null: return
		alchemy_recipe_selection_requested.emit()
		alchemy_picker.set_recipes(preload("res://scripts/map/map_alchemy.gd").owned_recipes(state))
		alchemy_picker.present(str(alchemy_panel.recipe.get("id","")))
	)
	alchemy_picker.recipe_confirmed.connect(func(recipe: Dictionary):
		var error := alchemy_panel.set_recipe(recipe)
		alchemy_picker.error_label.text = error
		if error.is_empty(): alchemy_picker.hide()
	)
	alchemy_panel.presentation_changed.connect(func():
		if not _presentation.is_empty(): _refresh_trade_art()
	)
	resized.connect(_layout)

func _place(control: Control, rect: Rect2) -> void:
	canvas.add_child(control)
	control.position = rect.position-FRAME.position
	control.size = rect.size

func _image(parent: Node, rect: Rect2, texture: Texture2D) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(image)
	image.position = rect.position-(FRAME.position if parent==canvas else Vector2.ZERO)
	image.size = rect.size
	return image

func _label(parent: Node, text: String, rect: Rect2, font_size: int, centered := false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_override("font",_kai)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color("f8ecc8"))
	parent.add_child(label)
	if not parent is Container:
		label.position = rect.position-(FRAME.position if parent==canvas else Vector2.ZERO)
		label.size = rect.size
	return label

func _button(text: String, rect: Rect2, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font",_kai)
	button.add_theme_font_size_override("font_size",font_size)
	button.add_theme_color_override("font_color",Color("f8ecc8"))
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	for kind in ["normal","hover","pressed","disabled","focus"]:
		button.add_theme_stylebox_override(kind,StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover",_selection_box())
	_place(button,rect)
	return button

func _selection_box(fill := true) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = fill
	box.bg_color = Color(0.9,0.72,0.32,0.12)
	box.border_color = GOLD
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	return box

func _style_leave_button(button: Button) -> void:
	# Keep the text-only exit: a subtle ink highlight, without a new frame or scale.
	button.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
	button.add_theme_color_override("font_hover_color",Color("fffbea"))
	button.add_theme_color_override("font_hover_pressed_color",Color("e5c985"))
	button.add_theme_color_override("font_pressed_color",Color("e5c985"))

func _style_tab(button: Button, selected: bool) -> void:
	button.add_theme_font_override("font",_hei)
	button.add_theme_color_override("font_color",Color("fff4c9") if selected else Color("e5dcc5"))
	button.add_theme_color_override("font_hover_color",Color("fffbea"))
	var style := _selection_box()
	style.bg_color = Color(0.92,0.73,0.35,0.28)
	style.border_color = Color("ffe4a1")
	style.set_border_width_all(2)
	style.shadow_color = Color(1.0,0.78,0.35,0.17)
	style.shadow_size = 5
	button.add_theme_stylebox_override("normal",style if selected else StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover",style)

# Scale only the image about its own center; surrounding labels keep their slots.
func _scale_art(control: Control, area_ratio: float) -> void:
	control.scale = Vector2.ONE*sqrt(area_ratio)
	var center := func(): control.pivot_offset = control.size*0.5
	control.resized.connect(center)
	center.call()

func _thumbnail(parent: Node, record: Dictionary, edge: float) -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2.ONE*edge
	slot.size = slot.custom_minimum_size
	slot.size_flags_vertical = SIZE_SHRINK_CENTER
	slot.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(slot)
	var art := MapItemThumbnail.create(slot,record,edge,-1,0.85)
	_scale_art(art,0.9)
	return slot

func _coin(parent: Node, path: String, minimum: Vector2) -> void:
	var slot := Control.new()
	slot.custom_minimum_size = minimum
	slot.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(slot)
	var coin := _image(slot,Rect2(),_trimmed(path))
	coin.name = "ShopCoin"
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_scale_art(coin,0.8)

func _trimmed(path: String) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(path) as Texture2D
	if atlas.atlas != null:
		atlas.region = METRICS.inspect(atlas.atlas).visible_rect
	return atlas

func _match_purchase_art() -> void:
	# Preserve the current hover draw rectangle, then map the idle opaque body
	# to that same rectangle. Source canvas/glow bounds are not body bounds.
	var reference := buy_button.texture_hover as AtlasTexture
	var idle := buy_button.texture_normal as AtlasTexture
	var reference_body := METRICS.solid_rect(reference.atlas)
	var idle_body := METRICS.solid_rect(idle.atlas)
	var ratio := idle_body.size/reference_body.size
	idle.region = Rect2(idle_body.position-(reference_body.position-reference.region.position)*ratio,reference.region.size*ratio)
	var factor := minf(buy_button.size.x/reference.get_width(),buy_button.size.y/reference.get_height())
	var draw_size := reference.get_size()*factor
	buy_button.position += (buy_button.size-draw_size)*0.5
	buy_button.size = draw_size
	buy_button.stretch_mode = TextureButton.STRETCH_SCALE

func _texture_button(path: String, rect: Rect2) -> TextureButton:
	var button := TextureButton.new()
	button.texture_normal = _trimmed(path)
	button.texture_disabled = button.texture_normal
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_place(button,rect)
	return button

func _add_quantity_hover(button: TextureButton) -> void:
	var highlight := Panel.new()
	highlight.name = "QuantityHover"
	highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	highlight.add_theme_stylebox_override("panel",_selection_box())
	button.add_child(highlight)
	highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	highlight.hide()
	button.mouse_entered.connect(func(): highlight.visible = not button.disabled)
	button.mouse_exited.connect(highlight.hide)

func _price_row(rect: Rect2) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",5)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	_place(row,rect)
	_coin(row,"res://assets/tanchuang-jiaoyi-coin.webp",Vector2(21,23))
	var original := _label(row,"",Rect2(),22)
	original.name = "OriginalPrice"
	original.add_theme_color_override("font_color",Color("92958c"))
	var strike := ColorRect.new()
	strike.name = "PriceStrike"
	strike.mouse_filter = MOUSE_FILTER_IGNORE
	strike.color = Color("c4c1ad")
	original.add_child(strike)
	strike.anchor_right = 1
	strike.anchor_top = 0.5
	strike.anchor_bottom = 0.5
	strike.offset_top = -0.5
	strike.offset_bottom = 0.5
	original.hide()
	var actual := _label(row,"",Rect2(),22)
	actual.set_meta("original_price_label",original)
	return actual

func _show_price(label: Label, value: String, original := -1) -> void:
	var old: Label = label.get_meta("original_price_label")
	old.text = str(original) if original>=0 else ""
	old.visible = original>=0
	label.text = value
	label.add_theme_color_override("font_color",DISCOUNT_INK if original>=0 else Color("f8ecc8"))

func present(event: Dictionary, catalog: MapShop, loadout: MapLoadoutState, status: MapPlayerStatus = null) -> void:
	alchemy_panel.hide()
	_cancel_quick_purchase()
	_cancel_enhanced_sale()
	if is_instance_valid(alchemy_picker): alchemy_picker.hide()
	# Yunshu is meeting the player in town; Gu keeps trade available at the counter.
	var substitute: bool = event.id=="base.map_event.qingshizhen.sect" and MountainSideQuests.xie_away(loadout)
	if substitute:
		event = event.duplicate(true)
		event.presentation.erase("conversation_background")
		event.presentation.illustration = event.presentation.substitute_illustration
	if is_instance_valid(conversation_view): conversation_view.free()
	conversation_view = null
	conversing = false
	canvas.show()
	get_child(0).show()
	# A conversation page can be authored before its NPC dialogue is supplied.
	var has_conversation: bool = event.presentation.has("conversation_background")
	var sect_layout: bool = event.presentation.background==SECT_BACKGROUND
	var common_layout: bool = event.presentation.background in [SECT_BACKGROUND,HERBALIST_BACKGROUND,BLACKSMITH_BACKGROUND,GENERAL_SHOP_BACKGROUND,ALCHEMY_BACKGROUND]
	var four_tabs: bool = (has_conversation or sect_layout) and catalog.definition.get("crafting_tab",false)
	var has_talk_slot := has_conversation or four_tabs
	_presentation = event.presentation.duplicate(true)
	conversation_tab.visible = has_talk_slot
	conversation_tab.disabled = not has_conversation
	conversation_tab.modulate.a = 1.0 if has_conversation else 0.5
	conversation_tab.mouse_default_cursor_shape = CURSOR_ARROW if conversation_tab.disabled else CURSOR_POINTING_HAND
	buy_tab.position = Vector2(828 if has_talk_slot else 624,233)-FRAME.position
	buy_tab.size.x = 185 if has_talk_slot else 192
	sell_button.position = Vector2(1025 if has_talk_slot else 828,233)-FRAME.position
	sell_button.size.x = 191 if has_talk_slot else 185
	craft_tab.position = Vector2(1227 if four_tabs else 1025,233)-FRAME.position
	craft_tab.size.x = 192 if four_tabs else 191
	# Keep the other counters' bottom-aligned wallet when reusing this dialog.
	var balance_y := 194.0 if four_tabs else 260.0
	if sect_layout: balance_y = SECT_HEADER_CENTER_Y - balance_row.size.y * 0.5
	balance_row.position = Vector2(1224,balance_y)-FRAME.position
	balance_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if sect_layout else VERTICAL_ALIGNMENT_BOTTOM
	balance_label.vertical_alignment = balance_caption.vertical_alignment
	if shop!=null and shop.pricing.changed.is_connected(_on_pricing_changed): shop.pricing.changed.disconnect(_on_pricing_changed)
	if state!=null and state.changed.is_connected(_on_inventory_changed): state.changed.disconnect(_on_inventory_changed)
	shop = catalog
	state = loadout
	crafting_panel.configure(loadout,catalog.definition.get("enhancement_service","blacksmith"))
	alchemy_panel.configure(loadout)
	alchemy_panel.execution_available = catalog.definition.profile=="base.shop_profile.alchemy"
	alchemy_picker.configure(loadout)
	pill_function = ""
	if not is_instance_valid(pill_function_filter):
		pill_function_filter = OptionButton.new()
		pill_function_filter.name = "PillFunctionFilter"
		pill_function_filter.add_item("全部功效")
		for label: String in preload("res://scripts/map/map_alchemy.gd").FUNCTIONS.values(): pill_function_filter.add_item(label)
		pill_function_filter.add_theme_font_override("font",_kai)
		pill_function_filter.add_theme_font_size_override("font_size",21)
		_place(pill_function_filter,Rect2(935,318,210,38))
		pill_function_filter.item_selected.connect(func(index: int):
			if busy or crafting: return
			_cancel_quick_purchase()
			_cancel_enhanced_sale()
			pill_function = "" if index==0 else preload("res://scripts/map/map_alchemy.gd").FUNCTIONS.keys()[index-1]
			page=0
			_refresh_page())
	else:
		pill_function_filter.select(0)
	shop.pricing.changed.connect(_on_pricing_changed)
	state.changed.connect(_on_inventory_changed)
	var atlas := AtlasTexture.new()
	atlas.atlas = load(event.presentation.background)
	atlas.region = FRAME
	backing.texture = atlas
	if is_instance_valid(illustration): illustration.free()
	if is_instance_valid(picture_frame): picture_frame.free()
	var frame_texture := _trimmed(event.presentation.frame)
	var rect := Rect2(Vector2(349,451)-frame_texture.get_size()*0.5,frame_texture.get_size())
	var portrait: Texture2D = null if event.presentation.illustration.is_empty() else load(event.presentation.illustration)
	inner_frame.visible = common_layout
	if common_layout:
		var inner := AtlasTexture.new()
		inner.atlas = load(event.presentation.inner_frame)
		inner.region = FRAME
		inner_frame.texture = inner
	illustration = _image(canvas,framed_illustration_rect(portrait) if common_layout else rect.grow(-5),portrait)
	illustration.z_index = 0
	illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	illustration.clip_contents = true
	if common_layout:
		var fade:=ShaderMaterial.new()
		fade.shader=preload("res://scripts/map/map_rest_illustration.gdshader")
		fade.set_shader_parameter("draw_width",illustration.size.x)
		illustration.material=fade
		canvas.move_child(illustration,backing.get_index()+1)
	picture_frame = _image(canvas,rect,frame_texture)
	picture_frame.visible=not common_layout
	title_label.text = shop.definition.title
	# Logo is baked into the original artwork. Move only the title; compensate
	# the blackface font's visible glyph center by one source pixel.
	title_label.position.y = float(event.presentation.get("title_center_y",133.0))+1.0-title_label.size.y*0.5-FRAME.position.y
	var description_rect := COMMON_DESCRIPTION if common_layout else Rect2(624,181,792,40)
	if sect_layout: description_rect.position.y = SECT_HEADER_CENTER_Y - description_rect.size.y * 0.5
	description_label.position=description_rect.position-FRAME.position
	description_label.size=description_rect.size
	leave_button.position.y=(111.0 if common_layout else 107.0)-FRAME.position.y
	description_label.text = shop.definition.description
	if substitute: description_label.text = "云舒暂时外出，顾承岳在此照看铺子。"
	leave_button.text = shop.definition.get("leave_label","离开商铺")
	craft_tab.visible = shop.definition.get("crafting_tab",false)
	craft_tab.text = shop.definition.get("crafting_label","打造")
	var benefit: Dictionary = shop.definition.get("purchase_discount",{})
	apprentice_label.text = benefit.get("label","")
	apprentice_badge.tooltip_text = benefit.get("tooltip","")
	apprentice_badge.set_meta("unlock_error","")
	message.text = ""
	_build_filters(false)
	category = filters.keys()[0] if not filters.is_empty() else ""
	page = 0
	selected_id = ""
	selected_storage_id = ""
	selling = false
	crafting = false
	_refresh_trade_art()
	set_busy(false)
	show()
	_refresh_page()
	_layout()
	if has_conversation:
		var extra_topic := MountainSideQuests.counter_topic if event.id=="base.map_event.qingshizhen.sect" else Callable()
		conversation_view = MapClinicDialog.new(extra_topic)
		conversation_view.name = "ShopConversation"
		add_child(conversation_view)
		conversation_view.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		conversation_view.cancelled.connect(func(): if not busy: cancelled.emit())
		conversation_view.dialogue_requested.connect(func(action,topic):
			if action!="after_treatment": dialogue_requested.emit(action,topic)
		)
		var talk_event := event.duplicate(true)
		talk_event.title = shop.definition.title
		talk_event.description = shop.definition.description
		talk_event.leave_label = shop.definition.get("leave_label","离开商铺")
		talk_event.presentation.background = event.presentation.conversation_background
		conversation_view.present(talk_event,loadout,status)
		if sect_layout: conversation_view.description_label.position.y = description_label.position.y
		_style_leave_button(conversation_view.leave_button)
		conversation_view.treatment_tab.hide()
		var buy := conversation_view._button("购买",Rect2(828,233,185,49),28)
		buy.name = "ShopBuyTab"
		buy.pressed.connect(func(): set_selling(false))
		var sell := conversation_view._button("出售",Rect2(1025,233,191,49),28)
		sell.name = "ShopSellTab"
		sell.pressed.connect(func(): set_selling(true))
		conversation_view._style_tab(buy,false)
		conversation_view._style_tab(sell,false)
		if four_tabs:
			var craft := conversation_view._button(craft_tab.text,Rect2(1227,233,192,49),28)
			craft.name = "ShopCraftTab"
			craft.pressed.connect(set_crafting)
			conversation_view._style_tab(craft,false)
		set_conversation()

func _build_filters(for_sale: bool) -> void:
	for filter: Button in filters.values(): filter.free()
	filters.clear()
	var categories := shop.categories(for_sale)
	for index in categories.size():
		var key: String = categories[index].id
		var filter := _button(categories[index].label,Rect2(625+index*136,310,136,52),24)
		_style_tab(filter,false)
		filter.pressed.connect(func(): set_category(key))
		filters[key] = filter
	if not filters.has(category) and not categories.is_empty(): category = categories.back().id

func set_conversation() -> void:
	if busy or conversation_view==null: return
	_cancel_quick_purchase()
	_cancel_enhanced_sale()
	if is_instance_valid(alchemy_picker): alchemy_picker.hide()
	alchemy_panel.clear_error()
	conversing = true
	crafting = false
	selling = false
	canvas.hide()
	get_child(0).hide()
	conversation_view.show()
	conversation_view.refresh_dialogue()

func set_selling(value: bool) -> void:
	if busy or (not conversing and not crafting and selling==value): return
	_cancel_quick_purchase()
	_cancel_enhanced_sale()
	if is_instance_valid(alchemy_picker): alchemy_picker.hide()
	alchemy_panel.clear_error()
	conversing = false
	if conversation_view!=null: conversation_view.hide()
	canvas.show()
	get_child(0).show()
	_style_tab(conversation_tab,false)
	crafting = false
	selling = value
	pill_function = ""
	if is_instance_valid(pill_function_filter): pill_function_filter.select(0)
	if not shop.book_products.is_empty(): _build_filters(selling)
	page = 0
	selected_id = ""
	selected_storage_id = ""
	quantity = 1
	message.text = ""
	_refresh_trade_art()
	_refresh_page()

func set_crafting() -> void:
	if busy or crafting or not shop.definition.get("crafting_tab",false): return
	_cancel_quick_purchase()
	_cancel_enhanced_sale()
	alchemy_panel.clear_error()
	conversing = false
	if conversation_view!=null: conversation_view.hide()
	canvas.show()
	get_child(0).show()
	_style_tab(conversation_tab,false)
	crafting = true
	selling = false
	page = 0
	selected_id = ""
	selected_storage_id = ""
	quantity = 1
	message.text = ""
	_refresh_trade_art()
	_refresh_page()
	if alchemy_panel.visible and _alchemy_ritual == null:
		_alchemy_ritual = AlchemyRitual.new()
		alchemy_panel.add_child(_alchemy_ritual)
		_alchemy_ritual.finished.connect(set_busy.bind(false))
		_alchemy_ritual.attach(self)

func present_alchemy_result(produced: int, batches: int) -> void:
	var animate := _alchemy_ritual != null and _alchemy_ritual.is_visible_in_tree()
	var error := alchemy_panel.show_result(produced,batches,animate)
	if animate and error.is_empty():
		_alchemy_ritual.play()
		return
	set_busy(false)
	if not error.is_empty(): alchemy_panel.show_error(error)

func _refresh_trade_art() -> void:
	var background_path: String = _presentation.get("crafting_background",_presentation.background) if crafting else _presentation.background
	if crafting and shop!=null and shop.definition.profile=="base.shop_profile.alchemy" and not alchemy_panel.result.is_empty():
		var key := "crafting_success_background" if alchemy_panel.result.quantity>0 else "crafting_failure_background"
		background_path = _presentation.get(key,background_path)
	var bg_tex := load(background_path) as Texture2D
	if bg_tex != null:
		var background := AtlasTexture.new()
		background.atlas = bg_tex
		background.region = FRAME
		backing.texture = background
	var prefix := "res://assets/tanchuang-huifu-cangku" if selling else "res://assets/tanchuang-baoxiang-dakai"
	buy_button.texture_normal = _trimmed(prefix+"1.webp")
	buy_button.texture_hover = _trimmed(prefix+"2.webp")
	buy_button.texture_pressed = buy_button.texture_hover
	buy_button.texture_disabled = buy_button.texture_normal
	# Reset the slot before calibrating each pair, so mode switches never shrink it.
	buy_button.position = TRADE_BUTTON_RECT.position-FRAME.position
	buy_button.size = TRADE_BUTTON_RECT.size
	_match_purchase_art()
	buy_label.text = "出售" if selling else "购买"
	buy_button.tooltip_text = ""
	_style_tab(buy_tab,not selling and not crafting)
	_style_tab(sell_button,selling)
	_style_tab(craft_tab,crafting)

func _on_pricing_changed() -> void:
	if not visible or conversing or busy: return
	_refresh_page(false)

func _on_inventory_changed() -> void:
	if not visible: return
	if crafting and busy:
		refresh_checkout()
		return
	if selling or crafting or shop.uses_monthly_stock(): _refresh_page(not busy)
	else: refresh_checkout()

func _products() -> Array:
	if crafting: return []
	var rows: Array = shop.sale_items(state,category) if selling else shop.products(category,state)
	if shop.definition.profile=="base.shop_profile.alchemy" and not pill_function.is_empty():
		rows = rows.filter(func(row): return state.records[row.item_id].get("pill_function","")==pill_function)
	return rows

func _unit_price(item_id: String) -> int:
	return shop.pricing.sell_unit_price(item_id) if selling else shop.buy_unit_price(item_id)

func _quantity_limit() -> int:
	if not selling: return shop.available_quantity(state, selected_id)
	return mini(MapShop.MAX_QUANTITY,_available_quantity())

func _available_quantity() -> int:
	for row: Dictionary in _visible_products:
		if row.item_id==selected_id and row.get("storage_id", "") == selected_storage_id: return int(row.quantity)
	return 0

func set_category(value: String) -> void:
	if busy or crafting or not filters.has(value): return
	_cancel_quick_purchase()
	_cancel_enhanced_sale()
	category = value
	pill_function = ""
	if is_instance_valid(pill_function_filter): pill_function_filter.select(0)
	page = 0
	_refresh_page()

func change_page(delta: int) -> void:
	if busy or crafting: return
	_cancel_quick_purchase()
	_cancel_enhanced_sale()
	page = clampi(page+delta,0,maxi(0,ceili(_products().size()/float(MapShop.PAGE_SIZE))-1))
	_refresh_page()

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _refresh_page(auto_select := true) -> void:
	var alchemy: bool = shop!=null and shop.definition.profile=="base.shop_profile.alchemy"
	if is_instance_valid(pill_function_filter): pill_function_filter.visible = alchemy and not crafting and not conversing
	crafting_panel.visible = crafting and not alchemy
	alchemy_panel.visible = crafting and alchemy
	for control: CanvasItem in trade_controls: control.visible = not crafting
	for filter: Button in filters.values(): filter.visible = not crafting
	if crafting:
		_visible_products = []
		selected_id = ""
		selected_storage_id = ""
		_clear(details)
		if alchemy: alchemy_panel.refresh()
		else: crafting_panel.refresh()
		refresh_checkout()
		return
	var products := _products()
	page = clampi(page,0,maxi(0,ceili(products.size()/float(MapShop.PAGE_SIZE))-1))
	_visible_products = products.slice(page*8,page*8+8)
	empty_label.text = "暂无可出售物品" if selling else "暂无商品"
	empty_label.visible = products.is_empty()
	for key: String in filters:
		_style_tab(filters[key],key==category)
	for index in 8:
		_clear(slot_contents[index])
		slots[index].visible = index < _visible_products.size()
		slot_frames[index].visible = slots[index].visible
		slot_contents[index].visible = slots[index].visible
		if index>=_visible_products.size(): continue
		var row: Dictionary = _visible_products[index]
		var record: Dictionary = EquipmentEnhancement.record(state.records[row.item_id], int(row.get("enhancement_level", 0)))
		var thumbnail := _thumbnail(slot_contents[index],record,98)
		thumbnail.position = Vector2(10,8)
		if selling and int(row.quantity)>1:
			var amount := HBoxContainer.new()
			amount.name = "AvailableQuantity"
			amount.position = Vector2(4,80)
			amount.size = Vector2(101,27) # Right edge moves 3 source pixels left.
			amount.alignment = BoxContainer.ALIGNMENT_END
			amount.add_theme_constant_override("separation",0)
			amount.mouse_filter = MOUSE_FILTER_IGNORE
			slot_contents[index].add_child(amount)
			var mark := _label(amount,"×",Rect2(),17)
			var number := _label(amount,str(int(row.quantity)),Rect2(),19)
			for label: Label in [mark,number]:
				label.add_theme_color_override("font_color",Color.WHITE)
				label.add_theme_color_override("font_outline_color",Color.BLACK)
				label.add_theme_constant_override("outline_size",2)
		var name_size := 18 if record.category == "book" and String(record.name).length() >= 6 else 20
		var item_name := _label(slot_contents[index],record.name,Rect2(3,109,112,26),name_size,true)
		item_name.add_theme_font_override("font",_song)
		item_name.add_theme_color_override("font_color",Color.WHITE)
		var price_row := HBoxContainer.new()
		price_row.position = Vector2(4,137)
		price_row.size = Vector2(110,25)
		price_row.alignment = BoxContainer.ALIGNMENT_CENTER
		price_row.mouse_filter = MOUSE_FILTER_IGNORE
		slot_contents[index].add_child(price_row)
		_coin(price_row,"res://assets/UI-player-status-coin.webp",Vector2(18,21))
		# Shelf prices remain the normal quote; apprentice savings appear in checkout.
		var price := shop.pricing.sell_unit_price(row.item_id) if selling else int(shop.buy_quote(row.item_id,1).get("original_unit",-1))
		_label(price_row,str(price) if price>=0 else "待定",Rect2(),21)
	page_label.text = "%d / %d" % [page+1,maxi(1,ceili(products.size()/8.0))]
	previous_button.disabled = page==0
	next_button.disabled = (page+1)*8>=products.size()
	if not _visible_products.any(func(row): return row.item_id==selected_id and row.get("storage_id", "") == selected_storage_id):
		selected_id = ""
		quantity = 1
		selected_storage_id = ""
		if auto_select and not _visible_products.is_empty():
			selected_id = _visible_products[0].item_id
			selected_storage_id = _visible_products[0].get("storage_id", "")
	_refresh_selection()

func select_slot(index: int) -> void:
	if busy or crafting or index<0 or index>=_visible_products.size(): return
	_cancel_enhanced_sale()
	selected_id = _visible_products[index].item_id
	selected_storage_id = _visible_products[index].get("storage_id", "")
	quantity = 1
	message.text = ""
	_refresh_selection()

func _refresh_selection() -> void:
	for index in _visible_products.size():
		slots[index].add_theme_stylebox_override("normal",_selection_box(false) if _visible_products[index].item_id==selected_id and _visible_products[index].get("storage_id", "") == selected_storage_id else StyleBoxEmpty.new())
	_clear(details)
	if selected_id.is_empty():
		refresh_checkout()
		return
	var record: Dictionary = state.selection_record(selected_storage_id) if selling else state.records.get(selected_id, {})
	if record.is_empty():
		refresh_checkout()
		return
	var item := state.registry.item_for_entry(record)
	if item == null:
		refresh_checkout()
		return
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",9)
	details.add_child(heading)
	_thumbnail(heading,record,64)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(text)
	var label := _label(text,record.name,Rect2(),22)
	ItemTooltip.style_item_title(label,22)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation",4)
	tags.add_theme_constant_override("v_separation",4)
	text.add_child(tags)
	var categories := ItemTooltip.classification_tags(item)
	if not record.quality.is_empty(): categories.push_front(record.quality)
	for tag: String in categories:
		var chip := ItemTooltip.chip(tag,ItemTooltip.CLASSIFICATION_COLOR)
		chip.add_theme_font_override("font",ItemTooltip.summary_body_font())
		chip.add_theme_font_size_override("font_size",13)
		tags.add_child(chip)
	if selling:
		var available := _label(details,"可售数量：%d" % _available_quantity(),Rect2(),18)
		available.name = "AvailableQuantity"
		available.add_theme_color_override("font_color",GOLD)
	elif shop.monthly_material(selected_id):
		var stock_label := _label(details, "本月剩余%d份\n每月1日补满%d份" % [shop.available_quantity(state, selected_id), shop.monthly_material_quantity], Rect2(), 17)
		stock_label.name = "MonthlyMaterialStock"
		stock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stock_label.add_theme_color_override("font_color", GOLD)
	elif record.category == "book":
		_label(details, "本月限购1本 · 每月1日轮换", Rect2(), 17).add_theme_color_override("font_color", GOLD)
	elif shop.monthly_item(selected_id):
		_label(details, "本月限购1件 · 每月1日换货", Rect2(), 17).add_theme_color_override("font_color", GOLD)
	var flavor: String = item.combat.get("flavor_description","")
	if not flavor.is_empty():
		var prose := _label(details,"“%s”" % flavor,Rect2(),16)
		prose.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		prose.add_theme_color_override("font_color",ItemTooltip.CLASSIFICATION_COLOR)
	details.add_child(HSeparator.new())
	_label(details,"效果说明",Rect2(),19).add_theme_color_override("font_color",GOLD)
	var effects := RichTextLabel.new()
	effects.name = "RealItemEffects"
	effects.bbcode_enabled = true
	effects.fit_content = true
	effects.scroll_active = false
	effects.add_theme_font_override("normal_font",ItemTooltip.summary_body_font())
	effects.add_theme_font_override("bold_font",ItemTooltip.summary_title_font())
	effects.add_theme_font_size_override("normal_font_size",17)
	effects.add_theme_font_size_override("bold_font_size",17)
	effects.add_theme_color_override("default_color",Color("d8dee7"))
	effects.text = ItemTooltip._colored(ItemTooltip.effect_text(item),ItemTooltip.highlighted_keywords(),17)
	details.add_child(effects)
	detail_scroll.scroll_vertical = 0
	refresh_checkout()

func change_quantity(delta: int) -> void:
	if busy or crafting: return
	_cancel_enhanced_sale()
	quantity = clampi(quantity+delta,1,maxi(1,_quantity_limit()))
	message.text = ""
	refresh_checkout()

func refresh_checkout() -> void:
	if state==null or shop==null: return
	var limit := _quantity_limit()
	quantity = clampi(quantity,1,maxi(1,limit))
	var price := _unit_price(selected_id)
	var quote := {} if selling else shop.buy_quote(selected_id,quantity)
	var discounted: bool = quote.get("discounted",false)
	var total: int = (price*quantity if price>=0 else -1) if selling else int(quote.get("total",-1))
	_show_price(price_label,str(price) if price>=0 else ("待定" if not selected_id.is_empty() else "—"),int(quote.original_unit) if discounted else -1)
	_show_price(total_label,str(total) if total>=0 else "—",int(quote.original_total) if discounted else -1)
	quantity_label.text = str(quantity)
	balance_label.text = str(state.spirit_stones)
	# Long balances shrink the text only enough to stay clear of the third tab.
	var wallet_size := 19
	while wallet_size>12 and _kai.get_string_size(balance_caption.text+balance_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,wallet_size).x+26>balance_row.size.x:
		wallet_size -= 1
	for label in [balance_caption,balance_label]: label.add_theme_font_size_override("font_size",wallet_size)
	apprentice_badge.visible = shop.definition.has("purchase_discount") and not crafting
	minus_button.disabled = busy or selected_id.is_empty() or quantity<=1
	plus_button.disabled = busy or selected_id.is_empty() or quantity>=limit
	for button: TextureButton in [minus_button,plus_button]:
		button.get_node("QuantityHover").visible = not button.disabled and button.is_hovered()
	buy_button.disabled = busy or crafting or selected_id.is_empty() or price<0 or limit<=0
	buy_button.tooltip_text = "价格待定，暂不能交易。" if price<0 and not selected_id.is_empty() else ""
	total_label.add_theme_color_override("font_color",Color("f1a598") if not selling and total>state.spirit_stones else (DISCOUNT_INK if discounted else GOLD))
	_refresh_buy_color()

func set_busy(value: bool) -> void:
	busy = value
	alchemy_panel.busy = value
	alchemy_panel.refresh()
	leave_button.disabled = value
	conversation_tab.disabled = value or not _presentation.has("conversation_background")
	conversation_tab.mouse_default_cursor_shape = CURSOR_ARROW if conversation_tab.disabled else CURSOR_POINTING_HAND
	buy_tab.disabled = value
	sell_button.disabled = value
	craft_tab.disabled = value
	if is_instance_valid(conversation_view):
		if is_instance_valid(conversation_view.leave_button): conversation_view.leave_button.disabled = value
		for tab_name: String in ["ShopBuyTab", "ShopSellTab", "ShopCraftTab"]:
			var tab := conversation_view.canvas.get_node_or_null(tab_name) as BaseButton
			if tab != null: tab.disabled = value
	refresh_checkout()

func _refresh_buy_color() -> void:
	var hovered := buy_button.is_hovered() and not buy_button.disabled
	buy_button.texture_disabled = buy_button.texture_normal
	buy_label.add_theme_color_override("font_color",Color.BLACK if hovered else Color.WHITE)

func _layout() -> void:
	var factor := _frame_scale()
	canvas.size = FRAME.size
	canvas.scale = Vector2.ONE*factor
	canvas.position = ((size-FRAME.size*factor)*0.5).round()

func _gui_input(_event: InputEvent) -> void:
	accept_event()

func handle_modal_input(event: InputEvent) -> bool:
	if alchemy_picker.visible: return alchemy_picker.handle_modal_input(event)
	if sale_confirmation.visible:
		return sale_confirmation.handle_confirmation_input(event)
	if purchase_confirmation.visible:
		return purchase_confirmation.handle_confirmation_input(event)
	if crafting and crafting_panel.visible and crafting_panel.handle_modal_input(event):
		get_viewport().set_input_as_handled()
		return true
	return false

func handle_quick_purchase_input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or busy or selling or crafting or conversing or purchase_confirmation.visible or sale_confirmation.visible: return false
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_RIGHT: return false
	for index in _visible_products.size():
		var slot := slots[index]
		var point: Vector2 = slot.get_global_transform_with_canvas().affine_inverse()*event.position
		if slot.is_visible_in_tree() and Rect2(Vector2.ZERO,slot.size).has_point(point):
			if event.pressed: _request_quick_purchase(index)
			get_viewport().set_input_as_handled()
			return true
	return false

func _quick_purchase_error(item_id: String, expected_total := -1) -> String:
	if shop==null or state==null or state.inventory.locked: return "当前不能购买。"
	if not state.ordinary_acquisition_allowed(item_id): return "此关键物品当前无法购买。"
	if not shop.purchase_realm_allowed(state,item_id): return "尚未达到此商品要求的购买境界。"
	if shop.available_quantity(state,item_id)<1: return "本期库存不足或已售罄。"
	var quote := shop.buy_quote(item_id,1)
	if quote.is_empty(): return "此物品尚未定价。"
	if expected_total>=0 and int(quote.total)!=expected_total: return "价格已变化，请重新选择。"
	if state.spirit_stones<int(quote.total): return "灵石不足，还差%d灵石。"%(int(quote.total)-state.spirit_stones)
	return ""

func warn_purchase(text: String) -> void:
	message.text = text
	trade_audio.play("invalid")

func _request_quick_purchase(index: int) -> void:
	if purchase_confirmation.visible or index<0 or index>=_visible_products.size(): return
	var item_id: String = _visible_products[index].item_id
	var error := _quick_purchase_error(item_id)
	if not error.is_empty():
		warn_purchase(error)
		return
	message.text = ""
	_quick_purchase = {"item_id":item_id,"total":shop.buy_quote(item_id,1).total}
	move_child(purchase_confirmation,-1)
	purchase_confirmation.message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	purchase_confirmation.present_confirmation("购买%s ×1？"%state.records[item_id].name,"需花费 %d 灵石。"%int(_quick_purchase.total))

func _cancel_quick_purchase() -> void:
	_quick_purchase.clear()
	if is_instance_valid(purchase_confirmation): purchase_confirmation.hide()

func _confirm_quick_purchase() -> void:
	if not is_visible_in_tree() or not purchase_confirmation.visible or _quick_purchase.is_empty() or busy: return
	var pending := _quick_purchase.duplicate()
	_cancel_quick_purchase()
	if selling or crafting or conversing: return
	var error := _quick_purchase_error(pending.item_id,int(pending.total))
	if not error.is_empty():
		warn_purchase(error)
		return
	# Clear the request before dispatch: repeated confirmation cannot buy twice.
	purchase_requested.emit(pending.item_id,1)

func _request_sale() -> void:
	if busy or crafting or not selling or buy_button.disabled or selected_id.is_empty(): return
	var record: Dictionary = state.selection_record(selected_storage_id)
	if record.is_empty(): return
	var level := EquipmentEnhancement.level(record)
	if level<=0:
		sale_requested.emit(selected_id,quantity)
		return
	if sale_confirmation.visible: return
	var price := shop.pricing.sell_unit_price(selected_id)
	if price<0: return
	message.text = ""
	_pending_sale = {"item_id":selected_id,"storage_id":selected_storage_id,"quantity":quantity,"level":level,"unit_price":price}
	move_child(sale_confirmation,-1)
	sale_confirmation.message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var prompt := "确定卖出%s（强化+%d）吗？" % [record.name,level] if quantity==1 else "确定卖出%s（强化+%d）×%d吗？" % [record.name,level,quantity]
	sale_confirmation.present_confirmation(prompt)
	get_node("/root/UiButtonAudio").play_click() # This step only opens the confirmation.

func _cancel_enhanced_sale() -> void:
	_pending_sale.clear()
	if is_instance_valid(sale_confirmation): sale_confirmation.hide()

func _confirm_enhanced_sale() -> void:
	if not is_visible_in_tree() or not sale_confirmation.visible or _pending_sale.is_empty() or busy: return
	var pending := _pending_sale.duplicate()
	_cancel_enhanced_sale()
	if not selling or crafting or conversing: return
	if selected_id!=pending.item_id or selected_storage_id!=pending.storage_id or _available_quantity()<int(pending.quantity):
		warn_purchase("可售物品已变化，请重新选择。")
		return
	if shop.pricing.sell_unit_price(pending.item_id)!=int(pending.unit_price):
		warn_purchase("价格已变化，请重新选择。")
		return
	# Clear the request before dispatch: repeated confirmation cannot sell twice.
	sale_requested.emit(pending.item_id,int(pending.quantity))

func _exit_tree() -> void:
	if shop != null and shop.pricing.changed.is_connected(_on_pricing_changed):
		shop.pricing.changed.disconnect(_on_pricing_changed)
	if state != null and state.changed.is_connected(_on_inventory_changed):
		state.changed.disconnect(_on_inventory_changed)
