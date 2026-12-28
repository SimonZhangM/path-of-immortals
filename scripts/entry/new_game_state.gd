extends RefCounted
## Pure new-character factory. It neither selects a session nor writes a save.
const CONFIG := "res://data/new_game.json"

static func create(details: Dictionary, registry: ContentRegistry) -> Dictionary:
	var identity := {
		"full_name": details.get("full_name"),
		"surname": details.get("surname", ""),
		"given_name": details.get("given_name", ""),
		"gender": details.get("gender")
	}
	if not DialogueJournal.valid_new_full_name(identity.full_name):
		return _failure("姓名须为1至%d个字。" % DialogueJournal.MAX_NEW_NAME_LENGTH)
	if identity.surname == "" and identity.given_name == "":
		identity.surname = identity.full_name.left(1)
		identity.given_name = identity.full_name.substr(1)
	if not DialogueJournal.valid_name(identity): return _failure("请填写有效的姓名并选择性别。")
	if identity.gender not in ["male", "female"]: return _failure("请选择有效的角色性别。")
	var selection: Variant = details.get("root_selection")
	if not selection is Dictionary or not selection.get("elements") is Array:
		return _failure("请先完成灵根选择。")
	var roots: Array = selection.elements.duplicate()
	if roots.is_empty() or roots.size() > 5: return _failure("灵根数量无效。")
	var seen_roots := {}
	for element: Variant in roots:
		if not element is String or element not in CultivationGrowth.ELEMENTS or seen_roots.has(element):
			return _failure("灵根属性无效或重复。")
		seen_roots[element] = true
	if registry == null: return _failure("正式开局内容目录尚未加载。")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	if not parsed is Dictionary: return _failure("正式开局配置无法读取。")
	var config: Dictionary = parsed
	if config.get("version") != 1 or not config.get("items") is Array:
		return _failure("正式开局配置版本或物品清单无效。")
	var board := registry.get_board(config.get("board_id", ""))
	var rank := registry.get_cultivation(config.get("cultivation_rank", ""))
	if board == null or rank.is_empty() or int(rank.get("order", -1)) != 0:
		return _failure("正式开局阵盘或凡人境界配置无效。")
	if registry.get_character(config.get("character_id", "")).is_empty():
		return _failure("正式开局角色定义不存在。")
	if MapLoadoutState.read_stones(config.get("spirit_stones"))<0: return _failure("正式开局灵石数值无效。")
	for field in ["experience", "cultivation_progress", "initial_age"]:
		if not WorldCalendar.integer_between(config.get(field), 0, 1000000000):
			return _failure("正式开局数值无效：" + field)
	if not ContentRegistry._positive_integer(config.get("bag_capacity")):
		return _failure("正式开局储物袋容量无效。")
	var birthday: Variant = config.get("birthday")
	if not birthday is Array or birthday.size() != 2 or not WorldCalendar.integer_between(birthday[0], 1, 12) or not WorldCalendar.integer_between(birthday[1], 1, 30):
		return _failure("正式开局生日无效。")
	# create_state registers the complete content catalog; its testing inventory
	# is never published. Replace it with the explicit starter whitelist below.
	var made := MapLoadoutStore.create_state(registry, board)
	if not made.error.is_empty(): return made
	var state: MapLoadoutState = made.state
	var owned := {}
	var placements: Array = []
	for raw: Variant in config.items:
		if not raw is Dictionary or not raw.get("item_id") is String or not raw.get("instance_id") is String:
			return _failure("正式开局物品配置无效。")
		var item_id: String = raw.item_id
		var instance_id: String = raw.instance_id
		if not state.records.has(item_id) or instance_id.is_empty() or owned.has(instance_id):
			return _failure("正式开局物品缺失或重复。")
		owned[instance_id] = item_id
		if raw.has("cell"):
			if not raw.cell is Array or raw.cell.size() != 2 or not ContentRegistry._nonnegative_integer(raw.cell[0]) or not ContentRegistry._nonnegative_integer(raw.cell[1]):
				return _failure("正式开局装备格位无效。")
			placements.append({"instance_id": instance_id, "item_id": item_id, "cell": raw.cell.duplicate(), "unit_ids": [instance_id]})
	var growth := CultivationGrowth.initial(0)
	growth.roots = roots
	growth.progress = CultivationGrowth.cents(float(config.cultivation_progress))
	growth.experience = int(config.experience)
	var maxima := CultivationGrowth.maxima(growth)
	for resource: String in CultivationGrowth.RESOURCE_KEYS:
		var maximum := int(maxima[resource]) + board.resource_bonus(resource)
		if resource == "spirit": maximum = 0
		growth.resources[resource] = CultivationGrowth.cents(float(maximum))
	var narrative := DialogueJournal.initial()
	narrative.identity = identity.duplicate(true)
	var calendar := WorldCalendar.initial(birthday)
	var clean := {
		"version": 2,
		"new_game_version": 1,
		"guide_id": Crypto.new().generate_random_bytes(16).hex_encode(),
		"is_test_save": false,
		"board_id": board.id,
		"owned_units": owned,
		"placements": placements,
		"growth": growth,
		"learning": CultivationKnowledge.new().snapshot(),
		"bag_capacity": int(config.bag_capacity),
		"bag_capacity_version": MapLoadoutState.BAG_CAPACITY_VERSION,
		"spirit_stones": int(config.spirit_stones),
		"purchase_serial": 0,
		"calendar": calendar,
		"narrative": narrative,
		"quests": QuestState.initial(WorldCalendar.current_day(calendar)),
		"quest_tracking": QuestTracking.initial(),
		"achievements": MapLoadoutState.Achievements.initial(),
		"map_shortcuts": {},
		"map_visited": {},
		"map_location": {},
		"map_previous_location": {},
		"warehouses": {},
		"formations": [],
		"unit_enhancements": {},
		"shop_stocks": {},
		"granted_rewards": {},
		"battle_rewards": {},
		"chest_offers": {},
		"chest_cooldowns": {},
		"gathering_offers": {},
		"encounter_cooldowns": {},
		"lodging_bonus": {},
		"food_bonus": {},
		"respawn_rules_version": MapLoadoutState.RESPAWN_RULES.VERSION,
		# These are migration receipts, not permission to grant their old test packs.
		"content_grants": {"t01.115.v1": true, "qinglan.boards.v1": true, "starter.bag.v1": true}
	}
	state._seed_owned = owned.duplicate()
	var error := state.restore(clean)
	if not error.is_empty(): return _failure(error)
	if state.inventory.get_instances().size() != placements.size():
		return _failure("正式开局装备无法放入当前行囊。")
	error = QuestStory.prepare_start(state)
	if not error.is_empty(): return _failure(error)
	return {"state": state, "error": ""}

static func _failure(message: String) -> Dictionary:
	return {"state": null, "error": message}
