extends SceneTree
## Fox support and per-unit infusion on the real battle timeline, without a user save.
const Roster := preload("res://scripts/core/companion_roster.gd")
const Growth := preload("res://scripts/core/companion_growth.gd")
const KEY := "run.trait.0.0.0"
const FIRE := "base.element.fire"
const WOOD := "base.element.wood"
const BLADE := "base.map_item.t01_0033"
const BELL := "base.map_item.t01_0088"
const MIRROR := "base.map_item.t01_0087"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func encounter(board: String, followers: Array, enemy := "base.enemy.guchaolingtun", practice := false) -> GameManager:
	var game := GameManager.new()
	game.loadout_save_path = ""
	game.battle_seed_override = 1
	game.enemy_id = enemy
	game.free_practice = practice
	var hero: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/characters/chen_yu.json"))
	hero.board_layout = board
	hero.cultivation_rank = "base.cultivation.qi_refining"
	game.player_snapshot = {"character":hero,"companion_ids":followers}
	root.add_child(game)
	game.set_process(false)
	check(game.startup_error.is_empty(), game.startup_error)
	return game

func run() -> void:
	create_timer(25).timeout.connect(func(): quit(2))
	var story := {"flags":{}}
	check(Roster.battle_members(story,[Roster.FOX]).is_empty(), "A stale snapshot cannot grant the fox")
	story.flags[Roster.JOINED[Roster.FOX]] = true
	var roster := Roster.battle_members(story,[])
	check(roster == [Roster.FOX] and Roster.battle_members(story,roster) == roster, "Recruit once")
	for practice in [false,true]:
		var dummy := encounter("base.board.qinglan_1",roster,QinglanDepartureQuest.data.battle.enemy_id,practice)
		check(dummy.simulation.time_limit_usec==(0 if practice else 60000000),"Actual trial mode")
		check(dummy.companions.size()==int(practice) and dummy.simulation.infusion.available()==practice,"Only free practice admits fox and infusion")
		dummy._refresh_infusion()
		dummy.start_battle()
		dummy.simulation.advance(5.1,true)
		check(dummy.simulation.state.trait_runtime.get(KEY,{}).get("activation_count",0)==int(practice),"No timed support after infusion refresh")
		dummy.free()
	var bag := encounter("base.board.bag", roster)
	check(bag.companions.is_empty() and bag.simulation.state.trait_runtime.is_empty() and not bag.simulation.infusion.available(), "No support on bag")
	bag.free()
	var solo := encounter("base.board.qinglan_1", [])
	check(not solo.choose_infusion("","") and not solo.simulation.infusion.available(), "No talent before recruitment")
	solo.free()
	var game := encounter("base.board.qinglan_1", roster)
	var catalog := MapLoadoutStore.create_state(game.registry, game.party[0].board)
	check(catalog.error.is_empty(), catalog.error)
	var sim := game.simulation
	var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/companion_profiles.json"))[Roster.FOX]
	var skill: Dictionary = game.companions[0].traits[0]
	check(profile.skill.id == skill.id and skill.value == 5 and skill.cooldown == 5, "Panel references the battle skill and first-layer defaults")
	check_growth(catalog.state, skill.id)
	game.set_speed(1.0)
	game.start_battle()
	sim.advance(3.0, true)
	check(sim.trait_remaining_usec(KEY) == 2000000, "Countdown uses battle time")
	game.pause_battle()
	sim.advance(10.0, true)
	check(sim.trait_remaining_usec(KEY) == 2000000, "Pause freezes the countdown")
	var before := sim.replay.trait_stats(KEY)
	check(before.get("owner_id") == Roster.FOX and before.get("metrics", {}).is_empty(), "Roster registered before the first strike")
	game.toggle_pause()
	sim.advance(7.0, true)
	check(sim.state.trait_runtime[KEY].activation_count == 2, "One strike per five seconds even on an empty board")
	var events := sim.drain_events()
	var slashes := events.filter(func(e): return e.kind == "damage" and e.get("owner_id") == Roster.FOX)
	check(slashes.size() == 2 and slashes[0].at_usec == 5000000 and slashes[1].at_usec == 10000000, "Independent support cadence")
	check(slashes.all(func(e): return e.damage_type == "斩击" and e.element == "base.element.none" and not e.has("item_id") and not e.get("critical",false)), "A slash is not a weapon proc")
	var logbook := BattleLog.new()
	logbook.bind(sim.state.teams,sim.state.companions)
	logbook.consume(events,game.registry)
	var recorded := logbook.filtered("damage").filter(func(row): return row.source_id == Roster.FOX)
	check(recorded.size() == 2 and recorded.all(func(row): return row.side == 0 and row.trait_id == skill.id and row.event_name == skill.name and not row.damage.is_empty()), "One named record per slash with the correct artwork ID")
	var dealt := 0.0
	for row: Dictionary in recorded:
		for amount: float in row.damage.values(): dealt += amount
	sim.replay.consume(events)
	var totals := sim.replay.companion_metrics(0, Roster.FOX)
	check(dealt > 0 and is_equal_approx(totals.get("damage_total", 0), dealt) and totals.get("rotation") == 2 and totals.get("hits") == 2, "Replay matches HP, armor and shield losses without duplicating redelivered events")
	var snapshot := sim.replay.snapshot()
	check(snapshot.traits[KEY].metrics == totals and not snapshot.items.has(KEY) and is_equal_approx(snapshot.team_metrics[0].damage_total, dealt) and is_zero_approx(snapshot.unassigned_damage), "Support damage belongs to its slot and enters the faction total once")
	var skills := game.companions[0].traits
	check(BattleReplayFormat.companion_lines(skills, totals).map(func(entry): return entry.key) == ["damage_total","rotation"], "No fictitious resource cost")
	check(BattleReplayFormat.companion_lines(skills, totals, "defense").map(func(entry): return entry.key) == ["rotation"], "Filter preserves turn count")
	game.restart()
	check(game.simulation.replay.companion_metrics(0, Roster.FOX).is_empty(), "Fresh combat has no old totals")
	var inv := game.party[0].inventory
	check(inv.add_item("blade",BLADE,Vector2i(1,1)) and inv.add_item("bell",BELL,Vector2i(2,1)), "Adjacent pair")
	check(inv.add_item("mirror",MIRROR,Vector2i(2,0)), "Diagonal artifact")
	game.restart()
	sim = game.simulation
	game.set_speed(1.0)
	check(sim.infusion.matchup(FIRE)==-1 and sim.infusion.matchup(WOOD)==1 and sim.infusion.matchup("base.element.metal")==0, "Water target matchup")
	check(not game.choose_infusion("blade","mirror") and not game.choose_infusion("blade","bell",1), "Reject diagonal and missing segment")
	check(game.choose_infusion("blade","bell") and game.choose_infusion("","") and sim.infusion.current().is_empty(), "Keep original")
	check(game.choose_infusion("blade","bell") and game.move_item(0,"bell",Vector2i(3,1)) and sim.infusion.current().is_empty(), "Revalidate before battle")
	check(game.move_item(0,"bell",Vector2i(2,1)) and game.choose_infusion("blade","bell"), "Re-select")
	game.start_battle()
	check(not game.choose_infusion("",""), "Cannot edit a committed pair in battle")
	sim.advance(5.6,true)
	events = sim.drain_events()
	check(events.any(func(e): return e.kind=="damage" and e.get("instance_id")=="blade" and e.element==WOOD and e.damage_type=="斩击" and e.at_usec==5500000), "First paid hit uses wood and original timing")
	var combined := float(sim.replay.item("blade").metrics.damage_total) + float(sim.replay.trait_stats(KEY).metrics.damage_total)
	check(is_equal_approx(sim.replay.snapshot().team_metrics[0].damage_total, combined) and not sim.replay.item("bell").metrics.has("damage_total"), "Infused weapon and fox remain independent sources")
	check(game.registry.get_item(BLADE).element==FIRE, "Printed element is untouched")
	game.pause_battle()
	check(game.set_adjustment(true) and not sim.infusion.choose("",""), "Cannot reselect while paused")
	check(game.move_item(0,"bell",Vector2i(3,1)) and sim.infusion.snapshot("blade").element==WOOD, "Moving preserves the link after start")
	check(game.unequip(0,"bell") and sim.infusion.current().is_empty(), "Withdrawing suspends the link")
	game.storage.put({"instance_id":"copy","item_id":BELL,"units":[{"id":"copy","uses_left":0}]}, true)
	check(game.equip("bell",0,Vector2i(2,1)) and sim.infusion.current().is_empty(), "A second copy cannot inherit")
	check(game.equip("bell",0,Vector2i(3,1)) and sim.infusion.snapshot("blade").get("artifact")=="bell", "Original unit restores the link")
	game.restart()
	check(game.simulation.infusion.current().is_empty(), "No carry into next battle")
	game.free()
	check_split_attack(roster)
	check_support_totals(roster)
	print("companion_battle_tests ", failures, " failures")
	quit(1 if failures else 0)

