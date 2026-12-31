class_name MapLoadoutState
extends RefCounted

const RESPAWN_RULES = preload("res://scripts/map/map_respawn_rules.gd")
const Achievements = preload("res://scripts/core/game_achievements.gd")
const TEST_SPELL_GRANT := "test.combat_spells.20261019"
const DIECUIFENG := "base.map.quyu.diecuifeng"
const OLD_HOUTULING_POINT := DIECUIFENG + ".point.n35"
const HOUTULING_POINT := DIECUIFENG + ".point.n10"
const OLD_NORTH_STREET := "base.map.quyu.qingshizhen.point.n08"
const NORTH_STREET_STEPS := "base.map.quyu.qingshizhen.point.n06"
const SHRINE_STEPS := {
	"base.map.quyu.wumingjiuci.point.n19": "base.map.quyu.wumingjiuci.point.n18",
	"base.map.quyu.wumingjiuci.point.n21": "base.map.quyu.wumingjiuci.point.n08",
}
const SHRINE_LANDING := "base.map.quyu.wumingjiuci.point.n20"

signal changed
signal interaction(kind: String)
signal board_equipped
signal item_placed(instance_id: String)
signal board_limit_reached(message: String)
signal formations_changed
signal map_shortcuts_changed
signal book_change_saved(path: String, saved_revision: int)

const MapShortcuts = preload("res://scripts/map/map_shortcut_state.gd")
const BAG_CAPACITY_VERSION := 2
const BOOK_ADMISSION_COST := 200
var map_shortcuts: Dictionary = {}
var is_test_save := false
var new_game_version := 0 # Explicit formal creation; old developer saves keep their prior defaults.
var guide_id := "" # Only issued at character creation. Legacy saves never opt in on restore.
var test_allow_overcapacity_running := false
var test_preview_all_techniques := false
var test_allow_all_boards := false

func _init() -> void:
	changed.connect(sync_map_shortcuts)

func sync_map_shortcuts() -> void:
	if MapShortcuts.sync(self): map_shortcuts_changed.emit()

func admitted_technique_books() -> Dictionary:
	return knowledge.admitted_books(registry.library)

func can_preview_all_techniques() -> bool:
	return is_test_save and test_preview_all_techniques

func book_admission_error(book_id: String) -> String:
	if inventory.locked: return "当前不能领悟功法。"
	if not registry.library.books.has(book_id) or book_id not in carried_owned().values(): return "储物袋中没有该功法书。"
	if knowledge.is_admitted(book_id): return "该功法已领悟。"
	if int(growth.get("experience",0)) < BOOK_ADMISSION_COST: return "历练不足。"
	return ""

const CompanionGrowth = preload("res://scripts/core/companion_growth.gd")
var companion_growth: Dictionary = {}

func companion_members() -> Array[String]:
	return preload("res://scripts/core/companion_roster.gd").members(narrative)

func map_shortcut_available(action: String) -> bool:
	if action=="map_companions": return not companion_members().is_empty()
	if action=="map_breakthrough": return preload("res://scripts/map/map_breakthrough_access.gd").can_open(self)
	if action=="map_techniques": return can_preview_all_techniques() or not admitted_technique_books().is_empty()
	var entry := MapShortcuts.entry_for_action(action)
	return entry.is_empty() or entry.id in map_shortcuts.get("unlocked",[])

func mark_map_shortcut_read(action: String) -> bool:
	var entry := MapShortcuts.entry_for_action(action)
	if entry.is_empty() or entry.id not in map_shortcuts.get("unread",[]): return false
	map_shortcuts.unread.erase(entry.id)
	revision+=1
	map_shortcuts_changed.emit()
	return true

func set_map_shortcuts_collapsed(collapsed: bool) -> void:
	if bool(map_shortcuts.get("collapsed",false))==collapsed: return
	map_shortcuts.collapsed=collapsed
	revision+=1
	map_shortcuts_changed.emit()

func unlock_map_shortcut(id: String) -> void:
	if not id.begins_with("base.map_shortcut.") or id in map_shortcuts.get("unlocked",[]): return
	sync_map_shortcuts()
	if id in map_shortcuts.unlocked: return
	map_shortcuts.unlocked.append(id)
	if id not in map_shortcuts.unread: map_shortcuts.unread.append(id)
	revision+=1
	map_shortcuts_changed.emit()

func notify_map_shortcut(id: String) -> void:
	# Extension hook for future entry types with their own authoritative facts.
	if not id.begins_with("base.map_shortcut."): return
	sync_map_shortcuts()
	if id in map_shortcuts.unread: return
	map_shortcuts.unread.append(id)
	revision+=1
	map_shortcuts_changed.emit()

var registry: ContentRegistry
var cultivation_rank_id := "base.cultivation.mortal"
var board: BoardLayout
var inventory: InventoryState
var storage := SharedStorage.new()
var knowledge := CultivationKnowledge.new()
var growth: Dictionary = {}
var achievements: Dictionary = Achievements.initial()
var records: Dictionary = {}
var revision := 0
var formations: Array[Dictionary] = []
var formation_icons: Array[String] = []
var _owned: Dictionary = {}
var _seed_owned: Dictionary = {}
var granted_rewards: Dictionary = {}
var battle_rewards: Dictionary = {}
var chest_offers: Dictionary = {}
var chest_cooldowns: Dictionary = {}
var gathering_offers: Dictionary = {}
var gathering_introduced: Dictionary = {}
var shop_stocks: Dictionary = {}
var map_visited: Dictionary = {}
var map_location: Dictionary = {}
var map_previous_location: Dictionary = {}
var content_grants: Dictionary = {"t01.115.v1": true, "qinglan.boards.v1": true, "starter.bag.v1": true}
var calendar: Dictionary = {}
# One-shot notification from disk hydration, never serialized or transferred.
var bonus_load_notice := ""
var lodging_bonus: Dictionary = {}
var food_bonus: Dictionary = {}
var narrative: Dictionary = DialogueJournal.initial()
var quests: Dictionary = QuestState.initial(0)
var quest_tracking: Dictionary = QuestTracking.initial()
var encounter_cooldowns: Dictionary = {}
var storage_capacity_rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/storage_capacity.json"))
var bag_capacity: int = int(storage_capacity_rules.starting_capacity)
var spirit_stones: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json")).spirit_stones)
var purchase_serial := 0
var unit_enhancements: Dictionary = {} # Stable unit ID -> level; absent means zero.
var warehouses: Dictionary = {} # warehouse_id -> {unit_id: item_id}; owned, not carried.
var warehouse_rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/warehouses.json"))
var _rng := RandomNumberGenerator.new()

# Explicitly retired test definitions only; unrelated unknown save IDs still fail.
const RETIRED_VARIANT_BASES := ["qingshi_short_sword", "hunting_bow", "short_iron_hammer", "coarse_cloth_armor", "old_iron_helmet", "round_wood_shield"]

static func is_retired_variant(instance_id: String, item_id: String) -> bool:
	for base in RETIRED_VARIANT_BASES:
		for suffix in ["a", "b", "c"]:
			var retired := "base.map_item.%s_%s" % [base, suffix]
			if item_id == retired and instance_id == "owned.%s.0" % retired:
				return true
	return false

static func valid_map_location(value: Variant) -> bool:
	if not value is Dictionary: return false
	if value.is_empty(): return true
	return value.size() == 2 and value.get("map_id") is String and value.get("point_id") is String and value.map_id.begins_with("base.map.") and value.map_id.length() <= 128 and value.point_id.begins_with(value.map_id + ".point.") and value.point_id.length() > value.map_id.length() + 7 and value.point_id.length() <= 256

static func normalized_map_location(value: Dictionary) -> Dictionary:
	var location := value.duplicate()
	# The herb event moved to an existing junction. Preserve its original event ID.
	if location.get("map_id") == DIECUIFENG and location.get("point_id") == OLD_HOUTULING_POINT:
		location.point_id = HOUTULING_POINT
	if SHRINE_STEPS.has(location.get("point_id")):
		location.point_id = SHRINE_LANDING
	# N08 is now the isolated hilltop. The old street stop moved to the steps.
	if location.get("point_id") == OLD_NORTH_STREET:
		location.point_id = NORTH_STREET_STEPS
	# The removed riverside board now resumes at the neighbouring surviving board.
	if location.get("map_id") == "base.map.quyu.qingshizhen" and location.get("point_id") == "base.map.quyu.qingshizhen.point.n21":
		location.point_id = "base.map.quyu.qingshizhen.point.n18"
	# The old alchemy courtyard was removed; resume at its new service location.
	if location.get("map_id") == "base.map.quyu.qingshizhen" and location.get("point_id") == "base.map.quyu.qingshizhen.point.n12":
		location.point_id = "base.map.quyu.qingshizhen.point.n19"
	# The observatory and its retired branch resume at the last open plaza.
	if location.get("map_id") == "base.map.quyu.qinglanzong":
		if location.get("point_id") in ["base.map.quyu.qinglanzong.point.n16", "base.map.quyu.qinglanzong.point.n24", "base.map.quyu.qinglanzong.point.n25"]:
			location.point_id = "base.map.quyu.qinglanzong.point.n15"
		# R20 is reserved. Resume at its open end without erasing N28's visit.
		elif location.get("point_id") == "base.map.quyu.qinglanzong.point.n28":
			location.point_id = "base.map.quyu.qinglanzong.point.n12"
	return location

func set_map_location(map_id: String, point_id: String) -> bool:
	var value := {"map_id": map_id, "point_id": point_id}
	if not valid_map_location(value) or map_location == value: return false
	map_previous_location = map_location.duplicate() if map_location.get("map_id","")==map_id else {}
	map_location = value
	var previous_revision := revision
	QuestState.arrived(self,map_id)
	var quest_updated := revision!=previous_revision
	revision += 1
	# Ordinary path movement need not rebuild UI; a revealed quest stage does.
	if quest_updated: changed.emit()
	# Breakthrough eligibility can change between two nodes of the same region.
	sync_map_shortcuts()
	return true

