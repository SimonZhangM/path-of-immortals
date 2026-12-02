extends SceneTree

var commands := 0
func _initialize() -> void: run.call_deferred()
func settle() -> void:
	for i in 4: await process_frame

func record_win(state: MapLoadoutState, enemy: Dictionary, battle_id: String) -> void:
	var rolls := []
	rolls.resize(enemy.get("loot", []).size())
	rolls.fill(0.99)
	var result := BattleLoot.candidate(state, enemy, battle_id, rolls)
	assert(result.error.is_empty())
	assert(state.restore(result.snapshot).is_empty())

func check_wins(state: MapLoadoutState, boar: Dictionary) -> int:
	var early := state.registry.get_enemy("base.enemy.xiwenlingyuan")
	var guard := state.registry.get_enemy("base.enemy.yanbilingyuan_huguo")
	var den := state.registry.get_enemy("base.enemy.yanbilingyuan_shouxue")
	state.growth = CultivationGrowth.initial(0)
	state.battle_rewards["legacy"] = {"enemy_id": boar.id, "drops": []}
	record_win(state, boar, "mortal")
	assert(not BattleLoot._outranks_enemy(state, early))
	state.growth = CultivationGrowth.initial(1)
	assert(BattleLoot.intimidation_wins(state.battle_rewards, boar.id) == 0)
	for i in 4:
		record_win(state, boar, "boar-%d" % i)
	state.growth.layer = 3
	record_win(state, early, "promoting-battle")
	CultivationGrowth.award(state.growth, CultivationGrowth.target(state.growth))
	assert(state.growth.layer == 4)
	record_win(state, early, "promoting-battle")
	assert(BattleLoot.intimidation_wins(state.battle_rewards, early.id) == 0)
	record_win(state, early, "after-promotion")
	assert(BattleLoot.intimidation_wins(state.battle_rewards, early.id) == 1)
	state.growth.layer = 6
	record_win(state, guard, "same-phase")
	state.growth.layer = 7
	record_win(state, guard, "fruit")
	record_win(state, den, "den")
	assert(BattleLoot.intimidation_wins(state.battle_rewards, guard.id) == 2)
	assert(BattleLoot.intimidation_wins(state.battle_rewards, den.id) == 2)
	var late := guard.duplicate()
	late.cultivation_stage = "后期"
	state.growth.layer = 9
	assert(not BattleLoot._outranks_enemy(state, late))
	state.growth.layer = 10
	assert(BattleLoot._outranks_enemy(state, late) and BattleLoot._outranks_enemy(state, early))
	late.cultivation_stage = "圆满"
	assert(not BattleLoot._outranks_enemy(state, late))
	assert(not BattleLoot._outranks_enemy(state, {}))
	var malformed := state.battle_rewards.duplicate(true)
	malformed.legacy.intimidation_win = "true"
	assert(not BattleLoot.validate_receipts(malformed, state.records, state.registry))
	var path := "user://test-intimidation-%d.json" % Time.get_ticks_usec()
	assert(MapLoadoutStore.save(state, path).is_empty())
	state.battle_rewards.clear()
	assert(MapLoadoutStore.load_into(state, path).is_empty())
	assert(BattleLoot.intimidation_wins(state.battle_rewards, early.id) == 1)
	assert(BattleLoot.intimidation_wins(state.battle_rewards, guard.id) == 2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return BattleLoot.intimidation_wins(state.battle_rewards, boar.id)

func run() -> void:
	create_timer(15).timeout.connect(func(): quit(2))
	root.size = Vector2i(2560,1440)
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var registry := ContentRegistry.new()
	assert(registry.load_base_content())
	var model := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	assert(model.error.is_empty())
	var event: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_events/qingshihewan_cliff_encounter.json"))
	var enemy := PartyMemberState.new(registry.get_enemy(event.enemy_id),registry)
	enemy.equip_definition_loadout()
	var dialog := MapEncounterDialog.new()
	root.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.intimidate_requested.connect(func(): commands+=1)
	dialog.present(event,enemy)
	await settle()
	assert(dialog.intimidate_button.disabled and dialog.action_cards[2].disabled)
	assert(dialog.disabled_masks[2].visible and not dialog.disabled_masks[0].visible and not dialog.disabled_masks[1].visible)
	assert(dialog.disabled_masks[2].get_global_rect().encloses(dialog.action_cards[2].get_global_rect()))
	assert(dialog.disabled_masks[2].get_theme_stylebox("panel").bg_color==Color(0.09,0.09,0.09,0.68))
	assert(dialog.intimidate_button.tooltip_text=="暂未开放\n威压要求：胜利0/3次，且高一等级。")
	dialog.present(event,enemy,check_wins(model.state, enemy.definition))
	assert(dialog.action_cards[2].tooltip_text=="暂未开放\n威压要求：胜利4/3次，且高一等级。")
	assert(dialog.intimidate_button.tooltip_text==dialog.action_cards[2].tooltip_text)
	dialog.select_action(2)
	dialog.activate_action(2)
	dialog.intimidate_button.pressed.emit()
	dialog.action_cards[2].pressed.emit()
	assert(dialog.selected_index==-1 and commands==0)
	assert(not dialog.selection_frames[2].visible and dialog.intimidate_button.texture_hover==dialog._idle_textures[2])
	dialog.set_busy(true)
	dialog.set_busy(false)
	assert(dialog.intimidate_button.disabled and not dialog.fight_button.disabled and not dialog.retreat_button.disabled)
	dialog.select_action(1)
	assert(dialog.selected_index==1 and dialog.selection_frames[1].visible)
	dialog.present(event,enemy)
	assert(dialog.intimidate_button.disabled and dialog.selected_index==-1)
	assert(dialog.intimidate_button.tooltip_text=="暂未开放\n威压要求：胜利0/3次，且高一等级。")
	for slot in dialog.loot_slots: slot.tooltip_text=""
	await settle()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/encounter-intimidate-disabled.png")
	dialog.queue_free()
	await settle()
	for node in root.find_children("*","AudioStreamPlayer",true,false):
		node.stop()
		node.stream=null
	print("INTIMIDATION: realm and phase thresholds, promotion, species, retry, legacy receipts, save/reload and encounter tooltips passed")
	quit()
