extends SceneTree

const Patrol = preload("res://scripts/quests/monthly_patrol_quest.gd")
const Bounty = preload("res://scripts/quests/river_bounty_quest.gd")
const OUTPUT := "res://artifacts/town-services-20261125/"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)

func settle() -> void:
	for i in 4: await process_frame

func open_town():
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	map.defer_location_save = true
	map.defer_optional_views = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	return map

func run() -> void:
	# The formal task is reopened; retain disabled-mode regression via a local fixture.
	check(Bounty.enabled(), "production commission is open")
	Bounty.data.enabled = false
	Bounty.boards[Bounty.data.board_id].commissions = []
	create_timer(50).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	preload("res://scripts/entry/game_save_session.gd").index_path = OUTPUT + "session.json"
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false})
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var broken = await open_town()
	var street := Patrol.board()
	check(broken.startup_error == "告示处未登记巡护委托。", "later controllers preserve the first startup error")
	check(not broken._try_start_event(street.point_id,"click",true) and not broken.river_bounty_controller.try_arrival(street.point_id,true), "unprepared street cannot start")
	broken.free()

	# Only the bounty is suspended. The monthly patrol still needs its registration.
	Bounty.boards[Bounty.data.board_id].commissions = [Patrol.ID]
	var map = await open_town()
	check(map.startup_error.is_empty(), "town starts with suspended commission")
	if not map.startup_error.is_empty(): quit(1); return
	var state: MapLoadoutState = map.loadout
	check(not Bounty.enabled() and Bounty.configuration_error().is_empty(), "disabled configuration remains valid")
	var raw := state.snapshot()
	raw.map_location = street.duplicate()
	raw.growth = CultivationGrowth.initial(1)
	check(state.restore(raw).is_empty(), "eligible patrol fixture")
	check(map.river_bounty_controller.try_arrival(street.point_id,true) and map.event_state.active_id == Patrol.PREFIX+"notice", "patrol opens independently")
	map.river_bounty_controller.finish()
	raw.growth = CultivationGrowth.initial(0)
	check(state.restore(raw).is_empty(), "no patrol offer before qi refining")
	for phase in ["new", "accepted", "active", "reward", "completed"]:
		var saved := Bounty.initial()
		if phase != "new":
			saved.accepted_location = Bounty.data.accepted_location
			saved.informed = true
		if phase in ["active", "reward"]:
			saved.active = "delivery"
			saved.location = Bounty.data.mayor.duplicate(true)
		if phase == "reward":
			saved.line = Bounty.data.scenes.delivery.lines.size() - 1
			saved.reward_pending = true
		if phase == "completed": saved.completed = true
		state.quests[Bounty.ID] = saved
		check(Bounty.valid(saved), "legacy save stays valid: " + phase)
		var before := state.snapshot()
		for location: Dictionary in [Bounty.board(), Bounty.legacy_board(), Bounty.legacy_mayor()]:
			check(Bounty.arrival(state, location.map_id, location.point_id).is_empty(), "arrival disabled: " + phase)
			check(Bounty.interaction(state, location.map_id, location.point_id).is_empty(), "click disabled: " + phase)
			check(not map.river_bounty_controller.try_arrival(location.point_id, true), "controller does not open: " + phase)
		check(Bounty.marker_points(state, map.definition.id).is_empty(), "no commission markers: " + phase)
		check(QuestTracking.entries(state).any(func(row): return row.id == Bounty.ID) == (phase == "completed"), "only completed history remains: " + phase)
		for action in ["begin", "choose_yes", "advance", "accept", "defer_delivery"]:
			check(not Bounty.command(state, "", action, "notice").is_empty(), "stale command rejected: " + action)
		Bounty.refresh_objectives(state)
		check(state.snapshot() == before, "suspension preserves quest, items and currency: " + phase)
	# Optional frozen user save: read-only diagnosis, never uses the real save path.
	if OS.get_environment("TOWN_SERVICE_LEGACY_DIAGNOSIS")=="1" and FileAccess.file_exists(OUTPUT + "source-save.json"):
		var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUTPUT + "source-save.json"))
		check(state.restore(source).is_empty(), "frozen user save loads")
		var shop: MapShop = map.shops["base.map_event.qingshizhen.sect"]
		var before := state.snapshot()
		check(shop.ensure_stock(state, "").is_empty(), "current month shelf can be read")
		check(state.snapshot() == before, "same month shelf is preserved")
		var report := {"realm": state.cultivation_rank_id, "month": MapShop.Stock.month(state.calendar), "catalog_count": shop.definition.products.size(), "saved_shelf": state.shop_stocks.get(shop.definition.id, {}), "visible_count": shop.products("all", state).size()}
		state.shop_stocks.erase(shop.definition.id)
		var regenerated := shop._current_stock(state)
		report.fresh_shelf_count = regenerated.items.size()
		state.shop_stocks[shop.definition.id] = regenerated
		report.fresh_visible_count = shop.products("all", state).size()
		check(state.restore(before).is_empty(), "restore original shelf before rollover")
		state.calendar.elapsed_days += 30
		state.calendar.erase("last_action")
		check(shop.ensure_stock(state, OUTPUT + "next-month.json").is_empty(), "normal month rollover succeeds")
		report.next_month_visible_count = shop.products("all", state).size()
		check(int(report.next_month_visible_count) > 2, "next month replenishes equipment")
		FileAccess.open(OUTPUT + "shop-diagnosis.json", FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
		print("SHOP_DIAGNOSIS ", JSON.stringify(report))
		check(state.restore(before).is_empty(), "diagnostic fixture restored")
	# Historical shop/title diagnosis is opt-in, independent of suspension checks.
	if OS.get_environment("TOWN_SERVICE_LEGACY_DIAGNOSIS")=="1":
		map.set_world_map_open(true)
		map.world_map.present("base.map.quyu.baishacun", {})
		await settle()
		var title: TextureRect = map.world_map.sidebar.location_title
		check(title.visible and title.texture != null, "Baisha calligraphy title is visible")
		check(title.texture.atlas.resource_path == "res://assets/map-worldmap-title-baishacun.webp", "Baisha uses supplied title")
		check(title.texture.atlas.get_image().has_mipmaps(), "title has mipmaps")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUTPUT + "baishacun-world.png")
	map.deactivate_location()
	map.queue_free()
	await settle()
	print("TOWN SERVICES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
