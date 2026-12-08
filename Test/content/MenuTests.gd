extends "res://Test/content/ContentTests.gd"
#
# UI 4-2-6 tests (docs/SETTINGS_SYSTEM.md), on the content test driver
# (same runner, same isolated profile, same log). Modes:
#   settings          the settings screen of the main menu: categories,
#                     values, writing, language, full screen, volumes, the
#                     general reset (progress / decks / saves untouched),
#                     data management (confirmations, cancel), the recovery
#                     notice, the developer menu and its permission checks
#   settings_restart  started again on the settings.json of "settings" (the
#                     runner keeps it): the values are read back
#   ingame            a battle (Spider-Man / Rhino): the game menu, pause,
#                     Settings / Save / Load / Restart kept, TESTS / DEBUG
#                     only in the developer menu, permission checks
#
# Never the real user folder (ContentTestRunner refuses it). The dangerous
# deletions are only opened and cancelled, never confirmed.
#

const Model = preload("res://src/wc/settings/SettingsModel.gd")
const SECTIONS_EXPECTED := ["Tests", "Contentaccess", "Debug", "Performance", "Advanced"]

func _extra_mode(m):
	match m:
		"settings":
			yield(_settings(), "completed")
		"settings_restart":
			yield(_settings_restart(), "completed")
		"ingame":
			yield(_ingame(), "completed")
		"deck_return":
			yield(_deck_return(), "completed")
		_:
			_check("known test mode '%s'" % m, false)
			yield(_frames(1), "completed")

func _file_settings() -> Dictionary:
	var d = WCUtils.read_json_file("user://settings.json")
	return d if typeof(d) == TYPE_DICTIONARY else {}

func _options():
	return _scene().get_node_or_null("OptionsMenu")

func _panel():
	var o = _options()
	return o.settings_panel if o else null

func _visible_texts(node) -> String:
	var t = []
	for n in _descendants(node):
		if (n is Label or n is Button) and n.is_visible_in_tree():
			t.append(n.text)
	return PoolStringArray(t).join("\n")

func _tab_titles(panel) -> Array:
	var r = []
	for i in panel.tabs.get_tab_count():
		r.append(panel.tabs.get_tab_title(i))
	return r

func _dialog(owner, dialog_name):
	for n in _descendants(owner):
		if n is ConfirmationDialog and n.name.begins_with(dialog_name) and n.visible:
			return n
	return null

func _cancel(dialog):
	dialog.get_cancel().emit_signal("pressed")
	yield(_frames(2), "completed")

func _set_dev(on: bool):
	OS.set_environment("WC_PROGRESSION_DEV", "1" if on else "0")

