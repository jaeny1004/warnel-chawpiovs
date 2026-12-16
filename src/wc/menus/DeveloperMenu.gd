#
# DeveloperMenu: the developer tools (UI 4-2-2, sections UI 4-2-6). Opened
# from the main menu ("Developer") and from the in-game menu ("Developer",
# menus/OptionsMenu.gd, in_game = true).
#
# Only where cfc.progression.dev_is_available() says so (a debug build run
# from the editor, or WC_PROGRESSION_DEV=1 in a debug build;
# WC_PROGRESSION_DEV=0 hides it): never in a release build. The check is
# made when the menu opens AND again in every action (a hidden button is
# not a protection).
#
# Sections:
#   Tests           the test suite (the former TESTS button / main menu TESTS)
#   Content access  temporary "allow all" heroes / villains / cards: in
#                   memory for this session, never written to progress.json;
#                   a battle played with it is not recorded
#   Debug           DEBUG (hidden cards, debug display), the in-game debug
#                   text box, the progress and recovery state (read only)
#   Performance     FPS, perf_profiling, the performance report
#   Advanced        the internal settings (checked values), the dangerous
#                   deletions (each with an explanation and a confirmation)
#
# Opening the menu reads only: progress.json is not written.
# Developer tool: English only, not translated.
#
extends Control
const MenusUI44 = preload("res://src/wc/ui/MenusUI44.gd")

signal run_tests_requested(filters)
signal allow_all_changed

const Model = preload("res://src/wc/settings/SettingsModel.gd")
const ContentUI = preload("res://src/wc/content/ContentUI.gd")
const RecoveryNotice = preload("res://src/wc/settings/RecoveryNotice.gd")

const SECTIONS := ["Tests", "Content access", "Debug", "Performance", "Advanced"]
const KINDS := {"AllowHeroes": "heroes", "AllowScenarios": "scenarios", "AllowCards": "cards"}
# the former in-game TESTS choices (OptionsMenu.tscn TestOptions)
const TEST_FILTERS := ["All -cant_repro", "Sanity", "Scenario", "All"]
const FONT_SIZE := 20

var in_game := false
var tabs: TabContainer = null
var nodes := {}
var _disabled_nodes := {}
var _disabled_container = null
var _fps_timer := 0.0
var _dialogs := {}

func _ready():
	visible = false
	tabs = get_node("%Tabs")
	tabs.add_font_override("font", cfc.get_font(ContentUI.BODY_FONT, 22))
	get_node("%Close").connect("pressed", self, "close_me")
	#UI 4-4 look (src/wc/ui/MenusUI44.gd)
	MenusUI44.developer(self)
	set_process(false)

func is_available() -> bool:
	return cfc.progression != null and cfc.progression.dev_is_available()

func show_me(container_to_disable = null, section := ""):
	if !is_available():
		return
	if container_to_disable:
		_disabled_nodes = cfc.disable_focus_mode(container_to_disable)
		_disabled_container = container_to_disable
	build(section)
	visible = true
	raise()
	set_process(true)
	get_node("%Close").grab_focus()

func close_me():
	visible = false
	set_process(false)
	if _disabled_nodes:
		cfc.enable_focus_mode(_disabled_nodes)
		_disabled_nodes = {}
	if _disabled_container:
		cfc.default_button_focus(_disabled_container)

func _input(event):
	if visible and gamepadHandler.is_ui_cancel_pressed(event):
		get_tree().set_input_as_handled()
		close_me()

func select_section(section: String) -> void:
	for i in tabs.get_tab_count():
		if tabs.get_tab_control(i).name == section.replace(" ", ""):
			tabs.current_tab = i

func current_section() -> String:
	var c = tabs.get_current_tab_control() if tabs else null
	return SECTIONS[tabs.current_tab] if c else SECTIONS[0]

