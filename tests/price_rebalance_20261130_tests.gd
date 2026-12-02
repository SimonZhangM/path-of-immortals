extends SceneTree

var checks := 0
var failures := 0
const TOOL_IDS := ["base.map_item.qingbing_yaochan", "base.map_item.wutie_kuanggao"]
const Tools = preload("res://scripts/map/map_gathering_tools.gd")
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(label)
func read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
func count(state: MapLoadoutState, id: String) -> int:
	var total := 0
	for entry: Dictionary in state.storage.entries():
		if entry.item_id == id: total += entry.units.size()
	return total

func run() -> void:
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "base registry loads")
	var made := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(made.error.is_empty(), "actual full catalog loads: " + made.error)
	if not made.error.is_empty(): quit(1); return
	var state: MapLoadoutState = made.state
	var prices: Dictionary = read("res://data/shops/item_base_prices.json")
	var pricing := MapTradePricing.new()
	check(pricing.configure(read("res://data/shops/trade_rules.json").pricing,prices).is_empty(), "current trade rules valid")
	var ledger: Dictionary = read("res://docs/sources/price-rebalance-20261130.json")
	check(ledger.changes.size() == 163, "complete 163 item revision")
	for row: Dictionary in ledger.changes:
		var value := int(row.new)
		check(prices.prices[row.id] == value, "base price " + row.id)
		check(pricing.buy_unit_price(row.id) == ceili(value * 1.5), "buy ratio " + row.id)
		check(pricing.sell_unit_price(row.id) == floori(value * 0.5), "sell ratio " + row.id)
		if row.category in ["weapon","armor","artifact"]:
			check(value == floori(float(row.old) / 4 + 0.5), "half-up equipment price " + row.id)
		elif row.category == "pill": check(value == int(row.old) / 2, "pill half " + row.id)
	var beasts := 0
	for record: Dictionary in state.records.values():
		if record.category == "beast" and record.quality in ["下品","凡品"]:
			beasts += 1
			check(prices.prices.get(record.id) == (5 if record.quality == "下品" else 10), "resolved beast grade " + record.id)
	check(beasts == 52, "31 lower and 21 ordinary beast materials")
	var shop := MapShop.new()
	check(shop.load_catalog("res://data/shops/qingshizhen_shop.json",state).is_empty(), "actual shop loads")
	state.spirit_stones = 1000
	var path := "res://artifacts/price-rebalance-20261130/transaction-%d.json" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	for id: String in TOOL_IDS:
		check(not shop.product(id).has("fixed_buy_price"), "no fixed price " + id)
		check(shop.buy_unit_price(id) == 30 and shop.pricing.sell_unit_price(id) == 10, "tool quotes 30/10")
		var balance := state.spirit_stones
		var quantity := count(state,id)
		var used := state.storage_used_slots()
		check(shop.purchase(state,id,1,path).is_empty(), "actual purchase " + id)
		check(state.spirit_stones == balance - 30 and count(state,id) == quantity + 1, "purchase settlement")
		check(state.storage_used_slots() == used, "tool remains capacity free")
		check(shop.sale_items(state).any(func(r): return r.item_id == id), "tool visible for sale")
		state.records[id].favorite = true
		check(not shop._sale_allowed(state,id), "favorite still protected")
		state.records[id].favorite = false
		check(shop.sell(state,id,1,path).is_empty(), "actual tool sale")
		check(state.spirit_stones == balance - 20 and count(state,id) == quantity, "sale credits ten and removes one")
		check(shop.pricing.set_factors(20000,7500).is_empty(), "change general factors")
		check(shop.buy_unit_price(id) == 40 and shop.pricing.sell_unit_price(id) == 15, "tool follows general factors")
		shop.pricing.set_factors(15000,5000)
	for id: String in ["base.map_item.fishing_net","base.map_item.hugen_lingchan","base.map_item.lieyan_linggao"]:
		check(not shop._sale_allowed(state,id), "other key items remain protected " + id)
	check(not prices.prices.has("base.map_item.fishing_net"), "no price assigned to quest net")
	var bad: Dictionary = state.records[TOOL_IDS[0]].duplicate(true)
	bad.gathering_tool.sellable = "yes"
	check(not Tools.valid_definition(bad), "invalid tool-sale switch rejected")
	var loaded: MapLoadoutState = MapLoadoutStore.candidate(state).state
	check(MapLoadoutStore.load_into(loaded,path).is_empty(), "saved transactions reload")
	check(loaded.spirit_stones == state.spirit_stones, "reloaded balance exact")
	print("PRICE REBALANCE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
