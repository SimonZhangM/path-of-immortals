extends "res://tests/fixtures/shop_test_base.gd"

const Memory := preload("res://scripts/map/map_technique_view_memory.gd")
const Session = MapLoadoutStore.GameSaveSession
const Slots = MapLoadoutStore.SaveSlots
const Files = preload("res://scripts/entry/save_file.gd")
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
const FIRST := "base.cultivation_book.metal_01"
const EXTRA := "base.cultivation_book.water_02"
const BOOK := "base.cultivation_book.wood_03"

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)
	await settle()

func create_map(path: String, lazy := false):
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = path
	map.defer_optional_views = lazy
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	return map

func selected_visible(screen) -> bool:
	var selected: Array = screen.book_cards.filter(func(card): return card.visible and card.button_pressed)
	return selected.size() == 1 and selected[0].book_id == BOOK

func run() -> void:
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	create_timer(55).timeout.connect(func(): quit(2))
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"quick_save":true, "background_pause":false})
	Session.clear_selection()
	var folder := "user://technique-memory-%d" % Time.get_ticks_usec()
	if DirAccess.make_dir_absolute(ProjectSettings.globalize_path(folder)) != OK: quit(1); return
	Slots.auto_path = folder.path_join("inventory_loadout.json")
	Session.index_path = folder.path_join("last_game_session.json")
	var path := folder.path_join("manual.json")
	var map = create_map(path)
	await settle()
	check(map.startup_error.is_empty(), "isolated map starts")
	if not map.startup_error.is_empty(): quit(1); return
	var library: CultivationLibrary = map.loadout.registry.library
	check(Memory.read_book(path, library).is_empty(), "missing preference safely uses existing default")
	check(Memory.save_book("", library, BOOK) == OK and Memory.read_book("", library).is_empty(), "save-disabled previews never persist UI preferences")
	var state: MapLoadoutState = map.loadout
	var raw := state.snapshot()
	raw.learning = CultivationKnowledge.new().snapshot()
	raw.growth = CultivationGrowth.initial(1)
	raw.growth.experience = 600
	raw.owned_units["admit.extra"] = EXTRA
	for flags in 4:
		raw.is_test_save = flags >= 2
		raw.test_preview_all_techniques = (flags % 2 == 1)
		check(state.restore(JSON.parse_string(JSON.stringify(raw))).is_empty(), "round trip preview flags")
		await key(KEY_G)
		check(map.is_technique_open() == (flags == 3), "zero admission requires both preview flags")
		if map.is_technique_open():
			var preview = map.technique_screen
			check(preview.book_cards.size()==35 and preview.primary_button.disabled, "all books preview without primary access")
			check(preview.book_cards.all(func(c): return c.status.text=="未领悟" and not c.primary_tag.visible), "preview respects actual knowledge")
			await key(KEY_G)
	raw.is_test_save = false
	raw.erase("test_preview_all_techniques")
	check(state.restore(raw).is_empty() and state.knowledge.admit(library,FIRST) and state.knowledge.admit(library,BOOK), "ordinary two-book save")
	state.sync_map_shortcuts()
	state.mark_map_shortcut_read("map_inventory") # The extra book lights the bag independently of viewing.
	await key(KEY_G)
	var screen = map.technique_screen
	check(map.is_technique_open() and screen.selected_book_id == FIRST and screen.book_cards.size()==2, "first admitted book selected")
	if screen == null or not map.is_technique_open() or screen.book_cards.size()!=2: quit(1); return
	var before: Dictionary = map.loadout.snapshot().duplicate(true)
	await click(screen.category_buttons[1])
	var cards: Array = screen.book_cards.filter(func(item): return item.book_id == BOOK)
	check(cards.size()==1, "target present exactly once")
	if cards.size()!=1: quit(1); return
	await click(cards[0])
	check(screen.selected_book_id == BOOK and selected_visible(screen), "real book click selects target")
	check(Memory.read_book(path, library) == BOOK, "click immediately persists validated book ID")
	await click(screen.category_buttons[0])
	check(screen.selected_book_id == BOOK and Memory.read_book(path, library) == BOOK, "category browsing does not replace remembered book")
	await key(KEY_G)
	await key(KEY_G)
	check(map.is_technique_open() and screen.selected_element_id == "base.element.wood" and selected_visible(screen), "G reopen restores book and matching element")
	check(screen.overview.selected_book_id == BOOK and screen.overview.visible, "reopen displays the last book overview")
	await click(screen.category_buttons[0])
	await key(KEY_I)
	check(map.is_inventory_open(), "direct switch to inventory succeeds")
	await key(KEY_G)
	check(map.is_technique_open() and selected_visible(screen), "inventory-to-technique switch also reveals remembered book")
	check(map.loadout.snapshot() == before, "view preference never mutates gameplay snapshot")
	map.queue_free()
	await settle()
	# Both actual snapshot types and the eager scene must adopt a working path.
	MapLoadoutStore.SaveMetadata.stop()
	var saved := Files.read(path)
	saved.save_info.save_kind = "manual"
	check(Files.write(path, saved)==OK and Session.begin_resume(path), "load visible manual slot")
	saved.save_info.save_kind = "auto"
	check(Files.write(Slots.auto_path, saved)==OK, "seed independent automatic slot")
	map = create_map(path)
	await settle()
	check(map.startup_error.is_empty(), "fresh map instance loads isolated save")
	await key(KEY_G)
	screen = map.technique_screen
	check(screen.selected_book_id == BOOK and selected_visible(screen), "fresh instance restores persisted book and element")
	check(screen.overview.selected_book_id == BOOK and screen.overview.visible, "fresh instance restores matching overview")
	check(Memory.read_book(path + ".different-slot", library).is_empty(), "separate save paths do not share view preference")
	check(Memory.save_book(path, library, "base.cultivation_book.missing") == ERR_INVALID_PARAMETER and Memory.read_book(path, library) == BOOK, "invalid ID cannot replace valid preference")
	check(screen.save_path == Slots.working_path() and screen.save_path == map.inventory_save_path, "eager page binds adopted working file")
	var original := FileAccess.get_sha256(path)
	await check_book_commits(map)
	check(original == FileAccess.get_sha256(path), "gameplay never overwrites manual slot")
	map.queue_free()
	await settle()
	check(Memory.save_book(Slots.working_path(), library, BOOK)==OK, "legacy shared preference exists")
	var quick := Slots.quick_path()
	check(Session.begin_resume(quick), "load the quick slot")
	map = create_map(quick,true)
	await settle()
	await key(KEY_G)
	screen = map.technique_screen
	check(map.is_technique_open() and screen.save_path == Slots.working_path(), "lazy page targets working file")
	if not map.is_technique_open(): quit(1); return
	check(screen.selected_book_id==FIRST and Memory.read_book(quick,library).is_empty(), "fresh quick slot ignores legacy shared preference")
	screen.focus_book(EXTRA)
	check(Memory.read_book(quick,library)==EXTRA and Memory.read_book(path,library)==BOOK, "quick selection isolated from manual")
	map.queue_free()
	await settle()
	check(Memory.preference_path(Slots.working_path())==quick, "working path on next map retains original slot")
	map = create_map(Slots.working_path(),true)
	await settle()
	await key(KEY_G)
	check(map.is_technique_open() and map.technique_screen.selected_book_id==EXTRA, "next map restores quick slot selection")
	map.queue_free()
	await settle()
	MapLoadoutStore.SaveMetadata.stop()
	for slot in [Slots.auto_path, quick]:
		check(Session.begin_resume(slot) and MapLoadoutStore.load_into(state,slot).is_empty(), "restore saved slot data")
		var adopted := MapLoadoutStore.adopt_session(state,slot)
		var source := Memory.preference_path(adopted.path)
		check(adopted.error.is_empty() and source==slot, "session derives preference from active slot")
		if Slots.is_auto(slot):
			check(Memory.read_book(source,library).is_empty() and Memory.save_book(source,library,BOOK)==OK, "independent automatic slot")
		else:
			check(Memory.read_book(source,library)==EXTRA, "quick preference survives switching to another slot and back")
	Session.clear_selection()
	check(Memory.preference_path(Slots.working_path()).is_empty(), "no stale slot after leaving play")
	var stale := ConfigFile.new()
	stale.set_value("technique", "last_book_id", "base.cultivation_book.removed")
	check(stale.save(path + Memory.SUFFIX) == OK, "write isolated stale-content fixture")
	check(Memory.read_book(path, library).is_empty(), "removed book safely falls back")
	stale.set_value("technique", "last_book_id", 123)
	stale.save(path + Memory.SUFFIX)
	check(Memory.read_book(path, library).is_empty(), "malformed preference type safely falls back")
	# Delete only this test's unique fixtures; no real user files are touched.
	for file in [path, Slots.auto_path, Slots.quick_path(), Slots.working_path(), Session.index_path]:
		for suffix in ["", ".bak", ".tmp", Memory.SUFFIX]:
			if FileAccess.file_exists(file + suffix):
				check(DirAccess.remove_absolute(ProjectSettings.globalize_path(file + suffix)) == OK, "remove isolated fixture " + suffix)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("TECHNIQUE VIEW MEMORY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check_book_commits(map) -> void:
	var state: MapLoadoutState = map.loadout
	var screen = map.technique_screen
	var working := Slots.working_path()
	var quick := Slots.quick_path()
	var before := FileAccess.get_sha256(working)
	var blocker := ProjectSettings.globalize_path(working+".tmp")
	check(DirAccess.make_dir_absolute(blocker)==OK, "block working write")
	await click(screen.primary_button)
	check(state.knowledge.primary_book_id.is_empty() and not screen.primary_hint.text.is_empty(), "failed primary stays retryable")
	check(not FileAccess.file_exists(quick) and Checkpoints.pending_quick.is_empty() and FileAccess.get_sha256(working)==before, "failed transaction cannot checkpoint")
	check(DirAccess.remove_absolute(blocker)==OK, "release working write")
	await click(screen.primary_button)
	var book_save := Files.read(quick)
	check(book_save.get("learning",{}).get("primary_book_id","")==BOOK and book_save.save_info.checkpoint_reason=="primary_book", "new primary checkpoint")
	check(map._saved_loadout_revision==state.revision and map._save_loadout().is_empty() and FileAccess.get_sha256(working+".bak")==before, "no duplicate write over backup")
	var first_hash := FileAccess.get_sha256(quick)
	screen.focus_book(FIRST)
	await click(screen.primary_button)
	check(Files.read(quick).learning.primary_book_id==FIRST and FileAccess.get_sha256(quick+".bak")==first_hash, "switch checkpoint")
	await click(screen.primary_button)
	check(Files.read(quick).learning.primary_book_id.is_empty(), "cancel checkpoint")
	var last_hash := FileAccess.get_sha256(quick)
	state.revision += 1
	check(MapLoadoutStore.set_primary_book(state,"",working).is_empty() and state.revision != map._saved_loadout_revision and FileAccess.get_sha256(quick)==last_hash, "no-op cannot clear unrelated dirt or checkpoint")
	await key(KEY_I)
	var bag = map.inventory_screen
	bag._open_admission(EXTRA)
	await settle()
	var quick_blocker := ProjectSettings.globalize_path(quick+".tmp")
	check(DirAccess.make_dir_absolute(quick_blocker)==OK, "block only the quick snapshot")
	var families := UiFonts.kaiti().font_names.duplicate()
	await click(bag.admission_dialog.panel.action)
	check(UiFonts.kaiti().font_names == families, "admission feedback leaves the shared font intact")
	check(state.knowledge.is_admitted(EXTRA) and state.growth.experience==400 and not bag.is_admission_open(), "admit once despite quick failure")
	check(map._saved_loadout_revision==state.revision and Files.read(working).growth.experience==400, "admission acknowledged on working file")
	check(FileAccess.get_sha256(quick)==last_hash and not Checkpoints.pending_quick.is_empty(), "previous checkpoint retained while queued")
	check(DirAccess.remove_absolute(quick_blocker)==OK and Checkpoints.flush_pending(working), "retry committed checkpoint")
	var admission := Files.read(quick)
	check(admission.save_info.checkpoint_reason=="book_admission" and admission.growth.experience==400 and admission.learning.learned[EXTRA].admitted, "retry does not charge twice")
	last_hash = FileAccess.get_sha256(quick)
	check(not MapLoadoutStore.admit_book(state,EXTRA,working).is_empty() and FileAccess.get_sha256(quick)==last_hash, "duplicate admission does not checkpoint")
	root.get_node("GameSettings").apply_values({"quick_save":false})
	await key(KEY_G)
	screen.focus_book(BOOK)
	await click(screen.primary_button)
	check(Files.read(working).learning.primary_book_id==BOOK and FileAccess.get_sha256(quick)==last_hash and Checkpoints.pending_quick.is_empty(), "disabled checkpoints leave quick file alone")
	root.get_node("GameSettings").apply_values({"quick_save":true})
	var committed_stones := state.spirit_stones
	state.changed.connect(func():
		state.spirit_stones += 1
		state.revision += 1, CONNECT_ONE_SHOT)
	check(MapLoadoutStore.set_primary_book(state, FIRST, working).is_empty(), "change primary before a listener adds a later edit")
	check(state.spirit_stones==committed_stones+1 and state.revision!=map._saved_loadout_revision, "later edit remains dirty")
	check(Files.read(working).spirit_stones==committed_stones and Files.read(quick).spirit_stones==committed_stones, "snapshot excludes listener edit")
	check(map._save_loadout().is_empty() and Files.read(working).spirit_stones==committed_stones+1, "later edit saved independently")
