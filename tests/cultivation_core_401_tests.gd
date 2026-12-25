extends SceneTree

const Files = preload("res://scripts/entry/save_file.gd")
const GrowthChronicles = preload("res://scripts/quests/growth_chronicles.gd")
const METAL_COMBAT := "base.cultivation_book.metal_04"
const METAL_GENERAL := "base.cultivation_book.metal_02"
const METAL_SPELL_1 := "base.spell.metal_01"

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func run() -> void:
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "base registry loads: " + str(registry.errors))
	if not registry.errors.is_empty():
		quit(1)
		return
	var library := registry.library

	_test_growth_bounds(library)
	_test_legacy_progress(library)
	_test_mapping(library)
	_test_knowledge_guards(library)
	_test_library_and_store(registry)
	_test_description_and_chronicles(library)
	_test_loadout_store_seams(registry)

	print("CULTIVATION CORE 401: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_growth_bounds(library: CultivationLibrary) -> void:
	# Highest realm advance_realm must not mutate or crash.
	var max_growth := CultivationGrowth.initial(5)
	max_growth.layer = 10
	max_growth.progress = 0
	var max_before := max_growth.duplicate(true)
	CultivationGrowth.advance_realm(max_growth)
	check(max_growth == max_before, "advance_realm at realm 5 is a safe no-op")

	# Realm 0 -> 1 advance_realm grants entry_experience.
	var mortal := CultivationGrowth.initial(0)
	CultivationGrowth.advance_realm(mortal)
	check(int(mortal.realm) == 1 and int(mortal.layer) == 1 and int(mortal.progress) == 0 and int(mortal.get("experience", 0)) == 100, "advance_realm 0->1 grants entry experience")

	mortal = CultivationGrowth.initial(0)
	mortal.experience = CultivationGrowth.MAX_EXPERIENCE - 1
	CultivationGrowth.advance_realm(mortal)
	check(mortal.experience == CultivationGrowth.MAX_EXPERIENCE and CultivationGrowth.valid(mortal), "entry reward clipped")
	mortal.experience -= 2
	check(CultivationGrowth.award_experience(mortal, 9223372036854775807) == 2 and CultivationGrowth.valid(mortal), "cap before addition")
	check(CultivationGrowth.award_experience(mortal, -1) == 0 and mortal.experience == CultivationGrowth.MAX_EXPERIENCE, "negative award ignored")

	# Negative award returns 0 and leaves growth untouched.
	var g := CultivationGrowth.initial(1)
	g.resources = {"hp": 10000, "stamina": 8000, "spirit": 10000}
	var g_before := g.duplicate(true)
	check(CultivationGrowth.award(g, -50) == 0 and g == g_before, "negative award returns 0 without mutation")
	check(CultivationGrowth.award({}, 100) == 0, "award on empty growth returns 0")

	# Empty / out-of-bounds growth queries never crash.
	check(CultivationGrowth.rank_id({}) == "" and CultivationGrowth.rank_id({"realm": 99}) == "", "rank_id guards invalid realm")
	check(CultivationGrowth.breakthrough_chance({}) == 0.0 and CultivationGrowth.breakthrough_chance({"realm": 99}) == 0.0, "breakthrough_chance guards invalid realm")
	check(CultivationGrowth.maxima({}) == {"hp": 0, "stamina": 0, "spirit": 0}, "maxima guards invalid realm")
	check(CultivationGrowth.target({}) == 0 and CultivationGrowth.target({"realm": 1, "layer": 0}) == 0 and CultivationGrowth.target({"realm": 1, "layer": 11}) == 0, "target guards invalid realm/layer")
	check(CultivationGrowth.realm_progress({}) == {"current": 0, "required": 0, "thresholds": []}, "realm_progress guards invalid realm")
	check(CultivationGrowth.combat_learning_cost(0).is_empty() and CultivationGrowth.combat_learning_cost(9).is_empty(), "combat_learning_cost guards out-of-range stage")
	check(CultivationGrowth.combat_learning_cost(1) == {"experience": 100, "stones": 100} and CultivationGrowth.combat_learning_cost(8) == {"experience": 200, "stones": 400}, "combat_learning_cost exact endpoints")

	# Null library / knowledge guards.
	var k := CultivationKnowledge.new()
	check(CultivationGrowth.book_target(null, k, METAL_COMBAT) == 0 and CultivationGrowth.book_target(library, null, METAL_COMBAT) == 0, "book_target guards null")
	check(not CultivationGrowth.book_error(g, null, k, METAL_COMBAT).is_empty() and not CultivationGrowth.book_error(g, library, null, METAL_COMBAT).is_empty(), "book_error guards null")
	check(CultivationGrowth.award_book(g, null, k, METAL_COMBAT, 100) == 0 and CultivationGrowth.award_book(g, library, null, METAL_COMBAT, 100) == 0, "award_book guards null")
	check(k.admit(library, METAL_COMBAT), "admit combat book")
	check(CultivationGrowth.award_book(g, library, k, METAL_COMBAT, -25) == 0 and k.practice_value(METAL_COMBAT) == 0.0, "award_book negative amount returns 0")

	# Signal consistency: exact completion never exposes level=1 with stale practice=600.
	var observed: Array = []
	var record_update := func(): observed.append({"level": k.level(METAL_COMBAT), "practice": k.practice_value(METAL_COMBAT)})
	k.changed.connect(record_update)
	var credited := CultivationGrowth.award_book(g, library, k, METAL_COMBAT, 60000)
	check(credited == 60000 and k.level(METAL_COMBAT) == 1 and k.practice_value(METAL_COMBAT) == 0.0, "exact stage completion credits 600.00")
	check(observed.size() == 1 and observed[0].level == 1 and is_zero_approx(observed[0].practice), "exact stage completion emits once with cleared practice: " + str(observed))

	# Overflow completion: emits cleared stage 2 then final carry-over practice.
	observed.clear()
	k.practice[METAL_COMBAT] = 1799.9
	var overflow_credit := CultivationGrowth.award_book(CultivationGrowth.initial(2), library, k, METAL_COMBAT, 40)
	check(overflow_credit == 40 and k.level(METAL_COMBAT) == 2 and is_equal_approx(k.practice_value(METAL_COMBAT), 0.3), "overflow completion carries 0.30 to next stage")
	check(observed.size() == 2 and observed[0].level == 2 and is_zero_approx(observed[0].practice) and is_equal_approx(observed[1].practice, 0.3), "overflow emissions stay consistent: " + str(observed))

	k.changed.disconnect(record_update) # The assertion callback captures the ledger itself.

	# Cross-root scale check.
	check(CultivationGrowth.has_root(["metal"], "base.element.metal") and CultivationGrowth.has_root(["metal"], "metal") and not CultivationGrowth.has_root(["water"], "base.element.metal"), "has_root handles prefixed and bare elements")
	var member := PartyMemberState.new({"id": "test.actor", "roots": ["water"], "max_hp": 100, "max_stamina": 50, "max_spirit": 50}, ContentRegistry.new())
	check(is_equal_approx(member.technique_scale("base.element.water"), 1.0) and is_equal_approx(member.technique_scale("base.element.fire"), 0.5), "PartyMemberState technique_scale matches roots")

	# Breakthrough attempt caching / validation / repair / migrate.
	var attempt_growth := CultivationGrowth.initial(0)
	attempt_growth.breakthrough_attempt = {
		"id": "base.breakthrough.first_qi",
		"version": 1,
		"phase": "paused",
		"elapsed_usec": 60000000,
		"progress": 5000,
		"recent_gains": [{"at_usec": 60000000, "amount": 5000}],
	}
	check(CultivationGrowth.valid(attempt_growth), "valid v1 breakthrough_attempt accepted")
	CultivationGrowth.migrate_breakthrough_attempt(attempt_growth)
	check(int(attempt_growth.breakthrough_attempt.version) == 2 and attempt_growth.breakthrough_attempt.recent_gains.is_empty(), "v1 attempt migrates to v2 cleanly")
	var repair_growth := CultivationGrowth.initial(0)
	repair_growth.breakthrough_attempt = {
		"id": "base.breakthrough.first_qi",
		"version": 2,
		"phase": "failed",
		"elapsed_usec": 300000001,
		"progress": 0,
		"recent_gains": [{"at_usec": 300000001, "amount": 100}],
		"result": {"target": 20000, "progress": 100, "chance": 1.0, "gains": {"hp": 0, "stamina": 0, "spirit": 0, "cultivation_efficiency_percent": 0}},
	}
	check(CultivationGrowth.repair_saved_deadline(repair_growth) and int(repair_growth.breakthrough_attempt.elapsed_usec) == 300000000 and int(repair_growth.breakthrough_attempt.recent_gains[0].at_usec) == 300000000 and CultivationGrowth.valid(repair_growth), "repair_saved_deadline fixes off-by-one tick")

func _test_legacy_progress(library: CultivationLibrary) -> void:
	var k := CultivationKnowledge.new()
	var raw := k.snapshot()
	raw.practice[METAL_COMBAT] = 605.0
	check(k.restore(raw, library, 1) and k.level(METAL_COMBAT) == 1 and k.practice_value(METAL_COMBAT) == 5.0, "recover practice beyond first threshold")
	check(CultivationGrowth.award_book(CultivationGrowth.initial(1), library, k, METAL_COMBAT, 1) == 1 and is_equal_approx(k.practice_value(METAL_COMBAT), 5.01), "credit only the new hundredth")
	raw.practice[METAL_COMBAT] = 6005.0
	check(k.restore(raw, library, 0) and k.is_admitted(METAL_COMBAT) and k.level(METAL_COMBAT) == 0, "positive legacy practice admits without crossing realm")
	check(k.restore(k.snapshot(), library, 1) and k.level(METAL_COMBAT) == 2 and k.practice_value(METAL_COMBAT) == 3605.0, "locked remainder survives two ranks")
	var locked := k.snapshot()
	check(CultivationGrowth.award_book(CultivationGrowth.initial(1), library, k, METAL_COMBAT, 10) == 0 and k.snapshot() == locked, "no new practice banked while gated")
	CultivationGrowth.settle_practice(library, k, 2)
	check(k.level(METAL_COMBAT) == 3 and k.practice_value(METAL_COMBAT) == 5 and k.learned_spells(library).is_empty(), "unlocked surplus never grants a paid spell")
	var stable := k.snapshot()
	check(k.restore(stable, library, 2) and k.snapshot() == stable, "normalization is idempotent")
	raw.practice[METAL_COMBAT] = 1e18
	check(not k.restore(raw, library, 2) and k.snapshot() == stable, "unrepresentable practice rejected atomically")
	check(not k.add_site_practice(library, METAL_COMBAT, 1e18, {"type":"cultivation", "id":"base.map_event.test"}) and k.snapshot() == stable, "guard site input")
	raw.practice[METAL_COMBAT] = 1e7
	check(k.restore(raw, library, 5) and k.level(METAL_COMBAT) == 8 and k.practice_value(METAL_COMBAT) == 0, "full book cannot bank excess")

func _test_mapping(library: CultivationLibrary) -> void:
	var books := library.books.values()
	var spells := library.spells.values()
	check(CultivationLibrary.mapping_error(books, spells).is_empty(), "book and spell slots agree")
	for row in [["wood_07","","heal",null], ["earth_07","","injury",null], ["wind_06","","prepared",false],
			["metal_08","","other_ratio",null], ["fire_03","","burst_status","燃烧"], ["fire_08","","damage_layers",["缺失"]],
			["water_06","封灵","wither_resource","blue"], ["metal_01","留痕","opcode","heal"], ["metal_01","留痕","prepared",true],
			["wind_07","","advance_cd",null], ["wind_04","逐隙","layer_ratio",null]]:
		var damaged := spells.duplicate(true)
		var spell: Dictionary = damaged[spells.find(library.spells["base.spell." + row[0]])]
		var patch: Dictionary = spell if row[1] == "" else spell.branches[row[1]]
		if row[3] == null: patch.erase(row[2])
		else: patch[row[2]] = row[3]
		var error := CultivationLibrary.mapping_error(books, damaged)
		check(error.contains(spell.id) and (row[1].is_empty() or error.contains(row[1])), "reject broken effect " + str(row))
	for key in ["learned_at_book_level", "book_id", "element", "patch", "duplicate", "missing", "branch"]:
		var defs := spells.duplicate(true)
		var first: Dictionary = defs[spells.find(library.spells[METAL_SPELL_1])]
		match key:
			"learned_at_book_level": first.learned_at_book_level = 1.5
			"book_id": first.book_id = METAL_GENERAL
			"element": first.element = "water"
			"patch": first.branches["剑锋"].book_id = METAL_GENERAL
			"duplicate": first.learned_at_book_level = 3
			"missing": defs.pop_back()
			"branch": first.branches.erase("剑锋")
		check(not CultivationLibrary.mapping_error(books, defs).is_empty(), "reject bad mapping: " + key)

func _test_repair(state: MapLoadoutState, source: Dictionary, path: String) -> void:
	var raw := source.duplicate(true)
	raw.is_test_save = false
	raw.learning.learned[METAL_COMBAT] = {"level": 1, "branches": {}}
	var unit := "learned." + METAL_SPELL_1
	raw.owned_units = {unit: METAL_COMBAT, unit + ".1": METAL_GENERAL}
	raw.warehouses = {"base.warehouse.qingshizhen.home": {unit + ".1": METAL_GENERAL}}
	var before := state.snapshot()
	check(Files.write(path, raw) == OK, "seed old learning without a unit")
	var hash_before := FileAccess.get_sha256(path)
	var blocker := ProjectSettings.globalize_path(path + ".tmp")
	check(DirAccess.make_dir_absolute(blocker) == OK, "block migration")
	check(not MapLoadoutStore.load_into(state, path).is_empty() and state.snapshot() == before and FileAccess.get_sha256(path) == hash_before, "failed repair publishes nothing")
	check(DirAccess.remove_absolute(blocker) == OK and MapLoadoutStore.load_into(state, path).is_empty(), "retry migration")
	var saved := Files.read(path)
	check(saved.owned_units.get(unit + ".2") == METAL_SPELL_1 and saved.owned_units.get(unit) == METAL_COMBAT and saved.warehouses == raw.warehouses, "recover without overwriting bag or warehouse")
	check(saved.growth.experience == raw.growth.experience and saved.spirit_stones == raw.spirit_stones, "repair never charges")
	check(MapLoadoutStore.load_into(state, path).is_empty() and FileAccess.get_sha256(path + ".bak") == hash_before and state.snapshot().owned_units.values().count(METAL_SPELL_1) == 1, "next load neither duplicates nor rotates backup")
	var game := GameManager.new()
	game.use_saved_loadout = true
	game.loadout_save_path = path
	root.add_child(game)
	game.set_process(false)
	var file_hash := FileAccess.get_sha256(path)
	check(game.startup_error.is_empty() and game.storage.entries().any(func(e): return e.item_id == METAL_SPELL_1), "battle entry receives repaired spell")
	var locked := game.party[0].knowledge.snapshot()
	check(not game.record_cultivation_achievement(METAL_GENERAL, 1) and game.party[0].knowledge.snapshot() == locked and FileAccess.get_sha256(path) == file_hash, "player save rejects direct stage grant")
	game.free()

	raw.learning.learned[METAL_COMBAT].spell_ranks = []
	raw.content_grants[MapLoadoutState.TEST_SPELL_GRANT] = true
	check(state.restore(raw).is_empty() and METAL_SPELL_1 not in state.snapshot().owned_units.values(), "preview permission and unpaid rank grant nothing")
	raw.content_grants[MapLoadoutState.TEST_SPELL_GRANT] = false
	check(state.restore(raw).is_empty() and Files.write(path, raw) == OK, "seed paid learning collision")
	before = state.snapshot()
	hash_before = FileAccess.get_sha256(path)
	check(DirAccess.make_dir_absolute(blocker) == OK and not MapLoadoutStore.learn_combat_stage(state, METAL_COMBAT, 1, "", path).is_empty(), "blocked paid learning")
	check(state.snapshot() == before and FileAccess.get_sha256(path) == hash_before and DirAccess.remove_absolute(blocker) == OK, "failed learning is atomic")
	check(MapLoadoutStore.learn_combat_stage(state, METAL_COMBAT, 1, "", path).is_empty(), "retry learning after collision")
	saved = Files.read(path)
	check(saved.owned_units.get(unit + ".2") == METAL_SPELL_1 and saved.owned_units.get(unit) == METAL_COMBAT and saved.warehouses == raw.warehouses and saved.growth.experience == raw.growth.experience - 100 and saved.spirit_stones == raw.spirit_stones - 100, "only charge once and preserve original units")
	saved.placements = [{"instance_id":unit + ".2", "item_id":METAL_SPELL_1, "cell":[0,0]}]
	check(state.restore(saved).is_empty() and state.snapshot().placements.size() == 1 and state.snapshot().owned_units.values().count(METAL_SPELL_1) == 1, "deployed spell remains unique")
	hash_before = FileAccess.get_sha256(path)
	state.growth.experience = CultivationGrowth.MAX_EXPERIENCE + 1
	check(not MapLoadoutStore.save(state, path).is_empty() and FileAccess.get_sha256(path) == hash_before, "invalid growth never replaces disk")
	raw.learning.learned[METAL_COMBAT].spell_ranks = [1]
	raw.save_info = {"save_kind":"manual"}
	check(Files.write(path, raw) == OK, "manual snapshot without paid unit")
	hash_before = FileAccess.get_sha256(path)
	check(MapLoadoutStore.load_into(state, path).is_empty() and state.snapshot().owned_units.values().count(METAL_SPELL_1) == 1 and FileAccess.get_sha256(path) == hash_before, "manual snapshot repaired only in memory")

func _test_knowledge_guards(library: CultivationLibrary) -> void:
	var k := CultivationKnowledge.new()
	check(k.admitted_books(null).is_empty(), "admitted_books guards null library")
	check(not k.admit(null, METAL_COMBAT) and not k.acquire(null, METAL_COMBAT), "admit/acquire guard null library")
	check(not k.add_site_practice(null, METAL_COMBAT, 1.0, {"type": "cultivation", "id": "base.map_event.test"}), "add_site_practice guards null library")
	check(k.learned_spells(null).is_empty(), "learned_spells guards null library")
	check(not k.knows_spell({}), "knows_spell guards empty spell dict")
	check(not k.learn_spell(null, METAL_COMBAT, 1) and not k.learn_spell(library, "base.cultivation_book.missing", 1), "learn_spell guards null/unknown book")
	check(not k.complete_stage(null, METAL_COMBAT, 1, 5), "complete_stage guards null library")
	check(not k.choose(null, METAL_COMBAT, 2, "剑锋"), "choose guards null library")
	check(not k.restore({"version": 1, "learned": {}}, null, 5), "restore guards null library")

	# learn_spell heals missing spell_ranks key on an achieved 8-stage entry.
	check(k.complete_stage(library, METAL_COMBAT, 1, 1), "complete stage 1")
	k.learned[METAL_COMBAT].erase("spell_ranks")
	check(k.learn_spell(library, METAL_COMBAT, 1) and k.has_spell_rank(METAL_COMBAT, 1), "learn_spell handles missing spell_ranks key")
	check(not k.learn_spell(library, METAL_COMBAT, 1), "learn_spell rejects duplicate rank")

	# 5-stage book cannot call learn_spell.
	check(k.complete_stage(library, METAL_GENERAL, 1, 1), "complete 5-stage rank 1")
	check(not k.learn_spell(library, METAL_GENERAL, 1), "learn_spell rejects 5-stage book")

	# restore rejects non-String keys atomically.
	var before := k.snapshot()
	check(not k.restore({"version": 1, "learned": {123: {"level": 0, "branches": {}}}, "practice": {}}, library, 5) and k.snapshot() == before, "restore rejects non-String learned key atomically")
	check(not k.restore({"version": 1, "learned": {}, "practice": {123: 1.0}}, library, 5) and k.snapshot() == before, "restore rejects non-String practice key atomically")
	check(not k.restore({"version": 1, "learned": {METAL_GENERAL: {"level": 1, "branches": {1: "锐金"}}}, "practice": {}}, library, 5) and k.snapshot() == before, "restore rejects non-String branch key atomically")

	# adopt(null) safe and adopt(candidate) isolates references.
	k.adopt(null)
	check(k.snapshot() == before, "adopt(null) leaves state intact")
	var donor := CultivationKnowledge.new()
	check(donor.admit(library, METAL_COMBAT) and donor.complete_stage(library, METAL_COMBAT, 1, 1), "donor setup")
	donor.practice[METAL_COMBAT] = 12.5
	var receiver := CultivationKnowledge.new()
	receiver.adopt(donor)
	donor.learned[METAL_COMBAT].level = 99
	donor.practice[METAL_COMBAT] = 999.0
	check(receiver.level(METAL_COMBAT) == 1 and is_equal_approx(receiver.practice_value(METAL_COMBAT), 12.5), "adopt deep-copies learned and practice")

func _test_library_and_store(registry: ContentRegistry) -> void:
	var library := registry.library
	var fresh_lib := CultivationLibrary.new()
	check(not fresh_lib.load_catalog(null) and not fresh_lib.error.is_empty(), "load_catalog rejects null registry")
	var reg1 := ContentRegistry.new()
	reg1._elements = registry._elements.duplicate()
	reg1._base_prices = registry._base_prices.duplicate()
	check(fresh_lib.load_catalog(reg1) and fresh_lib.books.size() == 35 and fresh_lib.spells.size() == 56, "first load_catalog succeeds: " + fresh_lib.error)
	var reg2 := ContentRegistry.new()
	reg2._elements = registry._elements.duplicate()
	reg2._base_prices = registry._base_prices.duplicate()
	check(fresh_lib.load_catalog(reg2) and fresh_lib.books.size() == 35 and fresh_lib.spells.size() == 56, "second load_catalog on same instance resets cleanly: " + fresh_lib.error)

	check(library.resolved(null, METAL_SPELL_1).is_empty(), "resolved guards null member")
	var resolved_no_k := CultivationLibrary.resolve_spell(library.spells[METAL_SPELL_1], null)
	check(resolved_no_k.get("selected_branch") == "" and resolved_no_k.get("id") == METAL_SPELL_1, "resolve_spell guards null knowledge")
	var resolved_empty := CultivationLibrary.resolve_spell({}, CultivationKnowledge.new())
	check(resolved_empty.get("selected_branch") == "", "resolve_spell guards empty definition")

	check(not CultivationStore.save(null, "user://cultivation-core-401-null.json").is_empty(), "CultivationStore.save guards null knowledge")
	check(not CultivationStore.load_into(null, library, 5, "user://cultivation-core-401-null.json").is_empty(), "CultivationStore.load_into guards null knowledge")
	check(not CultivationStore.load_into(CultivationKnowledge.new(), null, 5, "user://cultivation-core-401-null.json").is_empty(), "CultivationStore.load_into guards null library")

	# Isolated save/load + corrupt file retention check.
	var store_path := "user://cultivation-core-401-%d.json" % Time.get_ticks_usec()
	var src := CultivationKnowledge.new()
	check(src.admit(library, METAL_COMBAT) and src.complete_stage(library, METAL_COMBAT, 1, 1) and src.learn_spell(library, METAL_COMBAT, 1), "store fixture")
	check(CultivationStore.save(src, store_path).is_empty(), "CultivationStore save succeeds")
	var dst := CultivationKnowledge.new()
	check(CultivationStore.load_into(dst, library, 1, store_path).is_empty() and dst.snapshot() == src.snapshot(), "CultivationStore load roundtrip exact")
	var f := FileAccess.open(store_path, FileAccess.WRITE)
	f.store_string("{corrupt")
	f.close()
	var before_corrupt := dst.snapshot()
	check(not CultivationStore.load_into(dst, library, 1, store_path).is_empty() and dst.snapshot() == before_corrupt, "corrupt sidecar reports error and preserves live ledger")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store_path))

