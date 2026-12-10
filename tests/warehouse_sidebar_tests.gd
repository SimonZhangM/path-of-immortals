extends "res://tests/warehouse_inventory_tests.gd"

const SECT := "base.warehouse.qinglanzong.home"

func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(2560,1440)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(),"map startup")
	var state: MapLoadoutState = map.loadout
	if DisplayServer.get_name() == "headless": set_warehouse_fixture(state, 10)
	var baseline := state.snapshot()
	var item := FIRE_SAND
	var other := SWORD
	if DisplayServer.get_name() == "headless": model_checks(state,item,other,baseline)
	check(state.restore(baseline).is_empty(),"reset isolated fixture")
	var ui: MapInventoryScreen = map.inventory_screen
	ui.set_warehouse(WAREHOUSE)
	ui.show()
	map.status_header.map_title.hide()
	await settle()
	var sidebar = ui.warehouse_sidebar
	var pane := ui.warehouse_pane
	var journal = map.warehouse_transfers
	var actions = ui.warehouse_actions
	check(sidebar.visible and sidebar.maximum == 0 and not sidebar.amount.editable,"empty selection disables quantity")
	check(sidebar.history_rows.get_child(0).text == "无历史记录","empty history")
	if DisplayServer.get_name() == "headless":
		ui.catalog.set_filter("search","火砂")
		await settle()
		await click(find_card(ui,item).get_global_rect().get_center())
		check(sidebar.maximum == 10 and sidebar.quantity == 1,"selected source count and default one")
		check(sidebar.item_name.text == "火砂" and sidebar.category.text == ui.catalog.category_names[state.records[item].category],"selected actual name and major category")
		check((sidebar.direction.texture as AtlasTexture).atlas.resource_path.ends_with("jiantou2.webp"),"deposit arrow points toward fixed warehouse")
		await click(sidebar.plus_button.get_global_rect().get_center())
		check(sidebar.quantity == 2,"plus increments")
		await click(sidebar.minus_button.get_global_rect().get_center())
		check(sidebar.quantity == 1,"minus decrements")
		sidebar.amount.text = "999"
		sidebar.amount.text_changed.emit("999")
		check(sidebar.quantity == 10 and sidebar.plus_button.disabled,"input clamps to source max")
		sidebar.amount.text = "-8"
		sidebar.amount.text_changed.emit("-8")
		check(sidebar.quantity == 1 and sidebar.minus_button.disabled,"input clamps min")
		sidebar.amount.text_changed.emit("not a number")
		check(sidebar.amount.text == "1","invalid input restores safe count")
		var before_transfer := state.snapshot()
		sidebar.set_quantity(3)
		await click(actions.deposit_button.get_global_rect().get_center())
		check(_count(state,item,true) == 3 and _count(state,item,false) == 7,"selected action deposits requested count")
		check(journal.history.size() == 1,"successful UI action journals once")
		await click(find_card(pane,item).get_global_rect().get_center())
		check(sidebar.maximum == 3 and sidebar.owned.text == "当前拥有：3","withdraw max reads warehouse, not bag")
		check(not find_card(ui,item).selected,"only one selected across both panes")
		check((sidebar.direction.texture as AtlasTexture).atlas.resource_path.ends_with("jiantou1.webp"),"withdraw direction")
		check(sidebar.status.text == "储物袋空间充足" and sidebar.capacity_text.text == "转移后：%d/%d" % [state.storage_used_slots(), state.storage_capacity_limit()],"preview uses the current bag limit and adds no slot for the existing stack")
		await click(actions.withdraw_button.get_global_rect().get_center())
		check(_count(state,item,true)==2 and _count(state,item,false)==8,"withdraw default one")
		check(journal.history.size()==2,"two history rows")
		var newest_id: int = journal.history[0].operation_id
		var older_id: int = journal.history[1].operation_id
		var older_button: Button = sidebar.find_child("Undo_%d" % older_id,true,false)
		check(older_button.disabled and not older_button.tooltip_text.is_empty(),"dependent older action explains why undo is unavailable")
		await click(sidebar.find_child("Undo_%d" % newest_id,true,false).get_global_rect().get_center())
		check(journal.history.size()==1 and _count(state,item,true)==3,"undo button restores own receipt")
		check(not sidebar.find_child("Undo_%d" % older_id,true,false).disabled,"previous receipt becomes available again")
		await click(sidebar.find_child("Undo_%d" % older_id,true,false).get_global_rect().get_center())
		check(journal.history.is_empty() and state.snapshot() == before_transfer,"second undo restores the snapshot from before the first UI transfer")
		# Existing shortcuts retain whole-stack behavior, and now also journal it.
		await click(find_card(ui,item).get_global_rect().get_center(),MOUSE_BUTTON_RIGHT)
		check(_count(state,item,true)==10 and journal.history[0].units.size()==10,"right click remains whole stack")
		map._close_home_warehouse()
		check(journal.history.is_empty() and not sidebar.visible,"leaving warehouse clears visit history")
		await check_warehouse_selection(map, baseline)
		check_enhanced_receipts(state, baseline)
	else:
		var preview_item := item
		for record: Dictionary in state.storage_records():
			if record.name == "培元丹": preview_item = record.id
		check(journal.transfer(state,WAREHOUSE,preview_item,false,"",false,1).is_empty(),"preview first receipt")
		check(journal.transfer(state,WAREHOUSE,other,false,"",false,1).is_empty(),"preview independent second receipt")
		await settle()
		ItemTooltipHost.for_control(ui).select_card(find_card(pane,preview_item))
		ui._refresh_warehouse_actions()
		await settle()
		check(ui.sidebar.get_global_rect().encloses(sidebar.get_global_rect()),"sidebar fits existing panel")
		check(sidebar.history_rows.get_child_count()==2,"two visible history rows")
		var selected_group: Control = sidebar.find_child("SelectedItemGroup",true,false)
		var selected_center: Control = sidebar.find_child("SelectedItemCenter",true,false)
		check(selected_group.get_global_rect().get_center().distance_to(selected_center.get_global_rect().get_center())<1,"fixed four-character group centered within pixel rounding")
		var artwork_rect: Rect2 = sidebar.selected_art.get_child(0).get_global_rect()
		var details_rect: Rect2 = sidebar.find_child("SelectedItemDetails",true,false).get_global_rect()
		check(artwork_rect.merge(details_rect).get_center().distance_to(selected_center.get_global_rect().get_center())<1.5,"visible image/name/tags centered as one group")
		var first_line: Rect2 = sidebar.status.get_parent().get_global_rect()
		var second_line: Rect2 = sidebar.capacity_text.get_global_rect()
		var third_line: Rect2 = sidebar.hint.get_global_rect()
		check(is_equal_approx(first_line.size.y,second_line.size.y) and is_equal_approx(second_line.size.y,third_line.size.y),"preview three equal text rows")
		check(absf((second_line.position.y-first_line.end.y)-(third_line.position.y-second_line.end.y))<0.1,"preview text row gaps equal")
		check(sidebar.item_name.get_theme_font("font")==ItemTooltip.summary_title_font(),"item title shares tooltip bold font")
		check(sidebar.item_name.get_theme_color("font_color")==ItemTooltip.ITEM_TITLE_COLOR,"item title shares tooltip color")
		var tooltip := ItemTooltip.new()
		tooltip.configure(state.registry.get_item(preview_item))
		var tooltip_title: Label = tooltip.find_child("ItemTitle",true,false)
		check(tooltip_title.get_theme_font("font")==sidebar.item_name.get_theme_font("font") and tooltip_title.get_theme_color("font_color")==sidebar.item_name.get_theme_color("font_color"),"actual tooltip and sidebar share title style")
		check(tooltip_title.get_theme_font_size("font_size")==40,"tooltip original native title size unchanged")
		tooltip.free()
		check(sidebar.owned.get_theme_font("font")==ItemTooltip.summary_body_font(),"sidebar prose uses tooltip sans body font")
		var reference_chip := ItemTooltip.chip("丹药",ItemTooltip.CLASSIFICATION_COLOR)
		var reference_style := reference_chip.get_theme_stylebox("normal") as StyleBoxFlat
		for tag: Label in [sidebar.category,sidebar.quality]:
			check(tag.get_theme_font_size("font_size")==13,"sidebar tags reduced from 15 to 13")
			var tag_style := tag.get_theme_stylebox("normal") as StyleBoxFlat
			check(tag.get_theme_font("font")==ItemTooltip.summary_body_font(),"tag font matches tooltip")
			check(tag_style.bg_color==reference_style.bg_color and tag_style.border_color==reference_style.border_color and tag_style.corner_radius_top_left==reference_style.corner_radius_top_left,"tag fill/border/radius match tooltip")
		reference_chip.free()
		var frames := sidebar.find_children("PreviewIconFrame","PanelContainer",true,false)
		check(frames.size()==2,"two preview icon gold frames")
		var bag_caption: Label = sidebar.find_child("PreviewBagCaption",true,false)
		check(bag_caption.size.x>=bag_caption.get_theme_font("font").get_string_size(bag_caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,bag_caption.get_theme_font_size("font_size")).x,"bag caption fully fits below icon")
		for frame: PanelContainer in frames:
			var frame_style := frame.get_theme_stylebox("panel") as StyleBoxFlat
			check(frame_style.border_width_left==1 and frame_style.border_color==Color("9a814c"),"preview icon thin gold border")
		check(sidebar.selected_art.find_child("QualityBackground",true,false).texture.resource_path==MapItemQuality.background_path(state.records[preview_item].quality),"selected thumbnail uses actual quality texture")
		for group in sidebar.get_children():
			if group is VBoxContainer:
				var heading: Label = group.get_child(0).get_child(1)
				check(heading.size.x >= 80,"heading has visible text width: " + heading.text)
				check(heading.get_theme_font("font")==ItemTooltip.summary_title_font(),"section heading bold font")
				var box := group.get_child(1).get_theme_stylebox("panel") as StyleBoxFlat
				check(box.bg_color.a>0.94 and box.border_width_left==1,"dark near-opaque panel retains thin border")
		for row in sidebar.history_rows.get_children():
			for child in row.get_children():
				if child is Label:
					check(child.size.y >= 30 and child.size.x >= 70,"history direction has visible area")
		for asset in ["alert","cangchucaozuo","cebian1","cebian2","jiantou","jiantou1","jiantou2"]:
			check(load("res://assets/UI-title-cangku-%s.webp" % asset).get_image().has_mipmaps(),"sidebar mipmap: "+asset)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/warehouse-sidebar.png")
	map.queue_free()
	await settle()
	print("WAREHOUSE SIDEBAR: ",checks," checks, ",failures," failures; isolated save, Render has no mouse")
	quit(1 if failures else 0)

