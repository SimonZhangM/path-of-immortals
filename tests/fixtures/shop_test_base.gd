extends SceneTree
## Shared helpers only. Keep the shop dialog's script out of the base class
## so model tests and unrelated maps don't load the entire dialog dependency tree.

var checks := 0
var failures := 0
const POINT := "base.map.quyu.qingshizhen.point.n16"
const EVENT := "base.map_event.qingshizhen.shop"
const SHOP_PATH := "res://data/shops/qingshizhen_shop.json"

func _initialize() -> void: call_deferred("run")
func check(value: bool, text: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: "+text)
func settle() -> void:
	for frame in 8: await process_frame
func click(control: Control) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)
	await settle()
func count(state: MapLoadoutState, id: String) -> int:
	var amount := 0
	for entry: Dictionary in state.storage.entries():
		if entry.item_id==id: amount += entry.units.size()
	return amount
