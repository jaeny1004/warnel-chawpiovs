# UI 4-4 design system (approved "A" design: modern comics, navy / gold).
# Design pack: _ui_reference/ui_redesign/ui44_design_pack (DESIGN_SPEC.md,
# design_tokens.json, mockups/). One place for the tokens (colors, sizes,
# fonts), the button skins (7 states, from the pack's button_*.png, kept as
# lossless .res in assets/ui44 so no editor import is needed) and the boxes
# of the menu screens.
#
# - menu_theme(): the Theme of the menu screens (main menu, settings, team
#   selection, deck screens, collection, multiplayer...). A copy of darktheme
#   (so every control type keeps a look) with the UI 4-4 boxes, colors and
#   fonts. darktheme itself is unchanged: it is also used by the cards
#   (CardFront) and the board.
# - style_button(button, kind): one button in one of the skins (normal,
#   primary, danger, selected, tab), its text in the title font.
# - frame / header / footer / panel helpers for the common screen layout
#   (header 110 px with a gold line, footer 98 px, panels with a header).
# ComicTheme (the in-game look) shares the same tokens and button skins.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Reference

#palette (design_tokens.json)
const INK := Color("0a0e1f")
const NAVY := Color("16224d")
const PANEL := Color("14243c")
const SURFACE := Color("223653")
const LINE := Color("526783")
const GOLD := Color("ffd23f")
const ORANGE := Color("c87821")
const BLUE := Color("2456c8")
const RED := Color("e23636")
const IVORY := Color("f5f0e5")
const MUTED := Color("a9b9d0")
const SUCCESS := Color("8dd5aa")
#derived
const FIELD := Color("0e1830")
const HEADER_BG := Color(0.035, 0.05, 0.11, 0.94)
const PRIMARY_TEXT := Color("2b1d06")
const DISABLED_TEXT := Color(0.66, 0.72, 0.80, 0.55)
const WARNING := Color("f2b705")

#typography (px at 1920x1080)
const LOGO_PX := 100
const MAIN_BUTTON_PX := 42
const SCREEN_TITLE_PX := 46
const PANEL_TITLE_PX := 30
const BUTTON_PX := 28
const BODY_PX := 24
const CAPTION_PX := 20
const HUD_PX := 24

#layout (px at 1920x1080)
const HEADER_H := 110
const FOOTER_H := 98
const MARGIN := 40
const GAP := 22
const PANEL_PADDING := 20
const ROW_GAP := 14

#motion
const HOVER_MS := 150
const TRANSITION_MS := 200

const TITLE_FONT := "res://fonts/korean/NanumSquareB.ttf"
const BODY_FONT := "res://fonts/korean/NanumGothic-Regular.ttf"
const LOGO_FONT := "res://fonts/Bangers-Regular.ttf"
const ASSETS := "res://assets/ui44/"
#button skin heights available (the pack's 520x100 skins scaled, so the
#slanted ends and the halftone dots keep their shape)
const SKIN_HEIGHTS := [100, 72, 56]
#texture margins of the 100 px skin (left slant, right slant + dots)
const SKIN_LEFT := 30
const SKIN_RIGHT := 150

static func _cache() -> Object:
	return cfc

static func _cached(key: String):
	var c = _cache()
	return c.get_meta(key) if c.has_meta(key) else null

static func _store(key: String, value):
	_cache().set_meta(key, value)
	return value

# ---------------------------------------------------------------- fonts

#kind: "title" (NanumSquare Bold), "body" (NanumGothic), "logo" (Bangers)
static func font(kind: String, size: int, outline := 0, outline_color := INK) -> DynamicFont:
	var key = "ui44_font_%s_%d_%d_%s" % [kind, size, outline, outline_color.to_html()]
	var cached = _cached(key)
	if cached:
		return cached
	var path = TITLE_FONT
	match kind:
		"body":
			path = BODY_FONT
		"logo":
			path = LOGO_FONT
	var f = DynamicFont.new()
	f.font_data = load(path)
	f.size = size
	f.use_filter = true
	if outline > 0:
		f.outline_size = outline
		f.outline_color = outline_color
	#Hangul in the logo font: the title font
	if kind == "logo":
		f.add_fallback(load(TITLE_FONT))
	elif kind == "title":
		f.add_fallback(load(BODY_FONT))
	return _store(key, f)

