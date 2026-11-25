extends SceneTree
## Explicit content audit: actual image/mipmap inspection is not a game-start task.
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var registry := ContentRegistry.new()
	if not registry.load_base_content():
		push_error("Content: " + "; ".join(registry.errors)); quit(1); return
	var created := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	if not created.error.is_empty(): push_error(created.error); quit(1); return
	var catalog := MapInventoryCatalog.new()
	catalog.configure(JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json")))
	var paths := {}
	var count := 0
	for record: Dictionary in created.state.records.values():
		var path: String=record.get("icon","")
		if path.is_empty() or paths.has(path): continue
		paths[path]=true
		var error := catalog.replace_entries([record],true)
		if not error.is_empty():
			push_error("%s (%s): %s" % [record.id,path,error]); quit(1); return
		count+=1
	print("INVENTORY_ART: %d distinct textures validated; %d records; no saves read or written." % [count,created.state.records.size()])
	quit()
