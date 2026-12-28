class_name CultivationLibrary
extends RefCounted

const OPCODES := ["attack", "sword_screen", "enchant", "command_weapon", "weapon_barrier", "weapon_union", "heal", "status", "guard_critical", "force_critical", "tax_cast", "armor_counter", "dodge", "followup", "change_cd", "thunder_counter"]
var books: Dictionary = {}
var book_items: Dictionary = {}
var spells: Dictionary = {}
var spell_items: Dictionary = {}
var spell_timelines: Dictionary = {}
const THUNDER_STRIKE := "base.vfx.thunder.strike"
const THUNDER_CHAIN := "base.vfx.thunder.chain"
var derived_timelines: Dictionary = {}
var spell_presentations: Dictionary = {}
var error := ""

func load_catalog(registry: ContentRegistry) -> bool:
	books.clear()
	book_items.clear()
	spells.clear()
	spell_items.clear()
	spell_timelines.clear()
	derived_timelines.clear()
	spell_presentations.clear()
	error = ""
	if registry == null:
		error = "Invalid content registry"
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/cultivation_library.json"))
	if not parsed is Dictionary or parsed.get("version") != 1 or not parsed.get("books") is Array or not parsed.get("spells") is Array:
		error = "Invalid cultivation library"
		return false
	error = mapping_error(parsed.books, parsed.spells)
	if not error.is_empty(): return false
	var presentations: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/technique_item_presentations.json"))
	var book_art: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/technique_book_art.json"))
	var parsed_spell_presentations: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/spell_presentations.json"))
	if not parsed_spell_presentations is Dictionary or parsed_spell_presentations.size() != parsed.spells.size():
		error = "Incomplete spell presentations"
		return false
	spell_presentations = parsed_spell_presentations
	if not presentations is Dictionary or not book_art is Dictionary or presentations.size() != parsed.books.size():
		error = "Invalid cultivation book presentations"
		return false
	for book: Dictionary in parsed.books:
		var presentation: Variant = presentations.get(book.id)
		var icon: Variant = book_art.get(book.id)
		if not _valid_presentation(book, presentation, icon):
			error = "Invalid cultivation book presentation: " + str(book.id)
			return false
		books[book.id] = book.duplicate(true)
		var record := item_record(book, false)
		record.icon = icon
		record.tags = ["功法", "书籍"] + presentation.tags
		record.combat.flavor_description = presentation.flavor_description
		record.combat.description = presentation.description
		if not registry.register_item(record): return false
		book_items[book.id] = registry.get_item(book.id)
	for spell: Dictionary in parsed.spells:
		spells[spell.id] = spell.duplicate(true)
		var presentation: Dictionary = spell_presentations.get(spell.id, {})
		if presentation.is_empty() or not ResourceLoader.exists(presentation.icon) or not ResourceLoader.exists(presentation.frame):
			error = "Missing spell artwork: " + str(spell.id)
			return false
		var record := item_record(spell, true)
		record.icon = presentation.icon
		record.quality = presentation.quality
		record.tags = ["功法", "法术", str(presentations[spell.book_id].tags[0])]
		record.combat.presentation = presentation.duplicate(true)
		if not registry.register_item(record): return false
		spell_items[spell.id] = registry.get_item(spell.id)
	var timelines: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/spell_timelines.json"))
	if not timelines is Array:
		error = "Invalid spell timelines"
		return false
	for row in timelines:
		if not _valid_timeline(row):
			error = "Invalid spell timeline: " + str(row)
			return false
		var impact: Dictionary = row.sequences.impact
		row.duration_usec = roundi(impact.frameCount * 1_000_000.0 / impact.fps)
		if row.has("contactFrame"):
			row.contact_usec = ceili((row.contactFrame - 1) * 1_000_000.0 / impact.fps)
		if row.id in [THUNDER_STRIKE, THUNDER_CHAIN]:
			derived_timelines[row.id] = row
		else:
			row.impact_usec = roundi(row.impactMs * 1000.0)
			if row.get("subject") == "weapon":
				row.impact_usec = ceili(row.impactMs * 1000.0)
				if row.has("commandMs"): row.command_usec = ceili(row.commandMs * 1000.0)
			if row.has("weaponSequence"): row.slot_usec = ceili(row.slotMs * 1000.0)
			spell_timelines[row.id] = row
	for id: String in spells:
		if not spell_timelines.has(id):
			error = "Missing spell timeline: " + id
			return false
	# Resolve shared weapon artwork after all rows load, regardless of file order.
	for row: Dictionary in spell_timelines.values():
		if not row.has("weaponSequence"): continue
		var shared: Dictionary = spell_timelines.get(row.weaponSequence, {})
		if shared.get("subject") != "weapon" or shared.get("command_usec", -1) != row.slot_usec:
			error = "Invalid weapon sequence for " + row.id
			return false
	if not derived_timelines.has_all([THUNDER_STRIKE, THUNDER_CHAIN]):
		error = "Missing thunder reaction timeline"
		return false
	# Reading volumes have a physical identity, but no invented cultivation rules.
	var reading: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/reading_books.json"))
	if not reading is Dictionary or reading.get("version")!=1 or not reading.get("items") is Array:
		error = "Invalid reading book catalog"
		return false
	for record: Dictionary in reading.items:
		if record.get("category")!="book" or not record.get("combat",{}).get("reading_only",false) or not record.get("effects",[]).is_empty() or record.get("cooldown",0)!=0 or record.get("combat",{}).get("description","").is_empty():
			error = "Invalid reading book definition"
			return false
		if not registry.register_item(record): return false
		book_items[record.id] = registry.get_item(record.id)
	return true

