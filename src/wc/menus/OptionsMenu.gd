class_name OptionsMenu
extends Node2D
#
# The options menu (UI 4-2-6, docs/MENU_SYSTEM.md, docs/SETTINGS_SYSTEM.md).
#
# - main menu ("Settings"): the settings screen directly (SettingsPanel)
# - in a game (the menu button / Esc of the board): the game menu "general":
#   close (continue), Settings, Load / Save, Restart, FORCE RESYNC
#   (network game host, as before), Developer (developer builds only:
#   TESTS and DEBUG are there now), Main Menu
#
# The game is paused while it is open (cfc.set_game_paused), as before.
# Save / Load / Restart are the existing ones. UI 5-2: the single player
# battle is also saved automatically at the start of each round (continue,
# save/ContinueAutosave.gd): Main menu warns when the game is past that
# point, Save warns while an effect is running (docs/ui5/
# 06_SAVE_CONTINUE_IMPLEMENTATION.md).
#

const SettingsPanel = preload("res://src/wc/settings/SettingsPanel.gd")
const DeveloperMenuScene = preload("res://src/wc/menus/DeveloperMenu.tscn")
const SettingsModel = preload("res://src/wc/settings/SettingsModel.gd")
const UI44 = preload("res://src/wc/ui/UI44.gd")
const ContinueNotice = preload("res://src/wc/save/ContinueNotice.gd")
const ContinueSnapshot = preload("res://src/wc/save/ContinueSnapshot.gd")
const ContinueAutosave = preload("res://src/wc/save/ContinueAutosave.gd")

onready var v_box_container = $PanelContainer/general/VBoxContainer
onready var file_dialog = get_node("%FileDialog")

# warning-ignore:unused_signal
signal exit_options_menu

var board_mode = true
enum FILE_DIALOG_MODES {
	SAVE_GAME,
	LOAD_GAME,
	IMPORT_CARD_BACK,
	IMPORT_BATTLE_BG
}
var file_dialog_mode = FILE_DIALOG_MODES.SAVE_GAME
var settings_panel = null
var developer_menu = null

func init_button_signals(node):
	if node.has_signal('pressed'):
		node.connect('pressed', self, 'on_button_pressed', [node.name])
		node.connect('mouse_entered', node, 'grab_focus')

	for child in node.get_children():
		init_button_signals(child)

func _ready():
	init_button_signals(v_box_container)

	file_dialog.connect("file_selected", self, "_on_file_selected")
	file_dialog.set_theme(load("res://themes/darktheme/darktheme.theme"))
	resize()
	self.visible = false
	settings_panel = SettingsPanel.new()
	$PanelContainer.add_child(settings_panel)
	settings_panel.visible = false
	settings_panel.connect("back_requested", self, "_on_settings_back")
	_apply_ui44()
	select_tab("general")
	_update_title()
	cfc.connect("locale_changed", self, "_update_title")

func on_button_pressed(_button_name : String) -> void:
	#(a confirmation / message of this menu is open: one window at a time)
	if _continue_notice_open():
		return
	match _button_name:
		"BackButton":
			# warning-ignore:return_value_discarded
			close_me()
		"SettingsButton":
			show_settings()
		"DeveloperButton":
			show_developer_menu()
		"SaveButton":
			_on_save_pressed()
		"ForceResyncButton":
			var json = gameData.save_gamedata()
			gameData.load_gamedata(json)
			close_me()
		"LoadButton":
			load_game()
		"MainMenuButton":
			_on_main_menu_pressed()
		"RestartButton":
			restart_game()
		"Controls":
			show_controls()

# "general" (the game menu) or "settings"
func select_tab(tab_name):
	for tab in $PanelContainer.get_children():
		tab.visible = false
	var tab = $PanelContainer.get_node(tab_name)
	tab.visible = true
	_ui44_tab_style(tab_name)
	cfc.default_button_focus(tab)

func show_settings(category := ""):
	settings_panel.setup(self, board_mode)
	if category in SettingsModel.CATEGORIES:
		settings_panel.select_category(category)
	select_tab("settings")

func _on_settings_back():
	if board_mode:
		select_tab("general")
	else:
		close_me()

# the developer tools in a game (the same menu as the main menu's)
func show_developer_menu():
	if !_dev_available():
		return
	if !developer_menu:
		developer_menu = DeveloperMenuScene.instance()
		developer_menu.in_game = true
		add_child(developer_menu)
		developer_menu.connect("run_tests_requested", self, "_on_dev_tests_started")
	developer_menu.show_me($PanelContainer)