func build(section := "") -> void:
	if !section:
		section = current_section() if tabs.get_tab_count() else SECTIONS[0]
	ContentUI.clear(tabs)
	nodes = {}
	for s in SECTIONS:
		var scroll = ScrollContainer.new()
		scroll.name = s.replace(" ", "")
		scroll.scroll_horizontal_enabled = false
		var v = VBoxContainer.new()
		v.name = "Rows"
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_constant_override("separation", 12)
		scroll.add_child(v)
		tabs.add_child(scroll)
		tabs.set_tab_title(tabs.get_tab_count() - 1, s)
		call("_fill_" + s.replace(" ", "_").to_lower(), v)
	select_section(section)
	refresh()

#
# pieces
#
func _label(parent, text: String, color = null, node_name := "") -> Label:
	var l = ContentUI.label(text, FONT_SIZE, color, true)
	if node_name:
		l.name = node_name
		nodes[node_name] = l
	parent.add_child(l)
	return l

func _header(parent, text: String) -> void:
	var l = ContentUI.title(text, 30)
	l.add_color_override("font_color", ContentUI.COLOR_GOLD)
	parent.add_child(l)

func _button(parent, node_name: String, text: String, method: String, binds := []) -> Button:
	var b = ContentUI.button(text, FONT_SIZE)
	b.name = node_name
	b.size_flags_horizontal = 0
	b.rect_min_size.x = 520
	b.connect("pressed", self, method, binds)
	b.connect("mouse_entered", b, "grab_focus")
	parent.add_child(b)
	nodes[node_name] = b
	return b

func _toggle(parent, node_name: String, text: String, pressed: bool, method: String, binds := []) -> CheckButton:
	var c = CheckButton.new()
	c.name = node_name
	c.text = text
	c.add_font_override("font", cfc.get_font(ContentUI.BODY_FONT, FONT_SIZE))
	c.pressed = pressed
	c.connect("toggled", self, method, binds)
	parent.add_child(c)
	nodes[node_name] = c
	return c

#
# Tests
#
func _fill_tests(v):
	if cfc.get_internal_setting("disable_tests"):
		_label(v, "The test suite is disabled on this platform (disable_tests).", ContentUI.COLOR_MUTED)
		return
	_header(v, "Test suite")
	var o = ContentUI.option_button(TEST_FILTERS, FONT_SIZE)
	o.name = "TestFilter"
	o.select(1)
	o.rect_min_size.x = 520
	o.size_flags_horizontal = 0
	v.add_child(o)
	nodes["TestFilter"] = o
	_button(v, "RunTests", "Run the test suite", "_on_run_tests")
	_label(v, ("In a game: the suite starts in this game (as the former TESTS button)." if in_game
			else "From the main menu: a battle with the test suite (several windows for Sanity)."), ContentUI.COLOR_MUTED)
	_header(v, "Command line tests")
	_label(v, "Progression: Test/progression/run_progression_tests.sh\nMenus and content: Test/content/run_content_tests.sh (unit / team / deck / collection / settings / shots)\nBoth refuse the real user folder: they need an isolated profile (WC_TEST_PROFILE).", ContentUI.COLOR_MUTED)

func selected_test_filters() -> Array:
	var o = nodes.get("TestFilter")
	var text = o.get_item_text(o.selected) if o else "Sanity"
	var result = []
	for option in text.split(" "):
		option = option.strip_edges().to_lower()
		if option:
			result.append(option)
	return result

func _on_run_tests():
	if !is_available():
		return
	var filters = selected_test_filters()
	close_me()
	if in_game:
		gameData.start_tests(filters)
	emit_signal("run_tests_requested", filters)

#
# Content access
#
func _fill_content_access(v):
	_label(v, "", null, "AllowStatus")
	var allow = cfc.progression.dev_get_allow_all() if cfc.progression else {}
	var texts = {
		"AllowHeroes": "Allow all heroes (temporary)",
		"AllowScenarios": "Allow all villains (temporary)",
		"AllowCards": "Allow all cards (temporary; no effect while card ownership is not enforced)",
	}
	for node_name in KINDS:
		_toggle(v, node_name, texts[node_name], allow.get(KINDS[node_name], false), "_on_allow_toggled", [KINDS[node_name]])
	_label(v, "Never saved in progress.json. A battle played while one is on is not recorded (no unlock, no record, no challenge).", ContentUI.COLOR_MUTED)
	_header(v, "Current unlocks")
	_label(v, "", null, "UnlockInfo")

