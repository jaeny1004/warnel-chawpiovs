# warning-ignore-all:UNUSED_ARGUMENT
# warning-ignore-all:RETURN_VALUE_DISCARDED

class_name HeroPhase
extends Control

enum State {
	ACTIVE,
	FINISHED
}

var hero_index
var current_state = State.ACTIVE
var grayscale_tex:Texture
var color_tex:Texture

const face_size := Vector2(100, 100)

onready var heroNode : TextureRect = get_node("%hero")
onready var label := get_node("%Label")
onready var network_activity := get_node("%NetworkActivity")
onready var selected :=  get_node("%ColorRect")
onready var ping :=  get_node("%Ping")
onready var first_player :=  get_node("%FirstPlayer")
onready var control = get_node("%Control")
var _ping_color = null

# Declare member variables here. Examples:
# var a = 2
# var b = "text"

# Called when the node enters the scene tree for the first time.
func _ready():
	selected.visible = false
	network_activity.visible = false
	
	update_picture()
	scripting_bus.connect("current_playing_hero_changed", self, "_current_playing_hero_changed")
	gameData.connect("game_state_changed", self, "_game_state_changed")
	gameData.connect("first_player_changed", self, "_first_player_changed")
	
	scripting_bus.connect("card_moved_to_hand", self, "_card_moved_zone")
	scripting_bus.connect("card_moved_to_board", self, "_card_moved_zone")
	scripting_bus.connect("card_moved_to_pile", self, "_card_moved_zone")		
	_update_labels()

	if hero_index == gameData.first_player_hero_id():
		first_player.visible = true
	else:
		first_player.visible = false	
	
	get_node("%VerticalHighlights").self_modulate = CFConst.FOCUS_COLOUR_ACTIVE
	get_node("%HorizontalHighlights").self_modulate = CFConst.FOCUS_COLOUR_ACTIVE
	compute_focus_neighbors()

func _process(_delta):
	_update_view_frame()
	if (gameData.get_current_local_hero_id() == hero_index):
		selected.visible = true
	else:
		selected.visible = false
	
	var network_owner = gameData.get_network_id_by_hero_id(hero_index)
	var ping_int = cfc.get_avg_ping(network_owner)
	var ping_text
	var ping_color
	if ping_int:
		ping_text = str(ping_int) + " ms"
		if ping_int < 100:
			ping_color = Color8(50, 255, 50)
		elif ping_int < 200:
			ping_color = Color8(220, 150, 50)
		else:
			ping_color = Color8(255, 50, 50)
	elif !cfc.game_settings.get("show_fps", false):
		#UI 4-4: no FPS on the battle screen unless asked ("show_fps" in
		#settings.json; the developer menu's Performance page shows it too)
		ping_text = ""
		ping_color = _ping_color
	else:
		var fps = Performance.get_monitor(Performance.TIME_FPS)
		ping_text = str(fps) + " fps"
		if fps > 40:
			ping_color = Color8(50, 255, 50)
		elif fps > 20:
			ping_color = Color8(220, 150, 50)
		else:
			ping_color = Color8(255, 50, 50)
	#a colour override is a theme change for the label (and a new layout
	#of its container), even with the same colour: only on changes
	if ping.text != ping_text:
		ping.text = ping_text
	if ping_color != _ping_color:
		_ping_color = ping_color
		ping.add_color_override("font_color", ping_color)

	if gameData.phaseContainer.current_step == CFConst.PHASE_STEP.PLAYER_TURN:
		match current_state:
			State.ACTIVE:
				heroNode.texture = color_tex
			State.FINISHED:		
				heroNode.texture = grayscale_tex		
	else:			
		if hero_index in gameData.get_currently_playing_hero_ids():
			heroNode.texture = color_tex
		else:
			heroNode.texture = grayscale_tex

	#automated gui activity overrides previous decision
	if gameData.auto_gui_activity_ongoing():
		heroNode.texture = grayscale_tex

	if gameData.is_multiplayer_game:
		var remote_activity = gameData.theStack.is_waiting_for_remote_player()
		if hero_index in remote_activity:
			network_activity.visible = true
		else:
			network_activity.visible = false