func visit_map_point(map_id: String, point_id: String) -> bool:
	if not point_id.begins_with(map_id + ".point."): return false
	var points: Array = map_visited.get(map_id, [])
	if point_id in points: return false
	var first_region_visit := points.is_empty()
	points.append(point_id)
	map_visited[map_id] = points
	revision += 1
	if first_region_visit: sync_map_shortcuts()
	# No inventory geometry changed; leave inventory UI rebuild signals alone.
	return true

func configure(content: ContentRegistry, layout: BoardLayout, definitions: Array) -> String:
	var calendar_error := WorldCalendar.configuration_error()
	if not calendar_error.is_empty(): return calendar_error
	calendar = WorldCalendar.initial()
	quests = QuestState.initial(WorldCalendar.current_day(calendar))
	quest_tracking = QuestTracking.initial()
	registry = content
	cultivation_rank_id = _default_rank()
	board = layout
	inventory = InventoryState.for_board(registry, board)
	var ui: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json"))
	for option: Dictionary in ui.get("formation_icons", []):
		formation_icons.append(option.icon)
	_rng.randomize()
	for record: Dictionary in definitions:
		if not preload("res://scripts/map/map_gathering_tools.gd").valid_definition(record):
			return "采集辅助器具配置无效。"
		if record.category in ["book", "spell"] or record.get("reading_only", false):
			var book: ItemData = registry.get_item(record.id)
			if book == null or book.display_name != record.name:
				return "功法物品未注册：" + String(record.id)
			records[record.id] = record.duplicate(true)
			continue
		if not preload("res://scripts/map/map_buff_bonuses.gd").valid(record.get("buff_bonuses", {})):
			return "物品常驻增益加成无效。"
		if record.category not in ["weapon", "armor", "artifact", "pill", "throwable", "talisman", "plant", "beast", "mineral", "board", "food", "key", "misc", "pill_recipe"]:
			return "此物品尚未接入行囊战斗：" + String(record.name)
		var role_error := preload("res://scripts/data/artifact_role.gd").validation_error(record)
		if not role_error.is_empty(): return role_error
		if record.get("rule_version", 0) == 0 and record.category in ["artifact", "pill"] and (not record.get("effects") is Array or not ContentRegistry._positive_number(record.get("cooldown"))):
			return "法器／丹药缺少战斗效果或轮转：" + String(record.name)
		var raw := {
			"id": record.id, "name": record.name, "type": record.category, "category": record.category,
			"quality": record.quality, "tags": [record.get("subcategory", "")],
			"size": [record.footprint_columns, record.footprint_rows], "icon": record.icon,
			"cooldown": record.cooldown, "stamina_cost": record.get("base_stamina_cost", 0), "spirit_cost":record.get("spirit_cost",0), "training":record.get("training",false),
			"effects": []
		}
		if record.get("rule_version", 0) == 1:
			raw = T01Definition.item_record(record)
		elif record.category == "armor":
			raw.armor_capacity = record.armor_capacity
			raw.armor_type = record.get("armor_type", "")
			raw.armor_slot = record.subcategory
			raw.effects.append({"trigger": "on_activate", "effect": "restore_armor", "value": record.armor_gain})
		elif record.category == "weapon":
			raw.tags.append(record.damage_type)
			raw.effects.append({"trigger": "on_activate", "effect": "damage", "value": record.base_damage, "damage_type": record.damage_type})
		else:
			raw.effects = record.effects.duplicate(true)
			raw.uses_per_unit = record.get("uses_per_unit", 0)
		preload("res://scripts/data/artifact_role.gd").append_tag(raw.tags, record)
		if record.get("key_item",false): raw.tags.append("关键物品")
		if record.category=="key":
			raw.combat = {"description":record.get("description",""),"flavor_description":record.get("flavor_description","")}
		if record.category == "food":
			if not MapFood.valid_definition(record.get("food")): return "食品效果无效。"
			raw.combat = {"description": MapFood.effect_text(record), "flavor_description": record.get("description", "")}
		if record.get("training",false):
			raw.combat=record.duplicate(true)
		if record.category == "board":
			if registry.get_board(record.get("board_layout", "")) == null or registry.get_cultivation(record.get("required_cultivation", "")).is_empty():
				return "阵盘引用或境界无效。"
			raw.combat = {"description": board_description(record, registry.get_board(record.board_layout), registry.get_cultivation(record.required_cultivation))}
			raw.tags = [record.get("board_level", registry.get_cultivation(record.required_cultivation).name)]
			if not String(record.get("faction", "")).is_empty(): raw.tags.append(record.faction)
		if not registry.register_item(raw):
			return "行囊物品无效：" + String(record.name) + "\n" + "\n".join(registry.errors)
		records[record.id] = record.duplicate(true)
		for index in (int(record.quantity) if record.get("grant_on_start", true) else 0):
			var id := "owned.%s.%d" % [record.id, index]
			_owned[id] = String(record.id)
			storage.put(_unit(id, record.id))
	for record: Dictionary in definitions:
		if not record.has("paired_armor_bonus"): continue
		var partner: Dictionary = records.get(record.paired_armor_bonus.item_id, {})
		if partner.get("category") != "armor" or partner.get("quality") != record.quality:
			return "搭配特性须指定同品级防具：" + String(record.name)
	_seed_owned = _owned.duplicate()
	_refresh_key_item_status()
	inventory._registry = registry
	return ""

func _refresh_key_item_status() -> void:
	var updates: Array[Dictionary] = []
	var realm := int(registry.get_cultivation(cultivation_rank_id).order)
	for id: String in records:
		var record: Dictionary = records[id]
		if not record.has("quest_until_realm") and not record.has("key_until_scene") and not record.has("story_identity"): continue
		var protected: bool = record.get("key_item",false)
		var description: String = record.get("description", "")
		var display_name: String = record.name
		if record.has("quest_until_realm"):
			protected = realm<int(record.quest_until_realm)
			description = record.quest_description if protected else record.unlocked_description
		if record.has("key_until_scene"):
			var condition: Dictionary = record.key_until_scene
			protected = condition.scene not in quests.get(condition.quest_id, {}).get("done", [])
		if record.has("story_identity"):
			var identity: Dictionary = record.story_identity
			var version: Dictionary = identity.after if narrative.get("flags",{}).get(identity.flag,false) else identity.before
			display_name = version.name
			description = version.description
			var note: Dictionary = identity.get("note_after_scene",{})
			if not note.is_empty() and note.scene in quests.get(note.quest_id,{}).get("done",[]):
				description += note.text
		if record.get("key_item",false)==protected and record.get("description", "")==description and record.name==display_name: continue
		if updates.is_empty(): records = records.duplicate()
		record = record.duplicate(true)
		record.key_item = protected
		record.name = display_name
		record.description = description
		records[id] = record
		var tags: Array = [record.subcategory]
		preload("res://scripts/data/artifact_role.gd").append_tag(tags, record)
		if protected and "关键物品" not in tags: tags.append("关键物品")
		var updated_raw := registry.get_item(id).raw_data.duplicate(true)
		updated_raw.merge({"id":id,"name":record.name,"type":record.category,"category":record.category,
			"quality":record.quality,"tags":tags,"size":[record.footprint_columns,record.footprint_rows],
			"icon":record.icon,"cooldown":record.cooldown,"stamina_cost":record.get("base_stamina_cost",0),
			"spirit_cost":record.get("spirit_cost",0),"training":record.get("training",false),
			"effects":record.effects,"uses_per_unit":record.get("uses_per_unit",0),
			"combat":record.duplicate(true)}, true)
		updates.append(updated_raw)
	if not updates.is_empty(): registry = registry.with_item_overrides(updates)

static func board_description(record: Dictionary, layout: BoardLayout, rank: Dictionary) -> String:
	var lines: PackedStringArray = [record.get("origin_description", record.get("description", "")), "适用境界：%s及以上。" % rank.name]
	if layout.quality_level > 0: lines.append(layout.quality_description())
	var resources: PackedStringArray = []
	var resource_names := {"hp": "气血", "stamina": "体力", "spirit": "灵力"}
	for key: String in resource_names:
		var bonus := layout.resource_bonus(key)
		if bonus != 0: resources.append("%s+%s" % [resource_names[key], EffectSystem.number_text(bonus)])
	if not resources.is_empty(): lines.append("状态上限：%s。" % "，".join(resources))
	var buffs: PackedStringArray = []
	var debuffs: PackedStringArray = []
	for status: String in layout.status_capacity_bonuses:
		var bonus := layout.status_capacity_bonus(status)
		if bonus <= 0: continue
		var target := buffs if T01Definition.is_buff(status) else debuffs
		target.append("%s+%d" % [status, bonus])
	if not buffs.is_empty(): lines.append("增益上限：%s。" % "，".join(buffs))
	if not debuffs.is_empty(): lines.append("减益上限：%s。" % "，".join(debuffs))
	return "\n".join(lines)

func has_reward(reward_id: String) -> bool:
	return granted_rewards.has(reward_id)

func owns_item(item_id: String) -> bool:
	return _owned.find_key(item_id) != null

func buff_bonus_totals(rank: Dictionary = {}) -> Dictionary:
	var equipped: Array = []
	for entry: Dictionary in inventory.get_instances():
		equipped.append(EquipmentEnhancement.record(records[entry.item_id], EquipmentEnhancement.level(entry)))
	var totals := preload("res://scripts/map/map_buff_bonuses.gd").sum_sources(rank, board.buff_bonuses, equipped)
	var linked := T01CombatRules.inventory_link_bonus(inventory, registry)
	totals.armor += linked.capacity
	totals.shield += linked.barrier_capacity
	return totals