static func _valid_vfx_sheet(path: Variant) -> bool:
	return path is String and path.get_base_dir() == "assets" and path.begins_with("assets/battle-vfx-") \
		and path.ends_with(".png") and ResourceLoader.exists("res://" + path, "Texture2D")

# Offline validation can inspect all imported textures. Normal startup only
# registers their paths and layout, leaving large atlases lazily loaded.
func _valid_timeline(row: Variant, verify_atlases := false) -> bool:
	if not row is Dictionary or not row.get("id") is String: return false
	var derived: bool = row.id in [THUNDER_STRIKE, THUNDER_CHAIN]
	if not derived and not spells.has(row.id): return false
	if spell_timelines.has(row.id) or derived_timelines.has(row.id): return false
	if not row.get("sequences") is Dictionary: return false
	if row.has("weaponSequence") and (derived or spells[row.id].opcode != "weapon_union"): return false
	var phases := ["impact"]
	var tax: bool = not derived and spells[row.id].opcode == "tax_cast"
	if tax and not ContentRegistry._positive_integer(row.get("contactFrame")): return false
	if not tax and not derived and row.has("contactFrame"): return false
	if derived:
		if row.get("subject") != "enemy" or row.get("impactMs") != 0 or row.sequences.size() != 1: return false
		if not ContentRegistry._positive_integer(row.get("contactFrame")): return false
	elif row.get("subject") == "item":
		if spells[row.id].opcode != "change_cd" or row.get("impactMs") != 0: return false
		if row.sequences.size() != 2 or not ContentRegistry._positive_number(row.get("referenceCellWidth")): return false
		phases.append("enemyImpact")
	elif row.get("impactMs") == 0:
		if row.get("subject") not in ["caster", "enemy"]: return false
		var opcodes := ["status", "heal", "sword_screen", "enchant", "guard_critical", "force_critical", "dodge", "followup"] if row.subject == "caster" else ["attack", "tax_cast"]
		if spells[row.id].opcode not in opcodes or row.sequences.size() != 1: return false
	else:
		if not ContentRegistry._positive_number(row.get("impactMs")): return false
		if row.get("subject") == "weapon":
			if spells[row.id].opcode not in ["command_weapon", "weapon_barrier"]: return false
			if spells[row.id].opcode == "weapon_barrier":
				var shield: Variant = row.sequences.get("casterShield")
				if not shield is Dictionary or not row.has("targetPortraitAnchor"): return false
				if not ContentRegistry._positive_number(shield.get("portraitRatio")): return false
				if typeof(shield.get("angleDegrees")) not in [TYPE_INT, TYPE_FLOAT]: return false
				phases.append("casterShield")
			elif not ContentRegistry._positive_number(row.get("commandMs")): return false
		elif spells[row.id].opcode == "weapon_union":
			if row.get("subject") != "enemy" or not row.get("weaponSequence") is String: return false
			if not ContentRegistry._positive_number(row.get("slotMs")) or row.slotMs >= row.impactMs: return false
			if not row.sequences.has("miss") or row.sequences.size() != 3: return false
		elif row.get("subject", "enemy") != "enemy" or spells[row.id].opcode not in ["attack", "thunder_counter", "armor_counter"]: return false
		if row.impactMs < 0.001 or row.impactMs > 1_000_000_000: return false
		if typeof(row.get("arcHeight")) not in [TYPE_INT, TYPE_FLOAT]: return false
		if row.get("subject") == "enemy" and (row.arcHeight != 0 or row.has("originAboveTop")): return false
		if row.has("originAboveTop") and not ContentRegistry._positive_number(row.originAboveTop): return false
		phases.append("projectile")
	if "projectile" in phases and not row.sequences.get("projectile") is Dictionary: return false
	if row.has("origin") and (row.origin != "casterPortrait" or not "projectile" in phases): return false
	if row.sequences.has("release"):
		if row.get("origin") != "casterPortrait": return false
		phases.append("release")
	if row.sequences.has("targetCue"):
		if "projectile" not in phases or row.get("subject") == "weapon" or row.has("slotMs"): return false
		phases.append("targetCue")
	if row.sequences.has("miss"):
		if "projectile" not in phases: return false
		phases.append("miss")
	if row.has("targetAnchor") and (row.targetAnchor != "nameplate_top_center" or row.has("targetPortraitAnchor")): return false
	if row.has("referencePortraitWidth") and not ContentRegistry._positive_number(row.referencePortraitWidth): return false
	if row.has("nameplateRootOffset"):
		if row.get("subject") != "enemy" or not row.has("referencePortraitWidth") or not ContentRegistry._positive_number(row.nameplateRootOffset): return false
	if row.has("sideNumbers") and typeof(row.sideNumbers) != TYPE_BOOL: return false
	if row.has("mirrorForEnemy"):
		if typeof(row.mirrorForEnemy) != TYPE_BOOL: return false
		if row.get("subject") != "enemy":
			if row.get("origin") != "casterPortrait": return false
			if row.sequences.projectile.get("alignToPath", true): return false
	if row.has("targetPortraitAnchor"):
		if not row.targetPortraitAnchor is Array or row.targetPortraitAnchor.size() != 2: return false
		for coord in row.targetPortraitAnchor:
			if typeof(coord) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(coord) or coord < 0 or coord > 1: return false
	if row.sequences.has("weaponBind"):
		if row.get("subject") != "enemy" or not ContentRegistry._positive_number(spells[row.id].get("root")): return false
		var bind: Variant = row.sequences.weaponBind
		if not bind is Dictionary or not ContentRegistry._positive_number(bind.get("footprintRatio")): return false
		phases.append("weaponBind")
	if row.sequences.size() != phases.size() or not row.sequences.has_all(phases): return false
	for phase in phases:
		var seq: Variant = row.sequences.get(phase)
		if not seq is Dictionary: return false
		if seq.has("inheritFlightAngle") and (phase not in ["impact", "targetCue"] or typeof(seq.inheritFlightAngle) != TYPE_BOOL or not row.sequences.has("projectile")): return false
		if seq.has("alignToPath") and (phase != "projectile" or typeof(seq.alignToPath) != TYPE_BOOL): return false
		if seq.has("followArc") and (phase != "projectile" or typeof(seq.followArc) != TYPE_BOOL or (seq.followArc and not seq.get("alignToPath", true))): return false
		if seq.has("cellSize"):
			if seq.has("frameWidth") or seq.has("frameHeight"): return false
		elif not seq.has_all(["frameWidth", "frameHeight"]): return false
		var dimensions := [seq.get("frameWidth", seq.get("cellSize")), seq.get("frameHeight", seq.get("cellSize"))]
		for dimension in dimensions:
			if not ContentRegistry._positive_integer(dimension): return false
		if not ContentRegistry._positive_number(seq.get("displayExtent")): return false
		for key in ["frameCount", "fps", "rows", "columns", "sourceExtent"]:
			if not ContentRegistry._positive_integer(seq.get(key)): return false
		if seq.frameCount > seq.columns * seq.rows or roundi(seq.frameCount * 1_000_000.0 / seq.fps) < 1: return false
		if phase == "targetCue":
			if not ContentRegistry._nonnegative_integer(seq.get("delayMs")) or row.sequences.projectile.has("fitToEndpoints"): return false
			if not is_equal_approx(seq.delayMs + seq.frameCount * 1000.0 / seq.fps, row.impactMs): return false
		if seq.has("overlay"):
			match seq.overlay:
				"lotus_dew":
					if phase != "impact" or row.get("subject") != "caster" or seq.frameCount != 36 or seq.fps != 30: return false
				"thunder_ray":
					# The beam is straight and hands off to the impact's 15-frame fade.
					if phase != "projectile" or row.has("subject") or row.has("volley") or row.arcHeight != 0: return false
					if not seq.get("alignToPath", true) or seq.has("fitToEndpoints") or row.impactMs != 300: return false
					if seq.frameCount != 9 or seq.fps != 30 or seq.get("windupFrames") != 3: return false
					var burst: Dictionary = row.sequences.impact
					if not burst.get("inheritFlightAngle", false) or burst.frameCount != 15 or burst.fps != 30: return false
				_: return false
		if seq.has("holdRange"):
			if phase != "weaponBind" or not seq.holdRange is Array or seq.holdRange.size() != 2: return false
			for index in seq.holdRange:
				if not ContentRegistry._nonnegative_integer(index): return false
			if seq.holdRange[0] >= seq.holdRange[1] or seq.holdRange[1] >= seq.frameCount: return false
		if seq.has("blendProjectileMs"):
			if phase != "impact" or "projectile" not in phases or row.has("volley") or row.sequences.has("release"): return false
			if not ContentRegistry._positive_integer(seq.blendProjectileMs) or seq.blendProjectileMs > seq.frameCount * 1000.0 / seq.fps: return false
			if not row.sequences.projectile is Dictionary or row.sequences.projectile.has("fitToEndpoints"): return false
		if (derived or tax) and row.contactFrame > seq.frameCount: return false
		if seq.has("windupFrames") and (phase != "projectile" or not ContentRegistry._nonnegative_integer(seq.windupFrames) or seq.windupFrames >= seq.frameCount): return false
		for key in (["launchAnchor", "anchor"] if phase == "projectile" else ["anchor"]):
			if not seq.get(key) is Array or seq[key].size() != 2: return false
			for axis in 2:
				var coordinate: Variant = seq[key][axis]
				if typeof(coordinate) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(coordinate) or coordinate < 0 or coordinate > dimensions[axis]: return false
		if not _valid_vfx_sheet(seq.get("sheet")): return false
		if verify_atlases:
			var texture := load("res://" + seq.sheet) as Texture2D
			if texture == null or texture.get_width() != dimensions[0] * seq.columns or texture.get_height() != dimensions[1] * seq.rows: return false
		if seq.has("fitToEndpoints"):
			if seq.fitToEndpoints != true or phase != "projectile" or row.get("origin") != "casterPortrait": return false
			if seq.anchor[0] <= seq.launchAnchor[0] or seq.anchor[1] != seq.launchAnchor[1]: return false
			if row.impactMs >= seq.frameCount * 1000.0 / seq.fps: return false
	if row.get("subject") == "weapon":
		var flight: Dictionary = row.sequences.projectile
		var spin: Dictionary = row.sequences.impact
		if not is_equal_approx(row.impactMs, flight.frameCount * 1000.0 / flight.fps): return false
		if row.has("commandMs") and not is_equal_approx(row.commandMs, row.impactMs + spin.frameCount * 1000.0 / spin.fps): return false
	if row.has("weaponSequence"):
		var summon: Dictionary = row.sequences.projectile
		if not is_equal_approx(row.impactMs, row.slotMs + summon.frameCount * 1000.0 / summon.fps): return false
	if row.has("volley") and not _valid_volley(row): return false
	if row.has("boardFrost"):
		var frost: Variant = row.boardFrost
		if not frost is Dictionary or row.get("subject") != "enemy": return false
		if not _valid_vfx_sheet(frost.get("sheet")): return false
	return true

