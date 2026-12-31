class_name ItemTooltip
extends PanelContainer

signal technique_requested(book_id: String)
signal admission_requested(book_id: String)
var details_button: TextureButton
var admission_button: TextureButton
var effect_content_builder: Callable
var inventory_readout := false
static var _quantity_pattern: RegEx

const UI_SCALE := 4.0 / 3.0
const WIDTH := 720.0
const RESOURCES := {"hp": "气血", "stamina": "体力", "spirit": "灵力"}
const RESOURCE_STYLES := {
	"气血": {"color": "bf5d6d", "icon": "res://assets/UI-player-status-health.webp"},
	"体力": {"color": "a3db7a", "icon": "res://assets/UI-player-status-stamina.webp"},
	"灵力": {"color": "77adef", "icon": "res://assets/UI-player-status-spirit.webp"},
}
const DEFENSE_ICONS := {
	"护甲": "res://assets/UI-player-status-armor.webp",
	"护盾": "res://assets/UI-player-status-sheild.webp",
}
const KEY_COLOR := "a3f3cd"
const HARD_BREAK_GAP := 11
const STATUS_KEYWORDS_PATH := "res://data/ui/combat_status_keywords.json"
const GENERAL_KEYWORDS_PATH := "res://data/ui/tooltip_keywords.json"
const FUNCTIONAL_DESCRIPTIONS_PATH := "res://data/equipment/functional_descriptions.json"
static var _functional_descriptions: Dictionary = {}
const GLOSSARY_EXCLUDED := ["斩击", "穿刺", "钝击", "法术型", "命中", "轻甲", "重甲", "无甲", "灵甲"]
static var _tooltip_theme: Theme
static var _keyword_theme: Theme
static var _body_font: SystemFont
static var _flavor_font: SystemFont
static var _term_font: SystemFont
static var _bold_term_font: FontVariation
static var _status_keyword_definitions: Array = []
static var _status_keywords_loaded := false
static var _general_keyword_definitions: Array = []
static var _heading_keywords: Dictionary = {}
static var _attribute_colors: Dictionary = {}
static var _resource_regions: Dictionary = {}
static var _practice_display: Dictionary = {}
const ITEM_TITLE_COLOR := Color("f9f8c8")
const CLASSIFICATION_COLOR := Color("a7b8c5")
const SUMMARY_BACKGROUND := Color("0b101b", 0.98)
var description: String = ""
var active_keyword := ""
var _hover_meanings: Dictionary = {}
var _keyword_inset: MarginContainer
var _keyword_row: RichTextLabel
var _spell_item: ItemData
var _spell_knowledge: CultivationKnowledge
var _spell_context: Dictionary = {}
var _spell_identified := true

func _refresh_spell() -> void:
	if _spell_item == null or _spell_knowledge == null: return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_keyword_inset = null
	_keyword_row = null
	active_keyword = ""
	_spell_context.merge(CultivationDescription.tooltip_context(_spell_knowledge, _spell_item.id, _spell_item), true)
	configure(_spell_item, _spell_context, -1, 0, _spell_identified)

static func _px(design_pixels: float) -> int:
	# Native 1440p geometry and integer font sizes, with no scaled tooltip texture.
	return roundi(design_pixels * UI_SCALE)

static func _ensure_fonts() -> void:
	var fonts := preload("res://scripts/ui/ui_fonts.gd")
	if _body_font == null:
		_body_font = fonts.sans()
	if _term_font == null:
		_term_font = fonts.simsun()
	if _flavor_font == null:
		_flavor_font = fonts.kaiti()
	if _bold_term_font == null:
		_bold_term_font = fonts.bold(_term_font, 0.8)

static func summary_body_font() -> Font:
	_ensure_fonts()
	return _body_font

static func summary_title_font() -> Font:
	_ensure_fonts()
	return _bold_term_font

static func summary_name(value: String, category: String) -> String:
	# SimSun's middle dot already has one CJK character advance. Extra spaces
	# doubled the separator compared with the card's sans-serif name rendering.
	return value.replace(" · ","·") if category == "board" else value

static func style_item_title(label: Label, font_size: int) -> void:
	label.add_theme_font_override("font", summary_title_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ITEM_TITLE_COLOR)

static func _ensure_status_keywords() -> void:
	if _status_keywords_loaded:
		return
	_status_keywords_loaded = true
	var categories: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/technique_categories.json"))
	for category: Dictionary in categories:
		_attribute_colors[category.label] = category.get("text_color", category.color)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STATUS_KEYWORDS_PATH))
	if parsed is Array:
		_status_keyword_definitions = parsed
	var general: Variant = JSON.parse_string(FileAccess.get_file_as_string(GENERAL_KEYWORDS_PATH))
	if general is Array:
		_general_keyword_definitions = general
		for definition: Dictionary in _general_keyword_definitions:
			if definition.get("heading_only", false):
				_heading_keywords[definition.name] = ""

static func status_keyword_definitions() -> Array:
	_ensure_status_keywords()
	return _status_keyword_definitions.duplicate()

static func status_keyword_meanings() -> Dictionary:
	_ensure_status_keywords()
	var result := {}
	for definition: Dictionary in _status_keyword_definitions:
		result[String(definition.name)] = String(definition.description)
	return result

static func status_keyword_kinds() -> Dictionary:
	_ensure_status_keywords()
	var result := {}
	for definition: Dictionary in _status_keyword_definitions:
		result[String(definition.name)] = String(definition.kind)
	return result

static func status_keyword_icons() -> Dictionary:
	_ensure_status_keywords()
	var result := {}
	for definition: Dictionary in _status_keyword_definitions:
		result[String(definition.name)] = String(definition.icon)
	return result

static func status_keyword_colors() -> Dictionary:
	_ensure_status_keywords()
	var result := {}
	for definition: Dictionary in _status_keyword_definitions:
		result[String(definition.name)] = String(definition.color)
	return result

