extends SceneTree

const BATTLE = preload("res://scenes/main/main.tscn")
const RANKS := ["mortal", "qi_refining", "foundation", "golden_core", "nascent_soul", "spirit_transformation"]

func _initialize() -> void:
	run.call_deferred()

func settle() -> void:
	for i in 6:
		await process_frame

func run() -> void:
	create_timer(45).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0, true)
	var scene := BATTLE.instantiate()
	var game: GameManager = scene.get_node("GameManager")
	game.loadout_save_path = ""
	root.add_child(scene)
	await settle()
	assert(game.startup_error.is_empty(), game.startup_error)
	var ui = scene.get_node("MainUI")
	assert(ui.ally_panel.companion_cards.is_empty())
	var hero: PartyMemberCard = ui.ally_panel.cards[0]
	var enemy: PartyMemberCard = ui.enemy_panel.cards[0]
	for i in RANKS.size():
		var id: String = "base.cultivation." + RANKS[i]
		assert(game.party[0].set_cultivation_rank(id))
		hero.refresh(game.party[0])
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
