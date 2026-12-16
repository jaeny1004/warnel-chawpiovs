# The board's local overlay: the event log, the HUD row ([ROUND | PHASE]
# [LOG] [AUTO]), the phase button, and the comic effects (banners, combat
# effects, card moves...).
#
# No action toasts (UI 3-11, DESIGN_SYSTEM.md): what the cards and the
# villain did ("Rhino - commit scheme"...) is written to the log only (the
# LOG button), never shown in a box on the screen. The only short message
# shown is a hint: why a cancel was refused (a mandatory target, a required
# choice), next to the mouse, for a moment. Player decisions (optional
# interrupts / responses, targets, choices, costs) keep their own windows.
#
# Everything here is local to this client: nothing is sent to the other
# players, and the log only holds what this player's screen already showed.
# The log is kept in memory for the current board (not saved).
#
# Created by the Announcer on the board the first time it is needed
# (cfc.NMAP.board), so it goes away with the board.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends CanvasLayer

const MAX_LOG := 100
const LOG_WIDTH := 420.0
#a hint: shown this long (seconds), then fades out; its width at most
const HINT_TIME := 1.8
const FADE_TIME := 0.2
const HINT_WIDTH := 360.0

const _COMIC = preload("res://src/wc/ComicTheme.gd")
const UI44 = preload("res://src/wc/ui/UI44.gd")
const COLOR_BG := Color("1b2238")
const COLOR_BORDER := Color("ffd23f")
const COLOR_TITLE := Color("ffd23f")
const COLOR_TEXT := Color("f4f2f0")

var _root: Control
#the hint shown (null: none), its time left
var _hint: PanelContainer
var _hint_time := 0.0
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
	#the in-game look (darktheme's fonts, comic boxes: ComicTheme)
	_root.theme = _COMIC.get_theme()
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
	#a chance to interrupt / respond: a "!" on the cards that can (AbilityAlert.gd)
	if !has_node("AbilityAlert"):
		add_child(preload("res://src/wc/board/AbilityAlert.gd").new())
	#Guard / Crisis frames, locked targets (RuleFrames.gd)
	if !has_node("RuleFrames"):
		add_child(preload("res://src/wc/board/RuleFrames.gd").new())
	#cards moving between decks, discard piles and hands (CardMoveFx.gd)
	if !has_node("CardMoveFx"):
		add_child(preload("res://src/wc/board/CardMoveFx.gd").new())
	#the villain's attack / scheme banner (VillainBanner.gd)
	if !has_node("VillainBanner"):
		add_child(preload("res://src/wc/board/VillainBanner.gd").new())
	#ROUND N / PLAYER PHASE, VILLAIN PHASE (PhaseBanner.gd)
	if !has_node("PhaseBanner"):
		add_child(preload("res://src/wc/board/PhaseBanner.gd").new())
	#multiplayer: the field shown follows the game (FieldAutoView.gd)
	if !has_node("FieldAutoView"):
		add_child(preload("res://src/wc/board/FieldAutoView.gd").new())

	_log_button = Button.new()
	_log_button.name = "LogButton"
	#UI 4-4: the HUD in the menu style and translated (round, phase, log,
	#auto, settings, end turn); the printed card abbreviations stay
	_log_button.text = UI44.t("UI44_HUD_LOG", "LOG")
	_log_button.focus_mode = Control.FOCUS_NONE
	UI44.style_button(_log_button, "normal", 22, 44)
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
	_log_button.rect_min_size = Vector2(96, 44)
	_hud_row.add_child(_log_button)

	_auto_button = Button.new()
	_auto_button.name = "AutoButton"
	_auto_button.focus_mode = Control.FOCUS_NONE
	_auto_button.connect("pressed", self, "toggle_auto")
	_auto_button.rect_min_size = Vector2(130, 44)
	_hud_row.add_child(_auto_button)
	_update_auto_button()
	#[Settings]: the board's options menu (the same as its gear button,
	#which is hidden: this button takes its place)
	_settings_button = Button.new()
	_settings_button.name = "SettingsButton"
	_settings_button.focus_mode = Control.FOCUS_NONE
	_settings_button.text = UI44.t("UI44_HUD_SETTINGS", "Settings")
	_settings_button.rect_min_size = Vector2(96, 44)
	UI44.style_button(_settings_button, "normal", 22, 44)
	_settings_button.connect("pressed", self, "_on_settings_pressed")
	_hud_row.add_child(_settings_button)
	_hide_board_gear()

	_phase_label = Label.new()
	_phase_label.name = "PhaseLabel"
	_phase_label.align = Label.ALIGN_CENTER
	_phase_label.valign = Label.VALIGN_CENTER
	_phase_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase_label.add_font_override("font", UI44.title_font(24))
	_phase_label.add_color_override("font_color", UI44.IVORY)
	var phase_box = UI44.flat(Color(0.035, 0.05, 0.11, 0.88), Color(0, 0, 0, 0), 0, Vector2(18, 0))
	phase_box.border_width_bottom = 2
	phase_box.border_color = UI44.GOLD
	_phase_label.add_stylebox_override("normal", phase_box)
	_hud_row.add_child(_phase_label)
	_hud_row.move_child(_phase_label, 0)

	_turn_button = Button.new()
	_turn_button.name = "TurnButton"
	_turn_button.focus_mode = Control.FOCUS_NONE
	_turn_button.visible = false
	_turn_button.clip_text = true
	UI44.style_button(_turn_button, "primary", 30, 64)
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
	#[Log] [Auto ON/OFF] left of the board's options button (anchored at
	#95.2% of the width, see Board.tscn)
	_place_hud_row()
	#phase button: left of the hero portraits (bottom right, 104 px wide
	#each, see PhaseContainer), right of the hand
	_turn_button.rect_size = Vector2(200, 64)
	_turn_button.rect_position = Vector2(size.x * 0.925 - 200 - 16, size.y * 0.835)
	var log_width = min(LOG_WIDTH, size.x * 0.4)
	_log_panel.rect_position = Vector2(size.x - log_width - 12, size.y * 0.07)
	_log_panel.rect_size = Vector2(log_width, size.y * 0.6)
	_log_panel.rect_min_size = _log_panel.rect_size

