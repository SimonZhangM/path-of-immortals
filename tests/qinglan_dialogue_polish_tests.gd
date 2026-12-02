extends "res://tests/female_player_tone_tests.gd"
## Approved copy, old cursor migration, and first-read calendar variants.
const D = preload("res://scripts/quests/qinglan_departure_quest.gd")
const TP := "base.dialogue.tangyinghe.life.01"
var directory := "res://artifacts/qinglan-dialogue-polish-20261202/"

func approved_copy() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/sources/qinglanzong-dialogue-review-20261202.json"))
	for group: Dictionary in manifest.groups:
		for row: Dictionary in group.changes:
			if row.after==null: continue
			var value: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://"+row.file))
			for key: Variant in row.pointer: value = value[key]
			check(value==row.after,"approved copy exact: "+row.locator+"/"+str(row.line))
	for name: String in ["fangzhili","peizhaoheng","wenjianxi","chengsuning","tangyinghe","liangshoucheng","fangzhili_mission"]:
		var lib := NpcDialogueLibrary.new()
		check(lib.load_file("res://data/dialogues/"+name+".json").is_empty(),"NPC loads: "+name)
	check(D.configuration_error().is_empty(),"quest data and sequential maps validate")

func root_migrations() -> void:
	for suffix: String in ["1","2","3","4","5","other"]:
		var name := "root_test_"+suffix
		var entry: Dictionary = D.data.scenes[name]
		var old_count: int = entry.lines.size()+(2 if suffix in ["2","5"] else 0)
		for revision: int in [0,1,2,3]:
			var count: int = entry.legacy_line_map.size() if revision==0 else old_count
			for line in count:
				var raw := D.initial()
				raw.merge({"dialogue_revision":revision,"accepted_location":D.data.accepted_location,"active":name,"line":line,"location":D.data.locations.root_test.duplicate(true),"token_received":true,"done":["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion"]},true)
				var expected: int = int(entry.legacy_line_map[line]) if revision==0 else line
				if suffix=="2": expected = expected if expected<11 else maxi(11,expected-2)
				if suffix=="5": expected = expected if expected<13 else maxi(13,expected-2)
				var migrated := D.normalized(raw)
				check(D.valid(raw) and migrated.line==expected and D.valid(migrated),"root cursor maps "+suffix+"/v"+str(revision)+"/"+str(line))
				check(D.normalized(migrated)==migrated,"migration idempotent")
				raw.line = count
				check(not D.valid(raw),"out of range old cursor rejected")
		check(entry.illustration.root_display.start_line==4,"root reveal trigger retained")
		if suffix in ["2","5"]:
			check(not str(entry.lines).contains("有几系灵根，就得几系一起学吗？"),"duplicate teaching removed only in handled branch")

