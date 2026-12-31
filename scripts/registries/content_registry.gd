class_name ContentRegistry
extends RefCounted

var _elements: Dictionary = {}
var _traits: Dictionary = {}
var _items: Dictionary = {}
var _enemies: Dictionary = {}
var _enemy_art: Dictionary = {}
var _characters: Dictionary = {}
var _boards: Dictionary = {}
var player_boards: Array = []
var _cultivation: Dictionary = {}
var _base_prices: Dictionary = {}
var errors: PackedStringArray = []
var library: CultivationLibrary

func with_item_overrides(updates: Array[Dictionary]) -> ContentRegistry:
	# Progress-dependent item presentation belongs to this save candidate.
	var copy := ContentRegistry.new()
	copy._elements = _elements
	copy._traits = _traits
	copy._items = _items.duplicate()
	copy._enemies = _enemies
	copy._enemy_art = _enemy_art
	copy._characters = _characters
	copy._boards = _boards
	copy.player_boards = player_boards
	copy._cultivation = _cultivation
	copy._base_prices = _base_prices
	copy.library = library
	copy.errors = errors.duplicate()
	for raw: Dictionary in updates:
		copy._items[raw.id] = ItemData.new(raw)
	return copy

func load_base_content() -> bool:
	_elements.clear()
	_traits.clear()
	_items.clear()
	_enemies.clear()
	_enemy_art.clear()
	_characters.clear()
	_boards.clear()
	_cultivation.clear()
	errors.clear()
	_base_prices.clear()
	var prices: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/shops/item_base_prices.json"))
	if not prices is Dictionary or not prices.get("prices") is Dictionary:
		errors.append("Invalid item base price catalog")
		return false
	for id: String in prices.prices:
		if not _positive_integer(prices.prices[id]):
			errors.append("Invalid item base price: "+id)
			return false
		_base_prices[id] = int(prices.prices[id])
	_load_directory("res://data/elements", "element")
	_load_directory("res://data/traits", "trait")
	_load_directory("res://data/items", "item")
	_load_directory("res://data/boards", "board")
	_load_board_limits()
	_load_enemy_art()
	_load_directory("res://data/cultivation", "cultivation")
	_load_directory("res://data/enemies", "enemy")
	_load_directory("res://data/characters", "character")
	library = CultivationLibrary.new()
	if not library.load_catalog(self) and not library.error.is_empty(): errors.append(library.error)
	for character in _characters.values() + _enemies.values():
		if character.has("board_layout") and not _boards.has(character["board_layout"]):
			errors.append("Unknown board layout for " + character["id"])
		if character.has("cultivation_rank") and not _cultivation.has(character["cultivation_rank"]):
			errors.append("Unknown cultivation rank for " + character["id"])
		for trait_id in character.get("traits", []):
			if not _traits.has(trait_id):
				errors.append("Unknown companion trait for " + character["id"])
	for board in _boards.values():
		if not board.required_cultivation.is_empty() and not _cultivation.has(board.required_cultivation):
			errors.append("Unknown board cultivation: " + board.id)
		if (not board.pending_art or not board.texture_path.is_empty()) and not _board_texture_exists(board.texture_path):
			errors.append("Missing board texture: " + board.texture_path)
	for item: ItemData in _items.values():
		for key in ["combo_accuracy", "combo_advance", "delay_agility"]:
			if not item.combat.has(key): continue
			var link: Dictionary = item.combat[key]
			var source: ItemData = _items.get(link.source)
			if source == null or (key == "delay_agility" and not source.effects.any(func(e: Dictionary): return e.effect == "delay_cooldown")) or (key != "delay_agility" and source.combat.get("multi_hit", {}).get("count") != 2):
				errors.append("Invalid passive source: " + item.id)
			if key == "combo_advance" and (not _items.has(link.target) or _items[link.target].cooldown_usec <= 0):
				errors.append("Invalid cooldown target: " + item.id)
		for effect: Dictionary in item.effects:
			if effect.effect == "prime_item_attack" and effect.has("attached_element") and (not _elements.has(effect.attached_element) or effect.attached_element == "base.element.none"):
				errors.append("Invalid enhancement element: " + item.id)
			if effect.effect == "prime_item_attack" and (not _items.has(effect.target_item) or not _items[effect.target_item].effects.any(func(e: Dictionary): return e.effect == "damage")):
				errors.append("Unknown/non-attacking enhancement target: " + item.id)
	for enemy: Dictionary in _enemies.values():
		var issue := enemy_loadout_error(enemy)
		if not issue.is_empty(): errors.append(enemy.id + ": " + issue)
		if enemy.get("battle_enabled", true) and enemy.has("presentation"):
			issue = enemy_battle_error(enemy.id)
			if not issue.is_empty(): errors.append(enemy.id + ": " + issue)
	return errors.is_empty()

