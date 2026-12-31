class_name TeamPanel
extends VBoxContainer

const WIDTH := 822.0
const BAG_SIDE := 548.0
const ENEMY_BOARD_SCALE := 0.9 * 1.05
const ACTOR_Y_OFFSET := -11.25 # Previous -3.75, shifted up another 10 native 2K pixels.
const PLAYER_BOARD_VISIBLE_SIZE := Vector2(650, 630)
const PLAYER_BOARD_CENTER_Y_OFFSET := -40.0
var board_presentation: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/battle_board_layout.json"))
var manager: GameManager
var enemy_side: bool = false
var cards: Array[PartyMemberCard] = []
var companion_cards: Array[CompanionCard] = []
var _support_anchor: Control
var bags: Array[InventoryView] = []
var combat_status: RichTextLabel
const StatusFeedback := preload("res://scripts/ui/status_icon_feedback.gd")
var status_feedback: StatusFeedback
var status_icons: BattleStatusIcons
var preview_all_status_icons := false
var members: Array:
	get:
		return manager.enemies if enemy_side else manager.party

func configure(game: GameManager, is_enemy: bool) -> void:
	manager = game
	enemy_side = is_enemy
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 8)
	manager.battle_restarted.connect(rebuild)
	manager.battle_started.connect(_on_battle_started)
	if not enemy_side:
		manager.companions_changed.connect(_sync_supports)
		manager.inventory_changed.connect(_refresh_armor)
	rebuild()

func _refresh_armor() -> void:
	var member: PartyMemberState = members[0]
	cards[0].armor_badge.update_type(member.armor_type,member.inventory,manager.registry)

