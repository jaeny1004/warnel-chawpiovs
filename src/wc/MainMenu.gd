# warning-ignore-all:UNUSED_ARGUMENT
# warning-ignore-all:RETURN_VALUE_DISCARDED

extends Panel

# The time it takes to switch from one menu tab to another
const menu_switch_time = 0.35

const ContinueGame = preload("res://src/wc/menus/ContinueGame.gd")
const ContinueNotice = preload("res://src/wc/save/ContinueNotice.gd")
const UI44 = preload("res://src/wc/ui/UI44.gd")

onready var v_buttons := $Main/CenterContainer/VBox/VButtons
onready var right_info := get_node("%RightInfo")
onready var exit_button := get_node("%Exit")
onready var v_folder_label := get_node("%FolderLabel")
onready var main_title :=  get_node("%MainTitle")
onready var texture_rect = get_node("%TextureRect")
onready var deckbuild_button = get_node("%DeckBuilder")

var http_request: HTTPRequest = null
var _current_destination = ""
var _current_url = ""
var _current_card_key = ""
var _current_percent = 0.0
var _loading_text_prefix =""

enum LOAD_STATUS {
	NOT_STARTED,
	IN_PROGRESS,
	COMPLETE
}

var _load_status = LOAD_STATUS.NOT_STARTED
var _loading_error = false
var _network_error = ""

signal one_download_completed()
signal sets_download_completed()
signal release_check_completed()

var _next_scene = ""
var _next_scene_counter = 0
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#the game starts full screen (project setting display/window/size/
	#fullscreen): a windowed mode saved by an earlier toggle doesn't come
	#back at start (the game isn't laid out for windows). A run asked
	#windowed on the command line (--windowed, --resolution: tests) stays so
	if cfc.game_settings.get("fullscreen", false):
		cfc.set_fullscreen(true)
	#the displayed name (the internal name "WC" and user:// are unchanged)
	OS.set_window_title(CFConst.DISPLAY_NAME)

	#(the language and full screen choices are in Settings: OptionsMenu)
	var user_locale = cfc.get_setting("lang").to_lower()
	if user_locale:
		TranslationServer.set_locale(cfc.get_setting("lang"))
		if user_locale != "en":
			cfc.load_card_translations()		
	_apply_texts()
	cfc.connect("locale_changed", self, "_on_locale_changed")
	$DeveloperMenu.connect("run_tests_requested", self, "_on_Tests_pressed")
	$DeveloperMenu.connect("allow_all_changed", self, "_update_dev_indicator")
	#a deck editor opened from the team selection doesn't come back there any more
	gameData.deck_editor_return = {}

	gameData.disconnect_from_network()
	gameData.sanity_cleanup()	
	create_default_folders()
	#hide all buttons while we load, but keep the exit button
	_hide_buttons()	
	exit_button.visible = true
	exit_button.grab_focus()

	if gamepadHandler.is_controller_input():
		#disabling options not compatible with gamepad
		deckbuild_button.disabled = true
		deckbuild_button.text = "Deck Editor (not compatible with gamepad input)"
		deckbuild_button.focus_mode = Control.FOCUS_NONE

	if cfc.get_internal_setting("exit_is_toggle_fullscreen"):
		get_node("%Exit").text = "Toggle Fullscreen"
	
	if cfc.get_internal_setting("hide_whats_new"):
		get_node("%LinkButton").visible = false
		
	init_button_signals(v_buttons)
	init_button_signals(get_node("%Developer"))
	init_button_signals(get_node("%Credits"))
	# warning-ignore:return_value_discarded
	resize()
	_apply_ui44()
	_loading_text_prefix = "Loading Card Definitions - "
	set_info_text(_loading_text_prefix)
	main_title.text = "LOADING..."
	get_node("%VersionLabel").text = "v. " + CFConst.GAME_VERSION
		
	self.connect("one_download_completed", self, "_one_download_completed")
	self.connect("sets_download_completed", self, "_sets_download_completed")	
	cfc.connect("json_parse_error", self, "loading_error")
	fileDownloader.connect("file_downloaded", self, "_file_downloaded")	
	get_viewport().connect("size_changed", self, 'resize')	

	_load_status = LOAD_STATUS.NOT_STARTED
	if cfc.all_loaded:
		_load_status = LOAD_STATUS.COMPLETE
		_all_downloads_completed()	
		
	if gameData.menu_command:
		process_menu_command()
		
