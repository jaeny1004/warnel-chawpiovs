# Right click and Esc (ui_cancel) as "cancel / go back", one level at a time.
#
# Only UI states are closed: nothing already decided is undone (paid costs,
# played cards, damage...). Decision windows that can't be cancelled are
# never closed by this: a mandatory choice, an optional confirmation
# (Yes / No is a decision, not a "back") or a number to pick stay open.
#
# Windows that already react to Esc themselves (card choices, selection
# windows, confirmations, detailed popups, the options menu) keep doing so:
# for Esc this router only handles the states without their own handling.
# The right click is routed to the Cancel button of a selection window
# (when it has one) and to the OK button of a detailed popup. The card
# choices menu closes itself on any click outside it.
#
# Levels, top first:
#   1. a modal window (right click only: see above)
#   2. a detailed information popup (right click: its OK button)
#   3. a card being dragged: back where it was
#   4. an optional target selection: cancelled (Esc; the right click is
#      already handled by the targeting arrow itself)
#   5. a pile's card list (discard pile, deck...): closed
#   6. the event log: closed; then the identity's action menu: closed
#   7. an optional interrupt offered to this player: given up, as with the
#      PASS button of the portrait (its "<" button still folds the window)
#   8. the hover card closeup: closed
# Nothing happens on the board otherwise.
#
# Created by the board (Board._ready). Local to this client.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Node

func _init():
	name = "UICancelRouter"

#card whose drag was cancelled, until the left button is released
var _released_guard_card = null