static func _valid_volley(row: Dictionary) -> bool:
	var v: Variant = row.volley
	if not v is Dictionary or not row.sequences.has("projectile") or row.sequences.size() != 2: return false
	if not _valid_vfx_sheet(v.get("sheet")): return false
	for key in ["columns", "rows", "sourceLength"]:
		if not ContentRegistry._positive_integer(v.get(key)): return false
	if not v.get("anchor") is Array or v.anchor.size() != 2: return false
	for coord in v.anchor:
		if not ContentRegistry._nonnegative_integer(coord): return false
	var flight: Dictionary = row.sequences.projectile
	var burst: Dictionary = row.sequences.impact
	var last := int(flight.frameCount + burst.frameCount) - 1
	if v.columns * v.rows < last + 1 or flight.fps != burst.fps: return false
	if not is_equal_approx(float(row.impactMs), flight.frameCount * 1000.0 / flight.fps): return false
	if not v.get("shots") is Array or v.shots.is_empty(): return false
	for shot in v.shots:
		if not shot is Dictionary or not ContentRegistry._positive_number(shot.get("length")): return false
		if typeof(shot.get("offset")) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(shot.offset): return false
		if not ContentRegistry._nonnegative_integer(shot.get("launch")) or shot.launch >= flight.frameCount: return false
		if not ContentRegistry._positive_integer(shot.get("contact")) or shot.contact < flight.frameCount or shot.contact >= last: return false
	return v.shots[0].launch == 0 and v.shots[0].contact == flight.frameCount