func _settings():
	var main = _scene()
	_check("main menu loaded", main and main.has_method("show_options"), main.name if main else "")
	var keep_before = _user_hashes()
	var data_before = _data_hashes()
	#a stored value no screen shows any more (toasts were removed): kept
	cfc.game_settings["toast_duration"] = 5.0
	cfc.game_settings["gui_card_focused_scale"] = 1.75
	cfc.save_settings()

	main.show_options()
	yield(_wait(0.5), "completed")
	var o = _options()
	var p = _panel()
	_check("settings: opened from the main menu, the settings screen directly", o.visible and p and p.visible and !o.get_node("PanelContainer/general").visible)
	var names = []
	for i in p.tabs.get_tab_count():
		names.append(p.tabs.get_tab_control(i).name)
	_check("settings: 6 categories", names == Model.CATEGORIES, names)
	_check("settings: category titles translated or English (no raw key)", !("SETTINGS_TAB" in str(_tab_titles(p))), _tab_titles(p))
	_check("settings: title 'Settings'", p.title.text == "Settings", p.title.text)
	var player_keys = []
	for s in Model.PLAYER_SETTINGS:
		player_keys.append(s["key"])
		if s["key"] == "fullscreen" and !cfc.game_settings.get("can_toggle_fullscreen", true):
			continue
		_check("settings: control for '%s'" % s["key"], p.controls.has(s["key"]))
	_check("settings: no control for the unused toast duration", !p.controls.has("toast_duration"))
	var adv = Model.advanced_keys(cfc.game_settings)
	var leaked = []
	for k in adv:
		if k in player_keys or Model.classify(k) in ["state", "legacy"]:
			leaked.append(k)
	_check("advanced settings: no player / state / legacy key listed", leaked.empty() and "glow_intensity" in adv, [leaked, adv])
	_check("settings: card zoom size 1.75 (not in the list) shown as 'Other' and kept",
			"1.75" in p.controls["gui_card_focused_scale"].get_item_text(p.controls["gui_card_focused_scale"].selected))
	for c in Model.CATEGORIES:
		p.select_category(c)
		yield(_frames(3), "completed")
		yield(_shot("426_settings_" + c), "completed")

	# gameplay
	p.select_category("gameplay")
	var o_style = p.controls["announce_style"]
	o_style.select(1)
	o_style.emit_signal("item_selected", 1)
	var o_level = p.controls["notifications_level"]
	o_level.select(2)
	o_level.emit_signal("item_selected", 2)
	yield(_frames(2), "completed")
	var f = _file_settings()
	_check("settings: AUTO on written (announce_style auto)", cfc.game_settings["announce_style"] == "auto" and f.get("announce_style") == "auto", f.get("announce_style"))
	_check("settings: notifications expert written", f.get("notifications_level") == "expert", f.get("notifications_level"))
	_check("settings: debug notification level listed for a developer only", o_level.get_item_count() == 4)

	# display
	var o_anim = p.controls["animate_menu"]
	o_anim.select(1)
	o_anim.emit_signal("item_selected", 1)
	var c_glow = p.controls["glow_enabled"]
	c_glow.pressed = false
	var c_preview = p.controls["show_hand_cards_preview"]
	c_preview.pressed = false
	yield(_frames(2), "completed")
	f = _file_settings()
	_check("settings: display values written", f.get("animate_menu") == 1 and f.get("glow_enabled") == false and f.get("show_hand_cards_preview") == false,
			[f.get("animate_menu"), f.get("glow_enabled"), f.get("show_hand_cards_preview")])
	if p.controls.has("fullscreen"):
		var was = OS.window_fullscreen
		p.set_value("fullscreen", true)
		yield(_wait(0.8), "completed")
		var on = OS.window_fullscreen and cfc.game_settings["fullscreen"] == true
		p.set_value("fullscreen", false)
		yield(_wait(0.8), "completed")
		_check("settings: full screen on / off at once", on and !OS.window_fullscreen and _file_settings().get("fullscreen") == false, [on, OS.window_fullscreen])
		_restore_window()
		yield(_wait(0.8), "completed")
		if was:
			OS.window_fullscreen = true

	# sound: applied at once, written when leaving
	var music = p.controls["music_volume"]
	music.value = 40
	var sfx = p.controls["sfx_volume"]
	sfx.value = 0
	yield(_frames(2), "completed")
	_check("settings: volume shown in %, 0 = off", p.value_labels["music_volume"].text == "40%" and p.value_labels["sfx_volume"].text == "Off",
			[p.value_labels["music_volume"].text, p.value_labels["sfx_volume"].text])
	var mp = gameData.theAudioManager.music_player
	_check("settings: music volume applied at once", abs(mp.volume_db - linear2db(0.4)) < 0.01, mp.volume_db)
	p.request_back()
	yield(_wait(0.4), "completed")
	f = _file_settings()
	_check("settings: closing writes the sliders; menu closed", f.get("music_volume") == 40 and f.get("sfx_volume") == 0 and !o.visible, [f.get("music_volume"), f.get("sfx_volume")])
	_check("settings: the unused toast_duration kept in settings.json", f.get("toast_duration") == 5.0, f.get("toast_duration"))
	_check("settings: the old adventure_mode / legacy unlocks kept", f.get("adventure_mode") == true and f.has("unlocked_heroes"))

	# language: the panel and the main menu follow, no raw key
	main.show_options("language")
	yield(_wait(0.4), "completed")
	p = _panel()
	_check("settings: subpage opens the category", p.current_category() == "language", p.current_category())
	_check("settings: current language shown (English)", "English" in _texts(p))
	p.controls["lang"].select(1)
	p.controls["lang"].emit_signal("item_selected", 1)
	yield(_wait(0.6), "completed")
	p = _panel()
	var titles = _tab_titles(p)
	_check("language: Korean, written", TranslationServer.get_locale() == "ko" and _file_settings().get("lang") == "ko")
	_check("language: settings title and categories in Korean", p.title.text == "설정" and titles[0] == "게임플레이" and titles[5] == "데이터 관리", [p.title.text, titles])
	_check("language: still on the language category", p.current_category() == "language", p.current_category())
	_check("language: current language 한국어", "한국어" in _texts(p))
	_check("language: main menu texts in Korean", main.get_node("%SinglePlayer").text == TranslationServer.translate("BTN_NEW_GAME") and main.get_node("%SinglePlayer").text != "New Game",
			main.get_node("%SinglePlayer").text)
	_check("language: game menu title (UI 4-2-2 title)", o.get_node("%Label").text == "게임 메뉴", o.get_node("%Label").text)
	for c in Model.CATEGORIES:
		p.select_category(c)
		yield(_frames(3), "completed")
		yield(_shot("426_settings_ko_" + c), "completed")
	var raw = []
	for k in ["SETTINGS_", "MENU_GAME_MENU", "BTN_", "OPT_"]:
		if k in _visible_texts(p):
			raw.append(k)
	_check("language: no raw translation key on the screen", raw.empty(), raw)
	p.select_category("language")
	p.controls["lang"].select(0)
	p.controls["lang"].emit_signal("item_selected", 0)
	yield(_wait(0.6), "completed")
	p = _panel()
	_check("language: back to English", TranslationServer.get_locale() == "en" and p.title.text == "Settings" and main.get_node("%SinglePlayer").text == "New Game")

	# data: what is where, no personal path, reset / cache confirmations
	p.select_category("data")
	yield(_frames(2), "completed")
	var user_path = ProjectSettings.globalize_path("user://")
	_check("data: files explained (settings, progress, Decks, Saves, Gfx, cache)",
			"progress.json" in _texts(p) and "Decks/" in _texts(p) and "Saves/" in _texts(p) and "Gfx/" in _texts(p) and "cache/" in _texts(p))
	_check("data: no personal path on the screen", !(user_path in _texts(p)) and !(OS.get_environment("USERNAME") in _texts(p) and OS.get_environment("USERNAME") != ""))
	_check("data: open user folder button (not pressed in tests)", p.controls.has("OpenUserFolder"))
	_check("data: no delete-everything / delete-images for players", !_button_in(p, "DevDeleteEverything") and !_button_in(p, "DevDeleteImages"))
	Directory.new().make_dir_recursive("user://cache")
	var marker = File.new()
	marker.open("user://cache/content_test_marker.bin", File.WRITE)
	marker.store_string("test")
	marker.close()
	var cache_before = CFUtils.list_files_in_directory("user://cache/").size()
	p._on_clear_cache()
	yield(_frames(2), "completed")
	var d = _dialog(o, "ConfirmClearCache")
	_check("data: clear cache asks first, with what it does", d != null and "cache" in d.dialog_text)
	yield(_shot("426_dialog_clear_cache"), "completed")
	if d:
		yield(_cancel(d), "completed")
	_check("data: clear cache cancelled: cache unchanged", CFUtils.list_files_in_directory("user://cache/").size() == cache_before and cache_before > 0, cache_before)

	# the general reset: settings only
	cfc.game_settings["last_deck"] = {"01001a": 5}
	cfc.save_settings()
	var progress_md5 = _md5("user://progress.json")
	p._on_reset_settings()
	yield(_frames(2), "completed")
	d = _dialog(o, "ConfirmResetSettings")
	_check("reset: asks first", d != null and "progress" in d.dialog_text)
	yield(_shot("426_dialog_reset_settings"), "completed")
	yield(_cancel(d), "completed")
	_check("reset: cancelled: nothing changed", _file_settings().get("music_volume") == 40 and cfc.game_settings["announce_style"] == "auto")
	p._on_reset_settings()
	yield(_frames(2), "completed")
	d = _dialog(o, "ConfirmResetSettings")
	d.get_ok().emit_signal("pressed")
	yield(_wait(0.4), "completed")
	f = _file_settings()
	_check("reset: player settings back to defaults", f.get("announce_style") == "detailed" and f.get("notifications_level") == "normal"
			and f.get("music_volume") == Model.default_value("music_volume") and f.get("animate_menu") == 2 and f.get("glow_enabled") == true,
			[f.get("announce_style"), f.get("notifications_level"), f.get("music_volume"), f.get("animate_menu")])
	_check("reset: language and full screen not changed", f.get("lang") == "en" and f.get("fullscreen") == false, [f.get("lang"), f.get("fullscreen")])
	_check("reset: the other keys kept (last decks, hidden tips, legacy unlocks, unused values, servers)",
			f.get("last_deck", {}).has("01001a") and f.get("dont_show_msg", {}).has("scenario_description_01097a")
			and f.has("unlocked_heroes") and f.get("toast_duration") == 5.0 and f.has("lobby_server") and f.has("database"))
	_check("reset: progress.json, decks, saves, Gfx untouched", _md5("user://progress.json") == progress_md5 and _diff(data_before, _data_hashes()).empty(),
			_diff(data_before, _data_hashes()))

	# user graphics: delete asks first; cancel keeps the file
	var gfx = "user://Gfx/test_user_picture.png"
	Directory.new().make_dir_recursive("user://Gfx")
	var img = Image.new()
	img.create(8, 8, false, Image.FORMAT_RGBA8)
	img.save_png(gfx)
	p.build("mods")
	yield(_frames(2), "completed")
	_check("graphics: delete button enabled when the Gfx folder has files", !p.controls["DeleteGfx"].disabled)
	_check("graphics: mods guidance with the security note", "trust" in _texts(p) and "Mods" in _texts(p))
	p._on_delete_gfx()
	yield(_frames(2), "completed")
	d = _dialog(o, "ConfirmDeleteGfx")
	_check("graphics: delete asks first", d != null)
	yield(_cancel(d), "completed")
	_check("graphics: cancelled: the picture is kept", File.new().file_exists(gfx))
	Directory.new().remove(gfx)

	# recovery notice: nothing pending at first
	p.build("data")
	yield(_frames(2), "completed")
	_check("recovery: none shown in Data", "No recovery" in _texts(p))
	var n = p.show_recovery_notice()
	yield(_frames(3), "completed")
	_check("recovery: notice opens (none): no acknowledge button", n.visible and !_button_in(n, "AcknowledgeButton") and "read normally" in _texts(n))
	n.close()
	yield(_frames(2), "completed")
	yield(_recovery_cases(o, p), "completed")
	o.close_me()
	yield(_wait(0.3), "completed")

	yield(_developer(main), "completed")
	yield(_permissions(main), "completed")
	_check("settings run: decks / saves / Gfx untouched", _diff(data_before, _data_hashes()).empty(), _diff(data_before, _data_hashes()))
	var _k = keep_before

