extends "res://tests/breakthrough_half_second_tests.gd"

func disk_state() -> MapLoadoutState:
	var copy: MapLoadoutState=MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(copy,path).is_empty(),"reload isolated working file")
	return copy

func same_data(a: Dictionary, b: Dictionary) -> bool:
	# JSON reload represents nested attempt integers as floats.
	return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))

func run() -> void:
	if not await prepare_audio_fixture("res://artifacts/breakthrough-save-boundaries-20261129"): quit(1); return
	var flow: RefCounted=map.breakthrough_session
	check(flow.reset(),"reset UI fixture")
	restore_fixture(); equip_guide()
	check(flow.start(),"start persists attempt")
	var saved := FileAccess.get_sha256(path)
	var backup := FileAccess.get_sha256(path+".bak")
	flow.advance(60.17)
	check(flow.runtime.elapsed_usec()==60000000 and flow.runtime.progress()>0,"120 half-second batches settle in memory")
	check(FileAccess.get_sha256(path)==saved and FileAccess.get_sha256(path+".bak")==backup,"continuous run does not rewrite working file or backup")
	check(int(disk_state().growth.breakthrough_attempt.elapsed_usec)==0,"disk stays at last explicit boundary")
	flow.set_paused(true)
	check(flow.phase=="paused" and flow.runtime.elapsed_usec()==60170000,"pause includes fractional tail")
	var durable := disk_state()
	check(same_data(durable.growth,state.growth) and same_data(durable.calendar,state.calendar),"pause durably preserves progress resources and calendar together")
	var reloaded := Run.new()
	reloaded.bind(durable,map.player_status,path)
	check(reloaded.phase=="paused" and reloaded.elapsed_usec()==60170000,"reload stays paused")
	saved=FileAccess.get_sha256(path)
	flow.set_paused(true)
	check(FileAccess.get_sha256(path)==saved,"repeated successful pause does not write again")
	flow.set_paused(false); flow.advance(0.22)
	map.set_breakthrough_open(false)
	check(not map.is_breakthrough_open() and flow.phase=="paused","temporary panel close pauses")
	check(int(disk_state().growth.breakthrough_attempt.elapsed_usec)==60390000,"panel close saves fractional progress")
	map.set_breakthrough_open(true)
	flow.set_paused(false); flow.advance(0.31)
	saved=FileAccess.get_sha256(path)
	flow.runtime.save_path=directory+"missing/pause.json"
	map.set_breakthrough_open(false)
	check(map.is_breakthrough_open() and flow.phase=="paused" and not flow.runtime.error.is_empty(),"failed close remains visible and paused with error")
	check(flow.runtime.elapsed_usec()==60700000 and FileAccess.get_sha256(path)==saved,"failed pause retains new memory progress and intact old file")
	var before := state.snapshot()
	map._open_breakthrough_inventory()
	check(map.is_breakthrough_open() and not map._breakthrough_adjusting,"failed save prevents entering board adjustment")
	flow.set_paused(true)
	check(state.snapshot()==before and not flow.runtime.error.is_empty(),"repeated pause retries save without replaying settlement")
	flow.runtime.save_path=path
	map.set_breakthrough_open(false)
	check(not map.is_breakthrough_open() and flow.runtime.error.is_empty(),"close retry succeeds")
	check(same_data(disk_state().growth,state.growth),"retry saves the retained progress")
	map.set_breakthrough_open(true)
	map._open_breakthrough_inventory()
	check(map._breakthrough_adjusting and map.is_inventory_open(),"saved pause allows adjustment")
	check(state.inventory.move_item("test.first_qi.guide",Vector2i(1,0)),"change actual guide placement")
	state.revision+=1
	map.set_inventory_open(false)
	check(map.is_breakthrough_open() and flow.phase=="paused","return from adjustment remains paused")
	check(disk_state().snapshot().placements==state.snapshot().placements,"adjusted board persists with progress")
	check(flow.reset() and not disk_state().growth.has("breakthrough_attempt"),"explicit exit/reset removes attempt durably")
	# Reject an entire final batch, then persist exactly that candidate on retry.
	var final_run := sample(3.0)
	prepare_result_write_failure(final_run)
	before=state.snapshot(); saved=FileAccess.get_sha256(path)
	var emitted: Array=[]
	final_run.presentation_events.connect(func(events): emitted.append_array(events))
	final_run.advance(0.5)
	check(final_run.phase=="paused" and not final_run.error.is_empty(),"failed result write pauses")
	check(state.snapshot()==before and emitted.is_empty() and FileAccess.get_sha256(path)==saved,"failed final batch does not publish promotion resources or effects")
	final_run.set_paused(false)
	check(state.snapshot()==before,"retry against unavailable destination changes nothing")
	final_run.save_path=path
	final_run.set_paused(true)
	check(final_run.phase=="succeeded" and state.growth.realm==1,"retry publishes durable success")
	check(state.growth.get("experience",0)==before.growth.get("experience",0)+100 and map.player_status.experience==state.growth.experience,"first Qi experience published exactly once after retry")
	check(final_run.elapsed_usec()==int(before.growth.breakthrough_attempt.elapsed_usec)+500000,"retry does not replay simulation")
	var cost := CultivationGrowth.cents(state.registry.get_item(GUIDE).stamina_cost)
	check(int(state.growth.resources.stamina)==int(before.growth.resources.stamina)-cost+int(state.growth.breakthrough_attempt.result.gains.stamina)*100,"final resource cost and promotion applied once")
	check(same_data(disk_state().growth,state.growth),"success reload matches in-memory result")
	before=state.snapshot(); saved=FileAccess.get_sha256(path)
	final_run.set_paused(false); final_run.advance(10)
	check(state.snapshot()==before and FileAccess.get_sha256(path)==saved,"completed result cannot settle twice")
	# Timeout is also durable before it is exposed, including failed-write retry.
	var timeout := seed_attempt(1000,299800000)
	var prior_experience := int(state.growth.get("experience",0))
	timeout.set_paused(false)
	saved=FileAccess.get_sha256(path)
	timeout.save_path=directory+"missing/timeout.json"
	timeout.advance(0.2)
	check(timeout.phase=="paused" and FileAccess.get_sha256(path)==saved,"failed timeout persistence preserves file")
	timeout.save_path=path; timeout.set_paused(false)
	check(timeout.phase=="failed" and timeout.elapsed_usec()==300000000 and timeout.progress()==0,"timeout retry retains exact deadline")
	check(state.growth.get("experience",0)==prior_experience,"timeout grants no experience")
	check(int(disk_state().growth.breakthrough_attempt.result.progress)==1000,"timeout reload retains earned result display")
	# Default shared training keeps its original per-step transaction policy.
	restore_fixture(); equip_guide()
	state.growth.progress=0
	var ordinary := MapCultivationSession.new()
	ordinary.begin({"id":"base.map_event.qingshizhen.cultivation","durations":[5],"modes":[{"id":"cultivation","name":"修炼"}]},"cultivation",5,WorldCalendar.current_day(state.calendar))
	check(ordinary.bind(state,map.player_status,path),"ordinary training binds")
	ordinary.set_paused(false,0); ordinary.advance(1)
	check(same_data(disk_state().growth,state.growth),"ordinary training still persists each batch")
	before=state.snapshot()
	ordinary.save_path=directory+"missing/ordinary.json"; ordinary.advance(1)
	check(ordinary.paused and not ordinary.error.is_empty() and state.snapshot()==before,"ordinary write failure still rejects its step")
	# Normal scene teardown uses the same boundary and includes a fractional tail.
	check(flow.reset(),"clear UI runtime before teardown")
	restore_fixture(); equip_guide()
	check(flow.start(),"start teardown fixture")
	flow.advance(3.27)
	map.free()
	check(int(disk_state().growth.breakthrough_attempt.elapsed_usec)==3270000 and disk_state().growth.breakthrough_attempt.phase=="paused","normal scene exit persists fractional progress paused")
	print("BREAKTHROUGH SAVE BOUNDARIES: %d checks, %d failures; %s" % [checks,failures,directory])
	quit(1 if failures else 0)
