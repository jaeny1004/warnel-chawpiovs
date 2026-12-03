# Vertical action menu of the player's identity: shown while the mouse is
# over the identity (in the player's own turn), next to it, one icon button
# each: Thwart / Attack (hero), Recover (alter-ego), the identity's own
# abilities (IdentityAbilities.gd), then Change Form. The name of an action
# (and its state) shows when the mouse is over its button.
#
# Hover: the menu opens when the mouse comes over the identity and stays
# open while the mouse is over the identity, the menu or the gap between
# them (one shared area, see _in_hover_area); it closes CLOSE_DELAY seconds
# after the mouse left that area, so crossing the gap never closes it. A
# click on the identity opens it too (and never closes it). After an action
# is picked, or the menu closed by the player (click elsewhere, right click,
# Esc), it opens again only once the mouse has left the identity.
#
# Own abilities: an action ability is a button like the others; a resource
# ability is shown (gold: still available, grey: used up) but isn't a
# button: it is used when a cost is paid, in the game's payment window, as
# before. A use limit with more than one use left shows a small count.
# Nothing of the menu is shown while it is closed.
#
# Nothing new is decided here:
# - the actions offered are the identity's "manual" options (the ones the
#   game's choice window lists), and an action is enabled when the game's
#   own cost check accepts it (get_state_scripts_dict: the dry run the
#   game makes before showing that window). Interrupts, responses,
#   resources and forced abilities are other triggers: never listed.
# - a button runs the card exactly as the former click did
#   (attempt_to_play: same checks, game recorder, network), then picks its
#   option in the game's choice window (as a click on it would: the window
#   isn't shown). Targets are then chosen with the game's targeting arrow;
#   only its valid targets (the game's filters) can be picked, and they
#   are tinted (red: attack, blue: thwart). Cancelling the target cancels
#   the action, as before.
#
# Closed when the mouse leaves (see above), by a click elsewhere, right
# click / Esc (UICancelRouter, after the windows, the targeting and the
# log), and on its own when the actions can't be used any more (end of the
# turn, an interrupt or a window opening, a card dragged...). Local display
# only (no network).
#
# Created with the board's NotificationLayer (and on first use).
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Control

const BUTTON_SIZE := Vector2(66, 54)
const GAP := 10.0
const REFRESH_TIME := 0.3
#an action picked here: its option is picked in the game's choice window
#when it opens (at once, or a bit later when the game defers the decision)
const CHOICE_WAIT := 1.5
const ATTACK_COLOR := Color(1.0, 0.3, 0.3)
const THWART_COLOR := Color(0.35, 0.65, 1.0)
const Abilities = preload("res://src/wc/board/IdentityAbilities.gd")
const GOLD := Color("ffd23f")
#seconds the mouse can be out of the identity / menu area before it closes
const CLOSE_DELAY := 0.35
const BASIC_ACTIONS := {
	"attack": {"icon": "res://assets/icons/attack.png", "text": "ATK", "name": "Attack"},
	"thwart": {"icon": "res://assets/icons/thwart.png", "text": "THW", "name": "thwart"},
	"recover": {"icon": "res://assets/icons/recover.png", "text": "REC", "name": "recover"},
}

var card = null
var _open := false
var _panel: PanelContainer
#when the mouse left the hover area (0: inside)
var _left_at := 0
#no opening on hover until the mouse has left the identity (after an action
#was picked or the menu was closed by the player)
var _hover_blocked := false
var _box: VBoxContainer
var _name_label: Label
var _keys := []
var _refresh_at := 0
var _pending_key := ""
var _pending_until := 0
#targeting started from the menu: its valid targets are tinted
var _target_color = null
var _target_owner = null
var _tinted := []
#no targeting started by then: nothing to tint
var _target_deadline := 0

func _init():
	name = "IdentityActionMenu"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.visible = false
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.16, 0.93)
	style.border_color = Color("ffd23f")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	_panel.add_stylebox_override("panel", style)
	add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_constant_override("separation", 6)
	_panel.add_child(_box)
	_name_label = Label.new()
	_name_label.visible = false
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label_style = StyleBoxFlat.new()
	label_style.bg_color = Color(0.07, 0.09, 0.16, 0.95)
	label_style.border_color = Color("ffd23f")
	label_style.set_border_width_all(1)
	label_style.set_corner_radius_all(4)
	label_style.content_margin_left = 8
	label_style.content_margin_right = 8
	_name_label.add_stylebox_override("normal", label_style)
	_name_label.add_color_override("font_color", Color("ffd23f"))
	add_child(_name_label)

