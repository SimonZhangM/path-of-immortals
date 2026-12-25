class_name MapCultivationSession
extends RefCounted

# Commands own simulation time and atomically commit resources, growth, books and calendar.
signal changed
signal presentation_events(events: Array[Dictionary])
signal layer_advanced(previous_layer: int)
signal step_saved(path: String, revision: int)

const STARTED_FLAG := "base.story.cultivation.started"

# Keep the advanced timeline and its unpublished result together on I/O failure.
# A retry writes exactly this step, without firing any timers or charging twice.
class Step:
	var candidate: MapLoadoutState
	var revision: int
	var gained: int
	var books: Dictionary
	var completed: bool
	var events: Array[Dictionary]

var _retry: Step
var _committing := false
var _notice := ""

var event: Dictionary = {}
var mode_id := ""
var mode_name := ""
var duration_days := 0
var elapsed_days := 0
var last_calendar_day := 0
var paused := true
var started := false
var active := false
var suspensions: Dictionary = {}
var cultivation_progress: Dictionary = {}
var techniques: Array[Dictionary] = []
var selected_technique_id := ""
var selected_ids: Array[String] = []
var pending_ids: Array[String] = []
var gains: Dictionary = {}
var cultivation_gain := 0
var error := ""
var speed := 1.0
var site: Dictionary = {}
var loadout: MapLoadoutState
var player: MapPlayerStatus
var save_path := ""
var simulation: CultivationTraining
var _tick := 0.0
var _selection_pending := false
var waiting_for_books := false

var _completion_saved := false
## Optional transactional settlement, used by the first breakthrough run.
## Mutates only the candidate; an error rejects the entire step.
var before_step_save: Callable
var award_cultivation: Callable
## Optional persistence policy; ordinary cultivation still saves every step.
## The owner may commit intermediate steps to memory and persist only boundaries.
var persist_step: Callable
## Ordinary cultivation shares a daily allowance; breakthrough training does not.
var enforce_daily_cap := true
## Breakthrough converts exact paid stamina + spirit one-for-one, without site/bonus factors.
var direct_resource_cultivation := false
## Simulation seconds per calendar day. Ordinary cultivation retains 60.
var calendar_day_seconds := 60.0

func seconds_until_day_end() -> float:
	if loadout == null or calendar_day_seconds <= 0.0: return 0.0
	return maxf(0.0,(60000000-int(loadout.growth.get("day_usec",0)))/1000000.0*calendar_day_seconds/60.0)

func begin(definition: Dictionary, mode: String, days: int, today: int) -> bool:
	var matching: Array = definition.get("modes",[]).filter(func(entry): return entry.id==mode)
	if matching.is_empty() or not definition.get("durations",[]).any(func(value): return int(value)==days): return false
	event=definition.duplicate(true)
	mode_id=mode
	mode_name=matching[0].name
	duration_days=days
	elapsed_days=0
	last_calendar_day=today
	paused=true
	started=false
	active=true
	_completion_saved=false
	_retry = null
	_notice = ""
	suspensions.clear()
	cultivation_progress.clear()
	techniques.clear()
	selected_technique_id=""
	selected_ids.clear()
	pending_ids.clear()
	_selection_pending = false
	waiting_for_books = false
	gains.clear()
	cultivation_gain = 0
	_tick = 0.0
	simulation = null
	loadout = null
	player = null
	error = ""
	changed.emit()
	return true

func sync_calendar(today: int) -> void:
	if loadout != null: return
	if not active or today<=last_calendar_day: return
	var passed:=today-last_calendar_day
	last_calendar_day=today
	if not paused and suspensions.is_empty(): elapsed_days=mini(duration_days,elapsed_days+passed)
	changed.emit()

func _retry_step() -> bool:
	if _committing: return false
	if _retry == null: return true
	var previous_layer := int(loadout.growth.layer)
	var committed := _commit_step(_retry)
	if committed:
		if previous_layer < int(loadout.growth.layer): layer_advanced.emit(previous_layer)
		if elapsed_days >= duration_days: _save_completion()
	changed.emit()
	return committed

func _flush() -> bool:
	if not _retry_step(): return false
	if not paused: advance(0.0, true)
	return _retry == null and error.is_empty()

