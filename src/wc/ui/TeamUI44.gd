#
# UI 4-4: the team selection screen (TeamSelection.tscn) in the menu style
# (ui44_design_pack/mockups/02_hero_selection.png, 03_scenario_selection.png)
#
# Only the look and where the buttons are change: the hero / villain grids,
# the team slots, the deck choice and details, the search and filters, the
# expert mode, the standard / modular sets, the launch check and the network
# messages are the existing ones (TeamSelection.gd).
#
# - background, top bar (screen title + steps), bottom bar
# - the two panels of each step drawn as panels, their titles as headers
# - "Next", "Launch", "Back to main menu" and "back to the team" in the
#   bottom bar (same nodes, names and signals: moved, not copied)
# - normal / expert as two buttons (they press the existing ExpertMode box)
# - the modular sets by their names (card_set_name), not their codes
#
extends Reference

const UI44 = preload("res://src/wc/ui/UI44.gd")

static func apply(ts) -> void:
	ts.theme = UI44.menu_theme()
	ts.add_stylebox_override("panel", UI44.flat(UI44.INK))
	ts.get_node("ColorRect").visible = false
	var frame = UI44.add_screen_frame(ts, "", "", "menu", true)
	ts.set_meta("ui44_frame", frame)
	var main = ts.get_node("MainMenu")
	main.margin_top = UI44.HEADER_H + 8
	main.margin_bottom = -UI44.FOOTER_H - 8
	main.add_constant_override("margin_left", 0)
	main.get_node("Outercontainer").add_constant_override("separation", 4)
	for tab_name in ["HeroSelectionTab", "ScenarioSelectionTab"]:
		var tab = ts.get_node("%" + tab_name)
		tab.add_constant_override("margin_left", UI44.MARGIN)
		tab.add_constant_override("margin_right", UI44.MARGIN)
	#adventure mode line: a caption
	var warning = ts.get_node("%AdventureModeWarning")
	warning.add_font_override("font", UI44.body_font(18))
	warning.add_color_override("font_color", UI44.MUTED)
	warning.rect_min_size.x = 1800
	#UI 4-4-1: large portraits in fixed columns (6 heroes, 5 villains a
	#row), the grids scroll down (HeroSelect / ScenarioSelect read the tile
	#size; TeamSelection the columns)
	ts.set_meta("ui44_hero_columns", HERO_COLUMNS)
	ts.set_meta("ui44_hero_tile", HERO_TILE)
	ts.set_meta("ui44_villain_columns", VILLAIN_COLUMNS)
	ts.set_meta("ui44_villain_tile", VILLAIN_TILE)
	ts.get_node("%Heroes").columns = HERO_COLUMNS
	ts.get_node("%Scenarios").columns = VILLAIN_COLUMNS
	_scroll(ts, ts.get_node("%Heroes"), "UI44HeroScroll")
	_scroll(ts, ts.get_node("%Scenarios"), "UI44VillainScroll")
	#hero step
	ts.get_node("%LeftRight").add_constant_override("separation", UI44.GAP)
	_panel(ts.get_node("%HeroesPanel"), ts.get_node("%HeroesTitle"))
	_panel(ts.get_node("%TeamPanel"), ts.get_node("%TeamPanel/Label"))
	ts.get_node("%TeamPanel").add_constant_override("separation", 12)
	#villain step
	ts.get_node("%TeamScenarioPanel").add_constant_override("separation", UI44.GAP)
	_panel(ts.get_node("%ScenarioOverContainer"), ts.get_node("%ScenarioHeader"))
	_panel(ts.get_node("%ScenarioLabel").get_parent(), ts.get_node("%ScenarioLabel"))
	var options = ts.get_node("%ScenarioOptionsContainer")
	options.add_stylebox_override("panel", UI44.flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, Vector2(UI44.PANEL_PADDING, 12)))
	var your_team = ts.get_node("%PanelContainerYourTeam")
	your_team.add_stylebox_override("panel", UI44.panel_box(10))
	var team_label = ts.get_node("%TheTeam").get_node_or_null("Label")
	if team_label:
		team_label.add_font_override("font", UI44.title_font(22))
		team_label.add_color_override("font_color", UI44.IVORY)
	var title = ts.get_node("%ScenarioTitle")
	title.add_font_override("font", UI44.heavy_font(36, UI44.GOLD))
	title.add_color_override("font_color", UI44.GOLD)
	ts.get_node("%ModularButton").get_parent().get_node("ModularLabel").add_font_override("font", UI44.title_font(24))
	var modular = ts.get_node("%ModularButton")
	modular.rect_min_size = Vector2(380, 56)
	UI44.style_button(modular, "normal", 22, 56)
	modular.clip_text = true
	#(the team slots: their own UI 4-4-1 row box, HeroDeckSelect._ui44_row)
	_expert_buttons(ts)
	_footer(ts)
	update_texts(ts)
	on_tab(ts, ts.selected_tab)

