extends SceneTree

var failures := 0
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void: run.call_deferred()
func run() -> void:
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "Production content must load without prototype equipment")
	var old_ids := [LegacyCombatFixture.ITEM_ID, LegacyCombatFixture.ARMOR_ID, LegacyCombatFixture.CLAW_ID] + LegacyCombatFixture.STORAGE_IDS.slice(0,4)
	for id: String in old_ids: check(registry.get_item(id) == null, "Retired item absent from production: " + id)
	var legacy := LegacyCombatFixture.registry()
	check(legacy.load_base_content(), "Isolated legacy fixture must still load")
	for id: String in old_ids: check(legacy.get_item(id) != null, "Fixture explicitly provides historical item: " + id)
	var game := GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = ""
	root.add_child(game)
	game.set_process(false)
	check(game.startup_error.is_empty(), "Formal battle bootstraps from current catalog and loadout")
	check(game.simulation != null and game.simulation.configuration_error.is_empty(), "Formal battle has a valid simulation")
	for id: String in old_ids: check(game.registry.get_item(id) == null, "Formal game did not reintroduce retired item")
	game.free()
	var fixture := LegacyCombatFixture.game()
	root.add_child(fixture)
	fixture.set_process(false)
	check(fixture.startup_error.is_empty(), "Legacy test manager remains isolated and valid")
	check(fixture.party[0].inventory.get_instances().size()==2 and fixture.storage.entries().size()==7, "Legacy initial fixture stays explicit")
	fixture.free()
	print("RETIRED_EQUIPMENT checks=",checks," failures=",failures)
	quit(1 if failures else 0)