static func _keyword_color(word: String) -> String:
	if RESOURCE_STYLES.has(word):
		return RESOURCE_STYLES[word].color
	if EffectSystem.ARMOR_MULTIPLIERS.has(word):
		return "ffffff"
	_ensure_status_keywords()
	for definition: Dictionary in _general_keyword_definitions:
		if definition.name == word:
			return definition.color
	return String(status_keyword_colors().get(word, KEY_COLOR))

static func _status_meanings_in(text: String) -> Dictionary:
	var result := {}
	var meanings := status_keyword_meanings()
	for word: String in meanings:
		if text.contains(word):
			result[word] = meanings[word]
	return result

static func general_keyword_meanings() -> Dictionary:
	_ensure_status_keywords()
	var result := {
		"轻甲": "护甲类型，护甲耗尽后仍保留。",
		"护甲": "优先抵扣伤害，抵扣后消耗。",
	}
	for attack_type: String in EffectSystem.ARMOR_MULTIPLIERS:
		result[attack_type] = EffectSystem.damage_type_meaning(attack_type)
	for definition: Dictionary in _general_keyword_definitions:
		if definition.has("description"):
			result[definition.name] = definition.description
	return result

static func highlighted_keywords() -> Dictionary:
	var result := general_keyword_meanings()
	result.merge(status_keyword_meanings())
	# Visual terms without descriptions do not create empty glossary entries.
	for definition: Dictionary in _general_keyword_definitions:
		if not definition.has("description"):
			result[definition.name] = ""
	for word: String in RESOURCES.values():
		result[word] = ""
	return result

static func chip(text: String, color := Color("a7b8c5"), ui_scale: float = 1.0) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", roundi(14 * ui_scale))
	label.add_theme_color_override("font_color", color)
	var box := _box(Color("1b242f"), Color(color, 0.35), roundi(4 * ui_scale), roundi(7 * ui_scale))
	# Center the visible CJK strokes, compensating for the font's baseline space.
	var optical_offset := ceili(ui_scale)
	box.content_margin_top = roundi(3 * ui_scale) - optical_offset
	box.content_margin_bottom = roundi(3 * ui_scale) + optical_offset
	label.add_theme_stylebox_override("normal", box)
	return label

