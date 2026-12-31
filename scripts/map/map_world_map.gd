extends Control

signal close_requested

const Settings = preload("res://scripts/settings/game_settings.gd")
const SettingsInput = preload("res://scripts/settings/settings_input.gd")

# Geometry is in the unmodified frame's 2560x1440 source coordinates.
const FRAME_BOUNDS := Rect2(150, 0, 2260, 1440)
const MAP_RECT := Rect2(202, 104, 1674, 1279)
const ZOOM_STEP := 0.05
const MAX_SOURCE_ZOOM := 1.5
const TITLE_CENTER := Vector2(1280,80)
const TITLE_OFFSET := Vector2(-9,4)
# Center of the visible gold lettering in the source, excluding its faint shadow.
const TITLE_INK_CENTER := Vector2(538.5,153)
const SLIDER_SIZE := Vector2(75,348.6)
const TRACK_TOP := 85.2
const TRACK_BOTTOM := 265.2
const LOCATION_MARKER_WIDTH := 48.0
const LOCATION_MARKER_GAP := 2.0
const SELECTION_MARKER_WIDTH := 52.0
const CLICK_SLOP_PIXELS := 6.0
var stage: Control
var map_window: Control
var map_image: TextureRect
var location_marker: TextureRect
var landmark_markers: Dictionary = {}
var frame: TextureRect
var title: TextureRect
var zoom_control: Control
var scroll_art: TextureRect
var scroll_star: TextureRect
var plus_button: Button
var minus_button: Button
var footer: CenterContainer
var close_keys: Label
var close_button: TextureButton
var shade: ColorRect
var zoom_index := 0
@onready var settings := get_node_or_null("/root/GameSettings")
var zoom_levels: Array[float] = []
var dragging := false
var _pointer_down := false
var _press_pointer := Vector2.ZERO
var _pressed_location := ""
var _last_pointer := Vector2.ZERO
var _star_dragging := false
var _star_grab_offset := 0.0
var player_world_position := Vector2.ZERO
var player_location_id := ""
var _player_map_id := ""
var _map_cards: Dictionary = {}
var catalog = preload("res://scripts/map/world_map_catalog.gd").new()
var locations: Dictionary = catalog.locations
var _fog := preload("res://scripts/map/world_map_fog.gd").new(catalog.data)
var selected_location_id := ""
var _visited: Dictionary = {}
var sidebar: Control
var selection_ring: TextureRect
var quest_markers: Dictionary = {}

func _init() -> void:
	name = "WorldMap"
	z_index = 45
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()
	shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage = Control.new()
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(stage)
	stage.size = Vector2(2560,1440)
	map_window = Control.new()
	map_window.name = "MapWindow"
	map_window.position = MAP_RECT.position
	map_window.size = MAP_RECT.size
	map_window.clip_contents = true
	map_window.mouse_filter = MOUSE_FILTER_STOP
	stage.add_child(map_window)
	map_window.gui_input.connect(_map_input)
	map_window.set_meta("cursor_hover", _map_cursor_state)
	map_image = _image("res://assets/map-worldmap.png", map_window)
	map_image.material = _fog
	var source := map_image.texture.get_size()
	var minimum := maxf(map_window.size.x/source.x,map_window.size.y/source.y)
	zoom_levels.append(minimum)
	# Add five percentage points of the source image per notch. The final
	# shortened step lands exactly at 120%; every reverse step is symmetric.
	for step in range(1,ceili((MAX_SOURCE_ZOOM-minimum)/ZOOM_STEP)+1):
		zoom_levels.append(minf(minimum+step*ZOOM_STEP,MAX_SOURCE_ZOOM))
	for location_id: String in locations:
		var location: Dictionary = locations[location_id]
		var marker := _trimmed_image(location.marker_texture,map_window,float(location.marker_width))
		marker.pivot_offset = marker.size*0.5
		var brightness := float(location.get("marker_brightness", 1.0))
		marker.self_modulate = Color(brightness, brightness, brightness)
		marker.name = location.name
		marker.hide()
		landmark_markers[location_id] = marker
	selection_ring = _trimmed_image("res://assets/UI-map-selected.webp",map_window,SELECTION_MARKER_WIDTH)
	selection_ring.pivot_offset = selection_ring.size*0.5
	selection_ring.name = "SelectedLocation"
	selection_ring.modulate.a = 0.75
	selection_ring.hide()
	location_marker = _trimmed_image("res://assets/UI-map-location.webp",map_window,LOCATION_MARKER_WIDTH)
	location_marker.name = "PlayerLocation"
	location_marker.hide()
	frame = _image("res://assets/map-worldmap-frame.webp", stage)
	frame.size = Vector2(2560,1440)
	title = _trimmed_image("res://assets/map-worldmap-title.webp",stage,400)
	var title_region: Rect2 = title.texture.region
	title.position = TITLE_CENTER+TITLE_OFFSET-(TITLE_INK_CENTER-title_region.position)*(title.size.x/title_region.size.x)
	sidebar = preload("res://scripts/map/world_map_sidebar.gd").new()
	stage.add_child(sidebar)
	_build_zoom_control()
	_build_footer()
	_build_close_button()
	resized.connect(_layout)
	visibility_changed.connect(_end_drag)
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))