func _count(state: MapLoadoutState, item: String, warehouse: bool) -> int:
	for record: Dictionary in (state.warehouse_records(WAREHOUSE) if warehouse else state.storage_records()):
		if record.id == item: return int(record.quantity)
	return 0

func select_bag_card(ui: MapInventoryScreen, item_id: String) -> void:
	ui.catalog.set_filter("search", ui.loadout.records[item_id].name)
	await settle()
	var card := find_card(ui, item_id)
	check(card != null, "selected definition has a bag card: " + item_id)
	if card != null: await click(card.get_global_rect().get_center())

func check_warehouse_selection(map: Node, baseline: Dictionary) -> void:
	var state: MapLoadoutState = map.loadout
	check(state.restore(baseline).is_empty(), "reset two-warehouse UI fixture")
	var ui: MapInventoryScreen = map.inventory_screen
	ui.set_warehouse(WAREHOUSE)
	ui.show()
	var sidebar = ui.warehouse_sidebar
	var actions = ui.warehouse_actions
	for id: String in [BAG, LETTER]:
		await select_bag_card(ui, id)
		check(sidebar.status.text == "不可存入" and sidebar.hint.text.contains("阵盘" if id == BAG else "关键物品") and sidebar.capacity_text.text == "当前：0/100", "protected card explains its restriction in an empty warehouse")
		check(actions.deposit_button.disabled and not sidebar.amount.editable, "protected card disables single deposit and quantity")
	var full := baseline.duplicate(true)
	var units := {}
	for id: String in state.records:
		if id in [SWORD, BAG, LETTER] or state.is_key_item(id): continue
		units["town." + id] = id
		if units.size() == 100: break
	full.owned_units.merge(units)
	full.warehouses = {WAREHOUSE: units, SECT: {"sect.sword": SWORD}}
	full.owned_units["sect.sword"] = SWORD
	check(state.restore(full).is_empty(), "town full, sect one kind")
	await select_bag_card(ui, SWORD)
	check(actions.deposit_button.disabled and not sidebar.amount.editable and sidebar.status.text == "仓库空间不足" and sidebar.capacity_text.text == "转移后：101/100", "full town warehouse disables a new kind")
	var before := state.snapshot()
	await click(actions.deposit_button.get_global_rect().get_center())
	check(state.snapshot() == before and map.warehouse_transfers.history.is_empty() and map.find_children("*","AcceptDialog",false,false).all(func(d): return not d.visible), "disabled button submits no command or error dialog")
	var town_unit: String = units.keys()[0]
	var drag := ui.warehouse_pane._warehouse_drag(town_unit)
	check(ui._can_transfer(drag), "current visit accepts its own warehouse-to-bag drag")
	map._close_home_warehouse()
	ui.set_warehouse(SECT)
	ui.show()
	await settle()
	check(ui.warehouse_pane.storage_capacity.text == "1/100" and ui.warehouse_pane.grid.get_child_count() == 1, "reused pane displays only the sect inventory")
	check(not ui._can_transfer(drag), "the previous visit's drag cannot be used in the sect warehouse")
	var current := ui.warehouse_pane._warehouse_drag("sect.sword")
	check(ui._can_transfer(current), "bag accepts a current sect withdrawal")
	current.warehouse_id = WAREHOUSE
	check(not ui._can_transfer(current), "changing only the warehouse ID blocks a current-revision drag")
	await select_bag_card(ui, SWORD)
	check(not actions.deposit_button.disabled and sidebar.maximum == 1 and sidebar.capacity_text.text == "转移后：1/100", "same sword selectable in the other warehouse")
	await click(actions.deposit_button.get_global_rect().get_center())
	check(state.warehouses[SECT].has("sword") and state.warehouses[WAREHOUSE] == units and map.warehouse_transfers.history.size() == 1, "only the sect ledger and current visit receipt change")
	map._close_home_warehouse()
	ui.set_warehouse(WAREHOUSE)
	ui.show()
	await settle()
	check(ui.warehouse_pane.storage_capacity.text == "100/100" and map.warehouse_transfers.history.is_empty(), "returning to town restores its count with empty visit history")
	var legacy := baseline.duplicate(true)
	legacy.bag_capacity = 1
	legacy.warehouses = {WAREHOUSE: {"key.letter": LETTER, "extra.sand": FIRE_SAND}}
	legacy.owned_units["extra.sand"] = FIRE_SAND
	check(state.restore(legacy).is_empty() and state.storage_over_capacity(), "legacy overfull bag with a letter and matching sand in the warehouse")
	await settle()
	await click(find_card(ui.warehouse_pane, LETTER).get_global_rect().get_center())
	check(not actions.withdraw_button.disabled and sidebar.status.text == "免占储物袋容量" and sidebar.hint.text.contains("超额"), "old warehouse key can be withdrawn into an overfull bag without consuming capacity")
	await click(find_card(ui.warehouse_pane, FIRE_SAND).get_global_rect().get_center())
	check(not actions.withdraw_button.disabled and sidebar.status.text == "可取回，储物袋超额", "ordinary matching sand can still merge into an overfull bag")
	map._close_home_warehouse()

