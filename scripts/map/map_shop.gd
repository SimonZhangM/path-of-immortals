class_name MapShop
extends RefCounted

const PAGE_SIZE := 8
const MAX_QUANTITY := 999
const RULES_PATH := "res://data/shops/trade_rules.json"
const PRICES_PATH := "res://data/shops/item_base_prices.json"
const Stock = preload("res://scripts/map/map_shop_stock.gd")
var definition: Dictionary = {}
var profile: Dictionary = {}
var pricing := MapTradePricing.new()
var monthly_material_quantity := 50
var material_ids: Array[String] = []
var book_products: Dictionary = {}

func load_catalog(path: String, state: MapLoadoutState) -> String:
	if not FileAccess.file_exists(path): return "商铺商品配置不存在。"
	return configure(JSON.parse_string(FileAccess.get_file_as_string(path)),state)

func configure(raw: Variant, state: MapLoadoutState, trade_rules: Variant = null, base_prices: Variant = null) -> String:
	if not raw is Dictionary or not raw.get("id") is String or not raw.id.begins_with("base.shop."): return "商铺标识无效。"
	for key in ["title","description"]:
		if not raw.get(key) is String or raw[key].is_empty(): return "商铺文案缺失。"
	if not raw.get("crafting_tab",false) is bool: return "生产页签开关无效。"
	if raw.has("enhancement_service"):
		var service: Variant = raw.enhancement_service
		if service not in ["blacksmith", "sect"] or not raw.get("crafting_tab",false): return "强化服务配置无效。"
		if raw.get("profile", "") != "base.shop_profile."+str(service): return "强化服务与商铺类型不符。"
	if raw.has("crafting_label") and (not raw.crafting_label is String or raw.crafting_label.strip_edges().is_empty()): return "生产页签名称无效。"
	if raw.has("leave_label") and (not raw.leave_label is String or raw.leave_label.strip_edges().is_empty()): return "商铺离开按钮文案无效。"
	if trade_rules == null: trade_rules = JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH))
	if base_prices == null: base_prices = JSON.parse_string(FileAccess.get_file_as_string(PRICES_PATH))
	if not trade_rules is Dictionary or not trade_rules.get("profiles") is Dictionary: return "商铺经营范围配置无效。"
	if not WorldCalendar.integer_between(trade_rules.get("monthly_material_quantity", 50), 1, MAX_QUANTITY): return "材料月度库存数量无效。"
	if not raw.get("profile") is String or not trade_rules.profiles.has(raw.profile): return "商铺经营类型不存在。"
	var candidate_profile: Variant = trade_rules.profiles[raw.profile]
	if not candidate_profile is Dictionary or not candidate_profile.get("categories") is Array or candidate_profile.categories.is_empty() or candidate_profile.categories.size()>4: return "商铺必须配置一至四个分类。"
	var categories := {}
	var inventory_categories := {}
	for category: Variant in candidate_profile.categories:
		if not category is Dictionary or not category.get("id") is String or category.id.is_empty() or category.id=="all" or categories.has(category.id): return "商铺分类无效或重复。"
		if not category.get("label") is String or category.label.is_empty() or not category.get("inventory_categories") is Array: return "商铺分类名称或映射无效。"
		for inventory_category: Variant in category.inventory_categories:
			if not inventory_category is String or inventory_category.is_empty(): return "商铺库存分类映射无效或重复。"
			var subs: Variant = category.get("subcategories",[""])
			if not subs is Array or subs.is_empty(): return "商铺细分类映射无效。"
			for sub: Variant in subs:
				if not sub is String: return "商铺细分类映射无效。"
				var mapping: String = inventory_category+"/"+sub
				if inventory_categories.has(mapping) or inventory_categories.has(inventory_category+"/"): return "商铺库存分类映射无效或重复。"
				if sub.is_empty() and inventory_categories.keys().any(func(key): return String(key).begins_with(inventory_category+"/")): return "商铺库存分类映射无效或重复。"
				inventory_categories[mapping] = category.id
		categories[category.id] = true
	var candidate_pricing := MapTradePricing.new()
	var pricing_error := candidate_pricing.configure(trade_rules.get("pricing"),base_prices)
	if not pricing_error.is_empty(): return pricing_error
	for id: String in base_prices.prices:
		if not state.records.has(id): return "基准价引用了未知物品。"
	if raw.has("purchase_discount"):
		var discount: Variant = raw.purchase_discount
		if not discount is Dictionary or not WorldCalendar.integer_between(discount.get("factor_bps"),1,MapTradePricing.BPS-1): return "商铺购买优惠倍率无效。"
		if discount.has("dialogue_unlock_flag") and not NpcDialogueActions.valid_dialogue_fact(discount.dialogue_unlock_flag): return "商铺优惠对话解锁标记无效。"
		for key in ["label","tooltip"]:
			if not discount.get(key) is String or discount[key].strip_edges().is_empty(): return "商铺购买优惠说明缺失。"
		if not discount.get("item_ids") is Array or discount.item_ids.is_empty(): return "商铺购买优惠物品清单无效。"
		var discounted_ids := {}
		for id: Variant in discount.item_ids:
			if not id is String or not state.records.has(id) or discounted_ids.has(id): return "商铺购买优惠物品不存在或重复。"
			discounted_ids[id] = true
	if not raw.get("products") is Array: return "商铺商品列表无效。"
	if raw.has("monthly_stock"):
		var policy: Variant = raw.monthly_stock
		if not policy is Dictionary or not policy.get("categories") is Array or policy.categories.is_empty(): return "月度货架分类无效。"
		var seen_stock := {}
		for key: Variant in policy.categories:
			if not key is String or not categories.has(key) or seen_stock.has(key): return "月度货架分类无效。"
			for category: Dictionary in candidate_profile.categories:
				if category.id == key and category.inventory_categories.any(func(item_cat): return item_cat in Stock.MATERIAL_CATEGORIES):
					return "材料不可纳入装备月度货架分类。"
			seen_stock[key] = true
		for key in ["mortal_quotas", "cultivator_quotas"]:
			if not policy.get(key) is Array or policy[key].size() != 3: return "月度货架配额无效。"
			for amount: Variant in policy[key]:
				if not WorldCalendar.integer_between(amount, 0, 16): return "月度货架配额无效。"
		if int(policy.mortal_quotas[0]) != 0: return "凡人低阶月度配额必须为0。"
	var ids := {}
	var candidate_material_ids: Array[String] = []
	for row: Variant in raw.products:
		if not row is Dictionary or not row.get("item_id") is String or not state.records.has(row.item_id) or ids.has(row.item_id): return "商铺商品不存在或重复。"
		if not row.get("category") is String or not categories.has(row.category): return "商品不在商铺经营范围内。"
		if _category_for_profile(candidate_profile,state.records[row.item_id])!=row.category: return "商品分类与物品不符。"
		if row.has("fixed_buy_price") and not WorldCalendar.integer_between(row.fixed_buy_price,1,MapTradePricing.MAX_BASE_PRICE): return "商品指定售价无效。"
		if row.has("required_purchase_realm") and (not row.required_purchase_realm is String or state.registry.get_cultivation(row.required_purchase_realm).is_empty()): return "商品购买境界无效。"
		# Do not accept the ambiguous old `price` field as a new base price.
		if row.has("price"): return "请区分基准价与暂定成交价。"
		if row.has("preview_buy_price"):
			if raw.get("provisional")!=true or not WorldCalendar.integer_between(row.preview_buy_price,1,MapTradePricing.MAX_BASE_PRICE) or not MapTradePricing.valid_factor(raw.get("preview_buy_factor_bps")): return "暂定商品价格无效。"
		ids[row.item_id] = true
		if state.records[row.item_id].category in Stock.MATERIAL_CATEGORIES: candidate_material_ids.append(row.item_id)
	var groups := {}
	var books := {}
	if raw.has("monthly_books"):
		if not raw.has("monthly_stock") or not categories.has("material") or not candidate_material_ids.is_empty(): return "功法货架需替换原材料栏。"
		groups = Stock.book_groups(raw.monthly_books, state.registry.library.books)
		if groups.is_empty(): return "七系功法货架配置无效。"
		for group: Array in groups.values():
			for id: String in group:
				if state.records.get(id, {}).get("category") != "book" or ids.has(id): return "功法书缺失或重复。"
				books[id] = {"item_id":id, "category":"book", "fixed_buy_price":int(raw.monthly_books.price)}
	definition = raw.duplicate(true)
	definition.erase("book_groups")
	if not groups.is_empty(): definition.book_groups = groups
	book_products = books
	profile = candidate_profile.duplicate(true)
	pricing = candidate_pricing
	monthly_material_quantity = int(trade_rules.get("monthly_material_quantity", 50))
	material_ids = candidate_material_ids
	return ""

