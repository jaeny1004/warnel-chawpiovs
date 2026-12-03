# warning-ignore-all:RETURN_VALUE_DISCARDED
class_name BoardOrganizer
extends Reference

enum BOX_TYPES {
	HORIZONTAL,
	VERTICAL
}

var card_size := CFConst.CARD_SIZE
var card_play_scale := CFConst.PLAY_AREA_SCALE

var my_name
var box_type = BOX_TYPES.HORIZONTAL
var my_children:= []
var my_absolute_position: Vector2
var my_size:= Vector2(1,1)
var my_scale: float = 1

#to compute scale
var max_size: Vector2
var min_size: Vector2
var spacer:Vector2
#(0: none) this box ends at this x at most (its max width is cut to it once
#its position is known): it never goes off the screen
var max_end_x := 0.0
var _def_max_width := 0.0
#(0: none) same for its bottom: its max height is cut to end at this y
var max_end_y := 0.0
var _def_max_height := 0.0
# Declare member variables here. Examples:
# var a = 2
# var b = "text"

func string_to_box_type(string):
	if string.to_lower() == "vertical":
		return BOX_TYPES.VERTICAL
	return BOX_TYPES.HORIZONTAL

func set_absolute_position(position):
	my_absolute_position = position

func setup(def:Dictionary, hero_id, _scale = 0):
	my_name = def.get("name", "")
	my_scale = _scale if _scale else def.get("scale", 1)
	
	spacer = Vector2(50,50) *  cfc.hardcoded_positions_modifier.x
	
	box_type = string_to_box_type(def.get("type", "horizontal"))
	var x = def.get("x", 0)
	var y = def.get("y", 0)
	my_absolute_position = Vector2(x, y)
	var hero_id_str = ""
	if hero_id:
		hero_id_str = str(hero_id)

	var width = def.get("width", 1)
	var height = def.get("height", 1)
	my_size = Vector2(width, height)

	var max_width = def.get("max_width", 0)
	if max_width and gameData.get_team_size() == 1:
		max_width = max_width * 1.2
	var max_height = def.get("max_height", 0)
	max_size = Vector2(max_width, max_height)
	_def_max_width = max_width
	max_end_x = def.get("max_end_x", 0)
	_def_max_height = max_height
	max_end_y = def.get("max_end_y", 0)

	var min_width = def.get("min_width", 1)
	var min_height = def.get("min_height", 1)
	min_size = Vector2(min_width, min_height)
	
	var children = def.get("children", [])
	for child in children:
		var type = child.get("type", "")
		var new_child
		match type:
			"horizontal","vertical":
				new_child = new_instance()
				new_child.setup(child, hero_id, my_scale)
			"pile":
				new_child = cfc.NMAP.get(child.get("name", "") + hero_id_str, null)
				if new_child:
					new_child.faceup_cards = child.get("faceup", new_child.faceup_cards)
					new_child.can_view_if_faceup = child.get("can_view", new_child.can_view_if_faceup)
			"grid":
				new_child = cfc.NMAP.board.get_grid(child.get("name", "") + hero_id_str)
			"spacer":
				#empty room: nothing to place, only its size counts (it was
				#never added before, so it took no room)
				new_child = Reference.new()
			_:
				new_child = null
		if new_child:		
			var child_data = {
				"name": child.get("name", "") + hero_id_str,
				"absolute_position": Vector2(0, 0),			
				"position": Vector2(0, 0),
				"size": Vector2(0,0),
				"scale" : child.get("scale", 1),
				"cards_to_display": 0,
				"item" : new_child,
				"type" : type,
				#an empty grid with this flag takes no room at all (by default,
				#an empty grid still takes a spacer)
				"take_no_space_if_empty": child.get("take_no_space_if_empty", false),
				#a grid with this key is never scaled up more than this by its
				#parent box (which grows its content to fill its max size):
				#its cards keep their normal play size when there are few of
				#them, and still get smaller when the row doesn't fit
				"max_rescale": child.get("max_rescale", 0),
				#a grid with this key keeps its cards at their play size
				#(max_rescale) however many there are: the cards that don't
				#fit in its box's max_width are scrolled (FieldScroller)
				"scroll": child.get("scroll", false),
				#a grid with this key: one row of slots as wide as each
				#card's footprint (no square room per card, see
				#BoardPlacementSlot.fit_width). Its cards are shown as big as
				#its box allows (at most max_rescale) and get smaller only
				#down to min_rescale when the row doesn't fit; past that the
				#row scrolls (FieldScroller). Its row height is kept even when
				#it is empty (the rows of a box keep one card size)
				"fit": child.get("fit", false),
				"min_rescale": child.get("min_rescale", 0),
				#room under a fit grid's row (card units)
				"row_gap": child.get("row_gap", 50),
				#room around a pile (card units, default: the spacer)
				"gap": child.get("gap", -1),
			}
			if (child_data["scroll"] or child_data["fit"]) and new_child as BoardPlacementGrid:
				#one row: the scroll goes sideways
				new_child.set_columns(SCROLL_COLUMNS)
			if child_data["fit"] and new_child as BoardPlacementGrid:
				new_child.set_fit_slots(true)
			my_children.append(child_data)


