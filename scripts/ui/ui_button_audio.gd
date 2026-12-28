extends Node
## Default click feedback for native buttons, including dynamically created dialogs.
## Gathering and chest claims request one click on success. Receipt buttons use the default click.
signal click_played
signal cue_played(kind: StringName)

const SILENT_CLICK := &"silent_ui_click"
# Keep the tails alive when a purchase, page turn or reveal replaces its controls.
const CUES := {
	&"quest_reward": {"stream": preload("res://assets/sfx-quest-reward.wav"), "db": -5.0},
	&"board_link": {"stream": preload("res://assets/sfx-ui-board-link.wav"), "db": -4.0},
	&"armor_soft": {"stream": preload("res://assets/sfx-ui-armor-soft.wav"), "db": -7.0},
	&"armor_clasp": {"stream": preload("res://assets/sfx-ui-armor-clasp.wav"), "db": -7.0},
	&"quench": {"stream": preload("res://assets/sfx-ui-quench.wav"), "db": -4.0},
	&"alchemy_success": {"stream": preload("res://assets/sfx-ui-alchemy-success.wav"), "db": -4.0},
	&"alchemy_failure": {"stream": preload("res://assets/sfx-ui-alchemy-failure.wav"), "db": -4.0},
	&"trade": {"stream": preload("res://assets/sfx-ui-trade.wav"), "db": -6.0},
	&"page": {"stream": preload("res://assets/sfx-ui-page.wav"), "db": -6.0},
	&"chest": {"stream": preload("res://assets/sfx-ui-chest.wav"), "db": -4.0},
}
var player: AudioStreamPlayer
var _cues: Dictionary[StringName, AudioStreamPlayer] = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	preload("res://scripts/settings/game_settings.gd").ensure_audio_buses()
	player = AudioStreamPlayer.new()
	player.bus = "Effects"
	player.stream = load("res://assets/click.ogg")
	player.volume_db = -4.0
	player.max_polyphony = 8
	add_child(player)
	for kind: StringName in CUES:
		var cue := AudioStreamPlayer.new()
		cue.bus = "Effects"
		cue.stream = CUES[kind].stream
		cue.volume_db = CUES[kind].db
		cue.max_polyphony = 2
		add_child(cue)
		_cues[kind] = cue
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

func play_cue(kind: StringName) -> void:
	_cues[kind].play()
	cue_played.emit(kind)

func _exit_tree() -> void:
	if is_instance_valid(player): player.stop()
	for cue in _cues.values(): cue.stop()
