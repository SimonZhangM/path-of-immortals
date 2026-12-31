class_name MapEventRegistry
extends RefCounted

var events: Dictionary = {}
var by_point: Dictionary = {}
var guarded_points: Dictionary = {}
const Offering = preload("res://scripts/map/map_encounter_offering.gd")
static var encounter_catalog: Dictionary = {}
const REST_BACKGROUNDS := {
	"indoor": "res://assets/tanchuang-tongyong-xiuxi-indoor.webp",
	"outdoor": "res://assets/tanchuang-tongyong-xiuxi-outdoor.webp",
}

static func _validate_service_panel(raw: Dictionary) -> String:
	if not raw.get("title") is String or raw.title.strip_edges().is_empty(): return "服务面板标题缺失。"
	if not raw.presentation is Dictionary: return "服务面板展示配置无效。"
	var p: Dictionary = raw.presentation
	for key in ["background", "illustration", "title_icon", "inner_frame", "delivery_image", "delivered_image"]:
		if not p.get(key) is String or not ResourceLoader.exists(p[key], "Texture2D"): return "服务面板图片不存在：" + key
	if not p.get("layout") is String or not FileAccess.file_exists(p.layout): return "服务面板布局不存在。"
	var layout: Variant = JSON.parse_string(FileAccess.get_file_as_string(p.layout))
	if not layout is Dictionary or not layout.get("source_size") is Array or layout.source_size.size() != 2: return "服务面板布局尺寸无效。"
	for value in layout.source_size:
		if not ContentRegistry._positive_integer(value): return "服务面板布局尺寸无效。"
	if Vector2(layout.source_size[0], layout.source_size[1]) != Vector2(1536, 901): return "服务面板布局尺寸无效。"
	if (load(p.background) as Texture2D).get_size() != Vector2(1536, 901): return "服务面板底图尺寸无效。"
	for key in ["frame", "inner_frame_rect", "title_rect", "logo_rect", "leave_rect", "content_rect", "request_rect", "gift_heading_rect", "footer_rect"]:
		if not _location_rect_valid(layout.get(key), Vector2(1536, 901)): return "服务面板区域无效：" + key
	for key in ["leave_label", "gift_heading"]:
		if not layout.get(key) is String or layout[key].strip_edges().is_empty(): return "服务面板文案缺失。"
	if not layout.get("tabs") is Array or layout.tabs.size() != 3: return "服务面板分类无效。"
	var ids := []
	for tab in layout.tabs:
		if not tab is Dictionary or not tab.get("id") is String or tab.id in ids or not tab.get("label") is String or not _location_rect_valid(tab.get("rect"), Vector2(1536, 901)): return "服务面板页签无效。"
		ids.append(tab.id)
	if "mutual_aid" not in ids: return "服务面板初始分类缺失。"
	if not layout.get("reward_slots") is Array or layout.reward_slots.size() != 2: return "服务面板谢礼区域缺失。"
	for slot in layout.reward_slots:
		if not slot is Dictionary or not slot.get("id") is String or not _location_rect_valid(slot.get("rect"), Vector2(1536, 901)) or not _location_rect_valid(slot.get("caption_rect"), Vector2(1536, 901)): return "服务面板谢礼区域无效。"
	if not layout.get("delivery_center") is Array or layout.delivery_center.size() != 2: return "交付图片中心无效。"
	for value in layout.delivery_center:
		if not (value is int or value is float) or not is_finite(float(value)): return "交付图片中心无效。"
	if not (layout.get("delivery_scale") is int or layout.get("delivery_scale") is float) or not is_finite(float(layout.delivery_scale)) or float(layout.delivery_scale) <= 0: return "交付图片比例无效。"
	return ""