func _on_dev_tests_started(_filters):
	close_me()

func _dev_available() -> bool:
	return cfc.progression != null and cfc.progression.dev_is_available()

func clear_cache():
	cfc.clear_cards_cache($PanelContainer)

	#also delete failed images
	var dir = Directory.new()
	var _op_result = dir.remove("user://failed_image_downloads.json")

func message(msg, display_container):
	var msg_dialog:AcceptDialog = AcceptDialog.new()
	msg_dialog.window_title = msg
	display_container.add_child(msg_dialog)
	msg_dialog.popup_centered()

func delete_custom_gfx():
	var result = WCUtils.delete_dir_recursive("user://Gfx", false)
	#(cards created from now on show the default backs)
	preload("res://src/wc/CardBacks.gd").forget_user_backs()
	var msg = "NOT OK - Couldn't Delete"
	if result:
		msg  = "OK - Deleted Succesfully"
	message(msg, $PanelContainer)

func show_controls():
	var overlay = get_node("%Overlay")
	var overlay_texture = overlay.get_children()[0]
	if !overlay_texture.texture:
		overlay_texture.texture = load("res://assets/other/controls_switch.png")
	if !overlay.visible:
		overlay.visible = true
		hide_menu()

func hide_controls() -> bool:
	var overlay = get_node("%Overlay")
	if overlay.visible:
		overlay.visible = false
		show_menu()
		return true
	return false

func hide_menu():
	var overlay = get_node("%Overlay")
	if !overlay.visible:
		var overlay2 = get_node("%Overlay2")
		overlay2.visible = true

	$PanelContainer.hide()

func show_menu():
	#doing a pause here to not react to a previous button press
	yield(get_tree().create_timer(0.1), "timeout")

	var overlay = get_node("%Overlay")
	var overlay2 = get_node("%Overlay2")
	overlay2.visible = false
	overlay.visible = false

	$PanelContainer.show()
	cfc.default_button_focus($PanelContainer)

# a window of this menu over it (confirmation, message, recovery notice,
# developer menu): it handles its own Esc
func _window_open() -> bool:
	if developer_menu and developer_menu.visible:
		return true
	for child in get_children() + $PanelContainer.get_children():
		if child is Popup and child.visible:
			return true
		if child.name.begins_with("RecoveryNotice") and child.visible:
			return true
		if child.name.begins_with("ContinueNotice") and !child.is_queued_for_deletion() \
				and (child is CanvasLayer or child.visible):
			return true
	return false

func _input(event):
	if !self.visible:
		return
	if event.is_pressed() and !event.is_echo():
		if hide_controls():
			return
	if _window_open():
		return

	if gamepadHandler.is_ui_cancel_pressed(event):
		if settings_panel.visible:
			get_tree().set_input_as_handled()
			settings_panel.request_back()
		elif $PanelContainer/general.visible:
			get_tree().set_input_as_handled()
			close_me()

var _temporary_disabled_nodes = {}
var disabled_container = null

func close_me():
	#set_process(false)
	if settings_panel:
		settings_panel.commit()
	cfc.set_game_paused(false)
	visible = false
	#doing a pause here to not react to a previous button press
	yield(get_tree().create_timer(0.1), "timeout")
	if cfc.NMAP.has("board"):
		cfc.NMAP.board.enable_focus_mode()
		cfc.NMAP.board.visible = true

	if _temporary_disabled_nodes:
		cfc.enable_focus_mode(_temporary_disabled_nodes)
	if disabled_container:
		cfc.default_button_focus(disabled_container)

# subpage: a settings category ("gameplay", "display"...): opens it
func show_me(container_to_disable = null, subpage = ""):

	_update_title()
	get_node("%BackButton").icon = gamepadHandler.get_icon_for_action("ui_cancel")

	if container_to_disable:
		_temporary_disabled_nodes= cfc.disable_focus_mode(container_to_disable)
		disabled_container = container_to_disable

	get_node("%Controls").visible = gamepadHandler.is_controller_input()
	get_node("%ForceResyncButton").visible = gameData.is_multiplayer_game and cfc.is_game_master()
	get_node("%DeveloperButton").visible = _dev_available()

	if !cfc.NMAP.has("board"):
		board_mode = false

	if !board_mode:
		for button_name in ["%LoadSave", "%RestartButton", "%MainMenuButton", "%DeveloperButton"]:
			get_node(button_name).visible = false
		for button in [_load_button, _save_button]:
			if button:
				button.visible = false
		$PanelContainer.self_modulate.a = 1

	visible = true
	cfc.set_game_paused(true)
	if cfc.NMAP.has("board"):
		_ui44_capture_board()
		cfc.NMAP.board.disable_focus_mode()
		cfc.NMAP.board.visible = false

	if board_mode and !subpage:
		select_tab("general")
		_ui44_layout_general()
		cfc.default_button_focus(v_box_container)
	else:
		#the main menu's "Settings": the settings screen itself
		show_settings(str(subpage))

