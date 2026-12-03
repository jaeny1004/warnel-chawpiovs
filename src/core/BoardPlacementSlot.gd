# warning-ignore-all:UNUSED_ARGUMENT
# warning-ignore-all:UNUSED_VARIABLE
# warning-ignore-all:RETURN_VALUE_DISCARDED

# Represents a spot on the placement grid that is used to organize
# cards on the board.
class_name BoardPlacementSlot
extends Control


# If a card is placed on this spot, this variable will hold a reference
# to the Card object
# and no other card can be placed in this slot
var occupying_card = null
var reserved = null
var card_position_confirmed:= false

# Stores a reference to the owning BoardPlacementGrid object
onready var owner_grid = get_parent().get_parent()

func _ready() -> void:
	if CFConst.HIDE_GRID_BACKGROUND:
		modulate = Color(0,0,0,0)
	rescale()

func _process(delta):
	#a fit slot follows its card's footprint (turned, tokens, attachments),
	#and its card follows the slot when the row is laid out again (the
	#slots before it got wider or narrower)
	#(the function's former body is one level deeper: its "if" was commented
	#out. Kept as it was, after this block)
	if owner_grid and owner_grid.get("fit_slots"):
		if abs(rect_min_size.x - fit_width()) > 0.5:
			rescale()
		_follow_slot()
	#a bigger main scheme: its slot follows the card in it
	if owner_grid and owner_grid.get("main_scheme_scale") and owner_grid.main_scheme_scale != 1.0:
		var wanted = max(owner_grid.card_size.x, owner_grid.card_size.y) * owner_grid.card_play_scale * _card_factor()
		if abs(rect_min_size.x - wanted) > 0.5:
			rescale()
		_follow_slot_scale()
	#due to timing issues sometimes the occupying card gets positioned before this has finished loading
	#So we reposition the card just in case
#	if (!card_position_confirmed):
	if occupying_card:
		occupying_card._set_target_position(rect_global_position + Vector2(_card_x_offset(occupying_card), _card_y_offset(occupying_card)))
	card_position_confirmed = true
	
	
# Returns true if this slot is highlighted, else false
func is_highlighted() -> bool:
	return($Highlight.visible)

#when a card intends to occupy this slot in the near future
func reserve(card):
	reserved = card

#a safer way for a card to remove itself from this slot
#(rather than drectly calling set_occupying_card null)
func remove_occupying_card(card):
	reserved = null
	
	if occupying_card == card:
		set_occupying_card(null)
		card._placement_slot = null

func set_occupying_card(card):
	reserved = null
	
	var slot_was_occupied = (occupying_card !=null)
	if (slot_was_occupied and occupying_card != card):
		if (is_instance_valid(occupying_card)):
			occupying_card._placement_slot = null
		
	occupying_card = card
	if card:
		card._placement_slot = self		
		var tmp = rect_global_position
		var tmp2 = self.rect_size
		card._set_target_position(rect_global_position + Vector2(_card_x_offset(card), _card_y_offset(card)))

	card_position_confirmed = false
	
	if (slot_was_occupied and !occupying_card):
		owner_grid.emit_signal("card_removed_from_slot", self)
	if (occupying_card and !slot_was_occupied):
		owner_grid.emit_signal("card_added_to_slot", self)
	

# Changes card highlight colour.
func set_highlight(requested: bool,
		hoverColour = owner_grid.highlight) -> void:
	if CFConst.DEACTIVATE_SLOTS_HIGHLIGHT:
		return
	$Highlight.visible = requested
	if requested:
		$Highlight.modulate = hoverColour


# Returns the name of the grid which is hosting this slot.
# This is typically used with CFConst.BoardDropPlacement.SPECIFIC_GRID
func get_grid_name() -> String:
	return(owner_grid.name_label.text)

func reposition(new_position:Vector2):
	if (occupying_card):
		occupying_card._maintain_rotation_when_moving = true
		occupying_card.move_to(cfc.NMAP.board, -1, self)	
	pass

func rescale():
	if (!owner_grid):
		return
	var tmp = owner_grid.card_size *  owner_grid.card_play_scale * _card_factor()
	var max_axis = max(tmp.x, tmp.y)
	var tmp2:Vector2 = Vector2(max_axis, max_axis)
	#a bigger main scheme (never turned): wider, but as tall as the other
	#slots of its row (the row keeps its height, under the HUD)
	if _card_factor() != 1.0:
		var base = owner_grid.card_size * owner_grid.card_play_scale
		tmp2.y = max(base.x, base.y)
	#a fit slot: as wide as its card's footprint, as tall as a turned card
	if owner_grid.get("fit_slots"):
		tmp2.x = fit_width()
	rect_min_size = tmp2
	self.rect_size = rect_min_size		
	
	$Area2D/CollisionShape2D.shape.extents = rect_min_size / 2
	$Area2D/CollisionShape2D.position = rect_min_size / 2
	
	$Highlight.rect_min_size = tmp2
	$Highlight.rect_size = tmp2
	
	card_position_confirmed = false
	if occupying_card:
		occupying_card.stop_extra_animations()
	