static func _valid_presentation(book: Dictionary, presentation: Variant, icon: Variant) -> bool:
	if not presentation is Dictionary or presentation.get("name") != book.name: return false
	if not icon is String or not icon.ends_with("-booksimple.webp") or not ResourceLoader.exists(icon): return false
	var tags: Variant = presentation.get("tags")
	if not tags is Array or tags.size() != 2: return false
	var element_names := {"metal":"金系", "wood":"木系", "water":"水系", "fire":"火系", "earth":"土系", "wind":"风系", "thunder":"雷系"}
	if tags[0] != element_names.get(book.element) or tags[1] not in ["技艺", "总纲", "状态", "战斗"]: return false
	for field: String in ["flavor_description", "description"]:
		if not presentation.get(field) is String or presentation[field].strip_edges().is_empty(): return false
	return true

static func item_record(data: Dictionary, spell: bool) -> Dictionary:
	var combat := data.duplicate(true)
	combat.source_location = str(data.source.path) + ":" + str(data.source.line)
	combat.hit_chance = 0.95
	var dimensions: Array = data.get("size", [int(data.cells), 1]) if spell else [int(data.cells), 1]
	return {"id": data.id, "name": data.name, "type": "spell" if spell else "book", "category": "spell" if spell else "book", "quality": "", "tags": [], "size": dimensions.duplicate(), "icon": "", "cooldown": data.cooldown if spell else 0, "stamina_cost": 0, "spirit_cost": data.spirit_cost if spell else 0, "element": "base.element." + data.element, "rule_version": 1, "combat": combat, "effects": [{"trigger": "on_activate", "effect": "cast_spell", "opcode": data.opcode}] if spell else []}

