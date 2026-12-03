# Light on the side of the board whose phase it is: a blue light rising
# from the bottom of the screen over the player side (identity, allies,
# upgrades, supports, deck, hand) in the player phase, a red light coming
# down from the top over the enemy side (villain, schemes, encounter cards,
# engaged minions) in the villain phase. Strongest at the screen's edge,
# fading out softly across the middle (no sharp border). Nothing during
# setup, mulligan or the end of the round. Over the navy background
# (BoardBackground.gd).
#
# Display only: drawn under the cards, over the background. Card positions,
# sizes and clicks are not changed. The phase is read from the game's phase
# step (PhaseContainer.current_step).
#
# Created by the board (Board._ready). Local to this client.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Node2D

const ENEMY_COLOR := Color("ff4d4d")
const FRIEND_COLOR := Color("4d9dff")
#strength at the screen's edge, and in the side's middle
const EDGE_ALPHA := 0.30
const SIDE_ALPHA := 0.13
#how far past the border between the sides the light fades out
const BLEND := 90.0
#seconds for the tone to come / go when the phase changes
const FADE_TIME := 0.25

const _PLAYER_STEPS := [
	CFConst.PHASE_STEP.PLAYER_TURN,
	CFConst.PHASE_STEP.PLAYER_DISCARD,
	CFConst.PHASE_STEP.PLAYER_DRAW,
	CFConst.PHASE_STEP.PLAYER_READY,
	CFConst.PHASE_STEP.PLAYER_END,
]
const _VILLAIN_STEPS := [
	CFConst.PHASE_STEP.VILLAIN_THREAT,
	CFConst.PHASE_STEP.VILLAIN_ACTIVATES,
	CFConst.PHASE_STEP.VILLAIN_DEAL_ENCOUNTER,
	CFConst.PHASE_STEP.VILLAIN_REVEAL_ENCOUNTER,
	CFConst.PHASE_STEP.VILLAIN_PASS_PLAYER_TOKEN,
	CFConst.PHASE_STEP.VILLAIN_END,
]

#border between the two sides (board coordinates), -1: unknown
var _line_y := -1.0
#current strength of each tone, 0..1
var _player_amount := 0.0
var _villain_amount := 0.0

func _init():
	name = "ZoneTint"
	#under the cards (z_index 0 on the board), over the background
	z_index = -1

#top of the current hero's own row (identity / deck), or -1
func _player_side_top() -> float:
	if !cfc.NMAP.has("board") or !is_instance_valid(cfc.NMAP.board):
		return -1.0
	var board = cfc.NMAP.board
	var hero_id = board.get_viewed_hero_id() if board.has_method("get_viewed_hero_id") else gameData.get_current_local_hero_id()
	var top = INF
	for name in ["identity", "allies", "upgrade_support"]:
		var grid = cfc.NMAP.board.get_grid(name + str(hero_id))
		if is_instance_valid(grid) and grid.is_visible_in_tree():
			top = min(top, grid.rect_global_position.y)
	var deck = cfc.NMAP.get("deck" + str(hero_id))
	if is_instance_valid(deck):
		top = min(top, deck.global_position.y)
	return top if top != INF else -1.0

#"player", "villain" or "" (setup, mulligan, end of the round...)
func current_side() -> String:
	var phase_container = gameData.get("phaseContainer")
	if !is_instance_valid(phase_container):
		return ""
	var step = phase_container.current_step
	if step in _PLAYER_STEPS:
		return "player"
	if step in _VILLAIN_STEPS:
		return "villain"
	return ""

func _process(delta):
	var y = _player_side_top()
	if y >= 0:
		y -= 14
	var side = current_side()
	var step = delta / FADE_TIME
	var player_amount = move_toward(_player_amount, 1.0 if side == "player" else 0.0, step)
	var villain_amount = move_toward(_villain_amount, 1.0 if side == "villain" else 0.0, step)
	if abs(y - _line_y) > 0.5 or player_amount != _player_amount or villain_amount != _villain_amount:
		_line_y = y
		_player_amount = player_amount
		_villain_amount = villain_amount
		update()

func _draw():
	if _line_y < 0:
		return
	var size = get_viewport().get_visible_rect().size
	if _villain_amount > 0:
		#from the top edge down to just past the border
		_gradient(0.0, _line_y * 0.5, ENEMY_COLOR, EDGE_ALPHA * _villain_amount, SIDE_ALPHA * _villain_amount, size.x)
		_gradient(_line_y * 0.5, _line_y + BLEND, ENEMY_COLOR, SIDE_ALPHA * _villain_amount, 0.0, size.x)
	if _player_amount > 0:
		#from just above the border down to the bottom edge (under the hand)
		var middle = (_line_y + size.y) * 0.5
		_gradient(_line_y - BLEND, middle, FRIEND_COLOR, 0.0, SIDE_ALPHA * _player_amount, size.x)
		_gradient(middle, size.y, FRIEND_COLOR, SIDE_ALPHA * _player_amount, EDGE_ALPHA * _player_amount, size.x)

#a band from y top to y bottom, its alpha going from top_alpha to bottom_alpha
func _gradient(top: float, bottom: float, color: Color, top_alpha: float, bottom_alpha: float, width: float) -> void:
	if bottom <= top:
		return
	var top_color = Color(color.r, color.g, color.b, top_alpha)
	var bottom_color = Color(color.r, color.g, color.b, bottom_alpha)
	draw_polygon(PoolVector2Array([Vector2(0, top), Vector2(width, top), Vector2(width, bottom), Vector2(0, bottom)]),
			PoolColorArray([top_color, top_color, bottom_color, bottom_color]))