const SCROLL_COLUMNS := 99

#how many cards of a scroll grid fit in this box's max width at their play
#size (0: no limit)
func scroll_capacity(child_data) -> int:
	if !child_data.get("scroll", false) or !max_size.x:
		return 0
	var child = child_data["item"]
	var max_axis = max(child.card_size.x, child.card_size.y)
	var play_scale = my_scale * child_data["scale"] * CFConst.PLAY_AREA_SCALE * max(child_data.get("max_rescale", 1), 0.01)
	var capacity = int(floor((max_size.x / play_scale - spacer.x) / max_axis))
	return int(max(1, capacity))

func compute_spacer_size(child_data):
	var new_scale = my_scale * child_data["scale"] 
	#add a bit of spacing
	var size = CFConst.CARD_SIZE + spacer
	return new_scale * size 

func compute_pile_size(child_data):
	var child = child_data["item"]
	if !child as Pile:
		return Vector2(1,1)	
		
	var new_scale = my_scale * child_data["scale"] 

	#add a bit of spacing

	var gap = spacer if child_data.get("gap", -1) < 0 else Vector2(child_data["gap"], child_data["gap"])
	var size = child.card_size + gap


	return new_scale * size 

func compute_grid_size(child_data):	
	var child = child_data["item"]
	if !child as BoardPlacementGrid:
		return Vector2(1,1)
	
	var cards = child.get_all_cards()
	if child_data.get("fit", false):
		return _fit_grid_size(child_data)
	if !cards:
		if child_data.get("take_no_space_if_empty", false):
			return Vector2(0, 0)
		return  my_scale * spacer
	
	#grids have this square shape
	var tmp = child.card_size
	var max_axis = max(tmp.x, tmp.y)
	var _card_size:Vector2 = Vector2(max_axis, max_axis)
	
	var new_scale = my_scale * child_data["scale"] * CFConst.PLAY_AREA_SCALE
	#a scroll grid takes the room of the cards that fit (the others scroll)
	var shown = cards.size()
	var capacity = scroll_capacity(child_data)
	child_data["scroll_capacity"] = capacity
	if capacity:
		shown = min(shown, capacity)
	var x = new_scale * (_card_size.x * shown + spacer.x)
	var y = new_scale * (_card_size.y + spacer.y) 
		
	return Vector2(x, y)