#
# multiplayer: the portraits also choose whose field is shown (local
# display only, see Board.view_hero). A gold frame and "VIEWING" mark the
# hero whose field is shown; the existing highlight still marks the hero
# this player controls
#
var _view_frame: Control = null
func _update_view_frame() -> void:
	var viewing = false
	var turn = false
	var target = false
	#UI 4-4: the turn mark in a single player game too
	if gameData.get_team_size() <= 1:
		var phases1 = gameData.phaseContainer
		if is_instance_valid(phases1):
			turn = phases1.current_step == CFConst.PHASE_STEP.PLAYER_TURN and current_state != State.FINISHED
	elif cfc.NMAP.has("board") and is_instance_valid(cfc.NMAP.board) \
			and cfc.NMAP.board.has_method("get_viewed_hero_id"):
		viewing = cfc.NMAP.board.get_viewed_hero_id() == hero_index
		var phases = gameData.phaseContainer
		if is_instance_valid(phases):
			#still playing in the player phase (the heroes play at the same time)
			turn = phases.current_step == CFConst.PHASE_STEP.PLAYER_TURN and current_state != State.FINISHED
			#the villain's / an enemy's activation (or an encounter) is for this hero
			target = (phases.current_step in [CFConst.PHASE_STEP.VILLAIN_ACTIVATES, CFConst.PHASE_STEP.VILLAIN_REVEAL_ENCOUNTER]) \
					and int(gameData.get_current_activity_hero_target()) == hero_index
	var any = viewing or turn or target
	if any and !_view_frame:
		_view_frame = _ViewFrame.new()
		_view_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		control.add_child(_view_frame)
	if _view_frame:
		_view_frame.visible = any
		if any:
			var r = selected.get_rect()
			_view_frame.rect_position = r.position
			_view_frame.rect_size = r.size
			_view_frame.mine = gameData.can_i_play_this_hero(hero_index)
			if _view_frame.viewing != viewing or _view_frame.turn != turn or _view_frame.target != target:
				_view_frame.viewing = viewing
				_view_frame.turn = turn
				_view_frame.target = target
				_view_frame.update()

class _ViewFrame extends Control:
	#UI 4-4 (ui44_design_pack, docs/DESIGN_SYSTEM.md): the hero whose turn
	#it is and the hero whose field is shown (see _draw); the villain's
	#target: red frame and tag
	const UI44 = preload("res://src/wc/ui/UI44.gd")
	var viewing := false
	var turn := false
	var target := false
	var mine := false
	func _t(key: String, english: String) -> String:
		var text = TranslationServer.translate(key)
		return english if text == key else text
	#UI 4-4-3: no text banners. Current turn: gold frame + a small gold
	#arrow left of the portrait. Field shown (multiplayer): a small blue eye
	#left of the portrait, and a blue frame when it isn't also the current
	#turn (the gold frame then stays, the eye tells the rest). Outside the
	#picture, no input (clicks reach the portrait), no animation
	const MARK_X := -9.0
	const EYE_X := -13.0
	func _turn_arrow() -> void:
		var cy = rect_size.y / 2
		var pts = PoolVector2Array([Vector2(MARK_X - 5, cy - 8), Vector2(MARK_X + 4, cy), Vector2(MARK_X - 5, cy + 8)])
		draw_colored_polygon(PoolVector2Array([pts[0] + Vector2(1, 1), pts[1] + Vector2(1, 1), pts[2] + Vector2(1, 1)]), Color(0, 0, 0, 0.5))
		draw_colored_polygon(pts, UI44.GOLD)
	func _view_eye() -> void:
		var c = Vector2(EYE_X, rect_size.y - 13)
		draw_circle(c, 12.5, UI44.INK)
		draw_circle(c, 11.0, UI44.BLUE)
		var eye = PoolVector2Array()
		for i in 13:
			var t = PI * i / 12.0
			eye.append(c + Vector2(-8.0 * cos(t), -5.0 * sin(t)))
		for i in range(1, 12):
			var t = PI * i / 12.0
			eye.append(c + Vector2(8.0 * cos(t), 5.0 * sin(t)))
		draw_colored_polygon(eye, UI44.IVORY)
		draw_circle(c, 2.8, UI44.INK)
	func _draw():
		if target:
			draw_rect(Rect2(Vector2(2, 2), rect_size - Vector2(4, 4)), Color("ff4040"), false, 3.0)
			var font = UI44.title_font(15)
			var text = tr("TARGET")
			var w = font.get_string_size(text).x
			draw_rect(Rect2(Vector2(rect_size.x - w - 10, 4), Vector2(w + 6, font.get_height())), Color(0.07, 0.09, 0.16, 0.92), true)
			draw_string(font, Vector2(rect_size.x - w - 7, 4 + font.get_ascent()), text, Color("ff6b6b"))
		if turn:
			draw_rect(Rect2(Vector2(-3, -3), rect_size + Vector2(6, 6)), UI44.INK, false, 6.0)
			draw_rect(Rect2(Vector2(-3, -3), rect_size + Vector2(6, 6)), UI44.GOLD, false, 3.0)
			_turn_arrow()
		elif viewing:
			draw_rect(Rect2(Vector2(-3, -3), rect_size + Vector2(6, 6)), UI44.INK, false, 6.0)
			draw_rect(Rect2(Vector2(-3, -3), rect_size + Vector2(6, 6)), UI44.BLUE.lightened(0.25), false, 3.0)
		if viewing:
			_view_eye()

