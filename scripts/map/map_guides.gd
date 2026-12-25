extends "res://scripts/ui/guide_overlay.gd"
## Context comes from the live map, not a prescribed sequence of clicks.
const STEP := "base.map.quyu.qingshizhen.point.n06"
const XIAOLAN := "base.map_item.qinglan_board_1"
const SITE := "base.map_event.qingshihewan.cultivation_n32"
const QiAccess = preload("res://scripts/map/map_breakthrough_access.gd")
var map
var state: MapLoadoutState
var _surface := ""
var _intro_pending := false
var _step: MapRoutePoint
var _inventory_dirty := false
var _inventory_blocked := false
var _last_scroll := -1
var _practice_dirty := false
var _practice: MapCultivationSession
var _rank_view := ""
var _flash := false
var _inventory_kind := ""
var _practice_step := ""

func bind_map(screen: Control) -> void:
	map = screen
	state = map.loadout
	memory = Memory.new(state.guide_id)
	_intro_pending = map.definition.id == QuestStory.data.home.map_id and "morning" not in QuestStory.story(state).done
	state.board_equipped.connect(_equipped)
	map.inventory_catalog.changed.connect(_inventory_changed)
	resized.connect(_inventory_changed)
	finished.connect(_finished)
	if state.board.id != "base.board.bag": memory.remember("xiaolan")
	if not state.growth.get("breakthrough_attempt",{}).is_empty(): memory.remember("breakthrough")
	if _intro_pending:
		for point: MapRoutePoint in map.content.get_node("Points").get_children():
			if point.point_id == STEP: _step = point

func _current() -> String:
	if not map._location_active or not map.is_visible_in_tree() or MapPresentation.transitioning: return ""
	if map.is_system_menu_open() or map.is_save_browser_open() or map.is_changing_realm(): return ""
	if map.is_inventory_open():
		return "bag" if map.inventory_screen.warehouse_id.is_empty() and not map._breakthrough_adjusting else ""
	if map.is_task_open(): return "task"
	if map.is_technique_open(): return "technique"
	if map.is_breakthrough_open():
		if is_instance_valid(map.breakthrough_exit_dialog) and map.breakthrough_exit_dialog.visible: return ""
		return "breakthrough"
	if map.event_state.phase == "cultivation":
		if map.cultivation_dialog.visible: return "site"
		if map.cultivation_progress_dialog.visible: return "practice"
	if (_intro_pending or key in ["region","route"]) and map.can_save_timed_checkpoint() and map.travel.mode == "idle":
		return "region"
	return ""

func sync() -> void:
	var current := _current()
	if current != _surface:
		if _tour and not key.is_empty(): dismiss("seen")
		else: dismiss()
		_surface = current
		_inventory_kind = ""
		_practice_step = ""
		_flash = false
		_enter(current)
	match current:
		"region":
			if key == "route": _follow_step()
			elif _intro_pending and "wake" in QuestStory.story(state).done:
				_intro_pending = false
				if map.travel.current_node_id == QuestStory.data.home.point_id: _region_tour()
		"bag": _sync_inventory()
		"practice":
			if _practice_dirty: _show_practice()
		"breakthrough":
			if map.breakthrough_session.started:
				memory.remember("breakthrough")
				dismiss()
		"technique":
			if key == "technique" and _rank_view != _rank_kind():
				_update_rank()
				if page == 2: select_page(page)

func _enter(surface: String) -> void:
	match surface:
		"bag":
			_inventory_dirty = true
			_inventory_blocked = false
			_last_scroll = -1
			_choose_inventory_guide()
		"task":
			var screen = map.task_screen
			var body = screen.detail_body
			tour("task", [
				section("挑选任务","左侧按类别筛选，中间选中任务。浏览其他任务不会改变当前追踪。",[screen.left_panel,screen.middle_panel],Vector2(.75,.5)),
				section("下一步去哪里","看【任务目标】和【相关地点】。圆圈打勾表示完成，同阶段列出的目标可以一起做。",[body.frames.objectives,body.frames.locations],Vector2(.25,.48)),
				section("追踪与地图","一次追踪一项。【查看地图】定位目标或下一处出口。点已连通的圆点前往。",[body.footer],Vector2(.72,.55))
			])
		"technique":
			var screen = map.technique_screen
			tour("technique", [
				section("选定主修","按系选书，点【开始修行】设为主修。战斗获胜也能积累这本功法的修炼度。",[screen.left_panel],Vector2(.54,.45)),
				section("查看各重","点中间各重的图标，预览这一重的内容。查看时不会消耗灵石或历练。",[_rank_rect],Vector2(.42,.30)),
				section("查看详情","在右侧查看所选一重的内容。",[screen.right_panel],Vector2(.37,.48))
			])
			if key == "technique": _update_rank()
		"breakthrough": _breakthrough()
		"site":
			if map.event_state.active_id == SITE:
				hint("practice","选好方向和天数，点【修炼准备】。",[map.cultivation_dialog.start_button])
		"practice": _practice_dirty = true

