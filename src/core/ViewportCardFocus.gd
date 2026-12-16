# This class is meant to serve as your main scene for your card game
# In that case, it will enable the game to use hovering viewports
# For displaying card information
class_name ViewportCardFocus
extends Node2D

const WAIT_BEFORE_PREVIEW = 0.7

signal show_card_focus_changed(value)

export(PackedScene) var board_scene : PackedScene
export(PackedScene) var info_panel_scene : PackedScene
# This array holds all the previously focused cards.
var _previously_focused_cards := {}
# This var hold the currently focused card duplicate.
var _current_focus_source : Card = null

onready var left_container = $VBC/CardDisplay/Left
onready var left_card_container = $VBC/CardDisplay/Left/Container
onready var left_text_container = $VBC/CardDisplay/Left/MsgContainer
onready var right_container = $VBC/CardDisplay/Right

onready var world_environemt : WorldEnvironment = $WorldEnvironment
var viewport

var canonical_size:= Vector2(0,0)
var vbc_rect_offset:= Vector2(0,0)

var show_card_focus = true

#where the closeup card is shown (screen coordinates)
var last_display_rect := Rect2()

func _process(_delta:float):
#	display_debug_info()
	resize()
	_check_placement()

func resize():
	if _current_focus_source and is_instance_valid(_current_focus_source):
		var card = _previously_focused_cards[_current_focus_source]
		card.get_parent().rect_min_size = 	card.card_size*card.scale
	pass
	

func display_debug_info():
	if !OS.has_feature("debug"):
		return

	var debug_node = get_node_or_null("Debug")	
	
	if !cfc._debug:
		if debug_node:
			debug_node.visible = false
		return
	

	if !debug_node:
		debug_node = Label.new()
		debug_node.name = "Debug"
		debug_node.rect_position = Vector2(0, 200)
		add_child(debug_node)
		
	var result =""
	var vsize = get_tree().get_root().size
	var mouse_pos = get_global_mouse_position()
	var hand_pos = cfc.NMAP["hand1"].global_position
	result += "viewport size:" + str(vsize.x) + "x" + str(vsize.y) + "\n"
	result += "cfc.screenscale" + str(cfc.screen_scale.x) + "x" + str(cfc.screen_scale.x) + "\n"
	result += "cfc.hardcoded_pos_modifier" + str(cfc.hardcoded_positions_modifier.x) + "x" + str(cfc.hardcoded_positions_modifier.x) + "\n"	
	result += "mouse position" + str(mouse_pos.x) + "x" + str(mouse_pos.y) + "\n"
	result += "hand_position" + str(hand_pos.x) + "x" + str(hand_pos.y) + "\n"
	debug_node.text = result

# Called when the node enters the scene tree for the first time.
func _ready():
	$VBC.visible = false
	viewport = get_tree().get_root()
	cfc.map_node(self)
	var glow_enabled = cfc.game_settings.get('glow_enabled', true)
	world_environemt.environment.glow_enabled = glow_enabled
	
	var glow_intensity = cfc.game_settings.get('glow_intensity', world_environemt.environment.glow_intensity)
	world_environemt.environment.glow_intensity = glow_intensity
	
	# We use the below while to wait until all the nodes we need have been mapped
	# "hand" should be one of them.
	var board = board_scene.instance()
	add_child(board)
	if not cfc.are_all_nodes_mapped:
		yield(cfc, "all_nodes_mapped")
	# warning-ignore:return_value_discarded
	
	move_child($VBC, board.get_index() + 1)
	
	scripting_bus.connect("card_reloaded", self, "_on_card_reloaded")
	get_viewport().connect("size_changed",self,"_on_Viewport_size_changed")
	_on_Viewport_size_changed()
	for container in get_tree().get_nodes_in_group("card_containers"):
		container.re_place()

func add_card(card, parent_card):
	card.visible = true
	if true:
		for c in left_card_container.get_children():
			left_card_container.remove_child(c)
		left_card_container.rect_min_size = card.card_size * card.scale
		left_card_container.rect_size = left_card_container.rect_min_size
		left_card_container.add_child(card)

	#UI 4-4-1: the reasons a card in hand can't be played ("Must be in hero
	#form"...) are no longer shown under the zoomed card (the panel, its
	#icon and its space). The check itself is unchanged: the card still
	#can't be played, and playable cards keep their highlight.
	var msg = ""

	if msg:
		left_text_container.visible = true
		var label:Label = get_node("%InfoLabel")
		label.text = msg
	else:
		left_text_container.visible = false	

	#attempt at fixing a nasty bug where card shows up rotated
	reposition()
	