func _on_battle_started() -> void:
	_refresh_armor()
	if not enemy_side: cards[0].armor_badge.pulse()

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	cards.clear()
	bags.clear()
	companion_cards.clear()
	var actor_row := HBoxContainer.new()
	actor_row.custom_minimum_size.y = 340
	actor_row.alignment = BoxContainer.ALIGNMENT_CENTER
	actor_row.add_theme_constant_override("separation", 18)
	var roster: Array = manager.enemy_companions if enemy_side else manager.companions
	var actor_margin := MarginContainer.new()
	# Solo status group and board share this panel's horizontal center.
	add_child(actor_margin)
	actor_margin.add_child(actor_row)
	if roster.any(func(member): return member.definition.get("role") != "companion"):
		var supports := VBoxContainer.new()
		supports.alignment = BoxContainer.ALIGNMENT_CENTER
		supports.add_theme_constant_override("separation", 18)
		actor_row.add_child(supports)
		for index in roster.size():
			if roster[index].definition.get("role") == "companion": continue
			var companion := CompanionCard.new()
			supports.add_child(companion)
			companion.configure(manager, roster[index], 1 if enemy_side else 0, index)
			companion_cards.append(companion)
	var main_column := VBoxContainer.new()
	main_column.custom_minimum_size.x = PartyMemberCard.BASE_SIZE.x
	main_column.alignment = BoxContainer.ALIGNMENT_CENTER
	main_column.add_theme_constant_override("separation", 4)
	actor_row.add_child(main_column)
	var card := PartyMemberCard.new()
	card.enemy_side = enemy_side
	card.battle = manager.simulation
	# Plaques and the unscaled portrait geometry share the existing enemy baseline.
	# Resource bars keep their fixed origin independently of portrait geometry.
	card.portrait_vertical_offset = 236.0 * (0.076470588 + 0.847058824) - 7.0 - 200.0
	var actor_slot := Control.new()
	actor_slot.custom_minimum_size = PartyMemberCard.BASE_SIZE
	main_column.add_child(actor_slot)
	actor_slot.add_child(card)
	card.position.y = ACTOR_Y_OFFSET
	var frame := {} if enemy_side else {"player_level_frame": true}
	card.configure(0, members[0], frame)
	card.set_primary(true)
	cards.append(card)
	if not enemy_side:
		_support_anchor = actor_slot
		_sync_supports()
	card.add_portrait_badges(members[0], T01CombatRules.rank(manager.party[0]))
	_refresh_armor()
	status_icons = BattleStatusIcons.new()
	if enemy_side: status_icons.layout_direction = Control.LAYOUT_DIRECTION_RTL
	status_icons.manager = manager
	status_icons.show_all_for_testing = preview_all_status_icons
	# Reserve height only: a wider icon row must not widen the resource bars.
	var status_slot := Control.new()
	status_slot.name = "StatusIconsOverflow"
	# A densely populated fifth row can overlap the decorated top edge of the board.
	status_slot.z_index = 1
	status_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.resources.add_child(status_slot)
	status_slot.add_child(status_icons)
	status_icons.minimum_size_changed.connect(_layout_status_icons)
	status_icons.visibility_changed.connect(_layout_status_icons)
	status_icons.configure()
	# Keep only readouts in front of flying recovery icons.
	for label in card.stat_values.values(): label.z_index = 4
	for row in [card.armor_status, card.barrier_status]:
		for label in [row.current_label, row.slash_label, row.maximum_label]: label.z_index = 4
	for word in status_icons.counts:
		status_icons.counts[word].z_index = 4
		var backing: Panel = status_icons.slots[word].badge_backing
		if backing != null: backing.z_index = 4
	status_icons.refresh(members[0])
	status_feedback = StatusFeedback.new()
	card.add_child(status_feedback)
	status_feedback.attach(status_icons)
	_layout_status_icons()
	combat_status = RichTextLabel.new()
	combat_status.name = "CombatStatus"
	combat_status.custom_minimum_size = Vector2(0, 80)
	combat_status.add_theme_font_size_override("normal_font_size", 15)
	combat_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.resources.add_child(combat_status)
	var status_space := Control.new()
	status_space.custom_minimum_size.y = 80
	status_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_column.add_child(status_space)
	var inventory_row := Control.new()
	inventory_row.name = "BattleBoardStage"
	inventory_row.custom_minimum_size.y = BAG_SIDE if enemy_side else BAG_SIDE * 1.04
	add_child(inventory_row)
	var bag := InventoryView.new()
	bag.display_side = BAG_SIDE * ENEMY_BOARD_SCALE if enemy_side else 1.0
	inventory_row.add_child(bag)
	bag.bind_game(manager, 0, enemy_side)
	if enemy_side:
		# Anchors preserve the exact center with a fractional display size;
		# CenterContainer rounds its child position to whole design pixels.
		bag.set_anchors_preset(Control.PRESET_CENTER)
		bag.offset_left = -bag.display_side * 0.5
		bag.offset_top = -bag.display_side * 0.5
		bag.offset_right = bag.display_side * 0.5
		bag.offset_bottom = bag.display_side * 0.5
	bags.append(bag)
	if not enemy_side:
		bag.input_art_bounds_only = true
		bag.custom_minimum_size = Vector2.ZERO
		inventory_row.resized.connect(_layout_player_board.bind(inventory_row, bag))
		bag.board_layout_changed.connect(_layout_player_board.bind(inventory_row, bag))
		_layout_player_board.call_deferred(inventory_row, bag)

func _sync_supports() -> void:
	# Overflow to the left without widening the centered leader/resource column.
	for old in companion_cards.duplicate():
		if old.get_parent() == _support_anchor:
			companion_cards.erase(old)
			_support_anchor.remove_child(old)
			old.queue_free()
	for index in manager.companions.size():
		var member := manager.companions[index]
		if member.definition.get("role") != "companion": continue
		var view := CompanionCard.new()
		_support_anchor.add_child(view)
		view.configure(manager, member, 0, index)
		view.position = Vector2(-191, ACTOR_Y_OFFSET + 44 + index * 145)
		companion_cards.append(view)