static func _board_texture_exists(path: String) -> bool:
	if path.is_empty() or not ResourceLoader.exists(path, "Texture2D"): return false
	# Imported assets expose their class without decoding every board on map entry.
	var remap := ConfigFile.new()
	if FileAccess.file_exists(path + ".import") and remap.load(path + ".import") == OK:
		if not ClassDB.is_parent_class(str(remap.get_value("remap", "type", "")), "Texture2D"): return false
		if remap.has_section_key("remap", "path"):
			return FileAccess.file_exists(remap.get_value("remap", "path"))
	# Let the engine select the feature-specific variant, or read native resources.
	return ResourceLoader.load(path, "Texture2D") is Texture2D

func item_base_price(id: String) -> int:
	return int(_base_prices.get(id,0))

func enemy_battle_error(id: String) -> String:
	var enemy := get_enemy(id)
	if enemy.is_empty(): return "未知敌人。"
	if not enemy.get("battle_enabled", true): return "敌人正式素材待补，战斗尚未开放。"
	if enemy.has("presentation"):
		var issue := EnemyPresentation.validation_error(enemy.presentation)
		if not issue.is_empty(): return issue
		if not ResourceLoader.exists(enemy.get("portrait", ""), "Texture2D"): return "敌人头像尚未配置。"
		var board := get_board(enemy.get("board_layout", ""))
		if board == null or board.pending_art or not ResourceLoader.exists(board.texture_path, "Texture2D"):
			return "敌人阵盘正式素材尚未配置。"
	return ""

func enemy_loadout_error(enemy: Dictionary) -> String:
	if not enemy.get("loadout", []) is Array: return "loadout must be an array"
	var board := get_board(enemy.get("board_layout", ""))
	var inventory := InventoryState.new(self, board.grid_size if board != null else Vector2i(3,3))
	var index := 0
	for raw: Variant in enemy.get("loadout", []):
		if not raw is Dictionary or not raw.get("item_id") is String or not raw.get("cell") is Array or raw.cell.size() != 2:
			return "invalid loadout row"
		if not _nonnegative_integer(raw.cell[0]) or not _nonnegative_integer(raw.cell[1]) or not inventory.add_item("check.%d" % index, raw.item_id, Vector2i(raw.cell[0], raw.cell[1])):
			return "unknown, overlapping or out-of-board item"
		index += 1
	var armor_capacity := int(enemy.get("innate_armor_capacity", 0))
	var equipped := {}
	for entry: Dictionary in inventory.get_instances():
		var item := get_item(entry.item_id)
		equipped[entry.item_id] = item
		armor_capacity += item.armor_capacity
	if enemy.get("id") == "base.enemy.shilianmukui":
		var issue := _puppet_error(enemy, equipped)
		if not issue.is_empty(): return issue
	if enemy.get("initial_armor", 0) > armor_capacity: return "initial armor exceeds equipped capacity"
	if not enemy.get("loot", []) is Array: return "loot must be an array"
	var seen := {}
	for row: Variant in enemy.get("loot", []):
		if not row is Dictionary or not row.get("item_id") is String or seen.has(row.item_id): return "invalid/duplicate loot item"
		if not row.get("chance") is float and not row.get("chance") is int: return "invalid loot probability"
		if not is_finite(row.chance) or row.chance < 0 or row.chance > 1 or not row.get("first_victory_guaranteed", false) is bool: return "invalid loot probability/first victory flag"
		if row.has("requires_remaining_item") and (not row.requires_remaining_item is String or not equipped.has(row.requires_remaining_item)): return "unknown remaining-item loot condition"
		seen[row.item_id] = true
	if enemy.has("presentation") and enemy.get("battle_enabled", true) and enemy.get("battle_role") != "training":
		if enemy.get("battle_role") not in ["ordinary", "boss"]: return "missing encounter role"
		for row: Dictionary in enemy.loot:
			if not is_equal_approx(row.chance, 0.33): return "invalid encounter drop rate"
		if seen.size() < 3: return "encounter needs three distinct drops"
		return _encounter_parts_error(equipped, enemy.battle_role == "boss")
	return ""

