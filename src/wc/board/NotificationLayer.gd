# Non-blocking notifications ("auto" notification style) and a local event
# log.
#
# Toasts show information only: the stack event they describe is never
# waited for (see Announcer.show_stack_announce()). Player decisions
# (optional interrupts / responses, targets, choices, costs) never use this
# layer: they keep their own windows.
#
# Everything here is local to this client: nothing is sent to the other
# players, and the log only holds what this player's screen already showed.
# The log is kept in memory for the current board (not saved).
#
# Created by the Announcer on the board the first time it is needed
# (cfc.NMAP.board), so it goes away with the board.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends CanvasLayer

const MAX_VISIBLE := 3
#longer texts are cut in the toast (the log keeps the full text)
const MAX_TOAST_CHARS := 110
const MAX_LOG := 100
#minimum time a toast stays fully visible, whatever the setting
const MIN_VISIBLE_TIME := 1.0
const FADE_TIME := 0.2
const TOAST_WIDTH := 340.0
const LOG_WIDTH := 420.0
#fraction of the screen height where the toast column ends (above the hero
#phase buttons): toasts are stacked upwards from there
const TOP_RATIO := 0.63
const BOTTOM_RATIO := 0.80

const COLOR_BG := Color("1b2238")
const COLOR_BORDER := Color("ffd23f")
const COLOR_TITLE := Color("ffd23f")
const COLOR_TEXT := Color("f4f2f0")

var _root: Control
var _toast_column: VBoxContainer
var _log_button: Button
#[Auto ON/OFF]: the notification style setting, from the board
var _auto_button: Button
var _shown_style := ""
#"Round 1 | Player Phase", from the game's round and phase step
var _phase_label: Label
var _shown_phase := ""
#the local player's phase button (end turn / pass), next to the portrait:
#the same action as a click on the portrait (HeroPhase.heroPhase_action)
var _turn_button: Button
var _turn_button_state := ""
var _log_panel: PanelContainer
var _log_list: VBoxContainer
var _log_scroll: ScrollContainer
#toasts waiting for a free slot (order kept)
var _queue := []
#[{panel, card, time_left}]
var _visible := []
var _log := []

func _init():
	name = "NotificationLayer"
	#above the board, under the options menu and pause screens (layer 10+
	#are not used by the game)
	layer = 5