# the title of the game menu (in a game)
func _update_title(_locale = ""):
	var title = TranslationServer.translate("MENU_GAME_MENU")
	get_node("%Label").text = "Game menu" if title == "MENU_GAME_MENU" else title

# UI 5-2: restart / load replace the current game (and, at the new game's
# first automatic save, the continue save): the file is checked first (a
# file that can't be loaded changes nothing), then the player confirms
var _pending_load := {}

func restart_game():
	var json = WCUtils.read_json_file("user://Saves/_restart.json")
	if ContinueSnapshot.loadable_problem(json):
		ContinueNotice.show_notice(self, "CONTINUE_RESTART_TITLE", "CONTINUE_RESTART_FAILED", "", null, "",
				$PanelContainer)
		return
	_confirm_replace(json, "CONTINUE_RESTART_TITLE", "CONTINUE_RESTART_TEXT", "CONTINUE_RESTART_OK")

func _continue_notice_open() -> bool:
	for child in get_children():
		if child.name.begins_with("ContinueNotice") and !child.is_queued_for_deletion() \
				and (child is CanvasLayer or child.visible):
			return true
	return false

func _confirm_replace(json: Dictionary, title_key: String, text_key: String, ok_key: String):
	if _continue_notice_open():
		return
	_pending_load = json
	if !(board_mode and gameData.is_game_started()):
		_load_pending()
		return
	if !gameData.continue_eligible():
		text_key += "_MP"
	ContinueNotice.show_notice(self, title_key, text_key, ok_key, self, "_load_pending", $PanelContainer)

func _load_pending():
	var json = _pending_load
	_pending_load = {}
	if !json or !gameData.load_gamedata(json):
		ContinueNotice.show_notice(self, "CONTINUE_LOAD_TITLE", "CONTINUE_LOAD_INVALID", "", null, "",
				$PanelContainer)
		return
	close_me()

# UI 5-2: leaving loses what was played since the last automatic save (the
# continue save is kept as it is: no save of the current state)
func _on_main_menu_pressed():
	var autosave = gameData.continue_autosave
	if board_mode and autosave and autosave.has_unsaved_progress():
		ContinueNotice.show_notice(self, "CONTINUE_EXIT_TITLE", "CONTINUE_EXIT_TEXT", "CONTINUE_EXIT_OK",
				self, "back_to_main_menu", $PanelContainer)
		return
	back_to_main_menu()

# a manual save while an effect / a choice is running can't be restored
# exactly (the stack and the pending windows are not saved): the player
# is told, then decides
func _on_save_pressed():
	if board_mode and gameData.is_game_started() and !ContinueAutosave.is_quiet(true):
		ContinueNotice.show_notice(self, "CONTINUE_UNSAFE_SAVE_TITLE", "CONTINUE_UNSAFE_SAVE_TEXT",
				"CONTINUE_UNSAFE_SAVE_OK", self, "save_game", $PanelContainer)
		return
	save_game()

func back_to_main_menu():
	cfc.quit_game()
	get_tree().change_scene(CFConst.PATH_CUSTOM + 'MainMenu.tscn')

func save_game():
	hide_menu()
	file_dialog_mode = FILE_DIALOG_MODES.SAVE_GAME
	file_dialog.set_filters(["*.json"])
	file_dialog.set_current_path("user://Saves/")
	file_dialog.mode = FileDialog.MODE_SAVE_FILE
	file_dialog.popup_centered()

func load_game():
	hide_menu()
#	file_dialog.set_access(FileDialog.ACCESS_FILESYSTEM)
#	file_dialog.set_current_path(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS))
	file_dialog_mode = FILE_DIALOG_MODES.LOAD_GAME
	file_dialog.set_filters(["*.json"])
	file_dialog.set_current_path("user://Saves/")
	file_dialog.mode = FileDialog.MODE_OPEN_FILE
	file_dialog.popup_centered()