static func _box(fill: Color, border: Color, radius: int, padding: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	for edge in ["left", "right", "top", "bottom"]:
		box.set("content_margin_" + edge, padding)
	return box

static func classification_caption(value: String) -> String:
	if value == "任务": return "关键"
	if value == "任务物品": return "关键物品"
	return "护"+value.trim_prefix("护具·") if value.begins_with("护具·") else value

static func classification_tags(item: ItemData, vertical_book := false, owner_armor_type := "") -> Array:
	if item.category == "book" and not item.combat.get("description", "").is_empty():
		return item.tags.map(func(tag): return classification_caption(str(tag)))
	var tags := [{"book":"功法书","spell":"法术","plant":"草木","beast":"兽材","mineral":"矿石","board":"阵盘","food":"食物","key":"关键物品","misc":"杂物","pill_recipe":"丹方"}.get(item.category,StoragePanel.CATEGORIES.get(item.category,item.category))]
	if item.category in ["pill","pill_recipe"]:
		var function: String = preload("res://scripts/map/map_alchemy.gd").FUNCTIONS.get(item.combat.get("pill_function",""),"")
		if not function.is_empty(): tags.append(function)
	if item.category == "spell": tags = item.tags.duplicate()
	if item.category == "board": tags = []
	if item.category == "item" and "器官" in item.tags: tags[0] = "器官"
	for tag: String in item.tags:
		if not tag.is_empty() and tag not in tags and tag not in ["斩击", "穿刺", "钝击", "weapon", "armor", "pill", "item", "hp", "stamina", "spirit"]:
			tags.append(tag)
	if item.category == "weapon":
		for tag: String in item.tags:
			if tag in ["斩击", "穿刺", "钝击"]:
				tags.append(tag)
				break
	if not item.armor_type.is_empty():
		tags.append(item.armor_type)
	elif "器官" in item.tags and (item.armor_capacity > 0 or item.barrier_capacity > 0) and not owner_armor_type.is_empty():
		tags.append(owner_armor_type)
	if "器官" in item.tags or item.category == "weapon":
		for effect: Dictionary in item.effects:
			if effect.get("effect", "") != "damage": continue
			var kind: String = effect.get("damage_type", "")
			if not kind.is_empty() and kind not in tags: tags.append(kind)
	# A dropped material describes crafting stock, never its source's combat role.
	if item.category in ["plant", "beast", "mineral", "exotic", "material"]:
		tags = tags.filter(func(tag): return tag not in ["无甲", "轻甲", "重甲", "灵甲"] and not EffectSystem.ARMOR_MULTIPLIERS.has(tag))
	var footprint := Vector2i(1,2) if vertical_book else item.grid_size
	if item.category in InventoryState.EQUIPPABLE_CATEGORIES:
		tags.append("占格 %d×%d" % [footprint.x, footprint.y])
	var enhancement := int(item.combat.get("enhancement_level", 0))
	if enhancement in [1, 2]: tags.append("强化一次" if enhancement == 1 else "强化二次")
	return tags.map(func(tag): return classification_caption(str(tag)))

static func _attachment_name(element: String) -> String:
	return preload("res://scripts/ui/consumable_description.gd").ELEMENTS.get(element.trim_prefix("base.element."), "灵")

static func attachment_label(element: String) -> String:
	return "余火" if element == "base.element.fire" else "附" + _attachment_name(element)

static func effect_text(item: ItemData) -> String:
	if item.category == "pill_recipe": return item.combat.get("description","")
	if item.category in ["pill", "throwable"] and item.rule_version == 1:
		return preload("res://scripts/ui/consumable_description.gd").describe(item)
	if _functional_descriptions.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FUNCTIONAL_DESCRIPTIONS_PATH))
		if parsed is Dictionary:
			_functional_descriptions = parsed.get("items", {})
	var versions: Dictionary = _functional_descriptions.get(item.id, {})
	var stage := str(int(item.combat.get("enhancement_level", 0)))
	if versions.has(stage): return str(versions[stage])
	if item.combat.get("authored_description",false): return item.combat.get("description","")
	if item.category in ["plant", "mineral", "food", "key", "misc"]: return item.combat.get("description", "")
	if item.category == "board" or item.training: return item.combat.get("description", "")
	if item.category == "beast": return item.combat.get("description", "兽材，仅作材料，不能放入战斗阵盘。")
	if item.category == "book":
		return item.combat.description if item.combat.has("description") else CultivationDescription.book(item.combat)
	if item.category == "spell": return CultivationDescription.spell(item.combat)
	var lines: PackedStringArray = []
	if item.combat.get("drop_only", false): return "仅作掉落材料，不发动招式。"
	if item.combat.has("action_name"): lines.append("招式：" + item.combat.action_name + "。")
	for resource: String in item.combat.get("resource_bonuses", {}):
		lines.append("上阵增加%d点%s上限。" % [item.combat.resource_bonuses[resource], RESOURCES[resource]])
	if item.combat.has("periodic_restore"):
		var periodic: Dictionary = item.combat.periodic_restore
		var restored: PackedStringArray = []
		for resource: String in periodic.resources: restored.append("%d点%s" % [periodic.resources[resource], RESOURCES[resource]])
		lines.append("每%s秒恢复%s，首次恢复在第%s秒。" % [EffectSystem.number_text(periodic.interval), "、".join(restored), EffectSystem.number_text(periodic.interval)])
	if item.combat.has("low_hp_armor"):
		var guard: Dictionary = item.combat.low_hp_armor
		lines.append("受伤后存活且气血不高于%d%%时，立即回复%d点护甲，每场仅一次。" % [roundi(100.0 * guard.numerator / guard.denominator), guard.value])
	if item.combat.has("low_hp_physical_buff"):
		var buff: Dictionary = item.combat.low_hp_physical_buff
		lines.append("气血首次降至%d%%及以下时，物理伤害提高%d%%，持续%s秒，每场仅一次。" % [roundi(100.0 * buff.numerator / buff.denominator), roundi(buff.bonus*100), EffectSystem.number_text(buff.duration)])
	if item.armor_capacity > 0:
		lines.append("上限：护甲+%d。" % item.armor_capacity)
	if item.barrier_capacity > 0:
		lines.append("上限：灵盾+%d。" % item.barrier_capacity)
		var opening := item.organ_opening_barrier()
		if opening > 0:
			lines.append("上阵：开战时提供%s点灵盾。" % EffectSystem.number_text(opening))
	for status: String in item.combat.get("status_capacity_bonuses", {}):
		lines.append("上限：%s施加容量+%d层。" % [status, item.combat.status_capacity_bonuses[status]])
	if item.defense > 0:
		lines.append("基础属性：防御 +%d。" % item.defense)
	var active: PackedStringArray = []
	if item.rule_version == 1 and item.spirit_cost > 0:
		active.append("每次实际发动消耗%s灵力。" % EffectSystem.number_text(item.spirit_cost))
	if item.rule_version == 1 and item.is_consumable():
		lines.append("同一具体物品仅一叠，每叠最多10份。" + ("首瓶开战就绪，条件满足才使用；使用后消耗一瓶并进入CD。" if item.category == "pill" else "首轮从完整CD开始，发动后消耗一件。"))
	for effect: Dictionary in item.effects:
		match effect.effect:
			"delay_cooldown":
				var scope := "攻击器具" if effect.item_scope == "attack_items" else "器具"
				var selection := "最早就绪的1件" if effect.selection == "earliest_ready_one" else "全部"
				if effect.get("gate") == "hit":
					active.append("命中后，使敌方冷却中的%s%s延迟%s秒。" % [selection, scope, EffectSystem.number_text(effect.seconds)])
					continue
				active.append("耗体%s，使敌方%s%s的当前冷却延长%s秒。" % [EffectSystem.number_text(item.stamina_cost), selection, scope, EffectSystem.number_text(effect.seconds)])
			"prime_item_attack":
				if effect.has("attached_element"):
					if effect.attached_element == "base.element.fire":
						active.append("命中后，%s衔火%d秒。下次出手附加%d点火伤，火伤不暴击，落空也消耗余火。" % [effect.target_name, effect.duration, effect.value])
					else:
						active.append("命中后，%s在%s秒内的下一次出手附加%d点%s伤。附伤不暴击，落空也消耗。" % [effect.target_name, EffectSystem.number_text(effect.duration), effect.value, _attachment_name(effect.attached_element)])
					continue
				if effect.get("gate") == "hit":
					active.append("命中后，%s下次出手基础伤害增加%d点。不可叠加，落空也消耗强化。" % [effect.target_name, effect.value])
					continue
				active.append("竖鬃蓄势：耗体%s，使下次%s的基础伤害增加%s，最多保留1次强化。" % [EffectSystem.number_text(item.stamina_cost), effect.target_name, EffectSystem.number_text(effect.value)])
			"apply_status":
				var target := "自身" if effect.target == "self" else "敌方"
				var gate: String = {"always": "发动时", "hit": "命中后", "hp_damage": "实际伤及气血后"}[effect.gate]
				if effect.trigger == "on_attacked":
					lines.insert(0, "冷却：独立9秒准备，合格受击时为自身施加%d层%s；成功施加后重开9秒。" % [effect.value, effect.status])
				else:
					active.append("%s向%s施加%d层%s。" % [gate, target, effect.value, effect.status])
			"restore_instant":
				active.append("立即恢复%d点%s。" % [effect.value, RESOURCES[effect.resource]])
			"barrier":
				active.append(("增加%d普通灵盾，受当前上限限制；满值停用，受攻击减值后重开完整CD。" if item.combat.get("barrier_full_stop", false) else "增加%d普通灵盾，受当前上限限制。") % effect.value)
			"resistance":
				active.append("对应%s直接伤害降低%d%%，持续%s秒；不减少持续跳伤。" % [{"fire":"火", "water":"水", "metal":"金", "wood":"木", "earth":"土"}[String(effect.element).trim_prefix("base.element.")], roundi(effect.value * 100), EffectSystem.number_text(effect.duration)])
			"damage":
				var damage_type: String = effect.get("damage_type", "")
				for tag in item.tags:
					if tag in ["斩击", "穿刺", "钝击"]:
						damage_type = tag
				var cost := "耗费%s点体力，" % EffectSystem.number_text(item.stamina_cost) if item.stamina_cost > 0 else ""
				var combo: Dictionary = item.combat.get("multi_hit", {})
				if combo.is_empty(): active.append("%s对敌方造成%d点%s伤害。" % [cost, effect.value, damage_type])
				elif combo.has("final_element"):
					active.append("%s前%d击各造成%d点%s伤，末击造成%d点%s伤。均为%s伤害，间隔%s秒，逐击判定命中，每轮只扣费一次。" % [
						cost, int(combo.count) - 1, effect.value, _attachment_name(item.element),
						effect.value, _attachment_name(combo.final_element), damage_type, EffectSystem.number_text(combo.interval)])
				elif combo.has("armor_cost"):
					active.append("造成%d点%s伤害。出手时若有至少%d点护甲，消耗%d点护甲，在%s秒后追加%d点伤害，两次独立判定命中。" % [effect.value, damage_type, combo.armor_cost, combo.armor_cost, EffectSystem.number_text(combo.interval), combo.followup_value])
				else: active.append("%s连续攻击%d次，每次%d点%s伤害，间隔%s秒；每轮仅扣费一次。" % [cost, combo.count, effect.value, damage_type, EffectSystem.number_text(combo.interval)])
			"restore_armor":
				active.append("回复%d点护甲。" % effect.value)
			"apply_toxin":
				active.append("对敌方施加%d层毒蚀。" % effect.value)
			"restore_capped":
				var resource_name: String = RESOURCES[effect.resource]
				var limit := "最多恢复至上限"
				if effect.cap_numerator != effect.cap_denominator:
					limit += "的%d/%d" % [effect.cap_numerator, effect.cap_denominator]
				active.append("恢复%d点%s，%s。" % [effect.value, resource_name, limit])
			"restore_ticks":
				active.append(("使用后消耗一瓶。\n" if item.rule_version == 0 else "") + "持续：每%s秒恢复%d点%s，共%d次，总计%d点。" % [String.num(float(effect.interval), 2), effect.value, RESOURCES[effect.resource], effect.ticks, effect.value * effect.ticks])
			"cleanse_toxin":
				active.append(("使用后消耗一瓶，" if item.rule_version == 0 else "") + "清除当前毒蚀，%s秒内免除毒蚀效果。" % String.num(float(effect.duration), 2))
			"cleanse_status":
				active.append("清除自身最多%d层%s。" % [effect.value,effect.status])
			"restore_over_time":
				active.append("使用药瓶，在%d秒内恢复%d点%s；每瓶可使用%d次，用完后消耗。" % [effect.duration, effect.value, RESOURCES[effect.resource], item.uses_per_unit])
			"defense":
				lines.append("进场时增加 %d 防御，卸下后移除。" % effect.value)
			"counter_damage":
				lines.append("受到普通攻击后反击 %d 点伤害，无视防御；反击不引发反击。" % effect.value)
	if not active.is_empty():
		lines.insert(0, "冷却：%s秒，%s" % [EffectSystem.number_text(item.cooldown_usec / 1_000_000.0), "\n".join(active)])
	if item.combat.has("resource_threshold"):
		var threshold: Dictionary = item.combat.resource_threshold
		lines.insert(0, "%s不高于上限的%d/%d时启动；启动后每%s秒恢复，超过阈值停用，不耗体。" % [RESOURCES[threshold.resource], threshold.numerator, threshold.denominator, EffectSystem.number_text(item.cooldown_usec / 1000000.0)])
	if item.combat.has("activation_threshold"):
		var threshold: Dictionary = item.combat.activation_threshold
		lines.append("冷却完成后，%s不高于%s上限的%d/%d才发动；否则保持就绪。" % [RESOURCES[threshold.resource],RESOURCES[threshold.resource],threshold.numerator,threshold.denominator])
	if item.combat.has("requires_status"): lines.append("自身有%s时才可使用。" % item.combat.requires_status)
	if item.combat.get("default_manual",false): lines.append("默认手动使用，可主动开启自动。")
	if item.combat.has("battle_use_limit"): lines.append("每场最多发动%d次。" % item.combat.battle_use_limit)
	if item.combat.get("requires_missing_armor", false): lines.append("护甲未满时才发动并扣费。")
	if not String(item.combat.get("equipment_note", "")).is_empty():
		lines.append(item.combat.equipment_note)
	if lines.is_empty():
		lines.append("暂无战斗效果。")
	return "\n".join(lines)