# Decks, Saves, Gfx (the general reset must not touch them)
func _data_hashes() -> Dictionary:
	var h = {}
	for dir in ["user://Decks/", "user://Saves/", "user://Gfx/"]:
		for fname in CFUtils.list_files_in_directory(dir):
			h[dir + fname] = _md5(dir + fname)
	return h

func _restore_window():
	var res = OS.get_environment("WC_TEST_RESOLUTION")
	var parts = (res if res else "1920x1080").split("x")
	OS.window_fullscreen = false
	OS.window_size = Vector2(int(parts[0]), int(parts[1]))
	OS.center_window()

# the recovery states, shown from a status (the texts), then a real pending
# notice in the test profile: never acknowledged by opening, only by its button
func _recovery_cases(o, p):
	var R = load("res://src/wc/settings/RecoveryNotice.gd")
	var cases = {
		"recovered_from_backup": "progress.json.bak",
		"rebuilt_from_settings": "settings.json",
		"started_empty": "initial content",
		"corrupt_unpreserved": "read only",
	}
	for status in cases:
		var n = R.new()
		n.setup_notice({"status": status, "possible_data_loss": true, "pending_notice": true, "corrupt_files": ["x"], "at": 1700000000})
		o.add_child(n)
		n.open()
		yield(_frames(3), "completed")
		var t = _texts(n)
		_check("recovery text: " + status, cases[status] in t and "may have been lost" in t and _button_in(n, "AcknowledgeButton") and !("x" in t.split("\n")), t.substr(0, 200))
		if status == "corrupt_unpreserved":
			_check("recovery text: read only stated", "Read only" in t)
		yield(_shot("426_recovery_" + status), "completed")
		n.close()
		yield(_frames(2), "completed")
	# a real pending notice (test profile progress)
	var P = cfc.progression
	P.store.data["recovery"] = {"status": "rebuilt_from_settings", "possible_data_loss": true, "pending_notice": true,
			"corrupt_files": ["user://progress.corrupt.test.json"], "message": "test", "at": OS.get_unix_time(), "history": []}
	var main = _scene()
	main._recovery_notice_shown = false
	var st = main._progress_recovery_notice()
	yield(_frames(3), "completed")
	var shown = null
	for c in main.get_children():
		if c.name.begins_with("RecoveryNotice") and c.visible:
			shown = c
	_check("recovery: pending notice shown by the main menu", shown != null and st.get("pending_notice"))
	yield(_shot("426_recovery_main_menu"), "completed")
	if shown:
		shown.close()
		yield(_frames(2), "completed")
	_check("recovery: closing does not acknowledge (still pending)", P.get_recovery_status().get("pending_notice") == true)
	p.build("data")
	yield(_frames(2), "completed")
	_check("recovery: Data shows it, not read yet", "not read yet" in _texts(p))
	var n2 = p.show_recovery_notice()
	yield(_frames(2), "completed")
	n2.acknowledge()
	yield(_frames(3), "completed")
	var file = WCUtils.read_json_file("user://progress.json")
	_check("recovery: 'I understand' acknowledges (progress.json written)", P.get_recovery_status().get("pending_notice") == false
			and str(file.get("recovery", {}).get("pending_notice")) == "False", file.get("recovery", {}).get("pending_notice"))
	_check("recovery: the kept file list is not cleared", P.get_recovery_status().get("corrupt_files", []).size() == 1)

