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
# A boost card with no boost ability (its boost icons only: the engine
# skips its "boost" step) is shown small instead (UI 3-8, "compact"): turned
# face up next to the enemy it boosts, with its "+N BOOST", for a short time
# (AUTO ON), or until a click (AUTO OFF, as the big display). The enemy's
# ATK / SCH (SideIcons' live value) then grows as the engine adds the
# boost. A boost card with a boost ability keeps the big display, with what
# it is ("Boost effect") above it and its "+N BOOST".
#
# Kept in view while it can be answered (UI 3-9, "hold"): when the stack
# waits for this player's optional interrupt / response to the card just
# revealed (the encounter being revealed, a boost card), and that player has
# a card to use there (AbilityAlert shows its "!"), the card stays shown,
# smaller, in the free space right of the middle, until the window is over
# (used, PASS, the next step). It doesn't hold the game (the stack waits for
# the player, not for this display), takes no click (PASS, Esc, a click on
# a card work as before) and covers neither the hand nor the player's cards.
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
#a card closed by a click: the clicks this soon after are taken too (seconds)
const CLICK_GUARD := 0.4
var _closed_by_click_at := 0
#the card's height on the screen (fraction of the view's height)
const HEIGHT_RATIO := 0.58
#its center (fraction of the view): over the board, left of the right side
#windows (interrupt panel, card closeup), above the hand
const CENTER := Vector2(0.45, 0.45)
const GOLD := Color("ffd23f")
#a boost card shown small (icons only): its height (fraction of the view's
#height), the seconds it stays fully shown with AUTO ON, its turn
const COMPACT_HEIGHT_RATIO := 0.3
const COMPACT_SHOW_TIME := 0.45
const COMPACT_FLIP_TIME := 0.15
#space between the card shown small and the enemy it boosts
const COMPACT_GAP := 14.0
#a card kept in view while it can be answered: its height, its center
#(fractions of the view: the free space right of the middle)
const HOLD_HEIGHT_RATIO := 0.42
const HOLD_CENTER := Vector2(0.62, 0.42)
var _holding := false
var _hold_card = null
const _COMIC = preload("res://src/wc/ComicTheme.gd")
#the frame around the card shown (its width, its space from the card)
const FRAME_WIDTH := 4
const FRAME_GROW := 5.0
var _frame: Panel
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
#its boost ("+2 BOOST", optional, over its bottom)
var _badge: Label
#the card shown small, next to this card (a boost card: its enemy)
var _compact := false
var _full_scale := Vector2()
var _near = null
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
	#(the comic look: ComicTheme)
	_hint.add_stylebox_override("normal", _COMIC.caption_box(GOLD, Vector2(12, 4)))
	_hint.add_color_override("font_color", GOLD)
	add_child(_hint)
	#why the card is shown: a comic caption (gold header strip)
	_caption = Label.new()
	_caption.visible = false
	_caption.align = Label.ALIGN_CENTER
	_COMIC.style_title(_caption)
	add_child(_caption)
	_badge = Label.new()
	_badge.visible = false
	_badge.align = Label.ALIGN_CENTER
	var badge_style = _COMIC.caption_box(GOLD, Vector2(12, 4))
	badge_style.bg_color = _COMIC.RED
	badge_style.set_border_width_all(3)
	_badge.add_stylebox_override("normal", badge_style)
	_badge.add_color_override("font_color", GOLD)
	add_child(_badge)
	#the card's frame: an ivory outline, a hard ink shadow (behind the card)
	_frame = Panel.new()
	_frame.visible = false
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_box = _COMIC.panel_box(null, _COMIC.IVORY)
	frame_box.draw_center = false
	frame_box.set_border_width_all(FRAME_WIDTH)
	frame_box.set_corner_radius_all(10)
	_frame.add_stylebox_override("panel", frame_box)
	add_child(_frame)
	_progress = Control.new()
	_progress.visible = false
	_progress.connect("draw", self, "_draw_progress")
	add_child(_progress)

func _ready():
	_hint.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 22))
	_caption.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 28))
	_badge.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 30))

#
# requests (Announcer)
#
#a card to show (face up: revealed to every player). Returns its request id
#options: "badge" (a line over the card's bottom: "+2 BOOST"), "compact"
#(shown small next to the card "near")
func request(card, caption := "", options := {}) -> int:
	var id = _next_id
	_next_id += 1
	_queue.append({"id": id, "card": card, "caption": caption, "options": options})
	if !_current:
		#(a card kept in view gives way to the new one)
		_end_hold()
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
		var options = r.get("options", {})
		_compact = options.get("compact", false)
		_near = options.get("near", null)
		if _show_card(r["card"]):
			_current = r
			_badge.text = options.get("badge", "")
			_badge.visible = _badge.text != ""
			_place_badge()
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
	move_child(_frame, 0)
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
	var ratio = COMPACT_HEIGHT_RATIO if _compact else (HOLD_HEIGHT_RATIO if _holding else HEIGHT_RATIO)
	var factor = min(view.y * ratio / shown.y, view.x * LANDSCAPE_WIDTH_RATIO / shown.x)
	_dupe.scale *= factor
	shown *= factor
	var center = HOLD_CENTER if _holding else CENTER
	var top_left = Vector2(view.x * center.x, view.y * center.y) - shown / 2
	if _compact:
		top_left = _compact_position(shown, view)
	#(turned a quarter clockwise around its top left corner)
	_dupe.position = top_left + (Vector2(shown.x, 0) if _turned else Vector2())
	_display_rect = Rect2(top_left, shown)
	_full_scale = _dupe.scale
	_frame.rect_position = _display_rect.position - Vector2(FRAME_GROW, FRAME_GROW)
	_frame.rect_size = _display_rect.size + Vector2(FRAME_GROW, FRAME_GROW) * 2
	#(a card turning face up: its frame once it's turned)
	_frame.visible = !_compact
	var r = get_display_rect()
	_progress.rect_position = Vector2(r.position.x, r.end.y + 8)
	_progress.rect_size = Vector2(r.size.x, 6)

