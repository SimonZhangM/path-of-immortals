extends "res://tests/single_task_tracking_tests.gd"
const Checkpoints = preload("res://scripts/entry/save_checkpoints.gd")
const Session = preload("res://scripts/entry/game_save_session.gd")
var notifications: Array[String] = []

func on_snapshot_written(path: String, _value: Dictionary) -> void:
	notifications.append(path)

func run() -> void:
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"quick_save": true})
	var directory := "user://arrival-commit-%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	Session.Slots.auto_path = directory + "auto.json"
	Session.index_path = directory + "index.json"
	var work := Session.Slots.working_path()
	var quick := Session.Slots.quick_path()
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "load content")
	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	var state: MapLoadoutState = made.state
	check(made.error.is_empty() and MapLoadoutStore.load_into(state, "").is_empty(), "create source")
	for path: String in [work, quick]:
		for amount in [17, 23]:
			state.spirit_stones = amount
			check(Session.Files.write(path, state.snapshot()) == OK, "seed primary and backup")
	state.spirit_stones = 42
	Checkpoints.pending_quick = {"prior": true}
	Checkpoints.pending_source = work
	Session.Files.SnapshotObserver.receiver = weakref(self)
	var hashes := {}
	for path: String in [work, work + ".bak", quick, quick + ".bak"]:
		hashes[path] = FileAccess.get_sha256(path)
	for block: String in [work + ".tmp", quick + ".tmp", work + ".bak", quick + ".bak", quick]:
		if hashes.has(block):
			check(DirAccess.rename_absolute(block, block + ".fixture") == OK, "reserve fixture " + block)
		check(DirAccess.make_dir_absolute(block) == OK, "block " + block)
		check(not Checkpoints.commit_arrival(state, work).is_empty(), "commit fails for " + block)
		check(DirAccess.remove_absolute(block) == OK, "remove blocker " + block)
		if hashes.has(block):
			check(DirAccess.rename_absolute(block + ".fixture", block) == OK, "restore fixture " + block)
		for path: String in hashes:
			check(FileAccess.get_sha256(path) == hashes[path], "preserve " + path + " on " + block)
		check(notifications.is_empty() and not FileAccess.file_exists(Session.index_path), "no premature preview or resume index")
		check(Checkpoints.pending_quick == {"prior": true} and Checkpoints.pending_source == work, "old pending quick survives failure")
	check(Checkpoints.commit_arrival(state, work).is_empty(), "retry both saves")
	var arrived_work := Session.Files.read(work)
	var arrived_quick := Session.Files.read(quick)
	check(arrived_work.save_info.save_kind == "session" and arrived_quick.save_info.checkpoint_reason == "map_arrival", "correct metadata")
	arrived_work.erase("save_info")
	arrived_quick.erase("save_info")
	check(arrived_work == arrived_quick and arrived_work.spirit_stones == 42, "two files contain identical gameplay state")
	check(FileAccess.get_sha256(work + ".bak") == hashes[work] and FileAccess.get_sha256(quick + ".bak") == hashes[quick], "rotate each original primary once")
	check(notifications == [quick] and Session.resume_path(Session.Slots.auto_path) == quick and Checkpoints.pending_quick.is_empty(), "publish only committed quick")
	root.get_node("GameSettings").apply_values({"quick_save": false})
	state.spirit_stones = 51
	var quick_hash := FileAccess.get_sha256(quick)
	var backup_hash := FileAccess.get_sha256(quick + ".bak")
	check(Checkpoints.commit_arrival(state, work).is_empty() and Session.Files.read(work).spirit_stones == 51, "disabled quick still commits work")
	root.get_node("GameSettings").apply_values({"quick_save": true})
	var custom := directory + "custom.json"
	check(Checkpoints.commit_arrival(state, custom).is_empty() and Session.Files.read(custom).spirit_stones == 51, "standalone save uses its own path")
	check(Checkpoints.commit_arrival(state, "").is_empty(), "memory-only map accepts arrival")
	check(not Checkpoints.commit_arrival(state, quick).is_empty(), "visible slot cannot be used as working file")
	check(FileAccess.get_sha256(quick) == quick_hash and FileAccess.get_sha256(quick + ".bak") == backup_hash and notifications == [quick], "disabled and standalone paths leave both quick files untouched")
	print("MAP ARRIVAL COMMIT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