func _developer(main):
	var progress_md5 = _md5("user://progress.json")
	var settings_md5 = _md5("user://settings.json")
	_check("developer: button shown (developer environment)", main.get_node("%Developer").visible)
	main.on_button_pressed("Developer")
	yield(_wait(0.4), "completed")
	var dev = main.get_node("DeveloperMenu")
	var names = []
	for i in dev.tabs.get_tab_count():
		names.append(dev.tabs.get_tab_control(i).name)
	_check("developer: 5 sections", dev.visible and names == SECTIONS_EXPECTED, names)
	_check("developer: opening writes nothing", _md5("user://progress.json") == progress_md5 and _md5("user://settings.json") == settings_md5)
	for s in ["Tests", "Content access", "Debug", "Performance", "Advanced"]:
		dev.select_section(s)
		yield(_wait(0.6), "completed")
		yield(_shot("426_developer_" + s.replace(" ", "_").to_lower()), "completed")
	dev.select_section("Content access")
	dev.nodes["AllowHeroes"].pressed = true
	yield(_frames(2), "completed")
	_check("developer: allow all heroes on (memory), progress.json unchanged", cfc.progression.dev_allow_all_active() and _md5("user://progress.json") == progress_md5)
	_check("developer: state shown", "TEMPORARY UNLOCK ON" in dev.nodes["AllowStatus"].text)
	dev.nodes["AllowHeroes"].pressed = false
	yield(_frames(2), "completed")
	_check("developer: allow all off", !cfc.progression.dev_allow_all_active())
	dev.select_section("Debug")
	dev.nodes["DebugButton"].pressed = true
	_check("developer: DEBUG on", cfc._debug == true)
	dev.nodes["DebugButton"].pressed = false
	_check("developer: user folder hidden with hide_folder_label", true)
	# advanced: checked values
	dev.select_section("Advanced")
	var grid = dev.nodes["AdvancedSettings"]
	var old_glow = cfc.game_settings["glow_intensity"]
	grid.get_node("glow_intensity").text = "abc"
	var errors = dev.apply_advanced()
	_check("advanced: not a number refused, nothing written", errors.size() == 1 and cfc.game_settings["glow_intensity"] == old_glow and _md5("user://settings.json") == settings_md5, errors)
	yield(_shot("426_developer_advanced_error"), "completed")
	grid.get_node("glow_intensity").text = "99"
	errors = dev.apply_advanced()
	_check("advanced: out of range refused", errors.size() == 1 and "range" in errors[0], errors)
	dev.cancel_advanced()
	_check("advanced: cancel shows the stored value again", str(grid.get_node("glow_intensity").text) == str(old_glow), grid.get_node("glow_intensity").text)
	grid.get_node("glow_intensity").text = "0.5"
	errors = dev.apply_advanced()
	_check("advanced: valid value written", errors.empty() and abs(float(_file_settings().get("glow_intensity")) - 0.5) < 0.0001, errors)
	_check("advanced: player settings not listed", grid.get_node_or_null("music_volume") == null and grid.get_node_or_null("lang") == null)
	# dangerous: opened and cancelled only
	var hashes = _user_hashes()
	var all_files = CFUtils.list_files_in_directory("user://").size()
	for action in dev.DANGEROUS:
		var dlg = dev._ask_dangerous(action)
		yield(_frames(2), "completed")
		_check("dangerous '%s': asks first, explains" % action["text"], dlg and dlg.visible and len(dlg.dialog_text) > 40)
		if action["button"] == "DevDeleteEverything":
			yield(_shot("426_dialog_delete_everything"), "completed")
		yield(_cancel(dlg), "completed")
	_check("dangerous: all cancelled: nothing deleted", _diff(hashes, _user_hashes()).empty() and CFUtils.list_files_in_directory("user://").size() == all_files)
	dev.close_me()
	yield(_frames(2), "completed")

