# warning-ignore-all:RETURN_VALUE_DISCARDED
class_name StackEventDisplay
extends Node2D


# Declare member variables here. Examples:
# var a = 2
# var b = "text"

#singals defined in scriptingbus
#signal stack_event_display_finished(details) 

const _TARGETING_SCENE_FILE = CFConst.PATH_CORE + "Card/TargetingArrow.tscn"
const _TARGETING_SCENE = preload(_TARGETING_SCENE_FILE)
const SCALE = 1.7

enum ANIMATION_STATUS {
	NONE,
	STARTING,
	RUNNING,
	STOPPING,
	STOPPED,
}

var stack_event: StackObject = null
var owner_card
var subjects:= []
var status = ANIMATION_STATUS.NONE
var initialized = false
var text_loaded = ""
var arrows_initialized = false
var arrows := []
var rect_size = Vector2(200, 200)
var rect_position = Vector2(0, 0)
var target_position = Vector2(0,0)
var trigger = ""
var is_collapsed = false

#if set to true, when the stack event goes off the stack, this will close this message
#if set to false, you need another way to call terminate()
var terminate_on_event_completion = true
#if set to false, will show text from event in priorirty
var prioritize_text_from_owner_card = false

onready var card_texture:TextureRect = get_node("%Card")
onready var control:Control= get_node("%Control")
onready var display_text:RichTextLabel = get_node("%DisplayText")
onready var shadow:ColorRect = get_node("%Shadow")
onready var tween:Tween = get_node("Tween")
onready var ok_checkbox:CheckBox = get_node("%OKCheckBox")
onready var ok_button = get_node("%OKButton")
var show_ok = false
var ok_button_initialized = false

#compact: a chance to interrupt / respond, shown as a short line at the top
#of the screen (no card copy, no arrows). Same life as the full display
var compact := false
var _compact_label: Label = null
func set_compact(value: bool) -> void:
	compact = value
	if compact:
		for arrow in arrows:
			remove_child(arrow)
			arrow.queue_free()
		arrows = []

func _update_compact() -> void:
	if !compact:
		return
	if is_instance_valid(control):
		control.visible = false
	if is_instance_valid(shadow):
		shadow.visible = false
	if !_compact_label:
		_compact_label = Label.new()
		_compact_label.name = "CompactLine"
		_compact_label.align = Label.ALIGN_CENTER
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0.07, 0.09, 0.16, 0.92)
		style.border_color = Color("ffd23f")
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		style.content_margin_left = 16
		style.content_margin_right = 16
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		_compact_label.add_stylebox_override("normal", style)
		_compact_label.add_color_override("font_color", Color("f4f2f0"))
		_compact_label.add_font_override("font", cfc.get_font("res://fonts/NotoSansKR-Regular.otf", 20) if ResourceLoader.exists("res://fonts/NotoSansKR-Regular.otf") else cfc.get_font("res://fonts/Xolonium-Regular.ttf", 18))
		_compact_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_compact_label)
	var text = tr("Interrupt / response") + ": " + _plain(text_loaded)
	if _compact_label.text != text:
		_compact_label.text = text
		_compact_label.rect_size = Vector2()
	var size = _compact_label.get_combined_minimum_size()
	_compact_label.rect_global_position = Vector2(960 - size.x / 2, 108) * cfc.hardcoded_positions_modifier

static func _plain(bbcode: String) -> String:
	var regex = RegEx.new()
	regex.compile("\\[[^\\]]*\\]")
	var text = regex.sub(bbcode, "", true)
	text = text.replace("\n", " ")
	return text.strip_edges()


func _init():
	self.visible = false
# Called when the node enters the scene tree for the first time.
func _ready():
	load_text()
	if !text_loaded:
		force_close()
		return

	scripting_bus.connect("stack_event_deleted", self, "_stack_event_deleted")	
	gameData.theStack.connect("script_executed_from_stack", self, "_script_executed_from_stack")

	if status == ANIMATION_STATUS.NONE:
		self.visible = true
		start_animation()
		
	resize()	
	pass # Replace with function body.