func remove_card():
	pass

func remove_all_cards():
	for container in [left_card_container]:
		for c in container.get_children():
			container.remove_child(c)

func reposition_vbc():
	var mouse_pos: Vector2
	if gamepadHandler.is_mouse_input():
		mouse_pos = get_global_mouse_position()	
	else:
		mouse_pos = gamepadHandler.get_approx_position()	
	
	$VBC.margin_right = 0
	$VBC.margin_bottom = 0
	
	var display_size = Vector2(0,0)
	var display_position = Vector2(0,0)
	var view_size = get_viewport().size / cfc.screen_scale
	var spacer = 15
	$VBC.visible = false
	
	if _current_focus_source and is_instance_valid(_current_focus_source):	
		var preview_card = _current_focus_source #_previously_focused_cards[_current_focus_source]
		var card = _current_focus_source

		#
		#use cases where we don't want to show the preview
		#
		var show_preview = true
		#settings can choose to hide cards in hands
		if card.get_state_exec() == "hand":

			show_preview = cfc.game_settings.get("show_hand_cards_preview", true)
		
		#if the screen is crowded with menus, we don't show the preview			
		if gameData.theAnnouncer.is_right_side_announce_ongoing(false):
			var modal_menu = cfc.get_modal_menu()
			if modal_menu and modal_menu.visible:
				show_preview = false
		
		
		if !show_preview:
			$VBC.visible = false
			return
		
		
		$VBC.visible = true			
		#We're showing the preview! keep processing	
		var multiplier =  preview_card.focused_scale #* cfc.curr_scale		
		display_size = preview_card.canonical_size * multiplier
		var board_card_size = card.card_size * card.scale
		var board_top_left_corner = card._control.get_global_position()
		var source_bounding:Rect2 = Rect2(board_top_left_corner,board_card_size)
		if !source_bounding.has_point(mouse_pos):
			mouse_pos = board_top_left_corner + Vector2(10, 10)		
		if (card._horizontal and card.get_is_faceup()):
			$VBC.rect_rotation = 90
			vbc_rect_offset = Vector2 ( display_size.y, 0)
			display_size = Vector2( display_size.y,  display_size.x)
			board_card_size = Vector2(board_card_size.y, board_card_size.x)
			board_top_left_corner.x = board_top_left_corner.x - board_card_size.x 
		else:
			$VBC.rect_rotation = 0
			vbc_rect_offset = Vector2 (0,0)
		
		#room on the right for the copy's tokens, which stick out of the card
		var token_room = _token_room(card, display_size)
		var choice = _choose_display_place(display_size + Vector2(token_room, 0), source_bounding, view_size, spacer)
		if choice.empty():
			#no place that leaves the windows and buttons visible: hidden
			#for now
			$VBC.visible = false
			last_display_rect = Rect2()
			_placement_signature = _protected_signature(view_size)
			return
		display_position = choice["position"]
		$VBC.rect_scale = Vector2(choice["scale"], choice["scale"])
		vbc_rect_offset *= choice["scale"]
		last_display_rect = Rect2(display_position, (display_size + Vector2(token_room, 0)) * choice["scale"])
		_placement_signature = _protected_signature(view_size)
		

					
		#For testing: create two ColorRect nodes as children of Main.tscn
		#named  ColorRect and ColorRect2
#		var color_rect = get_node("%ColorRect")
#		color_rect.rect_min_size = source_bounding.size	
#		color_rect.rect_size = color_rect.rect_min_size
#		color_rect.rect_position = source_bounding.position
#		color_rect.visible = true
#
#		var color_rect2 = get_node("%ColorRect2")
#		color_rect2.rect_min_size = vbc_bounding.size	
#		color_rect2.rect_size = color_rect2.rect_min_size
#		color_rect2.rect_position = vbc_bounding.position
#		color_rect2.visible = true

	$VBC.rect_position = display_position + vbc_rect_offset


func reposition():
#	if show_card_focus:
#		$VBC.visible = true
#	else:
#		$VBC.visible = false
	
	reposition_vbc()
	return

func garbage_collection():
	# The below performs some garbage collection on previously focused cards.
	var to_delete = []
	for c in _previously_focused_cards:
		if not is_instance_valid(_previously_focused_cards[c]) or not is_instance_valid(c):
			to_delete.append(c)
			continue
		var current_dupe_focus: Card = _previously_focused_cards[c]
		
		#TODO I've had cards stuck in limbo that show up and are impossible
		#to remove from the preview mode. This is an attempt to fix this 
		if current_dupe_focus.state == Card.CardState.IN_PILE:
			to_delete.append(c)
		# We don't delete old dupes, to avoid overhead to the engine
		# insteas, we just hide them.
		if _current_focus_source != c:
			current_dupe_focus.visible = false
	for c in to_delete:
		forget_card(c)