func _puppet_error(enemy: Dictionary, equipped: Dictionary) -> String:
	if enemy.get("battle_role") != "training" or enemy.get("battle_time_limit_seconds") != 60 \
			or enemy.get("max_hp") != 500 or enemy.get("max_stamina") != 0 or enemy.get("max_spirit") != 0 \
			or enemy.get("innate_armor_capacity", 0) != 0 or enemy.get("loot", []) != [] or enemy.get("progression_rewards", {}) != {}:
		return "invalid trial opponent or time limit"
	if equipped.size() != 8 or enemy.loadout.size() != 8: return "invalid trial part count"
	for item: ItemData in equipped.values():
		if not item.id.begins_with("base.organ.shilianmukui_") or not item.effects.is_empty() or item.cooldown_usec != 0 or item.armor_capacity != 0:
			return "trial parts must be inert"
		for key: String in item.combat:
			if key not in ["source_location", "art_outline_px", "authored_description", "description"]:
				return "trial parts cannot supply combat abilities"
	var chest: ItemData = equipped.get("base.organ.shilianmukui_xiongfumushen")
	if chest == null or chest.category != "armor" or chest.armor_type != "轻甲" or chest.armor_slot != "身甲": return "invalid trial armor type"
	return ""

func _encounter_parts_error(equipped: Dictionary, boss: bool) -> String:
	var required := ["武器部件", "防具部件", "法器部件", "身体核心"]
	var found := {}
	var exclusive := false
	for item: ItemData in equipped.values():
		if (item.category == "armor" or "防具部件" in item.tags) and item.element != "base.element.none":
			return "enemy armor must be elementless"
		var roles := 0
		for role: String in required:
			if role in item.tags:
				found[role] = true
				roles += 1
		if roles > 1: return "encounter parts need distinct roles"
		for effect: Dictionary in item.effects:
			if effect.effect == "prime_item_attack" and not equipped.has(effect.target_item): return "missing enhancement target"
		if "首领专属法术" in item.tags:
			if not boss or "器官" not in item.tags or item.category != "item" or item.cooldown_usec <= 0 or item.effects.is_empty() or str(item.combat.get("action_name", "")).strip_edges().is_empty():
				return "invalid boss-only spell"
			exclusive = true
		for key in ["combo_accuracy", "combo_advance"]:
			if not item.combat.has(key): continue
			var combo: Dictionary = item.combat[key]
			if not equipped.has(combo.source) or (key == "combo_advance" and not equipped.has(combo.target)):
				return "missing combo source or target on this board"
		if item.combat.has("delay_agility"):
			var link: Dictionary = item.combat.delay_agility
			if not equipped.has(link.source): return "missing delay source"
			if link.has("requires") and (not equipped.has(link.requires) or equipped[link.requires].combat.get("agility_relay") != item.id):
				return "missing agility relay"
		if item.combat.has("agility_relay"):
			var target: ItemData = equipped.get(item.combat.agility_relay)
			if target == null or target.combat.get("delay_agility", {}).get("requires") != item.id: return "missing agility receiver"
	if found.size() != required.size(): return "missing encounter part"
	if boss and not exclusive: return "missing boss-only spell"
	return ""

