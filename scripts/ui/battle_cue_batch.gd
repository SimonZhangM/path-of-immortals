extends RefCounted
## One presentation batch, after MultiHitFeedback has split later contacts.
## The order of damage components and of shield/status events is not significant.

var critical_hits := {}
var _spells := {}
var _blocked := {}
var _used := {}

static func contact(event: Dictionary) -> Array:
	return [event.get("at_usec", 0), event.get("owner_id", ""),
		event.get("instance_id", event.get("item_id", "")), event.get("target_id", "")]

static func _action(event: Dictionary) -> Array:
	return [event.get("at_usec", 0), event.get("owner_id", ""), event.get("item_id", ""),
		event.get("record_action_id", event.get("instance_id", ""))]

static func is_critical(event: Dictionary) -> bool:
	return event.get("critical", false) and event.get("primary", true) and not event.get("flame_packet", false) \
		and not event.has("derived_effect") and not event.get("periodic", false) and event.get("record_mode") != "dot"

func collect(event: Dictionary) -> void:
	match event.kind:
		"damage":
			if is_critical(event): critical_hits[contact(event)] = true
		"miss":
			if event.get("talisman_blocked", false):
				_blocked[[event.get("at_usec", 0), event.get("target_id", "")]] = true
		"shield_created", "status_applied":
			if event.get("target_id") != event.get("owner_id") or event.get("record_mode", "action") != "action": return
			var id: String = event.get("item_id", "")
			if event.kind == "shield_created":
				if event.get("value", 0) <= 0: return
				if id == "base.spell.metal_03" and event.get("resource") == "sword_screen":
					_spells[_action(event)] = id
				elif id == "base.spell.thunder_05" and event.get("resource") == "thunder_shield":
					_spells[_action(event)] = "thunder_shield"
			elif event.get("replay_added_layers", event.get("value", 0)) > 0:
				if (id == "base.spell.fire_05" and event.get("status") == "附炎") \
						or (id == "base.spell.thunder_05" and event.get("status") == "雷蕴"):
					# The shield takes priority even if more stacks are reported afterwards.
					_spells.get_or_add(_action(event), id)

func play_activation(event: Dictionary, audio: GameAudio) -> void:
	var id: String = event.get("item_id", "")
	if id not in ["base.spell.metal_03", "base.spell.thunder_05", "base.spell.fire_05"]: return
	var key := _action(event)
	var cue: String = _spells.get(key, "")
	if not cue.is_empty():
		_spells.erase(key)
		audio.play(cue)

func play_consumable(event: Dictionary, registry: ContentRegistry, audio: GameAudio) -> void:
	var item := registry.get_item(event.get("item_id", ""))
	if item == null: return
	var key := _action(event)
	if _used.has(key): return
	_used[key] = true
	# consumed indicates the unit ran out, not whether a dose was used.
	if item.category == "pill":
		audio.play("pill_use")
	elif item.category == "talisman" and TalismanRules.subtype(item) in ["instant", "sustained"]:
		if item.id == "base.map_item.talisman_bifengfu" and _blocked.has([key[0], key[1]]): return
		audio.play("talisman_use")
