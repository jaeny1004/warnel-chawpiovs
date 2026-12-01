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

	_toast_column = VBoxContainer.new()
	_toast_column.name = "Toasts"
	_toast_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_column.alignment = BoxContainer.ALIGN_END
	_toast_column.add_constant_override("separation", 6)
	_root.add_child(_toast_column)

	_log_button = Button.new()
	_log_button.name = "LogButton"
	_log_button.text = tr("Log")
	_log_button.focus_mode = Control.FOCUS_NONE
	_log_button.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 20))
	_log_button.connect("pressed", self, "toggle_log")
	_root.add_child(_log_button)

	_auto_button = Button.new()
	_auto_button.name = "AutoButton"
	_auto_button.focus_mode = Control.FOCUS_NONE
	_auto_button.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", 20))
	_auto_button.connect("pressed", self, "toggle_auto")
	_root.add_child(_auto_button)
	_update_auto_button()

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
	var options_left = size.x * 0.952
	_auto_button.rect_size = Vector2(118, 34)
	_auto_button.rect_position = Vector2(options_left - 12 - 118, size.y * 0.012)
	_log_button.rect_size = Vector2(70, 34)
	_log_button.rect_position = Vector2(_auto_button.rect_position.x - 8 - 70, size.y * 0.012)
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
	_auto_button.text = tr("Auto ON") if on else tr("Auto OFF")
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