#there is an issue where the theme of this control
#isn't the same between godot 3.6 (default theme) and godot 3.5 (darktheme)
#possibly this ? https://github.com/godotengine/godot/pull/61588
#this leads to size issues on 3.5 at runtime
func handle_size_bug():
	if tween.is_active():
		return
	var bottom_right = control.rect_size * control.rect_scale + control.rect_position
	var view_size = get_viewport().size / cfc.screen_scale
	if bottom_right.y >  view_size.y:
		display_text.rect_min_size = Vector2(display_text.rect_min_size.x + 10,0)
		display_text.rect_size = Vector2(display_text.rect_min_size.x, display_text.rect_min_size.y)

	control.rect_min_size = Vector2(control.rect_min_size.x, 0)
	control.rect_size = control.rect_min_size
	if bottom_right.x >  view_size.x:
		if get_node("%Button").text !="<":
			control.rect_position.x -= 100	
			set_target_position(control.rect_position)	

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta):
	if control:
		handle_size_bug()
		if shadow:
			shadow.rect_min_size = control.rect_min_size
			shadow.rect_size = control.rect_size
			shadow.rect_position = control.rect_position + (Vector2(10, 10) * SCALE)

		rect_size = control.rect_size
		rect_position = control.rect_position
	init_display()
	show_arrows()
	_update_compact()

	_display_ok_button()

	for arrow in arrows:
		arrow.owner_object = control
		arrow.set_global_position(control.get_global_position())
		arrow._draw_targeting_arrow()
	
	match status:
		ANIMATION_STATUS.STOPPED:		
			self.visible = false
		ANIMATION_STATUS.STARTING:
			status = ANIMATION_STATUS.RUNNING
		ANIMATION_STATUS.STOPPING:
			force_close()
	pass

func force_close():
	status = ANIMATION_STATUS.STOPPED
	for arrow in arrows:
		var container = self  #cfc.NMAP.board
		container.remove_child(arrow)
		arrow.queue_free()
	arrows = []
	scripting_bus.emit_signal("stack_event_display_finished", {"object" : self, "event": stack_event})


func init_display(forced = false):
	#abort if not ready
	if !is_instance_valid(owner_card) or !card_texture or !display_text:
		return

	#abort if already initialized		
	if !forced and initialized:
		return
	
	control.rect_position = owner_card.global_position

	move_to_target_position()	
	_use_korean_font_if_needed(text_loaded)
	display_text.bbcode_text = text_loaded
	initialized = load_card_texture()

	init_arrows()
	$Control.rect_scale = Vector2(SCALE,SCALE) *  cfc.hardcoded_positions_modifier
	$Shadow.rect_scale = Vector2(SCALE,SCALE) *  cfc.hardcoded_positions_modifier

func move_to_target_position():
	if tween.is_active():
		# warning-ignore:return_value_discarded
		tween.remove_all()
	# warning-ignore:return_value_discarded
	tween.interpolate_property(control, "rect_position",
			control.rect_position, target_position, 0.2,
			Tween.TRANS_LINEAR, Tween.EASE_IN_OUT)
	# warning-ignore:return_value_discarded		
	tween.interpolate_property(self, "modulate",
			Color(1,1,1,0), Color(1,1,1,1), 0.2,
			Tween.TRANS_LINEAR, Tween.EASE_IN_OUT)	
	# warning-ignore:return_value_discarded			
	tween.start()	

func show_arrows():
	if arrows_initialized:
		return
	

	if !control or control.rect_size.y < 100:
		control.visible = false
		control.call_deferred("set_visible", true)
		return
		
	rect_size = control.rect_size
	rect_position = control.rect_position		
	self.visible = true
	self.z_index = CFConst.Z_INDEX_BOARD_CARDS_ABOVE
	
	arrows_initialized = true	

func is_finished() -> bool:
	return (status == ANIMATION_STATUS.STOPPED)

func init_arrows():
	if !owner_card or compact:
		return
	
	
	if arrows:
		return
		
	init_one_arrow(owner_card, Color(1, 1, 0,1) * 1.3 )
	
	for subject in subjects:
		init_one_arrow(subject, Color(0.7, 0.5, 0,1) * 1.3 )
	
func init_one_arrow(object, color):		
	var owner_arrow = _TARGETING_SCENE.instance()
#	var container = cfc.NMAP.board
	self.add_child(owner_arrow)
	owner_arrow.set_display_mode(TargetingArrow.DISPLAY_MODE.SHADOW)	
	owner_arrow.hide_arrow_head()
	owner_arrow.set_arrow_color(color)
	owner_arrow.set_destination(object)
	owner_arrow.show_me()
	arrows.append(owner_arrow)


func card_image_download_complete(card_id):
	if !owner_card:
		return false	

	if !card_texture:
		return false
	
	if owner_card.canonical_id != card_id:
		return
	
	var tex = _full_card_texture()
	card_texture.texture = tex if tex else owner_card.get_cropped_art_texture(false, true)
	card_texture.self_modulate = Color(1,1,1)

