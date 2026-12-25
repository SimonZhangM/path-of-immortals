extends SceneTree

var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(label)

func run() -> void:
	var scene: Node = load("res://scenes/main/main.tscn").instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.loadout_save_path = "user://lower-grade-armor-entry-test.json"
	root.add_child(scene)
	game.set_process(false)
	for frame in 4: await process_frame
	check(game.startup_error.is_empty(), "actual battle scene starts")
	for entry: Dictionary in game.party[0].inventory.get_instances():
		check(game.unequip(0,entry.instance_id), "clear fixture board")
	game.storage.put({"instance_id":"test.entry.iron", "item_id":"base.map_item.t01_0011", "units":[{"id":"test.entry.iron","uses_left":-1,"enhancement_level":2}]})
	check(game.equip("test.entry.iron",0,Vector2i.ZERO), "game command equips enhanced iron")
	check(game.party[0].armor == 0, "actual preparation has no initial armor")
	game.start_battle()
	game.pause_battle()
	game.set_adjustment(true)
	check(game.simulation.state.phase == GameState.Phase.BATTLE and game.party[0].armor == 5, "actual start grants five")
	game.party[0].armor = 0
	check(game.unequip(0,"test.entry.iron"), "actual paused unequip")
	check(game.equip("test.entry.iron",0,Vector2i.ZERO), "actual paused re-equip")
	check(game.party[0].armor == 0, "actual command round trip does not repeat")
	game.storage.put({"instance_id":"test.entry.leg", "item_id":"base.map_item.t01_0017", "units":[{"id":"test.entry.leg","uses_left":-1,"enhancement_level":1}]})
	check(game.equip("test.entry.leg",0,Vector2i(2,0)), "actual first combat insertion")
	check(game.party[0].armor == 2, "actual insertion grants enhanced protection immediately")
	game.party[0].armor = 0
	game.storage.put({"instance_id":"test.entry.light", "item_id":"base.map_item.coarse_cloth_armor", "units":[{"id":"test.entry.light","uses_left":-1,"enhancement_level":1}]})
	check(game.equip("test.entry.light",0,Vector2i(1,0)), "actual first light insertion")
	check(game.party[0].armor_type == "重甲" and game.party[0].armor == 3, "iron +2 wins the rate tie-break and grants full cloth entry")
	game.party[0].armor = 0
	check(game.unequip(0,"test.entry.light") and game.equip("test.entry.light",0,Vector2i(1,0)), "actual light re-equip")
	check(game.party[0].armor == 0, "actual light physical unit grants only once")
	scene.queue_free()
	for frame in 4: await process_frame
	print("LOWER GRADE ARMOR ENTRY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
