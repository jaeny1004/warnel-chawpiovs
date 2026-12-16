#
# SettingsPanel (UI 4-2-6, docs/SETTINGS_SYSTEM.md): the player settings in
# six categories (Gameplay, Display, Sound, Language, User graphics and mods,
# Data). One screen for the main menu and the in-game menu: the options menu
# (menus/OptionsMenu.gd, "host") places it in its panel and gives it the
# file dialog and the closing.
#
# A change applies at once (cfc.game_settings) and is written to
# settings.json (cfc.save_settings) when it is a choice, and when the panel
# closes for the sliders. Which settings exist and their defaults:
# SettingsModel.gd. Functional look on the existing dark theme (the comic
# design comes later, UI 4-4).
#
# Never here: the developer tools (DeveloperMenu), the deletions of card
# images / resource packs / the whole user folder (DeveloperMenu, Advanced).
#
extends VBoxContainer

signal back_requested

const Model = preload("res://src/wc/settings/SettingsModel.gd")
const ContentUI = preload("res://src/wc/content/ContentUI.gd")
const RecoveryNotice = preload("res://src/wc/settings/RecoveryNotice.gd")
const CardBacks = preload("res://src/wc/CardBacks.gd")
const UI44 = preload("res://src/wc/ui/UI44.gd")

const TAB_TITLES := {
	"gameplay": "SETTINGS_TAB_GAMEPLAY",
	"display": "SETTINGS_TAB_DISPLAY",
	"sound": "SETTINGS_TAB_SOUND",
	"language": "SETTINGS_TAB_LANGUAGE",
	"mods": "SETTINGS_TAB_MODS",
	"data": "SETTINGS_TAB_DATA",
}
# fallback when a translation file doesn't have a key yet
const TAB_ENGLISH := {
	"SETTINGS_TAB_GAMEPLAY": "Gameplay",
	"SETTINGS_TAB_DISPLAY": "Display and graphics",
	"SETTINGS_TAB_SOUND": "Sound",
	"SETTINGS_TAB_LANGUAGE": "Language",
	"SETTINGS_TAB_MODS": "User graphics and mods",
	"SETTINGS_TAB_DATA": "Data",
	"SETTINGS_OFF": "Off",
	"SETTINGS_NORMAL": "Normal",
	"SETTINGS_SIMPLE": "Simple",
	"SETTINGS_WITH_EFFECTS": "With effects",
	"SETTINGS_SMALL": "Small",
	"SETTINGS_LARGE": "Large",
	"SETTINGS_VERY_LARGE": "Very large",
	"SETTINGS_RESET": "Reset",
	"SETTINGS_MODS": "Mods",
	"SETTINGS_CARD_SETS": "Card sets",
	"SETTINGS_CONFIRM": "Confirm",
	"SETTINGS_DEFAULT": "default",
	"SETTINGS_YOURS": "yours",
	"SETTINGS_BACK": "Back",
	"CONTENT_CLOSE": "Close",
	"SETTINGS_CATEGORIES": "Categories",
}
const LABEL_WIDTH := 560
const FONT_SIZE := 24

var host = null
var in_game := false
var tabs: TabContainer = null
var title: Label = null
var back_button: Button = null
var close_button: Button = null
var page_header: Control = null
var category_buttons := {}
var controls := {}
var value_labels := {}
var _dialogs := {}
var _dirty := false

static func tx(text: String) -> String:
	if TAB_ENGLISH.has(text):
		var t = TranslationServer.translate(text)
		return TAB_ENGLISH[text] if t == text else t
	return TranslationServer.translate(text)

func setup(options_host, is_in_game: bool) -> void:
	host = options_host
	in_game = is_in_game
	name = "settings"
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	add_constant_override("separation", 16)
	if !cfc.is_connected("locale_changed", self, "_on_locale_changed"):
		cfc.connect("locale_changed", self, "_on_locale_changed")
	build()

func current_category() -> String:
	if !tabs:
		return Model.CATEGORIES[0]
	var tab = tabs.get_current_tab_control()
	return tab.name if tab else Model.CATEGORIES[0]

