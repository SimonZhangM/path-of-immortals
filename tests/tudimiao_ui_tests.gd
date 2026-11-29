extends SceneTree

const OUTPUT := "res://artifacts/tudimiao-ui-20261126/"
const POINT := "base.map.quyu.qingshizhen.point.n27"
var checks := 0
var failures := 0
var requests := 0

func _initialize() -> void: run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)

func settle() -> void:
	for i in 5: await process_frame

func click(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await settle()

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUTPUT + name + ".png")

func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	MapLoadoutStore.GameSaveSession.index_path = OUTPUT + "session.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause": false, "background_mute": false})
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var map = load("res://scenes/maps/qingshizhen.tscn").instantiate()
	map.inventory_save_path = ""
	map.arrival_point_id = POINT
	map.defer_map_music = true
	map.defer_location_save = true
	map.defer_optional_views = true
	root.add_child(map)
	map.set_process(false)
	await settle()
	check(map.startup_error.is_empty(), "town starts with shrine event")
	if not map.startup_error.is_empty(): quit(1); return
	check(map.service_panel == null, "shrine view is lazy")
	var before: Dictionary = map.loadout.snapshot().duplicate(true)
	check(not map._start_registered_event(POINT, "arrival", true), "walking past shrine does not open it")
	check(map._start_registered_event(POINT, "click", true), "N27 click dispatch opens shrine")
	var panel = map.service_panel
	check(panel != null and panel.visible and map.travel.paused, "panel is modal")
	check(map.event_state.phase == "service_panel", "independent presentation phase")
	check(panel.tabs.size() == 3 and panel.selected_category == "mutual_aid", "three tabs with initial aid selection")
	check(panel.gift_heading.text == "请先选择一份谢礼", "choose gift before delivery")
	check(panel.delivery_button.disabled and not panel.delivered, "no invented delivery eligibility")
	panel.delivery_requested.connect(func(): requests += 1)
	await click(panel.delivery_button)
	check(requests == 0, "disabled delivery cannot send request")
	await capture("aid-1080")
	for id in ["prayer", "memories", "mutual_aid"]:
		await click(panel.tabs[id])
		check(panel.selected_category == id, "tab click selects " + id)
		check(panel.tabs[id].get_theme_stylebox("normal") is StyleBoxFlat, "selected tab highlighted " + id)
		check(panel.delivery_button.visible == (id == "mutual_aid"), "aid content visibility " + id)
		check(map.event_state.advance().is_empty() and map.event_state.is_active(), "generic advance cannot complete UI panel")
	var first_center := Vector2.ZERO
	for state in [[false, false], [true, false], [false, true]]:
		panel.set_delivery_state(state[0], state[1])
		var button: TextureButton = panel.delivery_button
		var center := button.position + button.size * 0.5
		if first_center == Vector2.ZERO: first_center = center
		check(center.is_equal_approx(first_center), "delivery state center invariant")
		check(button.size.is_equal_approx(button.texture_normal.get_size() * float(panel.layout.delivery_scale)), "common proportional image scale")
		check(button.disabled == (not state[0] or state[1]), "delivery disabled state")
		if state[0]:
			await click(button)
			check(requests == 1 and not panel.delivered, "request does not falsely mark delivery successful")
		if state[1]:
			check(button.texture_normal.resource_path.ends_with("-yijiaofu.webp"), "committed completion image selected")
			await click(button)
			check(requests == 1, "delivered state prevents repeated requests")
			await capture("delivered-1080")
	check(panel.reward_slots.left.position + Vector2(32, 32) == Vector2(631, 611), "left reward source position retained")
	check(panel.reward_slots.right.position + Vector2(32, 32) == Vector2(1040, 611), "right reward source position retained")
	check(panel.canvas.get_node("InnerFrame").z_index > panel.canvas.get_node("Illustration").z_index, "inner frame overlays illustration")
	check(map.loadout.snapshot() == before, "UI clicks and status presentation do not mutate inventory currency quests or calendar")
	root.size = Vector2i(2560, 1440)
	panel.set_delivery_state(true, false)
	await settle()
	await capture("aid-2k")
	await click(panel.canvas.get_node("LeaveButton"))
	check(not panel.visible and not map.event_state.is_active() and not map.travel.paused, "leave returns to map")
	check(map._start_registered_event(POINT, "click", true), "shrine can reopen")
	check(panel.delivery_button.disabled and not panel.delivered, "view fixture state resets on reopen")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	map._input(escape)
	check(not panel.visible and not map.event_state.is_active(), "escape closes shrine")
	check(not map.event_state.completed.has("base.map_event.qingshizhen.tudimiao"), "UI close never consumes node")
	for path: String in panel._presentation.values():
		if path.ends_with(".webp"):
			check((load(path) as Texture2D).get_image().has_mipmaps(), "mipmaps: " + path)
	map.queue_free()
	await settle()
	print("TUDIMIAO UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
