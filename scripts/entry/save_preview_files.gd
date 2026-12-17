extends RefCounted
## Content-addressed sidecars: a failed/overwritten save never borrows another image.
static func base_path(path: String) -> String:
	return path.trim_suffix(".bak")

static func image_path(path: String, hash_value: String) -> String:
	return base_path(path) + ".preview-" + hash_value + ".webp"

static func expected_path(path: String) -> String:
	var source := path if FileAccess.file_exists(path) else path + ".bak"
	if not FileAccess.file_exists(source): return ""
	var hash_value := FileAccess.get_sha256(source)
	return "" if hash_value.is_empty() else image_path(source, hash_value)

static func find(path: String) -> String:
	var result := expected_path(path)
	return result if not result.is_empty() and FileAccess.file_exists(result) else ""

static func retained_hashes(path: String) -> Array[String]:
	var clean := base_path(path)
	var result: Array[String] = []
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(clean + suffix):
			var digest := FileAccess.get_sha256(clean + suffix)
			if not digest.is_empty(): result.append(digest)
	return result

static func prune(path: String) -> void:
	var clean := base_path(path)
	var hashes := retained_hashes(clean)
	var prefix := clean.get_file() + ".preview-"
	for filename in DirAccess.get_files_at(clean.get_base_dir()):
		if not filename.begins_with(prefix) or not filename.ends_with(".webp"): continue
		var digest := filename.trim_prefix(prefix).trim_suffix(".webp")
		if digest.length() != 64 or not digest.is_valid_hex_number(false): continue
		if digest not in hashes: DirAccess.remove_absolute(ProjectSettings.globalize_path(clean.get_base_dir().path_join(filename)))