func categories(selling := false) -> Array:
	var result: Array = profile.get("categories",[]).duplicate(true)
	if not selling and not book_products.is_empty():
		for tab: Dictionary in result:
			if tab.id == "material":
				tab.merge({"id":"book", "label":"功法", "inventory_categories":["book"]}, true)
	return result

# Scope is independent of stocked products, and is not permission to sell an
# equipped/favorite/quest item. Actual sale protection belongs to the transaction.
func category_for(record: Dictionary) -> String:
	if book_products.has(record.get("id", "")): return "book"
	return _category_for_profile(profile,record)

static func _category_for_profile(scope: Dictionary, record: Dictionary) -> String:
	for category: Dictionary in scope.get("categories",[]):
		if record.get("category","") in category.inventory_categories and (not category.has("subcategories") or record.get("subcategory","") in category.subcategories): return category.id
	return ""

func buy_unit_price(item_id: String) -> int:
	return int(buy_quote(item_id).get("unit_price",-1))

func buy_quote(item_id: String, quantity := 1) -> Dictionary:
	if quantity<1 or quantity>MAX_QUANTITY: return {}
	var row := product(item_id)
	if row.is_empty(): return {}
	var original := pricing.buy_unit_price(item_id,int(row.get("preview_buy_price",0)),int(definition.get("preview_buy_factor_bps",15000)))
	if row.has("fixed_buy_price"): original = int(row.fixed_buy_price)
	if original<0: return {}
	var discount: Dictionary = definition.get("purchase_discount",{})
	var discounted: bool = item_id in discount.get("item_ids",[])
	var factor: int = int(discount.factor_bps) if discounted else MapTradePricing.BPS
	# Unit price is a single-item quote. Round the whole order separately, never
	# multiply the already rounded discounted unit price (6 * 10 * .8 = 48).
	return {"original_unit":original,"original_total":original*quantity,"discounted":discounted,
		"unit_price":MapTradePricing._round_ratio(original*factor,MapTradePricing.BPS,true),
		"total":MapTradePricing._round_ratio(original*quantity*factor,MapTradePricing.BPS,true)}

