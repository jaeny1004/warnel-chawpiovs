# A revealed card shown big in the middle of the screen before its effect
# resolves, so the player sees which card does what: encounter cards
# revealed (treachery, minion, side scheme, attachment... also by surge or
# by another card's effect) and boost cards turned face up during an
# enemy's activation.
#
# The game waits for it, at a safe point that already exists: the Announcer
# starts it from show_stack_announce() (called once per stack event, before
# its interrupts and before it resolves) as a blocking announce, which the
# stack waits for exactly as for the detailed OK popup. Nothing else is
# paused, no timer is added to the game rules: the reveal and its effect
# then resolve as before. One card at a time, in the order of the events
# (the stack waits for each one).
#
# How it ends (the game's AUTO setting, read every frame):
# - AUTO ON: after SHOW_TIME seconds of being fully shown
# - AUTO OFF: on a left or right click anywhere (hint under the card)
# A click (left or right, any time, also with AUTO ON; except on the AUTO
# button, which can be switched meanwhile) is taken by this display only:
# it doesn't reach the cards under it, doesn't give up an interrupt
# (UICancelRouter checks this first), and its release is taken too. A click right as the card appears is ignored (READ_DELAY), so a
# click meant for the previous card doesn't skip the next one.
# A window that opens (a choice...) is never covered: the display ends.
#
# Also shown (UI 3-7): the source card of a villain / main scheme effect
# (its When Revealed, the scenario setup) as that effect starts, and the
# encounter cards that effect puts into play, each one with a short line
# above it saying why it is shown (Announcer). A landscape card (scheme) is
# shown turned upright, readable.
#
# Local display only: each client shows the cards revealed (face up) to
# every player. The card shown is a copy made like the card closeup's
# (ViewportCardFocus), with its Korean text; the card itself is not moved.
#
# Created by the Announcer, under the board's NotificationLayer.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Node2D

#seconds a card stays shown with AUTO ON (after it is fully shown)
const SHOW_TIME := 3.0
const FADE_TIME := 0.15
#clicks are taken into account only after this (seconds shown)
const READ_DELAY := 0.35
#the card's height on the screen (fraction of the view's height)
const HEIGHT_RATIO := 0.58
#its center (fraction of the view): over the board, left of the right side
#windows (interrupt panel, card closeup), above the hand
const CENTER := Vector2(0.45, 0.45)
const GOLD := Color("ffd23f")
#a landscape card at most this wide (fraction of the view's width)
const LANDSCAPE_WIDTH_RATIO := 0.62
var _display_rect := Rect2()

#requests waiting, in order: {id, card}
var _queue := []
var _next_id := 1
var _current = null
var source_card = null
var _dupe = null
var _hint: Label
#why the card is shown (optional, above it)
var _caption: Label
#a landscape card (scheme), turned to be read
var _turned := false
var _progress: Control
#time the current card has been fully shown (seconds)
var _shown_time := 0.0
#time shown with AUTO ON (from when AUTO was last switched on)
var _auto_time := 0.0
var _was_auto := false
var _fading_in := false
var _ending := false
#mouse buttons whose release is taken (the press closed a card)
var _swallow_release := {}

func _init():
	name = "RevealSpotlight"
	#windows pause the game: it must still see them open (and give way)
	pause_mode = Node.PAUSE_MODE_PROCESS
	_hint = Label.new()
	_hint.visible = false
	_hint.align = Label.ALIGN_CENTER
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.16, 0.9)
	style.border_color = GOLD
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	_hint.add_stylebox_override("normal", style)
	_hint.add_color_override("font_color", GOLD)
	add_child(_hint)
	_caption = Label.new()
	_caption.visible = false
	_caption.align = Label.ALIGN_CENTER
	var caption_style = style.duplicate()
	caption_style.set_border_width_all(2)
	caption_style.content_margin_top = 6
	caption_style.content_margin_bottom = 6
	_caption.add_stylebox_override("normal", caption_style)
	_caption.add_color_override("font_color", Color(1, 1, 1))
	add_child(_caption)
	_progress = Control.new()
	_progress.visible = false
	_progress.connect("draw", self, "_draw_progress")
	add_child(_progress)

func _ready():
	_hint.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 22))
	_caption.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 28))

