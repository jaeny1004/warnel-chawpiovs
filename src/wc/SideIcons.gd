# warning-ignore:return_value_discarded
class_name SideIcons
extends Node2D

onready var control = get_parent()
onready var owner_card = get_parent().get_parent()
var title:Label
var overlay: ColorRect

#TODO this should move to an external config file
# to accomodate different renderings
var icons_by_type_code : = {
	"hero" : {
		"thwart" : [0, 34], 
		"attack" :  [0,74.5], 
		"defense" :  [0,114.5],
		"heart": [0, 155],
	},
	"alter_ego": {
		"recover":  [0,34],	
		"heart": [0, 145],
		 
	},
	"ally": {
		"thwart" :  [0,45],  
		"attack" :  [0,103], 
		"health" :  [150,154,28,28], 
	},
	"minion": {
		"scheme" :  [0,38],  
		"attack" :  [0,75], 
		"health" :  [153,141,28,28], 		
	},
	"villain": {
		"scheme" :  [0,38],  
		"attack" :  [0,74.5], 
		"heart": [0, 145],
	},	
	"leader": {
		"scheme" :  [0,38],  
		"attack" :  [0,74.5], 
		"heart": [0, 145],
	}
				
}

#heart (hero, villain) and health (ally, minion, over the printed health
#badge): the remaining health (health minus damage), like the game counts it
var icons_to_property: = {
	"heart": {"func_name": "get_remaining_damage"},
	"health": {"func_name": "get_remaining_damage"},
}
#remaining health: white when full, red when damaged
const HEALTH_ICONS := ["heart", "health"]
const HEALTH_FULL_COLOR := Color(1, 1, 1)
const HEALTH_HURT_COLOR := Color("ff3b3b")

var default_font_offset = Vector2(-2, 10)

var font_offset_by_icon:= {
	"health": Vector2(-5, 0),
	"heart": Vector2(-2, 5)					
}

var offsets_by_type_code : = {
	"ally": {
		"scale" : 1.15, 
		"x": 0
	}
}


var cache_dynamic_font = null
var icons = []
var icons_initialized = false
var show_icons = false
var _refresh_icon_passes = 0
# Called when the node enters the scene tree for the first time.

func _init():
	pass

func _ready():
	reinit_children()
	owner_card.connect("state_changed", self, "owner_state_changed")
	# warning-ignore:return_value_discarded
	scripting_bus.connect("card_moved_to_board", self, "_card_moved_to_board")
	update_state()
	
func init_font() -> DynamicFont:
	if cache_dynamic_font:
		return cache_dynamic_font
	cache_dynamic_font = cfc.get_font("res://fonts/Bangers-Regular.ttf", 32)
	return cache_dynamic_font

#the remaining health: the icons' font with a black outline, readable in
#red on the red / orange health icons (the shared font is not changed)
var _health_font_cache = null
func _health_font() -> DynamicFont:
	if !_health_font_cache:
		_health_font_cache = init_font().duplicate()
		_health_font_cache.outline_size = 3
		_health_font_cache.outline_color = Color(0, 0, 0, 1)
	return _health_font_cache

func reinit_children():
	for child in get_children():
		child.queue_free()
		remove_child(child)
	icons = []
	icons_initialized = false
	self.visible = false		

func set_icons():
	reinit_children()
	self.visible = false
	icons = icons_by_type_code.get(owner_card.get_property("type_code", ""), {})

	if !icons:
		icons_initialized = true
		return

	var side_icons_meta = owner_card.get_property("_side_icons_meta", {})
	var overlay_color_str = side_icons_meta.get("overlay", "")
	if overlay_color_str:
		overlay = ColorRect.new()
		overlay.color = Color(overlay_color_str)
		add_child(overlay)

	title = Label.new()
	var dynamic_font = init_font()	
	title.add_font_override("font", dynamic_font)
	title.set_h_size_flags(Control.SIZE_SHRINK_CENTER)
	add_child(title)
		
	for icon in icons:
		var textrect: TextureRect = TextureRect.new()
		var new_texture = ImageTexture.new()
		var img_path = CFConst.PATH_ASSETS + "icons/" + icon  + ".png"
		var tex = load(img_path)
		if tex:		
			var image = tex.get_data()
			new_texture.create_from_image(image)
			textrect.texture = new_texture
			textrect.name = "texture_" + icon
			textrect.expand = true
			textrect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			#textrect.rect_position = Vector2(0, y_positions[icon])
			#textrect.rect_size = Vector2(20, 20)
			add_child(textrect)	


			var label_shadow = Label.new()
			label_shadow.add_font_override("font", dynamic_font)
			label_shadow.add_color_override("font_color", Color8(0, 0, 0))
			label_shadow.name = "shadow_" + icon
			add_child(label_shadow )	
			
			var label:Label = Label.new()
			label.add_font_override("font", _health_font() if icon in HEALTH_ICONS else dynamic_font)
			label.name = "label_" + icon
			label.set_h_size_flags(Control.SIZE_SHRINK_CENTER)
			add_child(label)

	icons_initialized = true