#a VBoxContainer drawn as a panel: its title as the panel header
const HERO_COLUMNS := 6
const HERO_TILE := 150
const VILLAIN_COLUMNS := 5
const VILLAIN_TILE := 168
const TILE_GAP := 14

#a grid put in a vertical scroll (same node, same unique name)
static func _scroll(ts, grid: GridContainer, scroll_name: String) -> void:
	var scroll = ScrollContainer.new()
	scroll.name = scroll_name
	scroll.scroll_horizontal_enabled = false
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var parent = grid.get_parent()
	parent.add_child(scroll)
	parent.move_child(scroll, grid.get_index())
	UI44.reparent(grid, scroll)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_constant_override("hseparation", TILE_GAP)
	grid.add_constant_override("vseparation", TILE_GAP)

#the name under a portrait tile: as wide as the picture, up to two lines
static func style_tile_name(label: Label, width: float) -> void:
	label.clip_text = false
	label.autowrap = true
	label.max_lines_visible = 2
	label.align = Label.ALIGN_CENTER
	label.rect_min_size.x = width
	label.add_font_override("font", UI44.title_font(19))
	label.add_color_override("font_color", UI44.IVORY)

static func _panel(box: Control, header: Control) -> void:
	box.add_constant_override("separation", 12)
	UI44.draw_panel_behind(box)
	if header is Label:
		header.add_stylebox_override("normal", UI44.panel_header_box())
		header.add_font_override("font", UI44.title_font(26))
		header.add_color_override("font_color", UI44.IVORY)
		header.align = Label.ALIGN_LEFT
		header.autowrap = false
		header.clip_text = true
		header.rect_min_size.y = 52

static func _expert_buttons(ts) -> void:
	var expert: CheckBox = ts.get_node("%ExpertMode")
	var row = expert.get_parent()
	if row.get_node_or_null("UI44Difficulty"):
		return
	var box = VBoxContainer.new()
	box.name = "UI44Difficulty"
	box.add_constant_override("separation", 8)
	var label = UI44.title_label(UI44.t("UI44_DIFFICULTY", "Difficulty"), 24)
	label.name = "DifficultyLabel"
	box.add_child(label)
	var buttons = HBoxContainer.new()
	buttons.add_constant_override("separation", 12)
	box.add_child(buttons)
	for kind in ["normal", "expert"]:
		var b = Button.new()
		b.name = "Difficulty_" + kind
		b.toggle_mode = true
		b.rect_min_size = Vector2(200, 56)
		b.connect("pressed", ts, "ui44_set_expert", [kind == "expert"])
		UI44.style_button(b, "tab", 24, 56)
		buttons.add_child(b)
	row.add_child(box)
	row.move_child(box, 0)
	expert.visible = false
	if !expert.is_connected("toggled", ts, "ui44_expert_changed"):
		expert.connect("toggled", ts, "ui44_expert_changed")