func show_companion_replay(enabled: bool, mode: String) -> void:
	for view in companion_cards:
		view.show_replay(manager.simulation.replay if enabled else null, mode)
		if view.get_parent() == _support_anchor and companion_cards.size() > 1:
			var index := manager.companions.find(view.companion)
			view.position.y = ACTOR_Y_OFFSET + (18 + index * 182 if enabled else 44 + index * 145)

func _layout_player_board(stage: Control, bag: InventoryView) -> void:
	if not is_instance_valid(bag) or bag.board_texture == null: return
	# Fit real visible artwork, not transparent source-canvas padding. Keep the
	# shared BoardLayout mapping for art, occupied cells, items and cooldowns.
	var visible := Rect2(MapItemArtwork.TextureMetrics.inspect(bag.board_texture).visible_rect)
	var target := Vector2(minf(PLAYER_BOARD_VISIBLE_SIZE.x, stage.size.x), PLAYER_BOARD_VISIBLE_SIZE.y)
	var factor := minf(target.x / visible.size.x, target.y / visible.size.y)
	var presentation: Dictionary = board_presentation.get(bag.board_layout.id, {})
	factor *= float(presentation.get("scale", 1.0))
	var side := factor * maxf(bag.board_layout.source_size.x, bag.board_layout.source_size.y) / bag.board_layout.display_scale
	bag.size = Vector2.ONE * side
	var center := Vector2(stage.size.x * 0.5, stage.size.y * 0.5 + PLAYER_BOARD_CENTER_Y_OFFSET)
	# Design units: -7.5 means ten screen pixels at native 2560x1440.
	center.y += float(presentation.get("center_y_offset", 0.0))
	bag.position = center - bag.board_layout.source_to_view(visible.get_center(), bag.size)

func _layout_status_icons() -> void:
	var slot := status_icons.get_parent() as Control
	slot.visible = status_icons.visible
	var extent := status_icons.get_combined_minimum_size()
	status_icons.size = extent
	if enemy_side:
		# Keep the RTL grid's leading edge at the icon column as rows grow or shrink.
		status_icons.offset_left = 0
		status_icons.offset_right = extent.x
	slot.custom_minimum_size.y = extent.y

func _process(_delta: float) -> void:
	for index in cards.size():
		cards[index].refresh(members[index])
	if combat_status != null and not members.is_empty():
		var member: PartyMemberState = members[0]
		status_icons.refresh(member)
		status_feedback.advance(_delta)
		var parts: PackedStringArray = []
		var now: int = manager.simulation.state.time_usec
		if manager.simulation.timeline != null:
			for control: Dictionary in manager.simulation.timeline.controls.values():
				if control.member == member and control.kind not in ["freeze", "root"] and control.until > now:
					parts.append("%s %.1fs" % [CombatTimeline.CONTROL_NAMES[control.kind],(control.until-now)/1000000.0])
		for effect_id: String in member.temporary_effects:
			var effect: Dictionary = member.temporary_effects[effect_id]
			if TalismanRules.active(effect,now):
				var status_text := "%s %d次" % [effect.name, effect.charges] if effect.get("charges", 0) > 0 else "%s %.1fs" % [effect.name, (effect.until - now) / 1000000.0]
				if effect.get("charges", 0) > 0 and int(effect.get("until", 0)) > now:
					status_text = "%s %d次 %.1fs" % [effect.name, effect.charges, (effect.until - now) / 1000000.0]
				parts.append(status_text)
				continue
			if effect_id in ["weakness", "toxin_immunity"]: continue
			if member.temporary_effects[effect_id].until > now:
				var item := manager.registry.get_item(effect_id)
				parts.append("%s %.1fs" % [item.display_name if item != null else {"toxin_immunity":"毒蚀免疫","wind_accuracy":"乘风留影"}.get(effect_id,effect_id), (member.temporary_effects[effect_id].until - now) / 1000000.0])
		combat_status.text = " · ".join(parts)
		combat_status.visible = not parts.is_empty()
