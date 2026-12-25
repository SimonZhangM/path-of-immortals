extends RefCounted
## Position requirements only. Availability, costs and actual activations stay in combat.
## Keys are physical instance IDs, including during an exchange.

static func _piece(entry: Dictionary, item: ItemData) -> Dictionary:
	var rule := EquipmentMechanics.config(item)
	var kind := ""
	var direction := String(rule.get("direction", ""))
	var limit := int(rule.get("limit", 1))
	if item.armor_slot == "身甲" and not item.combat.get("lineage", "").is_empty():
		kind = "set"
		limit = int(item.combat.get("link_any_slots", 2))
	elif item.combat.has("paired_armor_bonus"):
		kind = "pair"
	elif rule.get("op") in ["target_accuracy", "training_support"]:
		kind = rule.op
	elif rule.get("condition") in ["edge", "corner", "above_armor", "adjacent_artifacts", "adjacent_element"]:
		kind = rule.condition
		if kind == "above_armor": direction = "up"
	var size := Vector2i(1, 2) if entry.get("vertical_book", false) else item.grid_size
	return {"id":entry.instance_id, "item":item, "rect":Rect2i(entry.get("cell", Vector2i.ZERO), size),
		"kind":kind, "rule":rule, "direction":direction, "limit":limit, "count":0, "active":false,
		"targets":[], "eligible":[], "edges":[], "slots":{}}

static func _eligible(source: Dictionary, item: ItemData) -> bool:
	var owner: ItemData = source.item
	match source.kind:
		"pair": return item.id == owner.combat.paired_armor_bonus.item_id
		"set":
			return item.quality == owner.quality and item.combat.get("lineage", "") == owner.combat.lineage and item.armor_slot in T01CombatRules.link_slots(owner)
		"above_armor": return item.category == "armor"
		"target_accuracy": return item.category == "weapon"
		"training_support":
			if item.category != source.rule.target_category: return false
			return item.stamina_cost > 0 if item.category == "weapon" else item.spirit_cost > 0
		"adjacent_artifacts": return item.category == "artifact"
		"adjacent_element": return item.element == source.rule.element and item.category not in ["spell", "book"]
	return false

static func edges(rect: Rect2i, grid: Vector2i) -> Array:
	var result := []
	if rect.position.x == 0: result.append("left")
	if rect.end.x == grid.x: result.append("right")
	if rect.position.y == 0: result.append("up")
	if rect.end.y == grid.y: result.append("down")
	return result

static func corner(sides: Array) -> bool:
	return ("left" in sides or "right" in sides) and ("up" in sides or "down" in sides)

static func _matches(source: Dictionary, target: Dictionary) -> bool:
	if source.kind == "pair": return true
	var side := EquipmentMechanics.contact_side(source.rect, target.rect)
	return not side.is_empty() and (source.direction.is_empty() or side == source.direction)

static func inspect(bag: InventoryState, registry: ContentRegistry) -> Dictionary:
	var links := T01CombatRules.inventory_link_bonus(bag, registry)
	var rows := {}
	var entries := bag.get_instances()
	entries.sort_custom(func(a: Dictionary, b: Dictionary): return a.cell.y < b.cell.y if a.cell.y != b.cell.y else a.cell.x < b.cell.x)
	for entry: Dictionary in entries:
		rows[entry.instance_id] = _piece(entry, registry.item_for_entry(entry))
	var winners := {}
	for row: Dictionary in rows.values():
		if row.kind.is_empty(): continue
		if row.kind == "pair":
			var partner := registry.get_item(row.item.combat.paired_armor_bonus.item_id)
			row.partner_name = partner.display_name if partner != null else "配套身甲"
		if row.kind == "adjacent_element":
			row.element_name = registry.get_element(row.rule.element).get("name", "对应")
		if row.kind in ["corner", "edge"]:
			row.edges = edges(row.rect, bag.grid_size)
			row.active = corner(row.edges) if row.kind == "corner" else not row.edges.is_empty()
			row.count = int(row.active)
			continue
		for target: Dictionary in rows.values():
			if row.id == target.id or not _eligible(row, target.item): continue
			row.eligible.append(target.id)
			if not _matches(row, target): continue
			if (not row.direction.is_empty() or row.kind == "pair") and not row.targets.is_empty(): continue
			row.targets.append(target.id)
			row.slots[target.item.armor_slot] = true
		row.count = row.slots.size() if row.kind == "set" else row.targets.size()
		if row.kind in ["set", "pair"]:
			row.active = links.recovery.has(row.id) or links.barrier_recovery.has(row.id)
			if row.active and row.kind == "set": winners[row.item.id] = row.id
		else:
			row.active = row.count > 0
	for row: Dictionary in rows.values():
		if row.kind == "set" and winners.has(row.item.id) and not row.active:
			row.blocked = true
	return {"rows":rows, "bonus":links, "grid":bag.grid_size}

