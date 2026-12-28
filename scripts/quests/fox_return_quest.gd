extends RefCounted
## The coop shares one map stop and one settlement objective across all visits.
const ID := "quest.character.jishehoutou"
const GATE := "fox_return_after_qi"
const FIRST_SLASH := "base.map_event.companion.ali.first_slash"
const SLASH_SEEN := "base.story.companion.ali.first_slash_seen"
const Roster = preload("res://scripts/core/companion_roster.gd")
const STEPS := ["invite","ask","search","settle","home"]
const BRANCHES := ["first.empty","first.one","first.defer","first.basket","first.paid",
	"revisit.same_day","revisit.later_day","revisit.prompt","revisit.empty","revisit.one",
	"revisit.defer","revisit.defer_again","revisit.paid","leave"]
const WAIT_AFTER := ["first.basket","revisit.empty","revisit.one","revisit.defer","revisit.defer_again"]

# The notice is local to the town board. Crossing into town needs no separate receipt.
static func unlocked(growth: Dictionary) -> bool:
	return int(growth.get("realm",0)) >= 1

static func route_target(state: MapLoadoutState, def: Dictionary) -> String:
	if not unlocked(state.growth): return ""
	var step: int = state.quests[ID].done.size()
	if step >= STEPS.size(): return ""
	return def.scenes[STEPS[step]].location.point_id

static func valid_history(quests: Dictionary, narrative: Dictionary, growth: Dictionary, def: Dictionary) -> bool:
	var saved: Dictionary = quests.get(ID,{})
	if not saved.get("accepted_location","").is_empty() and not unlocked(growth): return false
	return Roster.joined(narrative,def.companion_id)==(def.final in saved.get("done",[]))

# The battle clock, weapon damage and replay are not proof of a paw strike.
static func won_with_slash(battle: GameState) -> bool:
	if battle.result!="victory": return false
	for runtime: Dictionary in battle.trait_runtime.values():
		if runtime.side==0 and runtime.owner_id==Roster.FOX and runtime.trait.id=="base.trait.ali.moon_slash" and runtime.activation_count>0:
			return true
	return false

static func first_slash_event(def: Dictionary, presentation: Dictionary, narrative: Dictionary) -> Dictionary:
	if not Roster.joined(narrative,Roster.FOX) or narrative.flags.get(SLASH_SEEN,false): return {}
	var scene: Dictionary = def.human_slash if Roster.human(narrative) else def.first_slash
	var lines := []
	for i in scene.lines.size(): lines.append(DialogueJournal.render_event_line(scene,i,narrative))
	return {"id":FIRST_SLASH,"type":"dialogue","speaker_id":"base.map_player.chen_yu",
		"presentation":presentation,"lines":lines,"line_speakers":scene.get("line_speakers",[]),"story_flags_on_complete":[SLASH_SEEN]}

static func _branch(def: Dictionary, step: String) -> Dictionary:
	var part: Dictionary = def.payment
	for field in step.split("."): part = part.get(field,{})
	return part

static func configuration_error(def: Dictionary, speakers: Dictionary) -> String:
	if def.get("gate") != GATE: return "寻鸡告示开放条件无效。"
	var slash: Variant = def.get("first_slash")
	if not slash is Dictionary or not slash.get("lines") is Array or slash.lines.is_empty(): return "小狐狸首次出爪对白缺失。"
	for line: Variant in slash.lines:
		if not line is String or line.strip_edges().is_empty(): return "小狐狸首次出爪对白无效。"
	var line_error := DialogueJournal.female_lines_error(slash)
	if not line_error.is_empty(): return line_error
	if not Roster.JOINED.has(def.companion_id) or def.join_message.is_empty(): return "小狐狸入队配置无效。"
	if def.payment.quantity!=2 or def.payment.choice_accept.is_empty() or def.payment.choice_defer.is_empty(): return "鸡钱选项配置无效。"
	var art: Dictionary = def.scenes.settle.get("illustration",{})
	if not art.is_empty() and art.get("payment_step") not in BRANCHES: return "鸡舍插图的赔付分支无效。"
	for step: String in BRANCHES:
		var branch := _branch(def,step)
		if branch.get("lines",[]).is_empty() or branch.lines.size()!=branch.get("line_speakers",[]).size(): return "鸡舍对白缺失："+step
		if art.get("payment_step")==step and not WorldCalendar.integer_between(art.get("start_line",0),0,branch.lines.size()-1): return "鸡舍插图起始句无效："+step
		for i in branch.lines.size():
			if branch.lines[i].is_empty() or not speakers.has(branch.line_speakers[i]): return "鸡舍对白或说话人无效："+step
	return ""

