class_name BattleStatusTooltip
extends PanelContainer

const WIDTH := 440.0
const SpecialStatuses = preload("res://scripts/presentation/battle_special_status_view.gd")
var word: String
var member: PartyMemberState
var manager: GameManager
var _current: Label
var _timing: Label
var _sources: Label
var _capacity: Label

func configure(status: String, actor: PartyMemberState, game: GameManager) -> void:
	word = status
	member = actor
	manager = game
	name = "BattleStatusTooltip"
	custom_minimum_size.x = WIDTH
	ItemTooltip._ensure_fonts()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0b101b",0.98)
	style.border_color = Color("b59c60")
	style.set_border_width_all(1)
	style.set_corner_radius_all(18)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",13)
	add_child(column)
	var special: Dictionary = SpecialStatuses.definitions().get(word, {})
	var buff: bool = special.get("kind", ItemTooltip.status_keyword_kinds().get(word)) == "buff"
	var title := _label(column,word + (" · 增益" if buff else " · 减益"),28)
	title.add_theme_color_override("font_color",Color(ItemTooltip.status_keyword_colors()[special.get("color_from", word)]))
	title.add_theme_font_override("font",ItemTooltip._term_font)
	var effect: String = special.get("description", ItemTooltip.status_keyword_meanings().get(word, ""))
	for active: Dictionary in member.temporary_effects.values():
		if active.get("name","") == word and not str(active.get("effect_description","")).is_empty():
			effect = active.effect_description
			if int(active.get("enhancement_level",0)) > 0: effect += "\n强化阶段：%d。" % int(active.enhancement_level)
			break
	if word == "毒蚀": effect = "首次1秒后开始，每秒按当前层数直接扣气血，绕过盾甲，每次减少1层。"
	if word == "雷蕴": effect += "\n雷盾：按60%吸收伤害，每层破裂向敌方施加1秒麻痹；优先于灵盾。"
	_label(column,effect,23)
	_line(column)
	var totals := HBoxContainer.new()
	column.add_child(totals)
	var caption := _label(totals,"当前状态" if not special.is_empty() else "当前 / 上限",22)
	caption.custom_minimum_size.x = 0
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	_current = _label(totals,"",22)
	_current.custom_minimum_size.x = 0
	_current.autowrap_mode = TextServer.AUTOWRAP_OFF
	_current.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_current.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_timing = _label(column,"",20)
	_line(column)
	_label(column,"状态来源",22).add_theme_color_override("font_color",Color("f9f8c8"))
	_sources = _label(column,"",21)
	var capacity_title := _label(column,"上限来源",22)
	capacity_title.add_theme_color_override("font_color",Color("f9f8c8"))
	_capacity = _label(column,"",21)
	capacity_title.visible = special.is_empty()
	_capacity.visible = special.is_empty()
	_refresh()
	_ignore(self)

func _label(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = WIDTH - 44
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font",ItemTooltip._body_font)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color("e6e2cf"))
	parent.add_child(label)
	return label

func _line(parent: Node) -> void:
	var line := HSeparator.new()
	var style := StyleBoxLine.new()
	style.color = Color("b59c60",0.4)
	style.thickness = 1
	line.add_theme_stylebox_override("separator",style)
	parent.add_child(line)

func _actor(id: String) -> PartyMemberState:
	if member != null and member.id == id: return member
	if is_instance_valid(manager):
		for team: Array in [manager.party,manager.enemies]:
			for actor: PartyMemberState in team:
				if actor.id == id: return actor
	return null

func _actor_name(actor: PartyMemberState) -> String:
	return str(actor.definition.get("name",actor.id))

func _capacity_text(actor: PartyMemberState) -> String:
	var source := str(actor.cultivation.get("name","境界"))
	if actor.definition.has("status_capacity"):
		source = "角色配置"
	elif actor.definition.has("cultivation_layer") and T01CombatRules.rank(actor) > 0:
		source += "第%d层" % int(actor.definition.cultivation_layer)
	var text := "%s · %s：%d层" % [_actor_name(actor),source,T01CombatRules.capacity(actor)]
	var bonus := actor.board.status_capacity_bonus(word) if actor.board != null else 0
	if bonus > 0:
		text += "\n%s：+%d层上限" % [actor.board.display_name, bonus]
	for item: Dictionary in T01CombatRules.item_capacity_sources(actor, word):
		text += "\n%s：+%d层上限" % [item.name, item.value]
	return text

func _refresh() -> void:
	if member == null: return
	if SpecialStatuses.definitions().has(word):
		_refresh_special()
		return
	var count := T01CombatRules.layers(member,word)
	if word == "毒蚀" and count == 0: count = member.toxin_stacks
	var pool: Dictionary = member.combat_statuses.get(word,{})
	var sources := {}
	for batch: Dictionary in pool.get("batches",[]):
		var id := str(batch.get("source",pool.get("source_id","")))
		sources[id] = int(sources.get(id,0)) + int(batch.count)
	var source_lines: PackedStringArray = []
	for id: String in sources:
		var actor := _actor(id)
		source_lines.append("%s：%d层" % [_actor_name(actor) if actor != null else "来源未记录",sources[id]])
	_sources.text = "\n".join(source_lines) if not source_lines.is_empty() else ("当前未生效" if count == 0 else "来源未记录")
	var buff: bool = ItemTooltip.status_keyword_kinds().get(word) == "buff"
	var cap_owner := member if buff else _actor(str(pool.get("source_id","")))
	_current.text = "%d / %s" % [count,str(T01CombatRules.capacity(cap_owner, word)) if cap_owner != null else "—"]
	_capacity.text = _capacity_text(cap_owner) if cap_owner != null else "由实际施加者的状态容量决定"
	if not buff and cap_owner != null:
		_capacity.text += "\n层数上限取决于施加者的状态容量。"
	var now := manager.simulation.state.time_usec if is_instance_valid(manager) else 0
	var next := int(pool.get("next",0))
	var expires := int(pool.get("expires",0))
	var timing: PackedStringArray = []
	if next > now and (expires == 0 or next < expires) and word in ["生机","毒蚀","润脉","枯脉","流血","灼烧","重伤","破甲","驱散"]:
		timing.append("下次结算：%.1f秒后" % ((next-now)/1000000.0))
	if expires > now: timing.append("剩余时间：%.1f秒" % ((expires-now)/1000000.0))
	_timing.text = "\n".join(timing)
	_timing.visible = not _timing.text.is_empty()

func _refresh_special() -> void:
	var simulation: BattleSimulation = manager.simulation if is_instance_valid(manager) else null
	var active: Dictionary = SpecialStatuses.snapshot(member, simulation).get(word, {})
	_current.text = active.get("current", "当前未生效")
	var names: Array[String] = []
	for id: String in active.get("sources", []):
		var actor := _actor(id)
		if actor != null and _actor_name(actor) not in names: names.append(_actor_name(actor))
	_sources.text = "、".join(names) if not names.is_empty() else ("当前未生效" if active.is_empty() else "来源未记录")
	var now: int = simulation.state.time_usec if simulation != null else 0
	var until: int = active.get("until", 0)
	_timing.text = "剩余时间：%.1f秒" % ((until - now) / 1000000.0) if until > now else ""
	_timing.visible = not _timing.text.is_empty()

func _process(_delta: float) -> void:
	_refresh()

func _ignore(node: Node) -> void:
	if node is Control: node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children(): _ignore(child)
