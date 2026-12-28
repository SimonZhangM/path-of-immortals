extends "res://scripts/map/map_story_document.gd"
## Read-only item documents, independent of quest advancement and item ownership.
const DOCUMENTS_PATH := "res://data/maps/item_documents.json"
static var _documents: Dictionary = {}
var pages: Array = []
var page_index := 0
var page_label: Label

static func pages_for(item_id: String) -> Array:
	if _documents.is_empty():
		_documents = JSON.parse_string(FileAccess.get_file_as_string(DOCUMENTS_PATH))
	return _documents.get(item_id, []).duplicate(true)

func _init() -> void:
	super()
	name = "ItemDocument"
	page_label = Label.new()
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page_label.add_theme_font_override("font", FONT)
	page_label.add_theme_font_size_override("font_size", 17)
	page_label.add_theme_color_override("font_color", Color("786344"))
	panel.get_child(0).add_child(page_label)
	body.bbcode_enabled = true
	action.set_meta(UiButtonAudio.SILENT_CLICK, true)
	continued.connect(_next_page)

func open_item(item_id: String) -> void:
	pages = pages_for(item_id)
	if pages.is_empty(): return
	page_index = 0
	_show_page()

func _show_page() -> void:
	present(pages[page_index])
	page_label.text = "%d / %d" % [page_index + 1, pages.size()]
	page_label.visible = pages.size() > 1

func _next_page() -> void:
	if page_index + 1 >= pages.size():
		get_node("/root/UiButtonAudio").play_click()
		hide()
	else:
		page_index += 1
		_show_page()
		get_node("/root/UiButtonAudio").play_cue(&"page")

func _layout() -> void:
	super._layout()
	if page_label == null: return
	page_label.position = Vector2(action.position.x, action.position.y - 30)
	page_label.size = Vector2(action.size.x, 24)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey: return
	if event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.is_action_pressed("map_inventory", false, true): hide()
	get_viewport().set_input_as_handled()