func products(category := "all", state: MapLoadoutState = null) -> Array:
	var rows: Array = definition.get("products",[])
	if category in ["all", "book"] and not book_products.is_empty(): rows = rows + book_products.values()
	return rows.filter(func(row): return (category=="all" or row.category==category) and (state==null or (state.ordinary_acquisition_allowed(row.item_id) and available_quantity(state, row.item_id)>0))).duplicate(true)

func monthly_item(item_id: String) -> bool:
	return book_products.has(item_id) or product(item_id).get("category", "") in definition.get("monthly_stock", {}).get("categories", [])

func monthly_material(item_id: String) -> bool:
	return item_id in material_ids

func uses_monthly_stock() -> bool:
	return definition.has("monthly_stock") or not material_ids.is_empty()

func available_quantity(state: MapLoadoutState, item_id: String) -> int:
	if product(item_id).is_empty(): return 0
	if not purchase_realm_allowed(state, item_id): return 0
	if monthly_material(item_id):
		var material_stock := _current_stock(state)
		return maxi(0, monthly_material_quantity - int(material_stock.get("material_purchases", {}).get(item_id, 0)))
	if not monthly_item(item_id): return MAX_QUANTITY
	var stock: Dictionary = state.shop_stocks.get(definition.id, {})
	if stock.get("month", -1) != Stock.month(state.calendar): return 0
	if book_products.has(item_id) and item_id not in Stock.books_for_month(definition, int(stock.month)): return 0
	return 1 if item_id in stock.get("items", []) and item_id not in stock.get("sold", []) else 0

func purchase_realm_allowed(state: MapLoadoutState, item_id: String) -> bool:
	var required: String = product(item_id).get("required_purchase_realm", "")
	if required.is_empty(): return true
	return int(state.registry.get_cultivation(state.cultivation_rank_id).get("order", -1)) >= int(state.registry.get_cultivation(required).get("order", 0))