func set_paused(value: bool, today: int) -> void:
	if not active or _committing: return
	sync_calendar(today)
	if value:
		advance(0.0, true)
		paused = true
	elif _retry_step() and elapsed_days < duration_days:
		if waiting_for_books:
			_notice = "请先选择要修炼的功法，再点击开始修炼。"
		else:
			error = ""
			if loadout != null: _sync_board()
			paused = not error.is_empty()
			if not paused: started = true
	changed.emit()

func suspend(reason: String, value: bool, today: int) -> bool:
	if not active or _committing: return false
	sync_calendar(today)
	if value:
		if not _flush() or elapsed_days >= duration_days: return false
		if reason == "choice" and last_day_in_progress(): return false
		suspensions[reason] = true
	else:
		suspensions.erase(reason)
		if loadout != null: _sync_board()
		if not error.is_empty(): paused = true
	changed.emit()
	return true

func finish(today: int) -> bool:
	if not active: return true
	sync_calendar(today)
	# A rejected validation (e.g. calendar limit) has no pending write.
	# Leave that paused session closable without discarding a real failed save.
	if loadout != null and (not paused or _retry != null) and not _flush(): return false
	if _committing: return false
	_save_completion()
	active = false
	suspensions.clear()
	changed.emit()
	return true

func _save_completion() -> void:
	if loadout==null or not started or _completion_saved or not error.is_empty(): return
	preload("res://scripts/entry/save_checkpoints.gd").after_action(loadout,save_path,"cultivation_complete")
	_completion_saved = true

func set_cultivation_progress(current: float, target: float, caption: String) -> void:
	cultivation_progress=_progress(current,target,caption)
	changed.emit()

static func _progress(current: float, target: float, caption: String) -> Dictionary:
	if not is_finite(current) or not is_finite(target) or current<0 or target<=0: return {}
	return {"current":current,"target":target,"caption":caption,"ratio":clampf(current/target,0.0,1.0)}

func set_available_techniques(records: Array[Dictionary]) -> void:
	techniques=records.duplicate(true)
	if selected_technique().is_empty(): selected_technique_id=""
	changed.emit()

func choose_technique(id: String) -> bool:
	if not techniques.any(func(record): return record.get("id","")==id): return false
	if loadout != null and id not in selected_ids: return select_books([id])
	selected_technique_id=id
	changed.emit()
	return true

func selected_technique() -> Dictionary:
	for record in techniques:
		if record.get("id","")==selected_technique_id: return record.duplicate(true)
	return {}

func technique_progress() -> Dictionary:
	var record:=selected_technique()
	return _progress(float(record.get("progress_current",-1)),float(record.get("progress_target",0)),str(record.get("name","")))

static func practice_item(state: MapLoadoutState, item_id: String) -> bool:
	var item := state.registry.get_item(item_id)
	return item != null and (item.training or item.category in ["weapon", "spell"])

func has_practice_item() -> bool:
	return loadout.inventory.get_instances().any(func(entry): return practice_item(loadout, entry.item_id))

func status(kind: String) -> String:
	if not error.is_empty():
		if kind == "technique" and _retry != null: return "点击“继续修炼”或“结束修炼”重试。"
		return error
	if kind == "technique" and not _notice.is_empty(): return _notice
	if elapsed_days >= duration_days and duration_days > 0:
		if kind == "technique" and selected_ids.size() > 1: return "点击书名，查看各本功法的收益。"
		return "本次修炼时段已满，可结束修炼。"
	if kind=="cultivation" and mode_id=="technique": return "本次专注功法，未安排修为修炼。"
	if kind=="technique":
		if mode_id=="cultivation": return "本次专注修为，未安排功法修习。"
		if waiting_for_books or selected_technique_id.is_empty(): return "请在左侧选择要修炼的功法。"
	if not started: return "准备就绪后，点击开始修炼。"
	if paused or not suspensions.is_empty(): return "修炼已暂停，当前进度保留。"
	if loadout!=null:
		if kind=="cultivation" and int(loadout.growth.progress)>=CultivationGrowth.target(loadout.growth):
			return "人界修为已圆满。" if int(loadout.growth.realm)==5 else "修为已满，可准备境界突破。"
		if not has_practice_item(): return "请将导引石或实练器具放入阵盘。"
		if kind=="technique" and not selected_technique().get("practice_error","").is_empty(): return selected_technique().practice_error
	if kind == "technique" and _selection_pending: return "今日仍修此书，次日起更换。"
	if kind == "technique" and float(selected_technique().get("progress_target", 0)) <= 0:
		return "当前修炼度：%s；修炼收益与升级所需修炼度待定。" % EffectSystem.number_text(float(selected_technique().get("progress_current", 0)))
	var stage_two: Variant = event.get("stage_two")
	if not stage_two is Dictionary: return ""
	var options: Variant = stage_two.get(kind+"_statuses",[])
	if not options is Array or options.is_empty(): return ""
	var interval := maxi(1,int(stage_two.get("status_interval_days",1)))
	return str(options[(elapsed_days/interval)%options.size()])