static func _panel_style() -> StyleBoxFlat:
	var style = _COMIC.caption_box(COLOR_BORDER, Vector2(10, 6))
	style.set_border_width_all(3)
	return style

#a card / villain action (title: the card's name, BBCode text): written
#to the log only, no toast (UI 3-11). The card: kept for callers, unused
func push(title: String, bbcode: String, _card = null) -> void:
	_add_to_log(title, bbcode)

#why the player's cancel was refused ("This target is mandatory"...): a
#small caption next to the mouse for a moment, not in the log. Takes no
#input; a new hint replaces the one shown
func hint(text: String) -> void:
	if is_instance_valid(_hint):
		_hint.queue_free()
	_hint = PanelContainer.new()
	_hint.name = "Hint"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_stylebox_override("panel", _panel_style())
	var label = Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_color_override("font_color", COLOR_TEXT)
	_hint.add_child(label)
	_root.add_child(_hint)
	var size = get_viewport().get_visible_rect().size
	#one line, unless too long (then wrapped at the maximum width)
	if label.get_combined_minimum_size().x > HINT_WIDTH:
		label.autowrap = true
		label.rect_min_size = Vector2(HINT_WIDTH, 0)
	_hint.rect_size = _hint.get_combined_minimum_size()
	#above the mouse, inside the screen
	var mouse = get_viewport().get_mouse_position()
	var pos = mouse + Vector2(-_hint.rect_size.x / 2, -_hint.rect_size.y - 28)
	pos.x = clamp(pos.x, 8, size.x - _hint.rect_size.x - 8)
	pos.y = clamp(pos.y, 8, size.y - _hint.rect_size.y - 8)
	_hint.rect_position = pos
	_hint_time = HINT_TIME

#the hint shown, if any: for tests
func get_hint_text() -> String:
	if !is_instance_valid(_hint):
		return ""
	return _hint.get_child(0).text

