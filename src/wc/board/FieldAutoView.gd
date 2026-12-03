# Multiplayer: the field shown follows the game (display only, local).
#
# The field shown (Board.view_hero) moves on its own when the game moves to
# another hero, at clear moments only:
# - player phase: the heroes play at the same time (this game's rules):
#   the local hero's field; once the local hero is done (finished) and
#   others still play, the next one still playing, in first player order
# - villain phase: the hero the villain / a minion activates against, or
#   the hero an encounter is revealed for; the defender's field when
#   another hero (or an ally of another hero) defends
# - the next player phase: the local hero again (one change)
# A portrait clicked (Board.view_hero) stays shown until the next of those
# moments: nothing goes back to another field every frame.
#
# A change is kept for later while the player is busy (a card dragged, a
# target to pick, a window open: payment, selection, choice...), then made
# (the latest one). Never twice in a row for the same hero.
#
# Created with the board's NotificationLayer. Single player: does nothing.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Node

#at most one change in this time (seconds)
const MIN_INTERVAL := 0.5

#the hero the game is about now (0: none), and the last one acted on
var _wanted := 0
var _last_wanted := 0
var _pending := 0
var _last_change_at := 0

func _init():
	name = "FieldAutoView"

func _board():
	if cfc.NMAP.has("board") and is_instance_valid(cfc.NMAP.board) and cfc.NMAP.board.has_method("view_hero"):
		return cfc.NMAP.board
	return null

#the hero the game is about now, from the game's state (0: no change asked)
func wanted_hero() -> int:
	var phases = gameData.phaseContainer
	if !is_instance_valid(phases):
		return 0
	var local = gameData.get_current_local_hero_id()
	match phases.current_step:
		CFConst.PHASE_STEP.PLAYER_TURN:
			return _player_phase_hero(local)
		CFConst.PHASE_STEP.VILLAIN_ACTIVATES, CFConst.PHASE_STEP.VILLAIN_REVEAL_ENCOUNTER:
			var target = gameData.get_current_activity_hero_target()
			var defender_hero = _defender_hero()
			if defender_hero:
				return defender_hero
			return int(target) if target else 0
		CFConst.PHASE_STEP.VILLAIN_THREAT, CFConst.PHASE_STEP.VILLAIN_DEAL_ENCOUNTER:
			return 0
	return 0

func _player_phase_hero(local: int) -> int:
	var phases = gameData.phaseContainer
	var playing = []
	for hero_phase in phases.heroesStatus:
		if is_instance_valid(hero_phase) and hero_phase.current_state != HeroPhase.State.FINISHED:
			playing.append(hero_phase.hero_index)
	if local in playing or playing.empty():
		return local
	#the next hero still playing, in first player order
	var n = gameData.get_team_size()
	var first = gameData.first_player_hero_id()
	for i in n:
		var hero = ((first - 1 + i) % n) + 1
		if hero in playing:
			return hero
	return local

#the hero whose card defends the current attack, when it isn't the target
func _defender_hero() -> int:
	var info = gameData.get("display_enemy_action")
	if !info or !is_instance_valid(info.get("enemy")):
		return 0
	var script = info["enemy"].get("activity_script")
	if !script or !script.get("subjects"):
		return 0
	for subject in script.subjects:
		if is_instance_valid(subject) and subject.has_method("get_controller_hero_id"):
			var hero = subject.get_controller_hero_id()
			if hero and hero != info.get("target_hero_id", 0):
				return hero
	return 0

#the player is doing something the field change would disturb
static func player_busy() -> bool:
	if is_instance_valid(cfc.card_drag_ongoing):
		return true
	if gameData.is_targeting_ongoing():
		return true
	var window = cfc.get_modal_menu()
	if window and window.visible:
		return true
	return false

func _process(_delta):
	if gameData.get_team_size() < 2:
		return
	var board = _board()
	if !board:
		return
	var wanted = wanted_hero()
	#a new moment of the game: a change asked (not every frame)
	if wanted and wanted != _last_wanted:
		_last_wanted = wanted
		_pending = wanted
	if !_pending:
		return
	if player_busy() or OS.get_ticks_msec() - _last_change_at < int(MIN_INTERVAL * 1000):
		return
	if _pending != board.get_viewed_hero_id():
		board.view_hero(_pending)
		_last_change_at = OS.get_ticks_msec()
	_pending = 0