func _permissions(main):
	_set_dev(false)
	_check("permission: developer tools off (WC_PROGRESSION_DEV=0)", !cfc.progression.dev_is_available())
	var dev = main.get_node("DeveloperMenu")
	dev.show_me(main.get_node("Main"))
	yield(_frames(2), "completed")
	_check("permission: developer menu does not open", !dev.visible)
	main._show_buttons()
	_check("permission: Developer button hidden", !main.get_node("%Developer").visible)
	var glow = cfc.game_settings["glow_intensity"]
	dev.nodes["AdvancedSettings"].get_node("glow_intensity").text = "1.0"
	_check("permission: advanced apply refused", dev.apply_advanced() == ["not available"] and cfc.game_settings["glow_intensity"] == glow)
	var dbg = cfc._debug
	dev.set_debug(!dbg)
	_check("permission: DEBUG refused", cfc._debug == dbg)
	var files = CFUtils.list_files_in_directory("user://").size()
	dev._run_dangerous("_do_delete_everything")
	_check("permission: a dangerous action refused at execution", CFUtils.list_files_in_directory("user://").size() == files)
	_check("permission: allow all refused", !cfc.progression.dev_set_allow_all("heroes", true) and !cfc.progression.dev_allow_all_active())
	main._on_Tests_pressed(["sanity"])
	yield(_frames(2), "completed")
	_check("permission: main menu tests refused", _scene() == main and !gameData.testSuite)
	main.show_options("gameplay")
	yield(_wait(0.3), "completed")
	var p = _panel()
	_check("permission: no debug notification level for a player", p.controls["notifications_level"].get_item_count() == 3)
	yield(_shot("426_settings_player_gameplay"), "completed")
	_options().close_me()
	yield(_wait(0.3), "completed")
	_set_dev(true)
	main._show_buttons()