func process_menu_command():
	if !gameData.menu_command:
		return
	var page = 	gameData.menu_command.get("page", "")
	if ! page:
		return
	match page:
		"options":
			var subpage = 	gameData.menu_command.get("subpage", "")
			show_options(subpage)
	gameData.menu_command = {}		

# the texts of the buttons added in UI 4-2-2: the translation key, or English
# while the translation files don't have it yet
const TEXTS := {
	"SinglePlayer": ["BTN_NEW_GAME", "New Game"],
	"Continue": ["BTN_CONTINUE", "Continue"],
	"Collection": ["BTN_COLLECTION", "Collection"],
	"Options": ["BTN_SETTINGS", "Settings"],
	"Developer": ["BTN_DEVELOPER", "Developer"],
	"SubtitleLabel": ["MENU_UNOFFICIAL_NOTICE", "Unofficial fan-made digital version"],
	"LinkButton": ["MENU_WHATS_NEW", "What's New?"],
}

static func translated(key: String, english: String) -> String:
	var text = TranslationServer.translate(key)
	return english if text == key else text

func _apply_texts():
	for node_name in TEXTS:
		get_node("%" + node_name).text = translated(TEXTS[node_name][0], TEXTS[node_name][1])

func _on_locale_changed(_locale):
	_apply_texts()
	_update_dev_indicator()

func _dev_available() -> bool:
	return cfc.progression != null and cfc.progression.dev_is_available()

# the developer "allow all" (temporary, never saved) shown on the menu
func _update_dev_indicator():
	var indicator = get_node("%DevIndicator")
	var allowed = []
	if _dev_available() and cfc.progression.dev_allow_all_active():
		var names = {"heroes": "heroes", "scenarios": "villains", "cards": "cards"}
		var allow = cfc.progression.dev_get_allow_all()
		for kind in names:
			if allow.get(kind, false):
				allowed.append(names[kind])
	indicator.visible = !allowed.empty() and cfc.all_loaded
	indicator.text = "DEV: ALL " + PoolStringArray(allowed).join(" / ").to_upper() + " (TEMPORARY)"

# the progress data was rebuilt after an unreadable progress.json (see
# docs/PROGRESSION_SYSTEM.md, 2, docs/SETTINGS_SYSTEM.md 6): a notice
# pending is shown once the menu is ready (settings/RecoveryNotice.gd).
# Only its "I understand" button acknowledges it (pending_notice stays true
# otherwise, shown again at the next start); nothing is deleted. Also in
# Settings > Data at any time
const RecoveryNotice = preload("res://src/wc/settings/RecoveryNotice.gd")
var _recovery_notice_shown := false

func _progress_recovery_notice() -> Dictionary:
	if !cfc.progression:
		return {}
	var status = cfc.progression.get_recovery_status()
	if status.get("pending_notice", false):
		print("[progression] recovery notice pending: " + str(status.get("status", "")))
		if !_recovery_notice_shown and !cfc.get_test_shards().run_tests:
			_recovery_notice_shown = true
			show_recovery_notice(status)
	return status

func show_recovery_notice(status = null):
	var notice = RecoveryNotice.new()
	notice.setup_notice(status)
	add_child(notice)
	notice.open($Main)
	return notice

func set_info_text(msg):
	v_folder_label.text = msg

#generic function to call for random checks 
func debug_stuff():
	#TestSuite.generate_missing_tests()
	pass	

func init_button_signals(node):
	if node.has_signal('pressed'):			
		node.connect('pressed', self, 'on_button_pressed', [node.name])
		node.connect('mouse_entered', node, 'grab_focus')		

	for child in node.get_children():
		init_button_signals(child)

