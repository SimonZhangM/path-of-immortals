@static_unload
extends RefCounted
## Weak commit notification; no dependency on saves, maps or presentation classes.
static var receiver: WeakRef

static func notify(path: String, value: Dictionary) -> void:
	if receiver == null: return
	var observer: Object = receiver.get_ref()
	if observer != null: observer.on_snapshot_written(path, value)