func select_category(category: String) -> void:
	if !tabs:
		return
	for i in tabs.get_tab_count():
		if tabs.get_tab_control(i).name == category:
			tabs.current_tab = i
			break
	#(a category button pressed again stays pressed)
	_on_tab_changed(tabs.current_tab)

func build(category := "") -> void:
	if !category:
		category = current_category() if tabs else Model.CATEGORIES[0]
	ContentUI.clear(self)
	controls = {}
	value_labels = {}
	category_buttons = {}
	#UI 4-4 (ui44_design_pack/mockups/06_settings.png): the screen title in
	#the top bar, the categories on the left (about 25%), the settings of
	#the category on the right (its name as the panel header), the back
	#and close buttons in the bottom bar. The pages are still the tabs of a
	#TabContainer (its tab bar hidden): select_category, current_category
	#and the tab titles are unchanged
	add_constant_override("separation", 0)
	title = UI44.title_label(tx("BTN_SETTINGS") if tx("BTN_SETTINGS") != "BTN_SETTINGS" else "Settings", UI44.SCREEN_TITLE_PX)
	title.name = "Title"
	title.rect_min_size = Vector2(0, UI44.HEADER_H)
	title.add_stylebox_override("normal", _bar_style(true))
	add_child(title)
	var body = HBoxContainer.new()
	body.name = "Body"
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_constant_override("separation", UI44.GAP)
	var body_margin = MarginContainer.new()
	body_margin.name = "BodyMargin"
	body_margin.size_flags_vertical = SIZE_EXPAND_FILL
	body_margin.add_constant_override("margin_left", UI44.MARGIN)
	body_margin.add_constant_override("margin_right", UI44.MARGIN)
	body_margin.add_constant_override("margin_top", 22)
	body_margin.add_constant_override("margin_bottom", 40)
	body_margin.add_child(body)
	add_child(body_margin)
	#categories
	var left = VBoxContainer.new()
	left.name = "Categories"
	left.rect_min_size.x = 470
	left.add_constant_override("separation", 0)
	left.add_child(UI44.panel_header(tx("SETTINGS_CATEGORIES")))
	var left_panel = PanelContainer.new()
	left_panel.size_flags_vertical = SIZE_EXPAND_FILL
	left_panel.add_stylebox_override("panel", UI44.panel_box(22))
	var left_list = VBoxContainer.new()
	left_list.add_constant_override("separation", 22)
	left_panel.add_child(left_list)
	left.add_child(left_panel)
	body.add_child(left)
	#pages
	var right = VBoxContainer.new()
	right.name = "Pages"
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_constant_override("separation", 0)
	page_header = UI44.panel_header("")
	right.add_child(page_header)
	tabs = TabContainer.new()
	tabs.name = "Tabs"
	tabs.tabs_visible = false
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	tabs.size_flags_horizontal = SIZE_EXPAND_FILL
	tabs.add_stylebox_override("panel", UI44.panel_box(14))
	tabs.add_font_override("font", UI44.title_font(24))
	right.add_child(tabs)
	body.add_child(right)
	for c in Model.CATEGORIES:
		if c == "mods" and cfc.get_internal_setting("disable_mods"):
			continue
		var page = _page(c)
		tabs.add_child(page)
		tabs.set_tab_title(tabs.get_tab_count() - 1, tx(TAB_TITLES[c]))
		var b = Button.new()
		b.name = "Category_" + c
		b.text = tx(TAB_TITLES[c])
		b.rect_min_size = Vector2(0, 66)
		b.toggle_mode = true
		b.connect("pressed", self, "select_category", [c])
		UI44.style_button(b, "tab", 26, 66)
		left_list.add_child(b)
		category_buttons[c] = b
	tabs.connect("tab_changed", self, "_on_tab_changed")
	#bottom bar: back (left), close (right)
	var footer = HBoxContainer.new()
	footer.name = "Footer"
	footer.rect_min_size.y = UI44.FOOTER_H
	footer.add_constant_override("separation", 0)
	var footer_panel = PanelContainer.new()
	footer_panel.name = "FooterBar"
	footer_panel.add_stylebox_override("panel", _bar_style(false))
	footer_panel.add_child(footer)
	add_child(footer_panel)
	back_button = Button.new()
	back_button.name = "BackButton"
	back_button.text = "<  " + (tx("SETTINGS_BACK") if in_game else tx("SETTINGS_BACK"))
	back_button.rect_min_size = Vector2(270, 56)
	back_button.size_flags_vertical = SIZE_SHRINK_CENTER
	back_button.connect("pressed", self, "request_back")
	UI44.style_button(back_button, "normal", 26, 56)
	footer.add_child(back_button)
	var spacer = Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	spacer.mouse_filter = MOUSE_FILTER_IGNORE
	footer.add_child(spacer)
	close_button = Button.new()
	close_button.name = "CloseButton"
	close_button.text = tx("CONTENT_CLOSE")
	close_button.rect_min_size = Vector2(320, 64)
	close_button.size_flags_vertical = SIZE_SHRINK_CENTER
	close_button.connect("pressed", self, "request_back")
	UI44.style_button(close_button, "primary", 28, 64)
	footer.add_child(close_button)
	select_category(category)
	_on_tab_changed(tabs.current_tab)

