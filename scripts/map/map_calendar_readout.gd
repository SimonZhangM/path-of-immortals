class_name MapCalendarReadout
extends Control
## Compact game date embedded below the shared header's character name.
var caption: Label

func _init() -> void:
	name = "MapCalendarReadout"
	custom_minimum_size = Vector2(244,22)
	mouse_filter = Control.MOUSE_FILTER_STOP
	caption = Label.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var font := preload("res://scripts/ui/ui_fonts.gd").kaiti()
	caption.add_theme_font_override("font",font)
	caption.add_theme_font_size_override("font_size",17)
	caption.add_theme_color_override("font_color",Color("fff5dd"))
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func present(record: Dictionary) -> void:
	var parts := WorldCalendar.date_parts(record)
	var year: String = WorldCalendar.rules().year_names[parts.year_index]
	caption.text = year + "年·" + WorldCalendar.month_day(parts.month, parts.day, "·")
	tooltip_text = WorldCalendar.date_text(record,true)