func check_enhanced_receipts(state: MapLoadoutState, baseline: Dictionary) -> void:
	var raw := baseline.duplicate(true)
	raw.owned_units = {"plain": SWORD, "plus.a": SWORD, "plus.b": SWORD, "stored.plain": SWORD, "stored.plus": SWORD, "active.board": BAG}
	raw.unit_enhancements = {"plus.a": 1, "plus.b": 1, "stored.plus": 1}
	raw.warehouses = {WAREHOUSE: {"stored.plain": SWORD, "stored.plus": SWORD}}
	check(state.restore(raw).is_empty(), "both sides hold base and enhanced swords")
	var journal = Transfer.new()
	var path := "user://warehouse-enhancements.json"
	check(Transfer.preview(state,WAREHOUSE,"plus.a",false).available == 2 and Transfer.preview(state,WAREHOUSE,"stored.plus",true).available == 1, "preview counts only the selected stage on each side")
	check(journal.transfer(state,WAREHOUSE,"plus.a",false,path,false,1).is_empty(), "deposit exactly one enhanced unit")
	var first: Dictionary = journal.history[0].duplicate(true)
	check(first.units.size() == 1 and raw.unit_enhancements.get(first.units.keys()[0]) == 1, "receipt records the actual enhanced unit")
	check(journal.transfer(state,WAREHOUSE,"plain",false,path,false,1).is_empty(), "deposit one base unit independently")
	var saved := FileAccess.get_file_as_bytes(path)
	var receipt_state := state.snapshot()
	var receipts: Array = journal.history.duplicate(true)
	var obstruction := ProjectSettings.globalize_path(path + ".tmp")
	check(DirAccess.make_dir_absolute(obstruction) == OK, "block the same save path after both receipts are on record")
	check(not journal.revert(state,first.operation_id,path).is_empty() and state.snapshot() == receipt_state and journal.history == receipts and FileAccess.get_file_as_bytes(path) == saved, "failed older undo retains both receipts, exact units and working file bytes")
	check(not journal.transfer(state,WAREHOUSE,"stored.plus",true,path,false,1).is_empty() and state.snapshot() == receipt_state and journal.history == receipts and FileAccess.get_file_as_bytes(path) == saved, "failed new transfer retains both receipts, exact units and working file bytes")
	check(DirAccess.remove_absolute(obstruction) == OK, "unblock the original save path")
	check(journal.revert(state,first.operation_id,path).is_empty() and state.warehouses[WAREHOUSE].has("plain") and state.carried_owned().has(first.units.keys()[0]), "undo older enhanced receipt without moving the base sword")
	check(journal.transfer(state,WAREHOUSE,"stored.plus",true,path,false,1).is_empty() and raw.unit_enhancements.get(journal.history[0].units.keys()[0]) == 1, "partial withdrawal selects the requested enhancement stage")
	check(journal.transfer(state,WAREHOUSE,"",false,path,true).is_empty() and state.warehouses[WAREHOUSE].size() == 5, "bulk deposit includes both stages")
	check(journal.transfer(state,WAREHOUSE,"",true,path,true).is_empty() and state.warehouses.is_empty(), "bulk withdraw returns both stages")
	var copy := MapLoadoutStore.candidate(state)
	check(copy.error.is_empty() and MapLoadoutStore.load_into(copy.state,path).is_empty() and copy.state.carried_owned() == raw.owned_units and copy.state.unit_enhancements == raw.unit_enhancements, "all physical IDs and enhancement stages survive the disk round trip")

