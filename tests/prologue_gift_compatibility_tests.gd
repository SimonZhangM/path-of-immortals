extends "res://tests/river_quest_tests.gd"

# Start from a real character and advance only the prerequisite quest receipts.
func new_game_book(gender: String, full: bool) -> void:
	var catalog := ContentRegistry.new()
	check(catalog.load_base_content(),"fresh character catalog")
	var made := preload("res://scripts/entry/new_game_state.gd").create({
		"full_name":"林溪","gender":gender,"root_selection":{"elements":["water"]}},catalog)
	check(made.error.is_empty(),"new character "+gender+": "+made.error)
	if not made.error.is_empty(): return
	var player: MapLoadoutState = made.state
	var raw := player.snapshot()
	var book: Dictionary = RiverQuest.data.scenes.gift_book
	var file := directory+gender+".json"
	for goal: Dictionary in QuestState.definition.objectives: raw.quests[QuestState.ID].counts[goal.id]=goal.required
	raw.quests[QuestState.ID].story=QuestStory.migrated({"counts":raw.quests[QuestState.ID].counts})
	raw.quests[RiverQuest.ID].done=["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival"]
	raw.quests[RiverQuest.ID].accepted_location=RiverQuest.RIVER
	raw.map_location={"map_id":book.map_id,"point_id":book.point_id}
	check(player.restore(raw).is_empty() and not player.has_reward(book.reward.id) and book.reward.item_id not in player.carried_owned().values(),"arrive without a book")
	if full:
		# Real new games ignore the test-only capacity override. Fill the actual bag.
		var remaining := player.storage_capacity_limit()-player.storage_used_slots()
		for id: String in player.records:
			if id in raw.owned_units.values() or id==book.reward.item_id: continue
			if not MapLoadoutState.counts_toward_bag_capacity(catalog.get_item(id)): continue
			raw.owned_units["fixture."+id] = id
			remaining -= 1
			if remaining==0: break
		check(player.restore(raw).is_empty(),"fill all ordinary slots")
	check(RiverQuest.command(player,file,"begin","gift_book").is_empty(),"clinic offers the book")
	for i in int(book.reward_after_line)+1:
		check(RiverQuest.command(player,file,"advance").is_empty(),"approach the receipt")
	var pending := player.snapshot()
	var stamp := FileAccess.get_sha256(file)
	check(RiverQuest.story(player).reward_pending and RiverQuest.story(player).line==3,"receipt follows the fourth line")
	check(RiverQuest.command(player,file,"advance").is_empty() and player.snapshot()==pending and not RiverQuest.allowed(player,"gift_board"),"cannot skip the receipt")
	check(not RiverQuest.command(player,directory+"missing/book.json","accept").is_empty() and player.snapshot()==pending and stamp==FileAccess.get_sha256(file),"failed book write leaves both copies untouched")
	check(MapLoadoutStore.load_into(player,file).is_empty() and RiverQuest.story(player).reward_pending,"resume pending receipt")
	if full:
		check(player.storage_capacity_limit()==player.storage_used_slots(),"all slots occupied")
	check(RiverQuest.command(player,file,"accept").is_empty() and RiverQuest.story(player).line==4,"receipt and final line commit together")
	check(player.has_reward(book.reward.id) and RiverQuest.story(player).parcels.is_empty() and player.carried_owned().values().count(book.reward.item_id)==1,"one carried book even when full")
	check(MapLoadoutStore.load_into(player,file).is_empty() and RiverQuest.command(player,file,"accept").is_empty() and player.carried_owned().values().count(book.reward.item_id)==1,"retry cannot duplicate the book")
	check(RiverQuest.command(player,file,"advance").is_empty() and RiverQuest.allowed(player,"gift_board"),"board gift unlocks after reading the last line")
	check(HomecomingQuest.event("guidance",player).lines[8].contains("沈砚舟送的薄册"),"the normal guidance still uses Shen's gift")

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	directory="res://artifacts/prologue-training-gifts-20261105/compat-%d/"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path=directory+"auto.json"
	Session.index_path=directory+"session.json"
	Session.clear_selection()
	path=Slots.working_path()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	render=DisplayServer.get_name()!="headless"
	await switch_to("qingshizhen",31)
	new_game_book("female",false)
	new_game_book("male",true)
	var fixture := state.snapshot()
	for objective: Dictionary in QuestState.definition.objectives: fixture.quests[QuestState.ID].counts[objective.id]=objective.required
	fixture.quests[QuestState.ID].story=QuestStory.migrated({"counts":fixture.quests[QuestState.ID].counts})
	fixture.quests[RiverQuest.ID].done=["traces","injured","entrance","root","mirror","beasts_gone","medicine","return_jade","invite_doctor","pickup","clinic_arrival","gift_book"]
	fixture.quests[RiverQuest.ID].accepted_location=RiverQuest.RIVER
	check(state.restore(fixture).is_empty(),"legacy book-complete fixture")
	check(state.add_reward(RiverQuest.data.scenes.gift_book.reward).is_empty(),"legacy book receipt retained")
	var legacy := state.snapshot()
	arrive(32)
	finish_scene("gift_board")
	check(map.reward_dialog.visible,"book-complete save reaches board gift")
	for resolution: Vector2i in [Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size=resolution
		await settle()
		var tile: Control=map.reward_dialog.card
		var label: Label=tile.name_label
		check(label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,27).x<=label.size.x,"full board name fits at "+str(resolution.x))
		check(tile.square.size==Vector2(152,152),"caption does not expand item art")
		await shot("xiaolan-name-"+str(resolution.x))
	var branch: MapLoadoutState=MapLoadoutStore.candidate(state).state
	# Capacity counts distinct kinds; remove the prototype's initial Xiaolan
	# so this receipt actually needs a new bag slot.
	var packed := branch.snapshot()
	packed.board_id="base.board.bag"
	packed.placements=[]
	for unit: String in packed.owned_units.keys():
		if packed.owned_units[unit]=="base.map_item.qinglan_board_1": packed.owned_units.erase(unit)
	check(branch.restore(packed).is_empty(),"full-bag fixture has no existing board stack")
	branch.storage_capacity_rules=state.storage_capacity_rules.duplicate(true)
	branch.storage_capacity_rules.test_capacity_override=branch.storage_used_slots()
	var pending := branch.snapshot()
	var gift: Dictionary = RiverQuest.data.scenes.gift_board.reward
	var gift_path := directory+"parcel.json"
	check(RiverQuest.command(branch,gift_path,"accept").is_empty() and branch.storage_over_capacity(),"full bag receives board immediately")
	check(branch.has_reward(gift.id) and RiverQuest.story(branch).parcels.is_empty() and RiverQuest.training_notice_pending(branch),"board receipt unlocks training without a parcel")
	check(MapLoadoutStore.load_into(branch,gift_path).is_empty() and branch.carried_owned().values().count(gift.item_id)==1,"overfull board receipt survives reload")
	# A pre-change parcel has already advanced past the reward prompt.
	var old_gift: Dictionary = pending.quests[RiverQuest.ID]
	old_gift.parcels.gift_board = gift.duplicate(true)
	old_gift.reward_pending = false
	old_gift.line += 1
	check(branch.restore(pending).is_empty() and not branch.has_reward(gift.id),"legacy parcel awaiting collection")
	var before := branch.snapshot()
	check(not RiverQuest.command(branch,directory+"missing/fail.json","claim_parcels").is_empty() and branch.snapshot()==before,"save failure retains legacy parcel")
	check(RiverQuest.command(branch,gift_path,"claim_parcels").is_empty() and branch.storage_over_capacity(),"legacy parcel collected without freeing a slot")
	check(branch.has_reward(gift.id) and RiverQuest.story(branch).parcels.is_empty() and RiverQuest.training_notice_pending(branch),"collection publishes board and removes parcel together")
	check(MapLoadoutStore.load_into(branch,gift_path).is_empty() and RiverQuest.command(branch,gift_path,"claim_parcels").is_empty() and branch.carried_owned().values().count(gift.item_id)==1,"reloading and retrying never duplicates the board")
	var old_closing := legacy.duplicate(true)
	old_closing.quests[RiverQuest.ID].merge({"active":"closing","line":1,"location":{"map_id":RiverQuest.TOWN,"point_id":RiverQuest.data.scenes.closing.point_id}},true)
	check(branch.restore(old_closing).is_empty(),"legacy active closing restores without board receipt")
	check(RiverQuest.arrival(branch,RiverQuest.TOWN,RiverQuest.data.scenes.closing.point_id)=="closing","legacy closing keeps cursor")
	legacy.quests[RiverQuest.ID].done.append("closing")
	check(branch.restore(legacy).is_empty(),"legacy completed main two restores")
	check(RiverQuest.arrival(branch,RiverQuest.TOWN,RiverQuest.data.scenes.closing.point_id).is_empty(),"completed clinic never replays new gift")
	legacy.quests[HomecomingQuest.ID].merge({"accepted_location":RiverQuest.TOWN,"letter_received":true,"home_reunited":true,"guidance_completed":true},true)
	check(branch.restore(legacy).is_empty(),"legacy completed guidance restores")
	var expected_scene := "preparation" if int(branch.growth.realm)==0 else ""
	check(HomecomingQuest.ready_for_practice(branch) and HomecomingQuest.arrival(branch,HomecomingQuest.data.home.map_id,HomecomingQuest.data.home.point_id)==expected_scene,"completed guidance retained; only mortal saves receive supplementary teaching")
	var old_book := legacy.duplicate(true)
	var book: Dictionary = RiverQuest.data.scenes.gift_book.reward
	old_book.granted_rewards.erase(book.id)
	for unit: String in old_book.owned_units.keys():
		if old_book.owned_units[unit]==book.item_id: old_book.owned_units.erase(unit)
	check(branch.restore(old_book).is_empty() and "沈砚舟送的薄册" in HomecomingQuest.event("guidance",branch).lines[8],"missing historical receipt alone does not imply an unclaimed parcel")
	old_book.quests[RiverQuest.ID].parcels.gift_book = book.duplicate(true)
	check(branch.restore(old_book).is_empty(),"explicit old book parcel")
	var guidance := HomecomingQuest.event("guidance",branch)
	check("提过一本" in guidance.lines[9] and "抄了下来" in guidance.lines[10] and "旧册子" in guidance.lines[11] and "旧册子" in guidance.lines[19],"the open booklet belongs to mother while the gift is pending")
	for key in ["guidance","preparation","preparation_ready"]:
		check(HomecomingQuest.event(key,branch).illustration.image=="res://assets/map-event-3-2.webp","mother points to her own notes during "+key)
	check("沈砚舟送的薄册" not in str(guidance.lines) and "书里说的" not in str(HomecomingQuest.event("rejoice",branch).lines),"unclaimed gift is never treated as received")
	for key in ["road_departure","reunion","residence"]:
		var text := str(QinglanDepartureQuest.event(key,branch).lines)
		check("引气诀" not in text and "书" not in text,"no physical book assumed at "+key)
	check(RiverQuest.command(branch,gift_path,"claim_parcels").is_empty() and HomecomingQuest.event("guidance",branch).has("illustration") and "沈砚舟送的薄册" in HomecomingQuest.event("guidance",branch).lines[8],"collection restores the regular wording")
	check(branch.restore(legacy).is_empty(),"restore legacy story after parcel checks")
	# An old cultivator can still be on the mother's reward line after the stone lost key-item status.
	var guide: Dictionary = HomecomingQuest.data.scenes.guidance.reward
	var gift_save := branch.snapshot()
	gift_save.growth = CultivationGrowth.initial(1)
	gift_save.map_location = HomecomingQuest.data.home.duplicate()
	gift_save.quests[HomecomingQuest.ID].merge({"guidance_completed":false,"active":"guidance","location":gift_save.map_location.duplicate(),"line":int(HomecomingQuest.data.legacy_guidance.reward_after_line),"reward_pending":true},true)
	for unit: String in gift_save.owned_units.keys():
		if gift_save.owned_units[unit]==guide.item_id: gift_save.owned_units.erase(unit)
	check(branch.restore(gift_save).is_empty() and not branch.records[guide.item_id].key_item,"legacy guide is ordinary at qi")
	branch.storage_capacity_rules.test_capacity_override=branch.storage_used_slots()
	var guide_path := directory+"guide.json"
	check(HomecomingQuest.command(branch,guide_path,"accept").is_empty() and branch.storage_over_capacity(),"full bag receives mother's ordinary guide stone")
	check(MapLoadoutStore.load_into(branch,guide_path).is_empty() and branch.has_reward(guide.id) and branch.carried_owned().values().count(guide.item_id)==1 and not HomecomingQuest.story(branch).reward_pending and HomecomingQuest.story(branch).line==int(HomecomingQuest.data.legacy_guidance.reward_after_line)+1,"guide receipt and next line survive reload together")
	var result := {"checks":checks,"failures":failures,"directory":directory,"render":render}
	FileAccess.open(directory+"validation.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("PROLOGUE_GIFT_COMPATIBILITY "+JSON.stringify(result))
	map.deactivate_location()
	map.free()
	quit(1 if failures else 0)