func _rank_rect() -> Rect2:
	var selection = map.technique_screen.progress_art.rank_selection
	var rect := Rect2()
	for button in selection.rank_buttons + selection.card_buttons:
		var r := bounds(button)
		if r.has_area(): rect = rect.merge(r) if rect.has_area() else r
	return rect

func _rank_kind() -> String:
	var panel = map.technique_screen
	if panel.enhancement_detail.visible: return "upgrade"
	if panel.spell_detail.visible: return "spell"
	return "overview"

func _update_rank() -> void:
	_rank_view = _rank_kind()
	_pages[2].title = {"upgrade":"确认强化","spell":"学习法术","overview":"查看详情"}[_rank_view]
	_pages[2].copy = {
		"upgrade":"这里显示本重强化的效果和花费。确认前，先看清所需的资源。",
		"spell":"右侧查看法术和学习条件。学会后，从【储物袋 → 功法】把法术放入阵盘，书籍留在袋里。",
		"overview":"右侧显示功法详情。选择具体重数后，可查看对应的学习或强化条件。"
	}[_rank_view]

func _region_tour() -> void:
	var h: MapStatusHeader = map.status_header
	var bar = map.shortcut_bar
	var shortcuts: Array = [bar.toggle_button]
	shortcuts.append_array(bar.buttons.values())
	var tracker = map.quest_tracker_controller.tracker
	var targets: Array = [[h.tasks_button,h.locator_button]]
	var last := section("追踪与定位","右上角的清单可以收放追踪栏，下方的准星能让镜头回到角色身边。",targets)
	if tracker.visible and not tracker.cards.is_empty():
		targets.append(tracker.cards[0])
		last.copy = "点击【药香如常】只移动镜头，人物留在原地。右上角清单收放追踪栏，下方准星找回角色。"
		last.last = "看位置"
	tour("region", [
		section("初到青石镇","左上方显示姓名、境界和日期。竖牌标出当前区域。点【齿轮】可以存读档或调整设置。",[_identity_rect,h.get_map_title_art_rect]),
		section("角色状态","红条是【气血】，绿条是【体力】。战斗和修炼都用到体力。凡人的蓝色【灵力】条暂时为空。",[[h.bars.hp.get_parent(),h.bars.spirit.get_parent()]]),
		section("修为与资源","金色长条显示本层【修为】。去商铺买东西要花【灵石】，领悟功法书要用【历练】。",[h.bars.cultivation.get_parent(),[h.spirit_stones,h.experience,h.spirit_stones_value,h.experience_value]]),
		section("左下快捷栏","点【角色】查看灵根，点【储物袋】整理物品。小箭头可收放整栏，其他图标会随进度出现。",[shortcuts]),
		last
	])

func _identity_rect() -> Rect2:
	var rect := bounds(map.status_header.left_art)
	var plaque: Rect2 = map.status_header.get_map_title_art_rect()
	rect.size.y = minf(rect.size.y,plaque.position.y-rect.position.y-12)
	return rect

func _finished(id: String) -> void:
	if id != "region" or not map.can_use_region_header_action(): return
	var tracker = map.quest_tracker_controller.tracker
	if not tracker.visible or tracker.cards.is_empty(): return
	var entries := QuestTracking.ordered(state.quest_tracking,QuestTracking.entries(state))
	if not entries.is_empty() and entries[0].id == QuestStory.ID:
		map.quest_tracker_controller.locate(entries[0])

func located(id: String) -> void:
	if id != QuestStory.ID or not is_instance_valid(_step) or not memory.available("route"): return
	if map.travel.current_node_id != QuestStory.data.home.point_id or map.travel.mode != "idle": return
	if not map.can_use_region_header_action() or "wake" not in QuestStory.story(state).done or "morning" in QuestStory.story(state).done: return
	if map.travel.shortest_path(map.travel.current_node_id, STEP).is_empty(): return
	if not map.travel.shortest_path(map.travel.current_node_id, QuestStory.data.shop.point_id).is_empty(): return
	if key == "region": dismiss("seen")
	var r := _step_rect()
	if not r.has_area(): return
	# Locating from an already dismissed tour also enters this surface.
	_surface = "region"
	_intro_pending = false
	hint("route","金色标记指向【药材铺】。先点角色右下方高亮的【圆点】，沿路探索。",[r],0,true)