static func keyword_meanings(item: ItemData, displayed_description: String = "") -> Dictionary:
	var meanings := {}
	var text := effect_text(item) if displayed_description.is_empty() else displayed_description
	for tag in item.tags:
		if EffectSystem.ARMOR_MULTIPLIERS.has(tag):
			meanings[tag] = EffectSystem.damage_type_meaning(tag)
	if item.armor_capacity > 0:
		meanings["护甲"] = "优先抵扣伤害，抵扣后消耗。"
	for effect: Dictionary in item.effects:
		match effect.effect:
			"restore_armor":
				meanings["护甲"] = "优先抵扣伤害，抵扣后消耗。"
			"restore_ticks", "restore_over_time":
				meanings["持续"] = general_keyword_meanings()["持续"]
	var general := general_keyword_meanings()
	for word: String in general:
		if word == "消耗" and item.category != "weapon": continue
		if _heading_keywords.has(word) and not ("\n" + text).contains("\n" + word + "："): continue
		if text.contains(word):
			meanings[word] = general[word]
	if meanings.has("上阵") and item.organ_opening_barrier() > 0:
		meanings["上阵"] = "灵甲敌人开战时获得一次完整的周期灵盾，每战一次，不影响正常冷却。"
	elif meanings.has("上阵") and item.combat.get("entry_from_capacity", false):
		meanings["上阵"] = "开战或战内首次放入阵盘时，按本件护甲上限提供护甲，每件每战一次。搭配加成只影响后续回复。"
	elif meanings.has("上阵") and item.combat.get("equipment_rules", {}).get("op") == "opening_armor":
		meanings["上阵"] = "开战时，每面盾分别提供护甲，合计不超过护甲上限。"
	if meanings.has("套装") and item.combat.get("lineage") == "base.lineage.travel":
		meanings["套装"] = "任选两种不同的同品级皮件，分别与皮护甲上下或左右相邻。重复部位只算一件，强化次数可以不同。"
	var status_meanings := _status_meanings_in(text)
	for word: String in status_meanings:
		meanings[word] = status_meanings[word]
	# Include only explicitly linked explanations, without recursive glossary expansion.
	for definition: Dictionary in _status_keyword_definitions:
		if meanings.has(definition.name):
			for related: String in definition.get("related_keywords", []):
				if general.has(related):
					meanings[related] = general[related]
	for word: String in GLOSSARY_EXCLUDED:
		meanings.erase(word)
	return meanings