func forget_card(c):
	var dupe = _previously_focused_cards[c]
	if is_instance_valid(dupe):
		#This is dumb but I have to add the child somewhere
		#to prevent it from showing up in stray nodes
		var parent = dupe.get_parent()
		if !is_instance_valid(parent):
			cfc.add_child(dupe)
		dupe.queue_free()
	var _found = _previously_focused_cards.erase(c)	
	if _current_focus_source == c:
		_current_focus_source = null
	if is_instance_valid(c):	
		c.disconnect("card_texture_changed",self , "_on_texture_reloaded")	

# Displays the card closeup in the Focus viewport
func focus_card(card: Card, _show_preview := true) -> void:
	if !show_card_focus:
		return
			
	# We check if we're already focused on this card, to avoid making duplicates
	# the whole time		
	if _current_focus_source != card:
		
		#cleanup previous card focus state in case something fishy happened (I've seen it with my own eyes!)
		if is_instance_valid(_current_focus_source):
			_current_focus_source.lose_focus()
		
		#remove children cards to always only keep one displayed
		remove_all_cards()
		_current_focus_source = card		
		# We make a duplicate of the card to display and add it on its own in
		# our viewport world
		# This way we can standardize its scale and look and not worry about
		# what happens on the table.
		var dupe_focus: Card
		#a copy (e.g. a card in a selection or payment window): its closeup
		#is made from the real card, which is on the board (its numbers,
		#health, tokens and current face, as the board shows them)
		var model = card
		if card.get("is_duplicate_of") and is_instance_valid(card.is_duplicate_of):
			model = card.is_duplicate_of
		#a kept copy made before the card changed (e.g. an identity that changed
		#form: same card, other side): made again, never shown with the other
		#side's picture and numbers
		if _previously_focused_cards.has(card) and is_instance_valid(_previously_focused_cards[card]) 				and _previously_focused_cards[card].canonical_id != model.canonical_id:
			forget_card(card)
			_current_focus_source = card
		if _previously_focused_cards.has(card) and is_instance_valid(_previously_focused_cards[card]):
			dupe_focus = _previously_focused_cards[card]
			add_card(dupe_focus, card)
			# warning-ignore:return_value_discarded
			dupe_focus.set_is_faceup(model.is_faceup, true)
			dupe_focus.is_viewed = model.is_viewed
			# While a dupe is not displayed it has no parent, so the flips
			# forwarded to it by the original card are skipped by
			# set_is_faceup (but the WC override still hides the front on
			# facedown). Its front/back visibility can't be trusted: force it.
			_sync_dupe_flip_visuals(dupe_focus)
			var tokens_dict = model.tokens.export_to_json()
			dupe_focus.tokens.load_from_json(tokens_dict)
		else:
			dupe_focus = model.duplicate(DUPLICATE_USE_INSTANCING)
			card.connect("card_texture_changed", self, "_on_texture_reloaded")
			dupe_focus.is_duplicate_of = model
			dupe_focus.name = dupe_focus.name + "-VBC"
			dupe_focus.remove_from_group("cards")
			_extra_dupe_preparation(dupe_focus, model)
			# We display a "pure" version of the card
			# This means we hide buttons, tokens etc
			dupe_focus.set_state(Card.CardState.VIEWPORT_FOCUS)
			
			#remove unecessary children
			if dupe_focus.targeting_arrow:
				dupe_focus.targeting_arrow.queue_free()

			dupe_focus.set_position(Vector2(0,0))						
			add_card(dupe_focus, card)
			_extra_dupe_ready(dupe_focus, model)
			#its tokens made again from the card's (as when a copy is reused): the
			#copies made by duplicate() lose what their script knew (a status
			#shown with its picture...)
			if is_instance_valid(dupe_focus.tokens):
				dupe_focus.tokens.load_from_json(model.tokens.export_to_json())

			dupe_focus.is_faceup = model.is_faceup
			dupe_focus.is_viewed = model.is_viewed
			# The visibility/scale of front and back were copied from the
			# original, which may be in the middle of a flip animation: force them.
			_sync_dupe_flip_visuals(dupe_focus)
		_current_focus_source = card
		
	
		
		for c in _previously_focused_cards.values():
			if not is_instance_valid(c):
				continue
			if c != dupe_focus:
				c.visible = false
			else:
				c.visible = true
		# We store all our previously focused cards in an array, and clean them
		# up when they're not focused anymore
		_previously_focused_cards[card] = dupe_focus

							
		garbage_collection()
		reposition()

		#shown at once (it used to be hidden WAIT_BEFORE_PREVIEW seconds)
		return
			