func reward_candidate(reward: Dictionary) -> Dictionary:
	var candidate := MapLoadoutState.new()
	candidate.registry = registry
	candidate.cultivation_rank_id = cultivation_rank_id
	candidate.board = board
	candidate.records = records.duplicate(true)
	candidate.storage_capacity_rules = storage_capacity_rules.duplicate(true)
	candidate.warehouse_rules = warehouse_rules.duplicate(true)
	candidate._seed_owned = _seed_owned.duplicate()
	candidate.formation_icons = formation_icons.duplicate()
	var error := candidate.restore(snapshot())
	if error.is_empty():
		error = candidate.add_reward(reward)
	return {"state": candidate, "error": error}

# Numeric saves used JSON numbers. New large balances are written as decimal
# strings so a JSON double can never merge two adjacent amounts.
const JSON_SAFE_STONES := 9007199254740991
const MAX_INTEGER := 9223372036854775807

static func read_stones(value: Variant) -> int:
	if value is int: return value
	if value is float and value>=0 and value<=JSON_SAFE_STONES and floor(value)==value: return int(value)
	if value is String and value.is_valid_int():
		var amount := int(value)
		if amount>=0 and str(amount)==value: return amount
	return -1

func can_credit_stones(amount: int) -> bool:
	return amount>=0 and spirit_stones<=MAX_INTEGER-amount

# A receipt describes the original grant even if the player has since used the item.
static func receipt_matches(receipt: Variant, reward: Dictionary) -> bool:
	return receipt is Dictionary and receipt.get("item_id") == reward.item_id and receipt.get("quantity") == reward.quantity

func reward_conflicts(reward: Dictionary) -> bool:
	return has_reward(reward.id) and not receipt_matches(granted_rewards[reward.id], reward)

func add_reward(reward: Dictionary) -> String:
	var test_replay: bool = reward.get("test_replay_on_restart", false)
	if has_reward(reward.get("id", "")) and not test_replay:
		return ""
	if test_replay and (not ContentRegistry._positive_integer(reward.get("test_storage_limit")) or reward.test_storage_limit > 10000):
		return "剧情奖励测试储物袋限额无效。"
	var next := snapshot()
	var grants: Dictionary = granted_rewards.duplicate(true)
	grants[reward.get("id", "")] = {"item_id": reward.get("item_id"), "quantity": reward.get("quantity")}
	next.granted_rewards = grants
	if reward.get("item_id") == MapGatheringRewards.SPIRIT_STONE_ID:
		if not ContentRegistry._positive_integer(reward.get("quantity")) or reward.quantity > 10000:
			return "灵石奖励数量无效。"
		if not can_credit_stones(int(reward.quantity)): return "灵石数值超出存档整数范围。"
		next.spirit_stones = spirit_stones + int(reward.quantity)
	if records.has(reward.get("item_id")) and ContentRegistry._positive_integer(reward.get("quantity")) and reward.quantity <= 10000:
		var amount := int(reward.quantity)
		if test_replay:
			var stored := 0
			for entry: Dictionary in storage.entries():
				if entry.item_id == reward.item_id:
					stored += entry.units.size()
			amount = mini(amount, maxi(0, int(reward.test_storage_limit) - stored))
		var index := 0
		for unused in amount:
			# Existing reward units may be equipped; never overwrite their IDs.
			if test_replay:
				while next.owned_units.has("reward.%s.%d" % [reward.id, index]):
					index += 1
			next.owned_units["reward.%s.%d" % [reward.id, index]] = reward.item_id
			index += 1
	return restore(next, true)

func _unit(id: String, item_id: String, levels: Variant = null) -> Dictionary:
	var source: Dictionary = unit_enhancements if levels == null else levels
	return {"instance_id": id, "item_id": item_id, "units": [{"id": id, "uses_left": registry.get_item(item_id).uses_per_unit, "enhancement_level":int(source.get(id, 0))}]}

func record_for_entry(entry: Dictionary) -> Dictionary:
	return EquipmentEnhancement.record(records.get(entry.get("item_id", entry.get("id", "")), {}), EquipmentEnhancement.level(entry))

func selection_record(selection: String) -> Dictionary:
	if records.has(selection): return records[selection].duplicate(true)
	var stored := storage.get_entry(selection)
	if not stored.is_empty(): return record_for_entry(stored)
	var item_id: String = _owned.get(selection, "")
	if item_id.is_empty() or not records.has(item_id): return {}
	return EquipmentEnhancement.record(records[item_id], int(unit_enhancements.get(selection, 0)))

func storage_records() -> Array:
	var result: Array = []
	for entry in storage.entries():
		var record: Dictionary = record_for_entry(entry)
		record.quantity = entry.units.size()
		record.storage_id = entry.instance_id
		record.identified = can_use_item(entry.item_id)
		apply_book_presentation(record)
		if record.category == "board": record.active_board = record.board_layout == board.id
		result.append(record)
	return result

func apply_book_presentation(record: Dictionary) -> void:
	if record.category != "book": return
	if record.get("reading_only",false): return
	if registry == null or not registry.library.books.has(record.id): return
	var stage := knowledge.level(record.id)
	var quality := MapItemQuality.book_background_quality(int(registry.library.books[record.id].max_level), stage)
	record.book_level = stage
	record.book_card_quality = quality
	record.mastery_caption = CultivationDescription.mastery_caption(stage, knowledge.is_admitted(record.id))
	record.card_frame = "" if quality.is_empty() else MapItemQuality.background_path(quality)
	record.card_border_color = "777f8a" if quality.is_empty() else MapItemQuality.color(quality).to_html()
	record.progress_current = knowledge.practice_value(record.id)
	record.progress_target = CultivationGrowth.book_target(registry.library,knowledge,record.id)/100.0

func branch_learning_error(book_id: String, stage: int, choice: String) -> String:
	if inventory.locked: return "当前不能学习功法。"
	var book: Dictionary = registry.library.books.get(book_id, {})
	if book.get("max_level", 0) != 5 or stage < 1 or stage > 5: return "无效的功法重数。"
	if not knowledge.is_admitted(book_id): return "请先领悟功法书。"
	if int(growth.get("realm", 0)) < stage or knowledge.level(book_id) < stage: return "尚未完成第%d重修炼。" % stage
	if not knowledge.branch(book_id, stage).is_empty(): return "该重已强化。"
	if choice.begins_with("ui.enhancement."): return "该强化尚未开放，仅可查看。"
	return registry.library.branch_unavailable_reason(book_id, stage, choice)

func combat_learning_error(book_id: String, stage: int, choice: String) -> String:
	if inventory.locked: return "当前不能学习功法。"
	if not registry.library.books.has(book_id) or registry.library.books[book_id].max_level != 8 or stage < 1 or stage > 8:
		return "无效的战斗功法重数。"
	if not knowledge.is_admitted(book_id): return "请先领悟功法书。"
	if int(growth.get("realm", 0)) < ceili(stage / 2.0): return "境界不足。"
	if knowledge.level(book_id) < stage: return "尚未完成第%d重修炼。" % stage
	if stage % 2 == 1:
		if not choice.is_empty(): return "该重没有强化分支。"
		if knowledge.has_spell_rank(book_id, stage): return "该法术已领悟。"
	else:
		if not knowledge.has_spell_rank(book_id, stage - 1): return "请先学习对应法术。"
		if not knowledge.branch(book_id, stage).is_empty(): return "该重已强化。"
		var reason := registry.library.branch_unavailable_reason(book_id, stage, choice)
		if not reason.is_empty(): return reason
	var cost := CultivationGrowth.combat_learning_cost(stage)
	if cost.is_empty(): return CultivationGrowth.INVALID_LEARNING_COST
	if int(growth.get("experience", 0)) < cost.experience: return "历练不足。"
	if spirit_stones < cost.stones: return "灵石不足。"
	return ""

func sync_learned_spells(book_id := "", rank := 0) -> void:
	# The ownership ledger includes the board and all warehouses. Preview
	# permissions alone never create units.
	if knowledge.learned.is_empty(): return
	for id in knowledge.learned_spells(registry.library):
		var spell: Dictionary = registry.library.spells[id]
		if not book_id.is_empty() and (spell.book_id != book_id or int(spell.learned_at_book_level) != rank): continue
		if _owned.find_key(id) != null: continue
		var base_id := "learned." + id
		var unit_id := base_id
		var suffix := 0
		while _owned.has(unit_id):
			suffix += 1
			unit_id = "%s.%d" % [base_id, suffix]
		storage.put(_unit(unit_id, id))
		_owned[unit_id] = id

func storage_capacity_limit() -> int:
	if new_game_version > 0: return bag_capacity
	var test_limit := int(storage_capacity_rules.get("test_capacity_override", 0))
	return test_limit if test_limit > 0 else bag_capacity

func storage_over_capacity() -> bool:
	return storage_used_slots() > storage_capacity_limit()

func storage_blocks_running() -> bool:
	return storage_over_capacity() and not (is_test_save and test_allow_overcapacity_running)

func warehouse_records(id: String) -> Array:
	var grouped := SharedStorage.new()
	for unit_id: String in warehouses.get(id, {}):
		grouped.put(_unit(unit_id, warehouses[id][unit_id]))
	var result: Array = []
	for entry: Dictionary in grouped.entries():
		var record: Dictionary = record_for_entry(entry)
		record.quantity = entry.units.size()
		record.storage_id = entry.instance_id
		record.identified = can_use_item(entry.item_id)
		apply_book_presentation(record)
		result.append(record)
	return result

func warehouse_capacity_limit(id: String) -> int:
	return int(warehouse_rules.get(id, {}).get("capacity", 100))

func warehouse_capacity_error(id: String, projected: Dictionary) -> String:
	var before := warehouse_used_slots(warehouses.get(id, {}))
	var after := warehouse_used_slots(projected)
	var limit := warehouse_capacity_limit(id)
	return "仓库容量不足（上限%d种），请先取出物品。" % limit if after > maxi(limit, before) else ""

static func warehouse_used_slots(units: Dictionary) -> int:
	var kinds := {}
	for item_id: String in units.values(): kinds[item_id] = true
	return kinds.size()

