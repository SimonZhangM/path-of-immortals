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
	var old_ids := [LegacyCombatFixture.ITEM_ID, LegacyCombatFixture.ARMOR_ID, LegacyCombatFixture.CLAW_ID] + LegacyCombatFixture.STORAGE_IDS
	for id: String in old_ids: check(registry.get_item(id) == null, "Retired item absent from production: " + id)
	var legacy := LegacyCombatFixture.registry()
	check(legacy.load_base_content(), "Isolated legacy fixture must still load")
	check(registry.get_enemy(LegacyCombatFixture.ENEMY_ID).is_empty() and not legacy.get_enemy(LegacyCombatFixture.ENEMY_ID).is_empty(), "prototype enemy is test-only")
	for id: String in LegacyCombatFixture.PARTY_IDS.slice(1):
		check(registry.get_character(id).is_empty() and not legacy.get_character(id).is_empty(), "prototype companion is test-only: " + id)
	for id: String in old_ids: check(legacy.get_item(id) != null, "Fixture explicitly provides historical item: " + id)
	var game := GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = ""
	root.add_child(game)
	game.set_process(false)
	check(game.startup_error.is_empty(), "Formal battle bootstraps from current catalog and loadout")
	check(game.simulation != null and game.simulation.configuration_error.is_empty(), "Formal battle has a valid simulation")
	check(game.companions.is_empty(), "formal empty roster stays empty")
	for id: String in old_ids: check(game.registry.get_item(id) == null, "Formal game did not reintroduce retired item")
	game.free()
	var fixture := LegacyCombatFixture.game()
	root.add_child(fixture)
	fixture.set_process(false)
	check(fixture.startup_error.is_empty(), "Legacy test manager remains isolated and valid")
	check(fixture.companions.size() == 2 and fixture.simulation.configuration_error.is_empty(), "explicit companions enter combat")
	check(fixture.party[0].inventory.get_instances().size()==2 and fixture.storage.entries().size()==7, "Legacy initial fixture stays explicit")
	fixture.free()
	var status := MapPlayerStatus.new()
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/status_header.json"))
	var ally_id: String = LegacyCombatFixture.PARTY_IDS[2]
	config.companion_ids = [ally_id]
	check(status.configure(legacy, config).is_empty(), "map accepts one registered companion")
	var encounter := GameManager.new()
	encounter.registry = LegacyCombatFixture.SampleRegistry.new()
	encounter.player_snapshot = status.battle_snapshot()
	root.add_child(encounter)
	check(encounter.startup_error.is_empty() and encounter.companions.size() == 1 and encounter.companions[0].id == ally_id, "map snapshot selects only its named companion")
	check(encounter.simulation != null and encounter.simulation.state.companions[0] == encounter.companions, "selected roster reaches simulation")
	var passive_key := BattleSimulation.trait_key(0, 0, 1)
	check(encounter.party[0].max_hp_sources.get(passive_key) == encounter.companions[0].traits[1].value, "selected companion grants passive maximum HP")
	encounter.start_battle()
	encounter.simulation.advance(4.1, true)
	var active_key := BattleSimulation.trait_key(0, 0, 0)
	check(encounter.simulation.state.trait_runtime[active_key].activation_count > 0, "selected companion activates its timed trait")
	encounter.free()
	for invalid in [[ally_id, ally_id], [GameManager.PLAYER_ID], ["missing.character"], [ally_id, ally_id, ally_id]]:
		config.companion_ids = invalid
		check(not status.configure(legacy, config).is_empty() and status.companion_ids == [ally_id], "invalid roster rejected before replacing valid selection")
	print("RETIRED_EQUIPMENT checks=",checks," failures=",failures)
	quit(1 if failures else 0)