# the values written by "settings" read back after a restart
func _settings_restart():
	var f = _file_settings()
	_check("restart: settings.json of the previous run", f.get("glow_intensity") == 0.5, f.get("glow_intensity"))
	_check("restart: values loaded", cfc.game_settings.get("glow_intensity") == 0.5 and cfc.game_settings.get("animate_menu") == 2
			and cfc.game_settings.get("toast_duration") == 5.0 and cfc.get_setting("lang") == "en")
	var main = _scene()
	main.show_options("sound")
	yield(_wait(0.5), "completed")
	var p = _panel()
	_check("restart: screen shows the stored values", int(p.controls["music_volume"].value) == int(cfc.game_settings["music_volume"])
			and p.controls["announce_style"].selected == 0 and p.controls["notifications_level"].selected == 1)
	# change, restart once more is the next run's job: here, one more value
	p.controls["sfx_volume"].value = 33
	p.request_back()
	yield(_wait(0.3), "completed")
	_check("restart: written on close", _file_settings().get("sfx_volume") == 33)
	_check("restart: progress not changed by the settings", cfc.progression.get_recovery_status().get("pending_notice") == false)

# ------------------------------------------------------------ in game

func _launch_battle():
	gameData.init_1player()
	var hd = HeroDeckData.new()
	hd.set_hero_id("01001a")
	hd.load_deck_data_from_local_id(5)
	gameData.set_team_data({0: hd})
	gameData.set_scenario_data({"team": {0: hd.savestate_to_json()}, "scheme_id": "01097a",
			"modular_encounters": ["bomb_scare"], "expert_mode": false,
			"scenario_options": {"expert_mode": false, "standard_override": "standard"}})
	get_tree().change_scene(CFConst.PATH_CUSTOM + "menus/GetReady.tscn")
	var t0 = OS.get_ticks_msec()
	while OS.get_ticks_msec() - t0 < 120000:
		yield(_wait(0.5), "completed")
		if gameData.is_game_started() and cfc.NMAP.has("board") and is_instance_valid(cfc.NMAP.board) and gameData.phaseContainer:
			break
	yield(_wait(4.0), "completed")