#a card shown small: right of the card it is about (left when there is no
#room), its top on that card's top, inside the view
func _compact_position(shown: Vector2, view: Vector2) -> Vector2:
	var near = _near_rect()
	if near.size == Vector2():
		return Vector2(view.x * CENTER.x, view.y * CENTER.y) - shown / 2
	var x = near.end.x + COMPACT_GAP
	if x + shown.x > view.x - 8:
		x = near.position.x - COMPACT_GAP - shown.x
	var y = clamp(near.position.y, 8, view.y - shown.y - 40)
	return Vector2(clamp(x, 8, view.x - shown.x - 8), y)

func _near_rect() -> Rect2:
	if !is_instance_valid(_near) or !_near.is_inside_tree():
		return Rect2()
	var control = _near.get_node_or_null("Control")
	if !control:
		return Rect2()
	var r = control.get_global_rect()
	#(the board's canvas transform: the card as seen on the screen)
	var xform = _near.get_viewport().canvas_transform if _near.get_viewport() else Transform2D()
	var a = xform.xform(r.position)
	var b = xform.xform(r.end)
	return Rect2(Vector2(min(a.x, b.x), min(a.y, b.y)), (b - a).abs())

#the "+N BOOST" line: over the bottom of the card
func _place_badge() -> void:
	if !_badge.visible:
		return
	var r = get_display_rect()
	_badge.rect_size = Vector2()
	var size = _badge.get_combined_minimum_size()
	_badge.rect_position = Vector2(r.position.x + r.size.x / 2 - size.x / 2, r.end.y - size.y - r.size.y * 0.06)

#a card shown small turns face up (t: 0 to 1): its width grows from its
#middle line
func _flip(t: float) -> void:
	if !is_instance_valid(_dupe) or _turned or !_full_scale.x:
		return
	var w = _display_rect.size.x
	_dupe.scale.x = _full_scale.x * max(t, 0.02)
	_dupe.position.x = _display_rect.position.x + w * (1.0 - t) / 2.0

func is_compact() -> bool:
	return _compact and is_showing()

#a card kept in view while it can be answered (not holding the game)
func is_holding() -> bool:
	return _holding and is_showing()

#
# a card kept in view while this player can answer it
#
#the card the stack's optional interrupt window is about, when it is the
#card just revealed (the encounter being revealed, a boost card) and this
#player has a card to use there (AbilityAlert shows its "!")
func _hold_target():
	var stack = gameData.theStack
	if !is_instance_valid(stack) or !stack.is_optional_interrupt_mode():
		return null
	var window = cfc.get_modal_menu()
	if window and window.visible:
		return null
	var alert = get_parent().get_node_or_null("AbilityAlert") if get_parent() else null
	if !alert or !alert.has_chances():
		return null
	var event = stack.get("_current_interrupted_event")
	var stack_object = event.get("stack_object") if event is Dictionary else null
	if !stack_object or !is_instance_valid(stack_object) or !stack_object.has_method("get_owner"):
		return null
	var owner = stack_object.get_owner()
	if !is_instance_valid(owner) or !owner.is_faceup:
		return null
	if owner == gameData.get("_current_encounter") or owner.is_boost():
		return owner
	return null

func _update_hold() -> void:
	var card = _hold_target()
	if card == _hold_card and (!card or is_instance_valid(_dupe)):
		return
	_end_hold()
	if !card:
		return
	_holding = true
	_compact = false
	_near = null
	if _show_card(card):
		_hold_card = card
		_badge.visible = false
		_caption.visible = false
		_hint.visible = false
		_progress.visible = false
		modulate.a = 1.0
		_frame.visible = true
	else:
		_holding = false

func _end_hold() -> void:
	if _holding:
		_holding = false
		_clear_dupe()
	_hold_card = null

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
	_badge.visible = false
	_frame.visible = false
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
		_update_hold()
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
		modulate.a = min(1.0, modulate.a + delta / (COMPACT_FLIP_TIME if _compact else FADE_TIME))
		if _compact:
			_flip(modulate.a)
		if modulate.a >= 1.0:
			_fading_in = false
			_frame.visible = true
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
	#(no "click to continue" line: AUTO OFF waits for a click, unexplained)
	_hint.visible = false
	#(no time bar under a card shown so shortly)
	_progress.visible = auto and !_compact
	if auto:
		_progress.update()
		if _auto_time >= (COMPACT_SHOW_TIME if _compact else SHOW_TIME):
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
		#a click right after a card was closed by a click: taken too (a
		#quick second click doesn't also give up the interrupt that follows)
		if _closed_by_click_at and OS.get_ticks_msec() - _closed_by_click_at < CLICK_GUARD * 1000:
			_swallow_release[event.button_index] = true
			return true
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
		_closed_by_click_at = OS.get_ticks_msec()
	return true

func _input(event):
	if take_click(event):
		get_tree().set_input_as_handled()