func loading_error(msg):
	if !_loading_error:
		v_folder_label.text = "ERROR: " + msg
	main_title.text = "SCRIPT ERROR :("
	exit_button.text = "Clear Cache & Exit"
	_loading_error  = true
	#we force deactivate fanmade mods here
	cfc.set_setting('enable_fanmade_sets',false)

func network_error(msg, high_priority = true):
	
	#a high priority error is already displayed and we don't wan't to override that
	if _network_error and !high_priority:
		return
	v_folder_label.text = "NETWORK ERROR: " + msg
	_network_error = msg +"(" + _current_url + ")"
	#push_error(msg)

func display_folder_info():
	if _network_error:
		v_folder_label.add_color_override("font_color", Color8(255, 0,0))
		v_folder_label.text = "There was a network error while downloading game resources. Gameplay might be impacted.\n" +  _network_error
		return
	var stats = fileDownloader.get_stats()
	if "music.zip" in stats["file_name"] and stats["downloaded_percent"] < 100:	
		set_info_text("Downloading Music/Sfx")
		return		
	#a continue save that can't be used: said here (before the user folder)
	if _continue_problem:
		v_folder_label.add_color_override("default_color", Color(1.0, 0.55, 0.45))
		v_folder_label.text = _continue_problem
		return
	#the user folder: developers only (also in Settings > Advanced Settings)
	if cfc.game_settings.get("hide_folder_label", false) or !_dev_available():
		v_folder_label.text = " "
	else:	
		v_folder_label.text = "user folder:" + ProjectSettings.globalize_path("user://")

func _set_download_completed(result, response_code, headers, body):
	if result != HTTPRequest.RESULT_SUCCESS:
		network_error("Set couldn't be downloaded.")
	else:
		var content = body.get_string_from_utf8()

		var json_result:JSONParseResult = JSON.parse(content)
		if (json_result.error != OK):
			network_error("Set couldn't be downloaded.")
		else:
			var file = File.new()
			var filename = _current_destination
			var to_print = JSON.print(json_result.result, "\t")
			file.open(filename, File.WRITE)
			file.store_string(to_print)
			file.close()  		
	
	emit_signal("one_download_completed")

func download_database():	
	var database = cfc.game_settings.get("database", {})
	if typeof(database) != TYPE_DICTIONARY:
		var _error = 1
		#TODO error
		return
		
	for set in database.keys():
		yield(get_tree(), "idle_frame")	
		var url = database[set]
		var filename = "Sets/" + CFConst.CARD_SET_NAME_PREPEND  + set + ".json"		
		if WCUtils.file_exists(filename):
			continue
		if !url:
			continue
		if !http_request:
			http_request = HTTPRequest.new()
			add_child(http_request)	
			http_request.connect("request_completed", self, "_set_download_completed")

			
		# Perform the HTTP request. should return a json file
		self._current_destination = "user://" + filename
		self._current_url = url
		var error = http_request.request(url)
		if error != OK:
			network_error("An error occurred in the HTTP request.")
			continue
		yield(self, "one_download_completed")
	if http_request:
		remove_child(http_request)
		http_request.queue_free()
	emit_signal ("sets_download_completed")			



# which main menu entries a player sees (docs/MENU_SYSTEM.md)
func _button_allowed(button_name: String) -> bool:
	match button_name:
		"Continue":
			#a battle in progress (single player, menus/ContinueGame.gd)
			return ContinueGame.has_continue()
		"Multiplayer":
			return !cfc.get_internal_setting("disable_multiplayer")
		"Collection":
			#every player (UI 4-2-5, docs/COLLECTION_SYSTEM.md)
			return true
		"Developer":
			return _dev_available()
	return true

func _recursive_visible_buttons(node, value = true):
	if node.has_signal('pressed'):			
		node.visible = value and _button_allowed(node.name)

	for child in node.get_children():
		_recursive_visible_buttons(child, value)

func _hide_buttons():
	#activate the interface buttons after download is finished
	_recursive_visible_buttons(v_buttons, false)
	for button_name in ["Developer", "Credits"]:
		get_node("%" + button_name).visible = false
	
