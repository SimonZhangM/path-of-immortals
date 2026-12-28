class_name MapPlayerStatus
extends RefCounted

signal changed

var character_id := ""
var display_name := ""
var gender := "male"
var rank_name := ""
var cultivation_rank_id := ""
var age := 15
var lifespan := 80
var spirit_stones := 0
var experience := 0
var resources: Dictionary = {}
var character_definition: Dictionary = {}
var companion_ids: Array[String] = []
var maxima: Dictionary = {}
var _active_board_bonuses: Dictionary = {}
var cultivation_progress := 0.0
var cultivation_bonus_percent := 0
var food_modifiers: Dictionary = {}
var cultivation_required := 100
var rest_days_spent := 0
var last_rest: Dictionary = {}
var calendar_record: Dictionary = {}
var initial_age := 15
var growth: Dictionary = {}
var achievements: Dictionary = {}
var _growth_registry: ContentRegistry

static func map_resource_limit(resource: String, base: int, board_bonuses: Dictionary, rank_id: String) -> int:
	if resource == "spirit" and rank_id == "base.cultivation.mortal": return 0
	return base + int(board_bonuses.get(resource, 0))

static func companion_roster_error(registry: ContentRegistry, leader_id: String, roster: Variant) -> String:
	if not roster is Array or roster.size() > 2:
		return "当前队友名单无效。"
	var seen := [leader_id]
	for id in roster:
		if not id is String or id in seen or registry.get_character(id).is_empty():
			return "当前队友不存在或重复。"
		seen.append(id)
	return ""

func configure(registry: ContentRegistry, config: Dictionary) -> String:
	var character := registry.get_character(config.get("character_id", ""))
	if character.is_empty() or character.get("role") == "companion":
		return "地图状态栏角色不存在。"
	var roster: Variant = config.get("companion_ids", [])
	var roster_error := companion_roster_error(registry, character.id, roster)
	if not roster_error.is_empty():
		return roster_error
	companion_ids.assign(roster)
	_growth_registry = registry
	character_definition = character.duplicate(true)
	character_definition.portrait = config.get("portrait", character.portrait)
	if config.has("portrait_region"):
		character_definition.portrait_region = config.portrait_region.duplicate()
	var rank := registry.get_cultivation(character.get("cultivation_rank", ""))
	if rank.is_empty():
		return "地图状态栏修仙等级不存在。"
	var stage: Variant = character.get("cultivation_stage", "")
	if not stage is String:
		return "地图修仙层级名称无效。"
	for key in ["cultivation_progress", "cultivation_required", "age", "lifespan", "spirit_stones", "experience"]:
		var value: Variant = config.get(key)
		if not (value is int or value is float) or not is_finite(float(value)) or value < 0 or float(value) != floorf(float(value)):
			return "地图状态栏数值无效：" + key
	if config.lifespan <= 0 or config.age > config.lifespan:
		return "地图年龄或寿元超出范围。"
	if config.cultivation_required <= 0 or config.cultivation_progress > config.cultivation_required:
		return "地图修为测试进度超出范围。"
	character_id = character.id
	display_name = character.name
	gender = "male"
	rank_name = rank.name
	cultivation_rank_id = rank.id
	if not stage.is_empty():
		rank_name += " · " + stage
	age = int(config.age)
	initial_age = age
	lifespan = int(config.lifespan)
	spirit_stones = int(config.spirit_stones)
	experience = int(config.experience)
	var board := registry.get_board(character.get("board_layout", ""))
	_active_board_bonuses = board.resource_bonuses.duplicate() if board != null else {}
	for resource in ["hp", "stamina", "spirit"]:
		maxima[resource] = map_resource_limit(resource, character["max_" + resource], _active_board_bonuses, cultivation_rank_id)
		resources[resource] = maxima[resource]
	cultivation_progress = float(config.cultivation_progress)
	cultivation_bonus_percent = 0
	food_modifiers = {}
	cultivation_required = int(config.cultivation_required)
	changed.emit()
	return ""