func ensure_stock(state: MapLoadoutState, save_path: String) -> String:
	if not uses_monthly_stock(): return ""
	var current: Dictionary = state.shop_stocks.get(definition.id, {})
	if current.get("month", -1) == Stock.month(state.calendar) and (material_ids.is_empty() or current.has("material_purchases")) and not _needs_books(current): return ""
	var next := state.snapshot()
	if not next.has("shop_stocks"): next.shop_stocks = {}
	next.shop_stocks[definition.id] = _current_stock(state)
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var candidate: MapLoadoutState = prepared.state
	var error := candidate.restore(next)
	if error.is_empty(): error = MapLoadoutStore.save(candidate, save_path)
	if error.is_empty(): error = state.restore(candidate.snapshot())
	return error

func _needs_books(stock: Dictionary) -> bool:
	if book_products.is_empty(): return false
	var stocked: Array = stock.get("items", []).filter(func(id): return id.begins_with("base.cultivation_book."))
	return stocked != Stock.books_for_month(definition, int(stock.get("month", -1)))

func _current_stock(state: MapLoadoutState) -> Dictionary:
	var current: Dictionary = state.shop_stocks.get(definition.id, {})
	if current.get("month", -1) == Stock.month(state.calendar):
		var migrated := current.duplicate(true)
		if not migrated.has("material_purchases"): migrated.material_purchases = {}
		if _needs_books(migrated):
			# Replace only the old random book selection. Keep equipment, purchases
			# and sold flags for titles still on this month's shelf.
			migrated.items = migrated.items.filter(func(id): return not state.registry.library.books.has(id))
			Stock.append_books(migrated, definition, state.calendar)
			migrated.sold = migrated.sold.filter(func(id): return id in migrated.items)
		return migrated
	var rank := int(state.registry.get_cultivation(state.cultivation_rank_id).get("order", 0))
	var seed_value := hash("%s:%d:%d" % [definition.id, Stock.month(state.calendar), int(state.calendar.start_day)])
	var eligible := definition.duplicate(true)
	eligible.products=eligible.products.filter(func(row): return state.ordinary_acquisition_allowed(row.item_id) and purchase_realm_allowed(state,row.item_id))
	return Stock.generate(eligible, state.records, rank, state.calendar, seed_value)

func product(item_id: String) -> Dictionary:
	if book_products.has(item_id): return book_products[item_id].duplicate()
	for row: Dictionary in definition.get("products",[]):
		if row.item_id == item_id: return row.duplicate()
	return {}

# Scope is independent of stock and of price readiness.
# Only loose, carried units are counted; board placements and warehouses stay out.
func _sale_allowed(state: MapLoadoutState, item_id: String) -> bool:
	if book_products.has(item_id): return false
	var record: Dictionary = state.records.get(item_id,{})
	if category_for(record).is_empty(): return false
	if record.get("favorite",false): return false
	var tool_sale: bool = record.get("gathering_tool", {}).get("sellable", false)
	if not tool_sale and (record.get("key_item",false) or record.get("category","") in ["key","quest"]): return false
	return record.get("board_layout","")!=state.board.id

func sale_items(state: MapLoadoutState, category := "all") -> Array:
	var rows: Array = []
	for entry: Dictionary in state.storage.entries():
		var record: Dictionary = state.records.get(entry.item_id,{})
		var shop_category := category_for(record)
		if shop_category.is_empty() or (category!="all" and shop_category!=category): continue
		if not _sale_allowed(state,entry.item_id): continue
		if entry.units.is_empty(): continue
		rows.append({"item_id":entry.item_id,"category":shop_category,"quantity":entry.units.size(),"storage_id":entry.instance_id,"enhancement_level":EquipmentEnhancement.level(entry)})
	rows.sort_custom(func(a: Dictionary,b: Dictionary):
		var a_time: int = int(state.records[a.item_id].get("acquired_at",0))
		var b_time: int = int(state.records[b.item_id].get("acquired_at",0))
		if a_time!=b_time: return a_time>b_time
		if a.item_id!=b.item_id: return a.item_id<b.item_id
		var a_level: int = int(a.get("enhancement_level",0))
		var b_level: int = int(b.get("enhancement_level",0))
		if a_level!=b_level: return a_level<b_level
		return str(a.get("storage_id",""))<str(b.get("storage_id",""))
	)
	return rows