func _show_buttons():
	#activate the interface buttons after download is finished
	_recursive_visible_buttons(v_buttons)
	for button_name in ["Developer", "Credits"]:
		var button = get_node("%" + button_name)
		button.visible = _button_allowed(button_name)

	cfc.default_button_focus(v_buttons)
	
func _all_downloads_completed():
	if (_loading_error):
		return
			
	_show_buttons()
	_layout_ui44_buttons()
	display_folder_info()
	_show_continue_problem()

	#text logo until the final logo (the old title pictures are kept, unused)
	main_title.text = CFConst.DISPLAY_NAME.to_upper()
	main_title.visible = true
	get_node("%SubtitleLabel").visible = true

#	texture_rect.rect_size = Vector2(50,50)
#	texture_rect.rect_scale = Vector2(0.5,0.5)
#	texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
#	texture_rect.get_parent().rect_min_size = texture_rect.rect_size * texture_rect.rect_scale
#	texture_rect.get_parent().rect_size = texture_rect.rect_size * texture_rect.rect_scale
	cfc.all_loaded = true
	get_node("%VersionLabel").text = "v. " + CFConst.GAME_VERSION + " (" + UI44.t("MENU_CARD_COUNT", "%d cards") % cfc.count_unique_cards() + ")"
	gameData.play_music("menu")
	_update_dev_indicator()
	var _recovery = _progress_recovery_notice()
	check_for_new_release()

	#test suite requested from the command line (see TestShards.gd)
	var shards = cfc.get_test_shards()
	if shards.run_tests and !shards.autostart_done:
		shards.autostart_done = true
		#workers are started once the card database cache is up to date,
		#so they only read it
		shards.start_workers()
		call_deferred("_start_test_run", shards.filters)

	debug_stuff()	


func check_for_new_release():
	http_request = HTTPRequest.new()
	add_child(http_request)	
	http_request.connect("request_completed", self, "_version_check_completed")	
	var url = CFConst.VERSION_CHECK_URL
	var error = http_request.request(url)
	
	if error != OK:
		network_error("Couldn't check for latest release", false)
		return
		
	yield(get_tree(), "idle_frame")
	yield(self, "release_check_completed")
	remove_child(http_request)
	http_request.queue_free()	

func _version_check_completed(result, response_code, headers, body):
	var latest_release_data = {}
	if result != HTTPRequest.RESULT_SUCCESS:
		network_error("Couldn't check for version update", false)

	else:
		var content = body.get_string_from_utf8()

		var json_result:JSONParseResult = JSON.parse(content)
		if (json_result.error != OK):
			network_error("Couldn't check for version update", false)
		else:
			var json_data = json_result.result
			if typeof(json_data) == TYPE_ARRAY and json_data:
				latest_release_data = json_data[0]
			else:
				if typeof(json_data) == TYPE_DICTIONARY and json_data:
					var msg = json_data.get("message", "")
					if msg:
						#github error. we skip this error to not frighten the user
						emit_signal("release_check_completed")
						return	
				network_error("Couldn't check for version update", false)
	
	if latest_release_data:
		var version = latest_release_data.get("tag_name", "")
		var is_newer = cfc.v1_newer_than_v2(version, CFConst.GAME_VERSION)
		if is_newer:
			message_newer_version_available(version)

	emit_signal("release_check_completed")	

func message_newer_version_available(version):
	v_folder_label.bbcode_text = "[color=green]New Version " + version + " available. [/color][color=aqua][url=" + CFConst.GITHUB_URL + "]Download Page[/url][/color]"


func create_default_folders():
	var dir = Directory.new()
	for folder in ["Sets", "Sets_fanmade", "Decks", "Saves", "Saves/current_game", "Music", "Sfx", "Gfx", "cache", "Mods"]:
		dir.make_dir_recursive("user://" + folder + "/")