func model_checks(state: MapLoadoutState, item: String, other: String, baseline: Dictionary) -> void:
	var journal = Transfer.new()
	check(not journal.transfer(state,WAREHOUSE,item,false,"",false,11).is_empty(),"excess rejected")
	check(not journal.transfer(state,WAREHOUSE,item,false,"",false,0).is_empty(),"zero rejected")
	check(state.snapshot()==baseline and journal.history.is_empty(),"invalid transfer no mutation/history")
	check(journal.transfer(state,WAREHOUSE,item,false,"",false,3).is_empty(),"partial deposit")
	check(journal.transfer(state,WAREHOUSE,item,false,"",false,2).is_empty(),"same kind second receipt")
	var older_id: int = journal.history[1].operation_id
	var newer_id: int = journal.history[0].operation_id
	check(journal.revert(state,older_id,"").is_empty(),"independent older undo")
	check(_count(state,item,true)==2 and _count(state,item,false)==8,"only older three units reversed")
	check(journal.history.size()==1 and journal.history[0].operation_id==newer_id,"other receipt preserved")
	check(journal.revert(state,newer_id,"").is_empty() and state.snapshot()==baseline,"newer independent undo")
	check(not journal.revert(state,older_id,"").is_empty(),"undo cannot repeat")
	check(journal.transfer(state,WAREHOUSE,item,false,"",false,2).is_empty(),"receipt before unrelated award")
	var awarded := state.snapshot()
	awarded.owned_units["test.sidebar.unrelated"] = other
	check(state.restore(awarded).is_empty(),"unrelated award applied")
	check(journal.revert(state,journal.history[0].operation_id,"").is_empty() and state.snapshot().owned_units.has("test.sidebar.unrelated"),"undo does not rewind subsequent reward")
	check(state.restore(baseline).is_empty(),"reset award fixture")
	check(journal.transfer(state,WAREHOUSE,item,false,"",false,3).is_empty(),"dependency base")
	check(journal.transfer(state,WAREHOUSE,item,true,"",false,1).is_empty(),"dependent withdraw")
	var before := state.snapshot()
	check(not journal.revert(state,journal.history[1].operation_id,"").is_empty() and state.snapshot()==before,"dependency rejects without partial reversal")
	check(journal.revert(state,journal.history[0].operation_id,"").is_empty(),"dependent latest reversed")
	var failure_path := "res://artifacts/no-such-sidebar-save-directory/save.json"
	before = state.snapshot()
	check(not journal.revert(state,journal.history[0].operation_id,failure_path).is_empty(),"undo save failure")
	check(state.snapshot()==before and journal.history.size()==1,"failed undo preserves state and receipt")
	check(not journal.transfer(state,WAREHOUSE,other,false,failure_path).is_empty(),"transfer save failure")
	check(state.snapshot()==before and journal.history.size()==1,"failed transfer preserves state/history")
	# Newly awarded same-kind units must not replace a missing recorded unit.
	var changed := before.duplicate(true)
	var missing: String = journal.history[0].units.keys()[0]
	changed.warehouses[WAREHOUSE].erase(missing)
	changed.owned_units.erase(missing)
	changed.owned_units["test.sidebar.new.reward"] = item
	changed.warehouses[WAREHOUSE]["test.sidebar.new.reward"] = item
	check(state.restore(changed).is_empty(),"replacement award fixture")
	check(not journal.revert(state,journal.history[0].operation_id,"").is_empty(),"exact-unit undo refuses same-kind substitution")
	check(state.restore(baseline).is_empty(),"reset bulk fixture")
	journal.clear()
	check(journal.transfer(state,WAREHOUSE,item,false,"",false,2).is_empty(),"individual before bulk")
	older_id = journal.history[0].operation_id
	check(journal.transfer(state,WAREHOUSE,"",false,"",true).is_empty(),"bulk transfer")
	newer_id = journal.history[0].operation_id
	check(state.carried_owned() == {"active.board": BAG, "key.letter": LETTER},"bulk leaves the active board and protected letter with the player")
	check(journal.revert(state,older_id,"").is_empty(),"independent single undo after bulk")
	check(journal.revert(state,newer_id,"").is_empty() and state.snapshot()==baseline,"bulk exact undo conserves other action")
	check(journal.transfer(state,WAREHOUSE,item,false,"").is_empty(),"withdraw fixture full deposit")
	journal.clear()
	check(journal.transfer(state,WAREHOUSE,item,true,"",false,2).is_empty(),"first partial withdrawal")
	check(journal.transfer(state,WAREHOUSE,item,true,"",false,3).is_empty(),"second partial withdrawal")
	check(journal.revert(state,journal.history[1].operation_id,"").is_empty() and _count(state,item,false)==3,"independent older withdrawal undo")
	var path := "res://artifacts/warehouse-sidebar-undo-%d.json" % Time.get_ticks_usec()
	check(journal.revert(state,journal.history[0].operation_id,path).is_empty(),"undo saves atomically")
	var reloaded: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(reloaded,path).is_empty() and JSON.parse_string(JSON.stringify(reloaded.snapshot()))==JSON.parse_string(JSON.stringify(state.snapshot())),"saved undo survives reload")
	check(state.restore(baseline).is_empty(),"reset withdrawal fixture")
	journal.clear()
	check(Transfer.preview(state,WAREHOUSE,item,false).available == 10,"source preview counts all ten loose units")
	check(Transfer.preview(state,WAREHOUSE,item,false).projected==1,"new destination kind consumes one slot")
	check(journal.transfer(state,WAREHOUSE,item,false,"",false,1).is_empty(),"first history")
	check(Transfer.preview(state,WAREHOUSE,item,false).projected==1,"existing kind consumes no extra slot")
	check(journal.transfer(state,WAREHOUSE,item,false,"",false,1).is_empty(),"second history")
	check(journal.transfer(state,WAREHOUSE,item,false,"",false,1).is_empty(),"third history")
	check(journal.history.size()==2,"history keeps last two successful operations")
	state.inventory.locked = true
	check(not journal.transfer(state,WAREHOUSE,item,false,"").is_empty(),"original lock honored before candidate")
	check(not journal.revert(state,journal.history[0].operation_id,"").is_empty(),"undo honors lock")
	state.inventory.locked = false
	check(state.restore(baseline).is_empty(),"model reset")