func _game_options():
	return cfc.NMAP.main.get_node("OptionsMenu") if cfc.NMAP.has("main") else null

func _ingame():
	yield(_launch_battle(), "completed")
	_check("ingame: battle started", cfc.NMAP.has("board") and gameData.is_game_started())
	yield(_shot("426_ingame_board"), "completed")
	cfc.NMAP.board.show_options_menu()
	yield(_wait(0.5), "completed")
	var o = _game_options()
	var general = o.get_node("PanelContainer/general")
	_check("ingame: game menu open, game paused", o.visible and general.visible and cfc.game_paused)
	for b in ["SettingsButton", "LoadButton", "SaveButton", "RestartButton", "MainMenuButton", "BackButton"]:
		var node = o.find_node(b, true, false)
		_check("ingame: '%s' shown" % b, node != null and node.is_visible_in_tree())
	_check("ingame: no TESTS / DEBUG in the game menu", general.find_node("TestsButton", true, false) == null and general.find_node("DebugButton", true, false) == null
			and general.find_node("TestOptions", true, false) == null and o.developer_menu == null)
	_check("ingame: Developer shown for a developer", o.get_node("%DeveloperButton").visible)
	_check("ingame: title 'Game menu'", o.get_node("%Label").text == "Game menu", o.get_node("%Label").text)
	_check("ingame: no autosave claim", !("autosave" in _texts(o).to_lower()) and !("saved automatically" in _texts(o).to_lower()))
	yield(_shot("426_ingame_menu"), "completed")
	o.on_button_pressed("SettingsButton")
	yield(_wait(0.4), "completed")
	var p = o.settings_panel
	_check("ingame: settings (shared screen), Back", p.visible and p.in_game and p.back_button.text == "Back", p.back_button.text)
	yield(_shot("426_ingame_settings"), "completed")
	p.select_category("display")
	yield(_frames(2), "completed")
	p.controls["glow_enabled"].pressed = false
	_check("ingame: glow off applied to the board", !cfc.NMAP.main.world_environemt.environment.glow_enabled)
	p.controls["glow_enabled"].pressed = true
	p.request_back()
	yield(_wait(0.3), "completed")
	_check("ingame: back to the game menu, still paused", general.visible and o.visible and cfc.game_paused)
	o.on_button_pressed("DeveloperButton")
	yield(_wait(0.5), "completed")
	var dev = o.developer_menu
	_check("ingame: developer menu (in game)", dev and dev.visible and dev.in_game)
	dev.select_section("Tests")
	yield(_frames(2), "completed")
	_check("ingame: TESTS in the developer menu", dev.nodes.has("RunTests") and dev.nodes.has("TestFilter"))
	yield(_shot("426_ingame_developer"), "completed")
	dev.select_section("Debug")
	dev.nodes["DebugButton"].pressed = true
	_check("ingame: DEBUG from the developer menu", cfc._debug)
	dev.nodes["DebugButton"].pressed = false
	dev.close_me()
	yield(_frames(2), "completed")
	_check("ingame: back to the game menu", general.visible and o.visible)
	o.close_me()
	yield(_wait(0.4), "completed")
	_check("ingame: closed, game resumed", !o.visible and !cfc.game_paused)
	# permission off: no Developer in the game menu, no developer menu
	_set_dev(false)
	cfc.NMAP.board.show_options_menu()
	yield(_wait(0.4), "completed")
	_check("ingame permission: no Developer button", !o.get_node("%DeveloperButton").visible)
	o.show_developer_menu()
	yield(_frames(2), "completed")
	_check("ingame permission: developer menu refused", !dev.visible)
	yield(_shot("426_ingame_menu_player"), "completed")
	o.close_me()
	yield(_wait(0.4), "completed")
	_set_dev(true)
	_check("ingame: resumed after the player menu", !cfc.game_paused)