func carried_owned() -> Dictionary:
	var result := _owned.duplicate()
	for units: Dictionary in warehouses.values():
		for unit_id: String in units: result.erase(unit_id)
	return result

func ordinary_acquisition_allowed(item_id: String) -> bool:
	if records.get(item_id, {}).has("key_until_scene"): return not is_key_item(item_id)
	var flag: String = records.get(item_id,{}).get("acquisition_flag","")
	return flag.is_empty() or narrative.flags.get(flag,false)

func is_key_item(item_id: String) -> bool:
	var record := selection_record(item_id)
	return record.get("category") == "key" or record.get("key_item", false)

func warehouse_deposit_error(item_id: String) -> String:
	if not records.has(item_id): return "仓库或物品无效。"
	if is_key_item(item_id): return "关键物品不能存入仓库。"
	if records[item_id].get("board_layout", "") == board.id: return "正在使用的阵盘不能存入仓库。"
	return ""

func transfer_warehouse(id: String, item_id: String, withdraw: bool, all_items: bool = false, quantity: int = -1) -> String:
	var selected := selection_record(item_id)
	var selected_level := int(selected.get("enhancement_level", 0))
	if not selected.is_empty(): item_id = selected.id
	if not warehouse_rules.has(id) or (not all_items and not records.has(item_id)): return "仓库或物品无效。"
	if inventory.locked: return "当前不能存取仓库。"
	if not all_items:
		if not withdraw:
			var restriction := warehouse_deposit_error(item_id)
			if not restriction.is_empty(): return restriction
		if quantity == 0 or quantity < -1: return "转移数量无效。"
		var available := 0
		var source := warehouse_records(id) if withdraw else storage_records()
		for record: Dictionary in source:
			if record.id == item_id and int(record.enhancement_level) == selected_level: available += int(record.quantity)
		if quantity > available: return "转移数量超过该侧当前拥有数量。"
	var next := snapshot()
	if not next.has("warehouses"): next.warehouses = {}
	if not next.warehouses.has(id): next.warehouses[id] = {}
	var moved := 0
	if withdraw:
		for unit_id: String in next.warehouses[id].keys():
			if not all_items and quantity > 0 and moved >= quantity: break
			if all_items or (next.warehouses[id][unit_id] == item_id and int(unit_enhancements.get(unit_id, 0)) == selected_level):
				next.warehouses[id].erase(unit_id)
				moved += 1
	else:
		for entry: Dictionary in storage.entries():
			if not all_items and (entry.item_id != item_id or EquipmentEnhancement.level(entry) != selected_level): continue
			# Only loose bag stacks move; the active board stays with the player.
			if all_items and not warehouse_deposit_error(entry.item_id).is_empty(): continue
			for unit: Dictionary in entry.units:
				if not all_items and quantity > 0 and moved >= quantity: break
				next.warehouses[id][unit.id] = entry.item_id
				moved += 1
	if moved == 0: return "该侧已没有此物品。"
	if next.warehouses[id].is_empty(): next.warehouses.erase(id)
	return restore(next, true)

func storage_used_slots() -> int:
	return bag_used_slots(storage, registry)

static func bag_used_slots(contents: SharedStorage, content_registry: ContentRegistry) -> int:
	return _count_bag_kinds(contents.quantities_by_item(), content_registry)

static func _count_bag_kinds(counts: Dictionary, content_registry: ContentRegistry) -> int:
	var used := 0
	for item_id: String in counts:
		if counts_toward_bag_capacity(content_registry.get_item(item_id)):
			used += 1
	return used

static func counts_toward_bag_capacity(item: ItemData) -> bool:
	if item == null: return true
	return item.category != "spell" and not item.is_key_item()

# Better bags update this durable value; the test override is not saved.
func set_bag_capacity(value: int) -> String:
	if value <= 0: return "储物袋容量须为正整数。"
	if bag_capacity == value: return ""
	bag_capacity = value
	revision += 1
	changed.emit()
	return ""

func _meets_board_rank(required_rank: String, allow_all: bool) -> bool:
	if allow_all or required_rank.is_empty(): return true
	var required := registry.get_cultivation(required_rank)
	return int(registry.get_cultivation(cultivation_rank_id).get("order", -1)) >= int(required.order)

func can_use_item(item_id: String, test_spells: bool = content_grants.get(TEST_SPELL_GRANT, false)) -> bool:
	if registry.get_item(item_id)!=null and int(registry.get_cultivation(cultivation_rank_id).get("order",0))<int(registry.get_item(item_id).combat.get("required_use_realm_order",0)): return false
	var item := registry.get_item(item_id)
	var tool: Dictionary = records.get(item_id, {}).get("gathering_tool", {})
	if not tool.is_empty():
		return int(registry.get_cultivation(cultivation_rank_id).get("order", -1)) >= int(tool.required_realm_order)
	if item != null and item.category in ["book","key"]: return true
	if item != null and item.category == "spell":
		return test_spells or knowledge.knows_spell(item.combat)
	if item != null and item.category == "board":
		return _meets_board_rank(records[item_id].required_cultivation, is_test_save and test_allow_all_boards)
	return item != null and MapItemQuality.usable(item.quality, registry.get_cultivation(cultivation_rank_id))

func select_board(item_id: String) -> String:
	if inventory.locked: return "当前不能更换阵盘。"
	var record: Dictionary = records.get(item_id, {})
	if record.get("category") != "board" or item_id not in carried_owned().values(): return "未随身携带此阵盘。"
	if not can_use_item(item_id): return "尚未达到此阵盘要求的境界。"
	var selected := registry.get_board(record.board_layout)
	if selected == board: return ""
	var fitted := inventory.refit(selected)
	var next_storage := SharedStorage.new()
	for entry: Dictionary in storage.entries(): next_storage.put(entry)
	for entry: Dictionary in fitted.overflow: next_storage.put(entry)
	board = selected
	inventory = fitted.inventory
	storage = next_storage
	revision += 1
	# The refit is committed. Notify observers before changed rebuilds the old view.
	board_equipped.emit()
	changed.emit()
	return ""

func drag_data(source: String, id: String, quantity: int = 1) -> Dictionary:
	var entry := storage.get_entry(id) if source == "storage" else inventory.get_instance(id)
	if entry.is_empty() or (source == "storage" and (records[entry.item_id].category == "book" or not registry.get_item(entry.item_id).key_equipment_allowed())):
		return {}
	return {"kind": "map_loadout", "owner": get_instance_id(), "revision": revision, "source": source, "id": id, "quantity": quantity}

func valid_drag(data: Variant) -> bool:
	return data is Dictionary and data.get("kind") == "map_loadout" and data.get("owner") == get_instance_id() and data.get("revision") == revision and data.get("source") in ["storage", "board"] and not drag_data(data.source, data.get("id", "")).is_empty()

func drag_entry(data: Variant) -> Dictionary:
	if not valid_drag(data):
		return {}
	return storage.peek_units(data.id, int(data.get("quantity", 1))) if data.source == "storage" else inventory.get_instance(data.id)

func can_place(data: Variant, cell: Vector2i) -> bool:
	return placement_kind(data, cell) != "invalid"

func placement_kind(data: Variant, cell: Vector2i) -> String:
	var entry := drag_entry(data)
	if entry.is_empty() or inventory.locked or not can_use_item(entry.item_id):
		return "invalid"
	if data.source == "board":
		if not inventory.swap_target(data.id, cell).is_empty(): return "swap"
		return "place" if inventory.can_move(data.id, cell) else "invalid"
	var item := registry.get_item(entry.item_id)
	if item.is_consumable():
		var matching := inventory.matching_stack(item.id, EquipmentEnhancement.level(entry))
		if entry.units.size() > 10:
			return "invalid"
		if not matching.is_empty():
			return "stack" if inventory.get_instance(matching).units.size() + entry.units.size() <= 10 else "invalid"
	if inventory.can_add_item(entry.instance_id, entry.item_id, cell): return "place"
	var displaced := inventory.replacement_target(entry, cell)
	if not displaced.is_empty():
		return "swap"
	return "invalid"

func place(data: Variant, cell: Vector2i) -> bool:
	var kind := placement_kind(data, cell)
	if kind == "invalid":
		interaction.emit("invalid")
		return false
	var placed_id: String = data.id
	if data.source == "board":
		if inventory.get_instance(data.id).cell == cell:
			interaction.emit("place")
			return true
		inventory.move_item(data.id, cell)
	else:
		var entry := drag_entry(data)
		if kind == "swap":
			var displaced := inventory.replace_item(entry, cell)
			if displaced.is_empty():
				interaction.emit("invalid")
				return false
			placed_id = entry.instance_id
			storage.take_units(data.id, entry.units.size())
			storage.put(displaced)
		else:
			# A stack can land on a different instance and cell than the request.
			placed_id = inventory.put(entry, cell)
			if placed_id.is_empty():
				interaction.emit("invalid")
				return false
			storage.take_units(data.id, entry.units.size())
	_commit()
	item_placed.emit(placed_id)
	return true

func equip_random(id: String, quantity: int = 1) -> bool:
	var data := drag_data("storage", id, quantity)
	var entry := drag_entry(data)
	if entry.is_empty():
		return false
	if not inventory.matching_stack(entry.item_id, EquipmentEnhancement.level(entry)).is_empty():
		return place(data, Vector2i.ZERO)
	var cells := inventory.available_cells(entry.item_id)
	if cells.is_empty():
		var reason := inventory.quality_error(registry.get_item(entry.item_id))
		if not reason.is_empty(): board_limit_reached.emit(reason)
		interaction.emit("invalid")
		return false
	return place(data, cells[_rng.randi_range(0, cells.size() - 1)])

func can_take_back(data: Variant) -> bool:
	return valid_drag(data) and data.source == "board" and not inventory.locked

func take_back(data: Variant) -> bool:
	if not can_take_back(data):
		interaction.emit("invalid")
		return false
	storage.put(inventory.take(data.id))
	_commit()
	return true

func _commit() -> void:
	revision += 1
	changed.emit()
	interaction.emit("place")

