extends "res://tests/fixtures/shop_test_base.gd"

const OUT := "res://artifacts/insight-live-20261217/"
const BOOK := "base.cultivation_book."
const COMBAT := BOOK + "water_04"
const THREE := BOOK + "water_03"
const TWO := BOOK + "water_02"
const PREVIEW := BOOK + "water_01"
var state: MapLoadoutState
var screen: MapTechniqueScreen
var path := "user://insight-%d.json" % Time.get_ticks_usec()

func capture(stage: Control, key: String, time: float) -> void:
	var fx = stage.get_node_or_null("InsightFeedback")
	check(fx != null and fx.chime.bus == "Effects" and fx.chime.stream != null, key + " cue")
	if not fx: return
	fx.timeline.pause()
	fx._step(time)
	await settle()
	check(fx.is_visible_in_tree(), key + " effect visible")
	check(fx.target_visible, key + " targets the chosen visible icon")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + key + ".png")
	fx.timeline.play()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	AudioServer.set_bus_mute(0, true)
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.defer_map_music = true
	map.defer_location_save = true
	map.inventory_save_path = path
	root.add_child(map)
	map.set_process(false)
	await settle()
	state = map.loadout
	var f := state.snapshot()
	f.growth = CultivationGrowth.initial(1)
	f.growth.roots = ["water"]
	f.growth.experience = 1500
	f.spirit_stones = 1600
	f.content_grants[MapLoadoutState.TEST_SPELL_GRANT] = false
	f.learning = CultivationKnowledge.new().snapshot()
	for book in [COMBAT, THREE, TWO, PREVIEW]: f.owned_units["sample." + book] = book
	check(state.restore(f).is_empty(), "isolated loadout")
	var lib := state.registry.library
	for book in [THREE, TWO, PREVIEW]:
		state.knowledge.record_achievement(lib, book, 1, 1)
	state.knowledge.acquire(lib, COMBAT)
	state.changed.emit()
	map.set_inventory_open(true)
	var bag = map.inventory_screen
	bag.catalog.set_filter("collection", "cultivation")
	bag.catalog.set_filter("category", "book")
	await settle()
	bag._open_admission(COMBAT)
	await settle()
	await click(bag.admission_dialog.panel.action)
	check(state.knowledge.is_admitted(COMBAT) and state.growth.experience == 1300, "admission published")
	await capture(bag.stage, "book", 1.12)
	map._open_book_details(COMBAT)
	screen = map.technique_screen
	await settle()
	check(not bag.stage.has_node("InsightFeedback"), "closing bag clears effect")
	CultivationGrowth.award_book(state.growth, lib, state.knowledge, COMBAT, 240000)
	state.changed.emit()
	screen.progress_art.rank_selection.select_rank(1)
	await settle()
	await click(screen.spell_detail.learning_button)
	check(state.knowledge.has_spell_rank(COMBAT, 1), "spell published")
	await capture(screen.stage, "spell", .72)
	await branch(COMBAT, 2, 1, "pair")
	screen.focus_book(PREVIEW)
	screen.progress_art.rank_selection.select_rank(1)
	await settle()
	check(screen.enhancement_detail.learning_button.disabled and state.knowledge.branch(PREVIEW, 1).is_empty(), "no UI-only choice saved")
	root.size = Vector2i(2560, 1440)
	await settle()
	await branch(THREE, 1, 2, "three")
	await branch(TWO, 1, 0, "general")
	check(state.growth.experience == 1150 and state.spirit_stones == 1450, "only admission and combat charged")
	var copy: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(copy, path).is_empty() and copy.knowledge.snapshot() == state.knowledge.snapshot(), "branches survive save and restore")
	check(MapLoadoutStore.load_into(state, path).is_empty(), "reload the live state")
	screen.focus_book(THREE)
	await settle()
	check(screen.enhancement_detail.cards[2].marker.checked and screen.progress_art.icon_at(1,0).material.get_shader_parameter("inactive") and not screen.stage.has_node("InsightFeedback"), "saved third choice stays highlighted without replay")
	map.queue_free()
	await settle()
	print("TECHNIQUE INSIGHT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func branch(book: String, rank: int, pick: int, key: String) -> void:
	screen.focus_book(book)
	var art = screen.progress_art
	art.rank_selection.select_rank(rank)
	await settle()
	var detail = screen.enhancement_detail
	var chosen: String = detail.cards[pick].record.branch_key
	await click(art.icon_at(rank, pick))
	check(detail.selected_branch == chosen and state.knowledge.branch(book, rank).is_empty(), key + " preview only")
	check(not detail.learning_button.disabled and detail.cards.all(func(card): return not card.inactive), key + " available")
	if book == THREE:
		screen.save_path = "user://absent-directory/failed.json"
		await click(detail.learning_button)
		check(state.knowledge.branch(book,rank).is_empty() and not screen.stage.has_node("InsightFeedback") and not detail.cards[0].inactive, "failure leaves all choices available")
		screen.save_path = path
	await click(detail.learning_button)
	check(state.knowledge.branch(book, rank) == chosen, key + " published")
	await capture(screen.stage, key, .52)
	for i in detail.cards.size():
		var inactive: bool = i != pick
		check(detail.cards[i].inactive == inactive and detail.cards[i].marker.checked == not inactive and art.icon_at(rank, i).material.get_shader_parameter("inactive") == inactive, key + " matching icons")
	var next_rank := 4 if book == COMBAT else 2
	check(not art.icon_at(next_rank, 0).material.get_shader_parameter("inactive"), key + " no effect on other ranks")
	var before := state.snapshot()
	var disk := FileAccess.get_file_as_bytes(path)
	var other: int = (pick + 1) % detail.cards.size()
	await click(art.icon_at(rank, other))
	check(detail.selected_branch == detail.cards[other].record.branch_key and detail.cards[pick].marker.checked and not detail.cards[other].marker.checked, key + " inspect gray option")
	check(detail.learning_button.disabled and detail.labels.LearningButtonCaption.text == "仅供查看", key + " read only")
	detail.learning_button.pressed.emit()
	check(state.snapshot() == before and FileAccess.get_file_as_bytes(path) == disk, key + " unchanged ledger and file")
	await click(detail.cards[other].marker)
	check(detail.cards[other].inspecting and detail.cards[other].inactive, key + " gray card clickable")
	if book == THREE:
		await click(detail.cards[1].marker)
		check(detail.selected_branch == detail.cards[1].record.branch_key and detail.cards[pick].marker.checked, "switch between gray cards without moving checkmark")
		check(state.snapshot() == before and detail.learning_button.disabled, "preview cannot change third choice")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUT + "inspect.png")