static func title_font(size := PANEL_TITLE_PX) -> DynamicFont:
	return font("title", size)

#UI 4-4-1: titles and main buttons heavier than NanumSquare Bold alone (the
#mockups): the same font with a 1 px outline of the text's own color
static func heavy_font(size: int, color: Color) -> DynamicFont:
	return font("title", size, 1, color)

#from this size on, a title / button is drawn heavy
const HEAVY_FROM_PX := 26

static func body_font(size := BODY_PX) -> DynamicFont:
	return font("body", size)

# ---------------------------------------------------------------- textures

static func texture(name: String) -> Texture:
	var key = "ui44_tex_" + name
	var cached = _cached(key)
	if cached:
		return cached
	var tex = load(ASSETS + name + ".res")
	if tex:
		_store(key, tex)
	return tex

static func _skin_height(height: float) -> int:
	#the smallest skin at least as high (less stretching), else the largest
	var best = SKIN_HEIGHTS[0]
	for h in SKIN_HEIGHTS:
		if h >= height - 4:
			best = h
	return best

#one state of a button skin, as a 9-slice box (ends kept, middle stretched)
static func skin_box(state: String, height := 72.0, modulate := Color(1, 1, 1)) -> StyleBox:
	var h = _skin_height(height)
	var key = "ui44_skin_%s_%d_%s" % [state, h, modulate.to_html()]
	var cached = _cached(key)
	if cached:
		return cached
	var tex = texture("btn_%s_%d" % [state, h])
	if !tex:
		var flat = StyleBoxFlat.new()
		flat.bg_color = SURFACE
		return flat
	var k = h / 100.0
	var box = StyleBoxTexture.new()
	box.texture = tex
	box.margin_left = round(SKIN_LEFT * k)
	box.margin_right = round(SKIN_RIGHT * k)
	box.margin_top = 0
	box.margin_bottom = 0
	box.content_margin_left = round(26 * k) + 6
	box.content_margin_right = round(30 * k) + 6
	box.content_margin_top = 4
	box.content_margin_bottom = round(8 * k)
	box.modulate_color = modulate
	return _store(key, box)

#the skins of one kind of button, by state
#kinds: normal, primary, danger, selected (a toggle that is on), tab (a
#toggle: pressed = selected), flat (a text link)
static func button_boxes(kind: String, height := 72.0) -> Dictionary:
	var hover = skin_box("hover", height)
	var boxes = {
		"normal": skin_box("normal", height),
		"hover": hover,
		"pressed": skin_box("pressed", height),
		"disabled": skin_box("disabled", height),
		#keyboard / gamepad focus: the gold-rimmed hover skin over the state
		"focus": hover,
	}
	match kind:
		"primary":
			boxes.normal = skin_box("primary", height)
		"danger":
			boxes.normal = skin_box("danger", height)
			boxes.hover = skin_box("danger", height, Color(1.18, 1.12, 1.12))
			boxes.focus = boxes.hover
		"selected":
			boxes.normal = skin_box("selected", height)
			boxes.hover = skin_box("selected", height, Color(1.15, 1.15, 1.2))
			boxes.pressed = skin_box("selected", height)
		"tab":
			boxes.pressed = skin_box("selected", height)
		"gold_tab":
			#a tab whose selected state is the primary (gold) skin
			boxes.pressed = skin_box("primary", height)
	return boxes

static func button_colors(kind: String) -> Dictionary:
	var colors = {
		"font_color": IVORY,
		"font_color_hover": IVORY,
		"font_color_pressed": IVORY,
		"font_color_focus": IVORY,
		"font_color_disabled": DISABLED_TEXT,
	}
	if kind == "primary":
		colors.font_color = PRIMARY_TEXT
		colors.font_color_focus = IVORY
	elif kind == "gold_tab":
		colors.font_color_pressed = PRIMARY_TEXT
	return colors

