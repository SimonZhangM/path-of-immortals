extends Node

# Short-lived work lists, never a per-frame walk of the whole bag. Only the
# resource loader runs off-thread. Read texture bounds and touch controls here.
const Metrics = preload("res://scripts/map/map_texture_metrics.gd")
const CONCURRENT := 3
const BUDGET_USEC := 3000
const FIRST_CARDS := 25
const PANEL_ART := [
	"res://assets/inv-background.webp", "res://assets/inv-bg-2.webp",
	"res://assets/inv-bg-3.webp", "res://assets/UI-chuwudai-left-bg.webp",
	"res://assets/UI-cangchu-left-cangchu.webp",
]
const TRIMMED_ART := [
	"res://assets/UI-chuwudai-left-shuxingjiacheng.webp", "res://assets/UI-title-zhenpan.webp",
	"res://assets/UI-title-rongliang-zhange.webp","res://assets/UI-title-rongliang-chuwudai.webp",
	"res://assets/UI-chuwudai-left-fengexian.webp", "res://assets/UI-chuwudai-button-return.webp",
	"res://assets/UI-title-kuaijiezhenxing.webp","res://assets/UI-title-chuwudai.webp",
	"res://assets/UI-chuwudai-left-5buttons.webp", "res://assets/UI-jiaohu-size-tiny.png",
]
enum Kind { PANEL, ICON, SPELL_FRAME, SPELL_ART }
var _paths: Array[String] = []
var _kinds := {}
var _pending: Array[String] = []
var _retained := {}
var _cards: Array[MapInventoryItemCard] = []

func _ready() -> void:
	set_process(false)

func warm(entries: Array[Dictionary], board_path: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for path in PANEL_ART: _request(path,Kind.PANEL)
	_request(board_path,Kind.PANEL)
	for i in mini(entries.size(),FIRST_CARDS): _queue_art(entries[i])
	for path in TRIMMED_ART: _request(path,Kind.ICON)
	set_process(true)

func prioritize(cards: Array[MapInventoryItemCard]) -> void:
	# A new filter/scroll supersedes the waiting list. Outstanding requests
	# still have to be collected, but can never paint a replacement card.
	_paths.clear()
	_kinds.clear()
	_cards.clear()
	_retained.clear()
	for card in cards:
		if card.canvas.has_node("ItemArtwork"): continue
		if DisplayServer.get_name() == "headless" or _ready_to_show(card.entry):
			card.attach_square_artwork()
		else:
			_queue_art(card.entry)
			_cards.append(card)
	set_process(not _cards.is_empty() or not _pending.is_empty())

func _queue_art(record: Dictionary) -> void:
	var spell := MapItemArtwork.spell_presentation(record.id)
	if not spell.is_empty():
		_request(spell.frame,Kind.SPELL_FRAME)
		_request(spell.icon,Kind.SPELL_ART)
	else:
		_request(record.get("icon",""),Kind.ICON)

func _ready_to_show(record: Dictionary) -> bool:
	var spell := MapItemArtwork.spell_presentation(record.id)
	if not spell.is_empty():
		return ResourceLoader.has_cached(spell.icon) and Metrics.bounds_cached(spell.frame,true)
	var icon: String = record.get("icon","")
	return icon.is_empty() or Metrics.bounds_cached(icon)

func _request(path: String, kind: Kind) -> void:
	if path.is_empty() or _kinds.has(path): return
	_kinds[path] = kind
	if path not in _pending: _paths.append(path)

func _accept(path: String, texture: Texture2D) -> void:
	if texture == null or not _kinds.has(path): return
	match _kinds[path]:
		Kind.ICON: Metrics.inspect(texture)
		Kind.SPELL_FRAME: Metrics.solid_rect(texture)
		_: _retained[path] = texture

func _process(_delta: float) -> void:
	var start := Time.get_ticks_usec()
	for i in range(_pending.size()-1,-1,-1):
		var path := _pending[i]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		_pending.remove_at(i)
		if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_accept(path,ResourceLoader.load_threaded_get(path) as Texture2D)
		if Time.get_ticks_usec()-start >= BUDGET_USEC: break
	while not _paths.is_empty() and _pending.size()<CONCURRENT and Time.get_ticks_usec()-start<BUDGET_USEC:
		var path: String = _paths.pop_front()
		if ResourceLoader.has_cached(path):
			_accept(path,ResourceLoader.get_cached_ref(path) as Texture2D)
		elif ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
			_pending.append(path)
	var finished := _paths.is_empty() and _pending.is_empty()
	# If a file was missing, let the normal card renderer use its fallback.
	while not _cards.is_empty() and Time.get_ticks_usec()-start<BUDGET_USEC:
		var card := _cards[0]
		if is_instance_valid(card) and card.is_inside_tree() and not card.is_queued_for_deletion():
			if not finished and not _ready_to_show(card.entry): break
			card.attach_square_artwork()
		_cards.pop_front()
	if finished and _cards.is_empty(): set_process(false)

func _exit_tree() -> void:
	# Each successful threaded request needs a matching get, even on map exit.
	for path in _pending:
		ResourceLoader.load_threaded_get(path)
	_pending.clear()