func _ready():
	_root = Control.new()
	_root.name = "Root"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.anchor_right = 1.0
	_root.anchor_bottom = 1.0
	var theme = load("res://themes/darktheme/darktheme.theme")
	if theme:
		_root.theme = theme
	add_child(_root)
	#the identity's action menu, with its ability status stars shown from
	#the start (IdentityActionMenu.gd)
	if !has_node("IdentityActionMenu"):
		add_child(preload("res://src/wc/board/IdentityActionMenu.gd").new())
	#the sideways scroll of the player's field rows (FieldScroller.gd)
	if !has_node("FieldScroller"):
		add_child(preload("res://src/wc/board/FieldScroller.gd").new())
	#short combat effects (attacks, damage, healing, threat, statuses)
	if !has_node("CombatFx"):
		add_child(preload("res://src/wc/board/CombatFx.gd").new())
	#multiplayer: the field shown follows the game (FieldAutoView.gd)
	if !has_node("FieldAutoView"):
		add_child(preload("res://src/wc/board/FieldAutoView.gd").new())

	_toast_column = VBoxContainer.new()
	_toast_column.name = "Toasts"
	_toast_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_column.alignment = BoxContainer.ALIGN_END
	_toast_column.add_constant_override("separation", 6)
	_root.add_child(_toast_column)

	_log_button = Button.new()
	_log_button.name = "LogButton"
	_log_button.text = "LOG" #HUD labels: English in every language
	_log_button.focus_mode = Control.FOCUS_NONE
	_log_button.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 20))
	_log_button.connect("pressed", self, "toggle_log")
	#[Round | Phase] [LOG] [AUTO]: one row (a container), right next to the
	#board's options button: each one as wide as its content, never over
	#another whatever the texts (round 10, Villain Phase, a fallback font)
	_hud_row = HBoxContainer.new()
	_hud_row.name = "HudRow"
	_hud_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_row.add_constant_override("separation", HUD_GAP)
	_hud_row.alignment = BoxContainer.ALIGN_END
	_root.add_child(_hud_row)
	_log_button.rect_min_size = Vector2(70, 34)
	_hud_row.add_child(_log_button)

	_auto_button = Button.new()
	_auto_button.name = "AutoButton"
	_auto_button.focus_mode = Control.FOCUS_NONE
	_auto_button.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 20))
	_auto_button.connect("pressed", self, "toggle_auto")
	_auto_button.rect_min_size = Vector2(118, 34)
	_hud_row.add_child(_auto_button)
	_update_auto_button()

	_phase_label = Label.new()
	_phase_label.name = "PhaseLabel"
	_phase_label.align = Label.ALIGN_CENTER
	_phase_label.valign = Label.VALIGN_CENTER
	_phase_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase_label.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 24))
	_phase_label.add_color_override("font_color", Color("ffd23f"))
	_phase_label.add_color_override("font_color_shadow", Color(0, 0, 0, 0.8))
	_phase_label.add_constant_override("shadow_offset_x", 2)
	_phase_label.add_constant_override("shadow_offset_y", 2)
	var phase_box = StyleBoxFlat.new()
	phase_box.bg_color = Color(0.08, 0.1, 0.16, 0.72)
	phase_box.set_corner_radius_all(6)
	phase_box.content_margin_left = 12
	phase_box.content_margin_right = 12
	_phase_label.add_stylebox_override("normal", phase_box)
	_hud_row.add_child(_phase_label)
	_hud_row.move_child(_phase_label, 0)

	_turn_button = Button.new()
	_turn_button.name = "TurnButton"
	_turn_button.focus_mode = Control.FOCUS_NONE
	_turn_button.visible = false
	_turn_button.clip_text = true
	_turn_button.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 26))
	_turn_button.connect("pressed", self, "_on_turn_button_pressed")
	_root.add_child(_turn_button)

	_log_panel = PanelContainer.new()
	_log_panel.name = "LogPanel"
	_log_panel.visible = false
	_log_panel.add_stylebox_override("panel", _panel_style())
	_root.add_child(_log_panel)
	var vbox = VBoxContainer.new()
	_log_panel.add_child(vbox)
	var header = Label.new()
	header.text = tr("Event Log")
	header.add_color_override("font_color", COLOR_TITLE)
	vbox.add_child(header)
	_log_scroll = ScrollContainer.new()
	_log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_scroll.scroll_horizontal_enabled = false
	vbox.add_child(_log_scroll)
	_log_list = VBoxContainer.new()
	_log_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_scroll.add_child(_log_list)

	get_viewport().connect("size_changed", self, "_layout")
	_layout()

#placement in screen pixels: always inside the visible area, whatever the
#window size. The log button sits left of the board's options buttons
func _layout():
	var size = get_viewport().get_visible_rect().size
	var width = min(TOAST_WIDTH, size.x * 0.3)
	_toast_column.rect_size = Vector2(width, 0)
	_toast_column.rect_position = Vector2(size.x - width - 12, size.y * TOP_RATIO)
	_place_toasts()
	#[Log] [Auto ON/OFF] left of the board's options button (anchored at
	#95.2% of the width, see Board.tscn)
	_place_hud_row()
	#phase button: left of the hero portraits (bottom right, 104 px wide
	#each, see PhaseContainer), right of the hand, under the toasts
	_turn_button.rect_size = Vector2(200, 58)
	_turn_button.rect_position = Vector2(size.x * 0.925 - 200 - 16, size.y * 0.835)
	var log_width = min(LOG_WIDTH, size.x * 0.4)
	_log_panel.rect_position = Vector2(size.x - log_width - 12, size.y * 0.07)
	_log_panel.rect_size = Vector2(log_width, size.y * 0.6)
	_log_panel.rect_min_size = _log_panel.rect_size

#the column grows upwards from its bottom line, whatever the toast sizes
func _place_toasts():
	var size = get_viewport().get_visible_rect().size
	var height = _toast_column.get_combined_minimum_size().y
	_toast_column.rect_size.y = height
	_toast_column.rect_position.y = max(size.y * 0.1, size.y * BOTTOM_RATIO - height)
	#multiplayer: the heroes' portraits go up the right side (one each,
	#they are clicked to show a player's field): the toasts stay left of them
	_toast_column.rect_position.x = size.x - _toast_column.rect_size.x - 12
	var portraits_left = _portraits_left()
	if portraits_left:
		_toast_column.rect_position.x = min(_toast_column.rect_position.x, portraits_left - _toast_column.rect_size.x - 8)

#left edge of the hero portraits (multiplayer only), 0 otherwise
func _portraits_left() -> float:
	if gameData.get_team_size() < 2 or !is_instance_valid(gameData.phaseContainer):
		return 0.0
	var left = 0.0
	for hero_phase in gameData.phaseContainer.heroesStatus:
		if is_instance_valid(hero_phase) and hero_phase.is_visible_in_tree():
			var r = hero_phase.get_node("%ColorRect").get_global_rect()
			left = r.position.x if !left else min(left, r.position.x)
	return left