#a fit grid at its box's scale 1: the width of its cards' footprints (the
#gap between slots taken at play size), the height of a card plus its
#row gap, also when empty
func _fit_grid_size(child_data) -> Vector2:
	var child = child_data["item"]
	var new_scale = my_scale * child_data["scale"] * CFConst.PLAY_AREA_SCALE
	#(the fixed gap between slots in card units: taken at the smallest size,
	#so that the row computed always fits at the size it gets)
	var smallest = child_data.get("min_rescale", 0) if child_data.get("min_rescale", 0) else child_data.get("max_rescale", 1)
	var play_scale = max(new_scale * max(smallest, 0.01), 0.01)
	var units = 0.0
	for slot in child.get_all_slots():
		if slot.occupying_card:
			units += slot.fit_width() / max(child.card_play_scale, 0.01) + child.get_h_separation() / play_scale
	if !units:
		units = spacer.x
	return Vector2(new_scale * units, new_scale * (child.card_size.y + child_data.get("row_gap", 50)))

func compute_hbox_min_size() -> Vector2:
	var size = Vector2(1, 1)
	
	for child_data in my_children:
		child_data["position"] = Vector2(size.x, 0)
		var child = child_data["item"]
		if !is_instance_valid(child):
			continue
		if child as BoardPlacementGrid:
			var child_size = compute_grid_size(child_data)
			child_data["size"] = child_size
			size.y = child_size.y if size.y < child_size.y else size.y
			size.x += child_size.x
		elif child as Pile:
			var child_size = compute_pile_size(child_data)			
			child_data["size"] = child_size			
			size.y = child_size.y if size.y < child_size.y else size.y
			size.x += child_size.x
		elif child_data["type"] == "spacer":
			var child_size = compute_spacer_size(child_data)			
			child_data["size"] = child_size			
			size.y = child_size.y if size.y < child_size.y else size.y
			size.x += child_size.x		
		else: #this is a hbox/vbox entiry		
			var _min_size = child.compute_min_size()
			child_data["size"] = _min_size
			size.y = _min_size.y if _min_size.y > size.y else size.y
			size.x += _min_size.x
	return size
	
func compute_vbox_min_size() -> Vector2:
	var size = Vector2(0, 0)
	
	for child_data in my_children:
		var child = child_data["item"]
		if !is_instance_valid(child):
			continue
		child_data["position"] = Vector2(0, size.y)
		if child as BoardPlacementGrid:
			var child_size = compute_grid_size(child_data)
			child_data["size"] = child_size
			size.y += child_size.y
			size.x = child_size.x if child_size.x > size.x else size.x
		elif child as Pile:
			var child_size = compute_pile_size(child_data)			
			child_data["size"] = child_size	
			size.y +=child_size.y
			size.x = child_size.x if size.x < child_size.x else size.x
		elif child_data["type"] == "spacer":
			var child_size = compute_spacer_size(child_data)			
			child_data["size"] = child_size	
			size.y +=child_size.y
			size.x = child_size.x if size.x < child_size.x else size.x						
		else: #this is a hbox/vbox entiry
			var _min_size = child.compute_min_size()
			child_data["size"] = _min_size
			size.x = _min_size.x if _min_size.x > size.x else size.x
			size.y += _min_size.y
	return size
	
func compute_min_size() -> Vector2:
	match box_type:
		BOX_TYPES.HORIZONTAL:
			my_size = compute_hbox_min_size()
			return my_size
		BOX_TYPES.VERTICAL:
			my_size = compute_vbox_min_size()
			return my_size	
		_:
			#error
			return Vector2(1,1)

func compute_allowed_scale():
	#we assume min_size has been computed before this!!!
	var final_scale = 1
	
	if !my_size.x or !my_size.y:
		var _error = 1
		return final_scale
	
	var _min_size = min_size #* my_scale
	var _max_size = max_size #* my_scale
	
	if _min_size:
		var min_scale_x = _min_size.x / my_size.x
		var min_scale_y = _min_size.y / my_size.y	
		var min_scale = max(min_scale_x, min_scale_y)
		
		if min_scale > 1 and (min_scale > final_scale):
			final_scale = min_scale
	if _max_size:
		var max_scale_x = _max_size.x / my_size.x
		var max_scale_y = _max_size.y / my_size.y	
		var max_scale = min(max_scale_x, max_scale_y)	

		if max_scale < 1 or (max_scale > final_scale):
			final_scale = max_scale
	
	return final_scale	