func download_music():
	if WCUtils.file_exists("music.zip"):
		return ""
	
	var music_url = serverConfig.get_server_url(CFConst.SERVER_RESOURCES_URL) + "music.zip"	
	var urls = PoolStringArray([music_url])
	fileDownloader.start_download(urls)
	return music_url

func start_images_dl():
	#if cfc.get_setting("dl_cards_at_startup"):
	gameData.cardImageDownloader.load_pending_images()
	
	#we run this step here right after load_pending_images
	#because load_pending_images is a heavy, blocking call
	#we've had issues on Nintendo Switch where music.zip wouldn't download:
	#the http request would timeout because of load_pending_images blocking everything and delaying http sync
	var needs_music_download = download_music()	
	if needs_music_download:
		set_info_text("Downloading Music/Sfx")
	var dl_stats = gameData.cardImageDownloader.get_stats()
	var remaining = dl_stats["remaining"]
	if remaining:
		if needs_music_download:
			set_info_text("Downloading assets")
		else:
			set_info_text("Downloading images")
#		var dialog:AcceptDialog = AcceptDialog.new()
#		dialog.window_title = "Image Download"
#		dialog.set_text(str(remaining) + " card images will be downloaded in the background.\nYou can play while this happens.\nMake sure you have an internet connection enabled")
#		dialog.connect("modal_closed", self, "_all_downloads_completed")
#		dialog.get_close_button().connect("pressed", self, "_all_downloads_completed")
#		dialog.connect("confirmed", self, "_all_downloads_completed")
#		add_child(dialog)
#		dialog.popup_centered()			

	_all_downloads_completed()
	
func _sets_download_completed():
	#database download is complete, we load all sets then start the images
	set_info_text("Loading/caching card objects. This can take a while...")
	yield(get_tree(), "idle_frame")
	load_cards_database()

func load_cards_database():
	cfc.load_cards_database()
	if cfc.scripts_loading:
		yield(cfc,"scripts_loaded")

	if (_loading_error):
		return	
	set_info_text("Checking for missing images/assets...")	
	yield(get_tree(), "idle_frame")	
	start_images_dl()

func _process(delta):
	var dl_info = get_node("%DownloadInfo")
	var dl_stats = gameData.cardImageDownloader.get_stats()
	if dl_stats.get("high_priority_error_msg"):
		dl_info.visible = true
		dl_info.text = dl_stats.get("high_priority_error_msg")	
	elif dl_stats["remaining"] > 0:
		dl_info.visible = true
		dl_info.text = "image downloads: " + str(dl_stats["remaining"]) +\
		 " remaining. (OK: " + str(dl_stats["downloaded_ok"]) + ", ERR: " +\
		  str(dl_stats["download_errors"]) + ") - " + dl_stats["current_url"]
	elif dl_stats["local_convert_remaining"] > 0:
		dl_info.visible = true
		dl_info.text = "local image conversion: " + str(dl_stats["local_convert_remaining"]) +\
		 " remaining. (OK: " + str(dl_stats["local_converted_ok"]) + ", ERR: " +\
		  str(dl_stats["local_converted_error"]) + ") - " + dl_stats["current_local_path"]	
	else:
		dl_info.visible = false
		dl_info.text = ""
		
	if (_loading_error):
		return
	
	if _load_status == LOAD_STATUS.NOT_STARTED:	
		_load_status = LOAD_STATUS.IN_PROGRESS
		if cfc.game_settings.get("load_cards_online", true):
			download_database()
		else:
			_load_status = LOAD_STATUS.COMPLETE
			_all_downloads_completed()

	if cfc._cards_loaded <  cfc._total_cards :
		#warning-ignore:INTEGER_DIVISION
		var percent_loaded:int = (100*cfc._cards_loaded) / cfc._total_cards
		set_info_text(_loading_text_prefix +  str(percent_loaded) + "%")
	
	if 	_next_scene_counter:
		_next_scene_counter-=1
		if !_next_scene_counter:
			var new_scene = _next_scene
			_next_scene = ""
			get_tree().call_deferred("change_scene", new_scene)	
	