#the whole card (same picture as the cropped one: its back when facedown),
#fitted in the picture box (keep aspect, centered) instead of its top
#square, so its text isn't cut. Horizontal cards keep the cropped picture
func _full_card_texture():
	if !is_instance_valid(owner_card) or owner_card._horizontal:
		return null
	var filename = owner_card.get_art_filename(false)
	if !filename:
		return null
	var img = WCUtils.load_img(filename)
	if !img:
		return null
	var tex = ImageTexture.new()
	tex.create_from_image(img)
	return tex

#the panel's text uses the engine's default font, which has no Hangul:
#a font with the game's Korean fallback when the text has Korean in it
#(other texts are drawn exactly as before)
const _KOREAN_FONT_PATH := "res://fonts/korean/NanumGothic-Regular.ttf"
func _use_korean_font_if_needed(text: String) -> void:
	for i in text.length():
		var code = text.ord_at(i)
		if (code >= 0xAC00 and code <= 0xD7A3) or (code >= 0x1100 and code <= 0x11FF) or (code >= 0x3130 and code <= 0x318F):
			var font = DynamicFont.new()
			font.font_data = load(_KOREAN_FONT_PATH)
			font.size = 14
			font.use_filter = true
			display_text.add_font_override("normal_font", font)
			return

func load_card_texture() -> bool:
	if !owner_card:
		return false

	if !card_texture:
		return false
		
	var tex = _full_card_texture()
	if !tex:
		tex = owner_card.get_cropped_art_texture(false)
	if tex:
		card_texture.texture = tex
	else:
		gameData.urgent_image_download(owner_card.canonical_id, self)
		

	#card_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# In case the generic art has been modulated, we switch it back to normal colour
	card_texture.self_modulate = Color(1,1,1)
	return true

func set_text_loaded(value):
	text_loaded = value
	gameData.theAnnouncer.emit_signal("announce_text_loaded", self, text_loaded)
func load_text():
	if text_loaded:
		return

	if prioritize_text_from_owner_card and owner_card:
		if owner_card.is_boost():
			var text = owner_card.get_printed_text("boost")
			if text:
				text_loaded = text
				set_text_loaded(text_loaded)
				return
		else: #there are cases where an interrupt is coming but we're not in interrupt mode, so
			#I am forced to guess this is what's happening here
			var sections = CFConst.INTERRUPT_SECTION_KEYWORDS
			if trigger:
				var potential_scripts = owner_card.retrieve_scripts(trigger)
				if potential_scripts and typeof(potential_scripts) == TYPE_DICTIONARY:
					var display_section = potential_scripts.get("display_section", "")
					if display_section:
						sections = [display_section] + sections
			for id in sections:
				var text = owner_card.get_printed_text(id)
				if text:
					text_loaded = text
					set_text_loaded(text_loaded)
					return		
		text_loaded = owner_card.get_printed_text()
		set_text_loaded(text_loaded)
		return
			
	if stack_event:
		#an enemy's attack: who attacks whom, rather than the internal step
		#name ("Klaw-enemy initiates attack"). Display only
		text_loaded = _attack_text()
		if !text_loaded:
			text_loaded = stack_event.get_display_text()
	else:
		if owner_card:
			text_loaded = owner_card.get_printed_text()
		else:
			text_loaded = ""

	set_text_loaded(text_loaded)	

const _ATTACK_STEPS := ["enemy_would_attack", "enemy_initiates_attack"]
#"Klaw attacks Spider-Man" for the steps before an enemy's attack (the
#attacker and the hero it attacks, both on the board), "" otherwise
func _attack_text() -> String:
	if !(stack_event is SignalStackScript) or !(stack_event.script_name in _ATTACK_STEPS):
		return ""
	var target = stack_event.script_definition.get("target", null)
	if !is_instance_valid(owner_card) or !is_instance_valid(target) or !(target is Card):
		return ""
	if !owner_card.is_faceup or !target.is_faceup:
		return ""
	return tr("%s attacks %s") % [_card_name(owner_card), _card_name(target)]

static func _card_name(card) -> String:
	var name = ""
	if card.has_method("get_translated_property"):
		name = str(card.get_translated_property("shortname"))
	if !name:
		name = str(card.get_property("shortname", ""))
	return name

func load_from_event(event):
	stack_event = event
	var sceng = stack_event.get_sceng()
	
	#don't show the message if this was paid for manually
	if sceng and sceng.trigger_details.get("network_prepaid", {}):
		terminate()
		return
		
	owner_card = stack_event.get_owner()
	if !owner_card:
		#There's an edge case where only irrelevant actions (e.g. only nop) are in the stack_event
		#at which point this will return a weird empty event with no text. We don't want to display that		
		terminate()
		return	
	subjects = stack_event.get_subjects()