func get_element(id: String) -> Dictionary:
	return _elements.get(id, {}).duplicate(true)

static func trait_value(skill: Dictionary, layer: int) -> int:
	return int(skill.qi_refining_values[layer - 1]) if skill.has("qi_refining_values") else int(skill.value)

func get_trait(id: String, layer := 1) -> Dictionary:
	if layer < 1 or layer > 10: return {}
	var skill: Dictionary = _traits.get(id, {}).duplicate(true)
	if skill.has("qi_refining_values"): skill.value = trait_value(skill, layer)
	return skill

func register_element(raw: Dictionary) -> bool:
	var error := _validate_identity(raw)
	if error.is_empty() and (not raw.get("color") is String or not Color.html_is_valid(raw["color"])):
		error = "element color must be valid HTML color"
	if not error.is_empty():
		return _reject(raw, error)
	_elements[raw["id"]] = raw.duplicate(true)
	return true

func register_trait(raw: Dictionary) -> bool:
	var error := _validate_identity(raw)
	var active: bool = raw.get("kind") == "active"
	if error.is_empty() and raw.get("kind") not in ["active", "passive"]:
		error = "trait kind must be active or passive"
	if error.is_empty() and raw.get("effect") not in (["damage", "restore", "restore_armor"] if active else ["defense", "max_hp"]):
		error = "unsupported trait effect for this kind"
	if error.is_empty() and not _positive_integer(raw.get("value")):
		error = "trait value must be positive integer"
	if error.is_empty() and raw.has("qi_refining_values"):
		var values: Variant = raw.qi_refining_values
		if not values is Array or values.size() != 10 or not values.all(_positive_integer) or values[0] != raw.value:
			error = "trait requires ten positive layer values starting at its base value"
	if error.is_empty() and raw.has("damage_type") and (raw.effect != "damage" or raw.damage_type not in ["斩击", "穿刺", "钝击", "法术型"]):
		error = "invalid companion damage type"
	var cd: Variant = raw.get("cooldown")
	if error.is_empty():
		if active and (not _positive_number(cd) or float(cd) < 0.001 or float(cd) > 86400):
			error = "active trait cooldown out of range"
		elif not active and (not _nonnegative_integer(cd) or float(cd) != 0):
			error = "passive trait cooldown must be zero"
	if error.is_empty() and not _elements.has(raw.get("element", "base.element.none")):
		error = "unknown trait element"
	if error.is_empty() and not raw.get("description", "") is String:
		error = "trait description must be a string"
	if not error.is_empty():
		return _reject(raw, error)
	_traits[raw["id"]] = raw.duplicate(true)
	return true

func get_item(id: String, enhancement_level: int = 0) -> ItemData:
	return EquipmentEnhancement.item(_items.get(id), enhancement_level)

func item_for_entry(entry: Dictionary) -> ItemData:
	return get_item(str(entry.get("item_id", entry.get("id", ""))), EquipmentEnhancement.level(entry))

func get_enemy(id: String) -> Dictionary:
	return _enemies.get(id, {}).duplicate(true)

func enemy_ids() -> Array:
	return _enemies.keys()

func has_enemy(id: String) -> bool:
	return _enemies.has(id)

func get_enemy_art(id: String) -> Dictionary:
	return _enemy_art.get(id, {}).duplicate(true)