#when my card owner moves to board, I'm resetting everything
func _card_moved_to_board(card, _details):
	var origin = owner_card
	
	if owner_card.is_duplicate_of:
		origin = owner_card.is_duplicate_of
	
	if card != origin:
		return
	
	reinit_children()	
	

func owner_state_changed(_card, _before, _after):
	update_state()

func update_state(forced = false):
	var previous_show_icons = show_icons

	show_icons = true

	if !owner_card.state in [Card.CardState.PREVIEW, Card.CardState.DECKBUILDER_GRID, Card.CardState.VIEWPORT_FOCUS, Card.CardState.ON_PLAY_BOARD,Card.CardState.FOCUSED_ON_BOARD, Card.CardState.DROPPING_TO_BOARD]:
		show_icons = false
	elif owner_card.is_duplicate_of:
		var origin = owner_card.is_duplicate_of
		if !origin or !is_instance_valid(origin) or !origin.is_onboard():
			show_icons = false

	if forced or (show_icons != previous_show_icons):
		#two iterations of _process are needed to take into account scale changes of some items...
		_refresh_icon_passes = 2

func _process(_delta):
	_check_live_values()
	#nothing to refresh (the usual case): return before the other checks,
	#this runs every frame for every card
	if !_refresh_icon_passes:
		return
	if cfc.throttle_process_for_performance():
		return
	
	#don't update if something else is going on,
	#we'll wait for idle time
	if gameData.auto_gui_activity_ongoing(): #gui_activity_ongoing():
		return
	
	if _refresh_icon_passes:
		display_icons()
		_refresh_icon_passes -= 1
	pass
	
#
# live values (display only): while an enemy attacks or schemes, its ATK /
# SCH icon shows the value of that action: its printed value (with the
# constant effects, as get_property gives it) plus the boosts applied so
# far, as the engine keeps them (its activity script's "boost" list, which
# the attack / scheme adds up the same way). Nothing is computed twice nor
# changed in the card: once the action is over (no activity script), the
# usual value is back. Higher: gold, lower: light blue, a short pop when it
# changes
#
const LIVE_ICONS := ["attack", "scheme"]
const LIVE_UP_COLOR := Color("ffd23f")
const LIVE_DOWN_COLOR := Color("6fb7ff")
const LIVE_POP_TIME := 0.25
var _live := {}
var _live_pop := []
var _pop_tween: Tween = null

static func live_value(src, icon: String):
	if !is_instance_valid(src) or !src.get("activity_script"):
		return null
	var info = gameData.get("display_enemy_action")
	if !info or info.get("enemy") != src or info.get("action", "") != icon:
		return null
	var total = src.get_property(icon, 0)
	if total == null:
		total = 0
	for boost in src.activity_script.get_property("boost", []):
		total += int(boost)
	return total

func _check_live_values() -> void:
	var src = owner_card
	if owner_card.get("is_duplicate_of") and is_instance_valid(owner_card.is_duplicate_of):
		src = owner_card.is_duplicate_of
	if _live.empty() and (!is_instance_valid(src) or !src.get("activity_script")):
		return
	var changed = false
	for icon in LIVE_ICONS:
		if !(icon in icons):
			continue
		var value = live_value(src, icon)
		if _live.get(icon) != value:
			if value != null and _live.get(icon) != null:
				_live_pop.append(icon)
			if value == null:
				_live.erase(icon)
			else:
				_live[icon] = value
			changed = true
	if changed:
		#shown at once (the usual refresh waits for the end of the GUI
		#activity: the whole attack)
		if icons_initialized and show_icons:
			display_icons()
		else:
			_refresh_icon_passes = max(_refresh_icon_passes, 1)

func _apply_live(icon: String, label: Label, data_source) -> void:
	if !(icon in LIVE_ICONS):
		return
	if !_live.has(icon):
		label.set("custom_colors/font_color", null)
		return
	var base = data_source.get_property(icon, 0)
	base = 0 if base == null else base
	var value = _live[icon]
	label.text = str(value)
	var shadow = get_node_or_null("shadow_" + icon)
	if shadow:
		shadow.text = label.text
	if value > base:
		label.add_color_override("font_color", LIVE_UP_COLOR)
	elif value < base:
		label.add_color_override("font_color", LIVE_DOWN_COLOR)
	else:
		label.set("custom_colors/font_color", null)

func _pop(label: Label) -> void:
	if !_pop_tween:
		_pop_tween = Tween.new()
		add_child(_pop_tween)
	var end_scale = label.rect_scale
	_pop_tween.interpolate_property(label, "rect_scale", end_scale * 1.35, end_scale, LIVE_POP_TIME, Tween.TRANS_BACK, Tween.EASE_OUT)
	_pop_tween.start()

