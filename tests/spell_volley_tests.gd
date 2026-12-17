extends "res://tests/spell_arrival_tests.gd"

const SPELL := "base.spell.metal_02"
const Volley := preload("res://scripts/ui/spell_volley_sprite.gd")

func run() -> void:
	var track: Dictionary
	for branch: String in ["", "骤雨", "聚锋"]:
		var scene := preload("res://scenes/main/cultivation_preview.tscn").instantiate()
		var game: GameManager = scene.get_node("GameManager")
		var ui = scene.get_node("MainUI")
		game.preview_spell_id = SPELL
		game.preview_branch = branch
		game.enemy_id = "base.enemy.shilianmukui"
		root.add_child(scene)
		game.set_process(false)
		ui.set_process(false)
		for i in 3: await process_frame
		check(game.startup_error.is_empty(), "battle loaded")
		ui.game_audio.sound_played.connect(func(kind): sounds.append(kind))
		game.presentation_events.connect(func(batch): events.append_array(batch))
		track = game.registry.library.spell_timelines[SPELL]
		game.restart()
		var cell := Vector2i(2,2) if branch.is_empty() else Vector2i(1,0)
		check(game.party[0].inventory.move_item("preview.spell",cell), "change casting cell")
		game.start_battle()
		game.set_speed(1)
		game.simulation.timeline.set_mode("preview.weapon",false)
		var target := game.enemies[0]
		game.simulation.timeline.set_all(target,false)
		for i in 3: await process_frame
		var miss := branch == "聚锋"
		var hp := target.hp
		var board: InventoryView = ui.ally_panel.bags[0]
		var origin := board.get_global_transform_with_canvas()*board.cell_center(cell)
		var portrait: TextureRect = ui.enemy_panel.cards[0].portrait
		var center := portrait.get_global_transform_with_canvas()*(portrait.size*0.5)
		var width := (portrait.get_global_transform_with_canvas().x*portrait.size.x).length()
		game.simulation.t01.forced_rolls.assign([1.0 if miss else 0.0])
		sounds.clear()
		events.clear()
		game._process(4.5 if branch=="骤雨" else 6.0)
		ui._process(0)
		check(ui._spell_sequences.size()==1, "one volley")
		if ui._spell_sequences.is_empty(): break
		var flight: Volley = ui._spell_sequences[0]
		for k in 5:
			flight.sample(ceili(k*2*1_000_000.0/30))
			var layer := flight.shots[k]
			var mid := layer.get_global_transform_with_canvas()*Vector2(-165,0)
			check(layer.visible and layer.frame==0 and mid.distance_to(origin)<0.1, "each blade launches at actual cell center")
			if k<4: check(not flight.shots[k+1].visible, "next blade waits")
		game._process(0.499999)
		ui._process(0)
		check(target.hp==hp and not sounds.has("magic") and flight.frame==14, "no feedback before lead contact")
		game._process(0.000001)
		ui._process(0)
		check(sounds.count("magic")==int(not miss) and hp-target.hp==(0 if miss else 24), "one sound and 24 base damage on hit only")
		check(ui._spell_sequences.size()==int(not miss), "no burst on dodge")
		if not miss and not ui._spell_sequences.is_empty():
			var burst: Volley=ui._spell_sequences[0]
			check(burst._origin.is_equal_approx(flight._origin), "trailing swords retain actual launch origin")
			for k in 5:
				burst.sample(ceili(k*1_000_000.0/30))
				var tip := burst.shots[k].get_global_transform_with_canvas().origin
				var radius: float = [0,0.15,0.15,0.30,0.30][k]*width
				check(burst.shots[k].frame==15 and absf(tip.distance_to(center)-radius)<0.1, "each tip reaches its own mark in order")
		game._process(0.5)
		ui._process(0)
		check(ui._spell_sequences.is_empty() and sounds.count("magic")==int(not miss), "ends without extra sounds")
		check(events.filter(func(e):return e.kind=="spell_impact").size()==int(not miss), "one impact event only on hit")
		scene.queue_free()
		await process_frame
	# Reverse the travel direction and change portrait scale, exercising the same production sampler.
	var start := Vector2(1550,820)
	var end := Vector2(260,220)
	var mirrored := Volley.new()
	mirrored.scale = Vector2.ONE*0.8
	mirrored.configure(track,"projectile",start,end,0)
	for k in 5:
		mirrored.sample(ceili(k*2*1_000_000.0/30))
		var layer := mirrored.shots[k]
		check((mirrored.transform*(layer.transform*Vector2(-165,0))).distance_to(start)<0.01 and cos(layer.rotation)<0, "reverse launch")
	mirrored.free()
	var reverse_hit := Volley.new()
	reverse_hit.scale = Vector2.ONE*0.8
	reverse_hit.configure(track,"impact",start,end,500000)
	for k in 5:
		reverse_hit.sample(ceili(k*1_000_000.0/30))
		var radius: float = [0,41.4,41.4,82.8,82.8][k]*0.8
		check(absf((reverse_hit.transform*reverse_hit.shots[k].position).distance_to(end)-radius)<0.01, "reverse impact")
	reverse_hit.free()
	print("VOLLEY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