#(the top and bottom bars, with the side margins of the screen)
func _bar_style(top: bool) -> StyleBox:
	var box = UI44.bar_box(top)
	box.content_margin_left = 50 if top else UI44.MARGIN
	box.content_margin_right = UI44.MARGIN
	return box

func _on_tab_changed(index: int) -> void:
	var page = tabs.get_tab_control(index) if tabs and index >= 0 else null
	if !page:
		return
	if page_header:
		page_header.get_node("Title").text = tabs.get_tab_title(index)
	for c in category_buttons:
		category_buttons[c].pressed = c == page.name

func _page(category: String) -> Control:
	var scroll = ScrollContainer.new()
	scroll.name = category
	scroll.scroll_horizontal_enabled = false
	var margin = MarginContainer.new()
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_constant_override("margin_" + side, 24)
	scroll.add_child(margin)
	var v = VBoxContainer.new()
	v.name = "Rows"
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_constant_override("separation", 14)
	margin.add_child(v)
	call("_fill_" + category, v)
	return scroll

#
# rows
#
func _row(parent: Node, key: String, text: String, control: Control) -> HBoxContainer:
	var h = HBoxContainer.new()
	h.name = "Row_" + key
	h.add_constant_override("separation", 24)
	h.rect_min_size.y = 76
	var l = ContentUI.label(text, FONT_SIZE)
	l.add_font_override("font", UI44.title_font(28))
	l.rect_min_size.x = LABEL_WIDTH
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.autowrap = true
	h.add_child(l)
	control.name = key
	control.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(control)
	parent.add_child(h)
	parent.add_child(HSeparator.new())
	controls[key] = control
	return h

func _note(parent: Node, text: String, color = ContentUI.COLOR_MUTED) -> Label:
	var l = ContentUI.label(text, 18, color, true)
	parent.add_child(l)
	return l

func _section(parent: Node, text: String) -> void:
	var l = UI44.title_label(text, 30)
	l.add_color_override("font_color", ContentUI.COLOR_GOLD)
	parent.add_child(l)

func _choice(parent: Node, key: String, text: String, item_texts: Array) -> OptionButton:
	var s = Model.player_setting(key)
	var values = s["values"].duplicate()
	var current = cfc.game_settings.get(key, Model.default_value(key))
	var o = ContentUI.option_button([], FONT_SIZE)
	o.rect_min_size = Vector2(430, 62)
	for i in values.size():
		o.add_item(item_texts[i], i)
	var index = _index_of(values, current)
	if index < 0:
		#a value the list doesn't have (written by hand, or older): shown
		#as it is and kept until the player picks another one
		values.append(current)
		o.add_item(tx("Other (%s)") % str(current), values.size() - 1)
		index = values.size() - 1
	o.select(index)
	o.set_meta("values", values)
	o.connect("item_selected", self, "_on_choice", [key])
	_row(parent, key, text, o)
	return o

static func _index_of(values: Array, current) -> int:
	for i in values.size():
		if typeof(current) in [TYPE_INT, TYPE_REAL] and typeof(values[i]) in [TYPE_INT, TYPE_REAL]:
			if abs(float(values[i]) - float(current)) < 0.001:
				return i
		elif str(values[i]).to_lower() == str(current).to_lower():
			return i
	return -1

