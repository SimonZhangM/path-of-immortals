extends Node
## Default click feedback for native buttons, including dynamically created dialogs.
## Gathering and chest claims request one click on success. Receipt buttons use the default click.
signal click_played

const SILENT_CLICK := &"silent_ui_click"
var player: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	preload("res://scripts/settings/game_settings.gd").ensure_audio_buses()
	player = AudioStreamPlayer.new()
	player.bus = "Effects"
	player.stream = load("res://assets/click.ogg")
	player.volume_db = -4.0
	player.max_polyphony = 8
	add_child(player)
	get_tree().node_added.connect(_bind_button)
	_bind_tree(get_tree().root)

func _bind_tree(node: Node) -> void:
	_bind_button(node)
	for child in node.get_children(): _bind_tree(child)

func _bind_button(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(_on_button_pressed.bind(node)):
		node.pressed.connect(_on_button_pressed.bind(node))

func _on_button_pressed(button: BaseButton) -> void:
	if not button.get_meta(SILENT_CLICK, false):
		play_click()

func play_click() -> void:
	# Native pressed excludes disabled controls and cancelled pointer presses.
	# Don't recheck disabled here: the action may already have disabled itself.
	if is_instance_valid(player): player.play()
	click_played.emit()

func _exit_tree() -> void:
	if is_instance_valid(player): player.stop()