func bind(state: MapLoadoutState, status: MapPlayerStatus, path: String) -> bool:
	if state == null or status == null: error="修炼状态无效。"; return false
	loadout = state
	player = status
	save_path = path
	site = {} if direct_resource_cultivation else CultivationGrowth.rules().sites.get(event.id,{}).duplicate(true)
	if not direct_resource_cultivation and site.is_empty(): error="此修炼点尚未配置收益。"; return false
	refresh_records()
	_sync_board()
	if simulation == null or not error.is_empty(): return false
	waiting_for_books=mode_id!="cultivation"
	if waiting_for_books:
		paused=true
		if not state.knowledge.primary_book_id.is_empty(): select_books([state.knowledge.primary_book_id])
	return simulation != null and error.is_empty()

func refresh_records() -> void:
	if loadout == null: return
	techniques.clear()
	for record: Dictionary in loadout.storage_records():
		if record.category != "book" or record.get("reading_only",false): continue
		record.practice_error = CultivationGrowth.book_error(loadout.growth,loadout.registry.library,loadout.knowledge,record.id)
		techniques.append(record)
	if player.cultivation_required == 0:
		# No next target at the final realm. Leave the generic invalid-target guard intact.
		cultivation_progress = {"current": player.cultivation_progress, "target": 0, "caption": "修为已圆满", "ratio": 1.0}
		changed.emit()
	else:
		set_cultivation_progress(player.cultivation_progress,player.cultivation_required,"当前修为 %s" % CultivationGrowth.display(player.cultivation_progress))

func last_day_in_progress() -> bool:
	# A change requested after today's first tick only applies on a subsequent day.
	return started and loadout != null and elapsed_days == duration_days - 1 \
		and int(loadout.growth.get("day_usec", 0)) > 0 and not selected_ids.is_empty()

func select_books(ids: Array) -> bool:
	if _retry != null or _committing or elapsed_days >= duration_days or last_day_in_progress(): return false
	if ids.size()>int(site.get("slots",1)): return false
	var unique: Array[String] = []
	for id: String in ids:
		if id in unique or not techniques.any(func(record): return record.id==id and record.get("practice_error","").is_empty()): return false
		unique.append(id)
	# Preparation chooses the recipients of future payments, even on a carried-over day.
	if started and loadout != null and int(loadout.growth.get("day_usec",0)) > 0 and not selected_ids.is_empty():
		_selection_pending = unique != selected_ids
		if _selection_pending: pending_ids = unique
		else: pending_ids.clear()
	else:
		selected_ids = unique
		pending_ids.clear()
		_selection_pending = false
		selected_technique_id = "" if unique.is_empty() else unique[0]
	waiting_for_books = mode_id != "cultivation" and unique.is_empty()
	if waiting_for_books: paused = true
	_notice = ""
	changed.emit()
	return true

func view_next_book() -> void:
	var ids := selected_ids
	if ids.is_empty(): return
	selected_technique_id=ids[(ids.find(selected_technique_id)+1)%ids.size()]
	changed.emit()

func displayed_gain() -> float:
	return int(gains.get(selected_technique_id,0))/100.0

