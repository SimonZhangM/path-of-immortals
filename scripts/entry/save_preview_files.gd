extends RefCounted
## Content-addressed sidecars: a failed/overwritten save never borrows another image.
static func base_path(path: String) -> String:
	return path.trim_suffix(".bak")

static func image_path(path: String, hash_value: String) -> String:
	return base_path(path) + ".preview-" + hash_value + ".webp"

static func expected_path(path: String) -> String:
	var source := path if FileAccess.file_exists(path) else path + ".bak"
	if not FileAccess.file_exists(source): return ""
	return image_path(source, FileAccess.get_sha256(source))

static func find(path: String) -> String:
	var result := expected_path(path)
	return result if not result.is_empty() and FileAccess.file_exists(result) else ""

static func retained_hashes(path: String) -> Array[String]:
	var result: Array[String] = []
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(path + suffix): result.append(FileAccess.get_sha256(path + suffix))
	return result

static func prune(path: String) -> void:
	var hashes := retained_hashes(path)
	var prefix := path.get_file() + ".preview-"
	for filename in DirAccess.get_files_at(path.get_base_dir()):
		if not filename.begins_with(prefix) or not filename.ends_with(".webp"): continue
		var digest := filename.trim_prefix(prefix).trim_suffix(".webp")
		if digest.length() != 64 or not digest.is_valid_hex_number(false): continue
		if digest not in hashes: DirAccess.remove_absolute(path.get_base_dir().path_join(filename))
