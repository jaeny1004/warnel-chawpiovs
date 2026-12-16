#
# ContinueAutosave: when the continue save is written (UI 5-1, docs/ui5/
# 06_SAVE_CONTINUE_IMPLEMENTATION.md). A child of gameData, created at the
# first game.
#
# One checkpoint per round: at the start of the player phase (PLAYER_TURN),
# once the game is quiet and before any player action of that turn.
# - round 1: after the setup, the mulligan and what they started
# - round 2+: after the villain phase, ROUND_END and SYSTEMS_CHECK (the round
#   save used for the rollback), at the step that a loaded game resumes in
# Quiet = no work for the game flow (stack, priority scripts, deaths,
# sequences, encounters, attackers), no choice / payment / targeting window,
# no modal, no animation or blocking announce, every hero still to play, for
# QUIET_TIME seconds in a row. Never in a multiplayer game, a test run or a
# game over; never after the turn's first action (that turn is lost when the
# game is left: up to one round, the accepted loss).
#
extends Node

const Snapshot = preload("res://src/wc/save/ContinueSnapshot.gd")
const Store = preload("res://src/wc/save/ContinueStore.gd")

const QUIET_TIME := 0.6
const RETRY_DELAY := 5.0
const MAX_ATTEMPTS := 3

var store = Store.new()
# the round of the last checkpoint written (or loaded) for this game
var _saved_key := ""
var _game_id := ""
var _turn_key := ""
var _actions_this_turn := 0
var _quiet_for := 0.0
var _attempts := {}
var _retry_in := 0.0
var _seq := 0
var _connected_stack = null
# the last result, for the tests and the logs
var last_result := {}
var saves_written := 0
# the notice to show once on the board ("recovered from the backup")
var pending_notice := ""

func on_game_started(from_save: bool) -> void:
	var game_id = str(gameData.game_session.get("game_id", ""))
	if game_id != _game_id or !from_save:
		_saved_key = ""
		_attempts = {}
		_seq = 0
	_game_id = game_id
	_actions_this_turn = 0
	_quiet_for = 0.0
	_turn_key = ""
	var stack = gameData.theStack
	if stack and _connected_stack != stack:
		if !stack.is_connected("manual_interaction_added_to_stack", self, "_manual_action"):
			stack.connect("manual_interaction_added_to_stack", self, "_manual_action")
		_connected_stack = stack
	var continued = gameData.continue_loaded
	gameData.continue_loaded = {}
	if continued and str(continued.get("game_id", "")) == game_id:
		#the checkpoint that was just loaded: not written again
		_saved_key = _key()
		_turn_key = _saved_key
		_seq = int(continued.get("seq", 0))
		#the round saves of this game were archived: the rollback to the
		#start of this round works again
		if gameData.continue_eligible():
			gameData.save_round(gameData.current_round - 1)

func on_game_closed() -> void:
	_saved_key = "closed"
	_game_id = ""

func _manual_action(_details = null) -> void:
	_actions_this_turn += 1

func _key() -> String:
	return "%s:%d" % [_game_id, gameData.current_round]

func _process(delta: float) -> void:
	if !_active():
		_quiet_for = 0.0
		return
	var pc = gameData.phaseContainer
	if pc.current_step != CFConst.PHASE_STEP.PLAYER_TURN:
		_quiet_for = 0.0
		_turn_key = ""
		return
	var key = _key()
	if key != _turn_key:
		#a new player phase: its actions are counted from here
		_turn_key = key
		_actions_this_turn = 0
		_quiet_for = 0.0
	if key == _saved_key or _actions_this_turn > 0:
		return
	if _attempts.get(key, 0) >= MAX_ATTEMPTS:
		return
	if _retry_in > 0.0:
		_retry_in -= delta
		return
	if !is_quiet():
		_quiet_for = 0.0
		return
	_quiet_for += delta
	if _quiet_for < QUIET_TIME:
		return
	write_checkpoint()

func _active() -> bool:
	if !gameData.continue_eligible():
		return false
	if !gameData.is_game_started() or gameData._game_over or gameData._load_in_progress:
		return false
	if !_game_id or _game_id != str(gameData.game_session.get("game_id", "")):
		return false
	var pc = gameData.phaseContainer
	if !pc or !is_instance_valid(pc):
		return false
	if !cfc.NMAP.has("board") or !is_instance_valid(cfc.NMAP.board):
		return false
	return true

# nothing of the game is under way: the state is the one a load rebuilds
# (the stack, the flow, the windows and the step are all at rest)
static func is_quiet(ignore_pause := false) -> bool:
	var pc = gameData.phaseContainer
	if !pc or !is_instance_valid(pc):
		return false
	if !ignore_pause and cfc.game_paused:
		return false
	if !pc.would_be_ready_for_next_phase():
		return false
	var stack = gameData.theStack
	if !stack.is_idle() or !stack.is_phasecontainer_allowed_to_process():
		return false
	if gameData.next_ready_work() != "phase":
		return false
	if gameData.get_sequence_scripts(true):
		return false
	if gameData.attackers or gameData.immediate_encounters:
		return false
	if gameData._current_encounter and is_instance_valid(gameData._current_encounter):
		return false
	if gameData.user_input_ongoing or gameData.is_targeting_ongoing():
		return false
	if cfc.get_modal_menu() or cfc.is_process_ongoing():
		return false
	if gameData.is_announce_ongoing() or gameData.pending_network_ack():
		return false
	if cfc.NMAP.has("board") and cfc.NMAP.board.are_cards_still_animating():
		return false
	return true

# every hero is still to play its turn (none passed / finished yet)
static func all_heroes_active() -> bool:
	var pc = gameData.phaseContainer
	for hero_phase in pc.heroesStatus:
		if hero_phase.current_state != 0:
			return false
	return true

# writes the checkpoint now (the conditions are checked by _process)
func write_checkpoint() -> Dictionary:
	var key = _key()
	_attempts[key] = _attempts.get(key, 0) + 1
	if !all_heroes_active():
		_attempts[key] = MAX_ATTEMPTS
		last_result = {"ok": false, "error": "a hero already finished the turn"}
		return last_result
	var state = gameData.build_savedata()
	var envelope = Snapshot.make_envelope(state, gameData.game_session, {
		"kind": "round_start",
		"round": gameData.current_round,
		"phase": "PLAYER_TURN",
		"seq": _seq + 1,
	})
	var t0 = OS.get_ticks_usec()
	var result = store.save(envelope)
	result["ms"] = (OS.get_ticks_usec() - t0) / 1000.0
	result["round"] = gameData.current_round
	last_result = result
	if result["ok"]:
		_saved_key = key
		_seq += 1
		saves_written += 1
		cfc.LOG("{continue} checkpoint round %d saved (%s, %.1f ms)%s" % [gameData.current_round, _game_id,
				result["ms"], " replaced " + result["replaced_game_id"] if result["replaced_game_id"] else ""])
		if result["error"]:
			cfc.LOG("{continue} " + result["error"], true)
	else:
		_retry_in = RETRY_DELAY
		cfc.LOG("{error} continue checkpoint round %d not saved: %s" % [gameData.current_round, result["error"]], true)
	return result

# the game has progress that the continue save doesn't have (asked when
# leaving the game): false at the checkpoint itself, and for the games that
# have no continue save (multiplayer, tests, over)
func has_unsaved_progress() -> bool:
	if !_active():
		return false
	var pc = gameData.phaseContainer
	if _saved_key != _key():
		return true
	if pc.current_step != CFConst.PHASE_STEP.PLAYER_TURN or _actions_this_turn > 0:
		return true
	return !all_heroes_active()