func _input(event: InputEvent) -> void:
	#the release guard of a cancelled drag lasts one release: cleared after
	#the GUI handled it (the card may not be under the mouse any more)
	if event is InputEventMouseButton and !event.pressed and event.button_index == BUTTON_LEFT and _released_guard_card:
		call_deferred("_clear_release_guard", _released_guard_card)
		_released_guard_card = null
	#0. a revealed card shown big (RevealSpotlight): a left or right click
	#closes it and goes nowhere else (no interrupt given up, no card clicked)
	var spotlight = _reveal_spotlight()
	if spotlight and spotlight.take_click(event):
		get_viewport().set_input_as_handled()
		return
	var is_cancel_key = gamepadHandler.is_ui_cancel_pressed(event)
	var is_right_click = event is InputEventMouseButton and event.pressed \
			and event.button_index == BUTTON_RIGHT
	if !is_cancel_key and !is_right_click:
		return
	#the options menu handles its own input (selection windows also pause
	#the game: they are handled below)
	if _options_menu_open():
		return
	if handle_cancel(is_right_click, event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()

func _reveal_spotlight():
	if !gameData.theAnnouncer:
		return null
	var layer = gameData.theAnnouncer.get_notification_layer()
	return layer.get_node_or_null("RevealSpotlight") if layer else null

#one level is closed, top first. Returns true when something was closed
#(or the input was used to tell why it can't be). Also used by tests
func handle_cancel(is_right_click: bool, is_joypad := false) -> bool:
	#1. modal windows
	var modal = cfc.get_modal_menu()
	if modal:
		if !is_right_click:
			return false #their own Esc handling
		return _cancel_modal(modal)

	#2. a detailed information popup
	var info = _blocking_info_popup()
	if info:
		if !is_right_click:
			return false #its own Esc handling (OK)
		info._on_OKButton_pressed()
		return true

	#3. a card being dragged
	var dragged = cfc.card_drag_ongoing
	if is_instance_valid(dragged) and dragged.state == Card.CardState.DRAGGED:
		_cancel_drag(dragged)
		return true

	#4. target selection
	var targeting_card = gameData.is_targeting_ongoing()
	if is_instance_valid(targeting_card):
		if is_right_click:
			return false #the targeting arrow cancels it on the button release
		if targeting_card.targeting_arrow.is_optional:
			targeting_card.cancel_targeting()
		else:
			_tell("This target is mandatory")
		return true

	#5. pile card lists
	for pile in get_tree().get_nodes_in_group("piles"):
		#(still "open" while it fades out: only a visible one counts)
		if is_instance_valid(pile) and pile.has_node("ViewPopup") and pile.get_node("ViewPopup").visible:
			pile.get_node("ViewPopup").hide()
			return true

	#6. event log
	var layer = gameData.theAnnouncer.get_notification_layer() if gameData.theAnnouncer else null
	if layer and layer.is_log_open():
		layer.close_log()
		return true

	#the identity's action menu: closed (it is never open during an
	#interrupt: it closes itself then)
	var menu = layer.get_node_or_null("IdentityActionMenu") if layer else null
	if menu and menu.has_method("is_open") and menu.is_open():
		menu.close_by_player()
		return true

	var focus = cfc.NMAP.main if cfc.NMAP.has("main") and is_instance_valid(cfc.NMAP.main) else null

	#7. an optional interrupt / response offered to this player: given up,
	#exactly as with the PASS button of the portrait (HeroPhase.heroPhase_action:
	#same checks, game recorder entry and network call). Before the hover
	#closeup: a card shown because the mouse is over it doesn't take the
	#right click. Never for forced effects or mandatory choices (handled
	#above or not offered). The controller's cancel button is handled by
	#HeroPhase
	if !is_joypad:
		var passing_hero = _hero_phase_that_can_pass()
		if passing_hero:
			passing_hero.heroPhase_action()
			return true

	#8. hover card closeup
	if focus and focus.has_method("unfocus_all"):
		var source = focus.get("_current_focus_source")
		if source and is_instance_valid(source):
			focus.unfocus_all()
			#a card that doesn't react to set_to_idle() (e.g. in a pile)
			if focus.get("_current_focus_source") == source:
				focus.unfocus(source, true)
			return true
	return false

#the local hero whose optional interrupt is waiting for an answer, if any
func _hero_phase_that_can_pass():
	if !gameData.is_optional_interrupt_mode():
		return null
	if !gameData.phaseContainer:
		return null
	for hero_phase in gameData.phaseContainer.heroesStatus:
		if is_instance_valid(hero_phase) and hero_phase.hero_index in gameData.get_my_heroes() \
				and hero_phase.can_hero_pass():
			return hero_phase
	return null

func _options_menu_open() -> bool:
	if !cfc.NMAP.has("main") or !is_instance_valid(cfc.NMAP.main):
		return cfc.game_paused and !cfc.get_modal_menu()
	var menu = cfc.NMAP.main.get_node_or_null("OptionsMenu")
	return menu != null and menu.visible

#the cancel of a modal window, when it is a "go back"
func _cancel_modal(modal) -> bool:
	#menu of a card's abilities (attack, thwart...): it already closes
	#itself on a click outside it (right click included) when it is not
	#forced. Not handled here, or its cancel would be recorded twice
	if modal.has_method("cancel_input") and modal.get("rules") != null:
		return false
	#card selection: only when the window offers a Cancel button
	if modal is SelectionWindow:
		var cancel_button = modal.get("cancel_button")
		if cancel_button and is_instance_valid(cancel_button) and cancel_button.visible:
			modal._on_cancel_pressed()
		else:
			_tell("A choice is required")
		return true
	#Yes / No questions, numbers...: decisions, answered with their buttons
	#(the cancel does nothing; no message: the buttons are right there)
	return true

#the detailed popup currently waiting for its OK button, if any
func _blocking_info_popup():
	if !gameData.theAnnouncer:
		return null
	for announce in gameData.theAnnouncer.ongoing_announces:
		if announce.get("announce", "") != "generic_stack" or !announce.get("show_ok", false):
			continue
		var scene = announce.get("storage", {}).get("scene", null)
		if is_instance_valid(scene) and scene.has_method("_on_OKButton_pressed"):
			return scene
	return null

#back to its container, as when it is dropped there: nothing is played
func _cancel_drag(card) -> void:
	cfc.card_drag_ongoing = null
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	card.z_index = CFConst.Z_INDEX_BOARD_CARDS_NORMAL
	for attachment in card.attachments:
		attachment.z_index = CFConst.Z_INDEX_BOARD_CARDS_NORMAL
	#the left button is still down: its release must not play the card
	card.ignore_next_release = true
	_released_guard_card = card
	card.move_to(card.get_parent())

func _clear_release_guard(card) -> void:
	if is_instance_valid(card):
		card.ignore_next_release = false

#a short message (a hint next to the mouse) when the cancel is refused
func _tell(text: String) -> void:
	var layer = gameData.theAnnouncer.get_notification_layer() if gameData.theAnnouncer else null
	if layer:
		layer.hint(tr(text))