func apply_identity(narrative: Dictionary) -> void:
	var full_name := DialogueJournal.full_name(narrative)
	# Old saves without gender retain their original male appearance.
	var next_gender := "female" if narrative.get("identity", {}).get("gender", "male") == "female" else "male"
	if display_name == full_name and gender == next_gender: return
	display_name = full_name
	gender = next_gender
	changed.emit()

func apply_board(board: BoardLayout) -> void:
	if character_definition.get("board_layout", "") == board.id: return
	for resource in ["hp", "stamina", "spirit"]:
		maxima[resource] += board.resource_bonus(resource) - int(_active_board_bonuses.get(resource, 0))
		if resource == "spirit" and cultivation_rank_id == "base.cultivation.mortal": maxima[resource] = 0
		resources[resource] = minf(resources[resource], maxima[resource])
	_active_board_bonuses = board.resource_bonuses.duplicate()
	character_definition.board_layout = board.id
	changed.emit()

func set_resource(resource: String, value: float) -> void:
	if not maxima.has(resource) or not is_finite(value):
		return
	var next_value := clampf(value, 0.0, maxima[resource])
	if resources[resource] != next_value:
		resources[resource] = next_value
		changed.emit()

func needs_rest() -> bool:
	for resource in ["hp", "stamina", "spirit"]:
		if float(resources.get(resource,0)) < float(maxima.get(resource,0)):
			return true
	return false

func apply_calendar(record: Dictionary) -> void:
	calendar_record = record.duplicate(true)
	age = initial_age + int(record.elapsed_days)/WorldCalendar.DAYS_PER_YEAR
	changed.emit()

func rest(recovery_percent: int, duration_days: int, source_id: String) -> Dictionary:
	var result := preview_rest(recovery_percent,duration_days,source_id)
	if result.error.is_empty(): apply_rest(result.result)
	return result

func preview_rest(recovery_percent: int, duration_days: int, source_id: String) -> Dictionary:
	# Rest uses map resources, not temporary combat armor, shields or statuses.
	# MapTimeActions commits calendar days before applying this recovery preview.
	if recovery_percent<=0 or recovery_percent>100 or duration_days<=0 or source_id.is_empty():
		return {"error":"休息配置无效。"}
	var before:=resources.duplicate()
	var after:=resources.duplicate()
	var gains: Dictionary={}
	for resource in ["hp","stamina","spirit"]:
		var maximum:=float(maxima[resource])
		after[resource]=clampf(float(before[resource])+maximum*recovery_percent/100.0,0.0,maximum)
		gains[resource]=float(after[resource])-float(before[resource])
	return {"error":"","result":{"source_id":source_id,"duration_days":duration_days,"recovery_percent":recovery_percent,"before":before,"after":after,"gains":gains}}

func apply_rest(result: Dictionary) -> void:
	resources = result.after.duplicate()
	rest_days_spent += int(result.duration_days)
	last_rest = result.duplicate(true)
	changed.emit()

# Capture only durable resources. A temporary combat limit must never enter
# the map ledger, and previewing a failed settlement must not emit changed.
func preview_battle_resources(member: PartyMemberState, defeated: bool) -> Dictionary:
	assert(member.id == character_id)
	var bonuses := member.board.resource_bonuses if member.board != null else _active_board_bonuses
	var limits := {}
	var values := {}
	for key: String in ["hp", "stamina", "spirit"]:
		limits[key] = map_resource_limit(key, member.definition["max_" + key], bonuses, member.cultivation_rank_id)
		values[key] = clampf(float(member.get(key)), 0.0, limits[key])
	if defeated and member.hp <= 0:
		values.hp = minf(1.0, float(limits.hp))
	return {"resources": values, "maxima": limits, "board": member.board}