func _sync_board() -> void:
	if loadout == null: return
	if simulation == null:
		var member := PartyMemberState.new(player.battle_snapshot().character,loadout.registry)
		member.roots = loadout.growth.roots.duplicate()
		var copy := MapLoadoutStore.candidate(loadout)
		if not copy.error.is_empty(): error=copy.error; return
		member.inventory=copy.state.inventory
		member.knowledge=loadout.knowledge
		member.test_spell_access=loadout.content_grants.get(MapLoadoutState.TEST_SPELL_GRANT,false)
		member.board=loadout.board
		for key: String in player.resources: member.set(key,player.resources[key])
		simulation=CultivationTraining.new(member,loadout.registry)
		simulation.use_actual_resource_payments=direct_resource_cultivation
		for id: String in simulation.timeline.timers:
			if simulation._definitions[id].combat.get("prepared",false): simulation.timeline.set_enabled(id,false)
		if not simulation.start(): error=simulation.configuration_error; simulation=null
	else:
		var member: PartyMemberState=simulation.state.teams[0][0]
		var new_ids := {}
		for entry: Dictionary in loadout.inventory.get_instances(): new_ids[entry.instance_id]=entry
		var copy := MapLoadoutStore.candidate(loadout)
		if not copy.error.is_empty(): error=copy.error; return
		for id: String in simulation._definitions.keys():
			if not new_ids.has(id): simulation.detach(id)
		member.inventory=copy.state.inventory
		member.board=loadout.board
		member.knowledge=loadout.knowledge
		for key: String in player.resources: member.set(key,player.resources[key])
		for key: String in player.maxima: member.definition["max_"+key]=player.character_definition["max_"+key]
		for id: String in new_ids:
			if not simulation._definitions.has(id): simulation.attach(member,0,id,true)
		for id: String in simulation.timeline.timers:
			if simulation._definitions.has(id) and simulation._definitions[id].combat.get("prepared",false): simulation.timeline.set_enabled(id,false)
		if simulation.t01 != null:
			simulation.t01.refresh_equipment(member)
			simulation.configuration_error = simulation.t01.configuration_issue()
			error = simulation.configuration_error
	refresh_records()

func advance(delta: float, flush := false) -> void:
	if loadout==null or not active or paused or not suspensions.is_empty() or elapsed_days>=duration_days: return
	if simulation==null or _committing or _retry != null: return
	_tick += maxf(0,delta)*speed
	if not flush and _tick<1.0: return
	var remaining := _tick
	_tick=0.0
	var previous_layer := int(loadout.growth.layer)
	var previous_realm := int(loadout.growth.realm)
	var committed := true
	while remaining>=0.000001 and not paused and elapsed_days<duration_days and simulation!=null and not simulation.state.is_finished():
		var to_day_end := seconds_until_day_end()
		if to_day_end <= 0.0: break
		var duration := minf(remaining, minf(1.0, maxf(to_day_end, 0.000001)))
		var time_before := simulation.state.time_usec
		var day_before := int(loadout.growth.get("day_usec",0))
		var elapsed_before := elapsed_days
		committed = _advance_chunk(duration)
		if not committed: break
		remaining -= duration
		if simulation == null or (simulation.state.time_usec == time_before and int(loadout.growth.get("day_usec",0)) == day_before and elapsed_days == elapsed_before): break
	# Report only committed steps, once per batch, even if a later write failed.
	if previous_realm == int(loadout.growth.realm) and previous_layer < int(loadout.growth.layer):
		layer_advanced.emit(previous_layer)
	if not committed:
		changed.emit()
		return
	if elapsed_days>=duration_days: _save_completion()
	changed.emit()

func _site_scale() -> float:
	var realm := mini(int(loadout.growth.realm),int(site.realm))
	return pow(3.0,maxi(0,realm-1))

func daily_cap() -> int:
	if loadout == null or direct_resource_cultivation: return 0
	return CultivationGrowth.cents(minf(float(site.cap)*_site_scale(),6.0 if int(loadout.growth.realm)==0 else INF))

