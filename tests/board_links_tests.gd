extends SceneTree
const Links = preload("res://scripts/simulation/board_links.gd")
const Hints = preload("res://scripts/presentation/board_link_hints.gd")
const PREFIX := "base.map_item."
var registry := ContentRegistry.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func bag(rows: Array, grid := Vector2i(4,4)) -> InventoryState:
	var inventory := InventoryState.new(registry, grid)
	for r: Array in rows:
		check(inventory.add_item(r[0], PREFIX + r[1], Vector2i(r[2],r[3])), "fixture " + r[0])
	return inventory

func run() -> void:
	check(registry.load_base_content(), "load game data")
	var created := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(created.error.is_empty(), "live catalog")
	sets()
	positions()
	print("BOARD LINKS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func sets() -> void:
	var inv := bag([["body","coarse_cloth_armor",1,0],["arm","t01_0014",2,0],["leg","t01_0015",2,2]], Vector2i(3,3))
	var original := inv.get_instances()
	var start := Links.inspect(inv,registry)
	var leg := inv.get_instance("leg")
	var options := Links.candidates(inv,registry,start,leg,true)
	check(not start.rows.body.active and start.rows.body.count == 1, "diagonals do not count")
	check(options.has(Rect2i(2,1,1,1)) and options.has(Rect2i(1,2,1,1)) and not options.has(Rect2i(2,0,1,1)), "only empty neighbors are suggested")
	var trial := Links.trial(inv,leg,true,Vector2i(2,1),"place")
	var full := Links.inspect(trial,registry)
	check(inv.get_instances() == original and inv.revision == 3, "trial has no live side effects")
	check(Links.gained(start,full).size() == 1 and Links.gained(full,full).is_empty(), "only a new set flashes")
	var body := trial.get_instance("body")
	check(not Links.candidates(trial,registry,full,body,true).has(Rect2i(1,1,1,2)), "do not recommend breaking the arm link")
	check(trial.can_move("body",Vector2i(1,1)), "weaker position still legal")
	check(Hints.describe(start,full,Links.relevant(full,"leg"),"leg").contains("6 → 8"), "gain from moving the existing leg")
	var helmet := {"item_id":PREFIX+"old_iron_helmet","instance_id":"helm","units":[{"id":"helm","uses_left":0}]}
	var replaced := Links.inspect(Links.trial(trial,helmet,false,Vector2i(2,1),"swap"),registry)
	check(not replaced.rows.has("leg") and replaced.rows.has("helm") and Hints.describe(full,replaced,[],"helm").contains("8 → 6"), "replacement forecasts set loss")
	var removed := Links.inspect(Links.trial(trial,leg,true,Vector2i.ZERO,"return"),registry)
	check(Hints.describe(removed,full,Links.relevant(full,"leg"),"leg").contains("5 → 8（联动+2）"), "body and link gains separated")
	var swap := Links.trial(trial,leg,true,Vector2i(2,0),"swap")
	check(swap.item_at(Vector2i(2,1)) == "arm" and Links.inspect(swap,registry).rows.body.active, "both sides move in a board swap")
	var leather := bag([["body","t01_0055",1,0],["arm","t01_0064",0,0],["arm2","t01_0064",0,1]])
	check(Links.inspect(leather,registry).rows.body.count == 1, "duplicate armor slots")
	check(leather.add_item("shoulder", PREFIX+"t01_0072",Vector2i(2,0)) and Links.inspect(leather,registry).rows.body.active, "two distinct parts")
	var same := bag([["b","coarse_cloth_armor",2,0],["a","coarse_cloth_armor",0,0],["arm","t01_0014",1,0],["leg","t01_0015",1,1]])
	var winners := Links.relevant(Links.inspect(same,registry),"arm")
	check(winners.size()==1 and winners[0].id=="a", "top-left awarded body only")
	var shield := Links.inspect(bag([["body","addition_tingyupao",1,0],["arm","expansion_tingyuxiu",2,0],["leg","addition_yuwenhutui",2,1]]),registry)
	check(shield.bonus.barrier_capacity == 8 and shield.rows.body.active, "spirit armor")
	var remote := Links.inspect(bag([["iron","t01_0011",0,0],["helm","old_iron_helmet",3,3]]),registry)
	check(remote.rows.helm.active and remote.rows.helm.targets==["iron"] and remote.bonus.capacity==1, "same-board trait")
	check(Hints.describe(remote,remote,Links.relevant(remote,"iron"),"iron").contains("同阵生效"), "reverse match takes priority over a missing set")

func positions() -> void:
	var inv := bag([["flag","expansion_yinbiqi",1,1],["iron","t01_0011",2,0]])
	var before := Links.inspect(inv,registry)
	var flag := inv.get_instance("flag")
	check(Links.candidates(inv,registry,before,flag,true)==[Rect2i(2,2,1,2)], "flag candidate")
	var after := Links.inspect(Links.trial(inv,flag,true,Vector2i(2,2),"place"),registry)
	check(Hints.describe(before,after,Links.relevant(after,"flag"),"flag").contains("8 → 14"), "expected shield")
	var empty := Links.inspect(bag([["flag","expansion_yinbiqi",2,2]]),registry)
	var reverse := Hints.describe(empty,after,Links.relevant(after,"iron"),"iron")
	check(reverse.contains("8 → 14") and reverse.contains("0 → 5"), "new body previews both its own armor and the flag's shield")
	var tool := Links.inspect(bag([["ruler","expansion_tiaoyuanchi",0,0],["sword","qingshi_short_sword",1,0],["ink","expansion_dingweiyan",1,2]]),registry)
	check(Links.relevant(tool,"sword").size()==2 and tool.rows.ruler.active and tool.rows.ink.active, "reverse lookup and side")
	var bow := Links.inspect(bag([["bow","expansion_yizhengong",1,1],["a","t01_0092",0,1],["b","t01_0088",2,1],["c","t01_0087",1,0]]),registry)
	check(bow.rows.bow.count==3 and Hints._amount(bow.rows.bow)==20, "multi-cell artifact counts once with cap")
	var bottle := Links.inspect(bag([["bottle","expansion_chengluping",1,1],["a","t01_0042",0,0],["b","t01_0087",0,1]]),registry)
	check(bottle.rows.bottle.count==1 and Hints._amount(bottle.rows.bottle)==10, "wood only")
	var sides := bag([["boots","expansion_shouyuxue",0,1],["spear","expansion_taxiqiang",0,2]])
	var edge := Links.inspect(sides,registry)
	check(not edge.rows.boots.active and edge.rows.spear.active, "corner differs from edge")
	check(Links.candidates(sides,registry,edge,sides.get_instance("boots"),true).size()==4, "four corners")
	check(Links.candidates(sides,registry,edge,sides.get_instance("spear"),true).is_empty(), "no redundant suggestions in a narrow grid")
