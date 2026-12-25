extends "res://tests/save_actions_tests.gd"

const SITE := "base.map_event.qingshihewan.cultivation_n32"
const METAL := "base.cultivation_book.metal_01"
const WATER := "base.cultivation_book.water_02"
const COMMAND_BOOK := "base.cultivation_book.metal_05"
const GUIDE := "base.map_item.training_guide_stone"
const SWORD := "base.map_item.qingshi_short_sword"
const HEAVY := "base.map_item.expansion_zhuofengjian"
var map: Control
var state: MapLoadoutState
var baseline: Dictionary

func run() -> void:
	AudioServer.set_bus_mute(0, true)
	map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	map.defer_optional_views = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	state = map.loadout
	baseline = state.snapshot()
	baseline.board_id = "base.board.bag"
	baseline.placements = []
	baseline.owned_units = {"metal":METAL, "water":WATER, "caster_book":COMMAND_BOOK, "guide":GUIDE}
	baseline.unit_enhancements = {}
	baseline.content_grants["t01.115.v1"] = true
	baseline.content_grants[MapLoadoutState.TEST_SPELL_GRANT] = false
	baseline.narrative.flags[RiverQuest.CULTIVATION_UNLOCKED_FLAG] = true
	await check_choice()
	for scenario in ["command", "union", "cap", "unaffordable", "no_weapon", "breakthrough", "last_cast"]:
		check_payments(scenario)
	map.queue_free()
	state = null
	await settle()
	print("Cultivation choice and payments: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func fixture(realm: int) -> Dictionary:
	var raw := baseline.duplicate(true)
	raw.growth = CultivationGrowth.initial(realm)
	raw.growth.roots = ["metal", "water"]
	raw.learning = {"version":1, "learned":{}, "practice":{}, "primary_book_id":METAL}
	for id: String in [METAL, WATER, COMMAND_BOOK]:
		raw.learning.learned[id] = {"level":0, "admitted":true, "branches":{}}
	return raw

func load_fixture(raw: Dictionary) -> bool:
	var issue := state.restore(raw)
	check(issue.is_empty(), "valid isolated inventory and ledger: "+issue)
	map.player_status.apply_growth(state.growth)
	return issue.is_empty()

func card(dialog: Control, id: String) -> Control:
	return dialog.cards.filter(func(item): return item.entry.id == id)[0]

func check_choice() -> void:
	var raw := fixture(1)
	raw.learning.practice[METAL] = 599.9
	raw.placements = [{"instance_id":"guide", "item_id":GUIDE, "cell":[0,0]}]
	if not load_fixture(raw): return
	var point: String = map.event_registry.events[SITE].point_id
	map.travel.current_node_id = point
	check(map._start_registered_event(point, "arrival", true), "actual N32 arrival opens site")
	await click(map.cultivation_dialog.mode_buttons[1])
	await click(map.cultivation_dialog.start_button)
	var site: MapCultivationSession = map.cultivation_session
	var panel: Control = map.cultivation_progress_dialog
	var dialog: Control = panel.technique_choice
	check(site != null and site.mode_id == "technique" and site.selected_ids == [METAL], "prepare with the zero-stage primary")
	if site == null: return
	await click(panel.pause_button)
	site.advance(0.75)
	check(state.knowledge.level(METAL) == 1 and state.growth.day_usec == 3000000, "first payment caps the selected book at qi rank one")
	await click(panel.technique_slot)
	await click(card(dialog,WATER))
	check(dialog.selected_ids == [METAL,WATER] and card(dialog,METAL).selected and card(dialog,WATER).selected, "two independent checkmarks")
	await click(dialog.confirm_button)
	check(dialog.visible and dialog.error_label.is_visible_in_tree() and site.suspensions.has("choice") and site.pending_ids.is_empty(), "rejected draft stays open without committing")
	await click(card(dialog,METAL))
	await click(card(dialog,METAL))
	check(dialog.selected_ids == [WATER] and not card(dialog,METAL).selected and dialog.error_label.text.contains("境界"), "capped book can be removed but cannot be reselected")
	await click(dialog.cancel_button)
	check(site.selected_ids == [METAL] and site.pending_ids.is_empty() and site.suspensions.is_empty(), "cancel discards only the draft")
	site.site.slots = 1
	await click(panel.technique_slot)
	await click(card(dialog,WATER))
	check(dialog.selected_ids == [METAL] and not card(dialog,WATER).selected, "one-slot limit keeps the existing checkmark")
	await click(card(dialog,METAL))
	await click(card(dialog,WATER))
	await click(dialog.confirm_button)
	check(not dialog.visible and site.selected_ids == [METAL] and site.pending_ids == [WATER], "one-slot replacement queues for tomorrow")
	await click(panel.technique_slot)
	check(dialog.selected_ids == [WATER], "reopening shows tomorrow's choice")
	for step in 3:
		var cancel := InputEventKey.new()
		cancel.keycode = KEY_ESCAPE
		cancel.pressed = step != 2
		cancel.echo = step == 1
		root.push_input(cancel,true)
		await process_frame
	check(not dialog.visible and panel.visible and site.active and site.pending_ids==[WATER], "held Escape closes only the choice and keeps the pending plan")
	for paused in [false,true]:
		site.set_paused(paused, 0)
		await click(panel.board_button)
		var before := state.snapshot()
		site.advance(2)
		check(map.is_inventory_open() and site.suspensions.has("inventory") and state.snapshot()==before,"adjusting the board freezes settlement")
		var escape := InputEventKey.new()
		escape.keycode=KEY_ESCAPE
		escape.pressed=true
		root.push_input(escape,true)
		await settle()
		check(panel.visible and not map.is_inventory_open() and site.suspensions.is_empty() and site.paused==paused,"closing the bag restores the previous running or paused state")
	site.set_paused(false,0)
	site.advance(14.25)
	check(site.elapsed_days==1 and site.selected_ids==[WATER] and state.knowledge.practice_value(WATER)==0, "old selection owns the final payment of the day")
	site.advance(0.75)
	check(is_equal_approx(state.knowledge.practice_value(WATER),0.2) and state.knowledge.primary_book_id==METAL, "new book receives next day's first payment")
	await click(panel.technique_slot)
	var full := state.snapshot()
	full.growth.realm=5
	full.learning.learned[WATER].level=5
	full.learning.practice[WATER]=0
	if not load_fixture(full): return
	await click(dialog.confirm_button)
	check(dialog.visible and card(dialog,WATER).entry.practice_error=="功法已圆满", "confirm rechecks a book completed after the dialog opened")
	await click(card(dialog,WATER))
	await click(dialog.confirm_button)
	check(not dialog.visible and site.waiting_for_books and site.paused and site.pending_ids.is_empty(), "removing the full book accepts an empty selection and pauses")
	var close := InputEventKey.new()
	close.keycode = KEY_ESCAPE
	close.pressed = true
	root.push_input(close,true)
	check(not panel.visible and not site.active, "a separate Escape still closes cultivation")

func check_payments(scenario: String) -> void:
	var raw := fixture(5)
	var command := scenario == "command"
	var spell := "base.spell.metal_06" if command else "base.spell.metal_08"
	raw.learning.learned[COMMAND_BOOK].level = 7
	# The starter bag returns higher-grade weapons and spells to storage on restore.
	raw.board_id = "base.board.qinglan_6"
	raw.owned_units["board6"] = "base.map_item.qinglan_board_6"
	raw.owned_units["spell"] = spell
	raw.placements = [{"instance_id":"spell","item_id":spell,"cell":[0,2]}]
	if scenario != "no_weapon":
		raw.owned_units["sword"] = SWORD
		raw.owned_units["heavy"] = HEAVY
		raw.placements.append({"instance_id":"sword","item_id":SWORD,"cell":[0,0]})
		raw.placements.append({"instance_id":"heavy","item_id":HEAVY,"cell":[1,0]})
	raw.growth.resources.stamina = 100 if scenario == "unaffordable" else 3000
	raw.growth.resources.spirit = 3000
	raw.growth.resources.hp = 1000
	raw.growth.budget = 1170 if scenario == "cap" else 0
	if not load_fixture(raw): return
	for entry: Dictionary in raw.placements:
		var equipped := state.inventory.get_instance(entry.instance_id)
		check(equipped.get("item_id") == entry.item_id, "payment fixture equipped " + entry.item_id)
		if equipped.is_empty(): return
	var site := MapCultivationSession.new()
	var direct := scenario in ["breakthrough","last_cast"]
	site.direct_resource_cultivation = direct
	site.enforce_daily_cap = not direct
	var path := "user://cultivation-paid-"+scenario+".json"
	check(site.begin(map.event_registry.events[SITE],"balanced",5,0) and site.bind(state,map.player_status,path), "start payment scenario "+scenario)
	if direct:
		# Breakthrough has no two-slot cultivation site. Reject the pair without losing the primary.
		check(not site.select_books([METAL,WATER]) and site.selected_ids == [METAL], "direct resource scenario retains one primary: "+scenario)
	else:
		check(site.select_books([METAL,WATER]), "select two eligible books at N32: "+scenario)
	site.set_paused(false,0)
	if scenario=="last_cast": site.simulation.remaining_payment_cents=1
	if scenario != "no_weapon":
		site.simulation.timeline.set_mode("sword",false)
		site.simulation.timeline.set_mode("heavy",false)
	var awards: Array = []
	site.presentation_events.connect(func(events):
		for event: Dictionary in events:
			if event.kind=="cultivation_gained": awards.append([event.instance_id,CultivationGrowth.cents(event.value)])
	)
	site.advance(8 if command else 6)
	check(site.error.is_empty(),"settled "+scenario+": "+site.error)
	if scenario in ["unaffordable","no_weapon"]:
		check(awards.is_empty() and state.growth.budget==0 and state.growth.resources==raw.growth.resources and site.simulation.state.item_runtime.spell.activation_count==0,"unfunded or missing participant earns and spends nothing")
		return
	var expected: Array
	var budget: int
	var book_gain: int
	match scenario:
		"command": expected=[["spell",45],["sword",6]]; budget=85; book_gain=45
		"cap": expected=[["spell",18]]; budget=1200; book_gain=18
		"breakthrough","last_cast": expected=[["spell",600],["sword",130],["heavy",240]]; budget=0; book_gain=0
		_: expected=[["spell",90],["sword",6],["heavy",17]]; budget=188; book_gain=90
	check(awards==expected, "spell then each paid weapon once "+scenario+": "+str(awards))
	if scenario=="last_cast":
		check(site.simulation.state.finished_at_usec==6000000 and site.simulation.state.item_runtime.spell.activation_count==1,"finish after the entire linked cast even when the caster alone covers the remaining cent")
	check(state.growth.resources.stamina==(2870 if command else 2680) and state.growth.resources.spirit==(2700 if command else 2350), "exact debits include weapon congestion and the heavy sword's spirit")
	check(state.growth.budget==budget and CultivationGrowth.cents(state.knowledge.practice_value(METAL))==book_gain and state.knowledge.practice_value(WATER)==0, "only the spell trains the matching book; daily budget "+scenario)
	check(site.simulation.state.item_runtime.sword.activation_count==int(command) and site.simulation.state.item_runtime.heavy.activation_count==0, "only the commanded sword starts a fresh cycle")
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(disk.growth.budget==budget and disk.growth.resources.stamina==state.growth.resources.stamina and disk.growth.progress==site.cultivation_gain, "working file contains the same debits and award")
	var total := site.cultivation_gain
	site.advance(1)
	check(site.cultivation_gain==total and awards==expected, "next step never replays a payment")