func _load_enemy_art() -> void:
	var profiles: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/enemy_art.json"))
	if not profiles is Array:
		errors.append("Enemy art catalog must be an array")
		return
	for profile: Variant in profiles:
		if not profile is Dictionary or not profile.get("id") is String or not profile.id.begins_with("base.enemy.") or _enemy_art.has(profile.id):
			errors.append("Invalid or duplicate enemy art ID")
			continue
		if not profile.get("name") is String or not profile.get("portrait") is String or not ResourceLoader.exists(profile.portrait, "Texture2D"):
			errors.append("Enemy art requires a name and portrait: " + profile.id)
			continue
		if not profile.get("portrait_includes_frame", false) is bool or not profile.get("board_layout") is String or not _boards.has(profile.board_layout):
			errors.append("Enemy art requires a valid frame flag and board: " + profile.id)
			continue
		if profile.has("portrait_frame"):
			if not profile.portrait_frame is String or not ResourceLoader.exists(profile.portrait_frame, "Texture2D") or profile.get("portrait_includes_frame", false):
				errors.append("Enemy art requires a separate valid frame and borderless portrait: " + profile.id)
				continue
		_enemy_art[profile.id] = profile.duplicate(true)

func get_character(id: String) -> Dictionary:
	return _characters.get(id, {}).duplicate(true)

func _load_board_limits() -> void:
	player_boards = []
	var rules: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/board_quality_rules.json"))
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/qinglan_boards.json"))
	if not rules is Dictionary or not catalog is Array or catalog.is_empty():
		errors.append("阵盘品级规则或阵盘目录无效。")
		return
	for entry: Variant in catalog:
		if not entry is Dictionary or not entry.get("board_layout") is String:
			errors.append("缺少阵盘布局引用。")
			continue
		var board := get_board(entry.board_layout)
		if board == null or board.quality_level != 0 or not board.configure_quality(entry, rules):
			errors.append("阵盘布局重复、缺失或品级限制无效：" + entry.board_layout)
			continue
		player_boards.append(entry)

func get_board(id: String) -> BoardLayout:
	return _boards.get(id)

func get_cultivation(id: String) -> Dictionary:
	return _cultivation.get(id, {}).duplicate(true)

func register_cultivation(raw: Dictionary) -> bool:
	var error := _validate_identity(raw)
	if error.is_empty() and not preload("res://scripts/map/map_buff_bonuses.gd").valid(raw.get("buff_bonuses", {})):
		error = "invalid cultivation buff bonuses"
	if error.is_empty() and not _nonnegative_integer(raw.get("order")):
		error = "cultivation order must be a nonnegative integer"
	if not error.is_empty():
		return _reject(raw, error)
	_cultivation[raw["id"]] = raw.duplicate(true)
	return true

func register_board(raw: Dictionary) -> bool:
	var error := _validate_identity(raw)
	if error.is_empty() and not BoardLayout.validate(raw):
		error = "board requires source dimensions and at least two increasing grid lines per axis"
	if not error.is_empty():
		return _reject(raw, error)
	_boards[raw["id"]] = BoardLayout.new(raw)
	return true

func register_character(raw: Dictionary) -> bool:
	var error := _validate_identity(raw)
	if error.is_empty():
		if raw.get("role") == "companion":
			if raw.get("talent", "") not in ["", "base.talent.ali.tail_infusion"]:
				error = "unknown companion talent"
		else:
			if not _positive_integer(raw.get("max_hp")):
				error = "max_hp must be a positive integer"
			for stat in ["max_stamina", "max_spirit"]:
				if not _nonnegative_integer(raw.get(stat)):
					error = stat + " must be a nonnegative integer"
		for field in ["cultivation_rank", "portrait"]:
			if not raw.get(field) is String or str(raw[field]).strip_edges().is_empty():
				error = field + " must be a nonempty string"
	if not error.is_empty():
		return _reject(raw, error)
	var traits: Variant = raw.get("traits", [])
	if not traits is Array or traits.size() > 2:
		return _reject(raw, "companions allow at most two trait slots")
	for trait_id in traits:
		if not trait_id is String:
			return _reject(raw, "trait references must be strings")
	_characters[raw["id"]] = raw.duplicate(true)
	return true

