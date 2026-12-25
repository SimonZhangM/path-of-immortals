@static_unload
extends RefCounted
## Weak commit notification; no dependency on saves, maps or presentation classes.
static var receiver: WeakRef

static func notify(path: String, value: Dictionary) -> void:
	if receiver == null: return
	var observer: Object = receiver.get_ref()
	if observer != null: observer.on_snapshot_written(path, value)

# Only the successful atomic arrival write can group slots. Do not infer a
# shared frame from timestamps or locations on unrelated saves / retries.
static func notify_arrival(snapshots: Dictionary) -> void:
	if receiver == null or snapshots.is_empty(): return
	var observer: Object = receiver.get_ref()
	if observer == null: return
	if observer.has_method("on_arrival_written"):
		observer.on_arrival_written(snapshots)
	else:
		for path: String in snapshots:
			observer.on_snapshot_written(path, snapshots[path])