func _on_allow_toggled(pressed: bool, kind: String):
	if !is_available():
		return
	var _ok = cfc.progression.dev_set_allow_all(kind, pressed)
	refresh()
	emit_signal("allow_all_changed")

#
# Debug
#
func _fill_debug(v):
	_toggle(v, "DebugButton", "DEBUG (hidden cards in piles, debug display)", cfc._debug, "_on_debug_toggled")
	_toggle(v, "IngameDebugText", "In-game debug text box (enable_ingame_debug_textedit)",
			bool(cfc.game_settings.get("enable_ingame_debug_textedit", false)), "_on_setting_toggled", ["enable_ingame_debug_textedit"])
	_header(v, "Progress state (read only)")
	_label(v, "", null, "InfoLabel")
	_button(v, "RecoveryNoticeButton", "Show the recovery notice", "_on_recovery_notice")

func _on_debug_toggled(pressed: bool):
	if !is_available():
		return
	set_debug(pressed)

# DEBUG, as the former in-game DEBUG button (OptionsMenu)
func set_debug(value: bool) -> void:
	if !is_available():
		return
	cfc._debug = value
	for pile in cfc.get_tree().get_nodes_in_group("piles"):
		pile.allow_facedown_popup = cfc._debug
	if cfc._debug:
		cfc.output_perf_monitors()
	if gameData.phaseContainer and is_instance_valid(gameData.phaseContainer):
		gameData.phaseContainer.toggle_display_debug(value)

func _on_setting_toggled(pressed: bool, key: String):
	if !is_available():
		return
	cfc.game_settings[key] = pressed
	cfc.save_settings()
	if key == "perf_profiling":
		cfc.perf_profiling = pressed

func _on_recovery_notice():
	if !is_available():
		return
	var notice = RecoveryNotice.new()
	notice.setup_notice()
	add_child(notice)
	notice.open(self)

#
# Performance
#
func _fill_performance(v):
	_label(v, "FPS: -", ContentUI.COLOR_GOLD, "FpsLabel")
	_toggle(v, "PerfProfiling", "Performance measures (perf_profiling)", bool(cfc.game_settings.get("perf_profiling", false)),
			"_on_setting_toggled", ["perf_profiling"])
	_button(v, "PerfReport", "Write the performance report (perf_report.txt)", "_on_perf_report")
	_label(v, "", ContentUI.COLOR_MUTED, "PerfText")

func _process(delta):
	_fps_timer -= delta
	if _fps_timer > 0 or !nodes.has("FpsLabel") or !is_instance_valid(nodes["FpsLabel"]):
		return
	_fps_timer = 0.5
	nodes["FpsLabel"].text = "FPS: %d    static memory: %d MB" % [Engine.get_frames_per_second(), OS.get_static_memory_usage() / 1048576]

func _on_perf_report():
	if !is_available():
		return
	cfc.output_perf_monitors()
	var lines = cfc.get_perf_report().split("\n")
	if lines.size() > 30:
		lines.resize(30)
	nodes["PerfText"].text = lines.join("\n")

#
# Advanced
#
func _fill_advanced(v):
	_header(v, "Internal settings")
	_label(v, "settings.json values not shown in the player settings. Numbers are checked; nothing is written until Apply.", ContentUI.COLOR_MUTED)
	var grid = GridContainer.new()
	grid.name = "AdvancedSettings"
	grid.columns = 3
	grid.add_constant_override("hseparation", 20)
	v.add_child(grid)
	nodes["AdvancedSettings"] = grid
	_fill_advanced_rows()
	_label(v, "", ContentUI.COLOR_ERROR, "AdvancedErrors")
	var h = HBoxContainer.new()
	h.add_constant_override("separation", 16)
	v.add_child(h)
	_button(h, "AdvancedApply", "Apply", "apply_advanced")
	_button(h, "AdvancedCancel", "Cancel", "cancel_advanced")
	for b in [nodes["AdvancedApply"], nodes["AdvancedCancel"]]:
		b.rect_min_size.x = 240
	_header(v, "Servers (read only)")
	var db = cfc.game_settings.get("database", {})
	var images = cfc.game_settings.get("image_servers", {})
	_label(v, "Card data sources: %d sets. Image servers: %d. Lobby server and the other addresses: in settings.json." % [
			db.size() if typeof(db) == TYPE_DICTIONARY else 0,
			images.size() if typeof(images) in [TYPE_DICTIONARY, TYPE_ARRAY] else 0], ContentUI.COLOR_MUTED)
	_header(v, "Deletions (dangerous)")
	for action in DANGEROUS:
		_button(v, action["button"], action["text"], "_ask_dangerous", [action])
		_label(v, action["explain"], ContentUI.COLOR_MUTED)

