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
# Save / Load / Restart are the existing ones (no autosave).
#

const SettingsPanel = preload("res://src/wc/settings/SettingsPanel.gd")
const DeveloperMenuScene = preload("res://src/wc/menus/DeveloperMenu.tscn")
const SettingsModel = preload("res://src/wc/settings/SettingsModel.gd")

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
	select_tab("general")
	_update_title()
	cfc.connect("locale_changed", self, "_update_title")

func on_button_pressed(_button_name : String) -> void:
	match _button_name:
		"BackButton":
			# warning-ignore:return_value_discarded
			close_me()
		"SettingsButton":
			show_settings()
		"DeveloperButton":
			show_developer_menu()
		"SaveButton":
			save_game()
		"ForceResyncButton":
			var json = gameData.save_gamedata()
			gameData.load_gamedata(json)
			close_me()
		"LoadButton":
			load_game()
		"MainMenuButton":
			back_to_main_menu()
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
		$PanelContainer.self_modulate.a = 1

	visible = true
	cfc.set_game_paused(true)
	if cfc.NMAP.has("board"):
		cfc.NMAP.board.disable_focus_mode()
		cfc.NMAP.board.visible = false

	if board_mode and !subpage:
		select_tab("general")
		cfc.default_button_focus(v_box_container)
	else:
		#the main menu's "Settings": the settings screen itself
		show_settings(str(subpage))

# the title of the game menu (in a game)
func _update_title(_locale = ""):
	var title = TranslationServer.translate("MENU_GAME_MENU")
	get_node("%Label").text = "Game menu" if title == "MENU_GAME_MENU" else title

func restart_game():
	var path = "user://Saves/_restart.json"
	var json = WCUtils.read_json_file(path)
	if (json):
		gameData.load_gamedata(json)
	close_me()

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
			gameData.load_gamedata(json)
			close_me()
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