func register_item(raw: Dictionary) -> bool:
	var error := _validate_identity(raw)
	if error.is_empty() and (not raw.get("type") is String or str(raw.get("type", "")).is_empty()):
		error = "type must be a nonempty string"
	if error.is_empty() and not raw.get("tags") is Array:
		error = "tags must be an array"
	if error.is_empty():
		for tag in raw["tags"]:
			if not tag is String:
				error = "tags must contain strings"
	if error.is_empty() and not raw.get("effects") is Array:
		error = "effects must be an array"
	if error.is_empty():
		var cooldown: Variant = raw.get("cooldown")
		var rotates: bool = raw.get("training",false) == true
		var capability: Dictionary = raw.get("combat",{}).get("equipment_rules",{})
		rotates = rotates or capability.get("op") in ["cleanse","reserve"] or capability.get("prepared",false)
		for effect in raw["effects"]:
			if effect is Dictionary and effect.get("trigger") == "on_activate":
				rotates = true
		if raw.get("category", "") == "talisman":
			if not (cooldown is int or cooldown is float) or float(cooldown) != 0.0:
				error = "talismans require zero item cooldown"
		elif not rotates:
			if not (cooldown is int or cooldown is float) or float(cooldown) != 0.0:
				error = "passive items must use cooldown 0"
		elif not _positive_number(cooldown) or float(cooldown) < 0.001 or float(cooldown) > 86400.0:
			error = "active cooldown must be between 0.001 and 86400 seconds"
	if error.is_empty():
		var footprint: Variant = raw.get("size")
		if not footprint is Array or footprint.size() != 2:
			error = "size must be [width, height]"
		else:
			for dimension in footprint:
				if not _positive_integer(dimension) or float(dimension) > 4.0:
					error = "size dimensions must be integers from 1 to 4"
	if error.is_empty() and not raw.get("icon", "") is String:
		error = "icon must be a resource path string"
	if error.is_empty() and raw.get("rule_version", 0) == 0 and not _nonnegative_integer(raw.get("stamina_cost", 0)):
		error = "stamina_cost must be a nonnegative integer"
	if error.is_empty() and not _nonnegative_integer(raw.get("defense", 0)):
		error = "defense must be a nonnegative integer"
	if error.is_empty() and not _nonnegative_integer(raw.get("armor_capacity", 0)):
		error = "armor capacity must be a nonnegative integer"
	if error.is_empty() and not _nonnegative_integer(raw.get("barrier_capacity", 0)):
		error = "barrier capacity must be a nonnegative integer"
	if error.is_empty() and raw.get("armor_slot", "") not in ["", "衣甲", "头盔", "盾"] + T01Definition.SLOTS:
		error = "invalid armor slot"
	if error.is_empty() and raw.get("armor_type", "") not in ["", "轻甲", "重甲", "灵甲"]:
		error = "invalid armor type"
	if error.is_empty() and raw.get("rule_version", 0) == 0 and raw.get("armor_type", "") != "" and raw.get("armor_slot", "") != "衣甲":
		error = "only body armor can define armor type"
	if error.is_empty() and not _nonnegative_integer(raw.get("uses_per_unit", 0)):
		error = "uses_per_unit must be a nonnegative integer"
	if error.is_empty() and raw.get("category", raw["type"]) not in ["weapon", "armor", "pill", "item", "talisman", "artifact", "throwable", "book", "spell", "plant", "beast", "mineral", "board", "food", "key", "misc", "pill_recipe"]:
		error = "unsupported category"
	if error.is_empty() and not raw.get("quality", "凡品") is String:
		error = "quality must be a string"
	if error.is_empty() and raw.get("category") not in ["book", "spell"] and MapItemQuality.level(raw.get("quality", "凡品")) == 0 and not (raw.get("category") == "key" and raw.get("quality", "凡品").is_empty()):
		error = "quality must name one of the seven item ranks"
	if error.is_empty():
		for effect in raw["effects"]:
			if not effect is Dictionary or not EffectSystem.validate_definition(effect):
				error = "unsupported or invalid effect"
				break
			if effect.get("effect") == "restore_over_time" and (int(raw.get("uses_per_unit", 0)) <= 0 or raw["effects"].size() != 1):
				error = "restoration requires a consumable with one effect"
		if error.is_empty() and raw.get("rule_version", 0) == 0 and int(raw.get("uses_per_unit", 0)) > 0 and (raw["effects"].size() != 1 or raw["effects"][0].get("effect") not in ["restore_over_time", "restore_ticks", "cleanse_toxin"]):
			error = "consumables require one supported recovery or cleansing effect"
	if error.is_empty():
		error = T01Definition.runtime_error(raw)
	if not error.is_empty():
		return _reject(raw, error + " " + str(raw.get("combat", {}).get("source_location", "")))
	if raw.get("element", "base.element.none") != "base.element.none" and not _elements.has(raw.get("element")):
		return _reject(raw, "unknown item element")
	if raw.get("rule_version", 0) == 1:
		var combo: Dictionary = raw.combat.get("multi_hit", {})
		if combo.has("final_element") and not _elements.has(combo.final_element):
			return _reject(raw, "unknown final strike element")
	_items[raw["id"]] = ItemData.new(raw)
	return true