#a click on a portrait: another player's field is shown (no control
#change), and my portrait brings mine back. Otherwise (the field shown is
#this portrait's, or this player controls that hero too) as before: pass /
#end of the phase, or switch to that hero
func _view_click() -> bool:
	if gameData.get_team_size() < 2 or !cfc.NMAP.has("board") or !is_instance_valid(cfc.NMAP.board):
		return false
	var board = cfc.NMAP.board
	if !board.has_method("view_hero") or hero_index == board.get_viewed_hero_id():
		return false
	if hero_index in gameData.get_my_heroes() and hero_index != gameData.get_current_local_hero_id():
		return false
	board.view_hero(hero_index)
	return true

func init_hero(_hero_index):
	hero_index = _hero_index

	
func update_picture():	
	var hero_deck_data = gameData.get_team_member(hero_index)["hero_data"]
 
	var imgtex = cfc.get_hero_portrait(hero_deck_data.get_hero_id())
	if (imgtex):
		color_tex = imgtex
		grayscale_tex = WCUtils.to_grayscale(color_tex)
		heroNode.texture = imgtex
		heroNode.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED

#We keep a lot of logic outside of this GUI function to allow for automated tests		
func _on_HeroPhase_gui_input(event):	
	if event is InputEventMouseButton: #TODO better way to handle Tablets and consoles
		if event.button_index == BUTTON_LEFT and event.pressed:
			if _view_click():
				accept_event()
				return
			var _result = heroPhase_action()
	elif event is InputEvent:
		if event.is_action_pressed("ui_accept"):
			var _result = heroPhase_action()
			if _result:
				#the black cover event (used in gamepad input)
				#prevents the game from proceeding because it is an Announcer's announce
				#we force remove it here to proceed to next phase or interrupt 
				gameData.theAnnouncer.stop_black_cover()

func can_hero_phase_action() -> bool:
	if !gameData.theStack.is_player_allowed_to_click():
		return false
	
	if gameData.gui_activity_ongoing():
		return false
	
	if (hero_index == gameData.get_current_local_hero_id()):
		#special case: cannot switch my status from inactive to active outside of main player phase
		if (current_state == State.FINISHED) and (gameData.phaseContainer.current_step != CFConst.PHASE_STEP.PLAYER_TURN):
			return false
	return true	

var _last_can_hero_pass_msg = ""
func can_hero_pass_warning_msg(string):
	if string == _last_can_hero_pass_msg:
		return
	_last_can_hero_pass_msg = string
	gameData.display_debug(_last_can_hero_pass_msg )
	
func can_hero_pass() -> bool:
	if (hero_index != gameData.get_current_local_hero_id()):
		can_hero_pass_warning_msg("can_hero_pass refused because not local_hero_id")
		return false
		
	if (!gameData.is_interrupt_mode()):
		return false
	
	if !hero_index in (gameData.get_currently_playing_hero_ids()):
		can_hero_pass_warning_msg("can_hero_pass refused because get_currently_playing_hero_ids")
		return false
		
	if !hero_index in (gameData.get_my_heroes()):
		can_hero_pass_warning_msg("can_hero_pass refused because not my hero")		
		return false
		
	if !gameData.theStack.is_player_allowed_to_pass():
		can_hero_pass_warning_msg("can_hero_pass refused because theStack.is_player_allowed_to_pass")		
		return false
	
	return true

func heroPhase_action() -> bool:
	if !can_hero_phase_action():
		return false	
	if (hero_index == gameData.get_current_local_hero_id()):
		if can_hero_pass():
			GameRecorder.add_entry(GameRecorder.ACTIONS.PASS, str(self.hero_index) )
			gameData.interrupt_player_pressed_pass(self.hero_index)		
			#return to default
			cfc.NMAP.board.grab_default_focus()
		else:
			GameRecorder.add_entry(GameRecorder.ACTIONS.NEXT_PHASE, str(self.hero_index))
		cfc._rpc(self,"switch_status")
	else:	
		gameData.select_current_playing_hero(hero_index)
	return true
	
