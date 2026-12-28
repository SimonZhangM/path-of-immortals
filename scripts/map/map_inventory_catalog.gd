class_name MapInventoryCatalog
extends RefCounted

const TextureMetrics = preload("res://scripts/map/map_texture_metrics.gd")

signal changed

var category_names: Dictionary = {}
var collection_names: Dictionary = {}
var category_groups: Dictionary = {}
var book_elements: Dictionary = {}
var collection := "all"
var category := "all"
var quality := ""
var pill_function := ""
var enhancement_filter := -1
var search_text := ""
var newest_first := true
var sort_key := "acquired_at"
var level_descending := true
var _entries: Array[Dictionary] = []

func configure(config: Dictionary) -> void:
	category_names = config.categories.duplicate()
	collection_names = config.collections.duplicate()
	category_groups = config.category_groups.duplicate(true)
	book_elements = config.get("book_elements", {}).duplicate()

func subcategories() -> Array:
	if collection == "board": return []
	if collection == "cultivation": return ["book", "spell"] + book_elements.keys()
	if collection == "equipment": return category_groups.get(collection, []).duplicate() + ["recovery"]
	if collection == "all":
		if category == "blueprint" or category in category_groups.get("blueprint", []):
			return ["blueprint"] + category_groups.get("blueprint", []).duplicate()
		var children: Array = []
		for group: Array in category_groups.values():
			children.append_array(group)
		children = children.filter(func(key): return key not in category_groups.get("blueprint", []) and key not in category_groups.get("material", []))
		children.append("material")
		children.append("blueprint")
		return children
	if collection == "blueprint": return category_groups.get(collection, []).duplicate()
	if collection == "material": return ["material"]
	return category_groups.get(collection, []).duplicate()

