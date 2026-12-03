# The token class is controlling the creation of new tokens
# as well as the control of their counter
class_name Token
extends HBoxContainer


export var count := 0 setget set_count, get_count

var token_drawer

#some tokens should be counted as such in the game
var not_a_real_token:= false
var canonical_name := ""
var display_name:= ""
var show_manipulation_buttons:= true

onready var count_label = $CenterContainer/Count

# Called when the node enters the scene tree for the first time.
func _ready():
	set_count(count) # Replace with function body.


# Button to increment token counter by 1
func _on_Add_pressed() -> void:
	set_count(count + 1)


# Button to decrement token counter by 1
func _on_Remove_pressed() -> void:
	set_count(count - 1)
	if count == 0:
		queue_free()


# Initializes the token with the right texture and name 
# based on the values in the configuration
func setup(token_name: String, _token_drawer = null) -> void:
	name = token_name
	canonical_name = token_name
	display_name = token_name

	if token_name.begins_with("__"):
		if !gameData.testSuite:
			visible = false
		not_a_real_token = true
		display_name = token_name.substr(2)
	elif token_name.begins_with("_"):
		not_a_real_token = true
		display_name = token_name.substr(1)
	
	token_drawer = _token_drawer
	if token_drawer:
		show_manipulation_buttons = token_drawer.show_manipulation_buttons
	var textrect : TextureRect = $CenterContainer/TokenIcon
	var new_texture = ImageTexture.new();
	var img_name = CFConst.TOKENS_MAP[token_name] if CFConst.TOKENS_MAP.has(token_name) else CFConst.TOKENS_MAP["default"]
	var tex = load(CFConst.PATH_TOKENS + img_name)
	var image = tex.get_data()
	new_texture.create_from_image(image)
	textrect.texture = new_texture
	#a bit bigger than the 50 px of the icon image (same icon, same colours)
	textrect.expand = true
	textrect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	textrect.rect_min_size = Vector2(ICON_SIZE, ICON_SIZE)
	#the name shown when the drawer is open (card hovered), translated
	$Name.text = tr(display_name.capitalize())



# Sets the token counter to the specified value
func set_count(value := 1) -> void:
	# We do not allow tokens to be set to negative values
	if value < 0:
		value = 0
	count = value
	# Solution taken from
	# https://github.com/godotengine/godot/issues/30460#issuecomment-509697259
	refresh_display()

func refresh_display():
	if is_inside_tree():
		_hide_if_shown_as_health()
		_hide_if_shown_by_identity_menu()
		if canonical_name in STATUS_ICONS:
			#a picture instead of the letter S, C or T; a number only when
			#there are several (steady)
			_show_status_icon()
			count_label.text = str(count) if count > 1 else ""
			count_label.add_font_override("font", _label_font(NUMBER_FONT, 24))
			return
		if token_drawer and (token_drawer.get_max(get_token_name()) == count):
			count_label.text = canonical_name[0].to_upper()
			#a letter (S, C, T: statuses) doesn't look like a number
			count_label.add_font_override("font", _label_font(LETTER_FONT, 40))
		else:
			count_label.text = str(count)
			count_label.add_font_override("font", _label_font(NUMBER_FONT, 36 if count_label.text.length() < 2 else 30))

#statuses shown with a picture (src/wc/StatusTokenIcon.gd)
const STATUS_ICONS := ["stunned", "confused", "tough"]
const _STATUS_ICON_SCRIPT = preload("res://src/wc/StatusTokenIcon.gd")
func _show_status_icon() -> void:
	var center = $CenterContainer
	if center.has_node("StatusIcon"):
		return
	var icon = _STATUS_ICON_SCRIPT.new(canonical_name)
	center.add_child(icon)
	#over the coloured circle, under the count
	center.move_child(icon, 1)

#the damage of a character is shown as its remaining health
#(CardTemplate.display_health): its damage token isn't shown
func _hide_if_shown_as_health() -> void:
	if canonical_name != "damage" or !token_drawer:
		return
	var card = token_drawer.get("owner_card")
	if is_instance_valid(card) and card.has_method("shows_remaining_health"):
		visible = !card.shows_remaining_health()

#the uses left of an identity's own ability (e.g. once per round) are shown
#by its action menu (IdentityActionMenu): its "_" token isn't shown here
func _hide_if_shown_by_identity_menu() -> void:
	if !canonical_name.begins_with("_") or canonical_name.begins_with("__") or !token_drawer:
		return
	var card = token_drawer.get("owner_card")
	if is_instance_valid(card) and card.has_method("is_ability_limit_token") and card.is_ability_limit_token(canonical_name):
		visible = false

#display only: size of the token icon, fonts of its value (white with a thick
#black outline, readable on every icon colour)
const ICON_SIZE := 58
const NUMBER_FONT := "res://fonts/Xolonium-Regular.ttf"
const LETTER_FONT := "res://fonts/Bangers-Regular.ttf"
var _label_fonts := {}
func _label_font(path: String, size: int) -> DynamicFont:
	var key = path + str(size)
	if !_label_fonts.has(key):
		var font = DynamicFont.new()
		font.font_data = load(path)
		font.size = size
		font.outline_size = 4
		font.outline_color = Color(0, 0, 0, 1)
		font.use_filter = true
		_label_fonts[key] = font
	return _label_fonts[key]


# Returns the amount of tokens of this type
func get_count() -> int:
	return(get_count_and_alterants().count)


# Discovers the modified value of this token
# from alterants
#
# Returns a dictionary with the following keys:
# * count: The final value of this token after all modifications
# * alteration: The full dictionary returned by
#	CFScriptUtils.get_altered_value()
func get_count_and_alterants() -> Dictionary:
	var alteration = {
		"value_alteration": 0,
		"alterants_details": {}
	}
	# We do this check because in UT the token might not be
	# assigned to a token_drawer
	if token_drawer:
		alteration = CFScriptUtils.get_altered_value(
			token_drawer.owner_card,
			"get_token",
			{SP.KEY_TOKEN_NAME: name,},
			count)
		if alteration is GDScriptFunctionState:
			alteration = yield(alteration, "completed")
	var return_dict := {
		"count": count + alteration.value_alteration,
		"alteration": alteration
	}
	return(return_dict)


# Reveals the Name label.
#
# Used when the token drawer is expanded
func expand() -> void:
	$Name.visible = true
	$MarginContainer.visible = true
	$Buttons.visible = show_manipulation_buttons


# Hides the Name label.
#
# Used when the token drawer is withdrawn
func retract() -> void:
	$Name.visible = false
	$MarginContainer.visible = false
	$Buttons.visible = false


# Returns the lowercase name of the token
func get_token_name() -> String:
	return(canonical_name.to_lower())
