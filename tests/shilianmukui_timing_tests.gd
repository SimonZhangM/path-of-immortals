extends SceneTree

class TimedHitSimulation extends BattleSimulation:
	func _activate_trait(key: String, at_usec: int) -> void:
		if key == "test.deadline_hit":
			t01.damage(state.teams[0][0], state.teams[1][0], 500.0, "钝击", "none", at_usec, {"label":"定时测试攻击"}, false, {})
		else:
			super._activate_trait(key, at_usec)

var checks := 0
var failures := 0
var registry := ContentRegistry.new()
var template: MapLoadoutState
const Quest = preload("res://scripts/quests/qinglan_departure_quest.gd")
const OUTPUT := "res://artifacts/shilianmukui-timing-20261123"

func _initialize() -> void: run.call_deferred()
func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)

func fixture(enemy_id := "base.enemy.shilianmukui") -> BattleSimulation:
	var hero := PartyMemberState.new(registry.get_character(GameManager.PLAYER_ID), registry)
	var enemy := PartyMemberState.new(registry.get_enemy(enemy_id), registry)
	enemy.equip_definition_loadout()
	return TimedHitSimulation.new([hero], [enemy], registry)

func quest_state() -> MapLoadoutState:
	var made := MapLoadoutStore.candidate(template)
	check(made.error.is_empty(), "in-memory loadout")
	var model: MapLoadoutState = made.state
	model.growth = model.initial_growth()
	var saved := Quest.initial()
	saved.accepted_location = Quest.data.accepted_location
	saved.done = ["mother","pharmacy","clinic","outpost","mountain_gate","gate","reunion","root_test","trial_intro"]
	saved.token_received = true
	model.quests[Quest.ID] = saved
	model.set_map_location("base.map.quyu.qinglanzong", Quest.data.battle.point_id)
	return model