#we assume min_size has been computed before this!!!
#inherited_scale: the scale the parent box applies to this box (its own
#max/min size), which applies to everything inside this box too.
#Returns the scale applied to this box's content.
func rescale(inherited_scale:float = 1) -> float:
	var scale = compute_allowed_scale() * inherited_scale
	for child_data in my_children:
		var child = child_data["item"]
		if !is_instance_valid(child):
			continue
		if child as BoardPlacementGrid:
			if child_data.get("fit", false):
				#as big as the box allows, between its min and max sizes
				var max_rescale = child_data.get("max_rescale", 0)
				var fit_scale = min(scale, max_rescale) if max_rescale else scale
				child_data["rescale"] = max(fit_scale, child_data.get("min_rescale", 0))
			elif child.get_all_cards():
				var max_rescale = child_data.get("max_rescale", 0)
				child_data["rescale"] = min(scale, max_rescale) if max_rescale else scale
			pass
		elif child as Pile:
			#TODO
			pass
		elif child_data["type"] == "spacer":
			#TODO
			pass					
		else: #this is a hbox/vbox entiry
			#its size was computed unscaled: the parent box moves past it
			#by its size times the scale it gets
			child_data["rescale"] = child.rescale(scale)
	return scale

#assumes that sizes have been computed for children
func reposition_children():		
	var current_position = my_absolute_position
		
	for child_data in my_children:
		child_data["absolute_position"] = current_position 
		var child = child_data["item"]
		if !is_instance_valid(child):
			continue
		if child as BoardPlacementGrid:
			pass
		elif child as Pile:			
			pass
		elif child_data["type"] == "spacer":
			pass
		else: #this is a hbox/vbox entiry		
			child.my_absolute_position = child_data["absolute_position"] 
			child.reposition_children()
		match box_type:
			BOX_TYPES.HORIZONTAL:
				current_position.x = child_data["absolute_position"].x + child_data["size"].x * child_data.get("rescale", 1)
			_:
				current_position.y = child_data["absolute_position"].y + child_data["size"].y * child_data.get("rescale", 1)		
					
	
#assums positions have been computed	
func display_new_positions():		
	for child_data in my_children:
		var child = child_data["item"]
		if !is_instance_valid(child):
			continue
		var new_position = child_data["absolute_position"]
		var rescale = child_data.get("rescale", 1)
		if child as BoardPlacementGrid:
			var new_scale = my_scale * rescale * child_data["scale"] * CFConst.PLAY_AREA_SCALE
			child.rescale(new_scale)
			if child_data.get("fit", false):
				_place_fit_grid(child, child_data, new_position)
			elif child_data.get("scroll_capacity", 0):
				_place_scroll_grid(child, child_data, new_position)
			else:
				child.reposition(new_position)
		elif child as Pile:
			#moving a pile notifies all its cards, even to the same place
			if child.position != new_position:
				child.set_position(new_position)
			if child.global_position != new_position:
				child.set_global_position(new_position)
			var new_scale =  my_scale * rescale * child_data["scale"]
			if child.scale != Vector2(new_scale, new_scale):
				child.scale = Vector2(new_scale, new_scale)				
		elif child_data["type"] == "spacer":
			pass			
		else: #this is a hbox/vbox entiry
			child.display_new_positions()
			