func _step_rect() -> Rect2:
	if not _step.is_visible_in_tree(): return Rect2()
	var center := get_global_transform_with_canvas().affine_inverse() * _step.get_global_transform_with_canvas().origin
	var radius := maxf(16, size.y*.022)
	var rect := Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2)
	if not Rect2(Vector2.ZERO,size).encloses(rect) or center.y < size.y*.09: return Rect2()
	if bounds(map.quest_tracker_controller.tracker).intersects(rect): return Rect2()
	return rect

func _follow_step() -> void:
	var rect := _step_rect()
	if not rect.has_area(): dismiss()
	else: _pages[0].targets = [rect]

func arrived(point_id: String) -> void:
	if point_id == QuestStory.data.home.point_id: return
	_intro_pending = false
	memory.remember("route")
	memory.remember("region")
	if key in ["route","region"]: dismiss()

func _breakthrough() -> void:
	var screen = map.breakthrough_screen
	if map.breakthrough_session.started or not QiAccess.eligibility_error(state).is_empty(): return
	var rule := QiAccess.rule
	tour("breakthrough",[
		section("首次引气","顶栏修为已满，突破进度从零算起。要在【%d 天内积满 %d 点】突破进度。"%[rule.max_days,rule.target],[map.status_header.bars.cultivation.get_parent(),screen.progress_value,screen.remaining_value],Vector2(.46,.38)),
		section("阵盘实练","凡人实练每消耗【1 点体力】，就增加【1 点突破进度】。开始前或暂停时，可以点「变更」调整阵盘。",[screen.board_view,screen.change_button,screen.start_button],Vector2(.20,.57))
	])

func _choose_inventory_guide() -> void:
	if map._cultivation_adjusting:
		if _practice != null and _practice.event.id == SITE and memory.available("practice") and not _practice.has_practice_item():
			_inventory_kind = "practice"
		return
	if memory.available("xiaolan") and state.board.id == "base.board.bag" and XIAOLAN in state.carried_owned().values():
		_inventory_kind = "xiaolan"
		return
	var inv: MapInventoryScreen = map.inventory_screen
	tour("bag",[
		section("查找物品","右侧可以按类别筛选，也可以输入名称查找物品。【阵盘】有单独的分类。",[inv.storage_panel],Vector2(.33,.45)),
		section("摆放器物","把器物拖进阵盘空格。青石短剑占上下两格，拖回储物袋就能取下。",[inv.loadout_board],Vector2(.78,.48)),
		section("查看加成","左侧能查看属性加成。想保留这套摆法，可以用【新建阵型】记录下来。",[inv.sidebar,inv.custom_formation_card],Vector2(.68,.41))
	])

func _inventory_changed() -> void:
	_inventory_dirty = true

func _equipped() -> void:
	if state.board.id == "base.board.bag": return
	var guiding_board := _inventory_kind == "xiaolan"
	_flash = guiding_board and memory.available("xiaolan") and state.board.id == state.records.get(XIAOLAN,{}).get("board_layout","")
	memory.remember("xiaolan")
	if guiding_board: _inventory_kind = ""
	if key == "xiaolan": dismiss()

