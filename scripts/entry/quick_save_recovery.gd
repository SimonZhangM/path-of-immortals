extends MapExitDialog
## Exit-only recovery. Never reconstruct a checkpoint from the current screen.
signal retry_requested
signal archive_requested

var retry_button: TextureButton
var archive_button: TextureButton
var _destination := ""
var _confirm_discard := false

func _init() -> void:
	super()
	name = "QuickSaveRecovery"
	process_mode = Node.PROCESS_MODE_ALWAYS
	retry_button = _button("重试快存", "res://assets/button-queren.webp", 0)
	archive_button = _button("另存新档", "res://assets/button-queren.webp", 1)
	retry_button.pressed.connect(func(): retry_requested.emit())
	archive_button.pressed.connect(func(): archive_requested.emit())
	for button in [retry_button, archive_button]:
		button.position.y = 180
	for button in [confirm_button, cancel_button]:
		button.position.y = 244
	cancel_button.get_node("Caption").text = "留在游戏"
	error_label.size = Vector2(476, 42)
	error_label.position.x = 32
	error_label.add_theme_font_size_override("font_size", 20)

func _set_choices(choosing: bool) -> void:
	retry_button.visible = choosing
	archive_button.visible = choosing
	message.position.y = 103 if choosing else 133
	error_label.position.y = 137 if choosing else 171
	# A double click on "放弃快存" must never confirm the second prompt.
	confirm_button.position.x = retry_button.position.x if choosing else archive_button.position.x
	cancel_button.position.x = archive_button.position.x if choosing else retry_button.position.x

func offer(to_menu: bool) -> void:
	_destination = "返回主菜单" if to_menu else "退出游戏"
	_confirm_discard = true
	_set_choices(true)
	message.text = "现在离开，最近的进度可能丢失。"
	present("快速存档失败")
	error_label.text = "可重试，或将这次进度另存到空档位。"
	confirm_button.get_node("Caption").text = "放弃快存"

func resolved(slot := 0) -> void:
	_confirm_discard = false
	_set_choices(false)
	if slot > 0:
		message.text = "进度已另存到手动档 %02d。" % slot
		present("另存成功")
		error_label.text = "请从「读取存档」选择该档位继续。"
	else:
		message.text = "这次进度已保存到快速档。"
		present("快速存档成功")
	confirm_button.get_node("Caption").text = _destination

func approve_leave() -> bool:
	if not _confirm_discard: return true
	_confirm_discard = false
	_set_choices(false)
	message.text = "确定放弃这次快存吗？"
	present("进度可能丢失")
	error_label.text = "离开后只能读取之前保存的进度。"
	confirm_button.get_node("Caption").text = _destination
	return false