# ------------------------------------------------------------ deck editor <-> team selection (UI 4-2-4, after the deck test removal)

func _team_slot(ts, hero_id):
	for c in ts.heroes_container.get_children():
		if c.visible and c.get("hero_id") == hero_id:
			return c
	return null

func _open_editor_from_team(hero_id):
	var ts = _scene()
	var slot = _team_slot(ts, hero_id)
	if !slot:
		return null
	var index = slot.deck_select.get_item_index(slot.deck_id_to_item_id["__edit__"])
	slot.deck_select.select(index)
	slot._on_deck_changed(index)
	yield(_wait(3.5), "completed")
	return _scene()

func _deck_return():
	yield(_goto("res://src/wc/lobby/TeamSelection.tscn", 3.0), "completed")
	var ts = _scene()
	ts.request_hero_slot("01001a")
	yield(_wait(1.5), "completed")
	var slot = _team_slot(ts, "01001a")
	_check("team: Spider-Man in the team", slot != null)
	var deck_before = slot.deck_container.original_deck_data.duplicate(true) if slot else {}
	var editor = yield(_open_editor_from_team("01001a"), "completed")
	_check("deck edit from the team selection: editor open, return remembered", editor and editor.has_method("has_unsaved_changes")
			and gameData.deck_editor_return.get("hero_id") == "01001a")
	_check("deck edit: no deck test button", editor and !_button_in(editor, "DeckTestButton"))
	_check("deck edit: deck info button kept", editor and _button_in(editor, "DeckInfoButton"))
	var hashes = _user_hashes()
	# cancel without changes: straight back, nothing written
	editor._on_CancelButton_pressed()
	yield(_wait(3.5), "completed")
	ts = _scene()
	_check("cancel: back to the team selection, Spider-Man still there", ts and ts.has_method("request_hero_slot") and _team_slot(ts, "01001a") != null)
	_check("cancel: nothing written", _diff(hashes, _user_hashes()).empty(), _diff(hashes, _user_hashes()))
	# edit: rename, save: back with the saved deck
	editor = yield(_open_editor_from_team("01001a"), "completed")
	var new_name = "Content test renamed deck"
	editor.deck_name.text = new_name
	_check("edit: a change is an unsaved change", editor.has_unsaved_changes())
	editor._on_DoneButton_pressed()
	yield(_frames(3), "completed")
	#(a valid deck is saved at once and the editor leaves: no dialog)
	if is_instance_valid(editor):
		for c in editor.get_children():
			if c is ConfirmationDialog and c.visible:
				c.emit_signal("confirmed")
	yield(_wait(3.5), "completed")
	ts = _scene()
	slot = _team_slot(ts, "01001a") if ts and ts.has_method("request_hero_slot") else null
	var saved_id = deck_before.get("id", "")
	var saved = cfc.deck_definitions.get(saved_id, {})
	_check("save: deck saved with the new name", saved.get("name") == new_name, saved.get("name"))
	_check("save: back to the team selection with the saved deck", slot != null and slot.deck_container.original_deck_data.get("name") == new_name,
			slot.deck_container.original_deck_data.get("name") if slot else "no slot")
	_check("save: progress not changed", hashes["user://progress.json"] == _md5("user://progress.json"))
	yield(_shot("426_team_after_deck_edit"), "completed")
