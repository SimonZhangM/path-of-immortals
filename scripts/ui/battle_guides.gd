extends Node
## Installed only on a real map encounter. No calls into simulation time.
const Overlay = preload("res://scripts/ui/guide_overlay.gd")
var guide := Overlay.new()
var ui
var manager: GameManager
var trial := false
var _introduced := false
var _offered := false

func bind_battle(view: Control, memory: Overlay.Memory, is_trial: bool) -> void:
	ui = view
	manager = ui.manager
	trial = is_trial
	guide.memory = memory
	ui.add_child(guide)
	manager.battle_started.connect(_started)
	manager.inventory_changed.connect(_watch_board)
	manager.battle_review_requested.connect(_reviewed)
	ui._retreat_dialog.visibility_changed.connect(_result_visibility)
	_watch_board()

func _watch_board() -> void:
	if manager._durable_loadout != null and manager._durable_loadout.board.id != "base.board.bag":
		guide.memory.remember("xiaolan")

func _started() -> void:
	guide.memory.remember("battle")
	guide.dismiss()
	set_process(false)

func _reviewed() -> void:
	if ui.replay_active:
		guide.memory.remember("review")
		guide.dismiss()

func _result_visibility() -> void:
	if not ui._retreat_dialog.visible:
		guide.dismiss()
		return
	set_process(true)

func _process(_delta: float) -> void:
	if not ui.is_visible_in_tree() or MapPresentation.transitioning or manager.simulation == null: return
	if ui.blocks_battle_shortcuts() or manager.adjustment_open or (ui._log_panel != null and ui._log_panel.visible):
		if guide.key == "battle": guide.dismiss("seen")
		else: guide.dismiss()
		return
	var state := manager.simulation.state
	if state.phase == GameState.Phase.PREPARATION:
		if _introduced or not guide.memory.available("battle") or ui._battle_button.disabled: return
		var ally: TeamPanel = ui.ally_panel
		var enemy: TeamPanel = ui.enemy_panel
		if ally.cards.is_empty() or enemy.cards.is_empty() or ally.bags.is_empty() or enemy.bags.is_empty(): return
		_introduced = true
		guide.tour("battle",[
			guide.section("双方状态","左边是己方，右边是对手。对照双方的【气血、体力和灵力】，留意战斗中的消耗。",[ally.cards[0].resources,enemy.cards[0].resources],Vector2(.5,.54)),
			guide.section("双方阵盘","下方是双方阵盘。战前可用【置换】更换阵盘。开战后暂停，只能调整盘内的物品。",[ally.bags[0],enemy.bags[0],ui._bag_button],Vector2(.5,.29)),
			guide.section("开始战斗","准备好后点击下方的【战斗开始】。开战后，可以在上方暂停、继续或调整倍速。",[ui._battle_button,ui._pause_button.get_parent()],Vector2(.5,.28))
		])
		return
	if not state.is_finished() or not ui._retreat_dialog.visible:
		guide.dismiss()
		return
	if _offered or manager.free_practice or not guide.memory.available("review"): return
	var timeout := trial and state.finish_reason == "timeout"
	if not timeout and state.finish_reason != "defeat": return
	if ui._review_button.disabled or not ui._review_button.is_visible_in_tree() or ui._retreat_dialog.canvas.modulate.a < .95: return
	_offered = true
	guide.hint("review","点【战斗复盘】查看伤害和触发次数。" if timeout else "点【战斗复盘】查看每件器物的贡献。",[ui._review_button],0,false,"left")
	guide.memory.remember("review","seen")
