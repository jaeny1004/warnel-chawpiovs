extends Hand


func _ready() -> void:
	# warning-ignore:return_value_discarded
	$Control/ManipulationButtons/DiscardRandom.connect("pressed",self,'_on_DiscardRandom_Button_pressed')
	excess_cards = ExcessCardsBehaviour.ALLOW
	card_size = card_size * cfc.hardcoded_positions_modifier
	#the "Hand: x/y" text isn't shown (its corner holds the player's deck and
	#discard pile). Display only: the hand size and its rules are unchanged
	$Counters.visible = false

	scripting_bus.connect("card_moved_to_hand", self, "_on_card_moved")
	scripting_bus.connect("card_moved_to_board", self, "_on_card_moved")
	scripting_bus.connect("card_moved_to_pile", self, "_on_card_moved")	
	gameData.connect("game_started", self, "_on_game_started")	

func _process(_delta: float) -> void:
	_update_slide(_delta)
	var hero_id = get_my_hero_id()
	var hero = gameData.get_identity_card(hero_id)
	if hero and is_instance_valid(hero):
		var previous = self.hand_size 
		self.hand_size = hero.get_max_hand_size()
		if previous != self.hand_size:
			update_card_count_text()
	check_ghost_cards()

# Takes the top card from the specified [CardContainer]
# and adds it to this node
# Returns a card object drawn
func draw_card(pile : Pile = cfc.NMAP.deck) -> Card:
	var card = .draw_card(pile)
	if card:
		gameData.play_sfx("draw_card*")
	return(card)
	
func set_control_size(x, y):
	$Control.rect_min_size = Vector2(x,y)
	$Control.rect_size = $Control.rect_min_size

func calculate_others_offset()-> Vector2:
	var result = Vector2(0,0) 
	for group in ["top","bottom", "left", "right"]:
		var my_groups = get_groups()
		if group in my_groups:
			# We check how many other containers are in the same row/column
			for other in get_tree().get_nodes_in_group(group):
				if !other.visible:
					continue
				if other == self:
					continue
				if other.position.x + other.control.rect_size.x > result.x:
						result.x = other.position.x + other.control.rect_size.x	

	return result

# Overrides the re_place() function of [CardContainer] in order
# to also resize the hand rect, according to how many other
# CardContainers exist in the same row/column
func re_place() -> void:
	if self.name.to_lower().begins_with("ghost"):
		var my_cards = get_all_cards()
		if !my_cards or get_my_hero_id() != gameData.get_current_local_hero_id():
			self.visible = false
			self.disable()
		else:
			self.visible = true
			self.enable()

	if !self.visible:
		return			

	
	reset_location()

	#$Control.rect_size.y = card_size.y	

	var view_size = get_viewport().size/cfc.screen_scale

	if self.name.to_lower().begins_with("ghost"):
		#ghosthand has an absolute position
		var total_cards = get_all_cards().size()
		var expected_size_x = total_cards * card_size.x
		if expected_size_x:
			expected_size_x = max(expected_size_x, view_size.x/3)
		expected_size_x = min (view_size.x/2, expected_size_x)
		set_control_size(expected_size_x, card_size.y)
		position.x = 100 * cfc.hardcoded_positions_modifier.x
	
	else:
		#hand's position depends on ghosthand 
		var offset = calculate_others_offset()
		var offset_right = Vector2(200,0) *  cfc.hardcoded_positions_modifier
		var control_size = view_size - offset_right  - offset
		position.x = offset.x
		set_control_size(control_size.x, card_size.y)

	# If the hand is supposed to be shifted slightly outside the viewport
	# we do it now.
	if placement == Anchors.CONTROL:
		# When the hand is adjusted by the parent control, its default position should always be 0
		position.y = bottom_margin
	else:
		# When the hand is adjusted by its anchor
		# we need to move adjust it according to the margin
		position.y += bottom_margin
	#(the hand's place when it is up; it is lowered by its slide)
	_base_y = position.y
	position.y = _base_y + _slide
	# Finally we make sure the cards organize according to the new
	# hand-size.

	_adjust_collision_area()

	if not cfc.ut:
		yield(get_tree(), "idle_frame")
	for c in get_all_cards():
		c.interruptTweening()
		c.reorganize_self()
		