#an event shown another way (detailed popup): only listed in the log
func log_only(title: String, bbcode: String) -> void:
	_add_to_log(title, bbcode)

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
	#(UI 4-4: the gear is replaced by [Settings], the row ends at the right)
	var options_left = size.x - 12 if _gear_hidden else size.x * 0.952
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
	var text = UI44.t("UI44_HUD_ROUND", "ROUND %d") % gameData.current_round
	if phase:
		text += "  /  " + UI44.t(PHASE_KEYS.get(phase, ""), phase.to_upper())
	if text != _shown_phase:
		_shown_phase = text
		_phase_label.text = text
		#(the row places it: as wide as its text, left of [LOG])
		_phase_label.rect_min_size = Vector2(0, 44)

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
#UI 4-4: the HUD texts are translated (the English above as the fallback)
const HUD_BUTTON_KEYS := {
	"End Turn": "UI44_HUD_END_TURN",
	"Pass": "UI44_HUD_PASS",
	"Waiting": "UI44_HUD_WAITING",
	"Waiting for the other players": "UI44_HUD_WAITING_PLAYERS",
}
const PHASE_KEYS := {
	"Mulligan": "UI44_PHASE_MULLIGAN",
	"Setup": "UI44_PHASE_SETUP",
	"End of Round": "UI44_PHASE_ROUND_END",
	"Player Phase": "UI44_PHASE_PLAYER",
	"Villain Phase": "UI44_PHASE_VILLAIN",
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
			and !hero_phase.can_hero_pass() and _can_act_shown(hero_phase)
	return ["End Turn", can_end, "end"]

#UI 4-4-1: HeroPhase.can_hero_phase_action() without the "cards still
#moving" part (gameData.auto_gui_activity_ongoing: the hand's hover raise and
#zoom count as moving cards), so that sweeping the mouse over the hand
#doesn't switch the button off and on every few frames. A click still goes
#through can_hero_phase_action() (_on_turn_button_pressed).
func _can_act_shown(hero_phase) -> bool:
	if !gameData.theStack.is_player_allowed_to_click():
		return false
	if gameData.user_input_ongoing or cfc.get_modal_menu():
		return false
	if gameData.is_ongoing_blocking_announce():
		return false
	if hero_phase.current_state == HeroPhase.State.FINISHED \
			and gameData.phaseContainer.current_step != CFConst.PHASE_STEP.PLAYER_TURN:
		return false
	return true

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
	_turn_button.text = UI44.t(HUD_BUTTON_KEYS.get(target[0], ""), HUD_BUTTON_TEXTS.get(target[0], target[0].to_upper()))
	#fixed size (a longer text doesn't widen it)
	_turn_button.rect_size = Vector2(200, 64)
	_turn_button.disabled = !target[1]
	#UI 4-4: the gold (primary) skin; not usable now: the disabled skin
	UI44.style_button(_turn_button, "primary", 30, 64)

#same as a click on the portrait: HeroPhase checks again that this player
#may act, and sends the change to the other players as before
func _on_turn_button_pressed() -> void:
	var hero_phase = _local_hero_phase()
	if hero_phase and !hero_phase.heroPhase_action():
		#cards still settling (hover raise...): the same click a moment later
		#(through the same checks), instead of a click that does nothing
		_turn_press_until = OS.get_ticks_msec() + 1000
		#(UI 4-4-2: only for this same step / hero state: never carried
		#over to the next phase or the next turn)
		_turn_press_key = _turn_press_state(hero_phase)
	_turn_button_state = ""

var _turn_press_until := 0
var _turn_press_key := ""
func _turn_press_state(hero_phase) -> String:
	var phases = gameData.phaseContainer
	var step = phases.current_step if is_instance_valid(phases) else -1
	return "%s/%s/%s" % [step, hero_phase.current_state, gameData.current_round]
func _retry_turn_press() -> void:
	if !_turn_press_until:
		return
	if OS.get_ticks_msec() > _turn_press_until:
		_turn_press_until = 0
		return
	var target = _turn_button_target()
	if !target or !target[1]:
		_turn_press_until = 0
		return
	var hero_phase = _local_hero_phase()
	if !hero_phase or _turn_press_state(hero_phase) != _turn_press_key:
		_turn_press_until = 0
		return
	if hero_phase.heroPhase_action():
		_turn_press_until = 0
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
	_auto_button.text = UI44.t("UI44_HUD_AUTO_ON", "AUTO ON") if on else UI44.t("UI44_HUD_AUTO_OFF", "AUTO OFF")
	_auto_button.hint_tooltip = tr("Automatic (toasts, no OK)") if on else tr("Detailed (popups with OK)")
	#UI 4-4: ON: the selected (blue) skin, OFF: the normal skin
	UI44.style_button(_auto_button, "selected" if on else "normal", 22, 44)

var _settings_button: Button
var _gear_hidden := false
func _on_settings_pressed() -> void:
	var board = get_parent()
	if is_instance_valid(board) and board.has_method("show_options_menu"):
		board.show_options_menu()

#the board's gear (OptionsButton): kept in its place (its functions, the
#rollback button under it) but not shown and not clickable
func _hide_board_gear() -> void:
	var board = get_parent()
	if !is_instance_valid(board):
		return
	var gear = board.get_node_or_null("%OptionsButton")
	if gear:
		gear.self_modulate.a = 0.0
		gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gear_hidden = true

func _process(delta: float) -> void:
	#same state as the options menu (changed there, or from another place)
	if _auto_button:
		_update_auto_button()
	if _phase_label:
		_update_phase_label()
		_place_hud_row()
	if _turn_button:
		_retry_turn_press()
		_update_turn_button()
	#hidden with the board (e.g. while the options menu is shown)
	var board = get_parent()
	if _root and board is CanvasItem:
		_root.visible = board.visible
	#the hint: held, then fades out and goes
	if is_instance_valid(_hint):
		_hint_time -= delta
		_hint.modulate.a = clamp(_hint_time / FADE_TIME, 0.0, 1.0)
		if _hint_time <= 0:
			_hint.queue_free()
			_hint = null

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
