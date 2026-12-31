extends RefCounted
## Only registered save slots and the explicit legacy save; never scan test files.
const Files = preload("res://scripts/entry/save_file.gd")
const Metadata = preload("res://scripts/entry/save_metadata.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
const AUTO_HINT := "开启自动存档后，仅在跨地图抵达新区域时保存。此档位不能手动覆盖。"
static var _browser_config_cache: Dictionary = {}
static var _world_locations_cache: Dictionary = {}
var index_path := "user://save_slots.json"
var legacy_path := "user://inventory_loadout.json"
var last_path := ""
var manual_directory := "user://"
var error := ""

static func _cached_json(path: String, cache: Dictionary) -> Dictionary:
	if not cache.is_empty(): return cache
	if not FileAccess.file_exists(path): return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		for key: Variant in parsed: cache[key] = parsed[key]
	return cache

static func _safe_int(value: Variant, fallback: int) -> int:
	if value is int: return value
	if value is float and is_finite(value): return int(value)
	return fallback

static func _contains_path(list: Array[String], target: String) -> bool:
	for item: String in list:
		if Session.Slots.same_path(item,target): return true
	return false

func quick_path() -> String:
	return legacy_path.get_base_dir().path_join("quick_save.json") if not legacy_path.is_empty() else ""

func is_system(path: String) -> bool:
	return Session.Slots.same_path(path,legacy_path) or Session.Slots.same_path(path,quick_path())

func is_quick(path: String) -> bool:
	return Session.Slots.same_path(path,quick_path())

func can_store(path: String) -> bool:
	return not path.is_empty() and not Session.Slots.same_path(path,legacy_path) and not Session.Slots.is_auto(path)

func paths() -> Array[String]:
	var result: Array[String] = []
	# Reserve 01/02 even before the first quick/arrival checkpoint exists.
	if not legacy_path.is_empty(): result.append_array([quick_path(),legacy_path])
	var source := index_path if FileAccess.file_exists(index_path) else index_path+".bak"
	var raw := Files.read(source)
	if FileAccess.file_exists(source) and (raw.get("version") != 1 or not raw.get("paths") is Array):
		error = "存档列表索引无法读取，已保留原文件。"
	else:
		for path: Variant in raw.get("paths",[]):
			if path is String and not path.is_empty() and not Session.Slots.same_path(path,Session.PREVIEW_PATH) and not Session.Slots.is_working(path) and not path.ends_with("live_session.json") and not path.ends_with(".bak") and not _contains_path(result,path):
				result.append(path)
	if not last_path.is_empty() and not Session.Slots.same_path(last_path,Session.PREVIEW_PATH) and not Session.Slots.is_working(last_path) and not last_path.ends_with("live_session.json") and not _contains_path(result,last_path): result.append(last_path)
	return result

func register(path: String) -> Error:
	if not Session.has_save(path): return ERR_INVALID_DATA
	var registered := paths()
	if not error.is_empty(): return ERR_FILE_CORRUPT
	if not _contains_path(registered,path): registered.append(path)
	return Files.write(index_path,{"version":1,"paths":registered})

func entries(include_empty_system := false) -> Array[Dictionary]:
	error = ""
	var result: Array[Dictionary] = []
	var registered := paths()
	for index in registered.size():
		var path := registered[index]
		if not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".bak"):
			if not include_empty_system or not is_system(path): continue
		result.append(describe(path,index+1))
	return result

func next_manual_slot() -> Dictionary:
	var registered := paths()
	for index in registered.size():
		var path := registered[index]
		if not is_system(path) and not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".bak"):
			return {"path":path,"slot":index+1}
	var slot := maxi(3,registered.size()+1)
	var path := manual_directory.path_join("manual_save_%02d.json" % slot)
	while FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak") or _contains_path(registered,path):
		slot += 1
		path = manual_directory.path_join("manual_save_%02d.json" % slot)
	return {"path":path,"slot":registered.size()+1 if not registered.is_empty() else 3}

