extends SceneTree

const FRAMES := preload("res://scripts/presentation/enemy_portrait_frames.gd")
const ICONS := {"metal":"jin", "wood":"mu", "water":"shui", "fire":"huo", "earth":"tu", "wind":"feng", "thunder":"lei"}

var checks := 0
var failures: Array[String] = []
const DIR := "res://artifacts/encounter-combat-tags-20261110/"
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label); push_error(label)
func settle() -> void:
	for i in 4: await process_frame
func capture(name: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(DIR+name+".png")

func check_marker(frame: TextureRect, suffix: String) -> void:
	var mark := frame.get_node_or_null("EnemyAttribute") as TextureRect
	if suffix.is_empty():
		check(mark == null or (mark.texture == null and not mark.visible), "unmarked portrait clears previous icon")
		return
	check(mark != null and mark.is_visible_in_tree() and mark.texture != null, "visible marker " + suffix)
	if mark == null or mark.texture == null: return
	check(mark.texture.resource_path == "res://assets/item-UI-yuansu-icon-%s.png" % suffix, "matching icon " + suffix)
	check(mark.mouse_filter == Control.MOUSE_FILTER_IGNORE and FRAMES.METRICS.has_mipmaps(mark.texture), "passive mipmapped icon")
	var ink := FRAMES.METRICS.solid_rect(mark.texture)
	var factor := mark.size / mark.texture.get_size()
	var diameter: float = frame.size.x * 2 * FRAMES.geometry.frame_outer_radius / FRAMES.geometry.frame_canvas_size
	var center := mark.position + ink.get_center() * factor
	var expected_center := (frame.size - Vector2(0, diameter)) * 0.5 + Vector2(0, 6)
	check(center.distance_to(expected_center) < .1, "ink center sits six pixels below the outer circle apex")
	var visible_size := ink.size * factor
	check(absf(maxf(visible_size.x, visible_size.y) - diameter * .1368) < .1, "visible span is 13.68 percent")

func run() -> void:
	create_timer(40).timeout.connect(func():quit(2))
	DirAccess.make_dir_recursive_absolute(DIR)
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(2560,1440)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "content loads")
	var catalog := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(), "map drop materials registered")
	var dialog := MapEncounterDialog.new()
	root.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var event: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/diecuifeng_encounter_n07.json"))
	var audit: Array = []
	for id: String in registry._enemies:
		var definition := registry.get_enemy(id)
		if not definition.has("presentation") or not definition.get("battle_enabled", true): continue
		var enemy := PartyMemberState.new(definition,registry)
		enemy.equip_definition_loadout()
		var tags := EnemyPresentation.combat_tags(enemy)
		audit.append({"id":id,"name":definition.name,"armor":tags.armor,"attacks":tags.attacks,"missing":tags.missing})
		check(tags.missing.is_empty() and (not tags.attacks.is_empty() or id == "base.enemy.shilianmukui"), "explicit combat classes: "+id)
		check(tags.attacks.size()<=4, "supported unique attack count: "+id)
		var shown_event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/wumingjiuci_encounter_n10.json")) if id=="base.enemy.heiwei_cishu" else event
		dialog.present(shown_event,enemy)
		await settle()
		var code := str(definition.get("element","base.element.none")).trim_prefix("base.element.")
		var expected: String = ICONS.get(code, "")
		if code in ["none", ""]:
			match definition.get("race", ""):
				"鬼", "鬼物", "ghost": expected = "gui"
				"魔", "魔族", "demon": expected = "mo"
		check_marker(dialog.portrait_frame, expected)
		check(dialog.armor_label.text==tags.armor, "armor tag from actual definition: "+id)
		var displayed: Array = dialog.attack_labels.filter(func(label: Label):return label.visible).map(func(label: Label):return label.text)
		check(displayed==tags.attacks, "attack tags from equipped item effects: "+id)
		var active_tags: Array = dialog._tag_labels.filter(func(label: Label): return label.visible)
		check(active_tags.all(func(a: Label): return active_tags.all(func(b: Label): return a==b or not a.get_rect().intersects(b.get_rect()))), "tag rows do not overlap: "+id)
		for label: Label in dialog._tag_labels:
			if not label.visible: continue
			check(label.position.y+label.size.y<=dialog.enemy_description.position.y, "tag clears prose: "+id+label.text)
		check(dialog.enemy_description.get_minimum_size().y<=dialog.enemy_description.size.y, "description fits: "+id)
		check(dialog.enemy_description.get_visible_line_count() == dialog.enemy_description.get_line_count(), "description shows every line: "+id)
		check(dialog.enemy_description.position.y+dialog.enemy_description.size.y<=dialog.loot_heading.position.y, "description clears loot: "+id)
		var factor := dialog.canvas.size.y / MapEncounterDialog.FRAME.size.y
		var info_bottom := roundf((MapEncounterDialog.INFO_CONTENT.end.y - MapEncounterDialog.FRAME.position.y) * factor)
		check(dialog.enemy_description.position.y + dialog.enemy_description.size.y <= info_bottom + 1, "description stays inside authored frame: "+id)
		if id in ["base.enemy.xiwenlingyuan","base.enemy.heiwei_cishu"]:
			await capture(id.get_slice(".",2)+"-2k")
		if id=="base.enemy.xiwenlingyuan":
			root.size=Vector2i(1920,1080)
			await settle()
			check(dialog.enemy_description.get_minimum_size().y<=dialog.enemy_description.size.y, "creek description fits 1080p")
			await capture("xiwenlingyuan-1080p")
			root.size=Vector2i(2560,1440)
	check(audit.size()==31, "all 31 formal enemy definitions audited")
	# The same slot is reused for new enemies, including elements absent in the current roster.
	for element: String in ICONS:
		FRAMES.show_attribute(dialog.portrait_frame, {"element":"base.element."+element, "race":"ghost"})
		check_marker(dialog.portrait_frame, ICONS[element])
	FRAMES.show_attribute(dialog.portrait_frame, {"race":"魔族"})
	check_marker(dialog.portrait_frame, "mo")
	FRAMES.show_attribute(dialog.portrait_frame, {"race":"ghost", "element":"base.element.none"})
	check_marker(dialog.portrait_frame, "gui")
	FRAMES.show_attribute(dialog.portrait_frame, {})
	check_marker(dialog.portrait_frame, "")
	var opponent := PartyMemberState.new(registry.get_enemy(GameManager.ENEMY_ID),registry)
	check(opponent.inventory.add_item("test.claw","base.organ.shanlang_claw",Vector2i.ZERO), "equip wolf claw")
	var missing := EnemyPresentation.combat_tags(opponent)
	check(missing.armor=="无甲" and missing.attacks==["斩击"] and missing.missing.is_empty(), "single wolf claw has explicit classifications")
	opponent.definition=opponent.definition.duplicate(true)
	opponent.definition.erase("innate_armor_type")
	check(EnemyPresentation.combat_tags(opponent).armor.is_empty(), "missing armor is not replaced by runtime default")
	dialog.present({"pending_enemy":true,"pending_enemy_name":"待配置","title":"测试地点","description":"","presentation":{"illustration":""}},null)
	check(not dialog.armor_label.visible and dialog.attack_labels.all(func(label: Label):return not label.visible), "pending enemy clears preceding classification tags")
	FileAccess.open(DIR+"audit.json",FileAccess.WRITE).store_string(JSON.stringify({"formal":audit,"single_claw_missing":missing.missing,"checks":checks,"failures":failures},"\t"))
	dialog.queue_free()
	await settle()
	print("ENCOUNTER COMBAT TAGS: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
