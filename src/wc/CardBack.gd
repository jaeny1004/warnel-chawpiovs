extends CardBack

#which back: the one of the card's deck (hero / encounter), or the player's
#own picture (CardBacks.gd)
const _CARD_BACKS = preload("res://src/wc/CardBacks.gd")

var font_scaled : float = 1
onready var art := $Art
onready var art2 := $TextureRect2
var art_filename = ""



# Used for looping between brighness scales for the Cardback glow
# The multipliers have to be small, as even small changes increase
# brightness a lot
var _pulse_values := [Color(1.05,1.05,1.05),Color(0.9,0.9,0.9)]
# A link to the tween which changes the glow intensity
# For this class, a Tween node called Pulse must exist at the root of the scene.
onready var _tween = $Pulse


func _ready() -> void:
	# warning-ignore:return_value_discarded
	_tween.connect("tween_all_completed", self, "_on_Pulse_completed")
	viewed_node = $Viewed
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED

	refresh_back()

#shows the back of the card's deck (CardBacks.gd); called again when the
#card changes container (a card from the encounter deck dealt to a player...)
func refresh_back() -> void:
	if !is_instance_valid(card_owner):
		return
	var filename = _CARD_BACKS.filename_for_card(card_owner)
	if filename != art_filename:
		set_card_art(filename)

# Reverses the card back pulse and starts it again
func _on_Pulse_completed() -> void:
	# We only pulse the card if it's face-down and on the board
	if not card_owner.is_faceup and card_owner.get_parent() == cfc.NMAP.board:
		_pulse_values.invert()
		start_card_back_animation()
	else:
		stop_card_back_animation()


# Initiates the looping card back pulse
# The pulse increases and decreases the brightness of the glow
func start_card_back_animation():
	_tween.interpolate_property(self,'modulate',
			_pulse_values[0], _pulse_values[1], 2,
			Tween.TRANS_LINEAR, Tween.EASE_IN_OUT)
	_tween.start()


# Disables the looping card back pulse
func stop_card_back_animation():
	_tween.remove_all()
	modulate = Color(1,1,1)

	
func set_card_art(filename) -> void:
	var texture = cfc.get_external_texture(filename)
	if !texture:
		return
	art_filename = filename		
	art.texture = texture
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# In case the generic art has been modulated, we switch it back to normal colour
	#(the node's own tint too: the picture is shown as it is)
	art.self_modulate = Color(1,1,1)
	art.modulate = Color(1,1,1)
	
	#since we're setting a specific cart, we disable the default stuff
	if has_node("TextureRect2"):
		$TextureRect2.visible = false
		if CFConst.PERFORMANCE_HACKS:
			$TextureRect2.queue_free()
	stop_card_back_animation()