func display_icons():
	if !show_icons:
		self.visible = false
		return	
	if !icons_initialized:
		set_icons()
	if !icons:
		self.visible = false
		return

	var data_source = owner_card 
	if owner_card.is_duplicate_of:
		data_source = owner_card.is_duplicate_of
	if !data_source or ! is_instance_valid(data_source):
		self.visible = false
		return


	var up_left_corner = Vector2(10000,10000)
	var bottom_right_corner = Vector2(0, 0)
	
	if !owner_card.is_faceup:
		title.text = data_source.get_display_name()
		title.rect_position = Vector2(control.rect_size.x/2 - title.rect_size.x/2, 10) # * owner_card.card_size / CFConst.CARD_SIZE
		title.rect_scale =  owner_card.card_size / CFConst.CARD_SIZE	
	for icon in icons:
		var offset_data = offsets_by_type_code.get(data_source.get_property("type_code", ""), {})		
		var offset_y = offset_data.get("y", 0)
		var offset_x = offset_data.get("x", 0)		
		var offset_scale = offset_data.get("scale", 1)
		var child = get_node("texture_" + icon)
		if child:
			var x_y = icons[icon]
			var x = x_y[0]
			var y = x_y[1] 
			var texture_size = Vector2(38, 38)
			if x_y.size()> 2:
				texture_size.x = x_y[2]
				texture_size.y = x_y[3]
			
			child.rect_position = (Vector2(x, y) + Vector2(offset_x, offset_y)) * owner_card.card_size / CFConst.CARD_SIZE
			#child.rect_scale = Vector2(0.15, 0.15) * offset_scale * owner_card.card_size / CFConst.CARD_SIZE
			child.rect_min_size =  texture_size * offset_scale * owner_card.card_size / CFConst.CARD_SIZE
			child.rect_size = child.rect_min_size
			
			if is_instance_valid(overlay) and icon != "heart":
				if child.rect_position.x < up_left_corner.x:
					up_left_corner.x = child.rect_position.x
				if child.rect_position.y < up_left_corner.y:
					up_left_corner.y = child.rect_position.y	
				if child.rect_position.x + child.rect_size.x > bottom_right_corner.x:
					bottom_right_corner.x = child.rect_position.x + child.rect_size.x
				if child.rect_position.y + child.rect_size.y > bottom_right_corner.y:
					bottom_right_corner.y = child.rect_position.y	+ child.rect_size.y						
			var property = icons_to_property.get(icon, icon)
			var text = ""
			match typeof(property):
				TYPE_STRING:
					text = data_source.get_property(property)
				TYPE_DICTIONARY:
					if property.has("func_name"):
						var params = property.get("func_params", {})
						text = cfc.ov_utils.func_name_run(data_source, property["func_name"], params)
	
			if text:
				text = str(text)
			else:
				var can = data_source.get_property("can_" + property, false) if typeof(property) == TYPE_STRING else false
				text = "0" if can else "-"
				
			var label = get_node("label_" + icon)
			var shadow = get_node("shadow_" + icon)			
			label.text = text
			shadow.text = text	
			if icon in HEALTH_ICONS:
				var hurt = data_source.tokens.get_token_count("damage") > 0 and data_source.get_property("health", 0) > 0
				label.add_color_override("font_color", HEALTH_HURT_COLOR if hurt else HEALTH_FULL_COLOR)
			_apply_live(icon, label, data_source)
			
			#label.rect_min_size = Vector2(10, 10) *  offset_scale *owner_card.card_size / CFConst.CARD_SIZE
			label.rect_scale = Vector2(0.75, 0.75) *  offset_scale *owner_card.card_size / CFConst.CARD_SIZE
			var font_offset = font_offset_by_icon.get(icon, default_font_offset)
			label.rect_position.x = child.rect_position.x  + child.rect_size.x*child.rect_scale.x / 2  - label.rect_size.x*label.rect_scale.x/2 + (font_offset.x * label.rect_scale.x)#child.rect_position
			label.rect_position.y = child.rect_position.y + (font_offset * label.rect_scale).y
			#shadow.rect_min_size = label.rect_min_size 
			shadow.rect_scale = label.rect_scale
			shadow.rect_position = label.rect_position + (Vector2(3,3) * label.rect_scale)#child.rect_position
			if icon in _live_pop:
				_live_pop.erase(icon)
				_pop(label)
		else:
			#bug ?
			show_icons = false
			set_icons()
		
		if is_instance_valid(overlay):
			overlay.rect_position = up_left_corner
			overlay.rect_min_size = bottom_right_corner - up_left_corner
			overlay.rect_size = overlay.rect_min_size
		
		if show_icons:
			self.visible = true
		else:
			self.visible = false	
		pass