func _ready():
	var font = cfc.get_font("res://fonts/Bangers-Regular.ttf", 22)
	_name_label.add_font_override("font", font)
	# warning-ignore:return_value_discarded
	scripting_bus.connect("initiated_targeting", self, "_on_initiated_targeting")

#
# when the menu is used
#
#the menu is used for this card (hover, or a left click instead of the
#former choice window): the local player's identity, on the board, in this
#player's turn, with nothing else going on
static func wanted_for(a_card) -> bool:
	if !is_instance_valid(a_card) or !a_card.has_method("get_controller_hero_id"):
		return false
	if !(a_card.get_property("type_code", "") in ["hero", "alter_ego"]) or a_card.get_state_exec() != "board":
		return false
	var hero_id = a_card.get_controller_hero_id()
	if !(hero_id in gameData.get_my_heroes()):
		return false
	var phases = gameData.phaseContainer
	if !is_instance_valid(phases) or phases.current_step != CFConst.PHASE_STEP.PLAYER_TURN:
		return false
	if hero_id < 1 or hero_id > phases.heroesStatus.size():
		return false
	if phases.heroesStatus[hero_id - 1].current_state == HeroPhase.State.FINISHED:
		return false
	if gameData.is_interrupt_mode() or gameData.is_targeting_ongoing() or cfc.get_modal_menu():
		return false
	if cfc.game_paused or gameData.get_sequence_scripts():
		return false
	if is_instance_valid(cfc.card_drag_ongoing):
		return false
	return true

func is_open() -> bool:
	return _open and is_instance_valid(card)

#a click on the identity: the menu opens (or stays open)
func show_for(a_card) -> void:
	_hover_blocked = false
	if !(is_open() and card == a_card):
		open_for(a_card)

func open_for(a_card) -> void:
	card = a_card
	_open = true
	_left_at = 0
	_rebuild()
	_panel.visible = true
	_place()

func close() -> void:
	_open = false
	_panel.visible = false
	_name_label.visible = false
	card = null

#closed by the player (an action picked, a click elsewhere, right click /
#Esc): not opened again by the hover before the mouse leaves the identity
func close_by_player() -> void:
	close()
	_hover_blocked = true

#
# content
#
#the menu's entries, in order: basic actions, own action abilities, own
#resource abilities, change form. {key, kind, clickable, active, name,
#uses_left}. clickable: the game's own cost check accepts it now (the dry
#run the game makes before its choice window); active: shown as available
func _entries() -> Array:
	var basics = []
	var actions = []
	var forms = []
	var details = {"trigger_type": "manual"}
	var all_scripts = card.retrieve_filtered_scripts(card, "manual", details)
	var options = card.retrieve_current_state_scripts(all_scripts)["state_scripts"] if all_scripts else {}
	if typeof(options) == TYPE_DICTIONARY:
		var checked = card.get_state_scripts_dict(card.retrieve_filtered_scripts(card, "manual", details), card, details)
		var usable = checked["state_scripts"]
		var action_keys = []
		for key in options.keys():
			if !(key in ["_rules", "macro_name"]) and !Abilities.is_basic_key(key):
				action_keys.append(key)
		for key in options.keys():
			if key in ["_rules", "macro_name"]:
				continue
			var enabled = false
			if typeof(usable) == TYPE_DICTIONARY:
				enabled = usable.has(key)
			elif usable:
				enabled = checked.get("action_name", "") == key
			var entry = {"key": key, "clickable": enabled, "active": enabled, "uses_left": -1, "name": _action_name(key)}
			if key in Abilities.BASIC_KEYS:
				entry["kind"] = "basic"
				basics.append(entry)
			elif key.to_lower().begins_with("change form"):
				entry["kind"] = "form"
				forms.append(entry)
			else:
				entry["kind"] = "action"
				var info = Abilities.action_ability(card, key, options[key])
				#(several action abilities: told apart by their option name)
				entry["name"] = info["name"] if action_keys.size() == 1 else _action_name(key)
				entry["uses_left"] = info["uses_left"]
				actions.append(entry)
	#basic actions in the order thwart, attack, recover
	var ordered_basics = []
	for key in ["thwart", "attack", "recover"]:
		for entry in basics:
			if entry["key"] == key:
				ordered_basics.append(entry)
	var resources = []
	for ability in Abilities.resource_abilities(card):
		resources.append({"key": "resource:" + ability["key"], "kind": "resource", "clickable": false,
				"active": ability["uses_left"] != 0, "name": ability["name"], "uses_left": ability["uses_left"]})
	return ordered_basics + actions + resources + forms

