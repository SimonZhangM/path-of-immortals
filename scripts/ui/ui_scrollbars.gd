extends RefCounted
## Unified ink-and-gold vertical scrollbar styling for ScrollContainer lists.

static func _thumb_style(color: Color) -> StyleBoxFlat:
	var thumb := StyleBoxFlat.new()
	thumb.bg_color = color
	thumb.set_corner_radius_all(4)
	thumb.content_margin_top = 8
	thumb.content_margin_bottom = 8
	thumb.expand_margin_left = -1
	thumb.expand_margin_right = -1
	return thumb

static func apply(scroll: ScrollContainer, auto_vertical := true) -> void:
	if scroll == null:
		return
	if auto_vertical:
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var bar := scroll.get_v_scroll_bar()
	if bar == null:
		return
	var track := StyleBoxFlat.new()
	track.bg_color = Color("0d2230c8")
	track.border_color = Color("8c7a5266")
	track.set_border_width_all(1)
	track.set_corner_radius_all(4)
	track.content_margin_left = 4
	track.content_margin_right = 4
	bar.custom_minimum_size.x = 10
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	bar.add_theme_stylebox_override("grabber", _thumb_style(Color("f4da90f0")))
	bar.add_theme_stylebox_override("grabber_highlight", _thumb_style(Color("ffedb0ff")))
	bar.add_theme_stylebox_override("grabber_pressed", _thumb_style(Color("fff5d1ff")))
	var blank := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	blank.fill(Color(0, 0, 0, 0))
	var empty_arrow := ImageTexture.create_from_image(blank)
	for direction: String in ["decrement", "increment"]:
		for suffix: String in ["", "_highlight", "_pressed"]:
			bar.add_theme_icon_override(direction + suffix, empty_arrow)
