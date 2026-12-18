extends RefCounted

# All browsed ranks read the same ledger. Only an unbound artwork preview uses sample progress.
static var previews: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/technique_progress_preview.json"))

var library: CultivationLibrary
var knowledge: CultivationKnowledge
var realm := -1
var spirit_stones := 0
var experience := 0
var state: MapLoadoutState

func read(book_id: String) -> Dictionary:
	var maximum := int(library.books[book_id].max_level)
	var achieved := knowledge.level(book_id) if knowledge != null else 0
	var practice := knowledge.practice_value(book_id) if knowledge != null else 0.0
	var preview: Dictionary = previews.get(book_id, {})
	if knowledge == null and not preview.is_empty():
		achieved = int(preview.completed_level)
		practice = float(preview.practice)
	var complete := achieved >= maximum
	var costs: Array = CultivationGrowth.rules()["book_costs_%d" % maximum]
	var target := float(costs[mini(achieved, maximum - 1)])
	return {"achieved": achieved, "maximum": maximum, "complete": complete,
		"target": target, "practice": target if complete else practice}