static func valid(saved: Dictionary, def: Dictionary) -> bool:
	if saved.done!=STEPS.slice(0,saved.done.size()) or saved.updated_at<saved.accepted_at: return false
	if not saved.active.is_empty() and (saved.done.size()>=STEPS.size() or saved.active!=STEPS[saved.done.size()]): return false
	if (saved.active.is_empty() and saved.done.is_empty())!=saved.accepted_location.is_empty(): return false
	if saved.get("outing_started",false) or (saved.reward_pending and saved.active!=def.final) or saved.unmet: return false
	if saved.get("variant","")!="" and (saved.active!="invite" or saved.variant!="again"): return false
	var step: Variant = saved.get("payment_step","")
	if not step is String or (saved.has("payment_step") and (saved.active!="settle" or step not in BRANCHES)): return false
	if not saved.get("basket_warned",false) is bool: return false
	if saved.get("basket_warned",false) and "settle" not in saved.done and not step.begins_with("revisit.") and step!="leave": return false
	if step in ["revisit.defer","revisit.defer_again"] and not saved.get("basket_warned",false): return false
	if saved.get("deferred",false):
		if saved.active=="invite":
			var invite: Dictionary = def.scenes.invite
			return saved.line==invite.variants.get(saved.get("variant",""),invite).choice_line
		if step not in WAIT_AFTER or saved.line!=_branch(def,step).lines.size()-1: return false
	return true

static func settlement(event: Dictionary, def: Dictionary, saved: Dictionary) -> void:
	var step: String = saved.get("payment_step","")
	# All payment branches preload under the same scene ID, but use separate line numbers.
	if event.get("illustration",{}).get("payment_step","")!=step:
		event.erase("illustration")
	if not step.is_empty():
		var part := _branch(def,step)
		event.lines = part.lines
		event.line_speakers = part.line_speakers
	if step in ["","revisit.prompt"]:
		event.choice_line = event.lines.size()-1
		event.choice_accept = def.payment.choice_accept
		event.choice_defer = def.payment.choice_defer

static func _start(saved: Dictionary, step: String) -> void:
	saved.payment_step = step
	saved.line = 0
	saved.deferred = false

static func revisit(saved: Dictionary, day: int) -> void:
	# While waiting, updated_at is the day the basket dialogue actually ended.
	if saved.payment_step=="first.basket":
		_start(saved,"revisit.same_day" if day==saved.updated_at else "revisit.later_day")
	else: _start(saved,"revisit.prompt")

static func choose(state: MapLoadoutState, saved: Dictionary, def: Dictionary, pay: bool) -> void:
	var first: bool = saved.get("payment_step","")==""
	var response := "defer"
	if pay:
		var price := int(def.payment.quantity)
		if state.spirit_stones>=price:
			state.spirit_stones -= price
			response = "paid"
		else: response = "empty" if state.spirit_stones==0 else "one"
	elif not first:
		if saved.get("basket_warned",false): response = "defer_again"
		saved.basket_warned = true
	_start(saved,("first." if first else "revisit.")+response)

# Only the shared departure line finishes settlement. The paid cursor itself
# is the receipt until then, so reopening a save cannot run the choice again.
static func continue_settlement(saved: Dictionary) -> bool:
	var step: String = saved.payment_step
	match step:
		"first.empty","first.one","first.defer": _start(saved,"first.basket")
		"revisit.same_day","revisit.later_day": _start(saved,"revisit.prompt")
		"first.paid","revisit.paid": _start(saved,"leave")
		"leave":
			saved.erase("payment_step")
			return false
		_:
			# Only unpaid responses can end a visit. A choice has to be answered first.
			assert(step in WAIT_AFTER)
			saved.deferred = true
	return true

static func payment_visible(saved: Dictionary, def: Dictionary) -> bool:
	return "settle" in saved.done or (saved.active=="settle" and (saved.has("payment_step") or saved.line==def.scenes.settle.lines.size()-1))