func _one_download_completed():
	if (_loading_error):
		return
			
	set_info_text(_loading_text_prefix +  str(_current_percent) + "% - " + _current_url)

func on_button_pressed(_button_name : String) -> void:
	match _button_name:
		"Continue":
			_on_continue_pressed()
		"SinglePlayer":
			#NEW GAME: the single player team selection (heroes, decks, villain)
			# warning-ignore:return_value_discarded
			next_scene(CFConst.PATH_CUSTOM + 'lobby/TeamSelection.tscn')
		"Collection":
			get_tree().change_scene(CFConst.PATH_CUSTOM + 'menus/CollectionMenu.tscn')
		"Developer":
			$DeveloperMenu.show_me($Main)
		"Multiplayer":		
			get_tree().change_scene(CFConst.PATH_CUSTOM + 'menus/MultiplayerMenu1.tscn')
		"DeckBuilder":		
			get_tree().change_scene(CFConst.PATH_CUSTOM + 'deckbuilder/DeckManagement.tscn')
		"Credits":
			get_tree().change_scene(CFConst.PATH_CUSTOM + 'menus/Credits.tscn')
		"Options":
			show_options()

		"Exit":
			if cfc.get_internal_setting("exit_is_toggle_fullscreen"):
				cfc.set_fullscreen(!OS.is_window_fullscreen())
			else:
				if _loading_error:
					cfc.clear_cards_cache()				
				exit()

# ---------------------------------------------------------------- UI 5-2
# CONTINUE: the battle in progress at once (no list). The backup of the same
# battle (its last save unreadable): a short notice first. A save that can't
# be continued: the button is hidden, the reason is in the footer
func _on_continue_pressed():
	var found = ContinueGame.get_status()
	match found["status"]:
		"ok":
			_start_continue(found)
		"recovered_backup":
			_continue_found = found
			ContinueNotice.show_notice(self, "CONTINUE_TITLE", "CONTINUE_RECOVERED_TEXT", "CONTINUE_TITLE",
					self, "_start_continue_found", $Main)
		_:
			ContinueNotice.show_notice(self, "CONTINUE_ERROR_TITLE", ContinueNotice.status_text(found["status"]),
					"", null, "", $Main)
			_show_buttons()
			_layout_ui44_buttons()

var _continue_found := {}
func _start_continue_found():
	_start_continue(_continue_found)

func _start_continue(found: Dictionary):
	_continue_found = {}
	get_node("%LoadingPanel").visible = true
	#(the loading panel is drawn before the scene changes)
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	var result = ContinueGame.start(found)
	if !result["ok"]:
		get_node("%LoadingPanel").visible = false
		ContinueNotice.show_notice(self, "CONTINUE_ERROR_TITLE", ContinueNotice.status_text(result["status"]),
				"", null, "", $Main)

# a continue save that can't be used (unreadable without backup, newer
# version, missing cards): kept on disk, said in the footer
var _continue_problem := ""
func _show_continue_problem():
	var status = ContinueGame.get_status()["status"]
	_continue_problem = ContinueNotice.status_text(status) if status in ContinueNotice.STATUS_TEXTS else ""
	if _continue_problem:
		display_folder_info()

func show_options(subpage = ""):
	$OptionsMenu.show_me($Main, subpage)

func exit():
	get_tree().quit()

func next_scene(scene_path):
	get_node("%LoadingPanel").visible = true
	_next_scene_counter = 2
	_next_scene = scene_path

func resize():
#	var stretch_mode = cfc.get_screen_stretch_mode()
#	if stretch_mode != SceneTree.STRETCH_MODE_VIEWPORT:
#		return	
	var target_size = get_viewport().size / cfc.screen_scale
	if target_size.x > CFConst.LARGE_SCREEN_WIDTH and texture_rect.visible:
		#loading a higher res title screen
		texture_rect.texture = load("res://assets/icons/title.png")
		texture_rect.rect_min_size = Vector2(1616, 604)
		texture_rect.rect_size = texture_rect.rect_min_size


	#(the footer: status / errors on the left, fills what the links leave)
	v_folder_label.rect_min_size.x = 600
	self.margin_right = target_size.x
	self.margin_bottom = target_size.y
	self.rect_size = target_size
	$Main.rect_size = target_size
	$Main/CenterContainer.rect_size = target_size
	$Main/CenterContainer/LoadingPanel/ColorRect.rect_min_size = target_size
	$Main/CenterContainer/LoadingPanel/ColorRect.rect_size = target_size
	$Main/CenterContainer/LoadingPanel.rect_min_size = target_size
	$Main/CenterContainer/LoadingPanel.rect_size = target_size