func _sync_inventory() -> void:
	var inv: MapInventoryScreen = map.inventory_screen
	var blocked := inv.is_board_change_dialog_open() or inv.is_admission_open() or inv.is_formation_dialog_open() or inv.is_item_document_open()
	if blocked:
		if key == "bag": dismiss("seen")
		else: dismiss()
		_inventory_blocked = true
		return
	if _flash:
		_flash = false
		_flash_column(inv.loadout_board)
	if _inventory_blocked:
		_inventory_blocked = false
		# Cancelling the original confirmation should not reopen the prompt.
		_inventory_kind = ""
	if _inventory_kind.is_empty(): return
	if not memory.available(_inventory_kind):
		_inventory_kind = ""
		dismiss()
		return
	var scroll := inv.grid.get_parent() as ScrollContainer
	if not _inventory_dirty and _last_scroll == scroll.scroll_vertical: return
	_inventory_dirty = false
	_last_scroll = scroll.scroll_vertical
	var board := _inventory_kind == "xiaolan"
	if not board and _practice.has_practice_item():
		dismiss()
		_inventory_kind = ""
		return
	var item := XIAOLAN if board else _tool_in_bag()
	if item.is_empty():
		dismiss()
		return
	var clip := bounds(scroll)
	for card in inv.grid.get_children():
		if not card is MapInventoryItemCard or card.entry.id != item: continue
		var rect := bounds(card)
		var shown := rect.intersection(clip)
		if not shown.has_area() or shown.size.y < rect.size.y*.45: continue
		var copy := "右键【晓岚】，确认更换。" if board else "把【%s】拖入阵盘空格，再返回静台继续修炼。" % state.records[item].name
		hint(_inventory_kind, copy, [shown],0,false,"above" if inv.catalog.collection == "all" or not board else "")
		return
	var category := "board" if board else "all"
	if inv.catalog.collection == category:
		hint(_inventory_kind,"在列表中找【%s】，若未显示，可清除筛选条件。" % state.records[item].name,[inv.storage_heading])
	elif board:
		hint("xiaolan","换上【晓岚】，阵盘多一列。",[inv._collections.board])
	else:
		hint("practice","切到【全部】，找到可实练的【%s】。" % state.records[item].name,[inv._collections.all])

func _tool_in_bag() -> String:
	var fallback := ""
	for entry in state.storage.entries():
		var id: String = entry.item_id
		if not MapCultivationSession.practice_item(state,id) or not state.can_use_item(id): continue
		if state.registry.get_item(id).training: return id
		if fallback.is_empty(): fallback = id
	return fallback

func _flash_column(board: MapLoadoutBoard) -> void:
	var dims := state.board.grid_size
	var rect := state.board.footprint_rect(Vector2i(dims.x-1,0),Vector2i(1,dims.y),board.size)
	var glow := ColorRect.new()
	glow.mouse_filter = MOUSE_FILTER_IGNORE
	glow.position = rect.position
	glow.size = rect.size
	glow.color = Color("ffde824c")
	board.add_child(glow)
	var tween := glow.create_tween()
	tween.tween_property(glow,"modulate:a",0.0,.75)
	tween.tween_callback(glow.queue_free)

func bind_practice(session: MapCultivationSession) -> void:
	_practice = session
	session.changed.connect(_practice_changed)
	session.presentation_events.connect(_practice_events)

func _practice_changed() -> void:
	_practice_dirty = true

func _show_practice() -> void:
	_practice_dirty = false
	if _practice == null or not memory.available("practice") or _practice.event.id != SITE: return
	var dialog = map.cultivation_progress_dialog
	if not _practice.suspensions.is_empty() or not _practice.error.is_empty() or _practice.waiting_for_books or dialog.pause_button.disabled:
		dismiss()
		return
	if not _practice.started:
		if key.is_empty(): hint("practice","点【开始修炼】。器具实练时会消耗体力或灵力。",[dialog.pause_button],0,false,"above")
		return
	if not _practice.paused and _practice.mode_id != "technique" and int(state.growth.progress) < CultivationGrowth.target(state.growth) and not _practice.has_practice_item():
		if _practice_step != "adjust":
			_practice_step = "adjust"
			hint("practice","盘中缺少实练器具。点【阵盘调整】，放入可以实练的器具。",[dialog.board_button])
	elif key == "practice": dismiss()

func _practice_events(events: Array[Dictionary]) -> void:
	for event in events:
		if event.kind != "cultivation_gained": continue
		if memory.available("practice") and _practice.event.id == SITE and map.cultivation_progress_dialog.is_visible_in_tree():
			var spent: PackedStringArray = []
			if event.spent_stamina > 0: spent.append("体力 " + EffectSystem.number_text(event.spent_stamina))
			if event.spent_spirit > 0: spent.append("灵力 " + EffectSystem.number_text(event.spent_spirit))
			var dialog = map.cultivation_progress_dialog
			var targets: Array = [[dialog.cultivation_caption,dialog.cultivation_percent]]
			if event.spent_stamina > 0: targets.append(map.status_header.bars.stamina.get_parent())
			if event.spent_spirit > 0: targets.append(map.status_header.bars.spirit.get_parent())
			hint("practice","首次实练  【%s】 → 【修为 +%s】" % ["、".join(spent),EffectSystem.number_text(event.value)],targets,4.0)
		memory.remember("practice")
		return