func _check(parent: Node, key: String, text: String) -> CheckButton:
	var c = CheckButton.new()
	c.add_font_override("font", cfc.get_font(ContentUI.BODY_FONT, FONT_SIZE))
	c.pressed = bool(cfc.game_settings.get(key, Model.default_value(key)))
	c.connect("toggled", self, "_on_check", [key])
	_row(parent, key, text, c)
	return c

func _slider(parent: Node, key: String, text: String) -> HSlider:
	var s = Model.player_setting(key)
	var slider = HSlider.new()
	slider.min_value = s["range"][0]
	slider.max_value = s["range"][1]
	slider.step = 1
	slider.rounded = true
	slider.rect_min_size = Vector2(430, 40)
	slider.value = float(cfc.game_settings.get(key, Model.default_value(key)))
	var h = _row(parent, key, text, slider)
	var value_label = ContentUI.label("", FONT_SIZE)
	value_label.name = key + "_value"
	value_label.rect_min_size.x = 100
	h.add_child(value_label)
	value_labels[key] = value_label
	_show_slider_value(key, slider.value)
	slider.connect("value_changed", self, "_on_slider", [key])
	return slider

func _show_slider_value(key: String, value: float) -> void:
	if value_labels.has(key):
		value_labels[key].text = tx("SETTINGS_OFF") if value <= 0 else "%d%%" % int(value)

func _button(parent: Node, node_name: String, text: String, method: String) -> Button:
	var b = ContentUI.button(text, FONT_SIZE)
	b.name = node_name
	b.rect_min_size = Vector2(520, 60)
	b.size_flags_horizontal = 0
	UI44.style_button(b, "normal", FONT_SIZE, 60)
	b.connect("pressed", self, method)
	parent.add_child(b)
	controls[node_name] = b
	return b

#
# the categories
#
func _fill_gameplay(v: VBoxContainer) -> void:
	_choice(v, "announce_style", tx("Automatic notifications (AUTO)"),
			[tx("Off: detailed windows with OK"), tx("On: automatic, no OK")])
	_note(v, tx("The same choice as the AUTO button of the battle screen."))
	var levels = _choice(v, "notifications_level", tx("Notifications"),
			[tx("Beginner (very detailed)"), tx("SETTINGS_NORMAL"), tx("Expert (only interruptions)")])
	#the debug level is a developer's: listed only for a developer, or when
	#it is the stored value (kept as it is)
	var values = levels.get_meta("values")
	if !("debug" in values) and _dev_available():
		values.append("debug")
		levels.add_item("Debug (developer)", values.size() - 1)
		levels.set_meta("values", values)
	if str(cfc.game_settings.get("notifications_level", "")).to_lower() == "debug":
		levels.set_item_text(levels.selected, "Debug (developer)")
	_note(v, tx("Which events of the battle are shown in a window."))
	if gamepadHandler.is_controller_input() and host and host.has_method("show_controls"):
		_button(v, "ControlsButton", tx("Controls"), "_on_controls")

func _fill_display(v: VBoxContainer) -> void:
	if !gamepadHandler.is_controller_input() and cfc.game_settings.get("can_toggle_fullscreen", true):
		var c = _check(v, "fullscreen", tx("BTN_FULL_SCREEN"))
		c.set_pressed_no_signal(OS.window_fullscreen)
	_choice(v, "animate_menu", tx("Menu animations"),
			[tx("SETTINGS_OFF"), tx("SETTINGS_SIMPLE"), tx("SETTINGS_WITH_EFFECTS")])
	_choice(v, "gui_card_focused_scale", tx("Card zoom size"),
			[tx("SETTINGS_SMALL"), tx("SETTINGS_NORMAL"), tx("SETTINGS_LARGE"), tx("SETTINGS_VERY_LARGE")])
	_check(v, "glow_enabled", tx("Highlight glow"))
	_check(v, "gui_bigger_buttons", tx("Bigger buttons in battle windows"))
	_check(v, "show_hand_cards_preview", tx("Show the cards of my hand enlarged"))
	_note(v, tx("Card zoom size and bigger buttons apply from the next battle."))