func _fill_advanced_rows():
	var grid = nodes["AdvancedSettings"]
	ContentUI.clear(grid)
	for key in Model.advanced_keys(cfc.game_settings):
		var value = cfc.game_settings[key]
		var l = ContentUI.label(key, 18)
		l.rect_min_size.x = 380
		grid.add_child(l)
		var e
		if typeof(value) == TYPE_BOOL:
			e = CheckBox.new()
			e.pressed = value
		else:
			e = LineEdit.new()
			e.text = str(value)
			e.rect_min_size.x = 520 if typeof(value) == TYPE_STRING else 160
		e.name = key
		grid.add_child(e)
		var kind = ContentUI.label(Model.classify(key) + (" " + str(Model.RANGES[key]) if Model.RANGES.has(key) else ""), 16, ContentUI.COLOR_MUTED)
		grid.add_child(kind)

# all the values checked first: one wrong value and nothing is written
func apply_advanced() -> Array:
	if !is_available():
		return ["not available"]
	var grid = nodes["AdvancedSettings"]
	var errors = []
	var new_values = {}
	for key in Model.advanced_keys(cfc.game_settings):
		var e = grid.get_node_or_null(key)
		if !e:
			continue
		var text = str(e.pressed).to_lower() if e is CheckBox else e.text
		var r = Model.validate_advanced(key, text, cfc.game_settings[key])
		if r["ok"]:
			new_values[key] = r["value"]
		else:
			errors.append(r["error"])
	nodes["AdvancedErrors"].text = PoolStringArray(errors).join("\n")
	if errors:
		return errors
	for key in new_values:
		cfc.game_settings[key] = new_values[key]
	cfc.perf_profiling = bool(cfc.game_settings.get("perf_profiling", false))
	cfc.save_settings()
	nodes["AdvancedErrors"].text = ""
	return []

# the values of settings.json again (nothing written)
func cancel_advanced() -> void:
	nodes["AdvancedErrors"].text = ""
	_fill_advanced_rows()

const DANGEROUS := [
	{"button": "DevClearCache", "text": "Clear cache", "method": "_do_clear_cache",
		"explain": "Empties user://cache (prepared card data) and the failed image list. Made again at the next start."},
	{"button": "DevDeleteImages", "text": "Delete all card images", "method": "_do_delete_images",
		"explain": "Deletes user://Sets/images. The images are downloaded again (network needed). Progress, decks, saves stay."},
	{"button": "DevDeletePacks", "text": "Delete resource packs at the next start", "method": "_do_delete_packs",
		"explain": "Marks every .pck / .zip of the user folder and Mods for deletion at the next start (mods, downloaded resources)."},
	{"button": "DevDeleteSettingsFile", "text": "Delete settings.json (full settings reset)", "method": "_do_delete_settings_file",
		"explain": "Deletes settings.json and writes the defaults: also the last decks used, the hidden tips, the server overrides and the old unlock copy of settings.json. progress.json, decks and saves stay."},
	{"button": "DevDeleteEverything", "text": "Delete everything", "method": "_do_delete_everything",
		"explain": "Deletes the WHOLE user folder: progress, decks, saves, settings, images, user graphics. Cannot be undone. No backup is made."},
]