func inventory_records() -> Array[Dictionary]:
	# Physical inventory views reuse registered book identity and presentation.
	# Ownership is granted explicitly, never replenished by opening a screen.
	var result: Array[Dictionary] = []
	for item: ItemData in book_items.values():
		result.append({"id": item.id, "name": item.display_name, "category": "key" if item.is_key_item() else "book", "quality": item.quality,
			"reading_only": item.combat.get("reading_only",false),
			"key_item": item.combat.get("key_item",false),
			"element": item.element, "tags": item.tags.duplicate(), "icon": item.icon_path,
			"card_frame": "",
			"footprint_columns": item.grid_size.x, "footprint_rows": item.grid_size.y,
			"cooldown": 0, "effects": [], "rule_version": 1,
			"quantity": 1, "acquired_at": 20261019, "enhancement_level": 0, "grant_on_start": false})
	for item: ItemData in spell_items.values():
		result.append({"id":item.id,"name":item.display_name,"category":"spell","quality":item.quality,
			"element":item.element,"tags":item.tags.duplicate(),"icon":item.icon_path,"card_frame":MapItemQuality.background_path(item.quality),
			"footprint_columns":item.grid_size.x,"footprint_rows":item.grid_size.y,"cooldown":item.cooldown_usec/1000000.0,
			"effects":item.effects.duplicate(true),"rule_version":1,"quantity":1,"acquired_at":20261019,"enhancement_level":0,"grant_on_start":false})
	return result