func run() -> void:
	create_timer(40).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	check(registry.load_base_content(), "content validates")
	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(made.error.is_empty(), "register inventory once")
	template = made.state
	check(Quest.configuration_error().is_empty(), "quest config validates")
	var trial: Dictionary = Quest.data.battle
	var events := MapEventRegistry.new()
	events.events[trial.id] = trial.duplicate(true)
	for key: String in ["enemy_id", "point_id", "id", "battle_scene", "enabled"]:
		var original: Variant = trial[key]
		var patch := {"enemy_id":"base.enemy.huiji_shanlang", "point_id":"base.map.quyu.qinglanzong.point.n32",
			"id":"base.map_event.quest.other.battle", "battle_scene":"res://missing.tscn", "enabled":false}
		trial[key] = patch[key]
		check(not Quest.configuration_error().is_empty(), "reject invalid trial " + key)
		trial[key] = original
		var snapshot := trial.duplicate(true)
		snapshot[key] = patch[key]
		check(not events.story_entry_error(trial.id, snapshot).is_empty(), "reject stale snapshot " + key)
	var puppet := registry.get_enemy(trial.enemy_id).duplicate(true)
	puppet.erase("battle_time_limit_seconds")
	check(not registry.enemy_loadout_error(puppet).is_empty(), "time limit is mandatory")
	puppet.battle_time_limit_seconds = 60
	puppet.loadout[0].item_id = "base.organ.cishu_tooth"
	check(not registry.enemy_loadout_error(puppet).is_empty(), "armed puppet rejected")
	var invalid_trial := quest_state()
	Quest.record_victory(invalid_trial, trial.id, 60_000_001)
	check(Quest.battle_ready(invalid_trial), "late victory cannot pass the trial")
	var sim := fixture()
	check(sim.state.teams[1][0].hp == 500 and sim.time_limit_usec == 60_000_000, "500 HP and 60-second limit")
	sim.advance(90.0)
	check(sim.state.time_usec == 0, "preparation does not consume time")
	check(sim.start(), "empty loadout can start timed trial")
	sim.advance(59.0)
	check(not sim.state.is_finished(), "no early draw with exhausted or empty loadout")
	sim.clock.paused = true
	sim.advance(99.0)
	check(sim.state.time_usec == 59_000_000, "paused time excluded")
	sim.clock.paused = false
	sim.advance(10.0)
	check(sim.state.finish_reason == "timeout" and sim.state.result == "defeat" and sim.state.finished_at_usec == 60_000_000, "overshoot ends exactly at deadline")
	check(sim.state.teams[1][0].hp == 500 and sim.state.teams[0][0].hp > 0, "timeout does not manufacture damage")
	for speed: float in [0.5, 1.0, 2.0]:
		sim = fixture()
		sim.clock.set_speed(speed)
		sim.start()
		sim.advance(60.0 / speed)
		check(sim.state.finish_reason == "timeout" and sim.state.finished_at_usec == 60_000_000, "speed uses simulation seconds " + str(speed))
	for hit_time: int in [45_000_000, 45_000_001, 60_000_000, 60_000_001]:
		sim = fixture()
		sim.start()
		sim.queue.schedule(hit_time, "trait", {"key":"test.deadline_hit"})
		sim.advance(65.0)
		var won := hit_time <= 60_000_000
		check((sim.state.result == "victory") == won, "deadline hit outcome " + str(hit_time))
		check(sim.state.finished_at_usec == mini(hit_time, 60_000_000), "precise event finish time")
		var model := quest_state()
		if won:
			Quest.record_victory(model, Quest.data.battle.id, sim.state.finished_at_usec)
			var praised: bool = model.narrative.flags.get(Quest.EXCELLENT_FACT, false)
			check(praised == (hit_time <= 45_000_000), "45-second praise boundary")
			check(Quest.event("trial_passed", model).lines[1].contains("考得漂亮") == praised, "result dialogue follows persisted praise")
			var snapshot := model.snapshot()
			check(model.restore(snapshot).is_empty(), "praise snapshot restores")
		else:
			Quest.record_timeout(model, Quest.data.battle.id)
			check(Quest.valid(Quest.story(model)), "timeout story validates")
			check("trial_battle" not in Quest.story(model).done and Quest.story(model).active == "trial_retry", "late damage cannot pass trial")
	sim = fixture("base.enemy.chisong_liaozhu")
	check(sim.time_limit_usec == 0, "ordinary encounters have no added limit")
	sim.start()
	check(sim.request_retreat() and not sim.state.is_finished() and sim.state.retreat_at_usec == 3_000_000, "ordinary encounter keeps retreat delay")
	for practice in [false, true]:
		sim = fixture()
		if practice: sim.configure_free_practice()
		sim.start()
		sim.advance(1.0)
		sim.state.teams[1][0].hp = 420
		sim.queue.schedule(1_000_001, "trait", {"key":"test.deadline_hit"})
		check(sim.request_retreat() and sim.state.finish_reason == "retreat", "dummy retreat finishes on request")
		check(sim.state.finished_at_usec == 1_000_000 and sim.state.retreat_at_usec == -1, "no retreat countdown")
		sim.advance(3.0)
		check(sim.state.teams[1][0].hp == 420 and not sim.request_retreat(), "pending hit and repeated retreat cannot alter result")
		if practice:
			check(Quest.training_reward(sim.state.finish_reason, sim.state.teams[1][0].hp, 500) == 2, "reward uses HP at retreat")
	var model := quest_state()
	for attempt in 2:
		Quest.record_timeout(model, Quest.data.battle.id)
		check(Quest.arrival(model, "base.map.quyu.qinglanzong", Quest.data.battle.point_id) == "trial_retry", "timeout dialogue resumes on arrival")
		while not Quest.story(model).active.is_empty():
			var error := Quest.command(model, OUTPUT + "/retry.json", "advance")
			check(error.is_empty(), "timeout dialogue advances atomically")
			if not error.is_empty(): break
		check(Quest.battle_ready(model) and "trial_retry" not in Quest.story(model).done, "repeat timeout does not block next attempt")
	for value: Variant in [0, -1, 1.5, "60", 86401]:
		var content := ContentRegistry.new()
		var definition := registry.get_enemy("base.enemy.shilianmukui").duplicate(true)
		definition.battle_time_limit_seconds = value
		content.register_element(registry.get_element(definition.get("element","base.element.none")))
		check(not content.register_enemy(definition) and str(content.errors).contains("battle_time_limit_seconds"), "invalid timing config rejected " + str(value))
	print("PUPPET TIMING: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