static func sync_expert(ts) -> void:
	var expert: CheckBox = ts.get_node("%ExpertMode")
	var box = expert.get_parent().get_node_or_null("UI44Difficulty")
	if !box:
		return
	var normal = box.find_node("Difficulty_normal", true, false)
	var hard = box.find_node("Difficulty_expert", true, false)
	normal.pressed = !expert.pressed
	hard.pressed = expert.pressed
	normal.disabled = expert.disabled
	hard.disabled = expert.disabled
	_readable_options(ts.get_node("%ScenarioOptions"))

#UI 4-4-1: the scenario's options (standard set...) as readable as the
#modular set line: caption in the title font, list in a bigger font
static func _readable_options(node: Node) -> void:
	for c in node.get_children():
		if c is Label:
			c.add_font_override("font", UI44.title_font(24))
			c.add_color_override("font_color", UI44.IVORY)
		elif c is OptionButton:
			c.add_font_override("font", UI44.body_font(21))
			c.rect_min_size = Vector2(max(c.rect_min_size.x, 260), 48)
		elif c is Container:
			c.add_constant_override("separation", 12)
			_readable_options(c)

static func _move_to(node: Node, parent: Node, owner: Node) -> void:
	node.get_parent().remove_child(node)
	parent.add_child(node)
	node.owner = owner

static func _footer(ts) -> void:
	var frame = ts.get_meta("ui44_frame")
	var footer: Control = frame.footer
	var row = HBoxContainer.new()
	row.name = "UI44FooterRow"
	row.anchor_right = 1
	row.anchor_bottom = 1
	row.margin_left = UI44.MARGIN
	row.margin_right = -UI44.MARGIN
	row.add_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGN_BEGIN
	footer.add_child(row)
	var cancel: Button = ts.get_node("%CancelButton")
	var back = Button.new()
	back.name = "UI44BackToTeam"
	back.connect("pressed", ts, "_on_ButtonBackToHeroes_pressed")
	ts.get_node("MainMenu/Outercontainer/MainContainer/ScenarioSelectionTab/TeamScenarioPanel/YourTeamContainer/Container/ButtonBackToHeroes").visible = false
	_move_to(cancel, row, ts)
	row.add_child(back)
	var folder = ts.get_node("%FolderLabel")
	var mid = VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGN_CENTER
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mid)
	#the adventure mode line: in the footer, not over the panels
	var warning = ts.get_node("%AdventureModeWarning")
	warning.rect_min_size.x = 0
	warning.align = Label.ALIGN_CENTER
	warning.autowrap = true
	_move_to(warning, mid, ts)
	_move_to(folder, mid, ts)
	folder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	folder.add_font_override("font", UI44.body_font(16))
	folder.add_color_override("font_color", UI44.MUTED)
	#UI 4-4-2: the user folder path is internal information: not shown to
	#players here (Settings > Advanced settings still shows it)
	folder.visible = false
	var next: Button = ts.get_node("%ButtonNext")
	var launch: Button = ts.get_node("%LaunchButton")
	_move_to(next, row, ts)
	_move_to(launch, row, ts)
	ts.get_node("MainMenu/Outercontainer/Margin2").visible = false
	for b in [cancel, back]:
		b.rect_min_size = Vector2(280, 58)
		b.size_flags_horizontal = 0
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UI44.style_button(b, "normal", 24, 58)
	for b in [next, launch]:
		b.rect_min_size = Vector2(340, 66)
		b.size_flags_horizontal = 0
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UI44.style_button(b, "primary", 28, 66)
	#the old panels of the two buttons take no room any more
	for path in ["MainMenu/Outercontainer/MainContainer/HeroSelectionTab/LeftRight/TeamButtonPanel",
			"MainMenu/Outercontainer/MainContainer/ScenarioSelectionTab/TeamScenarioPanel/ScenarioButtonPanel"]:
		ts.get_node(path).visible = false