func load_bg():
	hide_menu()
	file_dialog.set_access(FileDialog.ACCESS_FILESYSTEM)
	file_dialog.set_filters(["*.png", "*.jpeg", "*.jpg"])
	file_dialog.set_current_path(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS))
	file_dialog_mode = FILE_DIALOG_MODES.IMPORT_BATTLE_BG
	file_dialog.mode = FileDialog.MODE_OPEN_FILE
	file_dialog.popup_centered()

func load_card_back():
	hide_menu()
	file_dialog.set_access(FileDialog.ACCESS_FILESYSTEM)
	file_dialog.set_filters(["*.png", "*.jpeg", "*.jpg"])
	file_dialog.set_current_path(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS))
	file_dialog_mode = FILE_DIALOG_MODES.IMPORT_CARD_BACK
	file_dialog.mode = FileDialog.MODE_OPEN_FILE
	file_dialog.popup_centered()

func _on_file_selected(path):
	show_menu()
	print("Selected file: ", path)
	match file_dialog_mode:
		FILE_DIALOG_MODES.LOAD_GAME:
			var json = WCUtils.read_json_file(path)
			#(a file that can't be loaded: nothing changes, the game goes on)
			if ContinueSnapshot.loadable_problem(json):
				ContinueNotice.show_notice(self, "CONTINUE_LOAD_TITLE", "CONTINUE_LOAD_INVALID", "", null, "",
						$PanelContainer)
				return
			_confirm_replace(json, "CONTINUE_LOAD_TITLE", "CONTINUE_LOAD_TEXT", "CONTINUE_LOAD_OK")
		FILE_DIALOG_MODES.SAVE_GAME:
			gameData.save_gamedata_to_file(path)
		FILE_DIALOG_MODES.IMPORT_BATTLE_BG:
			var result = WCUtils.import_battle_background(path)
			var msg = "NOT OK - Couldn't import"
			if result:
				msg  = "OK - Imported Succesfully"
			message(msg, $PanelContainer)
			_refresh_settings("mods")

		FILE_DIALOG_MODES.IMPORT_CARD_BACK:
			var result = WCUtils.import_card_back(path)
			#(cards created from now on show the new back)
			preload("res://src/wc/CardBacks.gd").forget_user_backs()
			var msg = "NOT OK - Couldn't import"
			if result:
				msg  = "OK - Imported Succesfully"
			message(msg, $PanelContainer)
			_refresh_settings("mods")

func _refresh_settings(category):
	if settings_panel and settings_panel.visible:
		settings_panel.build(category)

func _on_FileDialog_popup_hide():
	show_menu()


func resize():
	self.scale = cfc.hardcoded_positions_modifier


# ---------------------------------------------------------------- UI 4-4
# The game menu (ui44_design_pack/mockups/10_pause_menu.png): a centered
# panel (600 wide) over the dimmed board, "Game menu" as its header, the
# buttons in the skinned style: Resume (primary, first), Settings, Save,
# Load, Restart, Main menu (+ Controls, Force resync and Developer when
# shown, as before). The settings screen (SettingsPanel) is full screen on
# the menu background. Same buttons, names and signals as before (Load and
# Save are moved out of their row to be one per line).
const GENERAL_W := 600
const GENERAL_TOP := 145
const GENERAL_BOTTOM := 135
var _load_button: Button = null
var _save_button: Button = null