static func _panel_style() -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = COLOR_BG
	style.border_color = COLOR_BORDER
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	style.shadow_color = Color(0, 0, 0, 0.4)
	style.shadow_size = 4
	return style

#a toast: title (card name), BBCode text (the card's printed ability, as the
#detailed popup shows it), and the card shown when the toast is clicked
func push(title: String, bbcode: String, card = null) -> void:
	_add_to_log(title, bbcode)
	_queue.append({"title": title, "text": bbcode, "card": card})
	_show_queued()

#a short UI message (e.g. why a window can't be closed): not in the log
func hint(text: String) -> void:
	_queue.append({"title": "", "text": text, "card": null})
	_show_queued()

#an event shown another way (detailed popup): only listed in the log
func log_only(title: String, bbcode: String) -> void:
	_add_to_log(title, bbcode)

func _show_queued() -> void:
	while _queue and _visible.size() < MAX_VISIBLE:
		var entry = _queue.pop_front()
		var panel = _make_toast(entry)
		_toast_column.add_child(panel)
		panel.modulate.a = 0.0
		var tween = Tween.new()
		panel.add_child(tween)
		tween.interpolate_property(panel, "modulate:a", 0.0, 1.0, FADE_TIME)
		tween.start()
		_visible.append({"panel": panel, "card": entry["card"], "time_left": toast_duration(), "fading": false})

#the local display time setting (seconds)
static func toast_duration() -> float:
	var value = float(cfc.game_settings.get("toast_duration", 3.0))
	return max(MIN_VISIBLE_TIME, value)

func _make_toast(entry: Dictionary) -> PanelContainer:
	var panel = PanelContainer.new()
	panel.add_stylebox_override("panel", _panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.connect("gui_input", self, "_on_toast_gui_input", [panel])
	var vbox = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vbox)
	if entry["title"]:
		var title = Label.new()
		title.text = entry["title"]
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.add_color_override("font_color", COLOR_TITLE)
		title.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 22))
		vbox.add_child(title)
	var text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content_height = true
	text.scroll_active = false
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.rect_min_size = Vector2(TOAST_WIDTH - 24, 0)
	text.add_color_override("default_color", COLOR_TEXT)
	text.bbcode_text = entry["text"]
	if text.get_total_character_count() > MAX_TOAST_CHARS:
		text.visible_characters = MAX_TOAST_CHARS
		text.append_bbcode("…")
	vbox.add_child(text)
	return panel

const _SETUP_STEPS := ["GAME_NOT_STARTED", "MULLIGAN_DONE", "IDENTITY_SETUP", "GAME_READY", "SYSTEMS_CHECK"]
#translation key of the phase shown for a phase step (PhaseContainer.StepStrings)
static func phase_name(step_string: String) -> String:
	if step_string == "PLAYER_MULLIGAN":
		return "Mulligan"
	if step_string in _SETUP_STEPS:
		return "Setup"
	if step_string == "ROUND_END":
		return "End of Round"
	if step_string.begins_with("PLAYER_"):
		return "Player Phase"
	if step_string.begins_with("VILLAIN_"):
		return "Villain Phase"
	return ""

const HUD_GAP := 10
var _hud_row: HBoxContainer
#the row ends left of the board's options button (anchored at 95.2% of the
#width, see Board.tscn), whatever the row's width
func _place_hud_row() -> void:
	if !_hud_row:
		return
	var size = get_viewport().get_visible_rect().size
	var options_left = size.x * 0.952
	var row_size = _hud_row.get_combined_minimum_size()
	_hud_row.rect_size = row_size
	_hud_row.rect_position = Vector2(options_left - 12 - row_size.x, size.y * 0.012)

func _update_phase_label() -> void:
	var phase_container = gameData.phaseContainer
	if !is_instance_valid(phase_container):
		_phase_label.text = ""
		return
	var step = phase_container.current_step
	var step_string = phase_container.StepStrings[step] if step < phase_container.StepStrings.size() else ""
	var phase = phase_name(step_string)
	var text = "ROUND %d" % gameData.current_round
	if phase:
		text += "  |  " + phase.to_upper()
	if text != _shown_phase:
		_shown_phase = text
		_phase_label.text = text
		#(the row places it: as wide as its text, left of [LOG])
		_phase_label.rect_min_size = Vector2(0, 34)