func _advance_chunk(seconds: float) -> bool:
	error=""
	var revision := loadout.revision
	var prepared := MapLoadoutStore.candidate(loadout)
	if not prepared.error.is_empty(): error=prepared.error; paused=true; return false
	var next: MapLoadoutState=prepared.state
	var growth := next.growth
	var scale := 1.0 if direct_resource_cultivation else _site_scale()
	# Legacy paid-day markers no longer grant a bonus or create a charge.
	growth.day_paid=false
	var cap := daily_cap()
	var mode: Array=CultivationGrowth.rules().modes[mode_id]
	var simulation_started_usec: int=simulation.state.time_usec
	simulation.advance(seconds)
	var advanced_usec := simulation.state.time_usec-simulation_started_usec
	if not simulation.configuration_error.is_empty(): error=simulation.configuration_error; paused=true; return false
	var events := simulation.drain_events()
	var member: PartyMemberState=simulation.state.teams[0][0]
	for key: String in player.resources: growth.resources[key]=CultivationGrowth.cents(float(member.get(key)))
	var gained := 0
	var books_gained := {}
	for payment: Dictionary in simulation.take_payments():
		var available := 0
		var value := 0
		if direct_resource_cultivation:
			value=CultivationGrowth.cents(float(payment.stamina)+float(payment.spirit))
		else:
			available = CultivationGrowth.cents(scale*(float(site.stamina)*float(payment.stamina)+float(site.spirit)*float(payment.spirit)))
			if enforce_daily_cap:
				available = mini(maxi(0,cap-int(growth.budget)),available)
				growth.budget=int(growth.budget)+available
			value=MapLoadoutState.Achievements.cultivation(next,CultivationGrowth.cents(available/100.0*float(mode[0])))
		var payment_offset := int(payment.at)-simulation_started_usec
		var credited := int(award_cultivation.call(next,value,payment_offset)) if award_cultivation.is_valid() else CultivationGrowth.award(growth,value)
		if credited<value and not direct_resource_cultivation: next.achievements.cultivation_remainder=0
		gained += credited
		if credited>0:
			events.append({"kind":"cultivation_gained","value":credited/100.0,"at_usec":payment.at,
				"spent_stamina":payment.stamina,"spent_spirit":payment.spirit,
				"instance_id":payment.instance_id,"item_id":payment.item_id,"owner_id":payment.owner_id,"target_id":payment.owner_id})
		for id: String in selected_ids:
			var book: Dictionary=next.registry.library.books[id]
			if payment.element!="all" and payment.element!=book.element: continue
			if not next.storage.entries().any(func(entry): return entry.item_id==id): continue
			var book_value := CultivationGrowth.cents(available/100.0*float(mode[1]))
			books_gained[id]=int(books_gained.get(id,0))+CultivationGrowth.award_book(growth,next.registry.library,next.knowledge,id,book_value)
	# Only a credited ordinary session is a story fact. A failed step stays private until retry.
	if not direct_resource_cultivation and (gained > 0 or books_gained.values().any(func(amount): return amount > 0)):
		next.narrative.flags[STARTED_FLAG] = true
	# The shared calendar stores a fraction of a 60-second ordinary day.
	# Scale only calendar time; item CD and status timers keep simulation seconds.
	growth.day_usec=int(growth.day_usec)+roundi(advanced_usec*60.0/calendar_day_seconds)
	var completed := int(growth.day_usec)>=60000000
	if completed:
		growth.day_usec=int(growth.day_usec)%60000000; growth.budget=0; growth.day_paid=false
		error=next.advance_days(1,event.id)
	if error.is_empty() and not direct_resource_cultivation and is_equal_approx(calendar_day_seconds,60.0):
		MapLoadoutState.Achievements.add(next,"training_usec",simulation.state.time_usec-simulation_started_usec)
	if error.is_empty() and before_step_save.is_valid(): error=before_step_save.call(next,advanced_usec)
	if not error.is_empty():
		paused = true
		simulation = null
		return false
	var step := Step.new()
	step.candidate = next
	step.revision = revision
	step.gained = gained
	step.books = books_gained
	step.completed = completed
	step.events = events
	return _commit_step(step)

func _commit_step(step: Step) -> bool:
	_committing = true
	var committed := _write_step(step)
	_committing = false
	return committed

