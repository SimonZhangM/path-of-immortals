extends SceneTree

const SAVE := "res://artifacts/formation-persistence-test.json"
# Persistent type key, not a texture dependency.
const ICON := "res://assets/zhen-xiulian.webp"
const SWORD := "owned.base.map_item.qingshi_short_sword.0"
const HELMET := "owned.base.map_item.old_iron_helmet.0"
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func _fresh(board_id: String = "base.board.bag") -> MapLoadoutState:
	var registry := ContentRegistry.new()
	registry.load_base_content()
	var state: MapLoadoutState = MapLoadoutStore.create_state(registry, registry.get_board(board_id)).state
	_check(state.restore(state.snapshot()).is_empty(), "initialize current save defaults")
	_check(state.set_bag_capacity(maxi(state.storage_capacity_limit(), state.storage_used_slots())).is_empty(), "give the fixture room for its catalogue")
	return state

func _clear() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))

func _run() -> void:
	_clear()
	var state := _fresh()
	var legacy := state.snapshot()
	var unit: Dictionary = state.storage.get_entry(SWORD)
	_check(state.place(state.drag_data("storage", unit.instance_id), Vector2i.ZERO), "equip owned item before capturing formation")
	var arranged := state.layout_snapshot()
	var formation := state.formation_snapshot()
	_check(state.save_formation("攻守阵", ICON).is_empty(), "save named formation")
	var id: String = state.formations[0].id
	_check(state.formations[0].layout == formation and formation.keys() == ["placements"], "formation captures only stable item IDs and cells, without board metadata")
	_check(MapLoadoutStore.save(state, SAVE).is_empty(), "save formation and current loadout atomically")
	var restored := _fresh()
	_check(MapLoadoutStore.load_into(restored, SAVE).is_empty() and JSON.parse_string(JSON.stringify(restored.snapshot())) == JSON.parse_string(JSON.stringify(state.snapshot())), "fresh model recovers formation and layout from disk")
	_check(restored.take_back(restored.drag_data("board", unit.instance_id)), "return item to storage")
	_check(restored.apply_formation(id).is_empty() and restored.layout_snapshot() == arranged and restored.snapshot().owned_units == legacy.owned_units and restored.storage.quantities_by_item() == state.storage.quantities_by_item(), "restore exact formation, owned IDs and bag counts")
	_check(restored.place(restored.drag_data("board", unit.instance_id), Vector2i(1, 0)), "move live layout independently")
	_check(restored.formations[0].layout == formation, "saved layout is a deep snapshot")
	_check(restored.save_formation("改名阵", "res://assets/zhen-fangyu.webp", id).is_empty() and restored.formations[0].layout == formation, "metadata-only edit preserves snapshot")
	_check(restored.save_formation("更新阵", ICON, id, true).is_empty() and restored.formations[0].layout == restored.formation_snapshot(), "explicit overwrite captures current layout")
	var optional_capture := _fresh()
	var optional_unit: Dictionary = optional_capture.storage.entries()[0]
	optional_capture.place(optional_capture.drag_data("storage", optional_unit.instance_id), Vector2i.ZERO)
	_check(optional_capture.save_formation("空布局阵", ICON, "", false, false).is_empty() and optional_capture.formations[0].layout.placements.is_empty(), "unchecked new-formation option creates an empty saved layout")
	var before := restored.snapshot()
	_check(not restored.save_formation(" ", ICON).is_empty() and not restored.save_formation("无效图标", "res://unknown.webp").is_empty() and restored.snapshot() == before, "invalid metadata does not mutate records")
	var malformed := before.duplicate(true)
	malformed.formations[0].layout.placements[0].cell = [-1, 3]
	_check(not restored.restore(malformed).is_empty() and restored.snapshot() == before, "invalid formation rejects whole restore atomically")
	malformed = before.duplicate(true)
	malformed.formations.append(malformed.formations[0].duplicate(true))
	_check(not restored.restore(malformed).is_empty() and restored.snapshot() == before, "duplicate formation IDs rejected atomically")
	_check(restored.restore(legacy).is_empty() and restored.formations.is_empty(), "legacy version-one saves need no migration")
	_check(restored.save_formation("空阵", ICON).is_empty() and restored.formations[0].layout.placements.is_empty(), "empty layouts are valid saved formations")
	_check(restored.apply_formation(restored.formations[0].id).is_empty(), "empty formation restores")
	_check_portable_formations()
	_check_restore_boundaries()
	# Real map callback saves immediately, metadata survives a scene restart.
	_clear()
	_check(MapLoadoutStore.save(_fresh(), SAVE).is_empty(), "seed the isolated map save")
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = SAVE
	root.add_child(map)
	await process_frame
	await process_frame
	map.set_inventory_open(true)
	var panel: MapInventoryScreen = map.inventory_screen
	_check(map.loadout.place(map.loadout.drag_data("storage", SWORD), Vector2i.ZERO), "equip the map sword")
	panel._open_formation_dialog()
	panel.formation_name_input.text = "重启阵"
	panel._update_formation_create_enabled()
	panel._create_custom_formation()
	_check(FileAccess.file_exists(SAVE) and not panel.is_formation_dialog_open(), "creation persists immediately without closing inventory")
	map.queue_free()
	await process_frame
	map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = SAVE
	root.add_child(map)
	await process_frame
	await process_frame
	_check(map.loadout.formations.size() == 1 and map.loadout.formations[0].name == "重启阵", "new map scene displays saved formation after restart")
	panel = map.inventory_screen
	map.set_inventory_open(true)
	_check(not is_instance_valid(panel._formation_preview) and not map.loadout.inventory.get_instance(SWORD).is_empty(), "restart restores the actual layout without a preview")
	_check(map.loadout.take_back(map.loadout.drag_data("board", SWORD)), "return the map sword to distinguish the live layout")
	var disk_before := FileAccess.get_file_as_bytes(SAVE)
	var persisted: Dictionary = map.loadout.snapshot()
	panel.sidebar_formations.select_formation(map.loadout.formations[0].id)
	panel.sidebar_formations.action_buttons.preview.pressed.emit()
	_check(is_instance_valid(panel._formation_preview) and panel._formation_preview.entries[0].instance_id == SWORD, "sidebar previews the saved sword")
	_check(map.loadout.snapshot() == persisted and FileAccess.get_file_as_bytes(SAVE) == disk_before, "preview leaves live inventory and save bytes intact")
	panel.formation_save_callback = func() -> String: return "模拟写入失败"
	panel._open_formation_dialog(map.loadout.formations[0].id)
	panel.formation_name_input.text = "不应保存"
	panel._update_formation_create_enabled()
	panel._create_custom_formation()
	_check(map.loadout.snapshot() == persisted and panel.is_formation_dialog_open() and panel.formation_message.visible and panel.formation_message.text == "模拟写入失败", "failed write restores previous data and keeps error visible")
	panel.close_formation_dialog()
	for index in 8:
		map.loadout.save_formation("测试阵%d" % index, ICON)
	for i in 5:
		await process_frame
	var strip: ScrollContainer = panel.sidebar_formations.scroll
	_check(panel.sidebar_formations.rows.get_child_count() == 9 and strip.get_v_scroll_bar().max_value > strip.get_v_scroll_bar().page, "all records remain available in the current scrollable sidebar")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/formation_saved_layouts.png")
	map.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	preload("res://scripts/entry/save_metadata.gd").stop()
	_clear()
	print("MAP FORMATION RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _check_portable_formations() -> void:
	var source := _fresh()
	var missing: Dictionary = source.storage.get_entry(SWORD)
	var retained: Dictionary = source.storage.get_entry(HELMET)
	# Deliberately insert right before left: serialization must use top-left row order.
	_check(source.place(source.drag_data("storage", retained.instance_id), Vector2i(2, 1)) and source.place(source.drag_data("storage", missing.instance_id), Vector2i.ZERO), "prepare a sparse, reverse-insertion layout")
	source.save_formation("跨盘阵", ICON)
	var saved: Dictionary = source.formations[0].duplicate(true)
	_check(saved.layout.placements[0].instance_id == missing.instance_id and saved.layout.placements[1].cell == [2, 1], "formation records follow top-left row order and preserve empty cells")
	_check(source.take_back(source.drag_data("board", missing.instance_id)), "return the sword before removing ownership")
	# Remove the original unit and grant a different sword of the same kind.
	source.storage.take_one(missing.instance_id)
	source._owned.erase(missing.instance_id)
	var replacement_id: String = missing.instance_id + ".replacement"
	source._owned[replacement_id] = missing.item_id
	source.storage.put(source._unit(replacement_id, missing.item_id))
	_check(source.apply_formation(saved.id).is_empty() and source.inventory.get_instances().size() == 1 and source.inventory.get_instance(retained.instance_id).cell == Vector2i(2, 1), "removed unit leaves its cells empty without compacting remaining items")
	_check(source.inventory.get_instance(missing.instance_id).is_empty() and not source.storage.get_entry(replacement_id).is_empty() and source.formations[0] == saved, "missing unit is neither recreated nor substituted and saved reference survives")
	_check(MapLoadoutStore.save(source, SAVE).is_empty(), "persist a formation with a missing owned unit")
	var reduced := _fresh()
	reduced._owned.erase(missing.instance_id)
	reduced._owned[replacement_id] = missing.item_id
	_check(MapLoadoutStore.load_into(reduced, SAVE).is_empty() and reduced.apply_formation(saved.id).is_empty() and reduced.formations[0] == saved, "restart accepts missing formation references and preserves their holes")
	# Deleted content definitions also need not be available just to keep a saved record.
	var obsolete := reduced.snapshot()
	obsolete.formations[0].layout.placements[0].item_id = "removed.item.sword"
	_check(reduced.restore(obsolete).is_empty() and reduced.apply_formation(saved.id).is_empty() and reduced.inventory.get_instances().size() == 1, "removed definition referenced only by a formation leaves a hole")
	var larger := _fresh("base.board.qinglan_2")
	var migrated := larger.snapshot()
	var old_record := saved.duplicate(true)
	old_record.layout.version = 1
	old_record.layout.board_id = "base.board.bag"
	migrated.formations = [old_record]
	_check(larger.restore(migrated).is_empty() and larger.formations[0].layout == saved.layout, "legacy board-bound formation migrates on a different board")
	_check(larger.apply_formation(saved.id).is_empty() and larger.inventory.grid_size == Vector2i(4, 4) and larger.inventory.get_instance(retained.instance_id).cell == Vector2i(2, 1) and larger.inventory.get_instance(missing.instance_id).cell == Vector2i.ZERO, "larger board keeps original top-left coordinates and does not stretch or repack")
	larger.place(larger.drag_data("board", retained.instance_id), Vector2i(3, 2))
	larger.save_formation("大盘阵", ICON, saved.id, true)
	var smaller := _fresh()
	var smaller_save := smaller.snapshot()
	smaller_save.formations = larger.formations.duplicate(true)
	_check(smaller.restore(smaller_save).is_empty(), "records outside current board bounds can still be retained")
	var unchanged := smaller.snapshot()
	_check(not smaller.apply_formation(saved.id).is_empty() and smaller.snapshot() == unchanged, "insufficient board space rejects application atomically without erasing record")
	var overlap := unchanged.duplicate(true)
	overlap.formations[0].layout.placements[1].cell = [0, 0]
	smaller.restore(overlap)
	unchanged = smaller.snapshot()
	_check(not smaller.apply_formation(saved.id).is_empty() and smaller.snapshot() == unchanged, "overlapping available items still reject application atomically")
	var duplicate := unchanged.duplicate(true)
	duplicate.formations[0].layout.placements.append(duplicate.formations[0].layout.placements[0].duplicate(true))
	_check(not smaller.restore(duplicate).is_empty() and smaller.snapshot() == unchanged, "duplicate recorded item identities remain invalid")

func _reject_file(state: MapLoadoutState, raw: Dictionary, expected_error: String, message: String, notifications: Array) -> void:
	var bytes := JSON.stringify(raw).to_utf8_buffer()
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	var before := state.snapshot()
	var revision := state.revision
	notifications.clear()
	var error := MapLoadoutStore.load_into(state, SAVE)
	_check(error.contains(expected_error) and state.snapshot() == before and state.revision == revision and notifications.is_empty() and FileAccess.get_file_as_bytes(SAVE) == bytes, "%s (returned %s)" % [message, error])

func _check_restore_boundaries() -> void:
	const PILL := "base.map_item.hemostatic_pill"
	const SPELL := "base.spell.fire_01"
	const TOWN := "base.warehouse.qingshizhen.home"
	const SECT := "base.warehouse.qinglanzong.home"
	var state := _fresh()
	var notifications := []
	state.changed.connect(func(): notifications.append("state"))
	state.knowledge.changed.connect(func(): notifications.append("learning"))
	state.formations_changed.connect(func(): notifications.append("formations"))
	var fixture := state.snapshot()
	fixture.owned_units = {"a": PILL, "b": PILL, "c": PILL, "s": SPELL, "s2": SPELL, "hat": "base.map_item.old_iron_helmet"}
	fixture.unit_enhancements = {}
	var p := {"item_id": PILL, "instance_id": "a", "unit_ids": ["a"], "cell": [0, 0]}
	var q := {"item_id": PILL, "instance_id": "b", "unit_ids": ["b"], "cell": [1, 0]}
	var hat := {"item_id": fixture.owned_units.hat, "instance_id": "hat", "cell": [1, 0]}
	var valid := fixture.duplicate(true)
	valid.warehouses = {TOWN: {"b": PILL}, SECT: {"c": PILL}}
	_check(state.restore(valid).is_empty() and state.warehouses == valid.warehouses and state.carried_owned().has("a") and not state.carried_owned().has("b"), "two warehouses may hold distinct units of the same item")
	for warehouses in [{TOWN: {"ghost": ""}}, {TOWN: {"b": PILL}, SECT: {"b": ""}}, {TOWN: {"b": PILL}, SECT: {"b": PILL}}, {TOWN: {"b": 7}}]:
		var bad := fixture.duplicate(true)
		bad.warehouses = warehouses
		_reject_file(state, bad, "仓库物品缺失或重复", "reject unknown, duplicate or mistyped warehouse unit", notifications)
	var preset := {"id": "preset", "name": "试阵", "icon": ICON, "layout": {"placements": [p, q]}}
	for ids in [[], [123], ["a", 123], ["b"], ["a", ""], ["a", "a"], ["a", "b"]]:
		var bad := fixture.duplicate(true)
		bad.formations = [preset.duplicate(true)]
		bad.formations[0].layout.placements[0].unit_ids = ids
		_reject_file(state, bad, "阵型叠内单位无效", "reject malformed formation identities " + str(ids), notifications)
	var reused := fixture.duplicate(true)
	reused.formations = [preset.duplicate(true)]
	reused.formations[0].layout.placements[0].unit_ids.append("missing")
	reused.formations[0].layout.placements[1].unit_ids.append("missing")
	_reject_file(state, reused, "阵型叠内单位无效", "reject one missing unit referenced twice as a non-head", notifications)
	var old_preset := fixture.duplicate(true)
	old_preset.formations = [preset.duplicate(true)]
	var old_entry: Dictionary = old_preset.formations[0].layout.placements[0]
	old_entry.instance_id = "missing"
	old_entry.erase("unit_ids")
	_check(state.restore(old_preset).is_empty() and state.formations[0].layout.placements[0].unit_ids == ["missing"], "legacy singleton formation can still reference a missing unit")
	var spell := {"instance_id": "s", "item_id": SPELL, "cell": [0, 1]}
	valid = fixture.duplicate(true)
	valid.placements = [spell.duplicate(true)]
	valid.content_grants[MapLoadoutState.TEST_SPELL_GRANT] = true
	_check(state.restore(valid).is_empty() and not state.inventory.get_instance("s").is_empty(), "incoming test grant permits unlearned test spell")
	valid.content_grants.erase(MapLoadoutState.TEST_SPELL_GRANT)
	_check(state.restore(valid).is_empty() and state.inventory.get_instances().is_empty() and state.snapshot().owned_units == fixture.owned_units, "ordinary slot after test slot returns its unlearned spell to the bag")
	var legacy := valid.duplicate(true)
	legacy.erase("is_test_save")
	legacy.content_grants[MapLoadoutState.TEST_SPELL_GRANT] = false
	_check(state.restore(legacy).is_empty() and not state.is_test_save and state.inventory.get_instance("s").is_empty(), "explicit false spell receipt grants no test access")
	legacy.content_grants["test.cultivation_books.20261019"] = true
	_check(state.restore(legacy).is_empty() and state.is_test_save and state.inventory.get_instance("s").is_empty(), "legacy book receipt identifies a test save without granting spell access")
	for key in [MapLoadoutState.TEST_SPELL_GRANT, "test.cultivation_books.20261019"]:
		for value in ["false", 1, null, {}]:
			var bad := legacy.duplicate(true)
			bad.content_grants[key] = value
			_reject_file(state, bad, "内容补发凭证无效", "invalid test receipt %s = %s" % [key, str(value)], notifications)
	for ids in [["s", "ghost"], ["s", "s"], ["s", "a"]]:
		var bad := valid.duplicate(true)
		bad.placements[0].unit_ids = ids
		_reject_file(state, bad, "行囊叠内单位缺失或重复", "validate missing, duplicate and wrong-kind IDs before returning unusable spell", notifications)
	var twice := valid.duplicate(true)
	twice.placements[0].unit_ids = ["s", "s2"]
	twice.placements.append({"instance_id": "s2", "item_id": SPELL, "cell": [1, 1]})
	_reject_file(state, twice, "行囊叠内单位缺失或重复", "returned units still reserve their IDs against later placements", notifications)
	valid = fixture.duplicate(true)
	valid.placements = [p, q]
	_check(state.restore(valid).is_empty() and state.inventory.get_instance("a").units.size() == 2 and state.snapshot().owned_units == fixture.owned_units, "valid separate legacy pill placements merge without losing units")
	for positions in [[p, hat, q], [p, q, hat], [p, p.merged({"instance_id": "b", "unit_ids": ["b"]}, true)], [p, q.merged({"cell": [3, 0]}, true)]]:
		var bad := fixture.duplicate(true)
		bad.placements = positions
		_reject_file(state, bad, "行囊存档物品越界或重叠", "merged pill footprint must be in bounds and disjoint regardless of record order", notifications)
	var oversized := fixture.duplicate(true)
	oversized.placements = [p.duplicate(true)]
	for n in 10:
		var id := "extra%d" % n
		oversized.owned_units[id] = PILL
		oversized.placements[0].unit_ids.append(id)
	_check(state.restore(oversized).is_empty() and state.inventory.get_instances().is_empty() and state.snapshot().owned_units == oversized.owned_units, "valid old oversized stack returns all eleven units")
	oversized.placements.append(q.merged({"instance_id": "extra0", "unit_ids": ["extra0"]}, true))
	_reject_file(state, oversized, "行囊叠内单位缺失或重复", "a migrated oversized stack cannot lend a unit ID to another placement", notifications)