#
# requests (Announcer)
#
#a card to show (face up: revealed to every player). Returns its request id
func request(card, caption := "") -> int:
	var id = _next_id
	_next_id += 1
	_queue.append({"id": id, "card": card, "caption": caption})
	if !_current:
		_show_next()
	return id

#the request is still waiting or shown
func is_pending(id: int) -> bool:
	if _current and _current["id"] == id:
		return true
	for r in _queue:
		if r["id"] == id:
			return true
	return false

#the request ends now (announce cleaned up)
func cancel(id: int) -> void:
	for r in _queue:
		if r["id"] == id:
			_queue.erase(r)
			break
	if _current and _current["id"] == id:
		_finish()

func is_showing() -> bool:
	return is_instance_valid(_dupe) and visible

func waiting_for_click() -> bool:
	return is_showing() and !_ending

#
# display
#
func _show_next() -> void:
	_current = null
	while _queue:
		var r = _queue.pop_front()
		if _show_card(r["card"]):
			_current = r
			_caption.text = r.get("caption", "")
			_caption.visible = _caption.text != ""
			_place_caption()
			return

func _show_card(card) -> bool:
	_clear_dupe()
	if !is_instance_valid(card) or !card.is_faceup:
		return false
	if !cfc.NMAP.has("main") or !is_instance_valid(cfc.NMAP.main):
		return false
	var main = cfc.NMAP.main
	#same steps as the card closeup's copy (ViewportCardFocus.focus_card)
	var dupe = card.duplicate(DUPLICATE_USE_INSTANCING)
	dupe.is_duplicate_of = card
	dupe.name = dupe.name + "-Reveal"
	dupe.remove_from_group("cards")
	main._extra_dupe_preparation(dupe, card)
	dupe.set_state(Card.CardState.VIEWPORT_FOCUS)
	if dupe.targeting_arrow:
		dupe.targeting_arrow.queue_free()
	dupe.set_position(Vector2(0, 0))
	#(a card in a pile can be hidden or faded: the copy is shown as the
	#closeup shows its copies)
	dupe.visible = true
	dupe.modulate = Color(1, 1, 1, 1)
	dupe.z_index = 0
	#upright (a boost card lies turned on the board); a landscape card
	#(scheme) turned to be read
	dupe.rotation = 0
	dupe.get_node("Control").rect_rotation = 0
	_turned = card.get("_horizontal") == true
	if _turned:
		dupe.rotation_degrees = 90
	add_child(dupe)
	move_child(dupe, 0)
	main._extra_dupe_ready(dupe, card)
	dupe.is_faceup = card.is_faceup
	dupe.is_viewed = card.is_viewed
	main._sync_dupe_flip_visuals(dupe)
	#takes no mouse: the board's pointer never hovers or clicks it
	_disable_areas(dupe)
	dupe.set_control_mouse_filters(false)
	_dupe = dupe
	source_card = card
	_place()
	#a still picture: the closeup state machine (its scale, its hiding
	#during blocking announces) doesn't run on it
	dupe.set_process(false)
	_shown_time = 0.0
	_auto_time = 0.0
	_was_auto = _auto_mode()
	_fading_in = true
	_ending = false
	modulate.a = 0.0
	visible = true
	return true

func _disable_areas(node) -> void:
	if node is Area2D:
		node.monitoring = false
		node.monitorable = false
		node.input_pickable = false
		node.collision_layer = 0
		node.collision_mask = 0
	for child in node.get_children():
		_disable_areas(child)

#the whole card, centered, scaled to the view; the hint / time bar under it
func _place() -> void:
	if !is_instance_valid(_dupe):
		return
	var view = get_viewport().get_visible_rect().size
	var size = _dupe.card_size * _dupe.scale
	if !size.y:
		return
	#(the size shown: a turned card's sides swapped)
	var shown = Vector2(size.y, size.x) if _turned else size
	var factor = min(view.y * HEIGHT_RATIO / shown.y, view.x * LANDSCAPE_WIDTH_RATIO / shown.x)
	_dupe.scale *= factor
	shown *= factor
	var top_left = Vector2(view.x * CENTER.x, view.y * CENTER.y) - shown / 2
	#(turned a quarter clockwise around its top left corner)
	_dupe.position = top_left + (Vector2(shown.x, 0) if _turned else Vector2())
	_display_rect = Rect2(top_left, shown)
	var r = get_display_rect()
	_progress.rect_position = Vector2(r.position.x, r.end.y + 8)
	_progress.rect_size = Vector2(r.size.x, 6)