func snapshot() -> Dictionary:
	sync_map_shortcuts()
	var result := layout_snapshot()
	result.map_shortcuts=map_shortcuts.duplicate(true)
	result.is_test_save=is_test_save
	if new_game_version > 0: result.new_game_version = new_game_version
	if not guide_id.is_empty(): result.guide_id = guide_id
	result.achievements=achievements.duplicate(true)
	if is_test_save and test_allow_overcapacity_running: result.test_allow_overcapacity_running = true
	if can_preview_all_techniques(): result.test_preview_all_techniques = true
	if is_test_save and test_allow_all_boards: result.test_allow_all_boards = true
	result.version = 2
	if not growth.is_empty():
		result.growth = growth.duplicate(true)
	elif new_game_version == 0 and cultivation_rank_id != _default_rank():
		result.growth = _growth_for_rank(cultivation_rank_id)
	if result.has("growth") or not knowledge.learned.is_empty() or not knowledge.practice.is_empty():
		result.learning = knowledge.snapshot()
	result.bag_capacity = bag_capacity
	result.bag_capacity_version = BAG_CAPACITY_VERSION
	result.spirit_stones = spirit_stones
	result.purchase_serial = purchase_serial
	if not shop_stocks.is_empty(): result.shop_stocks = shop_stocks.duplicate(true)
	result.respawn_rules_version = RESPAWN_RULES.VERSION
	if not calendar.is_empty(): result.calendar = calendar.duplicate(true)
	if not lodging_bonus.is_empty(): result.lodging_bonus = lodging_bonus.duplicate(true)
	if not food_bonus.is_empty(): result.food_bonus = food_bonus.duplicate(true)
	result.narrative = narrative.duplicate(true)
	if not companion_members().is_empty():
		result.companion_growth = CompanionGrowth.normalized(companion_growth, narrative)
	result.quests = quests.duplicate(true)
	result.quest_tracking = quest_tracking.duplicate(true)
	if not map_previous_location.is_empty(): result.map_previous_location = map_previous_location.duplicate()
	if not encounter_cooldowns.is_empty(): result.encounter_cooldowns = encounter_cooldowns.duplicate(true)
	result.owned_units = {}
	if not warehouses.is_empty(): result.warehouses = warehouses.duplicate(true)
	for units: Dictionary in warehouses.values():
		result.owned_units.merge(units)
	for entry: Dictionary in storage.entries() + inventory.get_instances():
		for unit: Dictionary in entry.units:
			result.owned_units[unit.id] = entry.item_id
	result.unit_enhancements = {}
	for id: String in unit_enhancements:
		if result.owned_units.has(id): result.unit_enhancements[id] = unit_enhancements[id]
	result.content_grants = content_grants.duplicate()
	if not battle_rewards.is_empty(): result.battle_rewards = battle_rewards.duplicate(true)
	if not chest_offers.is_empty(): result.chest_offers = chest_offers.duplicate(true)
	if not chest_cooldowns.is_empty(): result.chest_cooldowns = chest_cooldowns.duplicate(true)
	if not gathering_offers.is_empty(): result.gathering_offers = gathering_offers.duplicate(true)
	if not gathering_introduced.is_empty(): result.gathering_introduced = gathering_introduced.duplicate()
	if not map_visited.is_empty(): result.map_visited = map_visited.duplicate(true)
	if not map_location.is_empty(): result.map_location = map_location.duplicate()
	if not granted_rewards.is_empty():
		result.granted_rewards = granted_rewards.duplicate(true)
	if not formations.is_empty():
		result.formations = formations.duplicate(true)
	return result

func layout_snapshot() -> Dictionary:
	return {"version": 1, "board_id": board.id, "placements": formation_snapshot().placements}

func cultivation_bonus_percent() -> int:
	var lodging := int(lodging_bonus.percent) if cultivation_bonus_days() > 0 else 0
	return lodging + int(Achievements.bonuses(achievements).cultivation_bp) / 100

func cultivation_bonus_days() -> int:
	var today := WorldCalendar.current_day(calendar)
	if lodging_bonus.is_empty() or not MapInnLodging.valid_bonus(lodging_bonus, today): return 0
	return maxi(0, int(lodging_bonus.expires_day) - today)

func advance_days(days: int, source_id: String) -> String:
	var error := WorldCalendar.advance(calendar,days,source_id)
	if not error.is_empty(): return error
	for cooldown: Dictionary in chest_cooldowns.values():
		cooldown.remaining_days = maxi(0,int(cooldown.ready_day)-WorldCalendar.current_day(calendar))
	revision += 1
	return ""

func formation_snapshot() -> Dictionary:
	var placements: Array = []
	for entry in inventory.get_instances():
		placements.append({"instance_id": entry.instance_id, "item_id": entry.item_id, "cell": [entry.cell.x, entry.cell.y], "unit_ids": entry.units.map(func(unit: Dictionary): return unit.id)})
	_sort_placements(placements)
	return {"placements": placements}

# Defaults for saves predating growth. Current nonempty growth is authoritative.
func initial_growth(fallback: Dictionary = {}) -> Dictionary:
	if not fallback.is_empty(): return fallback.duplicate(true)
	return _growth_for_rank(_default_rank())

func _default_rank() -> String:
	return registry.get_character("base.character.chen_yu").get("cultivation_rank", "base.cultivation.mortal")

func _growth_for_rank(rank_id: String) -> Dictionary:
	var result := CultivationGrowth.initial(int(registry.get_cultivation(rank_id).order))
	var base := CultivationGrowth.maxima(result)
	for key: String in base: result.resources[key] = int(base[key]) * 100
	result.experience = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json")).experience)
	return result

# Only pre-creation developer saves can reconstruct a missing ledger from the template.
static func growth_error(value: Variant, creation_version: Variant) -> String:
	if not WorldCalendar.integer_between(creation_version, 0, 1): return "正式创角版本无效。"
	if not CultivationGrowth.valid(value): return "修炼成长存档无效，原存档已保留。"
	if creation_version == 0: return ""
	if value.is_empty(): return "角色成长记录缺失，原存档已保留。"
	if value.roots.is_empty() or value.roots.size() > 5: return "角色灵根数量无效，原存档已保留。"
	if not value.resources.has_all(CultivationGrowth.RESOURCE_KEYS):
		return "角色气血、体力或灵力记录不全，原存档已保留。"
	return ""

# Hydration accepts legacy overflow; inventory-changing commands opt into the guard.
func restore(raw: Variant, enforce_warehouse_capacity: bool = false, legacy_growth: Dictionary = {}) -> String:
	if not raw is Dictionary: return "修炼成长存档无效。"
	var invalid := growth_error(raw.get("growth", {}), raw.get("new_game_version", 0))
	if not invalid.is_empty(): return invalid
	if not Achievements.valid(raw.get("achievements",{})): return "成就存档无效，原记录保留。"
	if raw.has("learning") and not raw.learning is Dictionary: return "学习存档格式无效。"
	var previous_growth := growth
	var previous_rank := cultivation_rank_id
	var previous_shortcuts := map_shortcuts
	var live_knowledge := knowledge
	var saved_growth: Dictionary = raw.get("growth", {})
	if saved_growth.is_empty(): saved_growth = initial_growth(legacy_growth)
	if not CultivationGrowth.valid(saved_growth): return "旧档默认成长数据无效。"
	var incoming_rank := CultivationGrowth.rank_id(saved_growth)
	var staged := CultivationKnowledge.new()
	if raw.has("learning") and not staged.restore(raw.learning, registry.library, int(registry.get_cultivation(incoming_rank).order)): return staged.error
	knowledge = staged
	cultivation_rank_id = incoming_rank
	growth = saved_growth.duplicate(true)
	if raw.get("new_game_version", 0) == 1 and not growth.has("experience"):
		growth.experience = 0
	CultivationGrowth.migrate_breakthrough_attempt(growth)
	if not growth.is_empty():
		for key: String in ["version","realm","layer","progress","day_usec","budget","breakthrough_serial","experience"]:
			if growth.has(key): growth[key]=int(growth[key])
		for key: String in growth.resources: growth.resources[key]=int(growth.resources[key])
		if int(growth.realm) == 0: growth.resources.spirit = 0
	var error := _restore_state(raw,enforce_warehouse_capacity)
	knowledge = live_knowledge
	if not error.is_empty():
		growth = previous_growth
		cultivation_rank_id = previous_rank
		return error
	live_knowledge.adopt(staged)
	# Hydration can replace the ledger with an already-correct one. Notify the
	# existing rail even when the normal changed handler has nothing to reconcile.
	if map_shortcuts_changed.has_connections() and previous_shortcuts!=map_shortcuts:
		MapShortcuts.sync(self)
		if previous_shortcuts!=map_shortcuts: map_shortcuts_changed.emit()
	changed.emit()
	formations_changed.emit()
	return ""

# Legacy grants are keyed by item kind. A seed ID can already belong to
# another unit, including one referenced by a warehouse or formation.
func _restore_seed(owned: Dictionary, seed_id: String) -> void:
	var item_id: String = _seed_owned[seed_id]
	if item_id in owned.values(): return
	var key := seed_id
	var index := 0
	while owned.has(key):
		index += 1
		key = seed_id + ".migration." + str(index)
	owned[key] = item_id