func resolved(member: PartyMemberState, id: String) -> Dictionary:
	if member == null or not spells.has(id): return {}
	return resolve_spell(spells[id], member.knowledge)

static func resolve_spell(definition: Dictionary, knowledge: CultivationKnowledge) -> Dictionary:
	var result := definition.duplicate(true)
	var branch := "" if knowledge == null or not result.has("book_id") or not result.has("learned_at_book_level") else knowledge.branch(str(result.book_id), int(result.learned_at_book_level) + 1)
	var branches: Variant = result.get("branches")
	if branches is Dictionary:
		result.merge(branches.get(branch, {}), true)
	result.selected_branch = branch
	return result

func branch_key(book_id: String, choice: String) -> String:
	# Scope aliases to their book; shared names in other elements are unchanged.
	var names: Dictionary = books.get(book_id, {}).get("branch_display_names", {})
	for key: String in names:
		if names[key] == choice: return key
	return choice

func branch_display_name(book_id: String, choice: String) -> String:
	return str(books.get(book_id, {}).get("branch_display_names", {}).get(choice, choice))

func branch_unavailable_reason(book_id: String, stage: int, choice: String) -> String:
	choice = branch_key(book_id, choice)
	if not books.has(book_id) or choice not in books[book_id].branches.get(str(stage), []):
		return "该重没有此分支"
	if books[book_id].get("deferred_branches", {}).has(choice):
		return "连携系统将在后续版本开放；当前仅可预览，可保留待选并继续修习后续重数"
	return ""


# Check all links before registering the first item. Every combat rank
# must offer exactly one spell and the next rank defines its upgrades.
static func mapping_error(volumes: Array, definitions: Array) -> String:
	var by_id := {}
	var slots := {}
	for book: Variant in volumes:
		if not book is Dictionary or not book.get("id") is String or book.id.is_empty() or by_id.has(book.id):
			return "Invalid or duplicate cultivation book"
		if not ContentRegistry._positive_integer(book.get("max_level")) or int(book.max_level) not in [5, 8] or not book.get("branches") is Dictionary or book.get("element") not in T01Definition.STATUS_GROUPS:
			return "Invalid cultivation book: " + book.id
		by_id[book.id] = book
		if int(book.max_level) == 8:
			if book.branches.size() != 4 or not book.branches.has_all(["2", "4", "6", "8"]):
				return "Invalid combat book ranks: " + book.id
			slots[book.id] = [1, 3, 5, 7]
	var seen := {}
	for spell: Variant in definitions:
		if not spell is Dictionary: return "Invalid spell definition"
		var issue := _spell_error(spell)
		if not issue.is_empty(): return issue
		if seen.has(spell.id) or not slots.has(spell.book_id) or not ContentRegistry._positive_integer(spell.get("learned_at_book_level")):
			return "Invalid spell or book rank: " + spell.id
		var book: Dictionary = by_id[spell.book_id]
		var rank := int(spell.learned_at_book_level)
		if spell.element != book.element or rank not in slots[book.id]:
			return "Mismatched or duplicate spell rank: " + spell.id
		var choices: Variant = book.branches.get(str(rank + 1))
		if not choices is Array or choices.is_empty() or not spell.has("branches") or choices.size() != spell.branches.size():
			return "Mismatched spell branches: " + spell.id
		for key: Variant in choices:
			if not key is String or key.is_empty() or not spell.branches.has(key) or choices.count(key) != 1:
				return "Invalid spell branch: " + spell.id
		seen[spell.id] = true
		slots[book.id].erase(rank)
	for id: String in slots:
		if not slots[id].is_empty(): return "Missing spell rank: " + id + " " + str(slots[id])
	return ""