#a Button (or OptionButton...) in a UI 4-4 skin. height: the skin height to
#use (the button's own min height when 0)
static func style_button(button: Control, kind := "normal", font_px := BUTTON_PX, height := 0.0) -> void:
	if !is_instance_valid(button):
		return
	if kind == "flat":
		style_link(button, font_px)
		return
	var h = height if height > 0 else max(button.rect_min_size.y, button.rect_size.y)
	if h <= 0:
		h = 64
	var boxes = button_boxes(kind, h)
	for state in boxes:
		button.add_stylebox_override(state, boxes[state])
	var colors = button_colors(kind)
	for c in colors:
		button.add_color_override(c, colors[c])
	if font_px >= HEAVY_FROM_PX:
		#(the outline in the button's main text color; a little lighter so
		#the disabled state isn't brighter than its text)
		var c = PRIMARY_TEXT if kind == "primary" else Color(IVORY.r, IVORY.g, IVORY.b, 0.85)
		button.add_font_override("font", heavy_font(font_px, c))
	else:
		button.add_font_override("font", title_font(font_px))
	button.set_meta("ui44_kind", kind)

#a text-only button (footer links: credits, what's new...)
static func style_link(button: Control, font_px := CAPTION_PX) -> void:
	var empty = StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_stylebox_override(state, empty)
	button.add_color_override("font_color", MUTED)
	button.add_color_override("font_color_hover", GOLD)
	button.add_color_override("font_color_pressed", GOLD)
	button.add_color_override("font_color_focus", GOLD)
	button.add_font_override("font", body_font(font_px))

#a skin made selected (toggle on) or back to its kind, for buttons used as
#tabs / categories that are not toggle buttons
static func set_selected(button: Control, selected: bool) -> void:
	if !is_instance_valid(button):
		return
	var kind = button.get_meta("ui44_kind") if button.has_meta("ui44_kind") else "normal"
	var h = max(button.rect_min_size.y, button.rect_size.y)
	var boxes = button_boxes("selected" if selected else kind, h if h > 0 else 64)
	for state in boxes:
		button.add_stylebox_override(state, boxes[state])

# ---------------------------------------------------------------- boxes

static func flat(bg: Color, border := Color(0, 0, 0, 0), width := 0, margins := Vector2(0, 0)) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.content_margin_left = margins.x
	box.content_margin_right = margins.x
	box.content_margin_top = margins.y
	box.content_margin_bottom = margins.y
	return box

#a panel: panel navy, thin line, gold top edge
static func panel_box(padding := PANEL_PADDING) -> StyleBoxFlat:
	var box = flat(Color(PANEL.r, PANEL.g, PANEL.b, 0.96), LINE, 1, Vector2(padding, padding))
	box.border_width_top = 2
	box.border_color = LINE
	return box

#the header strip of a panel (its title on it)
static func panel_header_box() -> StyleBoxFlat:
	var box = flat(SURFACE, Color(0, 0, 0, 0), 0, Vector2(PANEL_PADDING, 10))
	box.border_width_top = 3
	box.border_color = GOLD
	return box

#an input / dropdown field
static func field_box(focus := false) -> StyleBoxFlat:
	return flat(FIELD, GOLD if focus else LINE, 2 if focus else 1, Vector2(14, 8))

#a tile (hero portrait, deck, villain): surface, line border; selected: gold
static func tile_box(selected := false) -> StyleBoxFlat:
	var box = flat(Color(SURFACE.r, SURFACE.g, SURFACE.b, 0.7), GOLD if selected else LINE, 3 if selected else 1, Vector2(6, 6))
	return box

#the dark bar at the top or bottom of a menu screen
static func bar_box(top: bool) -> StyleBoxFlat:
	var box = flat(HEADER_BG)
	if top:
		box.border_width_bottom = 2
	else:
		box.border_width_top = 2
	box.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55) if top else Color(LINE.r, LINE.g, LINE.b, 0.8)
	return box

#the whole screen: a background picture (main / menu / board)
static func background_box(name := "menu") -> StyleBox:
	var tex = texture("bg_" + name)
	if !tex:
		return flat(NAVY)
	var box = StyleBoxTexture.new()
	box.texture = tex
	return box

# ---------------------------------------------------------------- theme

