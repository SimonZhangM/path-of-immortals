extends "res://tests/save_actions_tests.gd"
const CHARACTER := "base.map_shortcut.character"
const BAG := "base.map_shortcut.bag"

func key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=pressed
		root.push_input(event,true)
		await process_frame
	await settle()

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	directory="res://artifacts/character-shortcut-20261125/"
	DirAccess.make_dir_recursive_absolute(directory)
	Slots.auto_path=directory+"auto.json"
	Session.index_path=directory+"session.json"
	Session.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"background_mute":false})
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1920,1080)
	var map=load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path=""
	map.defer_map_music=true
	map.defer_location_save=true
	map.defer_optional_views=true
	root.add_child(map)
	current_scene=map
	await settle()
	map.set_process(false)
	map._location_active=true
	map.travel.paused=false
	map.loadout.map_shortcuts={}
	map.loadout.sync_map_shortcuts()
	map._sync_shortcut_visibility()
	check(map.startup_error.is_empty(),"map starts")
	check(CHARACTER in map.loadout.map_shortcuts.unlocked,"character always available")
	check(CHARACTER not in map.loadout.map_shortcuts.unread,"fresh baseline no false alert")
	map.loadout.map_shortcuts.unlocked.erase(CHARACTER)
	map.loadout.map_shortcuts.observed.erase("character")
	map.loadout.map_shortcuts.collapsed=true
	map.loadout.map_shortcuts.unread.append(BAG)
	map.loadout.sync_map_shortcuts()
	check(CHARACTER in map.loadout.map_shortcuts.unread,"existing ledger gains new entry alert")
	check(map.loadout.map_shortcuts.collapsed and BAG in map.loadout.map_shortcuts.unread,"migration preserves previous preference and unread")
	map.loadout.set_map_shortcuts_collapsed(false)
	map._sync_shortcut_visibility()
	await settle()
	var rail=map.shortcut_bar
	var button=rail.buttons[CHARACTER]
	check(button.art.resource_path=="res://assets/UI-map-icon-character.webp","user artwork loaded")
	check(button.art.get_image().has_mipmaps(),"character mipmaps imported")
	check(button._backdrop_rect!=null and rail.buttons[BAG]._backdrop_rect==null,"separate backdrop only for foreground artwork")
	await click(button)
	await settle()
	check(map.is_character_open(),"real mouse click opens character panel")
	check(not rail.is_visible_in_tree() and map.status_header.is_visible_in_tree(),"character hides rail and retains header")
	check(CHARACTER not in map.loadout.map_shortcuts.unread,"click marks character read")
	await key(KEY_ESCAPE)
	check(not map.is_character_open() and rail.is_visible_in_tree(),"escape closes and restores rail")
	map.loadout.map_shortcuts.unread.append(CHARACTER)
	await key(KEY_C)
	check(map.is_character_open() and CHARACTER not in map.loadout.map_shortcuts.unread,"C opens same panel and clears alert")
	await key(KEY_C)
	check(not map.is_character_open(),"C closes character panel")
	map.travel.paused=false
	await click(rail.toggle_button)
	await create_timer(0.3).timeout
	check(rail.collapsed and not button.visible,"collapse hides character")
	await click(rail.toggle_button)
	await create_timer(0.3).timeout
	check(not rail.collapsed and button.visible,"expand restores character")
	await click(map.status_header.settings_button)
	check(map.is_system_menu_open(),"system menu opens")
	map._open_shortcut("map_character")
	check(not map.is_character_open(),"modal blocks character entry")
	await key(KEY_ESCAPE)
	map.travel.paused=false
	# Visual fixture unlocks the established rail without changing gameplay progress.
	for entry in preload("res://scripts/map/map_shortcut_state.gd").config.entries:
		if entry.action!="map_breakthrough" and entry.id not in map.loadout.map_shortcuts.unlocked:
			map.loadout.map_shortcuts.unlocked.append(entry.id)
	rail.refresh(map.loadout.map_shortcuts)
	await capture("rail-1080p")
	rail._hovered=CHARACTER
	rail._show_hint()
	check(rail.tooltip.visible and rail.tooltip.title_label.text=="角色","character tooltip title")
	check(rail.tooltip.shortcut_label.text==preload("res://scripts/settings/settings_input.gd").action_label("map_character"),"tooltip uses configured shortcut")
	await capture("tooltip-1080p")
	rail.dismiss_hint()
	root.size=Vector2i(2560,1440)
	await capture("rail-2k")
	check(FileAccess.get_sha256("res://assets/UI-map-icon-character.webp")=="1178c47858926ea785d64b957d18ec25d3f51760ad04fa73a69a368f9b7de6f6","user source unchanged")
	Meta.stop()
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("CHARACTER_SHORTCUT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
