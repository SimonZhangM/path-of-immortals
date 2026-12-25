extends RefCounted
## Real-time map orchestration; no battle or offline regeneration.
const Achievements = preload("res://scripts/core/game_achievements.gd")
const Metadata = preload("res://scripts/entry/save_metadata.gd")
var last_error := ""
var _clock_seconds := 0.0
var _last_resume_usec := 0
var _last_tick_usec := 0

func claim(screen, tier_id: String) -> String:
	return _apply(screen, tier_id, false)

func advance_tier(screen, tier_id: String) -> String:
	return _apply(screen, tier_id, true)

func _apply(screen, tier_id: String, advance: bool) -> String:
	var prepared := MapLoadoutStore.candidate(screen.loadout)
	if not prepared.error.is_empty(): return prepared.error
	var next: MapLoadoutState = prepared.state
	var error := Achievements.advance_tier(next, tier_id) if advance else Achievements.claim(next, tier_id)
	if error.is_empty(): error = MapLoadoutStore.save(next, screen.inventory_save_path)
	if error.is_empty(): error = screen.loadout.restore(next.snapshot())
	if error.is_empty() and "_saved_loadout_revision" in screen: screen._saved_loadout_revision = screen.loadout.revision
	_report(error)
	return error

# A short pause also spans two valid frames. Preserve earned fractions,
# but never bill the gap between those frames as recovery time.
func reset_tick() -> void:
	_last_tick_usec = 0

func tick(screen) -> void:
	var now := Time.get_ticks_usec()
	var elapsed := now-_last_tick_usec
	var first := _last_tick_usec==0
	_last_tick_usec=now
	if not first: advance(screen,elapsed/1000000.0)

func advance(screen, delta: float) -> void:
	if screen.loadout==null or screen.player_status==null or not screen.startup_error.is_empty(): return
	# Large frames (sleep, breakpoint, transition stalls) never become catch-up.
	if not is_finite(delta) or delta<=0 or delta>0.5: return
	# Gameplay may run in the background even though playtime is frozen.
	var clock_due := false
	if Metadata.is_counting_time():
		_clock_seconds += Metadata.foreground_delta(delta, _last_resume_usec)
		_last_resume_usec = Metadata.focus_resumed_usec
		clock_due = _clock_seconds >= 30.0
		if clock_due: _clock_seconds = 0.0
	var elapsed := int(screen.loadout.achievements.recovery_usec)
	var eligible: bool = screen.can_recover_achievements()
	var bonus := Achievements.bonuses(screen.loadout.achievements)
	var has_recovery: bool = bonus.hp_regen_bp+bonus.stamina_regen_bp+bonus.spirit_regen_bp>0
	if eligible and has_recovery: elapsed+=roundi(delta*1000000)
	# Keep the partial second for the next normal save. A failed tick is spent.
	screen.loadout.achievements.recovery_usec = elapsed % 1000000
	if elapsed < 1000000 and not clock_due: return
	var recover := elapsed >= 1000000 and _needs_recovery(screen.loadout, screen.player_status.maxima, bonus)
	var playtime_due: bool = clock_due and Metadata.current_playtime_ms(screen.inventory_save_path) > int(screen.loadout.achievements.counters.playtime_ms)
	if not recover and not playtime_due: return
	var prepared := MapLoadoutStore.candidate(screen.loadout)
	if not prepared.error.is_empty():
		_report(prepared.error, screen)
		return
	var next: MapLoadoutState=prepared.state
	if recover: Achievements.recover_second(next,screen.player_status.maxima)
	# The store reconciles playtime with the same candidate before writing.
	var error := MapLoadoutStore.save(next,screen.inventory_save_path)
	if error.is_empty(): error=screen.loadout.restore(next.snapshot())
	if error.is_empty() and "_saved_loadout_revision" in screen: screen._saved_loadout_revision = screen.loadout.revision
	_report(error, screen)

func _needs_recovery(state: MapLoadoutState, maxima: Dictionary, bonus: Dictionary) -> bool:
	for key: String in CultivationGrowth.RESOURCE_KEYS:
		if int(bonus[key+"_regen_bp"]) == 0: continue
		if int(state.growth.resources.get(key,0)) < int(maxima[key])*100 or int(state.achievements.recovery_fraction[key]) != 0:
			return true
	return false

func _report(error: String, screen = null) -> void:
	if not error.is_empty() and error != last_error:
		push_warning(error)
		# Claims have their own inline error. Background saves need a HUD notice.
		if screen != null and "status_header" in screen and is_instance_valid(screen.status_header):
			screen.status_header.show_save_notice(error, true)
	last_error=error

static func visible_overlay(node: Node, exempt: Array) -> bool:
	if node in exempt: return false
	if node is Window and node.visible: return true
	if node is CanvasItem:
		if not node.is_visible_in_tree(): return false
		# All non-HUD visual surfaces in the map's overlay tree block recovery.
		# New popups inherit this default, including descendants of plain Nodes.
		return true
	if node is CanvasLayer and not node.visible: return false
	for child: Node in node.get_children():
		if visible_overlay(child,exempt): return true
	return false