func _file_downloaded(url, filename):
	if "music.zip" in url:
		set_info_text("Music/Sfx Downloaded")
	else:
		display_folder_info()

func _on_FolderLabel_meta_clicked(meta):
	# `meta` is of Variant type, so convert it to a String to avoid script errors at run-time.
	OS.shell_open(str(meta))


func _on_LinkButton_pressed():
	OS.shell_open("https://wololo.net/warnel-chawpiovs-changelog/")


#(developer menu, Tests) if test list exists, runs the test suite single threaded for more visual control,
#otherwise
#runs the sanity test suite in parallel instances (see TestShards.gd);
#the other choices of the developer menu run in this window
func _on_Tests_pressed(test_filters = ["sanity"]):
	if !_dev_available():
		return
	var file:File = File.new()
	if file.file_exists("res://Test/_tests.txt") or test_filters != ["sanity"]:
		_start_test_run(test_filters, false)
	else:	
		var shards = cfc.get_test_shards()
		shards.setup_parallel_run(shards.default_instance_count(), test_filters)
		shards.start_workers()
		_start_test_run(test_filters)

func _start_test_run(test_filters:Array, parallelized = true):
	if parallelized:
		#parallel run: each instance takes a quarter of the screen
		cfc.get_test_shards().apply_window_layout()
	gameData.init_1player()
	var hd = HeroDeckData.new()
	hd.set_hero_id("01001a")
	hd.load_deck_data_from_local_id(5)
	gameData.set_team_data({1: hd})

	var launch_data = {
		"scheme_id" : "01097a", 
		"modular_encounters":["bomb_scare"],
		"expert_mode": false,
		"scenario_options": { "testsuite" : test_filters},
	}	
	
	gameData.set_scenario_data(launch_data)
	get_tree().change_scene(CFConst.PATH_CUSTOM + 'menus/GetReady.tscn')
	self.queue_free()


# ---------------------------------------------------------------- UI 4-4
# The main menu of the approved A design (ui44_design_pack/mockups/
# 01_main_menu.png): background with the city and gold corners, the
# MARVEL CHAMPIONS text logo (Bangers, gold offset), the unofficial notice
# between two gold lines, the menu buttons in the skinned style (760 wide,
# 90 high, 15 apart; smaller when the conditional buttons are shown) and the
# footer links on the right. Every button, condition and signal is the
# scene's own (nothing added or removed).
const UI44_BUTTON_W := 760
#UI 4-4-1: the logo 1.35x the size of UI 4-4 (104 -> 140 px), the buttons a
#little lower so that the whole column still fits above the footer
const UI44_LOGO_PX := 140
const UI44_BUTTON_H := 84
const UI44_BUTTON_GAP := 15