static func _validate_location_view(raw: Dictionary) -> String:
	for key in ["title","description"]:
		if not raw.get(key) is String or raw[key].strip_edges().is_empty(): return "地点场景文案缺失："+key
	if not raw.presentation is Dictionary: return "地点场景展示配置无效。"
	var p: Dictionary = raw.presentation
	if not p.get("background") is String or not ResourceLoader.exists(p.background,"Texture2D"): return "地点场景底图不存在。"
	if not p.get("source_size") is Array or p.source_size.size()!=2: return "地点场景尺寸无效。"
	for value in p.source_size:
		if not ContentRegistry._positive_integer(value): return "地点场景尺寸无效。"
	var source_size := Vector2(p.source_size[0],p.source_size[1])
	if (load(p.background) as Texture2D).get_size()!=source_size: return "地点场景底图尺寸不匹配。"
	if p.has("native_content_rect") and not _location_rect_valid(p.native_content_rect,source_size): return "地点场景原图可见范围无效。"
	for key in ["title_rect","description_rect","return_rect"]:
		if not _location_rect_valid(p.get(key),source_size): return "地点场景布局无效："+key
	for key in ["title_font_size","description_font_size"]:
		if not ContentRegistry._positive_integer(p.get(key)): return "地点场景字号无效。"
	if not p.get("markers") is Array or p.markers.is_empty(): return "地点场景标识缺失。"
	var ids := {}
	for marker in p.markers:
		if not marker is Dictionary or not marker.get("id") is String or not marker.id.begins_with("base.location_marker.") or ids.has(marker.id): return "地点场景标识ID无效或重复。"
		ids[marker.id]=true
		if not marker.get("text") is String or marker.text.strip_edges().is_empty(): return "地点场景标识文字缺失。"
		if not marker.get("icon_pending",false) is bool: return "地点场景图标待绘标记无效。"
		if marker.get("icon_pending",false):
			if marker.get("icon","")!="": return "待绘图标不得引用旧图。"
		elif not marker.get("icon") is String or not ResourceLoader.exists(marker.icon,"Texture2D"): return "地点场景图标不存在。"
		if not ContentRegistry._positive_integer(marker.get("font_size")): return "地点场景标识字号无效。"
		for key in ["text_rect","icon_rect"]:
			if not _location_rect_valid(marker.get(key),source_size): return "地点场景标识超出底图。"
		if marker.has("plate_rect") and not _location_rect_valid(marker.plate_rect,source_size): return "地点场景标牌范围无效。"
		if not marker.get("vertical_text",false) is bool: return "地点场景文字方向无效。"
		if marker.has("plate_image"):
			if not marker.plate_image is String or not ResourceLoader.exists(marker.plate_image,"Texture2D"): return "地点场景标牌图片不存在。"
			if not _location_rect_valid(marker.get("plate_rect"),source_size): return "地点场景标牌范围无效。"
			var rotation: Variant = marker.get("plate_rotation",0)
			if not (rotation is int or rotation is float) or (float(rotation)!=0.0 and float(rotation)!=90.0): return "地点场景标牌旋转无效。"
		if marker.has("inspect"):
			if marker.has("rest"): return "地点场景标识只能配置一种交互。"
			if not _location_rect_valid(marker.get("button_rect"),source_size): return "地点场景查看按钮范围无效。"
			if not marker.inspect is Dictionary or not marker.inspect.get("description") is String or marker.inspect.description.strip_edges().is_empty(): return "地点场景介绍缺失。"
		if marker.has("rest"):
			if not _location_rect_valid(marker.get("button_rect"),source_size): return "地点场景休息按钮范围无效。"
			if not marker.rest is Dictionary or marker.rest.get("type")!="rest" or marker.rest.get("point_id")!=raw.point_id: return "地点场景休息配置无效。"
			var nested := MapEventRegistry.new()
			var error := nested.configure([marker.rest],[raw.point_id])
			if not error.is_empty(): return error
	return ""

static func _location_rect_valid(values: Variant, source_size: Vector2) -> bool:
	if not values is Array or values.size()!=4: return false
	for value in values:
		if not (value is float or value is int) or not is_finite(float(value)): return false
	var rect := Rect2(values[0],values[1],values[2],values[3])
	return rect.size.x>0 and rect.size.y>0 and rect.position.x>=0 and rect.position.y>=0 and rect.end.x<=source_size.x and rect.end.y<=source_size.y

static func is_unlocked(state: MapLoadoutState, event: Dictionary) -> bool:
	if event.get("id","")==MountainSideQuests.DOOR_ENCOUNTER and MountainSideQuests.door_open(state): return false
	if event.get("id","")==OldLampQuest.data.nest_event and OldLampQuest.nest_locked(state): return false
	if Offering.peaceful(state,event): return false
	if not RiverQuest.point_allowed(state,event.get("point_id","")): return false
	if not QinglanDepartureQuest.service_allowed(state,event.get("point_id","")): return false
	if event.get("id","")=="base.map_event.qingshizhen.shop" and MerchantRoadQuest.shop_away(state): return false
	return event.get("enabled",true) and event.get("requires_story_flags",[]).all(func(flag): return state.narrative.flags.get(flag,false))

static func encounter_at(point_id: String) -> Dictionary:
	if encounter_catalog.is_empty():
		for definition_path: String in preload("res://scripts/map/world_map_catalog.gd").definition_paths().values():
			var map_definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(definition_path))
			for path: String in map_definition.get("event_files",[]):
				var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
				if event.get("type")=="encounter":
					encounter_catalog[event.point_id] = event
	return encounter_catalog.get(point_id,{})

static func story_allowed(state: MapLoadoutState, point_id: String) -> bool:
	var encounter := encounter_at(point_id)
	if encounter.is_empty() or not encounter.get("enabled",true): return true
	# A mirror dialogue saved before the spider moved onto the altar owns its cursor.
	if point_id == RiverQuest.data.scenes.mirror.point_id and RiverQuest.story(state).active == "mirror": return true
	if not is_unlocked(state,encounter) or encounter.get("pending_enemy",false): return true
	if encounter.get("trigger_order","encounter_first")=="story_first": return true
	return int(state.encounter_cooldowns.get(encounter.id,0))>WorldCalendar.current_day(state.calendar)