#a scroll grid: moved left by its scroll offset (whole cards), the cards
#outside its window hidden and out of the mouse's reach. Its window, card
#count and offset are kept on the grid for FieldScroller (meta)
func _place_scroll_grid(grid, child_data, new_position: Vector2) -> void:
	var slots = grid.get_all_slots()
	var count = 0
	var last_card_index = -1
	for i in slots.size():
		if slots[i].occupying_card:
			count += 1
			last_card_index = i
	var pitch = 0.0
	if slots:
		pitch = slots[0].rect_size.x + grid.get_node("GridContainer").get("custom_constants/hseparation")
	#as many cards as fit in this box's max width at their actual size
	#(the box may be smaller than its widest: e.g. limited by its height)
	var capacity = child_data["scroll_capacity"]
	if pitch > 0:
		capacity = int(max(capacity, floor((max_size.x - spacer.x * my_scale * CFConst.PLAY_AREA_SCALE) / pitch)))
	var max_offset = int(max(0, last_card_index + 1 - capacity))
	var offset = int(clamp(grid.get_meta("scroll_offset") if grid.has_meta("scroll_offset") else 0, 0, max_offset))
	#a card just added out of the window: scrolled to it
	var previous_count = grid.get_meta("scroll_count") if grid.has_meta("scroll_count") else count
	if count > previous_count and last_card_index >= offset + capacity:
		offset = max_offset
	grid.set_meta("scroll_offset", offset)
	grid.set_meta("scroll_count", count)
	grid.set_meta("scroll_capacity", capacity)
	grid.set_meta("scroll_max_offset", max_offset)
	grid.set_meta("scroll_pitch", pitch)
	grid.set_meta("scroll_window", Rect2(new_position, Vector2(capacity * pitch, slots[0].rect_size.y if slots else 0)))
	grid.reposition(new_position - Vector2(offset * pitch, 0))
	for i in slots.size():
		var card = slots[i].occupying_card
		if card:
			set_card_in_window(card, i >= offset and i < offset + capacity)

#a fit grid: all its cards when they fit in its box's width; else (only
#when they are already at their smallest size) a window of the cards that
#fit, moved sideways by FieldScroller (whole cards), the others hidden and
#out of the mouse's reach. Same metas as a scroll grid
func _place_fit_grid(grid, child_data, new_position: Vector2) -> void:
	var slots = grid.get_all_slots()
	var sep = grid.get_h_separation()
	var widths = []
	var count = 0
	var last_card_index = -1
	for i in slots.size():
		#(the size the slot gets at this scale: rescale() runs again on it)
		widths.append(slots[i].fit_width() + sep)
		if slots[i].occupying_card:
			count += 1
			last_card_index = i
	var available = max_size.x if max_size.x else INF
	#the width of the cards from slot a to the last card
	var total = 0.0
	for i in range(0, last_card_index + 1):
		total += widths[i]
	var offset = 0
	var max_offset = 0
	if total > available:
		#the first slot from which all the remaining cards fit
		var rest = total
		while max_offset < last_card_index and rest > available:
			rest -= widths[max_offset]
			max_offset += 1
		offset = int(clamp(grid.get_meta("scroll_offset") if grid.has_meta("scroll_offset") else 0, 0, max_offset))
		var previous_count = grid.get_meta("scroll_count") if grid.has_meta("scroll_count") else count
		if count > previous_count:
			#a card just added (at the end): scrolled to it
			offset = max_offset
	#the cards shown: from offset, as many as fit
	var shown_end = offset
	var used = 0.0
	while shown_end <= last_card_index and used + widths[shown_end] <= available + 0.5:
		used += widths[shown_end]
		shown_end += 1
	var capacity = shown_end - offset
	var left = 0.0
	for i in range(0, offset):
		left += widths[i]
	var height = slots[0].rect_min_size.y if slots else 0.0
	grid.set_meta("scroll_offset", offset)
	grid.set_meta("scroll_count", count)
	grid.set_meta("scroll_capacity", capacity if total > available else count)
	grid.set_meta("scroll_max_offset", max_offset)
	grid.set_meta("scroll_pitch", used / max(capacity, 1))
	grid.set_meta("scroll_window", Rect2(new_position, Vector2(min(available, total) if total else 0.0, height)))
	grid.reposition(new_position - Vector2(left, 0))
	for i in slots.size():
		var card = slots[i].occupying_card
		if card:
			set_card_in_window(card, total <= available or (i >= offset and i < shown_end))