func _adjust_collision_area() -> void:
	if ($CollisionShape2D.disabled):
		return
	#$CollisionShape2D.disabled = true
		
	var control_size = $Control.rect_size
	var _position = self.position
	var _extents = $CollisionShape2D.shape.extents
	var new_extents = Vector2(round(control_size.x/2), round(control_size.y/2))

	$CollisionShape2D.shape.extents =  new_extents #control_size / 2
	$CollisionShape2D.position = control_size / 2
	highlight.rect_size = control_size		



	if self.name.to_lower().begins_with("ghost"):
		pass
	else:
		pass

#
# lowered hand: while the mouse isn't on it, the hand is lowered by
# CFConst.HAND_COLLAPSE_OFFSET (its cards show their name, cost and
# picture); it comes up (HAND_SLIDE_TIME) when the mouse enters it, and goes
# down again a moment after the mouse left it. Display only: the cards stay
# in the hand, in the same order and fan. The player's field is laid out for
# the lowered hand: the hand that comes up covers the bottom of the field
# for a moment (drawn above it, and the clicks there are its own).
#
# The areas that move it don't move with it (no up and down loop): it
# comes up when the mouse enters the strip of the lowered cards, and goes
# down when the mouse is out of the area of the risen cards. It stays up
# while one of its cards is hovered or dragged, or is a target to pick.
#
var _base_y := 0.0
var _slide := float(CFConst.HAND_COLLAPSE_OFFSET)
var _raised := false
var _left_at := 0
#a click taken from a card under the risen hand: its release too
var _swallow_release := {}

#the hand's place when it is up (cards that come into focus rise from it)
func get_expanded_y() -> float:
	return _base_y

func is_raised() -> bool:
	return _raised

#the risen cards' area (screen), from their places in the hand, or an
#empty rect without cards. Computed again at most every 0.1 s (or when the
#hand changes): it is asked every frame
var _cards_rect_cache := Rect2()
var _cards_rect_at := 0
var _cards_rect_key := ""
func _cards_rect() -> Rect2:
	var key = str(get_card_count()) + "/" + str(_base_y) + "/" + str(position.x)
	if key == _cards_rect_key and OS.get_ticks_msec() < _cards_rect_at:
		return _cards_rect_cache
	_cards_rect_key = key
	_cards_rect_at = OS.get_ticks_msec() + 100
	_cards_rect_cache = _compute_cards_rect()
	return _cards_rect_cache

func _compute_cards_rect() -> Rect2:
	var result = Rect2()
	var first = true
	for c in get_all_cards():
		if !is_instance_valid(c) or c.state in [c.CardState.DRAGGED, c.CardState.MOVING_TO_CONTAINER]:
			continue
		var local = c.recalculate_position()
		var r = Rect2(Vector2(position.x, _base_y) + local, c.card_size * c.scale)
		result = r if first else result.merge(r)
		first = false
	return result

func _wants_raised(mouse: Vector2) -> bool:
	if !visible or !get_all_cards():
		return false
	for c in get_all_cards():
		if c.state in [c.CardState.FOCUSED_IN_HAND, c.CardState.DRAGGED]:
			return true
	var dragged = cfc.card_drag_ongoing
	if is_instance_valid(dragged) and dragged.get_parent() == self:
		return true
	#a card of this hand to pick as a target
	var targeting = gameData.is_targeting_ongoing() if gameData.has_method("is_targeting_ongoing") else null
	if is_instance_valid(targeting) and targeting.targeting_arrow:
		for c in targeting.targeting_arrow.valid_targets:
			if is_instance_valid(c) and c.get_parent() == self:
				return true
	var cards = _cards_rect()
	if !cards.size.x:
		return false
	if _raised:
		#the risen cards' area (a bit larger)
		return cards.grow_individual(30, 20, 30, 0).has_point(mouse)
	#the strip of the lowered cards
	var strip = Rect2(cards.position.x - 10, cards.position.y + HAND_COLLAPSE_OFFSET_PX() - 4, cards.size.x + 20, 2000)
	return strip.has_point(mouse)

static func HAND_COLLAPSE_OFFSET_PX() -> float:
	return float(CFConst.HAND_COLLAPSE_OFFSET)