func calendar_variants() -> void:
	var lib := NpcDialogueLibrary.new()
	check(lib.load_file("res://data/dialogues/tangyinghe.json").is_empty(),"Tang loads")
	for gender: String in ["male","female",""]:
		for info: Array in [[359,359,"arrival_this_year","我今年才来的。"],[359,360,"arrival_last_year","我是去年入门的。"],[359,1080,"arrival_earlier","我是在"+WorldCalendar.year_text(359)+"入门的。"],[-1,1080,"arrival_unknown","我是在沈砚舟师兄引荐之后入门的。"]]:
			var n := opening(lib,gender)
			if info[0]>=0: n.milestone_days = {D.JOINED_FLAG:info[0]}
			var day: int = info[1]
			check(DialogueJournal.select(n,lib,"life",day,{}).is_empty(),"select first arrival talk")
			DialogueJournal.advance(n,lib,day)
			check(DialogueJournal.view(n,lib,{}).rows[-1].text=="你呢，什么时候入的门？","asks before knowing")
			# Cross a year after opening: the chosen wording must remain fixed.
			DialogueJournal.advance(n,lib,day+720)
			check(n.npcs[lib.definition.id].variants[TP]==info[2],"first-read date selects expected variant")
			check(DialogueJournal.view(n,lib,{}).rows[-1].text==info[3],"calendar answer accurate and frozen")
			var restored := DialogueJournal.normalized(JSON.parse_string(JSON.stringify(n)))
			check(DialogueJournal.valid_record(restored) and lib.journal_error(restored.npcs[lib.definition.id]).is_empty(),"partial calendar branch serializes")
			finish(restored,lib)
			check(texts(DialogueJournal.view(restored,lib,{})).contains(info[3]),"history preserves original answer")
			check(restored.flags.get("base.story.tangyinghe.knows_arrival",false),"knowledge fact still granted after exchange")
	# Already-seen legacy dialogue has no variant receipt; keep its original wording.
	var old := opening(lib,"female")
	old.npcs[lib.definition.id].selected = "life"
	old.npcs[lib.definition.id].seen[TP] = 3
	old.npcs[lib.definition.id].order.append(TP)
	old.npcs[lib.definition.id].cursor.life = TP
	check(lib.journal_error(old.npcs[lib.definition.id]).is_empty(),"old partially read base branch valid")
	DialogueJournal.advance(old,lib,2000)
	check(not old.npcs[lib.definition.id].get("variants",{}).has(TP),"old read history is not silently switched")
	check(texts(DialogueJournal.view(old,lib,{})).contains("我今年才来的。"),"old historic statement retained")
	for bad: Variant in [[],{"bad":0},{D.JOINED_FLAG:0.5},{D.JOINED_FLAG:-1},{D.JOINED_FLAG:"1"}]:
		check(not DialogueJournal.valid_milestone_days(bad),"bad story date rejected")
	for bad: Variant in [[],{"milestone":"x","min":0},{"milestone":D.JOINED_FLAG,"min":2,"max":1},{"milestone":D.JOINED_FLAG,"min":0.1}]:
		check(not DialogueConditions.error({"requires_calendar_years_since":bad}).is_empty(),"bad year condition rejected")

func live_and_transactions() -> void:
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0,true)
	var map = load("res://scenes/maps/qinglanzong.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	for i in 5: await process_frame
	check(map.startup_error.is_empty(),"actual sect map and controllers start")
	if not map.startup_error.is_empty(): map.queue_free(); return
	var state: MapLoadoutState = map.loadout
	var raw := state.snapshot()
	var saved := D.initial()
	saved.merge({"accepted_location":D.data.accepted_location,"active":"registration","line":D.data.scenes.registration.lines.size()-1,"token_received":true,"location":D.data.locations.registration.duplicate(true),"done":["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro","trial_battle","trial_passed"]},true)
	raw.quests[D.ID] = saved
	raw.map_location = saved.location.duplicate(true)
	raw.narrative.erase("milestone_days")
	check(state.restore(raw).is_empty(),"registration tail fixture restores")
	var before := state.snapshot()
	check(not D.command(state,directory+"missing/child.json","advance").is_empty() and state.snapshot()==before,"failed save does not record enrollment or membership")
	var path := directory+"registration.json"
	var today := WorldCalendar.current_day(state.calendar)
	check(D.command(state,path,"advance").is_empty(),"finish registration atomically")
	check(state.narrative.milestone_days[D.JOINED_FLAG]==today and state.narrative.flags[D.JOINED_FLAG],"exact enrollment date accompanies membership")
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(state.restore(disk).is_empty() and state.narrative.milestone_days[D.JOINED_FLAG]==today,"date survives disk restore")
	var legacy := state.snapshot()
	legacy.narrative.erase("milestone_days")
	check(state.restore(legacy).is_empty(),"old registered save restores")
	D.sync_membership_flags(state)
	check(not state.narrative.get("milestone_days",{}).has(D.JOINED_FLAG),"load does not invent old enrollment date")
	var invalid := state.snapshot()
	invalid.narrative.milestone_days = {D.JOINED_FLAG:today+1}
	check(not state.restore(invalid).is_empty(),"future milestone rejected by full save")
	map.queue_free()
	for i in 5: await process_frame

func run() -> void:
	directory += "run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	MapLoadoutStore.GameSaveSession.index_path = directory+"session.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	approved_copy()
	root_migrations()
	calendar_variants()
	npc_tone_checks()
	await live_and_transactions()
	print("QINGLAN DIALOGUE POLISH: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