func _apply_ui44() -> void:
	add_stylebox_override("panel", UI44.background_box("main"))
	main_title.add_font_override("font", UI44.font("logo", UI44_LOGO_PX))
	main_title.add_color_override("font_color", UI44.IVORY)
	main_title.add_color_override("font_color_shadow", UI44.GOLD)
	main_title.add_constant_override("shadow_offset_x", -12)
	main_title.add_constant_override("shadow_offset_y", 4)
	main_title.add_constant_override("shadow_as_outline", 0)
	var subtitle = get_node("%SubtitleLabel")
	subtitle.add_font_override("font", UI44.body_font(28))
	subtitle.add_color_override("font_color", UI44.MUTED)
	subtitle.rect_min_size.y = 44
	if !subtitle.is_connected("draw", self, "_draw_subtitle_lines"):
		subtitle.connect("draw", self, "_draw_subtitle_lines", [subtitle])
	var vbox = $Main/CenterContainer/VBox
	vbox.add_constant_override("separation", 8)
	$Main/CenterContainer/VBox/Spacer.rect_min_size.y = 22
	v_buttons.rect_min_size.x = UI44_BUTTON_W
	if !vbox.has_node("UI44BottomSpacer"):
		var bottom = Control.new()
		bottom.name = "UI44BottomSpacer"
		bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bottom.rect_min_size.y = 96
		vbox.add_child(bottom)
	_layout_ui44_buttons()
	#footer: links and version on the right, quiet
	for link in ["Developer", "Credits"]:
		UI44.style_link(get_node("%" + link), 24)
	var whats_new = get_node("%LinkButton")
	whats_new.add_font_override("font", UI44.body_font(24))
	whats_new.add_color_override("font_color", UI44.MUTED)
	whats_new.add_color_override("font_color_hover", UI44.GOLD)
	whats_new.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	var version = get_node("%VersionLabel")
	version.add_font_override("font", UI44.body_font(24))
	version.add_color_override("font_color", UI44.MUTED)
	#separators between the visible footer entries
	var right = get_node("%RightInfo")
	right.add_constant_override("separation", 14)
	for after in ["Developer", "Credits", "LinkButton"]:
		var sep_name = "UI44Sep" + after
		if right.has_node(sep_name):
			continue
		var sep = Label.new()
		sep.name = sep_name
		sep.text = "|"
		sep.add_font_override("font", UI44.body_font(24))
		sep.add_color_override("font_color", Color(UI44.GOLD.r, UI44.GOLD.g, UI44.GOLD.b, 0.7))
		sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		right.add_child(sep)
		right.move_child(sep, get_node("%" + after).get_index() + 1)
	_update_footer_separators()
	for label in ["FolderLabel", "DownloadInfo"]:
		get_node("%" + label).add_font_override("normal_font", UI44.body_font(18))
	get_node("%DevIndicator").add_font_override("font", UI44.body_font(20))

func _draw_subtitle_lines(subtitle: Label) -> void:
	var font = subtitle.get_font("font")
	var text_w = font.get_string_size(subtitle.text).x
	var y = subtitle.rect_size.y / 2.0
	var mid = subtitle.rect_size.x / 2.0
	var gap = text_w / 2.0 + 40
	var line_w = 330.0
	var color = Color(UI44.GOLD.r, UI44.GOLD.g, UI44.GOLD.b, 0.75)
	subtitle.draw_line(Vector2(mid - gap - line_w, y), Vector2(mid - gap, y), color, 2.0)
	subtitle.draw_line(Vector2(mid + gap, y), Vector2(mid + gap + line_w, y), color, 2.0)

#the menu buttons: 90 high when they fit (6 entries), smaller with the
#conditional ones (continue, multiplayer off...), never under the footer
func _layout_ui44_buttons() -> void:
	var visible_count = 0
	for button in v_buttons.get_children():
		if button is BaseButton and button.visible:
			visible_count += 1
	var h = UI44_BUTTON_H
	var gap = UI44_BUTTON_GAP
	if visible_count > 6:
		h = 76
		gap = 12
	v_buttons.add_constant_override("separation", gap)
	for button in v_buttons.get_children():
		if button is BaseButton:
			button.rect_min_size = Vector2(UI44_BUTTON_W, h)
			UI44.style_button(button, "normal", UI44.MAIN_BUTTON_PX, h)
	_update_footer_separators()

func _update_footer_separators() -> void:
	var right = get_node("%RightInfo")
	var shown = []
	for child in right.get_children():
		if child.name.begins_with("UI44Sep"):
			continue
		if child.visible:
			shown.append(child.name)
	for after in ["Developer", "Credits", "LinkButton"]:
		var sep = right.get_node_or_null("UI44Sep" + after)
		if sep:
			var index = shown.find(after)
			sep.visible = index >= 0 and index < shown.size() - 1
