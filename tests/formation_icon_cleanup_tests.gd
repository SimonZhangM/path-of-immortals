extends SceneTree

const OUTPUT := "res://artifacts/formation-icon-cleanup-20261202/"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func settle() -> void:
	for frame in 6: await process_frame

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920,1080)
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"content loads without retired textures")
	var made := preload("res://scripts/entry/new_game_state.gd").create({"full_name":"陈予","surname":"陈","given_name":"予","gender":"male","root_selection":{"elements":["wood"]}},registry)
	check(made.error.is_empty(),"isolated state initializes")
	if not made.error.is_empty(): quit(1); return
	var state: MapLoadoutState = made.state
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/map_inventory.json"))
	for option: Dictionary in config.formation_icons:
		check(not FileAccess.file_exists(option.icon) and not FileAccess.file_exists(option.icon+".import"),"retired files absent: "+option.name)
		check(state.save_formation(option.name+"阵",option.icon).is_empty(),"legacy type still accepted: "+option.name)
	check(MapLoadoutStore.save(state,OUTPUT+"isolated-save.json").is_empty(),"six types save")
	var restored: MapLoadoutState = MapLoadoutStore.candidate(state).state
	var restore_error := MapLoadoutStore.load_into(restored,OUTPUT+"isolated-save.json")
	check(restore_error.is_empty(),"six types reload without old image files: "+restore_error)
	if not restore_error.is_empty(): quit(1); return
	check(restored.formations==state.formations,"saved names, types and layouts preserved")
	var catalog := MapInventoryCatalog.new()
	catalog.configure(config)
	catalog.replace_entries(restored.storage_records())
	var ui := MapInventoryScreen.new()
	ui.configure(catalog,config,restored.board,restored)
	root.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.show()
	await settle()
	check(ui.sidebar_formations.rows.get_child_count()==6,"six legacy records display")
	for index in config.formation_icons.size():
		var expected: String = config.formation_icons[index].sidebar_icon
		var art: TextureRect = ui.sidebar_formations.rows.get_child(index).find_child("SavedFormationIcon",true,false)
		check(art.texture is AtlasTexture and art.texture.atlas.resource_path==expected,"sidebar uses current art: "+str(index))
		var holder := Control.new()
		ui.add_child(holder)
		var card: Button = ui._formation_card(holder,"preview",config.formation_icons[index].icon)
		var old_art: TextureRect = card.find_child("FormationIcon",true,false)
		check(old_art!=null and old_art.texture.resource_path==expected,"legacy card resolves current art: "+str(index))
		holder.free()
	ui._open_formation_dialog()
	await settle()
	check(ui.is_formation_dialog_open() and ui.formation_icon_buttons.size()==5,"new dialog retains five current choices")
	var background: TextureRect = ui.formation_dialog.find_child("FormationDialogArtwork",true,false)
	check(background.texture.resource_path=="res://assets/UI-chuwudai-left-zhenxing.webp","current formation background retained")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUTPUT+"new-formation-1920x1080.png")
	ui.close_formation_dialog()
	ui._open_formation_dialog(restored.formations[1].id)
	await settle()
	check(ui.is_formation_dialog_open() and ui.formation_name_input.text==restored.formations[1].name and ui.formation_icon_buttons[1].button_pressed,"existing defense type opens correctly for configuration")
	ui.free()
	await settle()
	FileAccess.open(OUTPUT+"validation.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("FORMATION ICON CLEANUP: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