func replace_entries(records: Array, inspect_artwork := false) -> String:
	var validated: Array[Dictionary] = []
	var ids := {}
	for raw: Variant in records:
		if not raw is Dictionary:
			return "物品记录必须为对象。"
		if not preload("res://scripts/map/map_gathering_tools.gd").valid_definition(raw):
			return "采集辅助器具配置无效。"
		if not preload("res://scripts/map/map_buff_bonuses.gd").valid(raw.get("buff_bonuses", {})):
			return "物品常驻增益加成无效。"
		for key in ["id", "name", "category"]:
			if not raw.get(key) is String or raw[key].strip_edges().is_empty():
				return "物品字段无效：" + key
		var catalog_key: String = raw.get("storage_id", raw.id)
		if ids.has(catalog_key) or raw.category in ["all", "recovery"] or not category_names.has(raw.category):
			return "物品ID重复或类别无效。"
		if not raw.get("quality") is String or (MapItemQuality.level(raw.quality) == 0 and not (raw.category in ["book", "key"] and raw.quality.is_empty())):
			return "物品品级须为下品、凡品、良品、上品、灵品、玄品或仙品。"
		if raw.category == "book" and (not raw.get("element") is String or (raw.element.trim_prefix("base.element.") not in book_elements and not (raw.get("reading_only",false) and raw.element=="base.element.none"))):
			return "功法所属元素系无效。"
		if raw.has("subcategory"):
			if not raw.subcategory is String or raw.subcategory.strip_edges().is_empty():
				return "物品细分类须为非空文字。"
		var role_error := preload("res://scripts/data/artifact_role.gd").validation_error(raw)
		if not role_error.is_empty(): return role_error
		if raw.category == "food" and not MapFood.valid_definition(raw.get("food")):
			return "食品恢复或辅助效果无效。"
		if not ContentRegistry._nonnegative_integer(raw.get("enhancement_level", 0)):
			return "强化等级须为非负整数。"
		for key in ["acquired_at", "quantity"]:
			var value: Variant = raw.get(key)
			if not (value is int or value is float) or not is_finite(float(value)) or value < 0 or float(value) != floorf(float(value)):
				return "物品数值无效：" + key
		if raw.quantity == 0:
			return "物品数量须大于零。"
		if not raw.get("grant_on_start", true) is bool:
			return "初始发放标记须为布尔值。"
		if raw.has("quest_until_realm"):
			if not ContentRegistry._positive_integer(raw.quest_until_realm) or raw.quest_until_realm>5 or not raw.get("training",false):
				return "修炼物品的任务解除境界无效。"
			for field in ["quest_description","unlocked_description"]:
				if not raw.get(field) is String or raw[field].is_empty(): return "修炼物品缺少阶段说明。"
		if raw.has("story_identity"):
			var identity: Variant = raw.story_identity
			if not identity is Dictionary or not identity.get("flag") is String or not identity.flag.begins_with("base.story."):
				return "物品剧情识名条件无效。"
			if identity.has("note_after_scene"):
				var note: Variant = identity.note_after_scene
				if not note is Dictionary: return "物品剧情附注无效。"
				for field in ["quest_id","scene","text"]:
					if not note.get(field) is String or note[field].strip_edges().is_empty(): return "物品剧情附注缺少条件或正文。"
			for stage in ["before","after"]:
				if not identity.get(stage) is Dictionary: return "物品缺少识名前后说明。"
				for field in ["name","description"]:
					if not identity[stage].get(field) is String or identity[stage][field].strip_edges().is_empty(): return "物品识名内容无效。"
		for key in ["favorite", "common", "recipe", "key_item", "allow_key_equipment", "recovery"]:
			if not raw.get(key, false) is bool:
				return "物品标签须为布尔值。"
		if raw.has("key_until_scene"):
			var condition: Variant = raw.key_until_scene
			if not condition is Dictionary or not condition.get("quest_id") is String or not condition.get("scene") is String: return "关键物品解除条件无效。"
		if raw.get("allow_key_equipment", false) and raw.category not in ["weapon", "armor", "artifact", "pill", "throwable"]: return "关键物品上阵特例类别无效。"
		if raw.get("recovery", false) and raw.category != "artifact":
			return "恢复分类标签仅适用于法器。"
		var icon_path: Variant = raw.get("icon", "")
		if not icon_path is String:
			return "物品图片须为有效资源路径。"
		var icon_path_text := String(icon_path)
		if not icon_path_text.is_empty() and not ResourceLoader.exists(icon_path_text, "Texture2D"):
			return "物品图片须为有效资源路径。"
		# Pixel inspection belongs to the explicit content audit, not startup or
		# every inventory refresh. Resource/definition checks above still apply.
		if inspect_artwork and not icon_path_text.is_empty():
			var icon_texture := load(icon_path_text) as Texture2D
			if not TextureMetrics.has_mipmaps(icon_texture):
				return "物品图片必须启用mipmap。"
		if not raw.get("card_frame", "") is String:
			return "物品底框须为资源路径。"
		if raw.has("art_outline_px") and not ContentRegistry._positive_integer(raw.art_outline_px):
			return "物品图片描边须为正整数。"
		if raw.has("footprint_rows") or raw.has("footprint_columns"):
			for key in ["footprint_rows", "footprint_columns"]:
				if not ContentRegistry._positive_integer(raw.get(key)):
					return "物品占格须包含正整数行数和列数。"
		if raw.get("rule_version", 0) == 1:
			var material_error := preload("res://scripts/data/item_materials.gd").validation_error(raw)
			if not material_error.is_empty(): return material_error
			var equipment_error := EquipmentMechanics.validation_error(raw)
			if not equipment_error.is_empty(): return equipment_error
			if not raw.get("effects") is Array:
				return "%s：缺少效果数组 (%s)" % [raw.id, raw.get("source_location", "")]
			for effect: Variant in raw.effects:
				if not effect is Dictionary or not EffectSystem.validate_definition(effect):
					return "%s：未知或无效效果 %s (%s)" % [raw.id, str(effect), raw.get("source_location", "")]
			ids[catalog_key] = true
			validated.append(raw.duplicate(true))
			continue
		if raw.has("damage_type"):
			if raw.damage_type not in ["斩击", "穿刺", "钝击"]:
				return "未知的武器攻击类型。"
			for key in ["base_damage", "base_stamina_cost"]:
				if not ContentRegistry._nonnegative_integer(raw.get(key)):
					return "基础伤害及耗体须为非负整数。"
			if not ContentRegistry._positive_number(raw.get("cooldown")):
				return "轮转CD须大于零。"
		if raw.category == "armor" and (raw.has("armor_gain") or raw.has("armor_capacity") or raw.has("armor_type")):
			if raw.get("subcategory") not in ["衣甲", "头盔", "盾"]:
				return "未知的防具部位。"
			if not ContentRegistry._positive_number(raw.get("cooldown")):
				return "防具轮转CD须大于零。"
			for key in ["armor_gain", "armor_capacity"]:
				if not ContentRegistry._nonnegative_integer(raw.get(key)):
					return "护甲恢复和上限须为非负整数。"
			if raw.has("armor_type") and (raw.subcategory != "衣甲" or raw.armor_type not in ["轻甲", "重甲", "灵甲"]):
				return "只有衣甲可以设置甲型。"
		ids[catalog_key] = true
		if raw.category in ["artifact", "pill"] and (raw.has("effects") or raw.has("cooldown") or raw.has("uses_per_unit")):
			if not ContentRegistry._positive_number(raw.get("cooldown")) or not ContentRegistry._nonnegative_integer(raw.get("uses_per_unit", 0)):
				return "法器／丹药轮转或使用次数无效。"
			if not raw.get("effects") is Array or (raw.effects.is_empty() and not raw.get("training",false)):
				return "法器／丹药须有有效效果。"
			for effect: Variant in raw.effects:
				if not effect is Dictionary or not EffectSystem.validate_definition(effect) or effect.trigger != "on_activate":
					return "法器／丹药效果无效。"
		validated.append(raw.duplicate(true))
	_entries = validated
	if quality not in qualities():
		quality = ""
	changed.emit()
	return ""