func _test_description_and_chronicles(library: CultivationLibrary) -> void:
	# B1 wording verification.
	var combat_book_desc := CultivationDescription.book(library.books[METAL_COMBAT])
	check(combat_book_desc.contains("手动学习相应法术") and not combat_book_desc.contains("自动习得"), "8-stage book fallback wording reflects manual learning")

	# Null knowledge tooltip_context.
	var ctx := CultivationDescription.tooltip_context(null, METAL_COMBAT)
	check(ctx.book_admitted == false and ctx.book_level == 0 and ctx.mastery_caption == "未领悟", "tooltip_context guards null knowledge")

	# Spell description guards armor_per_layer==0 and unknown status gate.
	var edge_spell := {
		"opcode": "attack",
		"cooldown": 3.0,
		"spirit_cost": 5.0,
		"damage": 10,
		"armor_per_layer": 0,
		"armor_store_cap": 100,
		"statuses": [{"gate": "unknown_gate", "target": "enemy", "count": 2, "status": "灼烧"}],
	}
	var edge_text := CultivationDescription.spell(edge_spell)
	check(edge_text.contains("向目标施加2层灼烧"), "spell description handles zero armor_per_layer and unknown gate safely")

	# GrowthChronicles safe handling with minimal/empty calendar.
	var narrative := {"flags": {}, "npcs": {}}
	GrowthChronicles.record_new({}, {}, {RiverQuest.ID: {"done": ["closing"]}}, narrative, {})
	check(narrative.get("chronicles", {}).has("base.chronicle.river_aid"), "GrowthChronicles.record_new handles empty calendar without crash")
	check(GrowthChronicles.valid_receipts({"base.chronicle.river_aid": {"completed_day": 0, "age": 16}}, {"elapsed_days": 10}), "GrowthChronicles.valid_receipts handles calendar missing start_day")