func load_files(paths: Array, point_ids: Array) -> String:
	var definitions: Array = []
	for path in paths:
		if not path is String or not FileAccess.file_exists(path):
			return "地图事件文件不存在。"
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not raw is Dictionary:
			return "地图事件JSON无效：" + path
		definitions.append(raw)
	return configure(definitions, point_ids)

func configure(definitions: Array, point_ids: Array) -> String:
	var loaded: Dictionary = {}
	var point_index: Dictionary = {}
	var guards: Dictionary = {}
	for raw in definitions:
		if not raw is Dictionary or not raw.has_all(["id", "type", "point_id", "presentation"]):
			return "地图事件字段不完整。"
		if not raw.id is String or not raw.id.begins_with("base.map_event.") or loaded.has(raw.id):
			return "地图事件ID无效或重复。"
		if raw.type not in ["dialogue", "encounter", "chest", "gathering", "rest", "shop", "clinic", "inn", "cultivation", "conversation", "location_view", "service_panel", "achievement_panel"] or raw.point_id not in point_ids or point_index.has(raw.point_id):
			return "地图事件类型、节点或节点绑定无效。"
		if raw.get("trigger", "click") not in ["arrival", "click"]:
			return "地图事件触发方式无效。"
		if not raw.get("enabled", true) is bool:
			return "地图事件启用开关必须为布尔值。"
		if not raw.get("requires_story_flags",[]) is Array: return "地图事件解锁条件无效。"
		for flag: Variant in raw.get("requires_story_flags",[]):
			if not flag is String or not flag.begins_with("base.story."): return "地图事件解锁标记无效。"
		if not raw.get("story_flags_on_complete",[]) is Array: return "剧情完成标记无效。"
		for flag: Variant in raw.get("story_flags_on_complete",[]):
			if raw.type!="dialogue" or not flag is String or not flag.begins_with("base.story."): return "剧情完成标记引用无效。"
		if raw.type == "achievement_panel":
			if not raw.get("title") is String or not raw.presentation is Dictionary: return "成就弹窗配置无效。"
			var path: String = str(raw.presentation.get("layout", ""))
			if not FileAccess.file_exists(path): return "成就弹窗布局缺失。"
			var layout: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if not layout is Dictionary: return "成就弹窗布局无效。"
			for key in ["background", "gift_icon", "level_icon", "ready_image", "completed_image"]:
				if not layout.get(key) is String or not ResourceLoader.exists(layout[key], "Texture2D"): return "成就弹窗图片缺失：" + key
			loaded[raw.id] = raw.duplicate(true)
			point_index[raw.point_id] = raw.id
			continue
		if raw.type == "service_panel":
			var error := _validate_service_panel(raw)
			if not error.is_empty(): return error
			loaded[raw.id] = raw.duplicate(true)
			point_index[raw.point_id] = raw.id
			continue
		if raw.type == "location_view":
			var error := _validate_location_view(raw)
			if not error.is_empty(): return error
			loaded[raw.id] = raw.duplicate(true)
			point_index[raw.point_id] = raw.id
			continue
		if raw.type in ["clinic","inn","conversation"]:
			if not raw.presentation is Dictionary: return "交谈展示配置无效。"
			if not raw.presentation.get("simple_chat",false) is bool: return "简式交谈开关无效。"
			if raw.presentation.get("simple_chat",false) and raw.type!="conversation": return "简式交谈只用于聊天地点。"
			if raw.presentation.has("topic_placeholders"):
				var placeholders: Variant = raw.presentation.topic_placeholders
				if raw.type!="conversation" or not placeholders is Array or placeholders.size()>3: return "预留话题配置无效。"
				for label: Variant in placeholders:
					if not label is String or label.strip_edges().is_empty() or label.length()>6: return "预留话题名称无效。"
			if raw.presentation.has("conversation_portrait") and (not raw.presentation.conversation_portrait is String or not ResourceLoader.exists(raw.presentation.conversation_portrait,"Texture2D")): return "交谈头像无效。"
			if raw.presentation.has("inner_frame") and (not raw.presentation.inner_frame is String or not ResourceLoader.exists(raw.presentation.inner_frame,"Texture2D")): return "交谈二级内边框不存在。"
			if raw.presentation.get("background","") in ["res://assets/tanchuang-qinglanzong-3tangtongyong.webp","res://assets/tanchuang-qinglanzong-zongmenweituo-chat.webp"]:
				for key in ["title_icon","inner_frame"]:
					if not raw.presentation.get(key) is String or not ResourceLoader.exists(raw.presentation[key],"Texture2D"): return "堂务交谈素材不存在："+key
			if raw.has("treatment"):
				var treatment_error := MapClinicTreatment.configuration_error(raw.treatment)
				if not treatment_error.is_empty(): return treatment_error
			if raw.has("dialogue"):
				if not raw.dialogue is String: return "医馆对话路径无效。"
				var library := NpcDialogueLibrary.new()
				var dialogue_error := library.load_file(raw.dialogue)
				if not dialogue_error.is_empty(): return dialogue_error
			for key in ["title","description","leave_label"]:
				if raw.type=="inn" and key=="description" and raw.get(key) is String: continue
				if not raw.get(key) is String or raw[key].strip_edges().is_empty(): return "医馆文案缺失："+key
			if not raw.presentation is Dictionary: return "医馆展示配置无效。"
			var title_center: Variant = raw.presentation.get("title_center_y",133.0)
			if (not title_center is float and not title_center is int) or not is_finite(float(title_center)) or float(title_center)<100 or float(title_center)>165: return "医馆标题中心位置无效。"
			for key in ["background","illustration","frame"]:
				if raw.type=="conversation" and key in ["illustration","frame"] and raw.presentation.get(key)=="": continue
				if not raw.presentation.get(key) is String or not ResourceLoader.exists(raw.presentation[key],"Texture2D"): return "医馆素材不存在："+key
			if raw.presentation.has("treatment_background") and (not raw.presentation.treatment_background is String or not ResourceLoader.exists(raw.presentation.treatment_background,"Texture2D")): return "医馆诊治底图不存在。"
			if raw.type=="inn":
				if raw.has("food_catalog") and (not raw.food_catalog is String or not FileAccess.file_exists(raw.food_catalog)): return "客栈菜品目录不存在。"
				if raw.has("treatment"): return "客栈不可配置医馆诊治。"
				if raw.has("lodging"):
					var lodging_error := MapInnLodging.configuration_error(raw.lodging)
					if not lodging_error.is_empty(): return lodging_error
				for key in ["food_background","lodging_background","conversation_portrait"]:
					if not raw.presentation.get(key) is String or not ResourceLoader.exists(raw.presentation[key],"Texture2D"): return "客栈素材不存在："+key
			loaded[raw.id] = raw.duplicate(true)
			point_index[raw.point_id] = raw.id
			continue
		if raw.type == "shop":
			if not raw.presentation is Dictionary: return "商铺展示配置无效。"
			if raw.id=="base.map_event.qingshizhen.sect" and (not raw.presentation.get("substitute_illustration") is String or not ResourceLoader.exists(raw.presentation.substitute_illustration,"Texture2D")): return "青石镇宗门商铺代班插图无效。"
			if raw.presentation.has("conversation_background") and (not raw.presentation.conversation_background is String or not ResourceLoader.exists(raw.presentation.conversation_background,"Texture2D")): return "商铺交谈底图无效。"
			if raw.presentation.has("crafting_background") and (not raw.presentation.crafting_background is String or not ResourceLoader.exists(raw.presentation.crafting_background,"Texture2D")): return "商铺生产分页底图无效。"
			for key in ["crafting_success_background","crafting_failure_background"]:
				if raw.presentation.has(key) and (not raw.presentation[key] is String or not ResourceLoader.exists(raw.presentation[key],"Texture2D")): return "商铺炼制结果底图无效。"
			if raw.presentation.has("conversation_portrait") and (not raw.presentation.conversation_portrait is String or not ResourceLoader.exists(raw.presentation.conversation_portrait,"Texture2D")): return "商铺交谈头像无效。"
			if raw.has("dialogue"):
				if not raw.dialogue is String or not raw.presentation.get("conversation_background") is String or not ResourceLoader.exists(raw.presentation.conversation_background,"Texture2D"): return "商铺对话素材无效。"
				var library := NpcDialogueLibrary.new()
				var error := library.load_file(raw.dialogue)
				if not error.is_empty(): return error
			if not raw.get("catalog") is String or not FileAccess.file_exists(raw.catalog): return "商铺目录不存在。"
			var title_center: Variant = raw.presentation.get("title_center_y",133.0)
			if (not title_center is float and not title_center is int) or not is_finite(float(title_center)) or float(title_center)<100 or float(title_center)>165: return "商铺标题中心位置无效。"
			for key in ["background","illustration","frame"]:
				if key == "illustration" and raw.presentation.get(key) == "": continue
				if not raw.presentation.get(key) is String or not ResourceLoader.exists(raw.presentation[key],"Texture2D"): return "商铺素材不存在："+key
			loaded[raw.id] = raw.duplicate(true)
			point_index[raw.point_id] = raw.id
			continue
		if raw.type == "cultivation":
			var error := _validate_cultivation(raw)
			if not error.is_empty(): return error
			loaded[raw.id]=raw.duplicate(true)
			point_index[raw.point_id]=raw.id
			continue
		if raw.type == "rest":
			if not raw.get("allow_food",false) is bool: return "休息进食开关无效。"
			if not REST_BACKGROUNDS.has(raw.get("rest_kind")): return "休息地点类型无效。"
			for key in ["title","description","note","action_label"]:
				if not raw.get(key) is String or raw[key].strip_edges().is_empty(): return "休息文案缺失："+key
			if not ContentRegistry._positive_integer(raw.get("recovery_percent")) or raw.recovery_percent>100: return "休息恢复比例无效。"
			if not ContentRegistry._positive_integer(raw.get("duration_days")): return "休息耗时无效。"
			if raw.has("warehouse_id") and (not raw.warehouse_id is String or not raw.warehouse_id.begins_with("base.warehouse.") or raw.warehouse_id.trim_prefix("base.warehouse.").is_empty()): return "休息地点仓储标识无效。"
			if not raw.presentation is Dictionary: return "休息展示配置无效。"
			if not raw.presentation.get("hide_rest_icon",false) is bool: return "休息小图显隐配置无效。"
			if not raw.presentation.get("hide_title_icon",false) is bool: return "休息标题图标显隐配置无效。"
			for key in ["title_icon","rest_icon"]:
				var icon: Variant = raw.presentation.get(key, "")
				if not icon is String or (not icon.is_empty() and not ResourceLoader.exists(icon,"Texture2D")): return "休息图标不存在："+key
			for key in ["background","illustration"]:
				if key == "illustration" and raw.presentation.get(key) == "": continue
				if not raw.presentation.get(key) is String or not ResourceLoader.exists(raw.presentation[key],"Texture2D"): return "休息图片不存在："+key
			var rest_event: Dictionary = raw.duplicate(true)
			rest_event.presentation.background = REST_BACKGROUNDS[raw.rest_kind]
			loaded[raw.id] = rest_event
			point_index[raw.point_id]=raw.id
			continue
		if raw.type == "gathering":
			if not raw.get("title") is String or raw.title.is_empty() or not raw.presentation is Dictionary: return "采集地点展示配置无效。"
			if not raw.get("item_id") is String or (not raw.item_id.begins_with("base.material.") and raw.item_id != MapGatheringRewards.SPIRIT_STONE_ID): return "采集材料引用无效。"
			if raw.presentation.has("illustration") and (not raw.presentation.illustration is String or (not raw.presentation.illustration.is_empty() and not ResourceLoader.exists(raw.presentation.illustration,"Texture2D"))): return "采集场景图无效。"
			if raw.presentation.has("description") and not raw.presentation.description is String: return "采集地点描述无效。"
			if raw.presentation.has("notes"):
				if not raw.presentation.notes is Dictionary: return "采集方式说明无效。"
				for note: Variant in raw.presentation.notes.values():
					if not note is String: return "采集方式说明无效。"
			if raw.get("reward_prefix") != raw.id.replace("base.map_event.","base.map_reward."): return "采集奖励前缀无效。"
			loaded[raw.id] = raw.duplicate(true)
			point_index[raw.point_id] = raw.id
			continue
		if raw.type == "chest":
			if raw.get("quality_mode", "fixed") not in ["fixed", "player_realm"]: return "宝箱品级模式无效。"
			var pool_error := MapChestRewards.pool_config_error(raw)
			if not pool_error.is_empty(): return pool_error
			if raw.get("quality") not in ["下品", "凡品", "良品"] or not raw.get("reward_id") is String or not raw.reward_id.begins_with("base.map_reward."):
				return "宝箱品级或奖励标识无效。"
			if not raw.presentation is Dictionary: return "宝箱展示配置无效。"
			if raw.has("respawn_days") and not ContentRegistry._positive_integer(raw.respawn_days): return "宝箱重新开启天数无效。"
			if raw.has("observation"):
				if not raw.observation is Dictionary: return "宝箱观察文案无效。"
				for key in ["location_name", "location_description", "chest_name", "description", "result_description"]:
					if not raw.observation.get(key) is String or raw.observation[key].strip_edges().is_empty():
						return "宝箱观察文案缺失：" + key
				for key in ["illustration", "chest_image", "result_illustration"]:
					var picture: Variant = raw.presentation.get(key, "")
					if not picture is String or (not picture.is_empty() and not ResourceLoader.exists(picture, "Texture2D")):
						return "宝箱图片不存在：" + key
			for previous: Dictionary in loaded.values():
				if previous.get("reward_id",previous.get("reward",{}).get("id","")) == raw.reward_id: return "宝箱奖励标识重复。"
			loaded[raw.id] = raw.duplicate(true)
			point_index[raw.point_id] = raw.id
			continue
		if raw.type == "encounter":
			if raw.has("offering"):
				var offer_error := Offering.validation_error(raw,point_ids)
				if not offer_error.is_empty(): return offer_error
				if guards.has(raw.offering.guarded_point): return "守路遭遇的入口节点重复。"
				guards[raw.offering.guarded_point] = raw.id
			var harvest_error := preload("res://scripts/map/map_encounter_harvest.gd").validation_error(raw)
			if not harvest_error.is_empty(): return harvest_error
			var encounter_error := _validate_encounter(raw)
			if not encounter_error.is_empty():
				return encounter_error
			loaded[raw.id] = raw.duplicate(true)
			point_index[raw.point_id] = raw.id
			continue
		if not raw.has_all(["speaker_id", "lines"]):
			return "地图对话字段不完整。"
		if not raw.speaker_id is String or raw.speaker_id.is_empty():
			return "地图对话说话者无效。"
		if not raw.lines is Array or raw.lines.is_empty():
			return "地图对话内容不能为空。"
		for line in raw.lines:
			if not line is String or line.strip_edges().is_empty():
				return "地图对话段落无效。"
		if raw.has("reward"):
			var reward: Variant = raw.reward
			if not reward is Dictionary or not reward.has_all(["id", "item_id", "quantity", "after_line"]):
				return "剧情奖励配置不完整。"
			if not reward.id is String or not reward.id.begins_with("base.map_reward.") or not reward.item_id is String:
				return "剧情奖励标识无效。"
			if not ContentRegistry._nonnegative_integer(reward.after_line) or reward.after_line >= raw.lines.size() or not ContentRegistry._nonnegative_integer(reward.quantity) or reward.quantity < 1 or reward.quantity > 10000:
				return "剧情奖励时机或数量无效。"
			for previous: Dictionary in loaded.values():
				# Reward IDs still stay unique while test replay is enabled.
				if previous.get("reward", {}).get("id", "") == reward.id:
					return "剧情奖励标识重复。"
			if not reward.get("test_replay_on_restart", false) is bool:
				return "剧情奖励测试重播开关必须为布尔值。"
			if reward.has("test_storage_limit") and (not ContentRegistry._positive_integer(reward.test_storage_limit) or reward.test_storage_limit > 10000):
				return "剧情奖励测试储物袋限额无效。"
			if reward.get("test_replay_on_restart", false) and not reward.has("test_storage_limit"):
				return "剧情奖励测试重播必须配置储物袋限额。"
		var speakers: Variant = raw.get("speakers", {})
		if not speakers is Dictionary:
			return "地图对话说话者表无效。"
		for speaker_id in speakers:
			var speaker: Variant = speakers[speaker_id]
			if not speaker_id is String or speaker_id.is_empty() or not speaker is Dictionary or not speaker.has_all(["portrait", "portrait_region"]):
				return "地图对话说话者配置无效。"
			if not speaker.portrait is String or not ResourceLoader.exists(speaker.portrait, "Texture2D") or not _valid_rect(speaker.portrait_region):
				return "地图对话说话者头像无效。"
		var line_speakers: Variant = raw.get("line_speakers", [])
		if not line_speakers is Array or (not line_speakers.is_empty() and line_speakers.size() != raw.lines.size()):
			return "地图对话段落与说话者数量不一致。"
		for speaker_id in line_speakers:
			if not speaker_id is String or (speaker_id != raw.speaker_id and not speakers.has(speaker_id)):
				return "地图对话引用了未知说话者。"
		var art: Variant = raw.presentation
		if not art is Dictionary or not art.has_all(["background", "background_region", "portrait", "portrait_region", "portrait_slot", "portrait_max_size", "text_rect"]):
			return "地图对话美术配置不完整。"
		for key in ["background", "portrait"]:
			if not art[key] is String or not ResourceLoader.exists(art[key], "Texture2D"):
				return "地图对话图片不存在：" + key
		for key in ["background_region", "portrait_region", "portrait_slot", "text_rect"]:
			var rect: Variant = art[key]
			if not _valid_rect(rect):
				return "地图对话区域格式无效：" + key
		if art.has("illustration"):
			var illustration: Variant = art.illustration
			if not illustration is Dictionary or not illustration.has_all(["frame", "image", "image_slot"]) or not _valid_rect(illustration.image_slot):
				return "地图事件插画配置无效。"
			for key in ["frame", "image"]:
				if not illustration[key] is String or not ResourceLoader.exists(illustration[key], "Texture2D"):
					return "地图事件插画素材不存在：" + key
		if not (art.portrait_max_size is float or art.portrait_max_size is int) or not is_finite(float(art.portrait_max_size)) or art.portrait_max_size <= 0:
			return "地图对话头像尺寸无效。"
		var background_size := Vector2(art.background_region[2], art.background_region[3])
		for key in ["portrait_slot", "text_rect"]:
			var rect: Array = art[key]
			if not Rect2(Vector2.ZERO, background_size).encloses(Rect2(rect[0], rect[1], rect[2], rect[3])):
				return "地图对话内容超出背景：" + key
		if art.portrait_max_size > minf(art.portrait_slot[2], art.portrait_slot[3]):
			return "地图对话头像超出配置窗口。"
		loaded[raw.id] = raw.duplicate(true)
		point_index[raw.point_id] = raw.id
	var reward_ids := {}
	for event: Dictionary in loaded.values():
		var reward_id: String = event.get("reward_id",event.get("reward",{}).get("id",""))
		if not reward_id.is_empty():
			if reward_ids.has(reward_id): return "地图奖励标识重复。"
			reward_ids[reward_id] = true
		var requirements: Variant = event.get("requires_completed", [])
		if not requirements is Array:
			return "地图事件前置条件必须为列表。"
		for prerequisite in requirements:
			if not prerequisite is String or not loaded.has(prerequisite) or prerequisite == event.id:
				return "地图事件引用了无效前置条件。"
	var visited: Dictionary = {}
	for event_id in loaded:
		if _has_cycle(event_id, loaded, visited):
			return "地图事件前置条件存在循环。"
	events = loaded
	by_point = point_index
	guarded_points = guards
	return ""