static func _resource_image(word: String, font_size: int) -> String:
	var icon_path: String = DEFENSE_ICONS[word] if DEFENSE_ICONS.has(word) else RESOURCE_STYLES[word].icon
	if not _resource_regions.has(word):
		var texture := load(icon_path) as Texture2D
		var used := texture.get_image().get_used_rect()
		# Fit the visible artwork in a font-sized square without distorting it.
		var side := maxi(used.size.x, used.size.y)
		_resource_regions[word] = Rect2i(used.position + (used.size - Vector2i(side, side)) / 2, Vector2i(side, side))
	var region: Rect2i = _resource_regions[word]
	return "[img width=%d height=%d region=%d,%d,%d,%d]%s[/img]" % [font_size, font_size, region.position.x, region.position.y, region.size.x, region.size.y, icon_path]

static func _colored(text: String, words: Dictionary, font_size: int = 23, hover_words: Dictionary = {}, highlight_quantities := false) -> String:
	# Longest first avoids nested tags when registered terms overlap.
	var keys: Array[String] = []
	for candidate: String in words:
		if candidate.ends_with("上限") or candidate in ["毒蚀免疫", "命中"]:
			continue
		keys.append(candidate)
	# Inline artwork does not add glossary entries or change the word's styling.
	for word: String in DEFENSE_ICONS:
		if word not in keys:
			keys.append(word)
	keys.sort_custom(func(a: String, b: String): return a.length() > b.length())
	var result := ""
	var quantities := {}
	if highlight_quantities:
		if _quantity_pattern == null:
			_quantity_pattern = RegEx.create_from_string(r"[+-]?[0-9]+(?:\.[0-9]+)?(?:[/／][0-9]+)?[%％]?")
		for part in _quantity_pattern.search_all(text):
			quantities[part.get_start()] = part.get_string()
	var cursor := 0
	while cursor < text.length():
		# Only the element in 金属性 etc. uses the technique tab's text color.
		if _attribute_colors.has(text[cursor]) and text.substr(cursor + 1, 2) == "属性":
			result += "[b][color=#%s]%s[/color][/b]" % [_attribute_colors[text[cursor]], text[cursor]]
			cursor += 1
			continue
		if quantities.has(cursor):
			var quantity: String = quantities[cursor]
			result += "[color=#ffffff]%s[/color]" % quantity
			cursor += quantity.length()
			continue
		var matched := false
		for word: String in keys:
			if text.substr(cursor, word.length()) == word:
				# Keep set member names intact and mark only the actual grants in a bonus.
				var icon_word := word
				if word in ["护甲", "灵盾"]:
					var line_prefix := text.left(cursor).rsplit("\n", true, 1)[-1]
					if line_prefix.begins_with("套装：") or (line_prefix.begins_with("联动：") and text.substr(cursor, 4) == word + "上限"):
						continue
					var line_head := text.substr(cursor - line_prefix.length(), 7)
					if word == "灵盾" and (line_head in ["防护：灵盾上限", "防护：护甲上限"] or line_prefix.begins_with("联动：")):
						icon_word = "护盾"
				# The glossary renders its title separately. Shop previews contain multiple lines.
				if _heading_keywords.has(word) and text != word:
					var line_start := cursor == 0 or text[cursor - 1] == "\n"
					if not line_start or text.substr(cursor + word.length(), 1) != "：":
						continue
				var shown_word := word
				if word == "护甲":
					shown_word = "护\u2060甲"
				elif RESOURCE_STYLES.has(icon_word) or DEFENSE_ICONS.has(icon_word):
					# Leave room for font hinting so each gap stays below half a normal space.
					var gap_size := maxi(1, floori(font_size * 0.4))
					result += "[font_size=%d] [/font_size]%s[font_size=%d]\u00a0[/font_size]" % [gap_size, _resource_image(icon_word, font_size), gap_size]
					shown_word = word.left(1) + "\u2060" + word.substr(1)
				var styled := "[b][color=#%s]%s[/color][/b]" % [_keyword_color(word), shown_word] if words.has(word) else shown_word
				var linked := hover_words.has(word) and not (_heading_keywords.has(word) and text == word)
				result += "[url=%s]%s[/url]" % [word, styled] if linked else styled
				cursor += word.length()
				matched = true
				break
		if not matched:
			result += "[lb]" if text[cursor] == "[" else text[cursor]
			cursor += 1
	return result

