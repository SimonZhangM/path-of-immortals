extends RefCounted
## Only split contacts that arrived together. Never manufacture a hit from item data.
const FADE_USEC := 66_000.0

class Contact:
	var key: Array
	var due: int
	var events: Array[Dictionary] = []
	var previous: Sprite2D

var _pending: Array[Contact] = []

func clear() -> void:
	_pending.clear()

func _key(event: Dictionary) -> Array:
	return [event.record_action_id, event.owner_id, event.instance_id, event.target_id]

func separate(events: Array[Dictionary], manager: GameManager) -> Array[Dictionary]:
	var sim := manager.simulation
	if sim.state.is_finished() or manager.adjustment_open:
		clear()
		return events
	if not events.any(func(e: Dictionary): return e.get("record_mode") == "segment"):
		return events

	var immediate: Array[Dictionary] = []
	var starts := {}
	var latest := {}
	for event in events:
		# Breaks can precede their damage packet. Delay both to the same contact.
		var hit: bool = event.kind in ["damage", "miss"]
		var broken: bool = (event.kind == "shield_broken" and event.get("resource") == "barrier") or event.get("armor_depleted", false)
		if not (hit or broken) or not event.has_all(["record_action_id", "owner_id", "instance_id", "target_id", "at_usec"]):
			immediate.append(event)
			continue
		var key := _key(event)
		if hit and not starts.has(key):
			var item := manager.registry.get_item(event.get("item_id", ""))
			if item != null and item.combat.has("multi_hit"):
				starts[key] = event.at_usec
		if not starts.has(key) or event.get("record_mode") != "segment" or event.at_usec <= starts[key]:
			immediate.append(event)
			continue
		# Keep every component of one contact in a single sound/animation group.
		var due: int = sim.clock.time_usec + (event.at_usec - starts[key])
		var contact: Contact = latest.get(key)
		if contact == null or contact.due != due:
			contact = Contact.new()
			contact.key = key
			contact.due = due
			latest[key] = contact
			_pending.append(contact)
		contact.events.append(event)
	return immediate

func track(event: Dictionary, sprite: Sprite2D) -> void:
	if _pending.is_empty() or sprite == null or not event.has_all(["record_action_id", "owner_id", "instance_id", "target_id"]): return
	var key := _key(event)
	for contact in _pending:
		if contact.key == key:
			contact.previous = sprite
			break

func advance(sim: BattleSimulation, present: Callable) -> void:
	if _pending.is_empty() or sim.clock.paused: return
	if sim.state.is_finished():
		clear()
		return
	for contact in _pending.duplicate():
		var remaining: float = (contact.due - sim.clock.time_usec) / sim.clock.speed_multiplier
		if is_instance_valid(contact.previous):
			contact.previous.modulate.a = minf(contact.previous.modulate.a, maxf(0.0, remaining / FADE_USEC))
		if remaining <= 0:
			_pending.erase(contact)
			present.call(contact.events)