# Instantly shows the front or back of a focus dupe to match its
# is_faceup/is_viewed state, regardless of what its containers currently show
func _sync_dupe_flip_visuals(dupe_focus: Card) -> void:
	if dupe_focus.is_faceup or dupe_focus.is_viewed:
		dupe_focus._flip_card(dupe_focus._card_back_container, dupe_focus._card_front_container, true)
	else:
		dupe_focus._flip_card(dupe_focus._card_front_container, dupe_focus._card_back_container, true)

func _on_texture_reloaded(card):
	if _previously_focused_cards.has(card):
		forget_card(card)

func _on_card_reloaded(card, _details):
	if _previously_focused_cards.has(card):
		forget_card(card)

# Hides the focus viewport when we're done looking at it
func unfocus(card: Card, _force := false) -> void:
	#(idle cards call this every frame: only the card shown matters)
	if _current_focus_source != card:
		return
	_current_focus_source = null
	garbage_collection()
	reposition()


# Tells the currently focused card to stop focusing.
func unfocus_all() -> void:
	#(the focused card may have been freed since)
	if !is_instance_valid(_current_focus_source):
		_current_focus_source = null
	if _current_focus_source:
		_current_focus_source.set_to_idle()
		garbage_collection()
		reposition()


# Overridable function for games to extend preprocessing of dupe card
# before adding it to the scene
func _extra_dupe_preparation(dupe_focus: Card, card: Card) -> void:
	#(a card drawn bigger on the board, AbilityAlert: the copy is shown at
	#its own size, duplicate() copies the scale)
	dupe_focus.get_node("Control").rect_scale = Vector2(1, 1)
	#(a card whose picture is changing, e.g. an identity that changed form:
	#the copy shows the new picture, never the old one left over it)
	if card.has_method("_end_dupe_texture_transition"):
		card._end_dupe_texture_transition(dupe_focus)
	dupe_focus.canonical_name = card.canonical_name
	dupe_focus.canonical_id = card.canonical_id
	dupe_focus.properties = card.properties.duplicate()



# Overridable function for games to extend processing of dupe card
# after adding it to the scene
# warning-ignore:unused_argument
# warning-ignore:unused_argument
func _extra_dupe_ready(dupe_focus: Card, card: Card) -> void:
	dupe_focus.set_card_art()
	dupe_focus.refresh_card_front()
	var multiplier =  dupe_focus.focused_scale #* cfc.curr_scale
	if CFConst.VIEWPORT_FOCUS_ZOOM_TYPE == "scale":
		dupe_focus.scale = Vector2(1,1) * multiplier
	else:
		dupe_focus.resize_recursively(dupe_focus._control, multiplier)
		dupe_focus.get_card_front().scale_to( multiplier)
		dupe_focus.tokens.token_drawer(false, true)

	dupe_focus.scale = Vector2(2,2) 

	#TODO (this is a hack, those duplicates shouldn't be here in the first place)
	# cleaning up some duplicate/incorrect nodes here (including a duplicate tokendrawer),
	# not sure how they arrived here in the first place
	for container in [dupe_focus, dupe_focus._control]:
		for child in container.get_children():
			if "@" in child.name:
				child.queue_free()	
	
	
func _input(event):				
	if event.is_action_pressed("ui_toggle_big_card"):
		show_card_focus = !show_card_focus
		emit_signal("show_card_focus_changed", show_card_focus)
		reposition()		


# Takes care to resize the child viewport, when the main viewport is resized
func _on_Viewport_size_changed() -> void:
	resize()
	


func toggle_glow(is_enabled := true) -> void:
	world_environemt.environment.glow_enabled = is_enabled


func show_options_menu():
	$OptionsMenu.show_me()

func get_main_viewport():
	return viewport 

func queue_free():
	for c in _previously_focused_cards.keys():
		forget_card(c)	
	.queue_free()

#
# closeup placement: on the right of the screen when it covers nothing
# important, else in the next free place
#