#the Theme of the menu screens (see the top of the file)
static func menu_theme() -> Theme:
	var cached = _cached("ui44_menu_theme")
	if cached:
		return cached
	var base = load("res://themes/darktheme/darktheme.theme")
	var theme: Theme = base.duplicate() if base else Theme.new()
	theme.default_font = body_font(BODY_PX)
	#buttons
	for type in ["Button", "MenuButton", "ToolButton"]:
		var boxes = button_boxes("normal", 56)
		for state in boxes:
			theme.set_stylebox(state, type, boxes[state])
		var colors = button_colors("normal")
		for c in colors:
			theme.set_color(c, type, colors[c])
		theme.set_font("font", type, title_font(BUTTON_PX - 2))
	#dropdowns: a field with the arrow
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var box = field_box(state in ["hover", "focus", "pressed"])
		box.content_margin_right = 34
		if state == "disabled":
			box.bg_color = Color(FIELD.r, FIELD.g, FIELD.b, 0.5)
		theme.set_stylebox(state, "OptionButton", box)
	theme.set_font("font", "OptionButton", body_font(CAPTION_PX + 1))
	for c in ["font_color", "font_color_hover", "font_color_pressed", "font_color_focus"]:
		theme.set_color(c, "OptionButton", IVORY)
	theme.set_color("font_color_disabled", "OptionButton", DISABLED_TEXT)
	#text fields
	theme.set_stylebox("normal", "LineEdit", field_box(false))
	theme.set_stylebox("focus", "LineEdit", field_box(true))
	theme.set_stylebox("read_only", "LineEdit", field_box(false))
	theme.set_font("font", "LineEdit", body_font(CAPTION_PX + 1))
	theme.set_color("font_color", "LineEdit", IVORY)
	theme.set_color("cursor_color", "LineEdit", GOLD)
	theme.set_color("selection_color", "LineEdit", Color(BLUE.r, BLUE.g, BLUE.b, 0.8))
	theme.set_color("font_color_placeholder", "LineEdit", Color(MUTED.r, MUTED.g, MUTED.b, 0.7))
	theme.set_stylebox("normal", "TextEdit", field_box(false))
	theme.set_stylebox("read_only", "TextEdit", field_box(false))
	theme.set_font("font", "TextEdit", body_font(CAPTION_PX))
	theme.set_color("font_color", "TextEdit", IVORY)
	#labels and rich text
	theme.set_font("font", "Label", body_font(BODY_PX - 2))
	theme.set_color("font_color", "Label", IVORY)
	theme.set_color("font_color_shadow", "Label", Color(0, 0, 0, 0))
	theme.set_font("normal_font", "RichTextLabel", body_font(CAPTION_PX))
	theme.set_font("bold_font", "RichTextLabel", title_font(CAPTION_PX))
	theme.set_font("italics_font", "RichTextLabel", body_font(CAPTION_PX))
	theme.set_font("bold_italics_font", "RichTextLabel", title_font(CAPTION_PX))
	theme.set_color("default_color", "RichTextLabel", IVORY)
	#check boxes, links
	for type in ["CheckBox", "CheckButton"]:
		theme.set_font("font", type, body_font(CAPTION_PX + 1))
		theme.set_color("font_color", type, IVORY)
		theme.set_color("font_color_hover", type, GOLD)
		theme.set_color("font_color_pressed", type, IVORY)
		theme.set_color("font_color_hover_pressed", type, GOLD)
	theme.set_font("font", "LinkButton", body_font(CAPTION_PX))
	theme.set_color("font_color", "LinkButton", MUTED)
	theme.set_color("font_color_hover", "LinkButton", GOLD)
	theme.set_color("font_color_pressed", "LinkButton", GOLD)
	#panels, popups, tooltips
	for type in ["Panel", "PanelContainer"]:
		theme.set_stylebox("panel", type, panel_box())
	for type in ["PopupPanel", "PopupDialog", "WindowDialog", "AcceptDialog", "ConfirmationDialog"]:
		var box = panel_box(18)
		box.border_width_top = 3
		box.border_color = GOLD
		box.shadow_color = Color(0, 0, 0, 0.55)
		box.shadow_size = 18
		if type != "PopupPanel" and type != "PopupDialog":
			#(the title bar is drawn above the window's rect: the box
			#reaches up to cover it)
			box.expand_margin_top = 46
		theme.set_stylebox("panel", type, box)
	for type in ["WindowDialog", "AcceptDialog", "ConfirmationDialog"]:
		theme.set_font("title_font", type, title_font(PANEL_TITLE_PX - 6))
		theme.set_color("title_color", type, GOLD)
		theme.set_constant("title_height", type, 40)
		theme.set_constant("hseparation", type, 24)
	var menu = flat(Color("101c33"), LINE, 1, Vector2(8, 6))
	theme.set_stylebox("panel", "PopupMenu", menu)
	theme.set_stylebox("hover", "PopupMenu", flat(SURFACE, GOLD, 0))
	theme.set_font("font", "PopupMenu", body_font(CAPTION_PX + 1))
	theme.set_color("font_color", "PopupMenu", IVORY)
	theme.set_color("font_color_hover", "PopupMenu", GOLD)
	theme.set_constant("vseparation", "PopupMenu", 10)
	theme.set_stylebox("panel", "TooltipPanel", flat(Color("101c33"), GOLD, 1, Vector2(10, 6)))
	theme.set_font("font", "TooltipLabel", body_font(CAPTION_PX - 2))
	theme.set_color("font_color", "TooltipLabel", IVORY)
	#lists
	theme.set_stylebox("bg", "ItemList", flat(FIELD, LINE, 1, Vector2(6, 6)))
	theme.set_stylebox("bg_focus", "ItemList", flat(FIELD, LINE, 1, Vector2(6, 6)))
	theme.set_stylebox("selected", "ItemList", flat(SURFACE, GOLD, 1))
	theme.set_stylebox("selected_focus", "ItemList", flat(SURFACE, GOLD, 1))
	theme.set_font("font", "ItemList", body_font(CAPTION_PX))
	theme.set_color("font_color", "ItemList", IVORY)
	theme.set_color("font_color_selected", "ItemList", GOLD)
	theme.set_stylebox("bg", "Tree", flat(FIELD, LINE, 1, Vector2(6, 6)))
	theme.set_font("font", "Tree", body_font(CAPTION_PX))
	theme.set_color("font_color", "Tree", IVORY)
	#tabs
	for type in ["TabContainer", "Tabs"]:
		var tab_fg = flat(SURFACE, GOLD, 0, Vector2(18, 8))
		tab_fg.border_width_top = 3
		theme.set_stylebox("tab_fg", type, tab_fg)
		theme.set_stylebox("tab_bg", type, flat(FIELD, LINE, 0, Vector2(18, 8)))
		theme.set_stylebox("tab_disabled", type, flat(FIELD, LINE, 0, Vector2(18, 8)))
		theme.set_font("font", type, title_font(CAPTION_PX + 2))
		theme.set_color("font_color_fg", type, GOLD)
		theme.set_color("font_color_bg", type, MUTED)
	theme.set_stylebox("panel", "TabContainer", panel_box())
	#scroll bars: thin, gold grabber
	for type in ["VScrollBar", "HScrollBar"]:
		var track = flat(Color(FIELD.r, FIELD.g, FIELD.b, 0.8), Color(0, 0, 0, 0), 0, Vector2(5, 5))
		track.set_corner_radius_all(5)
		theme.set_stylebox("scroll", type, track)
		theme.set_stylebox("scroll_focus", type, track)
		for g in ["grabber", "grabber_highlight", "grabber_pressed"]:
			var grab = flat(LINE if g == "grabber" else GOLD)
			grab.set_corner_radius_all(5)
			grab.content_margin_left = 5
			grab.content_margin_right = 5
			grab.content_margin_top = 5
			grab.content_margin_bottom = 5
			theme.set_stylebox(g, type, grab)
	#separators
	var line = StyleBoxLine.new()
	line.color = Color(LINE.r, LINE.g, LINE.b, 0.8)
	line.thickness = 1
	theme.set_stylebox("separator", "HSeparator", line)
	var vline = line.duplicate()
	vline.vertical = true
	theme.set_stylebox("separator", "VSeparator", vline)
	#progress
	theme.set_stylebox("bg", "ProgressBar", flat(FIELD, LINE, 1))
	theme.set_stylebox("fg", "ProgressBar", flat(GOLD))
	theme.set_font("font", "ProgressBar", body_font(CAPTION_PX - 2))
	return _store("ui44_menu_theme", theme)