#the hero phase button of the local player's current hero, or null
func _local_hero_phase():
	var phase_container = gameData.phaseContainer
	if !is_instance_valid(phase_container):
		return null
	var hero_id = gameData.get_current_local_hero_id()
	if !gameData.can_i_play_this_hero(hero_id):
		return null
	for hero_phase in phase_container.heroesStatus:
		if is_instance_valid(hero_phase) and hero_phase.hero_index == hero_id:
			return hero_phase
	return null

#short HUD labels: English in every language (Bangers font), like LOG,
#AUTO ON / OFF and ROUND 1 | PLAYER PHASE
const HUD_BUTTON_TEXTS := {
	"End Turn": "END TURN",
	"Pass": "PASS",
	"Waiting": "WAITING",
	"Waiting for the other players": "WAITING FOR PLAYERS",
}

#states shown by the button: [text key, enabled, style]
func _turn_button_target() -> Array:
	var hero_phase = _local_hero_phase()
	if !hero_phase:
		return []
	#END TURN only: enabled in this player's turn when it can be ended. An
	#interrupt / response is given up with a right click or Esc (or the
	#portrait), never with this button
	var step = gameData.phaseContainer.current_step
	if step != CFConst.PHASE_STEP.PLAYER_TURN:
		return []
	var can_end = hero_phase.current_state != HeroPhase.State.FINISHED \
			and !hero_phase.can_hero_pass() and hero_phase.can_hero_phase_action()
	return ["End Turn", can_end, "end"]

#left of the leftmost hero portrait (several in multiplayer), level with it
func _place_turn_button() -> void:
	var phase_container = gameData.phaseContainer
	if !is_instance_valid(phase_container):
		return
	var left = INF
	var center_y = 0.0
	for hero_phase in phase_container.heroesStatus:
		if is_instance_valid(hero_phase) and hero_phase.is_visible_in_tree():
			var r = hero_phase.get_node("%ColorRect").get_global_rect()
			if r.position.x < left:
				left = r.position.x
				center_y = r.position.y + r.size.y / 2
	if left == INF:
		return
	var pos = Vector2(left - 16 - _turn_button.rect_size.x, center_y - _turn_button.rect_size.y / 2)
	if pos != _turn_button.rect_position:
		_turn_button.rect_position = pos

func _update_turn_button() -> void:
	_place_turn_button()
	var target = _turn_button_target()
	var state = str(target)
	if state == _turn_button_state:
		return
	_turn_button_state = state
	if !target:
		_turn_button.visible = false
		return
	_turn_button.visible = true
	_turn_button.text = HUD_BUTTON_TEXTS.get(target[0], target[0].to_upper())
	#fixed size (a longer text doesn't widen it)
	_turn_button.rect_size = Vector2(200, 58)
	_turn_button.disabled = !target[1]
	var colors = {
		"end": [Color("d32f2f"), Color("ffd23f"), Color("ffffff")],
		"pass": [Color("ffd23f"), Color("fff3b0"), Color("1b2238")],
		"off": [Color("3a3f4b"), Color("6b7280"), Color("c0c4cc")],
	}[target[2] if target[1] else "off"]
	var box = StyleBoxFlat.new()
	box.bg_color = colors[0]
	box.border_color = colors[1]
	box.set_border_width_all(3)
	box.set_corner_radius_all(8)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 4
	var hover = box.duplicate()
	hover.bg_color = colors[0].lightened(0.15)
	for style_state in ["normal", "focus", "disabled"]:
		_turn_button.add_stylebox_override(style_state, box)
	_turn_button.add_stylebox_override("hover", hover)
	_turn_button.add_stylebox_override("pressed", hover)
	for color_name in ["font_color", "font_color_hover", "font_color_pressed", "font_color_disabled"]:
		_turn_button.add_color_override(color_name, colors[2])

#same as a click on the portrait: HeroPhase checks again that this player
#may act, and sends the change to the other players as before
func _on_turn_button_pressed() -> void:
	var hero_phase = _local_hero_phase()
	if hero_phase:
		hero_phase.heroPhase_action()
	_turn_button_state = ""

#this client's notification style, switched from the board: saved at once
#(cfc.set_setting, settings.json), never sent to the other players. The
#options menu reads the same setting
func toggle_auto() -> void:
	var auto = cfc.game_settings.get("announce_style", "detailed") == "auto"
	cfc.set_setting("announce_style", "detailed" if auto else "auto")
	_update_auto_button()