#texts that depend on the language / the team
static func update_texts(ts) -> void:
	if !ts.has_meta("ui44_frame"):
		return
	ts.get_node("%CancelButton").text = "<  " + UI44.t("MENU_MAIN_MENU", "Main menu")
	var back = ts.find_node("UI44BackToTeam", true, false)
	if back:
		back.text = "<  " + UI44.t("UI44_TEAM_STEP", "Team")
	ts.get_node("%ButtonNext").text = UI44.t("UI44_NEXT_STEP", "Next step") + "  >"
	ts.get_node("%LaunchButton").text = UI44.t("UI44_START_GAME", "Start game") + "  >"
	var box = ts.get_node("%ExpertMode").get_parent().get_node_or_null("UI44Difficulty")
	if box:
		box.get_node("DifficultyLabel").text = UI44.t("UI44_DIFFICULTY", "Difficulty")
		box.find_node("Difficulty_normal", true, false).text = UI44.t("UI44_NORMAL", "Normal")
		box.find_node("Difficulty_expert", true, false).text = UI44.t("UI44_EXPERT", "Expert")
	ts.get_node("%TeamPanel/Label").text = UI44.t("UI44_MY_TEAM", "My team") + "  ·  %d / %d" % [ts.get_team_size(), ts.HERO_COUNT]
	ts.get_node("%ScenarioLabel").text = UI44.t("UI44_SCENARIO_OPTIONS", "Scenario")
	ts.get_node("%ModularButton").get_parent().get_node("ModularLabel").text = UI44.t("UI44_MODULAR_SETS", "Modular sets")
	var team_label = ts.get_node("%TheTeam").get_node_or_null("Label")
	if team_label:
		team_label.text = UI44.t("UI44_SELECTED_TEAM", "Team")
	sync_expert(ts)
	on_tab(ts, ts.selected_tab)

static func on_tab(ts, tab_name: String) -> void:
	if !ts.has_meta("ui44_frame"):
		return
	var frame = ts.get_meta("ui44_frame")
	var heroes = tab_name == "HeroSelectionTab"
	frame.title.text = UI44.t("UI44_TEAM_TITLE", "Team") if heroes else UI44.t("UI44_SCENARIO_TITLE", "Scenario")
	var step1 = "01  " + UI44.t("UI44_TEAM_STEP", "Team")
	var step2 = "02  " + UI44.t("UI44_SCENARIO_STEP", "Scenario")
	frame.crumb.text = step1 + "     /     " + step2
	ts.get_node("%ButtonNext").visible = heroes
	ts.get_node("%LaunchButton").visible = !heroes
	var back = ts.find_node("UI44BackToTeam", true, false)
	if back:
		back.visible = !heroes

#TeamSelection.resize() puts the menu at the top of the screen: below the
#top bar instead, above the bottom bar
static func after_resize(ts) -> void:
	if !ts.has_meta("ui44_frame"):
		return
	var main = ts.get_node("MainMenu")
	main.rect_position.y = UI44.HEADER_H + 8
	main.rect_size.y = 1080 - UI44.HEADER_H - UI44.FOOTER_H - 16
	#(the grids scroll: their boxes go down to the footer bar)
	var avail = main.rect_size.y - 24
	ts.get_node("%HeroesPanel").rect_min_size.y = avail
	var vscroll = ts.get_node_or_null("%Scenarios")
	if vscroll and vscroll.get_parent() is ScrollContainer:
		vscroll.get_parent().rect_min_size.y = avail - 110
		vscroll.rect_min_size.y = 0
	#UI 4-4-2: the scenario's picture a bit smaller, so that the options
	#column, with the "can't start" lines under it, stays above the footer
	#(it made both panels taller than the screen and covered the buttons)
	var picture = ts.get_node("%ScenarioTexture")
	picture.rect_min_size = Vector2(320, 400)
	picture.rect_size = picture.rect_min_size
	picture.rect_pivot_offset = picture.rect_size / 2
	if ts.launch_status_label:
		ts.launch_status_label.add_font_override("normal_font", UI44.body_font(17))