func _fill_sound(v: VBoxContainer) -> void:
	_slider(v, "music_volume", tx("Music volume"))
	_slider(v, "sfx_volume", tx("Sound effects volume"))

func _fill_language(v: VBoxContainer) -> void:
	var current = TranslationServer.get_locale().substr(0, 2).to_lower()
	var lang_name = Model.LANGUAGE_NAMES.get(current, current)
	var l = ContentUI.label(tx("Current language: %s") % lang_name, 28, ContentUI.COLOR_GOLD)
	l.name = "CurrentLanguage"
	v.add_child(l)
	var codes = Model.player_setting("lang")["values"]
	var names = []
	for code in codes:
		names.append(Model.LANGUAGE_NAMES[code])
	var o = ContentUI.option_button(names, FONT_SIZE)
	o.rect_min_size = Vector2(430, 62)
	var index = codes.find(current)
	if index >= 0:
		o.select(index)
	o.set_meta("values", codes)
	o.connect("item_selected", self, "_on_language")
	_row(v, "lang", tx("OPT_LANGUAGE") if tx("OPT_LANGUAGE") != "OPT_LANGUAGE" else "Language", o)
	_note(v, tx("Card texts are shown in this language when a translation exists."))

func _fill_mods(v: VBoxContainer) -> void:
	_section(v, tx("User graphics"))
	_note(v, tx("Your own pictures are copied into the Gfx folder of the user folder. The built-in pictures are never changed."), null)
	var has = {
		"wallpaper": File.new().file_exists("user://Gfx/wallpaper.png"),
		"card back": File.new().file_exists(CardBacks.USER_ANY),
	}
	var status = ContentUI.label("", 20, ContentUI.COLOR_MUTED, true)
	status.name = "GfxStatus"
	status.text = tx("Battle wallpaper: %s") % (tx("SETTINGS_YOURS") if has["wallpaper"] else tx("SETTINGS_DEFAULT")) \
			+ "    " + tx("Card back: %s") % (tx("SETTINGS_YOURS") if has["card back"] else tx("SETTINGS_DEFAULT"))
	v.add_child(status)
	_button(v, "ImportWallpaper", tx("Import a battle wallpaper"), "_on_import_wallpaper")
	_button(v, "ImportCardBack", tx("Import a card back"), "_on_import_card_back")
	_note(v, tx("An imported card back replaces both backs (hero deck and encounter deck)."))
	var delete = _button(v, "DeleteGfx", tx("Delete my graphics"), "_on_delete_gfx")
	delete.disabled = !(has["wallpaper"] or has["card back"] or _has_user_gfx())
	_section(v, tx("SETTINGS_CARD_SETS"))
	_check(v, "enable_fanmade_sets", tx("Fan-made card sets"))
	_check(v, "enable_beta_sets", tx("Beta card sets"))
	_note(v, tx("Card set changes apply after restarting the game."))
	_section(v, tx("SETTINGS_MODS"))
	_note(v, tx("Resource packs (.pck, .zip) put in the user folder or in its Mods folder are loaded when the game starts. Fan-made card sets are card data files in the Sets_fanmade folder."), null)
	_note(v, tx("Only install mods from people you trust: a resource pack can contain program code that runs with the game."), ContentUI.COLOR_WARN)

func _has_user_gfx() -> bool:
	return !CFUtils.list_files_in_directory("user://Gfx/").empty()