func _validate_cultivation(raw: Dictionary) -> String:
	for key in ["title","description","leave_label"]:
		if not raw.get(key) is String or raw[key].strip_edges().is_empty(): return "修炼地点文案无效："+key
	if not raw.presentation is Dictionary: return "修炼地点美术无效。"
	for key in ["background","illustration"]:
		if not raw.presentation.get(key) is String or not ResourceLoader.exists(raw.presentation[key],"Texture2D"): return "修炼地点素材缺失："+key
	if not raw.get("modes") is Array or raw.modes.size()!=3: return "修炼方式需要三种。"
	var ids: Array[String]=[]
	for mode: Variant in raw.modes:
		if not mode is Dictionary: return "修炼方式无效。"
		for key in ["id","name","description","image","selected_image"]:
			if not mode.get(key) is String or mode[key].strip_edges().is_empty(): return "修炼方式字段无效："+key
		if ids.has(mode.id): return "修炼方式ID重复。"
		ids.append(mode.id)
		for key in ["image","selected_image"]:
			if not ResourceLoader.exists(mode[key],"Texture2D"): return "修炼方式图片不存在。"
	if not raw.get("default_mode") is String or raw.default_mode not in ids: return "默认修炼方式无效。"
	if not raw.get("durations") is Array or raw.durations.size()!=3: return "修炼时间需要三档。"
	var days: Array[int]=[]
	for value: Variant in raw.durations:
		if not ContentRegistry._positive_integer(value) or days.has(int(value)): return "修炼时间无效或重复。"
		days.append(int(value))
	if not ContentRegistry._positive_integer(raw.get("default_days")) or int(raw.default_days) not in days: return "默认修炼时间无效。"
	var stage: Variant=raw.get("stage_two")
	if not stage is Dictionary: return "修炼第二阶段配置缺失。"
	for key in ["background","illustration"]:
		if not stage.get(key) is String or not ResourceLoader.exists(stage[key],"Texture2D"): return "修炼第二阶段素材缺失："+key
	if not stage.get("description") is String or stage.description.strip_edges().is_empty(): return "修炼状态描述缺失。"
	if not ContentRegistry._positive_integer(stage.get("status_interval_days")): return "修炼状态轮换天数无效。"
	for key in ["cultivation_statuses","technique_statuses"]:
		if not stage.get(key) is Array or stage[key].is_empty(): return "修炼状态文案库缺失："+key
		for line in stage[key]:
			if not line is String or line.strip_edges().is_empty(): return "修炼状态文案无效："+key
	return ""