func load_entries(path: String) -> String:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not raw is Array:
		return "储物袋物品数据必须为数组。"
	return replace_entries(raw)

func set_filter(key: String, value: String) -> void:
	match key:
		"collection":
			if not collection_names.has(value):
				return
			collection = value
			category = "all"
			pill_function = ""
		"category":
			if value != "all" and value not in subcategories():
				return
			category = value
			pill_function = ""
		"pill_function":
			if not value.is_empty() and not preload("res://scripts/map/map_alchemy.gd").FUNCTIONS.has(value): return
			pill_function = value
		"quality":
			if not value.is_empty() and value not in qualities():
				return
			quality = value
		"search":
			search_text = value
		"enhancement_level":
			if value.is_empty(): enhancement_filter = -1
			elif value.is_valid_int() and int(value) in enhancement_levels(): enhancement_filter = int(value)
			else: return
		_:
			return
	changed.emit()

func set_newest_first(value: bool) -> void:
	newest_first = value
	sort_key = "acquired_at"
	changed.emit()

func set_level_descending(value: bool) -> void:
	level_descending = value
	sort_key = "enhancement_level"
	changed.emit()

func has_default_filters(initial_collection: String) -> bool:
	return collection == initial_collection and category == "all" and pill_function.is_empty() \
		and quality.is_empty() and search_text.is_empty() and enhancement_filter == -1 \
		and sort_key == "acquired_at" and newest_first and level_descending

func reset_filters(initial_collection := "all") -> void:
	pill_function = ""
	collection = initial_collection if collection_names.has(initial_collection) else "all"
	category = "all"
	quality = ""
	enhancement_filter = -1
	search_text = ""
	newest_first = true
	sort_key = "acquired_at"
	level_descending = true
	changed.emit()

func total_count() -> int:
	return _entries.size()

func qualities() -> Array[String]:
	var values: Array[String] = []
	for entry in _entries:
		if not entry.quality.is_empty() and entry.quality not in values:
			values.append(entry.quality)
	values.sort_custom(func(a: String, b: String) -> bool:
		var a_level := MapItemQuality.level(a)
		var b_level := MapItemQuality.level(b)
		return a_level < b_level if a_level != b_level else a < b
	)
	return values

func enhancement_levels() -> Array[int]:
	# All three stages remain selectable even when this pane has no matching items.
	return [0, 1, 2]

func _in_collection(entry: Dictionary, key: String) -> bool:
	if key == "all":
		return true
	if key == "favorite":
		return entry.get("favorite", false)
	if key == "key": return entry.category=="key" or entry.get("key_item",false)
	if key in ["key", "misc", "book", "spell"]:
		return entry.category == key
	return entry.category in category_groups.get(key, [])

func collection_count(key: String) -> int:
	var count := 0
	for entry in _entries:
		if _in_collection(entry, key):
			count += 1
	return count

# Standalone bag previews have catalog rows but no live SharedStorage.
func bag_used_slots() -> int:
	var kinds := {}
	for entry in _entries:
		if entry.category != "spell" and not _in_collection(entry, "key"):
			kinds[entry.id] = true
	return kinds.size()

func visible_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in _entries:
		if not pill_function.is_empty() and entry.get("pill_function", "") != pill_function: continue
		if not _in_collection(entry, collection):
			continue
		if not _matches_category(entry):
			continue
		if not quality.is_empty() and entry.quality != quality:
			continue
		if enhancement_filter >= 0 and int(entry.get("enhancement_level",0)) != enhancement_filter: continue
		var searchable_name := String(entry.name) if entry.get("identified", true) else "？"
		if not search_text.strip_edges().is_empty() and not search_text.strip_edges().to_lower() in searchable_name.to_lower():
			continue
		result.append(entry.duplicate(true))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if sort_key == "enhancement_level":
			var a_level: int = a.get("enhancement_level", 0)
			var b_level: int = b.get("enhancement_level", 0)
			if a_level != b_level:
				return a_level > b_level if level_descending else a_level < b_level
		if a.acquired_at == b.acquired_at:
			if String(a.id) != String(b.id):
				return String(a.id) < String(b.id)
			var a_enh: int = a.get("enhancement_level", 0)
			var b_enh: int = b.get("enhancement_level", 0)
			if a_enh != b_enh:
				return a_enh > b_enh
			return String(a.get("storage_id", "")) < String(b.get("storage_id", ""))
		return a.acquired_at > b.acquired_at if newest_first else a.acquired_at < b.acquired_at
	)
	return result

func _matches_category(entry: Dictionary) -> bool:
	if category == "all": return true
	if category == "recovery": return entry.category == "artifact" and entry.get("recovery", false)
	if collection == "cultivation" and book_elements.has(category):
		return entry.category in ["book", "spell"] and entry.get("element", "") == "base.element." + category
	return entry.category == category or (category in ["blueprint", "material"] and entry.category in category_groups.get(category, []))