# Work on copies so even swapping two physical units never touches their clocks or storage.
static func trial(bag: InventoryState, entry: Dictionary, from_board: bool, cell: Vector2i, action: String) -> InventoryState:
	var copy := bag.placement_copy()
	if action == "return_partial":
		if copy.take_returnable(entry.instance_id).is_empty(): return null
	elif action == "return":
		if copy.take(entry.instance_id).is_empty(): return null
	elif from_board:
		if not copy.move_item(entry.instance_id, cell): return null
	elif action == "swap":
		if copy.replace_item(entry, cell).is_empty(): return null
	elif copy.put(entry, cell).is_empty():
		return null
	return copy

# Test only potential counterparts. Do not suggest swaps, duplicate slots, or
# positions which contribute nothing to a capped count. Calculated once per pickup.
static func candidates(bag: InventoryState, registry: ContentRegistry, before: Dictionary, entry: Dictionary, from_board: bool) -> Array:
	var focus := _piece(entry, registry.item_for_entry(entry))
	var item: ItemData = focus.item
	var marked := []
	if not from_board and (not bag.equipment_allowed(item) or not bag.matching_stack(item.id, EquipmentEnhancement.level(entry)).is_empty() or item.is_consumable() and entry.units.size() > 10):
		return marked
	var potential := []
	var boundary: bool = focus.kind in ["corner", "edge"]
	var span: Vector2i = bag.grid_size - focus.rect.size
	if focus.kind == "edge" and (span.x < 2 or span.y < 2): boundary = false
	var preserve_sets := {}
	var check_award := false
	for other: Dictionary in before.rows.values():
		if other.kind == "set" and other.active:
			if other.id == focus.id or focus.id in other.targets: preserve_sets[other.item.id] = true
			elif other.item.id == item.id: check_award = true
		if other.id == focus.id: continue
		if focus.kind != "pair" and _eligible(focus, other.item): potential.append([focus, other])
		if other.kind != "pair" and _eligible(other, item): potential.append([other, focus])
	if not boundary and potential.is_empty(): return marked
	for y in range(span.y + 1):
		for x in range(span.x + 1):
			var cell := Vector2i(x, y)
			if from_board and cell == entry.cell: continue
			focus.rect = Rect2i(cell, focus.rect.size)
			if not _useful(focus, potential, boundary, before): continue
			if from_board:
				if not bag.can_move(focus.id, cell) or not bag.swap_target(focus.id, cell).is_empty(): continue
			elif not bag.can_add_item(focus.id, item.id, cell): continue
			# Leave a legal but weaker position available for manual placement.
			# A gold suggestion should not break a complete set or point to an unawarded copy.
			if not preserve_sets.is_empty() or check_award:
				var copy := trial(bag, entry, from_board, cell, "place")
				if copy == null: continue
				var now := inspect(copy, registry)
				if check_award and not now.rows[focus.id].active: continue
				var retained := {}
				for row: Dictionary in now.rows.values():
					if row.kind == "set" and row.active: retained[row.item.id] = true
				if not retained.has_all(preserve_sets.keys()): continue
			marked.append(focus.rect)
	return marked

static func _useful(focus: Dictionary, pairs: Array, boundary: bool, before: Dictionary) -> bool:
	if boundary:
		var sides := edges(focus.rect, before.grid)
		if focus.kind == "corner" and corner(sides): return true
		if focus.kind == "edge" and not sides.is_empty(): return true
	var partners := 0
	for pair: Array in pairs:
		var owner: Dictionary = pair[0]
		var target: Dictionary = pair[1]
		if not _matches(owner, target): continue
		if owner.id == focus.id:
			partners += 1
			continue
		if owner.get("blocked", false): continue
		if focus.id not in owner.targets:
			if owner.count >= owner.limit: continue
			if owner.kind == "set" and owner.slots.has(focus.item.armor_slot): continue
		return true
	var previous := int(before.rows.get(focus.id, {}).get("count", 0))
	return partners > 0 and partners >= mini(previous, focus.limit)

# Check both ends for reverse lookup. Only show the awarded body of a completed set.
static func relevant(snapshot: Dictionary, id: String) -> Array:
	var result := []
	for row: Dictionary in snapshot.rows.values():
		if row.kind.is_empty() or row.get("blocked", false): continue
		if row.id == id:
			result.push_front(row)
		elif id in row.targets or (row.kind == "set" and id in row.eligible and not row.active):
			result.append(row)
	return result

static func gained(before: Dictionary, after: Dictionary) -> Array:
	var result := []
	for row: Dictionary in after.rows.values():
		if not row.active: continue
		var old: Dictionary = before.rows.get(row.id, {})
		if not old.get("active", false):
			result.append(row)
		elif row.kind != "set":
			var fresh: Array = row.targets.filter(func(id): return id not in old.targets)
			if not fresh.is_empty():
				var delta := row.duplicate()
				delta.targets = fresh
				result.append(delta)
	return result