func _rebuild() -> void:
	if !is_instance_valid(card):
		return
	var entries = _entries()
	_keys = []
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	for entry in entries:
		_keys.append(entry["key"])
		_box.add_child(_make_button(entry))
	_refresh_at = OS.get_ticks_msec() + int(REFRESH_TIME * 1000)
	_panel.rect_size = Vector2()

func _refresh() -> void:
	var entries = _entries()
	var keys = []
	for entry in entries:
		keys.append(entry["key"])
	if keys != _keys:
		_rebuild()
		return
	var i = 0
	for button in _box.get_children():
		_apply_entry(button, entries[i])
		i += 1
	_refresh_at = OS.get_ticks_msec() + int(REFRESH_TIME * 1000)

func _action_name(key: String) -> String:
	if BASIC_ACTIONS.has(key):
		return tr(BASIC_ACTIONS[key]["name"])
	return tr(key)

func _make_button(entry: Dictionary) -> Button:
	var key = entry["key"]
	var button = Button.new()
	button.set_meta("key", key)
	button.set_meta("kind", entry["kind"])
	button.rect_min_size = BUTTON_SIZE
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style = StyleBoxFlat.new()
		style.set_corner_radius_all(6)
		style.set_border_width_all(2)
		style.bg_color = Color(0.13, 0.17, 0.29) if state != "hover" else Color(0.2, 0.26, 0.42)
		style.border_color = GOLD if state == "hover" else Color(0.35, 0.42, 0.6)
		button.add_stylebox_override(state, style)
	var info = BASIC_ACTIONS.get(key, {})
	if info:
		var icon = TextureRect.new()
		icon.texture = load(info["icon"])
		icon.expand = true
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.rect_position = Vector2(4, 4)
		icon.rect_size = BUTTON_SIZE - Vector2(8, 8)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon)
		var text = Label.new()
		text.text = info["text"]
		text.align = Label.ALIGN_CENTER
		text.valign = Label.VALIGN_CENTER
		text.rect_size = BUTTON_SIZE
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var font = cfc.get_font("res://fonts/Bangers-Regular.ttf", 22).duplicate()
		font.outline_size = 2
		font.outline_color = Color(0, 0, 0)
		text.add_font_override("font", font)
		button.add_child(text)
	else:
		var shape = _ShapeIcon.new()
		shape.name = "Shape"
		shape.shape = "change_form" if entry["kind"] == "form" else ("resource" if entry["kind"] == "resource" else "ability")
		shape.rect_size = BUTTON_SIZE
		shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(shape)
	#uses left (only when more than one)
	var badge = Label.new()
	badge.name = "Badge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.align = Label.ALIGN_CENTER
	badge.rect_position = Vector2(BUTTON_SIZE.x - 22, 2)
	badge.rect_size = Vector2(20, 18)
	var badge_style = StyleBoxFlat.new()
	badge_style.bg_color = Color(0.07, 0.09, 0.16, 0.95)
	badge_style.border_color = GOLD
	badge_style.set_border_width_all(1)
	badge_style.set_corner_radius_all(9)
	badge.add_stylebox_override("normal", badge_style)
	badge.add_color_override("font_color", GOLD)
	button.add_child(badge)
	# warning-ignore:return_value_discarded
	button.connect("pressed", self, "_on_button_pressed", [key])
	# warning-ignore:return_value_discarded
	button.connect("mouse_entered", self, "_show_name", [button])
	# warning-ignore:return_value_discarded
	button.connect("mouse_exited", self, "_hide_name", [button])
	_apply_entry(button, entry)
	return button

#state of a button: clickable or not, shown as available or not (a
#resource ability still available is gold but not clickable here)
func _apply_entry(button: Button, entry: Dictionary) -> void:
	button.set_meta("entry", entry)
	button.disabled = !entry["clickable"]
	button.modulate = Color(1, 1, 1, 1) if entry["active"] else Color(0.55, 0.55, 0.6, 0.55)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if entry["clickable"] else Control.CURSOR_ARROW
	button.hint_tooltip = _entry_text(entry)
	var shape = button.get_node_or_null("Shape")
	if shape:
		shape.active = entry["active"]
		shape.update()
	var badge = button.get_node("Badge")
	badge.visible = entry["uses_left"] > 1
	badge.text = str(entry["uses_left"])