func register_enemy(raw: Dictionary) -> bool:
	if raw.has("art_profile"):
		if not raw.art_profile is String or not _enemy_art.has(raw.art_profile):
			return _reject(raw, "unknown enemy art profile")
		if raw.has("portrait") or raw.has("portrait_includes_frame") or raw.has("portrait_frame") or raw.has("board_layout"):
			return _reject(raw, "enemy art fields must live in the referenced profile")
		raw = raw.duplicate(true)
		var art: Dictionary = _enemy_art[raw.art_profile]
		for field in ["portrait", "portrait_includes_frame", "board_layout"]: raw[field] = art[field]
		if art.has("portrait_frame"): raw["portrait_frame"] = art.portrait_frame
		# Runtime definitions remain self-contained and can be reused as fixtures.
		raw.erase("art_profile")
	var error := _validate_identity(raw)
	if error.is_empty() and not _elements.has(raw.get("element", "base.element.none")):
		error = "unknown enemy element"
	if error.is_empty() and not raw.get("battle_enabled", true) is bool:
		error = "battle_enabled must be boolean"
	if error.is_empty() and not raw.get("immediate_retreat", false) is bool:
		error = "immediate_retreat must be boolean"
	if error.is_empty() and raw.has("battle_time_limit_seconds") and (not _positive_integer(raw.battle_time_limit_seconds) or raw.battle_time_limit_seconds > 86400):
		error = "battle_time_limit_seconds must be an integer from 1 to 86400"
	if error.is_empty() and raw.has("presentation"):
		error = EnemyPresentation.validation_error(raw.presentation, raw.get("battle_enabled", true))
	if error.is_empty() and raw.has("encounter_descriptions"):
		if not raw.encounter_descriptions is Array or raw.encounter_descriptions.is_empty():
			error = "encounter descriptions must be a nonempty array"
		else:
			for line: Variant in raw.encounter_descriptions:
				if not line is String or line.strip_edges().is_empty(): error = "invalid encounter description"
	var rewards: Variant = raw.get("progression_rewards", {})
	if error.is_empty(): error = progression_rewards_error(rewards)
	if error.is_empty() and raw.get("innate_armor_type", "无甲") not in ["无甲", "轻甲", "重甲", "灵甲"]:
		error = "invalid innate armor type"
	for stat in ["innate_armor_capacity", "innate_barrier_capacity", "initial_armor"]:
		if error.is_empty() and not _nonnegative_integer(raw.get(stat, 0)):
			error = stat + " must be a nonnegative integer"
	if error.is_empty():
		var starting_capacity := int(raw.get("innate_armor_capacity", 0))
		if raw.get("loadout", []) is Array:
			for entry: Variant in raw.get("loadout", []):
				if entry is Dictionary and _items.has(entry.get("item_id", "")): starting_capacity += _items[entry.item_id].armor_capacity
		if raw.get("initial_armor", 0) > starting_capacity: error = "initial armor exceeds equipped capacity"
	if error.is_empty() and not raw.get("initialize_equipped_full", false) is bool: error = "initialize_equipped_full must be boolean"
	if error.is_empty() and not _positive_integer(raw.get("max_hp")):
		error = "max_hp must be a positive integer <= 1 billion"
	if error.is_empty():
		for stat in ["max_stamina", "max_spirit"]:
			if not _nonnegative_integer(raw.get(stat, 0)):
				error = stat + " must be a nonnegative integer"
		if not raw.get("portrait", "") is String:
			error = "portrait must be a resource path string"
	if not error.is_empty():
		return _reject(raw, error)
	_enemies[raw["id"]] = raw.duplicate(true)
	return true