func _write_step(step: Step) -> bool:
	if step.revision != loadout.revision:
		# Never publish a stale candidate over another action or a loaded save.
		_retry = null
		simulation = null
		paused = true
		error = "行囊状态已变化，请重新开始修炼。"
		return false
	var next := step.candidate
	var custom := persist_step.is_valid()
	error = persist_step.call(next) if custom else MapLoadoutStore.save(next, save_path)
	if not error.is_empty():
		paused = true
		_retry = step
		return false
	_retry = null
	# restore publishes once. A changed listener may have already dirtied the next revision.
	var saved_revision := step.revision + 1
	error = loadout.restore(next.snapshot())
	if not error.is_empty():
		paused = true
		simulation = null
		return false
	if not custom and not save_path.is_empty(): step_saved.emit(save_path, saved_revision)
	var member: PartyMemberState = simulation.state.teams[0][0]
	player.achievements=loadout.achievements
	player.apply_growth(loadout.growth)
	cultivation_gain += step.gained
	for id: String in step.books: gains[id] = int(gains.get(id,0)) + int(step.books[id])
	if step.completed:
		elapsed_days += 1
		if _selection_pending:
			if elapsed_days < duration_days:
				selected_ids = pending_ids.duplicate()
				selected_technique_id = "" if selected_ids.is_empty() else selected_ids[0]
			pending_ids.clear()
			_selection_pending = false
	for key: String in player.resources: member.set(key,player.resources[key])
	for key: String in player.maxima: member.definition["max_"+key]=player.character_definition["max_"+key]
	member.cultivation_rank_id=player.cultivation_rank_id
	member.definition.cultivation_layer=int(loadout.growth.layer)
	member.knowledge=loadout.knowledge
	refresh_records()
	# Presentation follows a successful commit; failed saves must remain silent.
	presentation_events.emit(step.events)
	return true

func breakthrough_preview() -> String:
	if loadout == null: return ""
	var g := loadout.growth
	var realms: Variant = CultivationGrowth.rules().get("realms")
	var realm := int(g.get("realm",-1))
	if not realms is Array or realm < 0 or realm >= realms.size(): return ""
	var rule: Dictionary=realms[realm]
	return "成功率%d%%，耗时%d天。\n%s" % [roundi(CultivationGrowth.breakthrough_chance(g)*100),int(rule.days),"引气必成。" if realm==0 else "失败扣除20%突破准备修为。"]

func breakthrough() -> bool:
	if loadout==null: return false
	# An active panel attempt has its own deadline and atomic settlement.
	if loadout.growth.has("breakthrough_attempt"): return false
	if not _flush(): return false
	var prepared := MapLoadoutStore.candidate(loadout)
	if not prepared.error.is_empty(): error=prepared.error; changed.emit(); return false
	var next: MapLoadoutState=prepared.state
	var g := next.growth
	var needed := CultivationGrowth.target(g)
	if needed<=0 or int(g.progress)<needed or (int(g.realm)>0 and int(g.layer)<10): return false
	var realms: Variant = CultivationGrowth.rules().get("realms")
	var realm := int(g.get("realm",-1))
	if not realms is Array or realm < 0 or realm >= realms.size(): return false
	var rule: Dictionary=realms[realm]
	var rng := RandomNumberGenerator.new()
	rng.seed=1792390426+int(g.breakthrough_serial)
	var success := rng.randf()<CultivationGrowth.breakthrough_chance(g)
	g.breakthrough_serial=int(g.breakthrough_serial)+1
	if success:
		var before := CultivationGrowth.maxima(g)
		CultivationGrowth.advance_realm(g)
		CultivationGrowth.settle_practice(next.registry.library, next.knowledge, int(g.realm))
		var after := CultivationGrowth.maxima(g)
		for key: String in g.resources: g.resources[key]=int(g.resources[key])+(int(after[key])-int(before[key]))*100
	else: g.progress=needed-CultivationGrowth.cents(needed/100.0*0.2)
	next.cultivation_rank_id=CultivationGrowth.rank_id(g)
	error=next.advance_days(int(rule.days),event.id)
	if error.is_empty(): error=MapLoadoutStore.save(next,save_path)
	if not error.is_empty(): changed.emit(); return false
	error=loadout.restore(next.snapshot())
	if not error.is_empty(): changed.emit(); return false
	player.achievements=loadout.achievements
	player.apply_growth(loadout.growth)
	paused=true
	preload("res://scripts/entry/save_checkpoints.gd").after_action(loadout,save_path,"breakthrough_complete")
	_completion_saved = true
	error="突破成功，已晋入"+player.rank_name if success else "突破未成，需补足准备修为。"
	# A breakthrough ends the old training context; no old cooldown earns again.
	simulation=null
	refresh_records(); changed.emit()
	return success