#name and state shown on hover
func _entry_text(entry: Dictionary) -> String:
	var text = entry["name"]
	if entry["kind"] == "resource":
		text += " (" + tr("Resource") + ")"
		if entry["active"]:
			text += " - " + tr("Available: use it when paying a cost")
		else:
			text += " - " + tr("No uses left")
	elif entry["kind"] == "action" and entry["uses_left"] == 0:
		text += " - " + tr("No uses left")
	if entry["uses_left"] > 1:
		text += " (" + tr("Uses left: %d") % entry["uses_left"] + ")"
	return text

func _show_name(button: Button) -> void:
	_name_label.text = button.hint_tooltip
	var y = _panel.rect_position.y + button.rect_position.y + 6
	_show_label_beside(_panel.get_global_rect(), y, button.rect_size.y)

#the name label next to a rect (left of it when the menu is left of the
#card, else right of it), above the rect when it doesn't fit on the screen
func _show_label_beside(rect: Rect2, y: float, row_height: float) -> void:
	_name_label.visible = true
	_name_label.rect_size = Vector2()
	var size = _name_label.get_combined_minimum_size()
	var view = get_viewport().get_visible_rect().size
	var on_left = rect.position.x + rect.size.x / 2 < _card_rect_for_label().position.x
	var x = rect.position.x - size.x - 6 if on_left else rect.end.x + 6
	var ly = y + (row_height - size.y) / 2
	if x < 4 or x + size.x > view.x - 4:
		x = clamp(rect.position.x, 4, view.x - size.x - 4)
		ly = rect.position.y - size.y - 4
	_name_label.rect_position = Vector2(x, ly)

func _card_rect_for_label() -> Rect2:
	return _card_rect()

func _hide_name(_button) -> void:
	_name_label.visible = false

#
# placement: left of the identity, centered on it; on its right (past its
# token column) when there is no room on the left
#
func _card_rect(a_card = null) -> Rect2:
	if a_card == null:
		a_card = card
	if !is_instance_valid(a_card):
		return Rect2()
	var control = a_card.get_node("Control")
	var t = control.get_global_transform_with_canvas()
	return Rect2(t.origin, t.basis_xform(control.rect_size)).abs()

func _place() -> void:
	var r = _card_rect()
	var size = _panel.get_combined_minimum_size()
	var view = get_viewport().get_visible_rect().size
	var x = r.position.x - GAP - size.x
	if x < 8:
		x = r.end.x + 50
	var y = clamp(r.position.y + r.size.y / 2 - size.y / 2, 60, view.y - size.y - 10)
	_panel.rect_position = Vector2(x, y)

func get_menu_rect() -> Rect2:
	return Rect2(_panel.rect_position, _panel.rect_size)

#the area that keeps the menu open: the identity, the menu, and the gap
#between them (as tall as the menu: a slanted move doesn't leave it)
func _in_hover_area(p: Vector2) -> bool:
	var r = _card_rect()
	if r.has_point(p):
		return true
	if !_open:
		return false
	var m = get_menu_rect()
	if m.has_point(p):
		return true
	var left = min(m.end.x, r.end.x)
	var right = max(m.position.x, r.position.x)
	var top = min(m.position.y, r.position.y)
	var bottom = max(m.end.y, r.end.y)
	return Rect2(left, top, right - left, bottom - top).has_point(p)

#
# running an action
#
func _on_button_pressed(key: String) -> void:
	if key.begins_with("resource:"):
		return
	var a_card = card
	close_by_player()
	if !is_instance_valid(a_card):
		return
	_pending_key = key
	_pending_until = OS.get_ticks_msec() + int(CHOICE_WAIT * 1000)
	_target_owner = a_card
	_target_color = ATTACK_COLOR if key == "attack" else (THWART_COLOR if key == "thwart" else null)
	_target_deadline = OS.get_ticks_msec() + int(CHOICE_WAIT * 1000)
	#exactly what a click on the identity did
	var _result = a_card.attempt_to_play(true)
	_pick_pending_choice()

#the game's choice window for the identity: the option picked here
func _pick_pending_choice() -> void:
	if !_pending_key:
		return
	if OS.get_ticks_msec() > _pending_until:
		_pending_key = ""
		return
	var window = cfc.get_modal_menu()
	if window and window.has_method("force_select_by_title") and window.get("text_to_id") is Dictionary \
			and window.text_to_id.has(_pending_key.to_lower()):
		var key = _pending_key
		_pending_key = ""
		window.force_select_by_title(key)