func _update_auto_button() -> void:
	var style = str(cfc.game_settings.get("announce_style", "detailed"))
	if style == _shown_style:
		return
	_shown_style = style
	var on = style == "auto"
	_auto_button.text = "AUTO ON" if on else "AUTO OFF"
	_auto_button.hint_tooltip = tr("Automatic (toasts, no OK)") if on else tr("Detailed (popups with OK)")
	var box = StyleBoxFlat.new()
	box.set_corner_radius_all(5)
	box.set_border_width_all(2)
	box.content_margin_left = 6
	box.content_margin_right = 6
	if on:
		box.bg_color = Color("ffd23f")
		box.border_color = Color("fff3b0")
	else:
		box.bg_color = Color("3a3f4b")
		box.border_color = Color("8a8f99")
	var text_color = Color("1b2238") if on else Color("d0d3d8")
	for state in ["normal", "hover", "pressed", "focus"]:
		_auto_button.add_stylebox_override(state, box)
	for color_name in ["font_color", "font_color_hover", "font_color_pressed"]:
		_auto_button.add_color_override(color_name, text_color)

func _process(delta: float) -> void:
	#same state as the options menu (changed there, or from another place)
	if _auto_button:
		_update_auto_button()
	if _phase_label:
		_update_phase_label()
		_place_hud_row()
	if _turn_button:
		_update_turn_button()
	#hidden with the board (e.g. while the options menu is shown)
	var board = get_parent()
	if _root and board is CanvasItem:
		_root.visible = board.visible
	if _toast_column:
		_place_toasts()
	var done = []
	for toast in _visible:
		#a toast under the mouse stays (the player is reading it)
		var panel: Control = toast["panel"]
		if !is_instance_valid(panel):
			done.append(toast)
			continue
		if panel.get_global_rect().has_point(panel.get_global_mouse_position()):
			continue
		toast["time_left"] -= delta
		if toast["time_left"] <= 0 and !toast["fading"]:
			toast["fading"] = true
			var tween = Tween.new()
			panel.add_child(tween)
			tween.interpolate_property(panel, "modulate:a", panel.modulate.a, 0.0, FADE_TIME)
			tween.start()
			tween.connect("tween_all_completed", self, "_remove_toast", [toast])
	for toast in done:
		_visible.erase(toast)
	if done:
		_show_queued()

func _remove_toast(toast) -> void:
	_visible.erase(toast)
	var panel = toast["panel"]
	if is_instance_valid(panel):
		panel.queue_free()
	_show_queued()

func _on_toast_gui_input(event: InputEvent, panel) -> void:
	if !(event is InputEventMouseButton) or !event.pressed or event.button_index != BUTTON_LEFT:
		return
	for toast in _visible:
		if toast["panel"] == panel:
			var card = toast["card"]
			if is_instance_valid(card) and cfc.NMAP.has("main") and cfc.NMAP.main.has_method("focus_card"):
				cfc.NMAP.main.focus_card(card)
	get_viewport().set_input_as_handled()

#
# log
#
func _add_to_log(title: String, bbcode: String) -> void:
	var entry = "[color=#ffd23f]" + title + "[/color]  " + bbcode if title else bbcode
	_log.append(entry)
	while _log.size() > MAX_LOG:
		_log.pop_front()
	if _log_panel and _log_panel.visible:
		_refresh_log()

#entries the log holds (oldest first): for tests
func get_log() -> Array:
	return _log.duplicate()

func _refresh_log() -> void:
	for child in _log_list.get_children():
		child.queue_free()
	for entry in _log:
		var text = RichTextLabel.new()
		text.bbcode_enabled = true
		text.fit_content_height = true
		text.scroll_active = false
		text.rect_min_size = Vector2(LOG_WIDTH - 40, 0)
		text.add_color_override("default_color", COLOR_TEXT)
		text.bbcode_text = entry
		_log_list.add_child(text)
	#newest at the bottom, scrolled into view
	yield(get_tree(), "idle_frame")
	if is_instance_valid(_log_scroll):
		_log_scroll.scroll_vertical = int(_log_scroll.get_v_scrollbar().max_value)

func toggle_log() -> void:
	_log_panel.visible = !_log_panel.visible
	if _log_panel.visible:
		_refresh_log()

func is_log_open() -> bool:
	return _log_panel != null and _log_panel.visible

func close_log() -> void:
	if _log_panel:
		_log_panel.visible = false

#a click outside the open log closes it (the click still reaches the board:
#the log is not a decision window)
func _input(event: InputEvent) -> void:
	if !is_log_open():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT:
		var pos = event.position
		if !_log_panel.get_global_rect().has_point(pos) and !_log_button.get_global_rect().has_point(pos) \
				and !_auto_button.get_global_rect().has_point(pos):
			close_log()