#
# fit slots (BoardPlacementGrid.fit_slots): no square room for every card,
# only what its card takes: its width upright, its height when turned
# (exhausted), plus its tokens (they stick out of its right side) and its
# attachments (shifted right), plus a small gap. The card is placed at the
# slot's left (instead of its middle)
#
#gap inside a fit slot (card units, at the left of the card)
const FIT_GAP_UNITS := 10.0
#tokens stick out of an upright card's right side (TokenDrawer: closed
#drawer at the card's edge - 24, icons of Token.ICON_SIZE)
const FIT_TOKEN_UNITS := 34.0

func fit_width() -> float:
	var s = get_scale_modifier()
	var card_size = owner_grid.card_size
	var width = card_size.x
	var card = occupying_card
	if is_instance_valid(card):
		if _is_turned(card):
			#(the tokens of a turned card hang under it, inside the slot)
			width = card_size.y
		elif _shows_tokens(card):
			width += FIT_TOKEN_UNITS
		var attachments = 0
		for attachment in card.attachments:
			if is_instance_valid(attachment):
				attachments += 1
		width += attachments * card_size.x * 0.2
	return (width + FIT_GAP_UNITS) * s

#an idle card whose scale isn't its slot's any more (a main scheme placed
#in a grid that shows it bigger): scaled again (as when moved there)
func _follow_slot_scale() -> void:
	var card = occupying_card
	if !is_instance_valid(card) or card.state != card.CardState.ON_PLAY_BOARD:
		return
	var s = get_scale_modifier()
	if abs(card.scale.x - s) > 0.01:
		card.scale = Vector2(s, s)

static func _is_turned(card) -> bool:
	#(a card can be tilted a few degrees)
	var r = int(abs(card.card_rotation)) % 180
	return r > 45 and r < 135

#an idle card not where its slot is any more: moved there (as the grid
#moves its cards)
func _follow_slot() -> void:
	var card = occupying_card
	#(the enum through the card: this script can't name the Card class)
	if !is_instance_valid(card) or card.state != card.CardState.ON_PLAY_BOARD:
		return
	if cfc.card_drag_ongoing == card:
		return
	var target = rect_global_position + Vector2(_card_x_offset(card), _card_y_offset(card))
	if card.global_position.distance_to(target) > 1.0:
		card._maintain_rotation_when_moving = true
		card.move_to(cfc.NMAP.board, -1, self)

static func _shows_tokens(card) -> bool:
	if !is_instance_valid(card.tokens):
		return false
	for token in card.tokens.get_node("Drawer/VBoxContainer").get_children():
		if token.visible and !token.is_queued_for_deletion():
			return true
	return false

#where the card goes in its slot (y): at its top, but a bigger main scheme
#(its slot as tall as the other ones) is raised (CFConst.MAIN_SCHEME_RAISE):
#its top level with the villain's, above the enemy row
func _card_y_offset(card) -> float:
	if _card_factor() == 1.0:
		return 0.0
	return -CFConst.MAIN_SCHEME_RAISE

#where the card goes in its slot (x): centered (square slots) or at the
#left of a fit slot (a turned card turns around its center)
func _card_x_offset(card) -> float:
	var s = get_scale_modifier()
	if !(owner_grid and owner_grid.get("fit_slots")):
		return self.rect_size.x/2 - card.card_size.x*s/2
	var left = FIT_GAP_UNITS * s / 2
	if _is_turned(card):
		return left + card.card_size.y * s / 2 - card.card_size.x * s / 2
	return left

func get_scale_modifier() -> float:
	if (!owner_grid):
		return CFConst.PLAY_AREA_SCALE	
	return owner_grid.card_play_scale * _card_factor()


#a main scheme can be shown bigger than the other cards of its grid
#(BoardPlacementGrid.main_scheme_scale): its card (or the card about to come)
func _card_factor() -> float:
	if !owner_grid:
		return 1.0
	var factor = owner_grid.get("main_scheme_scale")
	if !factor or factor == 1.0:
		return 1.0
	var card = occupying_card if occupying_card else reserved
	if is_instance_valid(card) and card.get_property("type_code", "") == "main_scheme":
		return factor
	return 1.0