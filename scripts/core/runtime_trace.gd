class_name RuntimeTrace
extends RefCounted
## Optional boundary instrumentation. Never called by deterministic simulation.
static var session: RefCounted
static var detailed_enabled := false

static func event(kind: String, fields: Dictionary = {}) -> void:
	if session != null: session.record(kind, fields)

static func begin(kind: String, fields: Dictionary = {}) -> int:
	return session.begin_operation(kind, fields) if session != null else 0

static func end(id: int, error := "", fields: Dictionary = {}) -> void:
	if session != null and id != 0: session.end_operation(id, error, fields)

static func detail(kind: String, fields: Dictionary = {}) -> void:
	# Reserved opt-in sink; no verbose gameplay instrumentation enabled by default.
	if detailed_enabled: event("detail." + kind, fields)