static func progression_rewards_error(rewards: Variant) -> String:
	if not rewards is Dictionary: return "progression_rewards must be an object"
	for key: Variant in rewards:
		if key not in ["cultivation", "experience"] or not _nonnegative_integer(rewards[key]):
			return "progression reward must be a known nonnegative integer"
	return ""

func _validate_identity(raw: Dictionary) -> String:
	if not raw.get("id") is String or str(raw.get("id", "")).split(".").size() < 3:
		return "id must be a namespaced string, e.g. base.test.dummy"
	for part in str(raw["id"]).split("."):
		if part.is_empty() or not part.is_valid_identifier() or part != part.to_lower():
			return "id segments must be lowercase identifiers"
	if _elements.has(raw["id"]) or _traits.has(raw["id"]) or _items.has(raw["id"]) or _enemies.has(raw["id"]) or _characters.has(raw["id"]) or _boards.has(raw["id"]) or _cultivation.has(raw["id"]):
		return "duplicate content ID"
	if not raw.get("name") is String or str(raw.get("name", "")).strip_edges().is_empty():
		return "name must be a nonempty string"
	return ""

static func _positive_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) > 0.0

static func _positive_integer(value: Variant) -> bool:
	return _positive_number(value) and float(value) <= 1_000_000_000.0 and float(value) == floor(float(value))

static func _nonnegative_integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 0 and float(value) <= 1_000_000_000.0 and float(value) == floor(float(value))

func _reject(raw: Dictionary, message: String) -> bool:
	errors.append("%s: %s" % [str(raw.get("id", "<missing id>")), message])
	return false

func _load_directory(path: String, kind: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		errors.append("Missing content directory: " + path)
		return
	var files := DirAccess.get_files_at(path)
	files.sort()
	for file_name in files:
		if file_name.get_extension().to_lower() != "json":
			continue
		var full_path := path.path_join(file_name)
		var file := FileAccess.open(full_path, FileAccess.READ)
		if file == null:
			errors.append("Cannot read: " + full_path)
			continue
		var json := JSON.new()
		if json.parse(file.get_as_text()) != OK:
			errors.append("%s:%d %s" % [full_path, json.get_error_line(), json.get_error_message()])
			continue
		if not json.data is Dictionary:
			errors.append("Expected JSON object: " + full_path)
			continue
		if kind == "element":
			register_element(json.data)
		elif kind == "trait":
			register_trait(json.data)
		elif kind == "item":
			# Production files must declare rarity; register_item keeps the legacy
			# default only for programmatically constructed fixtures/extensions.
			if not json.data.has("quality"):
				errors.append("Item requires explicit quality: " + full_path)
				continue
			register_item(json.data)
		elif kind == "character":
			register_character(json.data)
		elif kind == "board":
			register_board(json.data)
		elif kind == "cultivation":
			register_cultivation(json.data)
		else:
			register_enemy(json.data)