#the line saying why the card is shown: above it
func _place_caption() -> void:
	if !_caption.visible:
		return
	var r = get_display_rect()
	_caption.rect_size = Vector2()
	var size = _caption.get_combined_minimum_size()
	_caption.rect_position = Vector2(r.position.x + r.size.x / 2 - size.x / 2, max(r.position.y - size.y - 10, 4))

func _place_hint() -> void:
	var r = get_display_rect()
	_hint.text = tr("Left or right click to continue")
	_hint.rect_size = Vector2()
	var size = _hint.get_combined_minimum_size()
	_hint.rect_position = Vector2(r.position.x + r.size.x / 2 - size.x / 2, r.end.y + 8)

func _clear_dupe() -> void:
	if is_instance_valid(_dupe):
		remove_child(_dupe)
		_dupe.queue_free()
	_dupe = null
	source_card = null
	visible = false
	_hint.visible = false
	_caption.visible = false
	_progress.visible = false

#the screen rectangle the card covers (for tests and other windows)
func get_display_rect() -> Rect2:
	if !is_instance_valid(_dupe):
		return Rect2()
	return _display_rect

static func _auto_mode() -> bool:
	return gameData.theAnnouncer and gameData.theAnnouncer.announce_style() == gameData.theAnnouncer.ANNOUNCE_STYLE_AUTO

#the current card ends (fades out), then the next one shows
func _finish() -> void:
	if !_current:
		return
	_ending = true

func _process(delta):
	if !_current:
		return
	if !is_instance_valid(_dupe):
		_clear_dupe()
		_show_next()
		return
	#a window to answer (a choice...): never covered
	var window = cfc.get_modal_menu()
	if window and window.visible:
		_clear_dupe()
		_current = null
		_queue.clear()
		return
	if _ending:
		modulate.a -= delta / FADE_TIME
		if modulate.a <= 0:
			_clear_dupe()
			_show_next()
		return
	if _fading_in:
		modulate.a = min(1.0, modulate.a + delta / FADE_TIME)
		if modulate.a >= 1.0:
			_fading_in = false
		return
	_shown_time += delta
	var auto = _auto_mode()
	#AUTO switched on while this card waited for a click: its full time
	#from now
	if auto and !_was_auto:
		_auto_time = 0.0
	_was_auto = auto
	if auto:
		_auto_time += delta
	_hint.visible = !auto
	_progress.visible = auto
	if !auto:
		_place_hint()
	else:
		_progress.update()
		if _auto_time >= SHOW_TIME:
			_finish()

func _draw_progress() -> void:
	var size = _progress.rect_size
	_progress.draw_rect(Rect2(Vector2(), size), Color(0.07, 0.09, 0.16, 0.85), true)
	var left = clamp(1.0 - _auto_time / SHOW_TIME, 0.0, 1.0)
	_progress.draw_rect(Rect2(Vector2(), Vector2(size.x * left, size.y)), GOLD, true)

#a left or right click closes the card shown (and goes nowhere else);
#UICancelRouter asks this first
func take_click(event) -> bool:
	if !(event is InputEventMouseButton) or !(event.button_index in [BUTTON_LEFT, BUTTON_RIGHT]):
		return false
	if !event.pressed:
		if _swallow_release.get(event.button_index, false):
			_swallow_release.erase(event.button_index)
			return true
		return false
	if !_current:
		return false
	#the AUTO button stays usable (switching it changes how this card ends)
	var layer = get_parent()
	var auto_button = layer.get("_auto_button") if layer else null
	if is_instance_valid(auto_button) and auto_button.is_visible_in_tree() \
			and auto_button.get_global_rect().has_point(get_global_mouse_position()):
		return false
	#every click is taken while a card is shown; it closes the card once
	#the card has been shown long enough to be read
	_swallow_release[event.button_index] = true
	if !_fading_in and !_ending and _shown_time >= READ_DELAY:
		_finish()
	return true

func _input(event):
	if take_click(event):
		get_tree().set_input_as_handled()