# The live encounter snapshot can differ from the registry (e.g. practice
# uses a different title). Never allow it to redirect a quest battle.
func story_entry_error(id: String, event: Dictionary) -> String:
	var quest: GDScript
	match id:
		QinglanDepartureQuest.PREFIX + "battle": quest = QinglanDepartureQuest
		DeerRestQuest.PREFIX + "battle": quest = DeerRestQuest
		MountainSideQuests.Ali.BATTLE: quest = MountainSideQuests.Ali
		MerchantRoadQuest.PREFIX + "battle": quest = MerchantRoadQuest
		_: return ""
	var issue: String = quest.battle_error()
	if not issue.is_empty(): return issue
	if quest == MerchantRoadQuest:
		issue = MerchantRoadQuest.road_link_error(events)
		if not issue.is_empty(): return issue
	var registered: Dictionary = events.get(id, {})
	for field in ["id", "type", "point_id", "enemy_id", "battle_scene", "enabled", "direct_story_battle", "allow_retreat", "trigger", "enemy_sequence", "respawn_days"]:
		if event.get(field) != quest.data.battle.get(field) or registered.get(field) != quest.data.battle.get(field):
			return "剧情战斗与登记的地点或对手不一致。"
	return ""

# Quest battles bypass the ordinary point index. Check their fixed route and
# opponent before adding them, and apply the normal encounter checks as well.
static func story_battle_error(raw: Variant, id: String, point: String, enemy: String, direct: bool) -> String:
	if not raw is Dictionary or raw.get("id") != id or raw.get("type") != "encounter" or raw.get("point_id") != point:
		return "剧情战斗事件或地点无效。"
	if raw.get("enemy_id") != enemy or raw.get("battle_scene") != "res://scenes/main/main.tscn" \
			or raw.get("enabled") != true or raw.get("direct_story_battle", false) != direct \
			or raw.get("trigger") != ("click" if direct else "arrival") or raw.has("enemy_sequence") or raw.has("respawn_days"):
		return "剧情战斗对手或入口无效。"
	return MapEventRegistry.new().configure([raw], [point])