#shown (and reachable with the mouse) or not, with its attachments
static func set_card_in_window(card, in_window: bool) -> void:
	for c in [card] + card.attachments:
		if !is_instance_valid(c):
			continue
		if c.has_meta("scrolled_out") != in_window:
			continue
		if in_window:
			c.remove_meta("scrolled_out")
			c.visible = true
			c.monitorable = true
		else:
			c.set_meta("scrolled_out", true)
			c.visible = false
			c.monitorable = false

var _last_layout_signature = null

func organize():
	#nothing to do while the layout inputs are unchanged (checked first:
	#are_cards_still_animating goes through the whole board)
	var signature = _layout_signature()
	if signature == _last_layout_signature:
		return
	if cfc.NMAP.board.are_cards_still_animating():
		return
#	var previous_data = to_json(retrieve_all_children_data())	
	
	# warning-ignore:return_value_discarded
	compute_min_size()
	#the boxes that must end before a given x / y: their place is known
	#once the boxes before them are scaled and placed (their own size
	#doesn't move them). A first pass places them (also on the first
	#layout of a new organizer), then they get their limits
	rescale()
	reposition_children()
	apply_max_end_x()
	rescale()
	reposition_children()
	display_new_positions()
	#taken after the piles are placed, so that it holds where they ended up
	_last_layout_signature = _layout_signature()

#	var new_data = to_json(retrieve_all_children_data())	
#	if new_data != previous_data:
#		cfc.LOG_DICT({"positions" : retrieve_all_children_data()})

func apply_max_end_x() -> void:
	if max_end_x:
		var room = max(max_end_x - my_absolute_position.x, 1)
		max_size.x = min(_def_max_width, room) if _def_max_width else room
	if max_end_y:
		var room_y = max(max_end_y - my_absolute_position.y, 1)
		max_size.y = min(_def_max_height, room_y) if _def_max_height else room_y
	for child_data in my_children:
		var child = child_data["item"]
		if is_instance_valid(child) and !(child as BoardPlacementGrid) and !(child as Pile) and child_data["type"] != "spacer":
			child.apply_max_end_x()

func _layout_signature() -> Array:
	var result = [my_absolute_position, my_scale, cfc.hardcoded_positions_modifier]
	for child_data in my_children:
		var child = child_data["item"]
		if !is_instance_valid(child):
			result.append(null)
		elif child as BoardPlacementGrid:
			result.append(child.get_all_cards())
			if child_data.get("scroll", false) or child_data.get("fit", false):
				result.append(child.get_meta("scroll_offset") if child.has_meta("scroll_offset") else 0)
			if child_data.get("fit", false):
				#their footprint (turned, tokens, attachments) sets the row
				var widths = []
				for slot in child.get_all_slots():
					if slot.occupying_card:
						widths.append(int(slot.fit_width() / max(child.card_play_scale, 0.01)))
				result.append(widths)
		elif child as Pile:
			#where the pile is, not only what it is: anything else that moves
			#it (e.g. during the board setup) gets corrected on the next pass
			result.append([child, child.card_size, child.global_position, child.scale])
		elif child_data["type"] == "spacer":
			result.append("spacer")
		else: #this is a hbox/vbox entiry
			result.append(child._layout_signature())
	return result

func retrieve_all_children_data():
	var children = []
	for child_data in my_children:
		var result = child_data.duplicate()
		var child = child_data["item"]
		if child as BoardPlacementGrid:
			children.append(result)
		elif child as Pile:
			children.append(result)
		elif child_data["type"] == "spacer":
			children.append(result)			
		else: #this is a hbox/vbox entiry
			result["children"] = child.retrieve_all_children_data() 
			children.append(result)	
	return children
			
# Called when the node enters the scene tree for the first time.
func _ready():
	pass # Replace with function body.


func new_instance():
	# var obj = MyRef.new() # this would result in a circular reference
	var obj = load(get_script().resource_path).new() # at runtime, the script is already loaded
	return obj

