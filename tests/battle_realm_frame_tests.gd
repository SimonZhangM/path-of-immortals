extends SceneTree

const BATTLE = preload("res://scenes/main/main.tscn")
const PORTRAITS = preload("res://scripts/presentation/player_portrait_frames.gd")
const ENEMY_FRAMES := preload("res://scripts/presentation/enemy_portrait_frames.gd")
const RANKS := ["mortal", "qi_refining", "foundation", "golden_core", "nascent_soul", "spirit_transformation"]

func _initialize() -> void:
	run.call_deferred()

func settle() -> void:
	for i in 6:
		await process_frame

func check_enemy_frames(registry: ContentRegistry) -> void:
	var portrait := TextureRect.new()
	root.add_child(portrait)
	portrait.size = Vector2.ONE * 272
	var frame := ENEMY_FRAMES.create_overlay(portrait)
	var names := ["fanren", "lianqi", "zhuji", "jiedan", "yuanying", "huashen"]
	var elements := {"none":"none", "metal":"jin", "wood":"mu", "water":"shui", "fire":"huo", "earth":"tu", "wind":"feng", "thunder":"lei"}
	for i in RANKS.size():
		var rank_id: String = "base.cultivation." + RANKS[i]
		for element: String in elements:
			var row := {"cultivation_rank":rank_id, "element":"base.element." + element, "battle_role":"boss"}
			ENEMY_FRAMES.show_rim(frame, row, rank_id, true)
			var path := "res://assets/UI-monster-fanren-portraitframe.webp" if i == 0 else "res://assets/UI-monster-%s-%s-portraitframe.png" % [names[i], elements[element]]
			assert(frame.texture.resource_path == path and ENEMY_FRAMES.METRICS.has_mipmaps(frame.texture))
			var crest := frame.get_node_or_null("BossCrest") as TextureRect
			if i == 0:
				assert(crest == null or not crest.visible)
			else:
				assert(crest != null and crest.visible and crest.mouse_filter == Control.MOUSE_FILTER_IGNORE)
				assert(crest.texture.resource_path == "res://assets/UI-monster-%s-bosscrest.png" % names[i])
				assert(ENEMY_FRAMES.METRICS.has_mipmaps(crest.texture))
				var diameter: float = frame.size.x * 2 * ENEMY_FRAMES.geometry.frame_outer_radius / ENEMY_FRAMES.geometry.frame_canvas_size
				assert(crest.size.is_equal_approx(Vector2.ONE * diameter * 0.25), str(crest.get_rect(), " diameter ", diameter))
				assert(crest.get_rect().get_center().distance_to(frame.size * 0.5 - Vector2(0, diameter * 0.475)) < 0.1)
			ENEMY_FRAMES.show_definition(frame, row)
			assert(crest == null or not crest.visible, "no boss crest in the encounter dialog")
			row.battle_role = "ordinary"
			row.cultivation_stage = "圆满"
			ENEMY_FRAMES.show_rim(frame, row, rank_id, true)
			assert(frame.texture.resource_path == path and (crest == null or not crest.visible))
	var spirit := {"race":"ghost", "battle_role":"boss", "cultivation_rank":"base.cultivation.qi_refining"}
	ENEMY_FRAMES.show_definition(frame, spirit)
	var race_icon := frame.get_node("EnemyAttribute") as TextureRect
	var original_position := race_icon.position
	ENEMY_FRAMES.show_rim(frame, spirit, spirit.cultivation_rank, true)
	var ornament := frame.get_node("BossCrest") as TextureRect
	assert(ornament.visible and race_icon.visible and not ornament.get_rect().intersects(race_icon.get_rect()))
	spirit.battle_role = "ordinary"
	ENEMY_FRAMES.show_rim(frame, spirit, spirit.cultivation_rank, true)
	assert(not ornament.visible and race_icon.position.is_equal_approx(original_position))
	for id: String in registry._enemies:
		var enemy := registry.get_enemy(id)
		if not enemy.has("portrait_frame"): continue
		var rank_id: String = enemy.get("cultivation_rank", "")
		ENEMY_FRAMES.show_rim(frame, enemy, rank_id, true)
		var boss: bool = enemy.get("battle_role") == "boss" and rank_id not in ["", "base.cultivation.mortal"]
		assert(ornament.visible == boss, id)
		if enemy.get("battle_role") == "training":
			assert(frame.texture.resource_path.ends_with("lianqi-none-portraitframe.png"))
	portrait.free()

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	var scene := BATTLE.instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.loadout_save_path = ""
	root.add_child(scene)
	await settle()
	assert(game.startup_error.is_empty(), game.startup_error)
	check_enemy_frames(game.registry)
	var ui = scene.get_node("MainUI")
	assert(ui.ally_panel.companion_cards.is_empty())
	var hero: PartyMemberCard = ui.ally_panel.cards[0]
	var enemy: PartyMemberCard = ui.enemy_panel.cards[0]
	for i in RANKS.size():
		var id: String = "base.cultivation." + RANKS[i]
		assert(game.party[0].set_cultivation_rank(id))
		for gender in ["male", "female"]:
			game.party[0].definition.gender = gender
			hero.refresh(game.party[0])
			var daily := PORTRAITS.portrait_for(id, gender)
			assert(daily.atlas.resource_path == "res://assets/UI-player-%s1-%d.webp" % [gender, i + 1])
			if id == "base.cultivation.mortal":
				assert(hero.portrait.texture.atlas.resource_path == "res://assets/UI-player-%s1-1-battle.webp" % gender)
			else:
				assert(hero.portrait.texture == daily)
		assert(hero.portrait_frame.texture.resource_path == "res://assets/UI-player-level-%d.webp" % (i + 1))
		assert(enemy.portrait_frame.texture.resource_path == game.enemies[0].definition.portrait_frame)
	scene.queue_free()
	await settle()

	scene = BATTLE.instantiate()
	game = scene.get_node("GameManager")
	LegacyCombatFixture.configure(game)
	root.add_child(scene)
	await settle()
	assert(game.startup_error.is_empty(), game.startup_error)
	ui = scene.get_node("MainUI")
	assert(ui.ally_panel.companion_cards.size() == 2)
	for i in 2:
		var view: CompanionCard = ui.ally_panel.companion_cards[i]
		var member := game.companions[i]
		assert(view.portrait_card.portrait_frame.texture.resource_path == "res://assets/UI-player-level-%d.webp" % (i + 2))
		assert(view.portrait_card.portrait.texture.resource_path == member.definition.portrait)
		assert(view.slots.size() == member.traits.size())
		for slot in view.slots.size():
			assert(view.slots[slot].trait_data == member.traits[slot])
			assert(view.slots[slot].runtime_key == BattleSimulation.trait_key(0, i, slot))
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/battle-realm-companions.png")
	var companion: CompanionCard = ui.ally_panel.companion_cards[0]
	companion.companion.cultivation_rank_id = "base.cultivation.golden_core"
	companion.portrait_card.refresh(companion.companion)
	assert(companion.portrait_card.portrait_frame.texture.resource_path == "res://assets/UI-player-level-4.webp")
	scene.queue_free()
	await settle()
	print("PASS: production battle, six realm changes, enemy frame, two companions and four trait slots.")
	quit()
