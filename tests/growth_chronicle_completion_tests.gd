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
	# River's final real command, including failed atomic persistence.
	var raw := initial.duplicate(true)
	var river := RiverQuest.initial()
	var scene: Dictionary = RiverQuest.data.scenes.closing
	river.done = requirements(RiverQuest.data.scenes, "closing")
	river.accepted_location = RiverQuest.RIVER
	river.active = "closing"
	river.line = scene.lines.size() - 1
	river.location = {"map_id": scene.map_id, "point_id": scene.point_id}
	raw.quests[RiverQuest.ID] = river
	raw.map_location = river.location.duplicate()
	if install(raw, "river"):
		var before := state.snapshot()
		check(not RiverQuest.command(state, OUT + "absent/blocked.json", "advance").is_empty(), "failed completion save reported")
		check(state.snapshot() == before, "failed completion leaves live story and age receipt unchanged")
		check(RiverQuest.command(state, OUT + "working.json", "advance").is_empty(), "river final line completes")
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
	if install(raw, "homecoming"):
		check(HomecomingQuest.command(state, OUT + "working.json", "advance").is_empty(), "rejoice final line completes")
		receipt("base.chronicle.first_qi", "homecoming")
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
