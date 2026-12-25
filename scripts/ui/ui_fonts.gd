class_name UiFonts
extends RefCounted
## Shared UI font registry. Preloads bundled HarmonyOS Sans SC and attaches it
## as a guaranteed fallback on every SystemFont so glyphs never render as tofu
## on machines missing Chinese system fonts, while avoiding repeated allocations.

const HARMONY: FontFile = preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
const NOTO_EMOJI: FontFile = preload("res://assets/fonts/NotoColorEmoji-Regular.ttf")
const DIALOGUE_EMOJI := "🙂😄😊🤭😳😟😋😯🍶🍵🌿🌸☺"

static var _cache: Dictionary = {}
static var _variations: Dictionary = {}

static func harmony() -> FontFile:
	return HARMONY

static func emoji() -> FontFile:
	return NOTO_EMOJI

# Noto parses each color glyph's SVG on first use. One size warms the shared
# outlines for both the fixed-size speech bubbles and scaled map dialogue.
static func warm_dialogue_emoji() -> void:
	var server := TextServerManager.get_primary_interface()
	var rid := NOTO_EMOJI.get_rids()[0]
	const SIZE := 23
	for character in DIALOGUE_EMOJI:
		var glyph := server.font_get_glyph_index(rid,SIZE,character.unicode_at(0),0)
		if glyph != 0: server.font_render_glyph(rid,Vector2i(SIZE,0),glyph)

static func kaiti(weight := 400) -> SystemFont:
	return _system("kaiti", PackedStringArray(["KaiTi", "楷体", "STKaiti", "Kaiti SC", "serif"]), weight)

static func kaiti_emoji(weight := 400) -> SystemFont:
	return kaiti(weight)

static func simsun(weight := 400) -> SystemFont:
	return _system("simsun", PackedStringArray(["SimSun", "宋体", "Songti SC", "Noto Serif CJK SC", "Noto Serif SC", "serif"]), weight)

static func serif_noto(weight := 400) -> SystemFont:
	return _system("serif_noto", PackedStringArray(["Noto Serif SC", "Source Han Serif SC", "SimSun", "宋体", "serif"]), weight)

static func simhei(weight := 400) -> SystemFont:
	return _system("simhei", PackedStringArray(["SimHei", "黑体", "Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"]), weight)

static func sans(weight := 400) -> SystemFont:
	return _system("sans", PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "Noto Sans SC", "sans-serif"]), weight)

static func crisp_sans() -> SystemFont:
	var key := "crisp_sans"
	if _cache.has(key):
		return _cache[key]
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font.hinting = TextServer.HINTING_LIGHT
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	var fb: Array[Font] = [HARMONY, NOTO_EMOJI]
	font.fallbacks = fb
	_cache[key] = font
	return font

static func fangsong(weight := 400) -> SystemFont:
	return _system("fangsong", PackedStringArray(["FangSong", "仿宋", "STFangsong", "serif"]), weight)

static func bold(base: Font, embolden := 0.8) -> FontVariation:
	var key := "%d:%.3f" % [base.get_instance_id(), embolden]
	if _variations.has(key):
		return _variations[key]
	var variation := FontVariation.new()
	variation.base_font = base
	variation.variation_embolden = embolden
	_variations[key] = variation
	return variation

static func _system(family: String, names: PackedStringArray, weight: int) -> SystemFont:
	var key := "%s:%d" % [family, weight]
	if _cache.has(key):
		return _cache[key]
	var font := SystemFont.new()
	font.font_names = names
	if weight != 400:
		font.font_weight = weight
	var fb: Array[Font] = [HARMONY, NOTO_EMOJI]
	font.fallbacks = fb
	_cache[key] = font
	return font