# ---------------------------------------------------------------- layout

#a Label in the title font
static func title_label(text: String, px := SCREEN_TITLE_PX, color := IVORY) -> Label:
	var label = Label.new()
	label.text = text
	label.add_font_override("font", heavy_font(px, color) if px >= HEAVY_FROM_PX else title_font(px))
	label.add_color_override("font_color", color)
	label.valign = Label.VALIGN_CENTER
	return label

#a header strip for a panel (its title in the title font, gold top edge)
static func panel_header(text: String, px := PANEL_TITLE_PX) -> PanelContainer:
	var header = PanelContainer.new()
	header.name = "UI44Header"
	header.add_stylebox_override("panel", panel_header_box())
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label = title_label(text, px)
	label.name = "Title"
	header.add_child(label)
	return header

#the background, top bar and bottom bar of a menu screen, put behind the
#screen's own content (index 0). Returns {"header": Panel, "title": Label,
#"crumb": Label, "footer": Panel}. Nothing is moved: the screen's content
#is laid out to fit between the bars by its own code / scene.
static func add_screen_frame(root: Control, title: String, crumb := "", bg := "menu", with_footer := true) -> Dictionary:
	var frame = Control.new()
	frame.name = "UI44Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.anchor_right = 1
	frame.anchor_bottom = 1
	var back = Panel.new()
	back.name = "Background"
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.anchor_right = 1
	back.anchor_bottom = 1
	back.add_stylebox_override("panel", background_box(bg))
	frame.add_child(back)
	var header = Panel.new()
	header.name = "HeaderBar"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.anchor_right = 1
	header.margin_bottom = HEADER_H
	header.add_stylebox_override("panel", bar_box(true))
	frame.add_child(header)
	var title_label = title_label(title, SCREEN_TITLE_PX)
	title_label.name = "ScreenTitle"
	title_label.margin_left = 50
	title_label.margin_top = 0
	title_label.margin_bottom = HEADER_H
	title_label.margin_right = 1100
	header.add_child(title_label)
	var crumb_label = Label.new()
	crumb_label.name = "Crumb"
	crumb_label.text = crumb
	crumb_label.align = Label.ALIGN_RIGHT
	crumb_label.valign = Label.VALIGN_CENTER
	crumb_label.anchor_left = 1
	crumb_label.anchor_right = 1
	crumb_label.margin_left = -1000
	crumb_label.margin_right = -50
	crumb_label.margin_bottom = HEADER_H
	crumb_label.add_font_override("font", body_font(26))
	crumb_label.add_color_override("font_color", MUTED)
	header.add_child(crumb_label)
	var footer = null
	if with_footer:
		footer = Panel.new()
		footer.name = "FooterBar"
		footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.anchor_top = 1
		footer.anchor_right = 1
		footer.anchor_bottom = 1
		footer.margin_top = -FOOTER_H
		footer.add_stylebox_override("panel", bar_box(false))
		frame.add_child(footer)
	root.add_child(frame)
	root.move_child(frame, 0)
	return {"frame": frame, "header": header, "title": title_label, "crumb": crumb_label, "footer": footer}