func _restore_state(raw: Variant, enforce_warehouse_capacity: bool = false) -> String:
	if not raw is Dictionary:
		return "行囊存档格式无效。"
	var saved_shortcuts: Variant=raw.get("map_shortcuts",{})
	if not MapShortcuts.valid(saved_shortcuts): return "地图入口提示记录无效。"
	if raw.has("is_test_save") and not raw.is_test_save is bool: return "测试存档标记无效。"
	if not raw.get("test_allow_overcapacity_running", false) is bool: return "测试存档跑步设置无效。"
	if not raw.get("test_preview_all_techniques", false) is bool: return "测试存档功法预览设置无效。"
	if not raw.get("test_allow_all_boards", false) is bool: return "测试存档阵盘设置无效。"
	var saved_stones: Variant = raw.get("spirit_stones", int(JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json")).spirit_stones))
	var saved_serial: Variant = raw.get("purchase_serial", 0)
	var balance := read_stones(saved_stones)
	if balance<0 or not WorldCalendar.integer_between(saved_serial,0,1000000000): return "灵石或交易流水存档无效。"
	var saved_capacity: Variant = raw.get("bag_capacity", storage_capacity_rules.starting_capacity)
	if not ContentRegistry._positive_integer(saved_capacity): return "储物袋容量存档无效。"
	if not WorldCalendar.integer_between(raw.get("bag_capacity_version", 0), 0, BAG_CAPACITY_VERSION): return "储物袋容量版本无效。"
	# Replace the previous default once; explicit future upgrades to 100 survive reload.
	if int(raw.get("bag_capacity_version", 0)) == 0 and int(saved_capacity) == 100:
		saved_capacity = int(storage_capacity_rules.starting_capacity)
	if int(raw.get("bag_capacity_version", 0)) < 2 and int(saved_capacity) == 50:
		saved_capacity = int(storage_capacity_rules.starting_capacity)
	var saved_calendar: Variant = raw.get("calendar",WorldCalendar.initial())
	if not WorldCalendar.valid_record(saved_calendar): return "游戏日历存档无效。"
	var saved_shop_stocks: Variant = raw.get("shop_stocks", {})
	if not preload("res://scripts/map/map_shop_stock.gd").valid(saved_shop_stocks, records): return "商店月度库存存档无效。"
	var saved_lodging: Variant = raw.get("lodging_bonus",{})
	if not MapInnLodging.valid_bonus(saved_lodging, WorldCalendar.current_day(saved_calendar)): return "住宿加成存档无效。"
	var saved_food: Variant = raw.get("food_bonus",{})
	if not MapFood.valid_bonus(saved_food, records, WorldCalendar.current_day(saved_calendar)): return "进食加成存档无效。"
	var location: Variant = raw.get("map_location", {})
	if not valid_map_location(location): return "地图落点存档无效。"
	var previous_location: Variant = raw.get("map_previous_location", {})
	if not valid_map_location(previous_location): return "地图来路存档无效。"
	var saved_quests: Variant = raw.get("quests",QuestState.initial(WorldCalendar.current_day(saved_calendar),str(location.get("map_id",""))))
	if not QuestState.valid(saved_quests): return "任务进度存档无效。"
	# The completed lesson (or an older completed farewell) owns this upgrade.
	# Hydration keeps all belongings, and never downgrades a larger explicit bag.
	saved_capacity = maxi(int(saved_capacity), QinglanDepartureQuest.storage_bag_capacity(saved_quests))
	var saved_tracking: Variant = raw.get("quest_tracking",QuestTracking.initial())
	if not QuestTracking.valid(saved_tracking,true): return "任务追踪存档无效。"
	var saved_narrative: Variant = raw.get("narrative",DialogueJournal.initial())
	if not DialogueJournal.valid_record(saved_narrative): return "人物姓名或对话存档无效。"
	if not CompanionGrowth.valid(raw.get("companion_growth", {}), saved_narrative): return "同伴修为存档无效。"
	if not MountainSideQuests.Ali.valid_history(saved_quests,saved_narrative): return "阿璃的化形记录与剧情进度不符。"
	if not MountainSideQuests.FoxReturn.valid_history(saved_quests,saved_narrative,growth,MountainSideQuests.data.quests[MountainSideQuests.FOX]): return "小狐狸入队记录与剧情进度不符。"
	if not DialogueJournal.valid_milestone_days(saved_narrative.get("milestone_days",{}),saved_calendar): return "剧情纪念日期无效。"
	if not preload("res://scripts/quests/growth_chronicles.gd").valid_receipts(saved_narrative.get("chronicles", {}), saved_calendar): return "成长纪事的完成日期无效。"
	var enemy_waiting: Variant = raw.get("encounter_cooldowns",{})
	if not enemy_waiting is Dictionary: return "怪物重生日期无效。"
	var saved_day := WorldCalendar.current_day(saved_calendar)
	for event_id: Variant in enemy_waiting:
		if not event_id is String or not event_id.begins_with("base.map_event.") or not RESPAWN_RULES.valid_encounter_deadline(enemy_waiting[event_id], saved_day): return "怪物重生日期无效。"
	var grants: Variant = raw.get("granted_rewards", {})
	var battle_receipts: Variant = raw.get("battle_rewards", {})
	var offers: Variant = raw.get("chest_offers", {})
	var chest_waiting: Variant = raw.get("chest_cooldowns", {})
	if not MapChestRewards.validate_cooldowns(chest_waiting,grants): return "宝箱等待记录无效。"
	var migrated := RESPAWN_RULES.migrate(raw.get("respawn_rules_version",0),saved_day,enemy_waiting,chest_waiting)
	if not migrated.error.is_empty(): return migrated.error
	enemy_waiting = migrated.encounters
	chest_waiting = migrated.chests
	var gathered: Variant = raw.get("gathering_offers", {})
	if not MapGatheringRewards.validate_offers(gathered, records): return "采集结果存档无效。"
	var introduced: Variant = raw.get("gathering_introduced", {})
	if not MapGatheringRewards.validate_introductions(introduced): return "采集点提示记录无效。"
	var explored: Variant = raw.get("map_visited", {})
	if not MapExplorationState.valid_record(explored): return "地图探索存档无效。"
	if not MapChestRewards.validate_offers(offers,records): return "宝箱选项存档无效。"
	if not BattleLoot.validate_receipts(battle_receipts, records, registry):
		return "战斗掉落凭证无效。"
	if not grants is Dictionary:
		return "剧情奖励存档格式无效。"
	var gathering_migration := MapGatheringRewards.migrate_offers(gathered,grants,WorldCalendar.current_day(saved_calendar))
	if not gathering_migration.error.is_empty(): return gathering_migration.error
	gathered = gathering_migration.offers
	var owned := _seed_owned.duplicate()
	var receipts: Variant = raw.get("content_grants", {})
	if not receipts is Dictionary:
		return "内容补发凭证无效。"
	var test_spells: Variant = receipts.get(TEST_SPELL_GRANT, false)
	var test_books: Variant = receipts.get("test.cultivation_books.20261019", false)
	if not test_spells is bool or not test_books is bool:
		return "内容补发凭证无效。"
	# Only dedicated historical test grants identify legacy test saves. A normal
	# explicit marker always wins, even if a save later received test content.
	var saved_test: bool = raw.get("is_test_save", test_spells or test_books)
	var allow_all_boards: bool = saved_test and raw.get("test_allow_all_boards", false)
	# Formal creation postdates all three legacy packs. A missing migration
	# receipt there is never permission to populate the developer inventory.
	var legacy_inventory: bool = raw.get("new_game_version", 0) == 0
	if raw.get("version", 1) == 2:
		if not raw.get("owned_units") is Dictionary:
			return "持有单位账本无效。"
		owned = raw.owned_units.duplicate()
		for unit_id: Variant in owned:
			if not unit_id is String or unit_id.is_empty() or not owned[unit_id] is String or not records.has(owned[unit_id]):
				return "持有单位引用未知物品。"
		if legacy_inventory and not receipts.get("t01.115.v1", false):
			for unit_id: String in _seed_owned:
				_restore_seed(owned, unit_id)
	for reward_id: Variant in grants:
		var grant: Variant = grants[reward_id]
		if not reward_id is String or not reward_id.begins_with("base.map_reward.") or not grant is Dictionary:
			return "剧情奖励存档标识无效。"
		if not grant.get("item_id") is String or (not records.has(grant.item_id) and grant.item_id != MapGatheringRewards.SPIRIT_STONE_ID) or not ContentRegistry._nonnegative_integer(grant.get("quantity")) or grant.quantity < 1 or grant.quantity > 10000:
			return "剧情奖励存档物品或数量无效。"
		if raw.get("version", 1) == 1 and grant.item_id != MapGatheringRewards.SPIRIT_STONE_ID:
			for index in int(grant.quantity):
				owned["reward.%s.%d" % [reward_id, index]] = grant.item_id
	if legacy_inventory and not receipts.get("qinglan.boards.v1", false):
		for unit_id: String in _seed_owned:
			if records[_seed_owned[unit_id]].category == "board":
				_restore_seed(owned, unit_id)
	# Historical mirror dialogue predated its physical quest reward. Recover
	# only that missing receipt, using copies so a rejected restore is read-only.
	grants = grants.duplicate(true)
	receipts = receipts.duplicate(true)
	RiverQuest.recover_legacy_mirror(saved_quests,owned,grants,receipts)
	var token_issue := QinglanDepartureQuest.recover_old_token(saved_quests.get(QinglanDepartureQuest.ID,{}),owned,grants)
	if not token_issue.is_empty(): return token_issue
	if "registration" in saved_quests.get(QinglanDepartureQuest.ID,{}).get("done",[]):
		if records.get(QinglanDepartureQuest.registration_reward().item_id,{}).get("category")!="board":
			return "执事堂入门阵盘物品未配置。"
		var board_issue := QinglanDepartureQuest.ensure_registration_board(owned,grants)
		if not board_issue.is_empty(): return board_issue
	var selected := registry.get_board(raw.get("board_id", ""))
	if legacy_inventory and not receipts.get("starter.bag.v1", false):
		for unit_id: String in _seed_owned:
			if _seed_owned[unit_id] == "base.map_item.bag_board":
				_restore_seed(owned, unit_id)
	if selected == null: return "存档阵盘不存在。"
	if not _meets_board_rank(selected.required_cultivation, allow_all_boards):
		return "尚未达到存档阵盘要求的境界。"
	if selected.id != board.id and selected.id != "base.board.bag":
		var owned_board := false
		for item_id: String in owned.values():
			if records[item_id].get("board_layout", "") == selected.id: owned_board = true
		if not owned_board: return "未持有存档中的阵盘。"
	var saved_warehouses: Variant = raw.get("warehouses", {})
	if not saved_warehouses is Dictionary: return "仓库账本无效。"
	var carried := owned.duplicate()
	for id: Variant in saved_warehouses:
		if not id is String or not warehouse_rules.has(id) or not saved_warehouses[id] is Dictionary: return "仓库引用无效。"
		for unit_id: Variant in saved_warehouses[id]:
			if not carried.has(unit_id) or not saved_warehouses[id][unit_id] is String or carried[unit_id] != saved_warehouses[id][unit_id]: return "仓库物品缺失或重复。"
			carried.erase(unit_id)
	if selected.id != "base.board.bag":
		var board_carried := false
		for item_id: String in carried.values():
			if records[item_id].get("board_layout", "") == selected.id: board_carried = true
		if not board_carried: return "当前阵盘必须随身携带。"
	var saved_levels: Variant = raw.get("unit_enhancements", {})
	if not saved_levels is Dictionary: return "强化阶段存档无效。"
	for id: Variant in saved_levels:
		if not id is String or not owned.has(id) or not WorldCalendar.integer_between(saved_levels[id], 0, 2): return "强化单位或阶段无效。"
		if int(saved_levels[id]) > 0 and not EquipmentEnhancement.available(owned[id], int(saved_levels[id])): return "此物品强化数值尚未开放。"
	var checked := _validate_layout(raw, carried, true, selected, test_spells, saved_levels)
	if not checked.error.is_empty():
		return checked.error
	if enforce_warehouse_capacity:
		for warehouse_id: String in raw.get("warehouses", {}):
			var capacity_issue := warehouse_capacity_error(warehouse_id, raw.warehouses[warehouse_id])
			if not capacity_issue.is_empty(): return capacity_issue
	if not raw.get("formations", []) is Array:
		return "阵型存档格式无效。"
	var restored_formations: Array[Dictionary] = []
	var ids := {}
	for entry: Variant in raw.get("formations", []):
		if not entry is Dictionary or not entry.get("id") is String or entry.id.is_empty() or ids.has(entry.id):
			return "阵型存档标识无效或重复。"
		var error := _formation_details_error(entry.get("name"), entry.get("icon"))
		if not error.is_empty():
			return error
		var layout := _validate_formation_layout(entry.get("layout"))
		if not layout.error.is_empty():
			return "阵型「%s」：%s" % [entry.name, layout.error]
		ids[entry.id] = true
		restored_formations.append({"id": entry.id, "name": entry.name, "icon": entry.icon, "layout": layout.layout})
	# Membership reconstruction can advance the story revision. Check it before
	# replacing live inventory or quest data, even when loading a legacy save.
	var restored_narrative := DialogueJournal.normalized(saved_narrative)
	if QinglanDepartureQuest.legacy_prelude(saved_quests.get(QinglanDepartureQuest.ID,{})):
		restored_narrative.flags.erase(QinglanDepartureQuest.ACCEPTED_FLAG)
		restored_narrative.flags.erase(QinglanDepartureQuest.READY_FLAG)
	QinglanDepartureQuest.apply_membership(restored_narrative,saved_quests.get(QinglanDepartureQuest.ID,{}).get("done",[]))
	if restored_narrative.story_revision != saved_narrative.story_revision and not DialogueJournal.valid_record(restored_narrative):
		return "恢复入宗记录时剧情修订次数超限，原记录保留。"
	_owned = owned
	unit_enhancements = saved_levels.duplicate()
	for id: String in unit_enhancements: unit_enhancements[id] = int(unit_enhancements[id])
	warehouses = saved_warehouses.duplicate(true)
	content_grants = receipts.duplicate()
	content_grants["t01.115.v1"] = true
	content_grants["qinglan.boards.v1"] = true
	content_grants["starter.bag.v1"] = true
	granted_rewards = grants.duplicate(true)
	battle_rewards = battle_receipts.duplicate(true)
	chest_offers = MapChestRewards.normalized_offers(offers)
	chest_cooldowns = chest_waiting.duplicate(true)
	calendar = WorldCalendar.normalized(saved_calendar)
	shop_stocks = saved_shop_stocks.duplicate(true)
	for stock: Dictionary in shop_stocks.values():
		stock.month = int(stock.month)
		if stock.has("material_purchases"):
			for item_id: String in stock.material_purchases:
				stock.material_purchases[item_id] = int(stock.material_purchases[item_id])
	lodging_bonus = saved_lodging.duplicate(true)
	food_bonus = saved_food.duplicate(true)
	if not food_bonus.is_empty():
		for key in ["start_day","expires_day"]: food_bonus[key] = int(food_bonus[key])
	if not lodging_bonus.is_empty():
		for key in ["percent","start_day","expires_day"]: lodging_bonus[key] = int(lodging_bonus[key])
	narrative = restored_narrative
	companion_growth = CompanionGrowth.normalized(raw.get("companion_growth", {}), narrative)
	quests = QuestState.normalized(saved_quests)
	# The old encounter ledger retains victory deadlines even after respawn.
	if not saved_quests.has(OldLampQuest.ID) and enemy_waiting.has(OldLampQuest.data.yard_event):
		quests[OldLampQuest.ID].stage = "yard"
	if location.get("map_id","")!=QuestStory.data.slope_map:
		QuestStory.clear_harvest_remarks(quests[QuestState.ID].story.pending)
	HomecomingQuest.migrate(quests[HomecomingQuest.ID],narrative)
	RiverQuest.migrate_root_discovery(quests[RiverQuest.ID],granted_rewards)
	quest_tracking = saved_tracking.duplicate(true)
	map_shortcuts=MapShortcuts.normalized(saved_shortcuts)
	is_test_save=saved_test
	new_game_version = int(raw.get("new_game_version", 0))
	var guide_key: Variant = raw.get("guide_id", "")
	guide_id = guide_key if new_game_version > 0 and guide_key is String and guide_key.length() == 32 and guide_key.is_valid_hex_number(false) else ""
	achievements = Achievements.normalized(raw.get("achievements", {}), battle_rewards)
	Achievements.restore_activity_history(self, raw.get("achievements", {}).get("sets", {}), owned)
	var saved_info: Dictionary = raw.get("save_info",{}) if raw.get("save_info",{}) is Dictionary else {}
	var saved_playtime: Variant = saved_info.get("playtime_ms",0)
	Achievements.reconcile(self,int(saved_playtime) if Achievements.integer(saved_playtime) else 0,not raw.has("achievements"))
	test_allow_overcapacity_running = saved_test and raw.get("test_allow_overcapacity_running", false)
	test_preview_all_techniques = saved_test and raw.get("test_preview_all_techniques", false)
	test_allow_all_boards = allow_all_boards
	if quests[QuestState.ID].counts.deliver>0: quest_tracking.ids.erase(QuestState.ID)
	bag_capacity = int(saved_capacity)
	spirit_stones = balance
	purchase_serial = int(saved_serial)
	encounter_cooldowns = enemy_waiting.duplicate(true)
	for event_id: String in encounter_cooldowns: encounter_cooldowns[event_id]=int(encounter_cooldowns[event_id])
	for cooldown: Dictionary in chest_cooldowns.values():
		# Legacy waits start at adoption; never infer offline elapsed time.
		if not cooldown.has("ready_day"): cooldown.ready_day = WorldCalendar.current_day(calendar)+int(cooldown.remaining_days)
		if not cooldown.has("cycle"): cooldown.cycle = 1
		for key in ["cycle","ready_day","delay_days"]: cooldown[key]=int(cooldown[key])
		cooldown.remaining_days = maxi(0,int(cooldown.ready_day)-WorldCalendar.current_day(calendar))
	gathering_offers = gathered.duplicate(true)
	gathering_introduced = introduced.duplicate()
	# A pending harvest proves that this cycle was already opened, including in
	# older saves that predate the introduction ledger.
	for event_id: String in gathering_offers:
		if not grants.has(gathering_offers[event_id].id): gathering_introduced[event_id] = true
	for offer: Dictionary in gathering_offers.values():
		offer.quantity = int(offer.quantity)
		offer.days = int(offer.days)
		for key: String in ["yield_multiplier", "base_quantity", "tool_bonus_percent", "ready_day"]:
			if offer.has(key): offer[key] = int(offer[key])
	map_visited = explored.duplicate(true)
	var town_visits: Array = map_visited.get(RiverQuest.TOWN, [])
	if OLD_NORTH_STREET in town_visits:
		town_visits.erase(OLD_NORTH_STREET)
		if NORTH_STREET_STEPS not in town_visits:
			town_visits.append(NORTH_STREET_STEPS)
	var peak_visits: Array = map_visited.get(DIECUIFENG, [])
	var retired_index := peak_visits.find(OLD_HOUTULING_POINT)
	if retired_index >= 0:
		if HOUTULING_POINT in peak_visits:
			peak_visits.remove_at(retired_index)
		else:
			peak_visits[retired_index] = HOUTULING_POINT
	map_location = normalized_map_location(location)
	map_previous_location = normalized_map_location(previous_location)
	var shrine_visits: Array = map_visited.get(RiverQuest.SHRINE, [])
	for point_id in SHRINE_STEPS:
		shrine_visits.erase(point_id)
	# If the player arrived at the landing through a removed step, retreat
	# follows the same side of the merged route, never back to N20 itself.
	if map_location.get("point_id") == SHRINE_LANDING and SHRINE_STEPS.has(previous_location.get("point_id")):
		map_previous_location.point_id = SHRINE_STEPS[previous_location.point_id]
	for grant: Dictionary in granted_rewards.values():
		grant.quantity = int(grant.quantity)
	formations = restored_formations
	board = selected
	HomecomingQuest.restore_practice(self)
	quest_tracking = QuestTracking.normalized(quest_tracking,QuestTracking.entries(self))
	_refresh_key_item_status()
	checked.inventory._registry = registry
	_apply_checked_layout(checked, false)
	sync_learned_spells()
	QuestState.sync_flags(self)
	return ""

func _sort_placements(placements: Array) -> void:
	placements.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.cell[0] < b.cell[0] if a.cell[1] == b.cell[1] else a.cell[1] < b.cell[1])

func _validate_formation_layout(raw: Variant) -> Dictionary:
	# Legacy formation layouts included version/board_id. Normalize away board metadata.
	if not raw is Dictionary or raw.get("version", 1) != 1 or not raw.get("placements") is Array:
		return {"error": "阵型道具记录格式无效。"}
	var placements: Array = []
	var used := {}
	for entry: Variant in raw.placements:
		if not entry is Dictionary or not entry.get("instance_id") is String or not entry.get("item_id") is String:
			return {"error": "阵型道具信息无效。"}
		if entry.instance_id.is_empty() or entry.item_id.is_empty():
			return {"error": "阵型道具标识无效或重复。"}
		var cell: Variant = entry.get("cell")
		if not cell is Array or cell.size() != 2 or not ContentRegistry._nonnegative_integer(cell[0]) or not ContentRegistry._nonnegative_integer(cell[1]):
			return {"error": "阵型格位无效。"}
		if cell[0] > 2147483647 or cell[1] > 2147483647:
			return {"error": "阵型格位无效。"}
		var unit_ids: Variant = entry.get("unit_ids", [entry.instance_id])
		if not unit_ids is Array or unit_ids.is_empty() or not unit_ids[0] is String or unit_ids[0] != entry.instance_id:
			return {"error": "阵型叠内单位无效。"}
		for unit_id: Variant in unit_ids:
			if not unit_id is String or unit_id.is_empty() or used.has(unit_id):
				return {"error": "阵型叠内单位无效。"}
			used[unit_id] = true
		var item := registry.get_item(entry.item_id)
		if item != null and (item.category not in InventoryState.EQUIPPABLE_CATEGORIES or not item.key_equipment_allowed()): continue
		placements.append({"instance_id": entry.instance_id, "item_id": entry.item_id, "cell": [int(cell[0]), int(cell[1])], "unit_ids": unit_ids.duplicate()})
	_sort_placements(placements)
	return {"error": "", "layout": {"placements": placements}}

func _validate_layout(raw: Variant, available_owned: Variant = null, return_unusable: bool = false, selected: BoardLayout = null, test_spells: bool = content_grants.get(TEST_SPELL_GRANT, false), levels: Variant = null) -> Dictionary:
	var owned: Dictionary = carried_owned() if available_owned == null else available_owned
	if selected == null: selected = board
	if not raw is Dictionary or (raw.get("version") != 1 and raw.get("version") != 2) or raw.get("board_id") != selected.id or not raw.get("placements") is Array:
		return {"error": "行囊存档格式、阵盘或版本无效。"}
	var restored := InventoryState.for_board(registry, selected)
	var placements: Array = []
	var used := {}
	var seen := {}
	var footprints: Array[Rect2i] = []
	for entry: Variant in raw.placements:
		if not entry is Dictionary or not entry.get("instance_id") is String or not entry.get("item_id") is String:
			return {"error": "行囊存档物品信息无效。"}
		if not records.has(entry.item_id) and is_retired_variant(entry.instance_id, entry.item_id):
			continue
		var cell: Variant = entry.get("cell")
		if not cell is Array or cell.size() != 2 or not ContentRegistry._nonnegative_integer(cell[0]) or not ContentRegistry._nonnegative_integer(cell[1]):
			return {"error": "行囊存档格位无效。"}
		var unit_ids: Variant = entry.get("unit_ids", [entry.instance_id])
		if not unit_ids is Array or unit_ids.is_empty() or not unit_ids[0] is String or unit_ids[0] != entry.instance_id:
			return {"error": "行囊叠内单位无效。"}
		for unit_id: Variant in unit_ids:
			if not unit_id is String or owned.get(unit_id) != entry.item_id or seen.has(unit_id):
				return {"error": "行囊叠内单位缺失或重复。"}
			seen[unit_id] = true
		if not can_use_item(entry.item_id, test_spells):
			if return_unusable:
				continue
			return {"error": "修为不足，暂不可使用此物。"}
		var item := registry.get_item(entry.item_id)
		if item == null:
			return {"error": "行囊存档物品未知。"}
		var footprint := Rect2i(Vector2i(int(cell[0]), int(cell[1])), item.grid_size)
		var level_source: Dictionary = unit_enhancements if levels == null else levels
		var expected_level := int(level_source.get(unit_ids[0], 0))
		var filtered_ids: Array = []
		var units: Array = []
		var mixed_levels := false
		for unit_id: String in unit_ids:
			if int(level_source.get(unit_id, 0)) != expected_level:
				mixed_levels = true
				if not return_unusable:
					return {"error": "行囊叠内强化阶段不一致。"}
				continue
			filtered_ids.append(unit_id)
			units.append(_unit(unit_id, entry.item_id, levels).units[0])
		if mixed_levels:
			push_warning("旧阵型叠内存在不同强化阶段单位，已将异阶单位保留在储物袋：" + entry.item_id)
		if restored.put({"instance_id": entry.instance_id, "item_id": entry.item_id, "units": units}, footprint.position).is_empty():
			var limit_error := restored.quality_error(item)
			if not limit_error.is_empty():
				if return_unusable: continue # Legacy loadout: unused units return to storage.
				return {"error": limit_error, "quality_limit": true}
			var oversized := item.rule_version == 1 and item.is_consumable() and units.size() > 10
			if return_unusable and (oversized or not restored.equipment_allowed(item)):
				push_warning("旧阵型受新部位或数量限制，已将原单位保留在储物袋：" + entry.item_id)
				continue
			return {"error": "行囊存档物品越界或重叠。"}
		# A legacy second stack can merge. Its original footprint must still be valid.
		if cell[0] > selected.grid_size.x - item.grid_size.x or cell[1] > selected.grid_size.y - item.grid_size.y:
			return {"error": "行囊存档物品越界或重叠。"}
		for previous in footprints:
			if previous.intersects(footprint):
				return {"error": "行囊存档物品越界或重叠。"}
		footprints.append(footprint)
		for unit_id: String in filtered_ids:
			used[unit_id] = true
		placements.append({"instance_id": entry.instance_id, "item_id": entry.item_id, "cell": [int(cell[0]), int(cell[1])], "unit_ids": filtered_ids.duplicate()})
	var remaining := SharedStorage.new()
	for id: String in owned:
		if not used.has(id):
			remaining.put(_unit(id, owned[id], levels))
	return {"error": "", "inventory": restored, "storage": remaining, "layout": {"version": 1, "board_id": selected.id, "placements": placements}}

func _apply_checked_layout(checked: Dictionary, notify_change := true) -> void:
	inventory = checked.inventory
	storage = checked.storage
	revision += 1
	if notify_change: changed.emit()

func _formation_details_error(formation_name: Variant, icon: Variant) -> String:
	if not formation_name is String or formation_name.strip_edges().is_empty() or formation_name.length() > 12:
		return "阵型名称须为1至12个字。"
	if not icon is String or icon not in formation_icons:
		return "请选择有效的阵型图标。"
	return ""

func find_formation(id: String) -> Dictionary:
	for entry in formations:
		if entry.id == id:
			return entry.duplicate(true)
	return {}

func save_formation(formation_name: String, icon: String, id: String = "", replace_layout: bool = false, capture_new_layout: bool = true) -> String:
	var error := _formation_details_error(formation_name, icon)
	if not error.is_empty():
		return error
	if id.is_empty():
		var layout := formation_snapshot() if capture_new_layout else {"placements": []}
		formations.append({"id": Crypto.new().generate_random_bytes(12).hex_encode(), "name": formation_name.strip_edges(), "icon": icon, "layout": layout})
	else:
		var index := -1
		for position in formations.size():
			if formations[position].id == id:
				index = position
		if index < 0:
			return "该阵型已不存在。"
		formations[index].name = formation_name.strip_edges()
		formations[index].icon = icon
		if replace_layout:
			formations[index].layout = formation_snapshot()
	revision += 1
	formations_changed.emit()
	return ""

func restore_formation_records(previous: Array) -> void:
	# Transaction rollback from an in-memory copy, without save hydration/migration.
	formations.assign(previous.duplicate(true))
	revision += 1
	formations_changed.emit()

func delete_formation(id: String) -> String:
	for index in formations.size():
		if formations[index].id == id:
			formations.remove_at(index)
			revision += 1
			formations_changed.emit()
			return ""
	return "该阵型已不存在。"

func apply_formation(id: String) -> String:
	if inventory.locked:
		return "当前不能应用阵型。"
	var entry := find_formation(id)
	if entry.is_empty():
		return "该阵型已不存在。"
	var saved := _validate_formation_layout(entry.layout)
	if not saved.error.is_empty():
		return saved.error
	var carried := carried_owned()
	var placements: Array = []
	for placement: Dictionary in saved.layout.placements:
		# Ownership includes equipped items. Missing units leave holes; never substitute copies.
		var owned_ids: Array = placement.unit_ids.filter(func(unit_id): return carried.get(unit_id) == placement.item_id)
		if not owned_ids.is_empty():
			var target_level := int(unit_enhancements.get(owned_ids[0], 0))
			placement.unit_ids = owned_ids.filter(func(unit_id): return int(unit_enhancements.get(unit_id, 0)) == target_level)
			placement.instance_id = placement.unit_ids[0]
			if not can_use_item(placement.item_id):
				return "阵型含有超出当前境界的物品，原布局保持不变。"
			placements.append(placement)
	var checked := _validate_layout({"version": 1, "board_id": board.id, "placements": placements})
	if not checked.error.is_empty():
		if checked.get("quality_limit", false): return checked.error + "原布局保持不变。"
		return "当前阵盘无法容纳此阵型，原布局保持不变。"
	_apply_checked_layout(checked)
	return ""
