extends RefCounted

# The user aligned all six realm frames and the NPC frame in the same PS canvas.
# Align full file centers; never derive a separate offset from alpha bounds.
const SOURCE_SIZE := Vector2(627, 750)
const SOURCE_CENTER := SOURCE_SIZE * 0.5
const RING_REFERENCE_SIZE := 568.0
# The circular mask ends underneath the gold rim, hiding the square corners.
const PORTRAIT_SOURCE_SIZE := 540.0
const PORTRAIT_REGION := Rect2(0, 0, 502, 502)
static var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/player_portrait_frames.json"))
static var portrait_paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/player_portraits.json"))
static var npc_regions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/npc_portrait_regions.json"))
static var _portraits: Dictionary = {}

static func all_portrait_paths() -> Array:
	var result: Array = []
	for by_rank: Dictionary in portrait_paths.values():
		result.append_array(by_rank.values())
	return result

static func portrait_for(rank_id: String, gender: String = "male") -> AtlasTexture:
	var by_rank: Dictionary = portrait_paths.get(gender, portrait_paths.male)
	var path: String = by_rank.get(rank_id, by_rank["base.cultivation.mortal"])
	if not _portraits.has(path):
		var source: Texture2D = load(path)
		var atlas := AtlasTexture.new()
		atlas.atlas = source
		# New portraits are complete opaque squares, not the old pre-cut circles.
		atlas.region = Rect2(Vector2.ZERO, source.get_size())
		_portraits[path] = atlas
	return _portraits[path]

## Use the same framing in story, chat and task portraits. Keep explicit scene crops.
static func npc_portrait(texture: Texture2D) -> Texture2D:
	if texture == null: return null
	var source: Texture2D = texture.atlas if texture is AtlasTexture else texture
	if source == null or not npc_regions.has(source.resource_path): return texture
	var bounds := Rect2(Vector2.ZERO, source.get_size())
	if texture is AtlasTexture and texture.region != bounds: return texture
	var path := source.resource_path
	if not _portraits.has(path):
		var crop: Array = npc_regions[path]
		var region := Rect2(crop[0], crop[1], crop[2], crop[3])
		if not bounds.encloses(region) or not region.has_area(): return texture
		var atlas := AtlasTexture.new()
		atlas.atlas = source
		atlas.region = region
		_portraits[path] = atlas
	return _portraits[path]

static func path_for(rank_id: String) -> String:
	return paths.get(rank_id, paths["base.cultivation.mortal"])

static func style_for(rank_id: String) -> Dictionary:
	return {
		"portrait_frame": path_for(rank_id),
		"portrait_window": [43.5 / 627, 105.0 / 750, 540.0 / 627, 540.0 / 750]
	}