#the translated text of a key, or English while the translation files don't
#have the key (same rule as MainMenu.translated)
static func t(key: String, english: String) -> String:
	var text = TranslationServer.translate(key)
	return english if text == key else text

#moves a node (and its children) under another parent. The nodes of the
#scene keep their owner, so their unique names (%Name) still work
static func reparent(node: Node, new_parent: Node, index := -1) -> void:
	var owners = {}
	_collect_owners(node, owners)
	node.get_parent().remove_child(node)
	new_parent.add_child(node)
	if index >= 0:
		new_parent.move_child(node, index)
	for n in owners:
		if is_instance_valid(n) and n.owner == null:
			n.owner = owners[n]

static func _collect_owners(node: Node, owners: Dictionary) -> void:
	if node.owner:
		owners[node] = node.owner
	for c in node.get_children():
		_collect_owners(c, owners)

#a container drawn as a panel (VBox / HBox have no panel of their own): a
#hidden child draws the panel behind the container's children
static func draw_panel_behind(box: Control, style: StyleBox = null) -> void:
	if box.get_node_or_null("UI44PanelDrawer"):
		return
	var drawer = load("res://src/wc/ui/PanelDrawer44.gd").new()
	drawer.name = "UI44PanelDrawer"
	drawer.target = box
	drawer.style = style if style else panel_box(0)
	box.add_child(drawer)
	box.move_child(drawer, 0)
	box.connect("draw", drawer, "draw_on_target")