#screen areas the closeup must not cover (board HUD buttons at the top
#right, phase button and portraits at the bottom right, windows on the
#right, an open selection window)
func _protected_rects(view_size: Vector2) -> Array:
	var rects = []
	#[Round | Phase] [LOG] [AUTO] [options] (see NotificationLayer)
	rects.append(Rect2(view_size.x * 0.55, 0, view_size.x * 0.45, 56))
	if cfc.NMAP.has("board") and is_instance_valid(cfc.NMAP.board):
		var layer = cfc.NMAP.board.get_node_or_null("NotificationLayer")
		if layer and layer.get("_turn_button") and layer._turn_button.visible:
			rects.append(layer._turn_button.get_global_rect().grow(8))
		if gameData.phaseContainer:
			for hero_phase in gameData.phaseContainer.heroesStatus:
				if is_instance_valid(hero_phase) and hero_phase.is_visible_in_tree():
					rects.append(hero_phase.get_node("%ColorRect").get_global_rect().grow(8))
	#windows shown on the right of the screen (interrupts, stack events)
	if gameData.theAnnouncer:
		for announce in gameData.theAnnouncer.ongoing_announces:
			var scene = announce.get("storage", {}).get("scene", null)
			if is_instance_valid(scene) and scene.get("control") and scene.visible:
				var control: Control = scene.control
				rects.append(Rect2(control.get_global_position(), control.rect_size * control.rect_scale).grow(8))
	var modal = cfc.get_modal_menu()
	if modal and modal is Control and modal.visible:
		var panel = modal.get_node_or_null("Panel")
		var target = panel if panel else modal
		#(UI 4-4-2: with the window's own scale too: a scaled selection
		#window was taken for smaller than it is and the zoom covered it)
		rects.append(Rect2(target.get_global_position(), target.rect_size * target.get_global_transform().get_scale()).grow(8))
	return rects

#where and how big the closeup is shown: {position, scale}, or {} when it
#can't be shown without covering a window or a button. Smaller sizes are
#tried when the full size doesn't fit
const CLOSEUP_SCALES := [1.0, 0.8, 0.65]
func _choose_display_place(display_size: Vector2, source: Rect2, view_size: Vector2, spacer: float) -> Dictionary:
	for scale in CLOSEUP_SCALES:
		var position = _choose_display_position(display_size * scale, source, view_size, spacer)
		if position != null:
			return {"position": position, "scale": scale}
	return {}

#width (closeup pixels) of the tokens past the right edge of an upright
#card shown in the closeup, 0 without tokens
func _token_room(card, display_size: Vector2) -> float:
	if card._horizontal or !is_instance_valid(card.tokens) or !card.tokens.get_all_tokens(false):
		return 0.0
	var outside = Token.ICON_SIZE + TokenDrawer.CLOSED_OFFSET_UPRIGHT
	return max(outside, 0) * display_size.x / max(card.canonical_size.x, 1.0) + 4

func _choose_display_position(display_size: Vector2, source: Rect2, view_size: Vector2, spacer: float):
	var protected = _protected_rects(view_size)
	var top = 60.0
	var candidates = [
		#right, under the HUD buttons
		Vector2(view_size.x - display_size.x - spacer, top),
	]
	#left of the right side windows
	for r in protected:
		if r.position.x > view_size.x * 0.5 and r.position.y > 40:
			candidates.append(Vector2(r.position.x - display_size.x - spacer, top))
	#right of the hovered card
	candidates.append(Vector2(source.end.x + spacer, top))
	#left of the hovered card
	candidates.append(Vector2(source.position.x - display_size.x - spacer, top))
	#left of the screen (the former place), then its bottom
	candidates.append(Vector2(spacer, spacer))
	candidates.append(Vector2(spacer, view_size.y - display_size.y - spacer))
	var screen = Rect2(Vector2(0, 0), view_size)
	for candidate in candidates:
		var rect = Rect2(candidate, display_size)
		if !screen.encloses(rect):
			continue
		if rect.intersects(source):
			continue
		var blocked = false
		for r in protected:
			if rect.intersects(r):
				blocked = true
				break
		if !blocked:
			return candidate
	return null

#the protected areas move (a window sliding in, a selection opening...):
#the closeup is placed again when they change
var _placement_signature := ""
var _placement_check_time := 0
func _protected_signature(view_size: Vector2) -> String:
	return str(_protected_rects(view_size))

func _check_placement():
	if !is_instance_valid(_current_focus_source):
		return
	if OS.get_ticks_msec() < _placement_check_time:
		return
	_placement_check_time = OS.get_ticks_msec() + 150
	var view_size = get_viewport().size / cfc.screen_scale
	if _protected_signature(view_size) != _placement_signature:
		reposition()
