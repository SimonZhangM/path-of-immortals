extends RefCounted
## One battle-local link. The registry item, placement and permanent inventory
## keep their printed properties. Casting snapshots the link before any delay.
const TALENT := "base.talent.ali.tail_infusion"
var _battle: WeakRef
var sim: BattleSimulation:
	get: return _battle.get_ref()
var _link := {}

func _init(battle: BattleSimulation) -> void:
	_battle = weakref(battle)

func available() -> bool:
	if sim.t01 == null or sim.state.companions[0].is_empty() or sim.state.is_finished(): return false
	var hero: PartyMemberState = sim.state.teams[0][0]
	if hero.board == null or hero.board.id == "base.board.bag": return false
	for member: CompanionState in sim.state.companions[0]:
		if member.definition.get("talent") == TALENT: return true
	return false

func matchup(element: String) -> int:
	return sim.t01._element_matchup(sim.state.teams[0][0], sim.state.teams[1][0], element.trim_prefix("base.element."), {})

func choices() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not available() or sim.state.phase != GameState.Phase.PREPARATION: return result
	var hero: PartyMemberState = sim.state.teams[0][0]
	var weapons := []
	var artifacts := []
	for entry: Dictionary in sim.cultivation.ordered(hero):
		var item: ItemData = sim._definitions.get(entry.instance_id)
		if item == null: continue
		var piece := {"id":entry.instance_id, "unit":entry.units[0].id, "item":item, "rect":Rect2i(entry.cell, item.grid_size)}
		if item.category == "weapon": weapons.append(piece)
		elif item.category == "artifact" and item.element != "base.element.none": artifacts.append(piece)
	for weapon: Dictionary in weapons:
		var hit := sim.cultivation.weapon_attack(weapon.item)
		if hit.is_empty(): continue
		var parts := EquipmentMechanics.damage_parts(weapon.item, hit)
		for artifact: Dictionary in artifacts:
			if EquipmentMechanics.contact_side(weapon.rect, artifact.rect).is_empty(): continue
			for part in parts.size():
				if parts[part].element == artifact.item.element: continue
				result.append({"weapon":weapon.id, "artifact":artifact.id, "part":part,
					"weapon_unit":weapon.unit, "artifact_unit":artifact.unit,
					"original":parts[part].element, "element":artifact.item.element})
	return result

func choose(weapon: String, artifact: String, part := 0) -> bool:
	if not available() or sim.state.phase != GameState.Phase.PREPARATION: return false
	if weapon.is_empty() and artifact.is_empty():
		_link = {}
		return true
	for option in choices():
		if option.weapon == weapon and option.artifact == artifact and option.part == part:
			_link = option
			return true
	return false

func refresh_placement() -> void:
	if _link.is_empty(): return
	if sim.state.phase == GameState.Phase.PREPARATION:
		if _link not in choices(): _link = {}
		return
	# A returned stack can acquire another inventory key. Never substitute
	# a second copy bearing the same item definition.
	var hero: PartyMemberState = sim.state.teams[0][0]
	_link.weapon = ""
	_link.artifact = ""
	for entry: Dictionary in hero.inventory.get_instances():
		var uid: String = entry.units[0].id
		if uid == _link.weapon_unit: _link.weapon = entry.instance_id
		if uid == _link.artifact_unit: _link.artifact = entry.instance_id

func current() -> Dictionary:
	if _link.is_empty() or _link.weapon.is_empty() or _link.artifact.is_empty() or sim.state.is_finished(): return {}
	if not sim._definitions.has(_link.weapon) or not sim._definitions.has(_link.artifact): return {}
	return _link.duplicate()

func snapshot(id: String) -> Dictionary:
	if _link.is_empty() or _link.weapon != id: return {}
	return current()

static func apply_part(parts: Array, link: Dictionary) -> void:
	if not link.is_empty() and link.part < parts.size():
		parts[link.part].element = link.element