func check_growth(state: MapLoadoutState, trait_id: String) -> void:
	var row := Growth.initial()
	var costs := [500,650,850,1100,1400,1750,2150,2600,3100]
	var values := [5,6,7,8,9,10,11,12,13,15]
	for i in 10:
		check(state.registry.get_trait(trait_id,i+1).value == values[i], "Author's layer damage table")
		if i < 9:
			check(Growth.target(row) == costs[i]*100, "Same threshold as the protagonist")
			Growth.award(row, costs[i]*100)
	check(row.layer == 10 and Growth.target(row) == 0 and Growth.award(row, 2000) == 0, "No breakthrough progress")
	check(Growth.award(Growth.initial(), 1500000) == 1410000, "Clamp a multi-layer award to actual progress")
	var hero := CultivationGrowth.initial(1)
	hero.layer = 10
	hero.progress = CultivationGrowth.target(hero)
	state.growth = hero
	var snapshot := state.snapshot()
	check(not snapshot.has("companion_growth"), "No recruit created for an old solo save")
	var deployed := [Roster.FOX]
	var reward := {"cultivation":3}
	check(BattleLoot.award_companions(state,reward,BattleLoot.Victory.BATTLE,deployed).is_empty(),"Unrecruited")
	Roster.recruit(state.narrative, Roster.FOX)
	state.companion_growth = Growth.normalized({},state.narrative)
	row = state.companion_growth[Roster.FOX]
	check(BattleLoot.award_companions(state,reward,BattleLoot.Victory.BATTLE,[]).is_empty(),"Not deployed")
	var caption := BattleLoot.award_companions(state,reward,BattleLoot.Victory.INTIMIDATION,deployed)
	check(row.progress == 150 and "小狐狸" in caption and "+1.5" in caption, "Half of an odd base reward, no name spoiler")
	row.progress = 49000
	var before := state.growth.duplicate(true)
	caption = BattleLoot.award_companions(state,{"cultivation":64},BattleLoot.Victory.BATTLE,deployed)
	check(row.layer == 2 and row.progress == 5400 and caption == "小狐狸　修为 +64（升至二层）" and state.growth == before, "Overflow independent of a capped hero")
	state.narrative.flags[Roster.HUMAN] = true
	caption = BattleLoot.award_companions(state,{},BattleLoot.Victory.TRAINING,deployed)
	check(row.progress == 7400 and "阿璃" in caption and "+20" in caption, "Same companion in human form")
	for bad in [{"realm":1,"layer":2,"progress":65000},{"realm":1,"layer":1.5,"progress":0},{"realm":1,"layer":10,"progress":1}]:
		check(not Growth.valid({Roster.FOX:bad}, state.narrative), "Reject corrupt companion records")
	check(state.registry.get_trait(trait_id).value == 5, "Registry retains the original base skill")