# Validate the same merged parameters that resolve_spell exposes to combat.
const PREPARED_OPS := ["guard_critical", "force_critical", "tax_cast", "armor_counter", "dodge", "followup", "thunder_counter"]
const REQUIRED_FIELDS := {
	"sword_screen": ["shield", "absorption"], "enchant": ["ratio"],
	"command_weapon": ["weapon_cost_scale"], "weapon_barrier": ["ratio"],
	"weapon_union": ["main_ratio", "other_ratio"], "heal": ["heal"],
	"status": ["statuses"], "guard_critical": ["reduction"],
	"force_critical": ["blunt_pct", "blunt_critical"], "tax_cast": ["surcharge", "injury"],
	"armor_counter": ["ratio", "armor_store_cap"], "change_cd": ["advance_cd"],
}

static func _execution_error(p: Dictionary) -> String:
	if p.get("prepared") != (p.opcode in PREPARED_OPS): return "prepared"
	for key: String in REQUIRED_FIELDS.get(p.opcode, []):
		if not p.has(key): return key
	if p.opcode == "status" and p.statuses.is_empty(): return "statuses"
	if p.opcode in ["attack", "armor_counter", "thunder_counter"] and p.damage <= 0: return "damage"
	if p.has("wither_resource") and p.wither_resource not in ["spirit", "stamina"]: return "wither_resource"
	if p.has("burst_status") or p.has("burst_ratio") or p.has("burst_pct") or p.has("burst_armor_only"):
		if not p.get("burst_status") is String or T01Definition.status_element(p.burst_status).is_empty(): return "burst_status"
		if not p.has("burst_ratio"): return "burst_ratio"
	if p.has("damage_layers") or p.has("layer_ratio") or p.has("layer_cap"):
		if not p.get("damage_layers") is Array or p.damage_layers.is_empty(): return "damage_layers"
		for status: Variant in p.damage_layers:
			if not status is String or T01Definition.status_element(status).is_empty(): return "damage_layers"
		if not p.has("layer_ratio") or not p.has("layer_cap"): return "layer_ratio/layer_cap"
	if p.has("drain_return") and not p.has("drain_spirit"): return "drain_spirit"
	if p.get("return_resources", false) and not p.has("missing_scale"): return "missing_scale"
	return ""

static func _spell_error(spell: Dictionary) -> String:
	if not _valid_fields(spell, false): return "Invalid spell definition: " + str(spell.get("id", "?"))
	var issue := _execution_error(spell)
	if not issue.is_empty(): return "Invalid spell %s: %s" % [spell.id, issue]
	for choice: Variant in spell.get("branches", {}):
		var patch: Variant = spell.branches[choice]
		if not choice is String or not patch is Dictionary or not _valid_fields(patch, true):
			return "Invalid spell branch %s/%s" % [spell.id, str(choice)]
		issue = _execution_error(spell.merged(patch, true))
		if not issue.is_empty(): return "Invalid spell %s/%s: %s" % [spell.id, choice, issue]
	return ""

static func validate_spell(raw: Dictionary, branch := false) -> bool:
	return _valid_fields(raw, true) if branch else _spell_error(raw).is_empty()