func _ready() -> void:
	set_process(is_visible_in_tree())
	if settings != null and not settings.settings_changed.is_connected(_refresh_shortcut_hints):
		settings.settings_changed.connect(_refresh_shortcut_hints)
	_refresh_shortcut_hints()

func _exit_tree() -> void:
	if settings != null and settings.settings_changed.is_connected(_refresh_shortcut_hints):
		settings.settings_changed.disconnect(_refresh_shortcut_hints)

func _cursor_manager() -> Node:
	return get_node_or_null("/root/CursorManager") if is_inside_tree() else null

func _refresh_shortcut_hints() -> void:
	if not is_instance_valid(close_keys): return
	var current := SettingsInput.action_label("map_world_map")
	close_keys.text = "Esc" if current.is_empty() else current + "/Esc"
	close_keys.visible = bool(Settings.value("shortcut_hints", true))

func _image(path: String, parent: Control) -> TextureRect:
	var image := TextureRect.new()
	image.texture = load(path)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	image.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

func _trimmed_image(path: String, parent: Control, width: float) -> TextureRect:
	var image := _image(path,parent)
	if image.texture == null:
		image.size = Vector2(width, width)
		return image
	var atlas := AtlasTexture.new()
	atlas.atlas = image.texture
	var img := atlas.atlas.get_image()
	var used: Rect2i = img.get_used_rect() if img != null else Rect2i()
	atlas.region = Rect2(used) if used.size.x > 0 and used.size.y > 0 else Rect2(Vector2.ZERO, atlas.atlas.get_size())
	image.texture = atlas
	var denom := maxf(atlas.region.size.x, 1.0)
	image.size = Vector2(width, width * maxf(atlas.region.size.y, 1.0) / denom)
	return image

func _build_zoom_control() -> void:
	zoom_control = Control.new()
	zoom_control.set_meta("cursor_hover", func(_point: Vector2): return GameCursorManager.State.DRAG_READY)
	zoom_control.name = "ZoomControl"
	zoom_control.position = Vector2(MAP_RECT.end.x-18-SLIDER_SIZE.x,MAP_RECT.get_center().y-SLIDER_SIZE.y*0.5)
	zoom_control.size = SLIDER_SIZE
	zoom_control.mouse_filter = MOUSE_FILTER_STOP
	stage.add_child(zoom_control)
	scroll_art = _trimmed_image("res://assets/UI-map-scroll.webp",zoom_control,SLIDER_SIZE.x)
	scroll_star = _trimmed_image("res://assets/UI-map-scrollstar.webp",zoom_control,42)
	zoom_control.gui_input.connect(_slider_input)
	plus_button = _slider_button("MaximumZoom",Rect2(0,0,75,74))
	minus_button = _slider_button("MinimumZoom",Rect2(0,276,75,72.6))
	plus_button.pressed.connect(func(): _apply_zoom(map_window.size*0.5,zoom_levels.size()-1))
	minus_button.pressed.connect(func(): _apply_zoom(map_window.size*0.5,0))

