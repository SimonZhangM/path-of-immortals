extends SceneTree
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func shown(grid: BattleStatusIcons) -> Array[String]:
	var result: Array[String] = []
	for child: Control in grid.get_children():
		if child.visible: result.append(child.name)
	return result
func settle() -> void:
	for frame in 8: await process_frame
func run() -> void:
	create_timer(25).timeout.connect(func(): quit(2))
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(2560,1440)
	var registry := ContentRegistry.new()
	check(registry.load_base_content(),"content loads")
	var catalog := MapLoadoutStore.create_state(registry,registry.get_board("base.board.bag"))
	check(catalog.error.is_empty(),"catalog loaded without save")
	var owner := PartyMemberState.new(registry.get_character("base.character.chen_yu"),registry)
	var enemy := PartyMemberState.new(registry.get_enemy("base.enemy.chisong_liaozhu"),registry)
	enemy.definition = enemy.definition.duplicate(true)
	enemy.definition.status_capacity = 40
	var simulation := BattleSimulation.new([owner],[enemy],registry)
	var grid := BattleStatusIcons.new()
	root.add_child(grid)
	grid.configure()
	grid.show_all_for_testing = false
	var rules := simulation.t01
	check(rules.apply_status(owner,"流血",2,enemy,0),"debuff first")
	check(rules.apply_status(owner,"润脉",2,owner,100),"buff second")
	check(rules.apply_status(owner,"附炎",2,owner,100),"same time buff third")
	grid.refresh(owner)
	check(shown(grid) == ["流血","润脉","附炎"],"mixed kinds follow actual event insertion, including same-time order")
	rules.apply_status(owner,"流血",3,enemy,200)
	rules.consume(owner,"流血",2)
	grid.refresh(owner)
	check(shown(grid) == ["流血","润脉","附炎"],"stacking and consuming oldest batch preserve existing icon position")
	rules.consume(owner,"流血",3)
	# Removal and reapplication between two UI frames must still go to the end.
	rules.apply_status(owner,"流血",1,enemy,300)
	grid.refresh(owner)
	check(shown(grid) == ["润脉","附炎","流血"],"reappearing state moves to end even between refreshes")
	rules.consume(owner,"附炎",2)
	grid.refresh(owner)
	check(shown(grid) == ["润脉","流血"],"expired status removed and others keep order")
	grid.show_all_for_testing = true
	grid.refresh(owner)
	check(shown(grid) == [
		"反锋", "生机", "润脉", "附炎", "坚韧", "轻灵", "雷蕴", "免疫",
		"雷盾", "剑幕", "蓄震", "守岳", "破岳", "附灵", "振威符", "护行符",
		"避锋符", "轻身符", "节灵符", "照影符", "燃刃符", "锐意符", "固垣符", "锋痕",
		"流血", "毒蚀", "缠绕", "枯脉", "寒霜", "灼烧", "破甲", "疲惫",
		"重伤", "失衡", "驱散", "雷印", "连环", "麻痹", "冻结", "镇脉",
		"定身"],"test preview retains full reference ordering")
	grid.show_all_for_testing = false
	grid.refresh(owner)
	check(shown(grid) == ["润脉","流血"],"normal mode restores chronological order")
	owner.combat_statuses.clear()
	grid.refresh(owner)
	check(not grid.visible,"empty status grid hides")
	var slot := MapEncounterItemSlot.new()
	slot.show_item(registry.get_item("base.organ.cslz_tusk"))
	check(slot.get_theme_stylebox("panel","TooltipPanel") is StyleBoxEmpty,"encounter source suppresses native tooltip backing/shadow")
	var tip := slot.build_item_tooltip("") as ItemTooltip
	var panel := tip.find_child("SummaryPanel",true,false) as PanelContainer
	check(panel.get_theme_stylebox("panel").shadow_size == 0,"custom item frame has no shadow")
	tip.free()
	slot.free()
	grid.queue_free()
	await settle()
	print("STATUS ORDER / TOOLTIP: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