func _ask_dangerous(action: Dictionary) -> ConfirmationDialog:
	if !is_available():
		return null
	var id = action["button"]
	if _dialogs.has(id) and is_instance_valid(_dialogs[id]):
		#(out of the tree at once: the new one gets the same name)
		var old = _dialogs[id]
		if old.get_parent():
			old.get_parent().remove_child(old)
		old.queue_free()
	var d = ConfirmationDialog.new()
	d.name = "Confirm" + id
	d.window_title = action["text"] + "?"
	d.dialog_text = action["explain"] + "\n\nThis can't be undone from the game."
	d.dialog_autowrap = true
	d.rect_min_size = Vector2(900, 260)
	d.get_ok().text = "Delete" if id != "DevClearCache" else "Clear"
	#(UI 4-4: the menu theme; the buttons skinned, Delete in red)
	d.theme = MenusUI44.UI44.menu_theme()
	MenusUI44.UI44.style_button(d.get_ok(), "danger", 24, 56)
	MenusUI44.UI44.style_button(d.get_cancel(), "normal", 24, 56)
	#(a width for the wrapped text: else its height is computed one word a line)
	d.get_label().rect_min_size.x = 860
	d.connect("confirmed", self, "_run_dangerous", [action["method"]])
	add_child(d)
	_dialogs[id] = d
	d.popup_centered()
	return d

func _run_dangerous(method: String) -> void:
	#the check again: the confirmation could come after a change
	if !is_available():
		return
	call(method)

func _do_clear_cache():
	cfc.clear_cards_cache(self)
	var _err = Directory.new().remove("user://failed_image_downloads.json")

func _do_delete_images():
	cfc.delete_all_images()

func _do_delete_packs():
	WCUtils.mark_all_pck_for_deletion()

func _do_delete_settings_file():
	cfc.reset_settings_to_default()
	_fill_advanced_rows()

func _do_delete_everything():
	if gameData.theAudioManager:
		gameData.theAudioManager.stop_all()
	cfc.delete_all_user()

#
# state
#
func refresh():
	var P = cfc.progression
	if !P:
		return
	var allow = P.dev_get_allow_all()
	for node_name in KINDS:
		if nodes.has(node_name):
			nodes[node_name].set_pressed_no_signal(allow.get(KINDS[node_name], false))
	var status = nodes.get("AllowStatus")
	if status:
		if P.dev_allow_all_active():
			var on = []
			for node_name in KINDS:
				if allow.get(KINDS[node_name], false):
					on.append({"heroes": "heroes", "scenarios": "villains", "cards": "cards"}[KINDS[node_name]])
			status.text = "TEMPORARY UNLOCK ON: all " + PoolStringArray(on).join(", ") \
					+ ". Not saved, battles are not recorded."
			status.add_color_override("font_color", ContentUI.COLOR_GOLD)
		else:
			status.text = "Temporary unlock off: the real unlocks of progress.json."
			status.add_color_override("font_color", Color("#FFF4D9"))
	if nodes.has("UnlockInfo"):
		nodes["UnlockInfo"].text = "Unlock mode: %s, card ownership enforced: %s\nUnlocked: %d heroes, %d villains" % [
				P.get_unlock_mode(), str(P.definitions.ownership_enforced),
				P.get_unlocked_hero_ids().size(), P.get_unlocked_scenario_ids().size()]
	if nodes.has("InfoLabel"):
		var recovery = P.get_recovery_status()
		var lines = [
			"Progress file: %s (%s)%s" % [P.PROGRESS_PATH, str(P.setup_report.get("load_status", "")),
					", READ ONLY" if P.store and P.store.read_only else ""],
			"Recovery: %s%s" % [recovery.get("status", "none"), " (notice pending)" if recovery.get("pending_notice", false) else ""],
			"Developer tools: available (%s)" % ("WC_PROGRESSION_DEV=1" if OS.get_environment("WC_PROGRESSION_DEV") == "1" else "editor debug build"),
		]
		#(the user folder: not shown when hide_folder_label is on, e.g. for
		#screenshots)
		if !cfc.game_settings.get("hide_folder_label", false):
			lines.append("User folder: " + ProjectSettings.globalize_path("user://"))
		nodes["InfoLabel"].text = PoolStringArray(lines).join("\n")
