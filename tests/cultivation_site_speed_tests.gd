extends SceneTree

var checks := 0
var failures := 0
const EVENT := "base.map_event.qingshihewan.cultivation_n32"

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	for i in 4: await process_frame
	check(map.startup_error.is_empty(),"actual map starts")
	var state: MapLoadoutState = map.loadout
	var raw := state.snapshot()
	raw.placements = []
	raw.owned_units["speed.guide"] = "base.map_item.training_guide_stone"
	check(state.restore(raw).is_empty(),"isolated guide fixture")
	check(state.inventory.add_item("speed.guide","base.map_item.training_guide_stone",Vector2i.ZERO),"guide equipped")
	state.storage.take_one("speed.guide")
	var book_id: String = state.registry.library.books.keys()[0]
	state.storage.put(state._unit("speed.book",book_id))
	state.knowledge.admit(state.registry.library,book_id)
	var initial := state.snapshot()
	var resources: Dictionary = map.player_status.resources.duplicate(true)
	var event: Dictionary = map.event_registry.events[EVENT]
	# Exercise the real map entry command; its session alone uses the configured speed.
	map.event_state.active_id = EVENT
	map.event_state.phase = "cultivation"
	map.cultivation_dialog.present(event)
	map._request_cultivation("cultivation",5)
	check(map.cultivation_session != null and map.cultivation_session.speed==4.0,"map entry uses fourfold playback speed")
	check(map.cultivation_session.paused and not map.cultivation_session.started,"still waits for explicit start")
	map.cultivation_progress_dialog.hide()
	map.cultivation_session.finish(0)
	map.cultivation_session = null
	check(MapCultivationSession.new().speed==1.0,"shared and breakthrough session default unchanged")
	for mode in ["cultivation","technique","balanced"]:
		var results: Array[Dictionary] = []
		for rate in [2.0,4.0]:
			check(state.restore(initial).is_empty(),"reset fixture")
			map.player_status.resources = resources.duplicate(true)
			var session := MapCultivationSession.new()
			session.speed = rate
			check(session.begin(event,mode,5,WorldCalendar.current_day(state.calendar)),"begin "+mode)
			check(session.bind(state,map.player_status,""),"bind "+mode)
			if mode!="cultivation": check(session.select_books([book_id]),"select book "+mode)
			session.set_paused(false,0)
			session.advance(30.0/rate)
			check(session.error.is_empty() and int(state.growth.day_usec)==30000000,"half day at matching simulation time")
			session.set_paused(true,0)
			var paused := state.snapshot()
			session.advance(10)
			check(state.snapshot()==paused,"pause still stops all settlement")
			session.set_paused(false,0)
			session.suspend("inventory",true,0)
			session.advance(10)
			check(state.snapshot()==paused,"inventory suspension stops settlement")
			session.suspend("inventory",false,0)
			session.advance(30.0/rate)
			check(session.elapsed_days==1 and int(state.growth.day_usec)==0,"30 previous / 15 new real seconds yields one day")
			check(session.error.is_empty(),"settlement succeeds")
			results.append({"growth":state.growth.duplicate(true),"knowledge":state.knowledge.snapshot(),"calendar":state.calendar.duplicate(true),"resources":map.player_status.resources.duplicate(true),"gain":session.cultivation_gain,"books":session.gains.duplicate(true),"cap":session.daily_cap(),"simulation_usec":session.simulation.state.time_usec})
			session.finish(0)
		check(results[0]==results[1],mode+" exactly same rewards, costs, cap, books, calendar and simulation after half the real time")
	map.queue_free()
	for i in 6: await process_frame
	print("CULTIVATION SITE SPEED: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