static func _valid_fields(raw: Dictionary, branch: bool) -> bool:
	# A learned branch changes effects, never identity or board footprint.
	if branch:
		for key in ["id", "name", "element", "book_id", "learned_at_book_level", "branches", "size", "cells", "source", "icon", "core_references", "opcode", "prepared"]:
			if raw.has(key): return false
	var allowed := "absorption advance_cd agility armor_bonus armor_per_layer armor_store_cap armor_only bleed blunt_critical blunt_pct book_id branches burst_armor_only burst_pct burst_ratio burst_status cd_pct cells chain_bonus cooldown core_references cost_pct counter counter_bonus damage damage_layers damage_pct defense_damage deferred delay_cd dispel_bonus drain_return drain_spirit element extra_chain followup_bonus followup_hit freeze_extra heal heal_pct hit_bonus icon id injury layer_cap layer_ratio learned_at_book_level life_per_hp main_ratio missing_scale name opcode other_ratio paralysis_extension pierce_bonus poison_entangle prepared race_bonus ratio reduction refresh_fire return_edge return_resources root shield source spirit_cost statuses strike_bonus surcharge tenacity weapon_cost_scale weapon_pct wither_resource".split(" ")
	for key: String in raw:
		if key not in allowed and key != "size": return false
		if raw[key] is float and not is_finite(raw[key]): return false
	var numeric := "absorption advance_cd agility armor_bonus armor_only bleed blunt_critical blunt_pct burst_pct burst_ratio cd_pct cells chain_bonus cooldown cost_pct counter counter_bonus damage damage_pct defense_damage delay_cd dispel_bonus drain_return drain_spirit followup_bonus followup_hit freeze_extra heal heal_pct hit_bonus injury layer_cap layer_ratio learned_at_book_level life_per_hp main_ratio missing_scale other_ratio paralysis_extension pierce_bonus poison_entangle race_bonus ratio reduction root shield spirit_cost strike_bonus surcharge tenacity weapon_cost_scale weapon_pct".split(" ")
	for key: String in numeric:
		if raw.has(key) and (not (raw[key] is float or raw[key] is int) or not is_finite(float(raw[key]))): return false
		if raw.has(key) and key not in ["cd_pct","cost_pct","damage_pct","heal_pct"] and raw[key] < 0: return false
	if raw.get("cd_pct",0) <= -1 or raw.get("cost_pct",0) < -1: return false
	if raw.get("absorption",0) > 1: return false
	if raw.get("weapon_cost_scale", 1) > 1: return false
	for field in ["armor_store_cap", "armor_per_layer"]:
		if raw.has(field) and not ContentRegistry._positive_integer(raw[field]): return false
	for key: String in ["prepared","return_edge","extra_chain","burst_armor_only","refresh_fire","return_resources"]:
		if raw.has(key) and not raw[key] is bool: return false
	if raw.has("opcode") and (not raw.opcode is String or raw.opcode not in OPCODES): return false
	if not branch and (not ContentRegistry._positive_number(raw.get("cooldown")) or not ContentRegistry._nonnegative_integer(raw.get("damage"))): return false
	if not branch:
		for key: String in ["id","name","book_id","element","opcode"]:
			if not raw.get(key) is String or raw[key].is_empty(): return false
		if not raw.id.begins_with("base.spell.") or raw.element not in T01Definition.STATUS_GROUPS: return false
		if not ContentRegistry._positive_integer(raw.get("cells")) or int(raw.cells) not in [1,2]: return false
		if not raw.get("spirit_cost") is float and not raw.get("spirit_cost") is int: return false
		var dimensions: Variant = raw.get("size", [int(raw.cells), 1])
		if not dimensions is Array or dimensions.size() != 2: return false
		if not ContentRegistry._positive_integer(dimensions[0]) or not ContentRegistry._positive_integer(dimensions[1]): return false
		if dimensions[0] * dimensions[1] != raw.cells: return false
		if not raw.get("source") is Dictionary or not raw.source.get("path") is String or not ContentRegistry._positive_integer(raw.source.get("line")): return false
	if raw.has("statuses") and not raw.statuses is Array: return false
	if raw.has("branches") and not raw.branches is Dictionary: return false
	for effect: Variant in raw.get("statuses",[]):
		if not effect is Dictionary: return false
		for key: String in effect:
			if key not in ["status","count","gate","target"]: return false
		if not effect.get("status") is String or T01Definition.status_element(effect.status).is_empty() or not ContentRegistry._positive_integer(effect.get("count")) or effect.get("gate") not in ["always","hit","hp_damage","armor_damage"] or effect.get("target") not in ["self","enemy"]: return false
	return true