func sell(state: MapLoadoutState, item_id: String, quantity: int, save_path: String, storage_id := "") -> String:
	if quantity<1 or quantity>MAX_QUANTITY: return "出售数量无效。"
	if state.inventory.locked: return "当前不能出售。"
	if not _sale_allowed(state,item_id): return "此物品不在收购范围内或受到出售保护。"
	var units: Array[String] = []
	for entry: Dictionary in state.storage.entries():
		if entry.item_id==item_id and (entry.instance_id == storage_id if not storage_id.is_empty() else EquipmentEnhancement.level(entry) == 0):
			for unit: Dictionary in entry.units: units.append(unit.id)
	if quantity>units.size(): return "储物袋内可出售数量不足，请重新选择。"
	var price := pricing.sell_unit_price(item_id)
	if price<0: return "此物品尚未定价。"
	var total := price*quantity
	if not state.can_credit_stones(total): return "出售所得超出存档整数范围。"
	var next := state.snapshot()
	# Remove from the tail so partial sales preserve the surviving bucket's storage_id.
	for unit_id: String in units.slice(units.size()-quantity):
		next.owned_units.erase(unit_id)
		next.unit_enhancements.erase(unit_id)
	next.spirit_stones += total
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var candidate: MapLoadoutState = prepared.state
	var error := candidate.restore(next, true)
	if error.is_empty(): error = MapLoadoutStore.save(candidate,save_path)
	if not error.is_empty(): return error
	# Removing concrete carried units cannot sell equipped/warehoused copies.
	# Publish money and ownership together only after the atomic write succeeds.
	error = state.restore(candidate.snapshot())
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(state,save_path,"trade_sell")
	return error

func purchase(state: MapLoadoutState, item_id: String, quantity: int, save_path: String) -> String:
	if not state.ordinary_acquisition_allowed(item_id): return "此关键物品当前无法购买。"
	if not purchase_realm_allowed(state, item_id): return "尚未达到此商品要求的购买境界。"
	# Price and item identity come from validated content, never from a UI total.
	var row := product(item_id)
	if row.is_empty() or quantity<1 or quantity>MAX_QUANTITY: return "商品或购买数量无效。"
	if state.inventory.locked: return "当前不能购买。"
	if quantity > available_quantity(state, item_id): return "本期库存不足或已售罄，请下月再来。"
	var quote := buy_quote(item_id,quantity)
	if quote.is_empty(): return "此物品尚未定价。"
	var total: int = quote.total
	if state.spirit_stones < total: return "灵石不足，还差%d灵石。" % (total-state.spirit_stones)
	if state.purchase_serial>=1000000000: return "交易流水已达上限。"
	var next := state.snapshot()
	next.spirit_stones -= total
	next.purchase_serial += 1
	if monthly_material(item_id):
		if not next.has("shop_stocks"): next.shop_stocks = {}
		next.shop_stocks[definition.id] = _current_stock(state)
		var purchases: Dictionary = next.shop_stocks[definition.id].material_purchases
		purchases[item_id] = int(purchases.get(item_id, 0)) + quantity
	if monthly_item(item_id):
		if not next.has("shop_stocks"): next.shop_stocks = {}
		if not next.shop_stocks.has(definition.id): next.shop_stocks[definition.id] = _current_stock(state)
		if not next.shop_stocks[definition.id].sold.has(item_id):
			next.shop_stocks[definition.id].sold.append(item_id)
	for index in quantity:
		var id := "purchase.%d.%d" % [int(next.purchase_serial),index]
		if next.owned_units.has(id): return "交易流水冲突，未扣款。"
		next.owned_units[id] = item_id
	var prepared := MapLoadoutStore.candidate(state)
	if not prepared.error.is_empty(): return prepared.error
	var candidate: MapLoadoutState = prepared.state
	var error := candidate.restore(next, true)
	if error.is_empty(): error = MapLoadoutStore.save(candidate,save_path)
	if not error.is_empty(): return error
	# Money and item ownership commit in one save; a failed write publishes neither.
	error = state.restore(candidate.snapshot())
	if error.is_empty(): preload("res://scripts/entry/save_checkpoints.gd").after_action(state,save_path,"trade_buy")
	return error
