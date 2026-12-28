extends SceneTree
## Offline only. Pass an untouched 384×1024 source directory and a new output
## directory after --. An optional third argument selects a single region key.
const PROFILES := "res://tools/map_plaques/profiles.json"
const LAYOUT := "res://data/ui/map_plaque_layout.json"
const SIZE := Vector2i(384, 1024)
const INK := Color("fbd269")
# The approved preview tinted the already filtered texture. Compensate for
# blending with the blue field when Godot downsamples the baked thin lines.
const RIM := [Color("a76a0b"), Color("fbbd2a"), Color("ffd54a"), Color("ffea84")]
const STEPS := [Vector2i(15, 0), Vector2i(0, 15), Vector2i(11, 11), Vector2i(11, -11)]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args.size() > 3:
		printerr("Usage: -- source_dir new_output_dir [region_key]")
		quit(1)
		return
	var profiles = JSON.parse_string(FileAccess.get_file_as_string(PROFILES))
	if not profiles is Dictionary or profiles.is_empty() or (args.size() == 3 and not profiles.has(args[2])):
		printerr("Missing or invalid plaque profiles / unknown region")
		quit(1)
		return
	var src := ProjectSettings.globalize_path(args[0])
	var dst := ProjectSettings.globalize_path(args[1])
	if (not DirAccess.dir_exists_absolute(src) or DirAccess.dir_exists_absolute(dst)
			or DirAccess.make_dir_recursive_absolute(dst) != OK):
		printerr("Provide an existing source directory and an unused destination")
		quit(1)
		return
	# New regions use PNG. Preserve the format of the previously registered plaques.
	var bounds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT)).art_bounds
	for key in profiles:
		if args.size() == 3 and key != args[2]:
			continue
		var legacy_webp := bounds.has("map-title-%s-complete.webp" % key)
		if not _bake(src, dst, key, profiles[key], legacy_webp):
			printerr("Failed to bake ", key, ". Do not publish this batch.")
			quit(1)
			return
	quit()

func _bake(src: String, dst: String, key: String, profile: Dictionary, legacy_webp: bool) -> bool:
	var stem := "map-title-%s-complete" % key
	var path := src.path_join(stem)
	var png := FileAccess.file_exists(path + ".png")
	if png == FileAccess.file_exists(path + ".webp"):
		printerr("Expected exactly one PNG or WebP for ", stem)
		return false
	var original := Image.load_from_file(path + (".png" if png else ".webp"))
	if original == null or original.get_size() != SIZE or original.detect_alpha() == Image.ALPHA_NONE:
		printerr("Expected a transparent 384x1024 image")
		return false
	original.convert(Image.FORMAT_RGBA8)
	var sample := Color.from_string(profile.get("sample", ""), Color.BLACK)
	var bottom := float(profile.get("name_bottom", 0))
	if sample.r < 0.6 or sample.g < 0.4 or sample.b < 0.1 or bottom <= 199 or bottom >= SIZE.y:
		printerr("Check gold sample and text boundary")
		return false
	var result := original.duplicate() as Image
	var gain := INK / sample
	var letters := 0
	var frame := 0
	for y in range(59, SIZE.y):
		for x in SIZE.x:
			var p := Vector2i(x, y)
			var c := original.get_pixelv(p)
			if c.a8 == 0 or c.r - c.b <= 0.08 or c.g - c.b <= 0.035:
				continue
			var amber := smoothstep(0.08, 0.32, c.r - c.b) * smoothstep(0.035, 0.16, c.g - c.b)
			var pos := Vector2(p) + Vector2(0.5, 0.5)
			var ink := _letter_weight(pos, bottom) * amber * smoothstep(0.46, 0.86, c.r) * smoothstep(0.32, 0.60, c.g)
			var out := c
			if ink > 0:
				var lift := clampf((c.g - sample.g) * 1.75, -0.16, 0.17)
				var shine := sin((pos.y - 192) * 0.066 + 0.007 * pos.x) * 0.50 + sin(pos.y * 0.031) * 0.28
				var face := c * gain + Color(0.145, 0.345, 0.59, 0) * lift + Color(0.015, 0.039, 0.067, 0) * shine
				# Keep warm antialiased strokes without shifting the sampled highlights.
				face += Color(0.02, -0.02, -0.08, 0) * (1.0 - smoothstep(0.68, 0.82, c.g))
				out = c.lerp(face.clamp(), ink)
				letters += 1
			var rim := _edge_weight(original, p) * amber * smoothstep(59, 79, pos.y) * smoothstep(0.14, 0.53, c.r)
			if rim > 0:
				out = out.lerp(_metal(c), rim * 0.93)
				frame += 1
			out.a = c.a
			result.set_pixelv(p, out)
	var target := dst.path_join(stem + (".webp" if legacy_webp else ".png"))
	if letters == 0 or frame == 0:
		return false
	var error := result.save_webp(target, false) if legacy_webp else result.save_png(target)
	if error != OK:
		return false
	var decoded := Image.load_from_file(target)
	if decoded == null or decoded.get_size() != SIZE:
		return false
	decoded.convert(Image.FORMAT_RGBA8)
	# Lossless WebP may discard RGB under fully transparent pixels.
	var a := original.get_data()
	var b := decoded.get_data()
	var expected := result.get_data()
	for i in range(3, a.size(), 4):
		if a[i] != b[i] or (a[i] != 0 and b.decode_u32(i - 3) != expected.decode_u32(i - 3)):
			printerr("Alpha or visible pixel mismatch at ", i >> 2)
			return false
	print(key, " pixels: letters=", letters, " rim=", frame, " lossless+alpha OK")
	return true

func _letter_weight(pos: Vector2, bottom: float) -> float:
	var width := 1.0 - smoothstep(53, 65, absf(pos.x - 192))
	return width * smoothstep(189, 199, pos.y) * (1.0 - smoothstep(bottom - 5, bottom, pos.y))

# Only tint gold near the transparent contour. Include the shoulders and pointed foot.
func _edge_weight(image: Image, p: Vector2i) -> float:
	var alpha := 1.0
	for step in STEPS:
		if not Rect2i(Vector2i.ZERO, SIZE).has_point(p + step) or not Rect2i(Vector2i.ZERO, SIZE).has_point(p - step):
			return 1.0
		alpha = minf(alpha, minf(image.get_pixelv(p + step).a, image.get_pixelv(p - step).a))
	return 1.0 - smoothstep(0.12, 0.82, alpha)

func _metal(c: Color) -> Color:
	var v := 0.40 * c.r + 0.54 * c.g + 0.06 * c.b
	var bevel: Color = RIM[0].lerp(RIM[1], smoothstep(0.28, 0.61, v))
	bevel = bevel.lerp(RIM[2], smoothstep(0.61, 0.73, v))
	return bevel.lerp(RIM[3], smoothstep(0.73, 0.93, v))