func check_support_totals(roster: Array) -> void:
	var game := encounter("base.board.qinglan_1", roster)
	var support := CompanionState.new({"id":"test.support", "name":"医者", "cultivation_rank":"base.cultivation.qi_refining",
		"traits":["base.trait.ward", "base.trait.rejuvenation"]}, game.registry)
	game.companions.append(support)
	game.restart()
	var sim := game.simulation
	game.start_battle()
	game.party[0].armor_capacity_sources["test"] = 1
	game.party[0].hp -= 3
	sim._activate_trait(BattleSimulation.trait_key(0, 1, 0), 0)
	sim._activate_trait(BattleSimulation.trait_key(0, 1, 1), 0)
	sim.drain_events()
	var totals := sim.replay.companion_metrics(0, support.id)
	check(totals.get("rotation") == 2 and totals.get("hp_restored") == 3 and totals.get("armor_granted") == 1, "Combine both slots using capped recovery and armor")
	check(sim.replay.companion_metrics(0, Roster.FOX).is_empty() and sim.replay.companion_metrics(1, support.id).is_empty(), "Do not mix allies or opponents")
	game.free()

func check_split_attack(roster: Array) -> void:
	var game := encounter("base.board.qinglan_6",roster)
	var catalog := MapLoadoutStore.create_state(game.registry, game.party[0].board)
	check(catalog.error.is_empty(), catalog.error)
	var inv := game.party[0].inventory
	check(inv.add_item("plain","base.map_item.qingshi_short_sword",Vector2i(1,0)), "Plain weapon")
	check(inv.add_item("bell",BELL,Vector2i(2,0)), "Shared donor")
	check(inv.add_item("split","base.map_item.expansion_liangyifenren",Vector2i(3,0)), "Two-element weapon")
	game.restart()
	game.set_speed(1.0)
	var sim := game.simulation
	check(game.choose_infusion("plain","bell") and sim.infusion.current().original=="base.element.none", "Can grant an element")
	check(game.choose_infusion("split","bell",1) and sim.infusion.current().original==FIRE, "Can replace one segment")
	sim.t01.forced_rolls.assign([0.0,0.95,0.0,0.95,0.0,0.95,0.0,0.95])
	game.start_battle()
	sim.advance(6.6,true)
	var events := sim.drain_events()
	var parts := events.filter(func(e): return e.kind=="damage" and e.get("instance_id")=="split")
	check(parts.map(func(e):return e.element)==["base.element.water",WOOD], "Only the second part changes")
	check(events.any(func(e):return e.kind=="damage" and e.get("instance_id")=="plain" and e.element=="base.element.none"), "Previous weapon unaffected")
	game.free()