func apply_battle_result(preview: Dictionary, snapshot: Dictionary) -> void:
	var board: BoardLayout = preview.board
	if board != null:
		_active_board_bonuses = board.resource_bonuses.duplicate()
		character_definition.board_layout = board.id
	# Awarding a layer can change both limits and resources. Publish that
	# committed ledger, keeping the combat snapshot independent of changed.
	if not snapshot.get("growth", {}).is_empty():
		achievements = snapshot.get("achievements", {}).duplicate(true)
		apply_growth(snapshot.growth.duplicate(true))
	else:
		maxima = preview.maxima.duplicate()
		resources = preview.resources.duplicate()
		changed.emit()

func award_progression(rewards: Dictionary) -> void:
	# Progress is retained across maps in this session; breakthrough rules are separate.
	if not growth.is_empty():
		CultivationGrowth.award(growth,CultivationGrowth.cents(cultivation_gain(float(rewards.get("cultivation",0)))))
		apply_growth(growth)
	else:
		cultivation_progress = snappedf(cultivation_progress + cultivation_gain(float(rewards.get("cultivation",0))),0.1)
	experience += int(rewards.get("experience", 0))
	changed.emit()

func cultivation_gain(base_value: float) -> float:
	return snappedf(base_value*(1.0+cultivation_bonus_percent/100.0),0.1)

func battle_snapshot() -> Dictionary:
	var current := character_definition.duplicate(true)
	current.name = display_name
	current.gender = gender
	current.cultivation_rank = cultivation_rank_id
	current.food_modifiers = food_modifiers.duplicate()
	return {"character": current, "resources": resources.duplicate(), "companion_ids": companion_ids.duplicate(),"growth":growth.duplicate(true)}

func apply_growth(value: Dictionary) -> void:
	if value.is_empty() or _growth_registry == null: return
	var realm := int(value.get("realm", -1))
	var realms: Variant = CultivationGrowth.rules().get("realms")
	if not realms is Array or realm < 0 or realm >= realms.size(): return
	growth = value
	cultivation_rank_id = CultivationGrowth.rank_id(growth)
	var layer := clampi(int(growth.get("layer", 1)), 1, 10)
	var names := ["一","二","三","四","五","六","七","八","九","十"]
	rank_name = str(_growth_registry.get_cultivation(cultivation_rank_id).get("name", ""))
	if realm>0: rank_name += " · " + names[layer-1] + "层"
	character_definition.cultivation_rank = cultivation_rank_id
	character_definition.cultivation_layer = layer
	character_definition.cultivation_stage = names[layer-1]+"层" if realm>0 else ""
	var base := preload("res://scripts/core/game_achievements.gd").maxima(growth,achievements)
	character_definition.achievement_bonuses = preload("res://scripts/core/game_achievements.gd").bonuses(achievements)
	for key: String in base:
		character_definition["max_"+key] = base[key]
		maxima[key] = map_resource_limit(key, base[key], _active_board_bonuses, cultivation_rank_id)
		if key == "spirit" and realm == 0:
			growth.resources[key] = 0
		# Only legacy ledgers may omit a resource. Never inherit the previous actor's value.
		resources[key] = minf(maxima[key], int(growth.resources.get(key, CultivationGrowth.cents(base[key]))) / 100.0)
	cultivation_progress = int(growth.get("progress", 0))/100.0
	cultivation_required = CultivationGrowth.target(growth) / 100
	lifespan = int(realms[realm].lifespan)
	experience = int(growth.get("experience", 0))
	changed.emit()

# The header measures a layer, the character page a whole realm. Compare in ledger units.
static func progress_percent(current: int, required: int) -> int:
	if required <= 0: return 0
	if current >= required: return 100
	return mini(99, roundi(100.0 * current / required))

func capture_growth() -> void:
	if growth.is_empty(): return
	for key: String in resources: growth.resources[key] = CultivationGrowth.cents(resources[key])
	growth.experience=experience