remotesync func switch_status(forced_state:int = -1):
	var old_state = current_state
	if (forced_state == -1):
		current_state+=1
	else:
		current_state = forced_state
		
	if (current_state > State.FINISHED):
		current_state = State.ACTIVE
		
	if current_state == old_state:
		#don't do anything if no change
		return
			
	_update_labels()
	var parent = gameData.phaseContainer
	if parent and is_instance_valid(parent):
		parent.check_end_of_player_phase()
				
func _current_playing_hero_changed (trigger_details: Dictionary = {}):
	var new_hero_index = trigger_details["after"]
	if (new_hero_index == hero_index) and (current_state == State.FINISHED):
		cfc._rpc(self,"switch_status") #This also calls update_labels
	else:		
		_update_labels()
			
	compute_focus_neighbors()		

func get_label_text():
	return label.text

func _update_labels():
	var new_hero_index = gameData.get_current_local_hero_id()
	if (gameData.can_i_play_this_hero(hero_index)):
		if (new_hero_index == hero_index):
			if (can_hero_pass()):
				label.text = "PASS"
			else:
				label.text = "Finished?"
		else:
			label.text = "Select"
			if current_state == State.FINISHED:
				label.text = "Ready for Villain"
	else:
		label.text = "Your Friend"
	if current_state == State.FINISHED:
		label.text = "Ready for Villain"
	
	if label.text == "Ready for Villain" and gameData.phaseContainer.current_step != CFConst.PHASE_STEP.PLAYER_TURN:
		label.text = "--"
	#the local player's current hero: its End Turn / Pass action is shown by
	#the button next to the portraits (NotificationLayer), not over the
	#portrait. Other portraits keep their text (Select, Your Friend...)
	label.visible = !(gameData.can_i_play_this_hero(hero_index) and hero_index == new_hero_index)					

func _game_state_changed(_details:Dictionary):
	_update_labels()

func _first_player_changed(details:Dictionary):
	var new_first_player = details["after"]
	if new_first_player == hero_index:
		first_player.visible = true
	else:
		first_player.visible = false

#
# Game controller related functions
#

func compute_focus_neighbors():
	var target_control = null
	var hero_id = gameData.get_current_local_hero_id()
			
	#but we're trting to get to the rightmost card in the current hand
	var hand_name = "hand" + str(hero_id)	
	if cfc.NMAP.has(hand_name):
		var rightmost_card = cfc.NMAP[hand_name].get_rightmost_card()
		if rightmost_card:
			target_control = rightmost_card.get_focus_control()

	#fallback is hero card
	if !target_control:
		var target_card = gameData.get_identity_card(hero_id)
		if target_card:
			target_control = target_card.get_focus_control()	

		
	if target_control:	
		 control .focus_neighbour_left = target_control.get_path()

func _card_moved_zone(_card, details):
	var hero_id = gameData.get_current_local_hero_id()
	var hand_name = "hand" + str(hero_id)
	for k in ["source", "destination"]:
		if details[k].to_lower() == hand_name:
			compute_focus_neighbors()
			return	


func gain_focus():
	if gamepadHandler.is_mouse_input():
		return
	gameData.theAnnouncer.black_cover(gameData.phaseContainer)	
	get_node("%VerticalHighlights").visible = true
	get_node("%HorizontalHighlights").visible = true
	#this is a small picture so we make it brighter than cards when it gains focus
	heroNode.self_modulate = CFConst.FOCUS_CARD_MODULATE * 1.1
	heroNode.self_modulate.a = 1.0	

	
func lose_focus():
	get_node("%VerticalHighlights").visible = false
	get_node("%HorizontalHighlights").visible = false
	heroNode.self_modulate = Color(1.0, 1.0, 1.0, 1.0)
	gameData.theAnnouncer.stop_black_cover()
	
func enable_focus_mode():
	 control .focus_mode = Control.FOCUS_ALL

func disable_focus_mode():
	 control .focus_mode = Control.FOCUS_NONE


func _on_Control_focus_entered():
	gain_focus()


func _on_Control_focus_exited():
	lose_focus()
	
func grab_focus():
	control.grab_focus()

func _input(event):
	if gamepadHandler.is_ui_cancel_pressed(event):
		#Esc (keyboard) only closes or folds windows (UICancelRouter): giving
		#up an interrupt is done with the PASS button itself. The cancel
		#button of a controller keeps its PASS shortcut
		if !(event is InputEventJoypadButton):
			return
		if !can_hero_pass():
			return
		grab_focus()
		heroPhase_action()	
