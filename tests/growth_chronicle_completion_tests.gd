extends SceneTree
const C = preload("res://scripts/quests/growth_chronicles.gd")
const OUT := "res://artifacts/tudimiao-chronicle-age-20261126/"
var checks := 0
var failures := 0
var state: MapLoadoutState
var initial: Dictionary

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func requirements(scenes: Dictionary, key: String, result: Array = []) -> Array:
	for required: String in scenes[key].get("requires", []):
		requirements(scenes, required, result)
		if required not in result: result.append(required)
	return result

func pure_checks() -> void:
	var calendar := WorldCalendar.initial([5, 9])
	WorldCalendar.advance(calendar, 360, "test.birthday")
	var initial_age := int(JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json")).age)
	for record: Dictionary in C.catalog():
		var quests := {}
		var narrative := {"flags": {}, "npcs": {}}
		for condition: Dictionary in record.requires:
			match condition.source:
				"quest": quests[condition.id] = {"done": condition.done.duplicate()}
				"npc": narrative.npcs[condition.id] = {"done": condition.done.duplicate()}
				"flag": narrative.flags[condition.id] = true
		C.record_new({}, {}, quests, narrative, calendar)
		var receipt: Dictionary = narrative.get("chronicles", {}).get(record.id, {})
		check(receipt.get("age") == initial_age + 1 and receipt.get("completed_day") == WorldCalendar.current_day(calendar), "completion records birthday-based age: " + record.title)
		var projected := C.entries(quests, narrative)
		check(projected.any(func(entry): return entry.id == record.id and entry.get("completed_age") == initial_age + 1), "display uses stored age: " + record.title)
		var extreme := narrative.duplicate(true)
		extreme.chronicles[record.id].age = WorldCalendar.MAX_DAY
		var original := extreme.duplicate(true)
		check(C.valid_receipts(extreme.chronicles, calendar), "unreliable age does not invalidate save")
		var rows := C.entries(quests, extreme, {}, calendar)
		check(rows.any(func(row): return row.id == record.id and not row.has("completed_age") and not row.has("completed_day")) and extreme == original, "unknown age is display only")
		check(C.entries(quests, narrative, {}, calendar).any(func(row): return row.id == record.id and row.completed_age == initial_age + 1), "real historical age remains")
		var copy := narrative.duplicate(true)
		var later := calendar.duplicate(true)
		WorldCalendar.advance(later, 720, "test.later")
		C.record_new(quests, narrative, quests, narrative, later)
		check(copy == narrative, "rereading and later birthdays cannot rewrite age: " + record.title)
		narrative.erase("chronicles")
		C.record_new(quests, narrative, quests, narrative, later)
		check(not narrative.has("chronicles"), "legacy completion cannot acquire today's age: " + record.title)
	check(not C.valid_receipts({"base.chronicle.river_aid": {"age": -1, "completed_day": 1}}), "invalid age rejected")
	check(not C.valid_receipts({"base.chronicle.river_aid": {"age": 16, "completed_day": WorldCalendar.current_day(calendar) + 1}}, calendar), "future receipt rejected")
	var young := calendar.duplicate(true)
	young.elapsed_days = 359
	var narrative := {}
	C.record_new({}, {}, {RiverQuest.ID: {"done": ["closing"]}}, narrative, young)
	check(narrative.chronicles["base.chronicle.river_aid"].age == initial_age, "day before birthday does not age early")

func install(raw: Dictionary, label: String) -> bool:
	var error := state.restore(raw)
	check(error.is_empty(), label + " fixture: " + error)
	return error.is_empty()

func receipt(id: String, label: String) -> void:
	check(state.narrative.get("chronicles", {}).has(id), label + " completion hook records receipt")
	check(MapLoadoutStore.save(state, OUT + "working.json").is_empty(), label + " saves")
	var before := state.narrative.duplicate(true)
	check(MapLoadoutStore.load_into(state, OUT + "working.json").is_empty() and state.narrative == before, label + " persists through JSON save/load")

func shows_both_gifts() -> bool:
	var text: String = C.entries(state.quests,state.narrative,state.granted_rewards)[0].summary
	return "晓岚" in text and "引气诀" in text

func legacy_parcels() -> void:
	var path := OUT+"parcels.json"
	var book:Dictionary=RiverQuest.data.scenes.gift_book.reward
	var board:Dictionary=RiverQuest.data.scenes.gift_board.reward
	check(state.add_reward(book)=="" and state.add_reward(board)=="","both grants")
	check(not C.entries(state.quests,state.narrative,state.granted_rewards).any(func(x):return x.id=="base.chronicle.river_aid"),"no closing")
	for pending in ["gift_book","gift_board"]:
		var raw:=initial.duplicate(true)
		var river:=RiverQuest.initial()
		river.accepted_location=RiverQuest.RIVER
		river.done=requirements(RiverQuest.data.scenes,"closing",[])
		river.done.append_array(["gift_board","closing"])
		river.parcels[pending]=RiverQuest.data.scenes[pending].reward
		raw.quests[RiverQuest.ID]=river
		if not install(raw,"legacy "+pending):continue
		check(state.add_reward(book if pending=="gift_board" else board)=="","other grant")
		check(MapLoadoutStore.save(state,path)=="" and MapLoadoutStore.load_into(state,path)=="","reload")
		check(not shows_both_gifts(),"packed gift is not received")
		var before:=state.snapshot()
		var stamp:=FileAccess.get_sha256(path)
		check(RiverQuest.command(state,OUT+"absent/blocked.json","claim_parcels")!="" and state.snapshot()==before and FileAccess.get_sha256(path)==stamp and not shows_both_gifts(),"failed claim unchanged")
		check(RiverQuest.command(state,path,"claim_parcels")=="" and MapLoadoutStore.load_into(state,path)=="" and shows_both_gifts(),"claim")
		check(not state.narrative.get("chronicles",{}).has("base.chronicle.river_aid") and RiverQuest.story(state).parcels.is_empty(),"no date added")
		before=state.snapshot()
		check(RiverQuest.command(state,path,"claim_parcels")=="" and before==state.snapshot(),"no repeat")
		var plain: Dictionary = C.entries(state.quests,state.narrative)[0]
		check(not "晓岚" in plain.summary and not plain.has("completed_age"), "projection never modifies the catalog or invents an age")
		for gift in [book, board]:
			var invalid := state.granted_rewards.duplicate(true)
			invalid[gift.id].quantity += 1
			check(C._summary(plain,invalid) == plain.summary, "wrong gift quantity")
			invalid[gift.id] = {"item_id":"base.material.zhixuecao", "quantity":gift.quantity}
			check(C._summary(plain,invalid) == plain.summary, "wrong gift type")
		var rule: Dictionary = plain.summary_with_gifts
		check(rule.requires_receipts==[book.id,board.id], "summary uses actual quest receipt IDs")
	for malformed in [null, {}, {"text":"gift"}, {"requires_receipts":[],"text":"gift"},
			{"requires_receipts":"invalid","text":"gift"}, {"requires_receipts":[book.id,board.id]},
			{"requires_receipts":[book.id,board.id],"text":" "}]:
		var entry := {"summary":"base","summary_with_gifts":malformed}
		check(C._summary(entry,state.granted_rewards)=="base", "incomplete gift configuration uses base summary")
	check(state.restore(initial).is_empty(), "reset after legacy parcel fixtures")

func run() -> void:
	root.get_node("SavePlaytime").set_process(false)
	DirAccess.make_dir_recursive_absolute(OUT)
	MapLoadoutStore.GameSaveSession.index_path = OUT + "index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	pure_checks()
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "base registry loads")
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json"))
	var created := MapLoadoutStore.create_state(registry, registry.get_board(registry.get_character(config.character_id).board_layout))
	state = created.state
	check(created.error.is_empty() and MapLoadoutStore.load_into(state, "").is_empty(), "isolated state starts")
	WorldCalendar.advance(state.calendar, 365, "test.fixture")
	initial = state.snapshot()
	legacy_parcels()
	# River's final real command, including failed atomic persistence.
	var raw := initial.duplicate(true)
	var river := RiverQuest.initial()
	var scene: Dictionary = RiverQuest.data.scenes.closing
	river.done = requirements(RiverQuest.data.scenes, "closing")
	river.accepted_location = RiverQuest.RIVER
	river.active = "closing"
	river.line = int(scene.reward_after_line)
	river.done.append("gift_board")
	river.location = {"map_id": scene.map_id, "point_id": scene.point_id}
	raw.quests[RiverQuest.ID] = river
	raw.map_location = river.location.duplicate()
	if install(raw, "river"):
		for key: String in ["gift_book","gift_board"]:
			check(state.add_reward(RiverQuest.data.scenes[key].reward)=="","gift "+key)
		var before := state.snapshot()
		check(not RiverQuest.command(state, OUT + "absent/blocked.json", "advance").is_empty(), "failed completion save reported")
		check(state.snapshot() == before, "failed completion leaves live story and age receipt unchanged")
		var path := OUT + "working.json"
		check(RiverQuest.command(state,path,"advance")=="" and RiverQuest.story(state).reward_pending,"wait for travel funds")
		check(RiverQuest.command(state,path,"accept")=="" and state.has_reward(scene.reward.id),"confirm funds")
		for i in range(int(scene.reward_after_line)+1,scene.lines.size()):
			check(not state.narrative.get("chronicles",{}).has("base.chronicle.river_aid"),"not before closing")
			if i==scene.lines.size()-1:
				before=state.snapshot()
				var stamp:=FileAccess.get_sha256(path)
				check(RiverQuest.command(state,OUT+"absent/blocked.json","advance")!="" and before==state.snapshot() and stamp==FileAccess.get_sha256(path),"closing failed no date")
			check(RiverQuest.command(state,path,"advance")=="","river line")
		check(RiverQuest.done(state,"closing") and "晓岚" in C.entries(state.quests,state.narrative,state.granted_rewards)[0].summary,"actual gifts visible")
		receipt("base.chronicle.river_aid", "river")
	var after_river := state.snapshot()
	# Homecoming rejoicing uses the same transaction as its completion flag.
	raw = after_river.duplicate(true)
	var home := HomecomingQuest.initial()
	home.accepted_location = HomecomingQuest.data.shop.map_id
	home.letter_received = true
	home.home_reunited = true
	home.guidance_completed = true
	home.active = "rejoice"
	home.line = HomecomingQuest.data.scenes.rejoice.lines.size() - 1
	home.location = HomecomingQuest.data.home.duplicate()
	raw.map_location = home.location.duplicate()
	raw.quests[HomecomingQuest.ID] = home
	raw.growth = CultivationGrowth.initial(1)
	raw.narrative.flags[HomecomingQuest.FIRST_QI_FLAG] = true
	for test_case in [[0,false],[0,true],[1,false]]:
		var stale := raw.duplicate(true)
		stale.growth = CultivationGrowth.initial(test_case[0])
		stale.narrative.flags[HomecomingQuest.FIRST_QI_FLAG] = test_case[1]
		if not install(stale,"unverified report"): continue
		check(HomecomingQuest.story(state).active.is_empty() and HomecomingQuest.ready_for_practice(state) and state.growth.realm==test_case[0],"only the stale cursor is cleared")
		check(not HomecomingQuest.completed(state) and not HomecomingQuest.rejoice_available(state) and not QinglanDepartureQuest.available(state),"no false success or farewell")
		state.quests[HomecomingQuest.ID] = home.duplicate(true)
		var before_report := state.snapshot()
		check(not HomecomingQuest.command(state,OUT+"stale.json","advance").is_empty() and state.snapshot()==before_report,"injected final line cannot grant completion")
	if install(raw, "homecoming"):
		check(HomecomingQuest.command(state, OUT + "working.json", "advance").is_empty(), "rejoice final line completes")
		receipt("base.chronicle.first_qi", "homecoming")
		var guide: Dictionary = HomecomingQuest.data.scenes.guidance.reward
		var first_qi: Dictionary = C.catalog().filter(func(row): return row.id == "base.chronicle.first_qi")[0]
		for wrong in [{"item_id":"base.material.zhixuecao","quantity":guide.quantity},{"item_id":guide.item_id,"quantity":guide.quantity+1}]:
			check(C._summary(first_qi,{guide.id:wrong}) == first_qi.summary, "mismatched stone receipt is not a gift")
		for receipts: Dictionary in [{},{guide.id:guide},{}]:
			var shown := C.entries(state.quests,state.narrative,receipts)
			check(shown.any(func(row): return row.id=="base.chronicle.first_qi" and ("导引石" in row.summary)==receipts.has(guide.id)),"the gift is shown only with its receipt, even after switching saves")
	# The three Qinglan receipts use the actual story command sink.
	var prior := ["mother", "pharmacy", "clinic", "outpost", "mountain_gate", "gate"]
	for key in ["reunion", "residence", "letters"]:
		raw = after_river.duplicate(true)
		var q := QinglanDepartureQuest.initial()
		q.accepted_location = QinglanDepartureQuest.data.accepted_location
		q.token_received = true
		q.done = prior.duplicate()
		if key != "reunion": q.done.append_array(["reunion", "root_test", "trial_intro", "trial_battle", "trial_passed", "registration"])
		if key == "letters":
			q.done.append("residence")
			q.visited_peaks = QinglanDepartureQuest.data.exploration.peaks.map(func(peak): return peak.id)
		q.active = key
		q.line = QinglanDepartureQuest.data.scenes[key].lines.size() - 1
		if key=="letters":
			q.letter_topic = "desk"
			q.line += QinglanDepartureQuest.data.scenes.letters.replies.desk.lines.size()
		q.location = QinglanDepartureQuest.data.locations.get(key, {"map_id": "base.map.quyu.qinglanzong", "point_id": "base.map.quyu.qinglanzong.point.n30"}).duplicate()
		if key == "reunion":
			var trigger: Dictionary = QinglanDepartureQuest.data.route_triggers.reunion
			q.location = {"map_id": trigger.map_id, "point_id": trigger.from_point}
			q.route_resume = {"route_id": trigger.route_id, "from": trigger.from_point, "to": trigger.to_point, "progress": trigger.progress, "destination": trigger.to_point, "pending_destination": ""}
		raw.map_location = q.location.duplicate()
		raw.quests[QinglanDepartureQuest.ID] = q
		if install(raw, key):
			check(QinglanDepartureQuest.command(state, OUT + "working.json", "advance").is_empty(), key + " final line completes")
			receipt({"reunion": "base.chronicle.departure", "residence": "base.chronicle.sect_entry", "letters": "base.chronicle.two_letters"}[key], key)
	for id: String in [MountainSideQuests.NAME, MountainSideQuests.MARKS]:
		raw = after_river.duplicate(true)
		var def: Dictionary = MountainSideQuests.data.quests[id]
		var key: String = def.final
		var side := MountainSideQuests.initial()
		side.accepted_location = def.accepted_location
		side.done = requirements(def.scenes, key)
		side.active = key
		side.line = def.scenes[key].lines.size() - 1
		side.location = def.scenes[key].location.duplicate()
		for step: String in side.done + [key]:
			if def.scenes[step].has("transfer"): side.transfers.append(step)
		for mark: String in def.get("marks", {}):
			if def.marks[mark].scene in side.done:
				side.records[mark] = {"status": "interpreted" if mark == "landing" else "observed", "observed_at": WorldCalendar.current_day(state.calendar)}
		raw.quests[id] = side
		raw.map_location = side.location.duplicate()
		if install(raw, id):
			check(MountainSideQuests.command(state, OUT + "working.json", id, "advance").is_empty(), key + " final line completes")
			receipt("base.chronicle.borrowed_name" if id == MountainSideQuests.NAME else "base.chronicle.first_journal", key)
	# Dialogue publishing records a newly completed pair, and doesn't stamp old pairs.
	if install(after_river, "family"):
		var prepared := MapLoadoutStore.candidate(state)
		var candidate: MapLoadoutState = prepared.state
		var done := ["base.dialogue.mother.mirror", "base.dialogue.mother.past"]
		candidate.narrative.npcs["base.npc.mother"] = {"seen": {done[0]: 1, done[1]: 1}, "done": done, "order": done.duplicate(), "cursor": {}, "selected": "family", "visits": {}}
		check(NpcDialogueActions._publish(state, candidate, OUT + "working.json").is_empty(), "family dialogue publishes")
		receipt("base.chronicle.family_past", "family")
	print("CHRONICLE COMPLETION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