func _fill_data(v: VBoxContainer) -> void:
	_section(v, tx("Your data"))
	_note(v, tx("Everything is kept in the user folder of the game:"), null)
	var grid = GridContainer.new()
	grid.name = "DataFiles"
	grid.columns = 3
	grid.add_constant_override("hseparation", 24)
	grid.add_constant_override("vseparation", 8)
	for row in Model.DATA_FILES:
		var n = ContentUI.label(row[0], 20, ContentUI.COLOR_GOLD)
		n.rect_min_size.x = 180
		grid.add_child(n)
		var what = ContentUI.label(tx(row[1]), 18, null, true)
		what.rect_min_size.x = 760
		grid.add_child(what)
		var reset = ContentUI.label(tx(row[2]), 18, ContentUI.COLOR_MUTED, true)
		reset.rect_min_size.x = 420
		grid.add_child(reset)
	v.add_child(grid)
	_note(v, tx("progress.json keeps a backup copy (progress.json.bak) by itself. Decks and saves have no automatic backup: copy the user folder to keep one."))
	if OS.get_name() in ["Windows", "X11", "OSX"]:
		_button(v, "OpenUserFolder", tx("Open the user folder"), "_on_open_user_folder")
	_section(v, tx("Progress recovery"))
	var recovery = cfc.progression.get_recovery_status() if cfc.progression else {"status": "none"}
	var r = ContentUI.label(_recovery_line(recovery), 20,
			ContentUI.COLOR_WARN if recovery.get("pending_notice", false) else ContentUI.COLOR_MUTED, true)
	r.name = "RecoveryStatus"
	v.add_child(r)
	_button(v, "RecoveryNoticeButton", tx("Show the recovery notice"), "show_recovery_notice")
	_section(v, tx("SETTINGS_RESET"))
	_button(v, "ClearCache", tx("Clear cache"), "_on_clear_cache")
	_button(v, "ResetSettings", tx("Reset settings"), "_on_reset_settings")
	_note(v, tx("Reset settings: the settings of this screen go back to their defaults (not the language and the full screen). Your progress, unlocks, cards, challenges, records, decks and saves are not changed."))

func _recovery_line(recovery: Dictionary) -> String:
	var key = str(recovery.get("status", "none"))
	if key == "none":
		return tx("No recovery: your progress was read normally.")
	var text = tx("Last recovery: %s") % tx(RecoveryNotice.TITLES.get(key, key))
	if recovery.get("pending_notice", false):
		text += " - " + tx("not read yet")
	return text

#
# changes
#
func _on_choice(index: int, key: String) -> void:
	var values = controls[key].get_meta("values")
	if index < 0 or index >= values.size():
		return
	set_value(key, values[index])

func _on_check(pressed: bool, key: String) -> void:
	set_value(key, pressed)

func _on_slider(value: float, key: String) -> void:
	_show_slider_value(key, value)
	cfc.game_settings[key] = int(value)
	_apply(key, int(value))
	_dirty = true

# one setting changed: kept, applied, written
func set_value(key: String, value) -> void:
	if key == "fullscreen":
		cfc.set_fullscreen(bool(value))
		if controls.has("fullscreen"):
			controls["fullscreen"].set_pressed_no_signal(OS.window_fullscreen)
		cfc.save_settings()
		return
	var old = cfc.game_settings.get(key)
	cfc.game_settings[key] = value
	_apply(key, value)
	cfc.save_settings()
	_dirty = false
	if key in ["enable_fanmade_sets", "enable_beta_sets"] and str(old) != str(value):
		#(as the former Mods buttons: the card cache is made again at the
		#next start, with or without these sets)
		cfc.clear_cards_cache(null)
		_message(tx("Card set changes apply after restarting the game."))

# what can change at once does
func _apply(key: String, value) -> void:
	match key:
		"music_volume":
			if gameData.theAudioManager and gameData.theAudioManager.music_player:
				gameData.theAudioManager.music_player.volume_db = linear2db(float(value) / 100.0)
		"notifications_level":
			if gameData.theAnnouncer:
				gameData.theAnnouncer.init_notifications_level()
		"glow_enabled":
			if cfc.NMAP.has("main") and is_instance_valid(cfc.NMAP.main) and cfc.NMAP.main.has_method("toggle_glow"):
				cfc.NMAP.main.toggle_glow(bool(value))

func _on_language(index: int) -> void:
	var codes = controls["lang"].get_meta("values")
	if index < 0 or index >= codes.size():
		return
	#the texts of this panel, of the menu and of the main menu follow
	#(cfc signal "locale_changed")
	cfc.change_locale(codes[index])

func _on_locale_changed(_locale) -> void:
	if is_inside_tree():
		call_deferred("build", current_category())

# written when leaving (the sliders)
func commit() -> void:
	if _dirty:
		cfc.save_settings()
		_dirty = false

func request_back() -> void:
	commit()
	emit_signal("back_requested")