func _rich(parent: Node, text: String, font_size: int) -> RichTextLabel:
	_ensure_fonts()
	var label := RichTextLabel.new()
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.bbcode_enabled = true
	label.text = text
	label.fit_content = true
	label.scroll_active = false
	label.custom_minimum_size.x = WIDTH - _px(44)
	label.add_theme_font_override("normal_font", _body_font)
	label.add_theme_font_override("bold_font", _bold_term_font)
	label.add_theme_font_size_override("normal_font_size", _px(font_size))
	label.add_theme_font_size_override("bold_font_size", _px(font_size))
	label.add_theme_color_override("default_color", Color("d8dee7"))
	parent.add_child(label)
	return label

func _rich_paragraphs(parent: Node, text: String, words: Dictionary, font_size: int, body_font_size: int = -1, hover_words: Dictionary = {}) -> VBoxContainer:
	var paragraphs := VBoxContainer.new()
	paragraphs.name = "EffectDescription"
	paragraphs.add_theme_constant_override("separation", HARD_BREAK_GAP)
	parent.add_child(paragraphs)
	var lines := text.split("\n", true)
	for index in lines.size():
		var line := _rich(paragraphs, _colored(lines[index], words, _px(font_size), hover_words, true), font_size)
		if not hover_words.is_empty():
			line.meta_underlined = false
			line.meta_hover_started.connect(func(meta: Variant): show_keyword(str(meta)))
			line.meta_hover_ended.connect(func(meta: Variant):
				if active_keyword == str(meta): show_keyword("")
			)
		if body_font_size > 0:
			line.add_theme_font_size_override("normal_font_size", _px(body_font_size))
		line.name = "EffectDescriptionLine%d" % index
	return paragraphs

func configure_description(text: String, terms: Dictionary = {}) -> void:
	name = "BuffTooltip"
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", _box(Color("0b101b", 0.98), Color("424955"), _px(18), _px(22)))
	description = text
	var highlighted := highlighted_keywords()
	highlighted.merge(terms)
	_rich_paragraphs(self, text, highlighted, 23)
	_ignore(self)

