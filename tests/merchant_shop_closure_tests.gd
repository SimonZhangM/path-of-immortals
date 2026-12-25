extends "res://tests/river_quest_tests.gd"

const Merchant = preload("res://scripts/quests/merchant_road_quest.gd")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory = "res://artifacts/merchant-shop-closure-20261129/run-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path = directory+"auto.json"
	Session.index_path = directory+"session.json"
	Session.clear_selection()
	path = Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.get_node("GameSettings").set_application_focus(true)
	AudioServer.set_bus_mute(0,true)
	seed_quest_save(path,RiverQuest.RIVER,21)
	await switch_to("qingshihewan",21)
	var fixture := state.snapshot()
	for goal: Dictionary in QuestState.definition.objectives: fixture.quests[QuestState.ID].counts[goal.id] = goal.required
	fixture.quests[QuestState.ID].story = QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	fixture.quests[HerbQuest.ID].accepted_location = RiverQuest.TOWN
	fixture.quests[Merchant.ID] = Merchant.initial()
	var saved: Dictionary = fixture.quests[RiverQuest.ID]
	saved.done = ["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor"]
	saved.accepted_location = RiverQuest.RIVER
	saved.active = "pickup"
	saved.line = RiverQuest.data.scenes.pickup.lines.size()-1
	saved.reward_pending = false
	saved.location = {"map_id":RiverQuest.RIVER,"point_id":RiverQuest.data.scenes.pickup.point_id}
	fixture.map_location = saved.location.duplicate(true)
	check(state.restore(fixture).is_empty(),"river rescue at final line fixture")
	var shop: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshizhen_shop.json"))
	check(not Merchant.shop_away(state) and MapEventRegistry.is_unlocked(state,shop),"shop remains open before river rescue completes")
	var before := state.snapshot()
	check(not RiverQuest.command(state,directory+"missing/fail.json","advance").is_empty() and state.snapshot()==before,"failed rescue save cannot close shop")
	check(RiverQuest.command(state,path,"advance").is_empty(),"river rescue completion saves")
	check(RiverQuest.done(state,"pickup") and not RiverQuest.done(state,"clinic_arrival") and not RiverQuest.done(state,"closing"),"closure begins before town clinic and main quest completion")
	check(not Merchant.accepted(state) and Merchant.shop_away(state),"shop closed before merchant quest acceptance")
	var merchant := NpcDialogueLibrary.new()
	check(merchant.load_file("res://data/dialogues/qianwanshun.json").is_empty(),"merchant dialogue loads")
	var disk_before := FileAccess.get_sha256(path)
	before = state.snapshot()
	for action: String in ["visit","select","advance"]:
		var error := NpcDialogueActions.command(state,merchant,action,path,"chat")
		check(error.contains("还没回铺") and state.snapshot()==before and FileAccess.get_sha256(path)==disk_before,"closed shop refuses "+action+" without progress")
	check(not MapEventRegistry.is_unlocked(state,shop),"ordinary shop event locked")
	await switch_to("qingshizhen",17)
	check(not map.content.get_node("Points/N16/Sign").visible,"return to town already hides closed shop sign")
	check(not MapEventRegistry.is_unlocked(state,shop) and Merchant.shop_away(state),"town reload retains closed shop")
	check(map.content.has_node("Points/N16") and map.travel.node_positions.has(Merchant.data.shop.point_id),"closed shop retains map node")
	var completed := state.snapshot()
	completed.quests[RiverQuest.ID].done.append_array(["clinic_arrival","gift_book","gift_board","closing"])
	completed.quests[Merchant.ID] = {"accepted_at":1,"updated_at":1,"accepted_location":RiverQuest.TOWN,"stage":"completed","active":"","line":0,"location":{},"reward_pending":false,"town_talk_done":true}
	completed.narrative.flags.erase(Merchant.RESCUE_FLAG)
	completed.narrative.flags.erase(Merchant.NAME_FLAG)
	completed.narrative.npcs.erase(merchant.definition.id)
	check(state.restore(completed).is_empty(),"completed merchant fixture")
	check(not Merchant.shop_away(state) and MapEventRegistry.is_unlocked(state,shop),"completed merchant quest reopens shop despite pickup flag")
	check(MapLoadoutStore.save(state,path).is_empty(),"reopened shop save")
	await switch_to("qingshizhen",17)
	check(map.content.get_node("Points/N16/Sign").visible,"ordinary shop sign restored after merchant returns")
	check(state.narrative.flags.get(Merchant.RESCUE_FLAG,false) and not state.narrative.flags.get(Merchant.NAME_FLAG,false), "legacy completion recovers rescue only")
	check(state.spirit_stones==completed.spirit_stones and not state.narrative.flags.get("base.story.tongwantang.qian_told_rescue",false), "no new reward or third-party knowledge")
	state.set_map_location(Merchant.data.shop.map_id,Merchant.data.shop.point_id)
	check(NpcDialogueActions.command(state,merchant,"visit",path).is_empty() and state.narrative.npcs[merchant.definition.id].greeting.active=="base.dialogue.qianwanshun.greeting.name", "recovered visitor meets Qian before thanks")
	# Already accepted merchant quests continue to keep the shop closed.
	var legacy := completed.duplicate(true)
	legacy.quests[Merchant.ID] = Merchant.initial()
	legacy.quests[Merchant.ID].accepted_location = RiverQuest.TOWN
	check(state.restore(legacy).is_empty() and Merchant.shop_away(state),"legacy accepted merchant quest keeps shop closed")
	check(not state.narrative.flags.get(Merchant.RESCUE_FLAG,false),"accepting alone does not imply rescue")
	map.deactivate_location()
	map.free()
	state = null
	await settle()
	print("Merchant shop closure: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