func _input(event):
	if !is_visible_in_tree():
		return
	if tabs and (event.is_action_pressed("ui_page_down") or event.is_action_pressed("ui_page_up")):
		var step = 1 if event.is_action_pressed("ui_page_down") else -1
		tabs.current_tab = posmod(tabs.current_tab + step, tabs.get_tab_count())
		get_tree().set_input_as_handled()

#
# buttons
#
func _on_controls() -> void:
	host.show_controls()

func _on_import_wallpaper() -> void:
	host.load_bg()

func _on_import_card_back() -> void:
	host.load_card_back()

func _on_delete_gfx() -> void:
	confirm("DeleteGfx", tx("Delete my graphics"),
			tx("This deletes your own wallpaper and card backs (the Gfx folder of the user folder). The default pictures come back. Your progress, decks and saves are not changed."),
			"_do_delete_gfx")

func _do_delete_gfx() -> void:
	host.delete_custom_gfx()
	build("mods")

func _on_open_user_folder() -> void:
	var _err = OS.shell_open(ProjectSettings.globalize_path("user://"))

func _on_clear_cache() -> void:
	confirm("ClearCache", tx("Clear cache"),
			tx("This empties the cache folder (prepared card data) and the list of failed image downloads. They are made again at the next start, which takes longer. Your settings, progress, decks and saves are not changed."),
			"_do_clear_cache")

func _do_clear_cache() -> void:
	host.clear_cache()

func _on_reset_settings() -> void:
	confirm("ResetSettings", tx("Reset settings"),
			tx("The settings of this screen go back to their defaults (not the language and the full screen). Your progress, unlocks, cards, challenges, records, decks and saves are not changed."),
			"reset_settings")

# the general reset (SettingsModel.reset_player_settings)
func reset_settings() -> Array:
	var changed = Model.reset_player_settings(cfc.game_settings, ["lang", "fullscreen"])
	for key in changed:
		_apply(key, cfc.game_settings[key])
	cfc.save_settings()
	_dirty = false
	build("data")
	return changed

func show_recovery_notice():
	var notice = RecoveryNotice.new()
	notice.setup_notice()
	notice.connect("closed", self, "_on_recovery_closed")
	_popup_parent().add_child(notice)
	notice.open(self)
	return notice

func _on_recovery_closed() -> void:
	if is_inside_tree():
		call_deferred("build", "data")

# a popup over everything (the options menu is a Node2D on top of the
# screen: the popups go into it, not into the scene below)
func _popup_parent() -> Node:
	return host if host else self

# a confirmation (ConfirmationDialog: one "confirmed", never the double call
# of OptionalConfirmation). Cancel changes nothing
func confirm(id: String, title_text: String, text: String, method: String) -> ConfirmationDialog:
	if _dialogs.has(id) and is_instance_valid(_dialogs[id]):
		#(out of the tree at once: the new one gets the same name)
		var old = _dialogs[id]
		if old.get_parent():
			old.get_parent().remove_child(old)
		old.queue_free()
	var d = ConfirmationDialog.new()
	d.name = "Confirm" + id
	d.window_title = title_text
	d.dialog_text = text
	d.dialog_autowrap = true
	d.rect_min_size = Vector2(900, 260)
	d.get_ok().text = tx("SETTINGS_CONFIRM")
	d.get_cancel().text = tx("Cancel")
	d.add_font_override("font", cfc.get_font(ContentUI.BODY_FONT, 22))
	d.get_label().add_font_override("font", cfc.get_font(ContentUI.BODY_FONT, 22))
	d.connect("confirmed", self, method)
	d.theme = load("res://themes/darktheme/darktheme.theme")
	_popup_parent().add_child(d)
	_dialogs[id] = d
	d.popup_centered()
	return d

func _message(text: String) -> void:
	var d = AcceptDialog.new()
	d.name = "SettingsMessage"
	d.dialog_text = text
	d.theme = load("res://themes/darktheme/darktheme.theme")
	d.get_label().add_font_override("font", cfc.get_font(ContentUI.BODY_FONT, 22))
	_popup_parent().add_child(d)
	d.popup_centered()

func _dev_available() -> bool:
	return cfc.progression != null and cfc.progression.dev_is_available()
