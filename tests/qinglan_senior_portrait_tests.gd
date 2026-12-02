extends "res://tests/qingheyuan_tests.gd"
const Departure = preload("res://scripts/quests/qinglan_departure_quest.gd")
const SENIOR := "base.npc.qinglan_helpful_senior"
const ASSET := "res://assets/ui-portrait-npc-lurenshixiong.webp"

func run() -> void:
	create_timer(40).timeout.connect(func(): quit(2))
	output = "res://artifacts/qinglan-senior-portrait-20261123"
	save_path = output + "/preview.json"
	MapLoadoutStore.GameSaveSession.index_path = output + "/index.json"
	MapLoadoutStore.GameSaveSession.clear_selection()
	root.get_node("SavePlaytime").set_process(false)
	root.get_node("GameSettings").apply_values({"background_pause":false,"dialogue_speed":"instant","dialogue_auto":false})
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)
	var texture := load(ASSET) as Texture2D
	check(texture != null and texture.get_size() == Vector2(502, 502), "adopted 502-square portrait loads")
	check(texture.get_image().has_mipmaps(), "actual imported texture has mipmaps")
	var map := await boot("qinglanzong", "base.map.quyu.qinglanzong.point.n26")
	current_scene = map
	if not map.startup_error.is_empty(): quit(1); return
	map.activate_location()
	for scene: String in ["garden_visit", "garden_landing", "garden_return"]:
		var event := Departure.event(scene)
		var region: Array = event.speakers[SENIOR].portrait_region
		check(event.speakers[SENIOR].portrait == ASSET and Rect2(float(region[0]), float(region[1]), float(region[2]), float(region[3])) == Rect2(0, 0, 502, 502), "shared full-image binding " + scene)
		var line: int = event.line_speakers.find(SENIOR)
		map.dialogue.present(event, event.lines[line], SENIOR)
		await settle()
		check(map.dialogue.portrait.visible and map.dialogue.portrait.texture != null, "portrait visible " + scene)
		check(map.dialogue.portrait_rim.visible, "existing NPC frame retained " + scene)
		if scene == "garden_visit": await capture("senior-portrait-1080p")
	print("QINGLAN SENIOR PORTRAIT: %d checks; %d failures" % [checks, failures])
	map.deactivate_location()
	map.queue_free()
	quit(1 if failures else 0)