func configure(item: ItemData, _entry: Dictionary = {}, _owner_defense: int = -1, cooling_usec: int = 0, identified: bool = true) -> void:
	if item.category == "spell" and _entry.has("spell_knowledge"):
		_spell_item = item
		_spell_context = _entry.duplicate()
		_spell_identified = identified
		_spell_knowledge = _entry.spell_knowledge
		if not _spell_knowledge.changed.is_connected(_refresh_spell): _spell_knowledge.changed.connect(_refresh_spell)
	name = "ItemTooltip"
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_ensure_fonts()
	if _tooltip_theme == null:
		_tooltip_theme = Theme.new()
		_tooltip_theme.default_font = _body_font
		_tooltip_theme.default_font_size = _px(16)
	theme = _tooltip_theme
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	var main := PanelContainer.new()
	main.name = "SummaryPanel"
	main.add_theme_stylebox_override("panel", _box(SUMMARY_BACKGROUND, Color("424955"), _px(18), _px(22)))
	column.add_child(main)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", _px(20))
	main.add_child(content)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", _px(18))
	content.add_child(header)
	var slot := PanelContainer.new()
	slot.name = "ItemPortrait"
	slot.custom_minimum_size = Vector2(96, 96) * UI_SCALE
	slot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	slot.add_theme_stylebox_override("panel", _box(Color("171e29"), Color("4b5260"), _px(10), 0))
	header.add_child(slot)
	var portrait := MapItemArtwork.item_record(item)
	var background_record := portrait.duplicate()
	if not identified: background_record.quality = ""
	preload("res://scripts/map/map_item_small_background.gd").create(slot, background_record, Color("4b5260"), _px(10))
	var canvas := Control.new()
	slot.add_child(canvas)
	var art := MapItemArtwork.new()
	art.name = "PortraitArtwork"
	portrait.name = item.display_name if identified else "？"
	portrait.art_outline_px = 1
	art.configure(portrait, true)
	canvas.add_child(art)
	art.position = Vector2(12, 20) * UI_SCALE
	art.size = Vector2(72, 72) * UI_SCALE
	art.apply_inventory_pose({"category": item.category, "footprint_columns": item.grid_size.x, "footprint_rows": item.grid_size.y})
	# Tooltips share the card's orientation, but center the portrait in its slot.
	art.pivot_offset = art.size * 0.5
	art.set_anchors_preset(Control.PRESET_CENTER)
	art.offset_left = -art.size.x * 0.5
	art.offset_top = -art.size.y * 0.5
	art.offset_right = art.pivot_offset.x
	art.offset_bottom = art.pivot_offset.y
	art.scale *= 0.9
	var center_portrait := func(): art.center_visible_at(canvas.size * 0.5, "tooltip")
	canvas.resized.connect(center_portrait)
	center_portrait.call()
	var glow := art.get_node("ItemGlow") as ColorRect
	# Keep the wash centered on the slot, independent of optical icon offsets.
	art.remove_child(glow)
	canvas.add_child(glow)
	canvas.move_child(glow, 0)
	glow.show_behind_parent = false
	glow.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var glow_radius := 46.0 * UI_SCALE * art.scale.x
	glow.offset_left = -glow_radius
	glow.offset_top = -glow_radius
	glow.offset_right = glow_radius
	glow.offset_bottom = glow_radius
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation", _px(10))
	header.add_child(heading)
	var title_row := HBoxContainer.new()
	title_row.name = "ItemTitleRow"
	title_row.add_theme_constant_override("separation", _px(7))
	heading.add_child(title_row)
	var quality_level := MapItemQuality.level(item.quality)
	if identified and quality_level > 0:
		var badge := TextureRect.new()
		badge.name = "QualityBadge"
		badge.texture = BattleActionButton.trimmed_art("res://assets/item-level-levelbq%d.webp" % quality_level)
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.custom_minimum_size = Vector2(_px(34) * badge.texture.get_width() / badge.texture.get_height(), _px(34))
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_row.add_child(badge)
	var title := Label.new()
	title.name = "ItemTitle"
	title.text = summary_name(item.display_name,item.category) if identified else "？"
	style_item_title(title, _px(30))
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_row.add_child(title)
	var chips := HFlowContainer.new()
	chips.name = "CategoryTags"
	chips.add_theme_constant_override("h_separation", _px(7))
	chips.add_theme_constant_override("v_separation", _px(5))
	heading.add_child(chips)
	var tags := classification_tags(item,_entry.get("vertical_book",false),_entry.get("enemy_armor_type",""))
	if item.category == "book" and not item.combat.get("reading_only",false): tags.append(_entry.get("mastery_caption", CultivationDescription.mastery_caption(int(_entry.get("book_level", 0)))))
	if not identified:
		tags = ["？"]
	for tag: String in tags:
		var label := chip(tag, CLASSIFICATION_COLOR, UI_SCALE)
		label.add_theme_font_size_override("font_size", _px(15))
		chips.add_child(label)
	var admitted: bool = _entry.get("book_admitted", int(_entry.get("book_level",0)) > 0 or float(_entry.get("book_practice",0)) > 0)
	var flavor := ""
	if identified:
		flavor = CultivationDescription.spell_source(item.combat) if item.category == "spell" else str(item.combat.get("flavor_description", "")).strip_edges()
	if not flavor.is_empty():
		var flavor_line := Label.new()
		flavor_line.name = "FlavorDescription"
		flavor_line.text = "“%s”" % flavor
		flavor_line.add_theme_font_override("font", _flavor_font)
		flavor_line.add_theme_font_size_override("font_size", _px(15))
		flavor_line.add_theme_color_override("font_color", Color("a7b8c5"))
		flavor_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if item.category == "book" and not item.combat.get("reading_only",false) and admitted and _entry.get("allow_book_details", true):
			var flavor_row := HBoxContainer.new()
			flavor_row.add_theme_constant_override("separation", _px(10))
			heading.add_child(flavor_row)
			flavor_line.size_flags_horizontal = SIZE_EXPAND_FILL
			flavor_row.add_child(flavor_line)
			details_button = TextureButton.new()
			details_button.name = "TechniqueDetails"
			details_button.texture_normal = BattleActionButton.trimmed_art("res://assets/UI-gongfa-gongfaxiangqing.webp")
			details_button.ignore_texture_size = true
			details_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			details_button.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			details_button.custom_minimum_size = Vector2(_px(132), _px(32)) * 1.1
			details_button.size_flags_vertical = SIZE_SHRINK_END
			details_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			details_button.pressed.connect(func(): technique_requested.emit(item.id))
			flavor_row.add_child(details_button)
		else: heading.add_child(flavor_line)
	var divider := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color = Color("303846")
	line.thickness = 1
	divider.add_theme_stylebox_override("separator", line)
	content.add_child(divider)
	if effect_content_builder.is_valid():
		effect_content_builder.call(content)
		_ignore(self)
		return
	if item.category == "book" and identified and not item.combat.get("reading_only",false):
		if admitted: _add_book_practice(content, item, _entry)
		else: _add_book_admission(content, item.id)
		var lower_divider := HSeparator.new()
		lower_divider.name = "BookPracticeDivider"
		lower_divider.add_theme_stylebox_override("separator", line.duplicate())
		content.add_child(lower_divider)
	description = str(_entry.get("effect_description",effect_text(item))) if identified else MapItemQuality.UNKNOWN_DESCRIPTION
	var meanings := keyword_meanings(item, description) if identified else {}
	_hover_meanings = meanings
	var highlighted := highlighted_keywords()
	var body_rows := _rich_paragraphs(content, description, highlighted, 23, 22, meanings)
	if identified and cooling_usec > 0:
		_rich(content, "入场等待：%.1f秒" % (cooling_usec / 1_000_000.0), 17)
	if not meanings.is_empty():
		var inset := MarginContainer.new()
		_keyword_inset = inset
		inset.name = "KeywordInset"
		inset.add_theme_constant_override("margin_left", _px(18))
		inset.add_theme_constant_override("margin_right", _px(18))
		column.add_child(inset)
		var glossary := PanelContainer.new()
		glossary.name = "KeywordPanel"
		if _keyword_theme == null:
			_keyword_theme = Theme.new()
			_keyword_theme.default_font = _term_font
		glossary.theme = _keyword_theme
		glossary.add_theme_stylebox_override("panel", _box(Color("3a2719", 0.98), Color("66503a"), _px(14), _px(18)))
		inset.add_child(glossary)
		var words := VBoxContainer.new()
		words.name = "KeywordRows"
		words.add_theme_constant_override("separation", HARD_BREAK_GAP)
		glossary.add_child(words)
		var caption := Label.new()
		caption.name = "KeywordHeading"
		caption.text = "关键词含义"
		caption.add_theme_font_override("font", _bold_term_font)
		caption.add_theme_font_size_override("font_size", _px(22))
		caption.add_theme_color_override("font_color", Color("f1d4a2"))
		words.add_child(caption)
		_keyword_row = _rich(words, "", 18)
		_keyword_row.name = "KeywordDefinition"
		_keyword_row.custom_minimum_size.x = WIDTH - _px(74)
		inset.hide()
	_ignore(self)
	if details_button != null: details_button.mouse_filter = MOUSE_FILTER_STOP
	if admission_button != null: admission_button.mouse_filter = MOUSE_FILTER_STOP
	mouse_filter = Control.MOUSE_FILTER_STOP
	for body_line: RichTextLabel in body_rows.get_children():
		body_line.mouse_filter = Control.MOUSE_FILTER_PASS
		body_line.mouse_default_cursor_shape = Control.CURSOR_ARROW