func describe(path: String, slot: int) -> Dictionary:
	var source := path if FileAccess.file_exists(path) else path+".bak"
	var exists := FileAccess.file_exists(source)
	var quick := is_quick(path)
	var auto := Session.Slots.same_path(path,legacy_path)
	var row := {"slot":slot,"path":path,"readable":exists and Session.has_save(path),"chapter":"序章 山外有仙",
		"save_kind":"quick" if quick else ("auto" if auto else "manual"),
		"calendar":"时间未记录","location":"地点未记录","picture":"","name":"未记录","rank":"未记录",
		"duration":"未记录","saved_at":"未记录","duration_note":"旧档尚未记录游戏时长，无法还原此前累计时长。"}
	if is_system(path) and not exists:
		row.empty_system_slot = true
		row.chapter = "尚无快速存档" if quick else "尚无自动存档"
		row.calendar = "动作完成或战斗前生成" if quick else "跨地图抵达新区域时生成"
		row.location = ""
		row.saved_at = ""
		row.duration = ""
		row.duration_note = "可手动存储当前进度，也可在动作完成时自动生成。" if quick else AUTO_HINT
		return row
	if not row.readable:
		row.chapter = "存档无法读取"
		return row
	var raw := Files.read(source)
	var info: Dictionary = raw.get("save_info",{}) if raw.get("save_info",{}) is Dictionary else {}
	var config: Dictionary = _cached_json("res://data/ui/save_browser.json",_browser_config_cache)
	var chapter: Dictionary = config.get("chapters",{}).get(str(info.get("chapter_id","prologue")),{})
	if not chapter.is_empty(): row.chapter = str(chapter.label).strip_edges()+" "+str(chapter.title).strip_edges()
	else: row.chapter = "章节未记录"
	var world: Dictionary = _cached_json("res://data/world/world_map_locations.json",_world_locations_cache)
	var map_location: Dictionary = raw.get("map_location",{}) if raw.get("map_location",{}) is Dictionary else {}
	for location: Dictionary in world.get("locations",{}).values():
		if not str(location.map_id).is_empty() and location.map_id == map_location.get("map_id",""):
			row.location = location.name
			row.picture = location.picture
			if location.map_id == MountainSideQuests.GARDEN:
				row.picture = MountainSideQuests.garden_card(raw.get("quests")).get("picture",row.picture)
			break
	if row.picture.is_empty():
		var preview: Dictionary = config.get("map_previews",{}).get(str(map_location.get("map_id","")),{})
		if not preview.is_empty():
			row.location = preview.name
			row.picture = preview.picture
	var narrative: Dictionary = raw.get("narrative",{}) if raw.get("narrative",{}) is Dictionary else {}
	if DialogueJournal.valid_name(narrative.get("identity")): row.name = DialogueJournal.full_name(narrative)
	var growth: Dictionary = raw.get("growth",{}) if raw.get("growth",{}) is Dictionary else {}
	if not growth.is_empty() and CultivationGrowth.valid(growth):
		row.rank = ["凡人","炼气","筑基","结丹","元婴","化神"][int(growth.realm)]
		if int(growth.realm)>0: row.rank += WorldCalendar.chinese_number(int(growth.layer))+"层"
	var calendar: Variant = raw.get("calendar")
	if WorldCalendar.valid_record(calendar):
		var parts := WorldCalendar.date_parts(calendar)
		row.calendar = str(WorldCalendar.rules().year_names[parts.year_index])+"年·"+["春","夏","秋","冬"][int((parts.month-1)/3)]
		row.calendar_full = WorldCalendar.date_text(calendar,true)
	var recorded := Metadata.recorded_time(raw)
	if recorded.ms >= 0:
		row.duration = duration_text(recorded.ms)
		if not recorded.complete:
			row.duration_note = "仅统计接入时长记录之后的游玩；此前时长未记录。"
		else: row.duration_note = "实际进入角色后的累计在线时长，不计离线、开始菜单及加载等待。"
	var fallback_unix := int(FileAccess.get_modified_time(source))
	var timestamp := _safe_int(info.get("saved_at_unix",fallback_unix),fallback_unix)
	row.saved_at_unix_ms = _safe_int(info.get("saved_at_unix_ms",timestamp*1000),timestamp*1000)
	var fallback_bias := int(Time.get_time_zone_from_system().bias)
	var bias := _safe_int(info.get("timezone_bias",fallback_bias),fallback_bias)
	row.saved_at = timestamp_text(int(row.saved_at_unix_ms / 1000),bias)
	return row

static func duration_text(milliseconds: int) -> String:
	var seconds := int(milliseconds/1000)
	return "%02d:%02d:%02d" % [int(seconds/3600),int(seconds/60)%60,seconds%60]

static func timestamp_text(timestamp: int, timezone_bias: int) -> String:
	if timestamp <= 0: return "未记录"
	var parts := Time.get_datetime_dict_from_unix_time(timestamp+timezone_bias*60)
	return "%04d/%02d/%02d %02d:%02d" % [parts.year,parts.month,parts.day,parts.hour,parts.minute]