func _update_slide(delta: float) -> void:
	if !visible or !get_card_count():
		return
	var mouse = get_global_mouse_position()
	var want = _wants_raised(mouse)
	#a window or a revealed card shown big: the hand stays as it is
	var window = cfc.get_modal_menu()
	if window and window.visible:
		want = _raised
	if want:
		_raised = true
		_left_at = 0
	elif _raised:
		if !_left_at:
			_left_at = OS.get_ticks_msec()
		elif OS.get_ticks_msec() - _left_at > int(CFConst.HAND_LOWER_DELAY * 1000):
			_raised = false
			_left_at = 0
	var target = 0.0 if _raised else HAND_COLLAPSE_OFFSET_PX()
	if _slide != target:
		var step = HAND_COLLAPSE_OFFSET_PX() * delta / max(CFConst.HAND_SLIDE_TIME, 0.01)
		_slide = clamp(target, _slide - step, _slide + step) if abs(target - _slide) > step else target
		position.y = _base_y + _slide

#a click on the risen hand never reaches the field card under it
func _input(event):
	if !(event is InputEventMouseButton) or !(event.button_index in [BUTTON_LEFT, BUTTON_RIGHT]):
		return
	if !event.pressed:
		if _swallow_release.get(event.button_index, false):
			_swallow_release.erase(event.button_index)
			get_tree().set_input_as_handled()
		return
	if !_raised or !visible:
		return
	var mouse = get_global_mouse_position()
	var cards = _cards_rect()
	#only the part of the field the risen hand covers
	if !Rect2(cards.position.x - 10, cards.position.y - 10, cards.size.x + 20, HAND_COLLAPSE_OFFSET_PX() + 10).has_point(mouse):
		return
	var pointer = cfc.NMAP.board.mouse_pointer if cfc.NMAP.has("board") and is_instance_valid(cfc.NMAP.board) else null
	var focused = pointer.current_focused_card if pointer else null
	if is_instance_valid(focused) and focused.get_parent() == cfc.NMAP.board:
		_swallow_release[event.button_index] = true
		get_tree().set_input_as_handled()

func get_my_hero_id():
	var hero_id = self.name.substr(self.name.length()-1)
	return int(hero_id)

func reorganize_hands():
	if self.name.to_lower().begins_with("ghost"):
		self.re_place()	
		cfc.NMAP["hand" + str(get_my_hero_id())].re_place()	
		
func add_child(node:Node, legible_unique_name:bool=false):
	.add_child(node, legible_unique_name)
	reorganize_hands()
	reorganize_focus_mode()
	
	
func remove_child(node:Node):
	.remove_child(node)
	clear_focus_mode(node)
	reorganize_hands()	
	reorganize_focus_mode()	

func clear_focus_mode(node):
	if !node as Card:
		return
	var control = node._control
	control.focus_neighbour_left = ""				
	control.focus_neighbour_right = ""


func retrieve_ghostable_scripts(card):
	if !is_instance_valid(card):
		return null
		
	var state_exec = card.get_state_exec()
	
	if (state_exec != "pile"):
		return null

	var parent = card.get_parent()
	if !parent:
		return null

	if !parent.is_in_group("player_discard") and !parent.is_in_group("player_deck"):
		return	null
		
	var card_scripts = card.retrieve_scripts("manual", {"requesting_hero_id" :  get_my_hero_id()})
	if !card_scripts:
		return null
		
	var state_scripts_data = card.retrieve_current_state_scripts(card_scripts)
	var state_scripts = state_scripts_data["state_scripts"]
	return state_scripts

func check_ghost_card(card):
	var has_card = null
	for c in self.get_all_cards():
		if c.get_real_card() == card:
			has_card = c
			break
			
	var scripts = retrieve_ghostable_scripts(card)
	if (scripts):
		if (!has_card):
			has_card = cfc.instance_ghost_card(card, get_my_hero_id())
			add_child(has_card)
			#cards come as facedown by default, forcing it as faceup loads the front card art
			has_card.set_is_faceup(true, true)
	else:
		if (has_card):
			remove_child(has_card)
			has_card.queue_free()
			
var _refresh_ghost_cards_needed = false
func refresh_ghost_cards():
	if self.name.to_lower().begins_with("ghost"):
		_refresh_ghost_cards_needed = true

func check_ghost_cards():
	if !_refresh_ghost_cards_needed:
		return
	var hero_id = get_my_hero_id()
	for pile_name_prefix in ["discard", "deck"]:
		var pile_name = pile_name_prefix + str(hero_id)
		var pile = cfc.NMAP.get(pile_name, null)
		if !pile:
			return
		var cards = pile.get_all_cards()
		for card in cards:
			check_ghost_card(card)

	for card in self.get_all_cards():
		check_ghost_card(card.get_real_card())
		
	_refresh_ghost_cards_needed = false

func _on_card_moved(_card, _details):
	refresh_ghost_cards()

func _on_game_started():
	refresh_ghost_cards()