func _add_book_admission(parent: VBoxContainer, book_id: String) -> void:
	var row := HBoxContainer.new()
	row.name = "BookAdmission"
	row.add_theme_constant_override("separation", _px(10))
	parent.add_child(row)
	var icon := TextureRect.new()
	icon.texture = BattleActionButton.trimmed_art("res://assets/ui-mianban-character-right-lock.webp")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.custom_minimum_size = Vector2.ONE * _px(26)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(icon)
	var hint := Label.new()
	hint.text = "该本功法未领悟，领悟需要%d点历练值。" % MapLoadoutState.BOOK_ADMISSION_COST
	hint.add_theme_font_size_override("font_size", _px(18))
	hint.add_theme_color_override("font_color", Color("ebcc80"))
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(hint)
	# Only the carried book in the travel bag can request admission.
	if not admission_requested.has_connections(): return
	admission_button = TextureButton.new()
	admission_button.name = "AdmitBook"
	admission_button.texture_normal = BattleActionButton.trimmed_art("res://assets/tanchuang-baoxiang-dakai1.webp")
	admission_button.texture_hover = BattleActionButton.trimmed_art("res://assets/tanchuang-baoxiang-dakai2.webp")
	admission_button.texture_pressed = admission_button.texture_hover
	admission_button.ignore_texture_size = true
	admission_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	admission_button.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var art_size := admission_button.texture_normal.get_size()
	admission_button.custom_minimum_size = art_size * (_px(32) / art_size.y)
	admission_button.size_flags_vertical = SIZE_SHRINK_CENTER
	admission_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	admission_button.focus_mode = FOCUS_NONE
	row.add_child(admission_button)
	var caption := Label.new()
	caption.text = "领悟"
	caption.add_theme_font_override("font", _flavor_font)
	caption.add_theme_font_size_override("font_size", _px(20))
	caption.add_theme_color_override("font_color", Color.WHITE)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	admission_button.add_child(caption)
	caption.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	admission_button.mouse_entered.connect(func(): caption.add_theme_color_override("font_color",Color.BLACK))
	admission_button.mouse_exited.connect(func(): caption.add_theme_color_override("font_color",Color.WHITE))
	admission_button.pressed.connect(func(): admission_requested.emit(book_id))

func _add_book_practice(parent: VBoxContainer, item: ItemData, context: Dictionary) -> void:
	if _practice_display.is_empty():
		_practice_display = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/technique_practice_display.json"))
	var stage := maxi(0,int(context.get("book_level",0)))
	var maximum := int(item.combat.max_level)
	var target := float(CultivationGrowth.rules()["book_costs_%d" % maximum][stage]) if stage<maximum else 0.0
	var current := maxf(0, float(context.get("book_practice", 0)))
	var row := HBoxContainer.new()
	row.name = "BookPracticeProgress"
	row.add_theme_constant_override("separation", _px(10))
	parent.add_child(row)
	var title := TextureRect.new()
	title.name = "PracticeTitle"
	title.texture = BattleActionButton.trimmed_art(_practice_display.title_image)
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	title.custom_minimum_size = Vector2(_px(92), _px(28)) * 0.9
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(title)
	var bar := ProgressBar.new()
	bar.name = "PracticeBar"
	bar.custom_minimum_size = Vector2(_px(140), _px(15))
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = maxf(1,target)
	bar.value = minf(current, target) if target>0 else 1
	var track := _box(Color("101a24"), Color("69716d"), _px(8), 0)
	var fill := _box(Color("e9b857"), Color("ffe6a0"), _px(8), 0)
	fill.shadow_color = Color("e6b13c", 0.15)
	fill.shadow_size = _px(2)
	bar.add_theme_stylebox_override("background", track)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	var value := Label.new()
	value.name = "PracticeValue"
	value.text = "%s/%s" % [CultivationGrowth.display(current), CultivationGrowth.display(target)] if target>0 else "已圆满"
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.add_theme_font_size_override("font_size", _px(17))
	value.add_theme_color_override("font_color", Color("ebcc80"))
	row.add_child(value)
	var divider := VSeparator.new()
	divider.name = "PracticeTargetDivider"
	divider.custom_minimum_size.y = _px(19)
	divider.size_flags_vertical = SIZE_SHRINK_CENTER
	var stroke := StyleBoxLine.new()
	stroke.vertical = true
	stroke.color = Color("4c5865")
	stroke.thickness = 1
	divider.add_theme_stylebox_override("separator", stroke)
	row.add_child(divider)
	var level := maxi(0, int(context.get("book_level", 0)))
	var numerals := ["零", "一", "二", "三", "四", "五", "六", "七", "八"]
	var caption := "已圆满" if level >= int(item.combat.max_level) else "第%s重" % numerals[mini(level + 1, 8)]
	var goal := chip(caption, Color("b6cedf"), UI_SCALE)
	goal.name = "PracticeNextStage"
	goal.add_theme_font_override("font", _flavor_font)
	goal.add_theme_font_size_override("font_size", _px(16))
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var goal_box := goal.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	var ink := CooldownRing.ink_vertical_bounds(_flavor_font, caption, _px(16))
	var optical_shift := _flavor_font.get_height(_px(16)) * 0.5 - _flavor_font.get_ascent(_px(16)) - (ink.x + ink.y) * 0.5
	var padding := maxf(_px(2), absf(optical_shift))
	goal_box.content_margin_top = padding + optical_shift
	goal_box.content_margin_bottom = padding - optical_shift
	goal.add_theme_stylebox_override("normal", goal_box)
	goal.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(goal)

func show_keyword(word: String) -> void:
	if _keyword_inset == null: return
	if not _hover_meanings.has(word): word = ""
	if active_keyword == word: return
	active_keyword = word
	_keyword_inset.visible = not word.is_empty()
	if not word.is_empty():
		var highlighted := highlighted_keywords()
		_keyword_row.text = "%s：%s" % [_colored(word, highlighted, _px(18)), _colored(_hover_meanings[word], highlighted, _px(18), {}, true)]
	reset_size.call_deferred()

func _ignore(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore(child)