func _validate_encounter(raw: Dictionary) -> String:
	if not raw.get("direct_story_battle",false) is bool: return "剧情战斗标记无效。"
	if not raw.get("allow_retreat",true) is bool: return "战斗撤退开关无效。"
	if raw.get("trigger_order","encounter_first") not in ["encounter_first","story_first"]:
		return "遭遇与剧情触发顺序无效。"
	# An authored encounter can open before its enemy is assigned, but may not
	# carry executable combat data until that assignment is complete.
	if not raw.get("pending_enemy", false) is bool: return "遭遇待配置开关无效。"
	if raw.get("pending_enemy", false):
		for key in ["enemy_id", "enemy_sequence", "battle_scene", "respawn_days"]:
			if raw.has(key): return "待配置遭遇不可携带战斗数据：" + key
		for key in ["title", "description"]:
			if not raw.get(key) is String or raw[key].strip_edges().is_empty(): return "待配置遭遇文案无效。"
		if raw.has("pending_enemy_name") and (not raw.pending_enemy_name is String or raw.pending_enemy_name.strip_edges().is_empty()):
			return "待配置遭遇对象名称无效。"
		if not raw.presentation is Dictionary or not raw.presentation.get("illustration") is String or (not raw.presentation.illustration.is_empty() and not ResourceLoader.exists(raw.presentation.illustration, "Texture2D")):
			return "待配置遭遇图片不存在。"
		return ""
	if raw.has("enemy_sequence"):
		if not raw.enemy_sequence is Array or raw.enemy_sequence.is_empty(): return "遭遇轮换列表不能为空。"
		for id: Variant in raw.enemy_sequence:
			if not id is String or not id.begins_with("base.enemy."): return "遭遇轮换敌人标识无效。"
		if raw.get("enemy_id") != raw.enemy_sequence[0]: return "初始敌人必须对应轮换首项。"
		if raw.enemy_sequence.size() > 1 and not ContentRegistry._positive_integer(raw.get("respawn_days")):
			return "轮换遭遇需要正整数重生天数。"
	if raw.has("respawn_days") and not ContentRegistry._positive_integer(raw.respawn_days): return "重生天数无效。"
	# Empty location copy is intentional while authoring; missing/non-text fields are not.
	for key in ["title", "description"]:
		if not raw.get(key) is String: return "地图遭遇字段无效：" + key
	for key in ["enemy_id", "battle_scene"]:
		if not raw.get(key) is String or raw[key].strip_edges().is_empty():
			return "地图遭遇字段无效：" + key
	if not raw.enemy_id.begins_with("base.enemy.") or not ResourceLoader.exists(raw.battle_scene, "PackedScene"):
		return "地图遭遇敌人标识或战斗场景无效。"
	var art: Variant = raw.presentation
	for key in ["enemy_rank", "enemy_category", "enemy_description"]:
		if raw.has(key): return "怪物资料请配置在敌人主档：" + key
	if not art is Dictionary or not art.has("illustration"):
		return "地图遭遇美术配置不完整。"
	for key in ["illustration"]:
		# Location art is optional; enemy/board/battle assets remain validated separately.
		if art[key] == "": continue
		if not art[key] is String or not ResourceLoader.exists(art[key], "Texture2D"):
			return "地图遭遇图片不存在：" + key
	if art.has("battle_background"): return "怪物展示请配置在敌人主档：battle_background"
	return ""

func _valid_rect(rect: Variant) -> bool:
	if not rect is Array or rect.size() != 4:
		return false
	for value in rect:
		if not (value is int or value is float) or not is_finite(float(value)) or value < 0:
			return false
	return rect[2] > 0 and rect[3] > 0

func _has_cycle(event_id: String, definitions: Dictionary, visited: Dictionary) -> bool:
	if visited.get(event_id, 0) == 1:
		return true
	if visited.get(event_id, 0) == 2:
		return false
	visited[event_id] = 1
	for prerequisite in definitions[event_id].get("requires_completed", []):
		if _has_cycle(prerequisite, definitions, visited):
			return true
	visited[event_id] = 2
	return false