func _test_loadout_store_seams(registry: ContentRegistry) -> void:
	check(not MapLoadoutStore.admit_book(null, METAL_COMBAT, "").is_empty(), "admit_book guards null state")
	check(not MapLoadoutStore.choose_book_branch(null, METAL_GENERAL, 1, "锐金", "").is_empty(), "choose_book_branch guards null state")
	check(not MapLoadoutStore.learn_combat_stage(null, METAL_COMBAT, 1, "", "").is_empty(), "learn_combat_stage guards null state")
	check(not MapLoadoutStore.set_primary_book(null, METAL_COMBAT, "").is_empty(), "set_primary_book guards null state")

	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(made.error.is_empty(), "create MapLoadoutState for seam check")
	if not made.error.is_empty(): return
	var state: MapLoadoutState = made.state
	check(MapLoadoutStore.load_into(state, "").is_empty(), "init default growth")

	# Unknown book record does not crash apply_book_presentation.
	var fake_book := {"id": "base.cultivation_book.nonexistent", "category": "book"}
	state.apply_book_presentation(fake_book)
	check(not fake_book.has("book_level"), "apply_book_presentation ignores unknown book id safely")

	# Full cross-root manual admission -> practice -> paid spell -> warehouse store -> sync idempotency -> paid enhancement -> disk reload.
	var save_path := "user://cultivation-core-401-loadout-%d.json" % Time.get_ticks_usec()
	var raw := state.snapshot()
	raw.growth = CultivationGrowth.initial(2)
	raw.growth.roots = []
	raw.growth.experience = 350
	raw.spirit_stones = 150
	raw.content_grants[MapLoadoutState.TEST_SPELL_GRANT] = false
	raw.placements = []
	raw.owned_units = {"owned.book.1": METAL_COMBAT}
	raw.unit_enhancements = {}
	check(state.restore(raw).is_empty(), "restore zero-root loadout fixture")
	check(MapLoadoutStore.admit_book(state, METAL_COMBAT, save_path).is_empty(), "zero-root admit_book succeeds")
	check(int(state.growth.experience) == 150 and state.knowledge.is_admitted(METAL_COMBAT), "admit_book charges 200 experience")
	check(CultivationGrowth.award_book(state.growth, registry.library, state.knowledge, METAL_COMBAT, 240000) == 240000, "zero-root book practice completes stages 1 and 2")
	check(state.knowledge.level(METAL_COMBAT) == 2 and not state.knowledge.has_spell_rank(METAL_COMBAT, 1), "practice alone does not grant spell")
	check(MapLoadoutStore.learn_combat_stage(state, METAL_COMBAT, 1, "", save_path).is_empty(), "paid spell learning stage 1 succeeds")
	check(int(state.growth.experience) == 50 and state.spirit_stones == 50 and state.knowledge.has_spell_rank(METAL_COMBAT, 1), "stage 1 charges 100 exp + 100 stones")
	check(state.snapshot().owned_units.values().count(METAL_SPELL_1) == 1, "stage 1 grants spell once")
	# Move spell into warehouse and re-run sync_learned_spells: must not duplicate.
	check(state.transfer_warehouse("base.warehouse.qingshizhen.home", METAL_SPELL_1, false).is_empty(), "deposit learned spell in warehouse")
	state.sync_learned_spells(METAL_COMBAT, 1)
	check(state.snapshot().owned_units.values().count(METAL_SPELL_1) == 1, "sync_learned_spells does not duplicate warehoused spell")
	check(MapLoadoutStore.learn_combat_stage(state, METAL_COMBAT, 2, "剑锋", save_path).is_empty(), "paid stage 2 enhancement succeeds")
	check(int(state.growth.experience) == 0 and state.spirit_stones == 0 and state.knowledge.branch(METAL_COMBAT, 2) == "剑锋", "stage 2 charges 50 exp + 50 stones")
	var reloaded: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(reloaded, save_path).is_empty() and reloaded.knowledge.snapshot() == state.knowledge.snapshot(), "loadout learning roundtrips from disk")
	_test_repair(state, raw, save_path)
	for suffix in ["", ".bak", ".tmp"]:
		var full := ProjectSettings.globalize_path(save_path + suffix)
		if FileAccess.file_exists(save_path + suffix): DirAccess.remove_absolute(full)