func _on_initiated_targeting(owner_object) -> void:
	if owner_object != _target_owner or _target_color == null:
		return
	_clear_tints()

func _tint_targets() -> void:
	if !is_instance_valid(_target_owner) or _target_color == null:
		return
	var arrow = _target_owner.targeting_arrow
	if !is_instance_valid(arrow) or !arrow.is_targeting:
		if _tinted or OS.get_ticks_msec() > _target_deadline:
			_clear_tints()
			_target_color = null
		return
	for target in arrow.valid_targets:
		if !is_instance_valid(target) or !("highlight" in target) or target in arrow._potential_targets:
			continue
		target.highlight.set_target_highlight(_target_color)
		if !(target in _tinted):
			_tinted.append(target)

func _clear_tints() -> void:
	for target in _tinted:
		if is_instance_valid(target) and "highlight" in target:
			target.highlight.set_highlight(false)
	_tinted = []

func _process(_delta):
	_pick_pending_choice()
	_tint_targets()
	_follow_mouse()
	if !_open:
		return
	if !wanted_for(card):
		close()
		return
	if OS.get_ticks_msec() > _refresh_at:
		_refresh()
	_place()

#hover: open over the local identity, close a moment after leaving the
#identity / menu area
func _follow_mouse() -> void:
	var identity = _local_identity()
	var p = get_global_mouse_position()
	if !_open:
		var over = identity != null and _card_rect(identity).has_point(p)
		if !over:
			_hover_blocked = false
		elif !_hover_blocked and !Input.is_mouse_button_pressed(BUTTON_LEFT) and wanted_for(identity):
			open_for(identity)
		return
	if _in_hover_area(p):
		_left_at = 0
	elif !_left_at:
		_left_at = OS.get_ticks_msec()
	elif OS.get_ticks_msec() - _left_at > int(CLOSE_DELAY * 1000):
		close()

func _local_identity():
	if !gameData.has_method("get_current_local_hero_id"):
		return null
	var identity = gameData.get_identity_card(gameData.get_current_local_hero_id())
	if !is_instance_valid(identity) or identity.get_state_exec() != "board":
		return null
	return identity

#a click elsewhere closes the menu (the click still does what it does)
func _input(event):
	if !_open or !(event is InputEventMouseButton) or !event.pressed or event.button_index != BUTTON_LEFT:
		return
	var p = get_global_mouse_position()
	if get_menu_rect().has_point(p) or _card_rect().has_point(p):
		return
	close_by_player()

#change form (two arrows turning), action ability (a star) and resource
#ability (a star in a ring): drawn icons
class _ShapeIcon extends Control:
	var shape := ""
	var active := true
	var small := false
	func _draw():
		var c = rect_size / 2
		var gold = Color("ffd23f")
		var dark = Color(0, 0, 0, 0.85)
		match shape:
			"change_form":
				var r = 15.0
				for half in [0, 1]:
					var start = PI * half + 0.35
					var points = PoolVector2Array()
					for i in 13:
						var a = start + i * (PI - 0.7) / 12.0
						points.append(c + Vector2(cos(a), sin(a)) * r)
					draw_polyline(points, dark, 7.0, true)
					draw_polyline(points, gold, 4.0, true)
					var end = points[points.size() - 1]
					var a_end = start + PI - 0.7
					var tangent = Vector2(-sin(a_end), cos(a_end))
					var normal = Vector2(cos(a_end), sin(a_end))
					var head = PoolVector2Array([end + tangent * 8, end + normal * 6, end - normal * 6])
					draw_colored_polygon(head, gold)
			"ability", "resource":
				var star_color = Color("ffd23f") if active else Color(0.6, 0.62, 0.68)
				var r_out = 17.0 if !small else 10.0
				if shape == "resource":
					draw_circle(c, r_out + (6.0 if !small else 4.0), Color(0.07, 0.09, 0.16, 0.95))
					draw_arc(c, r_out + (6.0 if !small else 4.0), 0, TAU, 32, star_color, 2.0, true)
				var points = PoolVector2Array()
				for i in 10:
					var rr = r_out if i % 2 == 0 else r_out * 0.44
					var a = -PI / 2 + i * PI / 5
					points.append(c + Vector2(cos(a), sin(a)) * rr)
				draw_colored_polygon(points, star_color)
				points.append(points[0])
				draw_polyline(points, dark, 2.0, true)