func load_from_past_event(event, storage):
	terminate_on_event_completion = false
	prioritize_text_from_owner_card = true
	stack_event = event
	trigger =  storage.get("trigger", "")
	
	owner_card = storage.get("owner_card", null)
	if !owner_card:
		#There's an edge case where only irrelevant actions (e.g. only nop) are in the stack_event
		#at which point this will return a weird empty event with no text. We don't want to display that		
		terminate()
		return
	
	if stack_event:
		var owner_card_2 = stack_event.get_owner()
		if owner_card_2 and owner_card_2!= owner_card:
			if owner_card:
				subjects.append(owner_card_2)
			else:
				owner_card = owner_card_2
	
	if !owner_card:
		return
		
	var hero_id = storage.get("interacting_hero", 0)
	if hero_id:
		subjects.append(gameData.get_identity_card(hero_id))

	var choices_menu = storage.get("choices_menu", null)
	if choices_menu:
		subjects.append(choices_menu)

func start_animation():
	status = ANIMATION_STATUS.STARTING

func terminate():
	status = ANIMATION_STATUS.STOPPING


func _stack_event_deleted(event):
	if event != stack_event:
		return
	if ! terminate_on_event_completion:
		return	
	terminate()
	
func _script_executed_from_stack(event):
	if event != stack_event:
		return	
	if ! terminate_on_event_completion:
		return				
	terminate()




func set_rect_position(pos):
	$Control.set_global_position(pos)
	$Control.rect_position = pos
	rect_position = pos

func get_global_position():
	return rect_position

func set_target_position(pos):
	target_position = pos

func collapse():
	var button = get_node("%Button")	
	if button.text == "<":
		return
			
	var hidden_position = Vector2(1870 *  cfc.hardcoded_positions_modifier.x, target_position.y)
	var before = target_position
	var after = hidden_position
		
	button.text = "<"
	is_collapsed = true		

	tween.interpolate_property(control, "rect_position",
			before, after, 0.2,
			Tween.TRANS_LINEAR, Tween.EASE_IN_OUT)
	tween.start()	
		
func reveal():
	var button = get_node("%Button")	
	if button.text == ">":
		return
		
	var hidden_position = Vector2(1870 *  cfc.hardcoded_positions_modifier.x, target_position.y)
	var before = hidden_position 
	var after =	target_position
				
	button.text = ">"
	is_collapsed = false
	
	tween.interpolate_property(control, "rect_position",
			before, after, 0.2,
			Tween.TRANS_LINEAR, Tween.EASE_IN_OUT)
	tween.start()	


func _on_Button_pressed():
	var button = get_node("%Button")

	match button.text:
		">":
			collapse()
		"<":
			reveal()


func show_ok_button():
	show_ok = true

func _display_ok_button():
	if ok_button_initialized:
		return
		
	if !show_ok:
		if gameData.is_interrupt_mode():
			ok_button.text = "Interrupt!"
		return
	
		
	show_ok = false
	ok_button.visible = true
	ok_button.flat = false	
	ok_button.text = "OK"
	ok_button.disabled = false
	ok_checkbox.visible = true
	var tooltip_data = gameData.theAnnouncer.get_ignore_list_path(owner_card, stack_event)
	
	var separator = ""
	var tooltip = ""
	for key in tooltip_data:
		if key in ["trigger", "cards"]:
			continue
		tooltip+= separator + key 
		separator = "/"
	ok_checkbox.hint_tooltip = tooltip
	
	z_index = 0
	ok_button.icon = gamepadHandler.get_icon_for_action("ui_cancel")
	
	ok_button.grab_focus()
	ok_button_initialized = true
	
func _on_OKButton_pressed():
	if ok_checkbox.pressed:
		gameData.theAnnouncer.add_event_to_ignore_list(owner_card, stack_event)
	terminate()

func _input(event):	
	#only an information popup (OK button) is closed by Esc here: an
	#interrupt window is folded by UICancelRouter and stays until the
	#player plays a card or passes
	if !ok_button_initialized or !ok_button.visible:
		return
	if gamepadHandler.is_ui_cancel_pressed(event):
		get_tree().is_input_handled()
		_on_OKButton_pressed()
		return

func resize():
	if !cfc.game_settings.get("gui_bigger_buttons", false):
		return
		
	var dynamic_font = cfc.get_font("res://fonts/Bangers-Regular.ttf", 32)	
	ok_button.add_font_override("font", dynamic_font)
	var texture =load("res://assets/icons/checkbox_checked.png")
	ok_checkbox.add_icon_override("checked", texture)
	texture = load("res://assets/icons/checkbox_unchecked.png")
	ok_checkbox.add_icon_override("unchecked", texture)