func _apply_ui44() -> void:
	var pc = $PanelContainer
	pc.theme = UI44.menu_theme()
	var general = $PanelContainer/general
	var margin_x = int((1920 - GENERAL_W) / 2)
	general.add_constant_override("margin_left", margin_x)
	general.add_constant_override("margin_right", margin_x)
	general.add_constant_override("margin_top", GENERAL_TOP)
	general.add_constant_override("margin_bottom", GENERAL_BOTTOM)
	if !general.is_connected("draw", self, "_draw_general_panel"):
		general.connect("draw", self, "_draw_general_panel")
	var vbox = v_box_container
	vbox.alignment = BoxContainer.ALIGN_BEGIN
	vbox.add_constant_override("separation", 30)
	var label = get_node("%Label")
	label.add_font_override("font", UI44.title_font(30))
	label.add_color_override("font_color", UI44.IVORY)
	label.add_stylebox_override("normal", UI44.panel_header_box())
	label.align = Label.ALIGN_LEFT
	label.rect_min_size.y = 58
	label.valign = Label.VALIGN_CENTER
	#Load and Save: one per line (Save first, as in the design)
	var load_save = get_node("%LoadSave")
	_load_button = load_save.get_node_or_null("LoadButton")
	_save_button = load_save.get_node_or_null("SaveButton")
	for button in [_save_button, _load_button]:
		if button:
			load_save.remove_child(button)
			vbox.add_child(button)
	vbox.move_child(load_save, vbox.get_child_count() - 1)
	load_save.rect_min_size = Vector2()
	#order: title, resume, controls, settings, save, load, restart, resync,
	#developer, main menu
	var order = ["Label", "BackButton", "Controls", "SettingsButton", "SaveButton", "LoadButton",
			"RestartButton", "ForceResyncButton", "DeveloperButton", "MainMenuButton"]
	for i in order.size():
		var node = vbox.get_node_or_null(order[i])
		if node:
			vbox.move_child(node, i)
	for button in vbox.get_children():
		if button is Button:
			button.size_flags_vertical = 0
			button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			button.rect_min_size = Vector2(520, 76)
			button.add_font_override("font", UI44.title_font(30))
			UI44.style_button(button, "primary" if button.name == "BackButton" else "normal", 30, 76)
	get_node("%BackButton").text = UI44.t("MENU_RESUME_GAME", "Resume game")
	for button_key in [["SaveButton", "MENU_SAVE", "Save"], ["LoadButton", "MENU_LOAD", "Load"],
			["RestartButton", "MENU_RESTART", "Restart"], ["MainMenuButton", "MENU_MAIN_MENU", "Main menu"]]:
		var b = vbox.get_node_or_null(button_key[0])
		if b:
			b.text = UI44.t(button_key[1], button_key[2])
	if !cfc.is_connected("locale_changed", self, "_ui44_texts"):
		cfc.connect("locale_changed", self, "_ui44_texts")

func _ui44_texts(_locale = "") -> void:
	get_node("%BackButton").text = UI44.t("MENU_RESUME_GAME", "Resume game")
	for button_key in [["SaveButton", "MENU_SAVE", "Save"], ["LoadButton", "MENU_LOAD", "Load"],
			["RestartButton", "MENU_RESTART", "Restart"], ["MainMenuButton", "MENU_MAIN_MENU", "Main menu"]]:
		var b = v_box_container.get_node_or_null(button_key[0])
		if b:
			b.text = UI44.t(button_key[1], button_key[2])

#the game menu: dimmed board behind; settings: the menu background
func _ui44_tab_style(tab_name: String) -> void:
	var pc = $PanelContainer
	if tab_name == "general":
		pc.add_stylebox_override("panel", UI44.flat(Color(0.02, 0.03, 0.07, 0.72) if _board_picture and _board_picture.visible else UI44.INK))
		pc.self_modulate.a = 1
	else:
		pc.add_stylebox_override("panel", UI44.background_box("menu"))
		pc.self_modulate.a = 1

#fewer gaps when more buttons are shown (developer, resync, controls)
func _ui44_layout_general() -> void:
	var shown = 0
	for button in v_box_container.get_children():
		if button is Button and button.visible:
			shown += 1
	v_box_container.add_constant_override("separation", 30 if shown <= 6 else (20 if shown == 7 else 10))

#the board is hidden while the menu is open (as before: its cards and
#windows would be drawn over the menu); a picture of it taken when the menu
#opens is shown dimmed behind the game menu instead
var _board_picture: TextureRect = null
func _ui44_capture_board() -> void:
	if !cfc.NMAP.has("board") or !cfc.NMAP.board.visible:
		return
	var image = get_viewport().get_texture().get_data()
	if !image or image.is_empty():
		return
	image.flip_y()
	var tex = ImageTexture.new()
	tex.create_from_image(image, Texture.FLAG_FILTER)
	if !_board_picture:
		_board_picture = TextureRect.new()
		_board_picture.name = "UI44BoardPicture"
		_board_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_board_picture.expand = true
		_board_picture.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(_board_picture)
		move_child(_board_picture, 0)
	_board_picture.texture = tex
	_board_picture.rect_position = Vector2()
	_board_picture.rect_size = $PanelContainer.rect_size
	_board_picture.visible = true

func _draw_general_panel() -> void:
	var general = $PanelContainer/general
	var rect = Rect2(v_box_container.rect_position, v_box_container.rect_size)
	var box = UI44.panel_box(0)
	box.shadow_color = Color(0, 0, 0, 0.6)
	box.shadow_size = 24
	general.draw_style_box(box, rect)