func _slider_button(node_name: String, rect: Rect2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	zoom_control.add_child(button)
	return button

func _build_footer() -> void:
	footer = CenterContainer.new()
	footer.name = "MapHelp"
	footer.position = Vector2(780,1353)
	footer.size = Vector2(1000,68)
	footer.mouse_filter = MOUSE_FILTER_IGNORE
	stage.add_child(footer)
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(1000,44)
	row.add_theme_constant_override("separation",0)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	footer.add_child(row)
	var font: Font = preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
	var hints := [
		["UI-map-mouse1","拖拽移动"],
		["UI-map-mouse2","滚动缩放"],
		["UI-map-mapicon","开关标识"],
		["","关闭"]
	]
	for index in hints.size():
		if index > 0:
			var separator := ColorRect.new()
			separator.color = Color("bba97b",0.8)
			separator.custom_minimum_size = Vector2(2,28)
			separator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			separator.mouse_filter = MOUSE_FILTER_IGNORE
			row.add_child(separator)
		var cell := CenterContainer.new()
		cell.name = "HintCell%d" % (index+1)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(cell)
		var group := HBoxContainer.new()
		group.name = "Hint%d" % (index+1)
		group.add_theme_constant_override("separation",12)
		group.mouse_filter = MOUSE_FILTER_IGNORE
		cell.add_child(group)
		if index < 3:
			var icon := _trimmed_image("res://assets/%s.webp" % hints[index][0],group,44)
			icon.size *= 44.0/icon.size.y
			icon.custom_minimum_size = icon.size
			icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		else:
			close_keys = _footer_label("",font,25)
			group.add_child(close_keys)
		group.add_child(_footer_label(hints[index][1],font,27))

func _build_close_button() -> void:
	close_button = TextureButton.new()
	close_button.name = "CloseWorldMap"
	close_button.texture_normal = load("res://assets/UI-battle-record-close.webp")
	close_button.ignore_texture_size = true
	close_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	close_button.position = Vector2(2334, 42)
	close_button.size = Vector2(76, 76)
	close_button.focus_mode = FOCUS_NONE
	close_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var mask := BitMap.new()
	mask.create_from_image_alpha(close_button.texture_normal.get_image(), 0.1)
	close_button.texture_click_mask = mask
	for sig in [close_button.mouse_entered, close_button.mouse_exited, close_button.button_down, close_button.button_up]:
		sig.connect(func():
			close_button.self_modulate = Color(0.85, 0.85, 0.85) if close_button.is_pressed() else (Color(1.12, 1.12, 1.12) if close_button.is_hovered() else Color.WHITE))
	close_button.pressed.connect(func():
		if is_visible_in_tree(): close_requested.emit())
	stage.add_child(close_button)

func _footer_label(text: String, font: Font, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color("e2dac6"))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label

func world_position_for(map_id: String) -> Vector2:
	var location_id: String = catalog.location_for_map(map_id)
	if not location_id.is_empty():
		var location: Dictionary = locations[location_id]
		return Vector2(location.position[0],location.position[1])
	return map_image.texture.get_size()*0.5

func present(map_id: String = "", visited: Dictionary = {}, first_arrival := false, map_cards: Dictionary = {}) -> void:
	_map_cards = map_cards
	_end_drag()
	_refresh_shortcut_hints()
	_visited = visited.duplicate(true)
	for marker: TextureRect in quest_markers.values():
		map_window.remove_child(marker)
		marker.queue_free()
	quest_markers.clear()
	player_world_position = world_position_for(map_id)
	_player_map_id = map_id
	player_location_id = catalog.location_for_map(map_id)
	for location_id: String in landmark_markers:
		landmark_markers[location_id].visible = is_location_discovered(location_id)
		landmark_markers[location_id].modulate.a = 1.0
	# An interior shares its entrance marker, which was revealed on the approach.
	var reveal: bool = first_arrival and not player_location_id.is_empty() and locations[player_location_id].map_id == map_id
	_fog.present(is_location_discovered, player_location_id if reveal else "")
	selected_location_id = ""
	selection_ring.hide()
	sidebar.hide()
	show()
	_layout()
	_apply_zoom(map_window.size*0.5,maxi(0,zoom_levels.size()-3),false)
	location_marker.visible = is_location_discovered(player_location_id)
	map_image.position = map_window.size*0.5-player_world_position*zoom_levels[zoom_index]
	if not player_location_id.is_empty():
		select_location(player_location_id)
	else:
		for location_id: String in locations:
			if is_location_discovered(location_id):
				select_location(location_id)
				break
	_clamp_map()
	_sync_arrival_markers()

func _process(delta: float) -> void:
	_fog.advance(delta)
	if location_marker.modulate.a < 1.0:
		_sync_arrival_markers()

func _sync_arrival_markers() -> void:
	var opacity := _fog.marker_opacity()
	if landmark_markers.has(player_location_id):
		landmark_markers[player_location_id].modulate.a = opacity
	location_marker.modulate.a = opacity
	selection_ring.modulate.a = 0.75 * (opacity if selected_location_id == player_location_id else 1.0)

func is_location_discovered(location_id: String) -> bool:
	if not locations.has(location_id): return false
	# Arrival is already persisted in map_visited; the current map also covers old
	# saves without a ledger. Never infer entry from a revealed neighbor or quest.
	var map_id: String = locations[location_id].map_id
	return location_id == player_location_id or not _visited.get(map_id, []).is_empty()

# An interior borrows its entrance marker and region, but has its own view while inside.
func _location_details(location_id: String) -> Dictionary:
	var entry: Dictionary = locations[location_id]
	var interior: Dictionary = entry.get("interiors", {}).get(_player_map_id, {})
	if not interior.is_empty(): return interior
	# A restored location keeps its own scenery when browsed from another map.
	if _map_cards.has(entry.map_id): return entry.merged(_map_cards[entry.map_id], true)
	return entry

func select_location(location_id: String) -> void:
	if not is_location_discovered(location_id): return
	selected_location_id = location_id
	var region_id: String = locations[location_id].region_id
	sidebar.show()
	sidebar.display(_location_details(location_id),catalog.regions[region_id],catalog.region_progress(region_id,_visited))
	_sync_selection()

func _sync_selection() -> void:
	selection_ring.visible = landmark_markers.has(selected_location_id) and landmark_markers[selected_location_id].visible
	if selection_ring.visible:
		var selected: TextureRect = landmark_markers[selected_location_id]
		selection_ring.scale = selected.scale
		selection_ring.position = selected.get_rect().get_center()-selection_ring.size*0.5+Vector2(0.5,0.5)

func location_at(point: Vector2) -> String:
	if not Rect2(Vector2.ZERO,map_window.size).has_point(point): return ""
	var closest := ""
	var distance := INF
	for location_id: String in landmark_markers:
		var marker: TextureRect = landmark_markers[location_id]
		if not marker.visible: continue
		var delta := point.distance_to(marker.get_rect().get_center())
		if delta <= maxf(24,marker.size.x*0.5) and delta < distance:
			closest = location_id
			distance = delta
	return closest

func _hover_location(point: Vector2) -> void:
	var location_id := location_at(point)
	map_window.mouse_default_cursor_shape = CURSOR_POINTING_HAND if not location_id.is_empty() else CURSOR_ARROW
	map_window.tooltip_text = _location_details(location_id).name if not location_id.is_empty() else ""

func _map_cursor_state(point: Vector2) -> int:
	if not location_at(point).is_empty(): return GameCursorManager.State.INTERACT
	return GameCursorManager.State.NORMAL

func cursor_press_feedback_enabled(_point: Vector2) -> bool:
	return (get_viewport().gui_get_hovered_control() == map_window and _cursor_can_pan()
		and location_at(map_window.get_local_mouse_position()).is_empty())

func _cursor_can_pan() -> bool:
	return map_image.size.x > map_window.size.x + 0.01 or map_image.size.y > map_window.size.y + 0.01

func cursor_cancel_drag() -> void:
	_end_drag()

func _layout() -> void:
	if size.x <= 0 or size.y <= 0: return
	var margin := 24.0 * minf(size.x/1920.0,size.y/1080.0)
	var header := MapStatusHeader.height_for_width(size.x)
	var area := Rect2(margin,header+4,size.x-margin*2,maxf(1,size.y-header-margin-4))
	var factor := minf(area.size.x/FRAME_BOUNDS.size.x,area.size.y/FRAME_BOUNDS.size.y)
	stage.scale = Vector2.ONE*factor
	stage.position = area.get_center()-FRAME_BOUNDS.get_center()*factor

func _apply_zoom(anchor: Vector2, next_index: int, user_input := true) -> void:
	if zoom_levels.is_empty(): return
	var old_size := map_image.size
	var point := (anchor-map_image.position)/old_size if old_size.x > 0 and old_size.y > 0 else Vector2(0.5,0.5)
	zoom_index = clampi(next_index,0,zoom_levels.size()-1)
	var source := map_image.texture.get_size()
	map_image.size = source*zoom_levels[zoom_index]
	if user_input and map_image.size != old_size and is_visible_in_tree() and settings != null:
		settings.request_smooth_frames()
	map_image.position = anchor-point*map_image.size
	_clamp_map(true)
	_sync_star()

func _sync_star() -> void:
	var weight := float(zoom_index)/maxi(1,zoom_levels.size()-1)
	var center := Vector2(SLIDER_SIZE.x*0.5,lerpf(TRACK_BOTTOM,TRACK_TOP,weight))
	scroll_star.position = center-scroll_star.size*0.5

func _set_slider_y(y: float) -> void:
	var weight := clampf((TRACK_BOTTOM-y)/(TRACK_BOTTOM-TRACK_TOP),0.0,1.0)
	_apply_zoom(map_window.size*0.5,roundi(weight*(zoom_levels.size()-1)))

func _slider_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_star_dragging = event.pressed
			var cursor := _cursor_manager()
			if cursor != null:
				if event.pressed: cursor.begin_drag(self, false)
				else: cursor.end_drag(self)
			if event.pressed:
				_star_grab_offset = event.position.y-scroll_star.get_rect().get_center().y if scroll_star.get_rect().grow(5).has_point(event.position) else 0.0
				_set_slider_y(event.position.y-_star_grab_offset)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_apply_zoom(map_window.size*0.5,zoom_index+SettingsInput.wheel_step(event.button_index))
		zoom_control.accept_event()
	elif event is InputEventMouseMotion and _star_dragging:
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_end_drag()
			return
		_set_slider_y(event.position.y-_star_grab_offset)
		zoom_control.accept_event()

# Only zooming or opening the map changes the spacing of discovered landmarks.
# Scale their artwork about the center, leaving the selection targets intact.
func _fit_landmark_markers() -> void:
	var shown: Array[TextureRect] = []
	for marker: TextureRect in landmark_markers.values():
		marker.scale = Vector2.ONE
		if not marker.visible: continue
		var center := marker.get_rect().get_center()
		for other in shown:
			var gap := center.distance_to(other.get_rect().get_center())
			var spacing := (marker.size.x+other.size.x)*0.5+2.0
			if gap >= spacing: continue
			var factor := gap/spacing
			marker.scale = Vector2.ONE*minf(marker.scale.x,factor)
			other.scale = Vector2.ONE*minf(other.scale.x,factor)
		shown.append(marker)

func _clamp_map(zoom_changed := false) -> void:
	for axis in 2:
		map_image.position[axis] = clampf(map_image.position[axis],minf(0,map_window.size[axis]-map_image.size[axis]),0)
	for location_id: String in landmark_markers:
		var location: Dictionary = locations[location_id]
		var marker: TextureRect = landmark_markers[location_id]
		var point := Vector2(location.position[0],location.position[1])
		marker.position = map_image.position+point*zoom_levels[zoom_index]-marker.size*0.5
	if zoom_changed: _fit_landmark_markers()
	# Fixed UI size: the pointer sits above the actual location, not the browsed one.
	if landmark_markers.has(player_location_id):
		var current_marker: TextureRect = landmark_markers[player_location_id]
		var center := current_marker.get_rect().get_center()
		var top := center.y-current_marker.size.y*current_marker.scale.y*0.5
		location_marker.position = Vector2(center.x-location_marker.size.x*0.5+0.5,top-LOCATION_MARKER_GAP-location_marker.size.y)
	_sync_selection()
	_sync_quest_markers()

func show_quest_targets(targets: Array, focus := true) -> void:
	for marker: TextureRect in quest_markers.values():
		map_window.remove_child(marker)
		marker.queue_free()
	quest_markers.clear()
	for target: Dictionary in targets:
		var id: String = target.get("world_location_id",catalog.location_for_map(target.get("map_id","")))
		if not is_location_discovered(id) or quest_markers.has(id): continue
		var marker := _trimmed_image("res://assets/UI-task-right-map-location.webp",map_window,52)
		marker.name = "QuestTarget_"+id.replace(".","_")
		quest_markers[id] = marker
	if focus and not quest_markers.is_empty():
		var id: String = quest_markers.keys()[0]
		_sync_quest_markers()
		map_image.position += map_window.size * 0.5 - quest_markers[id].get_rect().get_center()
		select_location(id)
	_clamp_map()

func _sync_quest_markers() -> void:
	# Task hints cannot reveal a scene before its first actual entry.
	for id: String in quest_markers:
		var marker: TextureRect = quest_markers[id]
		marker.visible = is_location_discovered(id)
		var landmark: TextureRect = landmark_markers[id]
		var radius := landmark.size.x*landmark.scale.x*0.5
		marker.position = landmark.get_rect().get_center()-Vector2(marker.size.x*0.5,marker.size.y+radius+4)

func _map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pointer_down = true
				dragging = false
				_press_pointer = event.position
				_last_pointer = event.position
				_pressed_location = location_at(event.position)
			else:
				if _pointer_down and not dragging and not _pressed_location.is_empty() and location_at(event.position) == _pressed_location:
					select_location(_pressed_location)
				_end_drag()
				_hover_location(event.position)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_pressed_location = ""
			if Rect2(Vector2.ZERO,map_window.size).has_point(event.position):
				_apply_zoom(event.position,zoom_index+SettingsInput.wheel_step(event.button_index))
				_hover_location(event.position)
		map_window.accept_event()
	elif event is InputEventMouseMotion and _pointer_down:
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_end_drag()
			return
		if not dragging:
			if event.position.distance_to(_press_pointer)*stage.scale.x <= CLICK_SLOP_PIXELS: return
			dragging = true
			var cursor := _cursor_manager()
			if _cursor_can_pan() and cursor != null: cursor.begin_drag(self, false)
			map_window.mouse_default_cursor_shape = CURSOR_DRAG
			map_window.tooltip_text = ""
		map_image.position += event.position-_last_pointer
		_last_pointer = event.position
		_clamp_map()
		map_window.accept_event()
	elif event is InputEventMouseMotion:
		_hover_location(event.position)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_end_drag()

func _end_drag() -> void:
	dragging = false
	var cursor := _cursor_manager()
	if cursor != null: cursor.end_drag(self)
	_pointer_down = false
	_pressed_location = ""
	_star_dragging = false
	if map_window != null:
		map_window.mouse_default_cursor_shape = CURSOR_ARROW
		map_window.tooltip_text = ""
