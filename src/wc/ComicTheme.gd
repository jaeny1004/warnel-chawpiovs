# The comic-book look of the in-game UI (UI 3-8): one place for its colors,
# outlines, drop shadows and headers, used by every in-game window and
# panel (choice windows, the right side card panel, toasts, the HUD, the
# phase button, the reveal spotlight...).
#
# - get_theme(): the in-game Theme. A copy of the game's darktheme with the
#   same fonts, sizes and text colors (text untouched): only its panel and
#   button boxes are recolored. Every box keeps its border widths and
#   margins (nothing moves or changes size); a hard comic drop shadow is
#   drawn outside the box. The main menu, the deckbuilder, the lobby, the
#   options and the cards keep darktheme. Used by the NotificationLayer
#   (HUD, toasts, log) and, through style_window(), by the windows.
# - style_window(window): a window opened over the board (cfc's modal
#   menus): its panels and buttons given the in-game boxes (its theme
#   itself unchanged), its title as a comic header.
# - panel_box(), button_box(), caption_box(), title_box(), toggle_box(),
#   action_button(): the same boxes for the panels made in code.
#
# Choice buttons all share one neutral style (no red / green that would
# make an option look right or wrong): normal, hover, pressed, disabled.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Reference

#colors
#UI 4-4: the shared design tokens (src/wc/ui/UI44.gd, design_tokens.json,
#docs/DESIGN_SYSTEM.md): the same colors in the menus and in the battle
const UI44 = preload("res://src/wc/ui/UI44.gd")
const INK = UI44.INK
const NAVY = UI44.NAVY
const NAVY_DEEP := Color("0e1636")
const GOLD = UI44.GOLD
const GOLD_DEEP = UI44.WARNING
const RED = UI44.RED
const SKY := Color("5fd0ff")
const BLUE = UI44.BLUE
const IVORY = UI44.IVORY
const DISABLED_BG := Color("283050")
const DISABLED_BORDER := Color("465073")
const DISABLED_TEXT := Color(0.82, 0.85, 0.93, 0.42)
#UI 3-10 palette (DESIGN_SYSTEM.md): the tokens of the new components
#(villain banners, Guard speech bubble, Crisis siren, locked targets)
const PAL_NAVY := Color("243653")
const PAL_NAVY_DARK := Color("19263D")
const PAL_INK := Color("141B2A")
const PAL_SHADOW := Color("101726")
const PAL_ATTACK := Color("B72C38")
const PAL_ATTACK_LIGHT := Color("F49B8A")
const PAL_ATTACK_TITLE := Color("FFD1C4")
const PAL_SCHEME := Color("674A9C")
const PAL_SCHEME_LIGHT := Color("BDA9E2")
const PAL_SCHEME_TITLE := Color("E1D2FF")
const PAL_ACCENT := Color("FFD54D")
const PAL_RESPONSE := Color("68D9F8")
const PAL_IVORY_TEXT := Color("FFF4D9")
const PAL_BUBBLE := Color("FFF9DB")
const PAL_SIREN := Color("FA4550")
const PAL_SIREN_DARK := Color("8F1528")
const PAL_SIREN_LIGHT := Color("FF9B91")
const PAL_SIREN_GLOW := Color("FFF2A9")
const PAL_SIREN_BASE := Color("222E40")

#outlines, shadows (hard, offset: printed comics), corners
const OUTLINE := 3
const PANEL_SHADOW := Vector2(6, 6)
const BUTTON_SHADOW := Vector2(4, 4)
const PRESSED_SHADOW := Vector2(1, 1)
const CORNER := 3
#the header of a window: a gold strip with halftone dots
const HALFTONE_CELL := 10
const HALFTONE_DOT := 2.2
const TITLE_MARGIN := Vector2(14, 4)

const BASE_THEME := "res://themes/darktheme/darktheme.theme"
const PANEL_TYPES := ["Panel", "PanelContainer", "PopupPanel", "PopupDialog", "PopupMenu", "TooltipPanel"]
const BUTTON_TYPES := ["Button", "OptionButton", "MenuButton", "ToolButton"]
const BUTTON_STATES := ["normal", "hover", "pressed", "focus", "disabled"]

static func get_theme() -> Theme:
	if cfc.has_meta("comic_theme"):
		return cfc.get_meta("comic_theme")
	var base = load(BASE_THEME)
	var theme: Theme = base.duplicate() if base else Theme.new()
	for type in PANEL_TYPES:
		if theme.has_stylebox("panel", type):
			theme.set_stylebox("panel", type, panel_box(theme.get_stylebox("panel", type)))
	for type in BUTTON_TYPES:
		for state in BUTTON_STATES:
			var original = theme.get_stylebox(state, type) if theme.has_stylebox(state, type) else null
			theme.set_stylebox(state, type, button_box(state, original))
		theme.set_color("font_color", type, IVORY)
		theme.set_color("font_color_focus", type, IVORY)
		theme.set_color("font_color_hover", type, IVORY)
		theme.set_color("font_color_pressed", type, IVORY)
		theme.set_color("font_color_disabled", type, UI44.DISABLED_TEXT)
	cfc.set_meta("comic_theme", theme)
	return theme

#the card panel shown for a stack event (StackEventDisplay, the panel on the
#right side): its boxes only, shared by every panel. No font in it: its text
#keeps the fonts it had (Godot's default theme). Same margins as before
const EVENT_PANEL_MARGIN := 7.0
static func event_panel_theme() -> Theme:
	if cfc.has_meta("comic_event_theme"):
		return cfc.get_meta("comic_event_theme")
	var theme = Theme.new()
	var panel = panel_box(null)
	panel.set_default_margin(MARGIN_LEFT, EVENT_PANEL_MARGIN)
	panel.set_default_margin(MARGIN_RIGHT, EVENT_PANEL_MARGIN)
	panel.set_default_margin(MARGIN_TOP, EVENT_PANEL_MARGIN)
	panel.set_default_margin(MARGIN_BOTTOM, EVENT_PANEL_MARGIN)
	theme.set_stylebox("panel", "PanelContainer", panel)
	var text_box = panel.duplicate()
	text_box.bg_color = NAVY_DEEP
	text_box.border_color = NAVY_DEEP
	_shadow(text_box, Vector2())
	theme.set_stylebox("panel", "Panel", text_box)
	for state in BUTTON_STATES:
		theme.set_stylebox(state, "Button", button_box(state, null))
	theme.set_color("font_color", "Button", IVORY)
	theme.set_color("font_color_hover", "Button", INK)
	theme.set_color("font_color_pressed", "Button", INK)
	theme.set_color("font_color_disabled", "Button", DISABLED_TEXT)
	cfc.set_meta("comic_event_theme", theme)
	return theme

static func _flat_from(original) -> StyleBoxFlat:
	var box = original.duplicate() if original is StyleBoxFlat else StyleBoxFlat.new()
	if !(original is StyleBoxFlat) and original is StyleBox:
		#same content margins as the box replaced
		for margin in [MARGIN_LEFT, MARGIN_RIGHT, MARGIN_TOP, MARGIN_BOTTOM]:
			box.set_default_margin(margin, original.get_margin(margin))
	return box

static func _shadow(box: StyleBoxFlat, offset: Vector2) -> void:
	box.shadow_color = Color(INK.r, INK.g, INK.b, 0.9) if offset != Vector2() else Color(0, 0, 0, 0)
	box.shadow_size = 1 if offset != Vector2() else 0
	box.shadow_offset = offset

#a panel: deep navy, ivory outline, hard shadow
static func panel_box(original = null, border = null) -> StyleBoxFlat:
	var box = _flat_from(original)
	#UI 4-4: the menu panels' colors (panel, line border), a soft shadow
	box.bg_color = Color(UI44.PANEL.r, UI44.PANEL.g, UI44.PANEL.b, 0.97)
	box.border_color = border if border != null else UI44.LINE
	if !(original is StyleBoxFlat):
		box.set_border_width_all(2)
	box.set_corner_radius_all(CORNER)
	box.shadow_color = Color(0, 0, 0, 0.5)
	box.shadow_size = 14
	box.shadow_offset = Vector2(0, 4)
	return box

#a button in one of its states: the UI 4-4 button skins (the 56 px ones),
#with the content margins of the original box (the same size as before)
const SKIN_STATES := {"normal": "normal", "hover": "hover", "pressed": "pressed", "focus": "hover", "disabled": "disabled"}
static func button_box(state: String, original = null) -> StyleBox:
	var skin = UI44.skin_box(SKIN_STATES.get(state, "normal"), 56)
	if !(skin is StyleBoxTexture):
		return _flat_button_box(state, original)
	var box: StyleBoxTexture = skin.duplicate()
	if original is StyleBox:
		for side in [MARGIN_LEFT, MARGIN_RIGHT, MARGIN_TOP, MARGIN_BOTTOM]:
			var m = original.get_default_margin(side)
			if m >= 0:
				box.set_default_margin(side, max(m, box.get_default_margin(side)) if side in [MARGIN_LEFT, MARGIN_RIGHT] else m)
	return box

#(the comic flat boxes of before: when the skins are missing)
static func _flat_button_box(state: String, original = null) -> StyleBoxFlat:
	var box = _flat_from(original)
	if !(original is StyleBoxFlat):
		box.set_border_width_all(OUTLINE)
	box.set_corner_radius_all(CORNER)
	box.border_color = INK
	box.draw_center = true
	match state:
		"hover":
			box.bg_color = GOLD
			_shadow(box, BUTTON_SHADOW)
		"pressed":
			box.bg_color = GOLD_DEEP
			_shadow(box, PRESSED_SHADOW)
		"focus":
			#(drawn over the state's box: an outline only)
			box.draw_center = false
			box.border_color = GOLD
			_shadow(box, Vector2())
		"disabled":
			box.bg_color = DISABLED_BG
			box.border_color = DISABLED_BORDER
			_shadow(box, Vector2())
		_:
			box.bg_color = BLUE
			_shadow(box, BUTTON_SHADOW)
	return box

#a short line over the board (toasts, hints, captions): navy, colored
#outline, hard shadow
static func caption_box(border := GOLD, margins := Vector2(10, 5)) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = Color(NAVY_DEEP.r, NAVY_DEEP.g, NAVY_DEEP.b, 0.94)
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(CORNER)
	box.content_margin_left = margins.x
	box.content_margin_right = margins.x
	box.content_margin_top = margins.y
	box.content_margin_bottom = margins.y
	_shadow(box, BUTTON_SHADOW)
	return box

#a window's header: a gold strip with halftone dots (its text in ink)
static func title_box() -> StyleBox:
	if cfc.has_meta("comic_title_box"):
		return cfc.get_meta("comic_title_box")
	var image = Image.new()
	image.create(HALFTONE_CELL, HALFTONE_CELL, false, Image.FORMAT_RGBA8)
	image.fill(GOLD)
	image.lock()
	var c = Vector2(HALFTONE_CELL, HALFTONE_CELL) / 2.0
	for y in HALFTONE_CELL:
		for x in HALFTONE_CELL:
			if Vector2(x + 0.5, y + 0.5).distance_to(c) <= HALFTONE_DOT:
				image.set_pixel(x, y, GOLD_DEEP)
	image.unlock()
	var texture = ImageTexture.new()
	texture.create_from_image(image, 0)
	var box = StyleBoxTexture.new()
	box.texture = texture
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.content_margin_left = TITLE_MARGIN.x
	box.content_margin_right = TITLE_MARGIN.x
	box.content_margin_top = TITLE_MARGIN.y
	box.content_margin_bottom = TITLE_MARGIN.y
	cfc.set_meta("comic_title_box", box)
	return box

static func style_title(label: Label) -> void:
	#UI 4-4: the menu panels' header (surface, gold line on top, ivory text)
	label.add_stylebox_override("normal", UI44.panel_header_box())
	label.add_color_override("font_color", UI44.IVORY)
	label.add_color_override("font_color_shadow", Color(0, 0, 0, 0))
	if !label.has_font_override("font"):
		label.add_font_override("font", UI44.title_font(28))

#a window opened over the board (cfc's modal menus): its panels and buttons
#given the in-game theme's boxes (the same shared boxes), its "Title" label
#as a header. Once per window. Its theme itself is never replaced
#(swapping the theme of a window being opened made Godot 3.5 crash at
#random), and the cards shown in it keep their own look
static func style_window(window) -> void:
	if !(window is Control) or window.has_meta("comic_styled"):
		return
	window.set_meta("comic_styled", true)
	_give_boxes(window, get_theme())
	var title = window.find_node("Title", true, false)
	if title is Label:
		style_title(title)

#the card panel of a stack event (StackEventDisplay): its panels and
#buttons given the shared boxes of event_panel_theme() (its fonts kept)
static func style_event_panel(control: Control) -> void:
	var theme = event_panel_theme()
	for node in [control] + _descendants(control):
		if node is Button and !(node is CheckBox):
			for state in BUTTON_STATES:
				node.add_stylebox_override(state, theme.get_stylebox(state, "Button"))
			for color_name in ["font_color", "font_color_hover", "font_color_pressed", "font_color_disabled"]:
				node.add_color_override(color_name, theme.get_color(color_name, "Button"))
		elif node is PanelContainer:
			node.add_stylebox_override("panel", theme.get_stylebox("panel", "PanelContainer"))
		elif node is Panel:
			node.add_stylebox_override("panel", theme.get_stylebox("panel", "Panel"))

static func _descendants(node) -> Array:
	var out = []
	for child in node.get_children():
		out.append(child)
		out += _descendants(child)
	return out

#a node added to a window once open (its buttons made in its _ready)
static func style_new_node(node) -> void:
	_give_boxes(node, get_theme())

static func _give_boxes(node, theme: Theme) -> void:
	#(a card, or a copy of one: untouched)
	if node.has_method("set_is_faceup"):
		return
	for child in node.get_children():
		_give_boxes(child, theme)
	if node is Button and !(node is CheckBox) and !(node is CheckButton):
		for state in BUTTON_STATES:
			if !node.has_stylebox_override(state):
				node.add_stylebox_override(state, theme.get_stylebox(state, "Button"))
		#UI 4-4: the menu title font (Hangul included) for the window's
		#buttons that had the theme's comic font
		if !node.has_font_override("font"):
			node.add_font_override("font", UI44.title_font(28))
		for color_name in ["font_color", "font_color_focus", "font_color_hover", "font_color_pressed", "font_color_disabled"]:
			if !node.has_color_override(color_name):
				node.add_color_override(color_name, theme.get_color(color_name, "Button"))
	elif node is PanelContainer and !node.has_stylebox_override("panel"):
		node.add_stylebox_override("panel", theme.get_stylebox("panel", "PanelContainer"))

#an ON / OFF switch (AUTO): gold when on, navy when off
static func toggle_box(on: bool) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.set_corner_radius_all(CORNER)
	box.set_border_width_all(2)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.border_color = INK
	box.bg_color = GOLD if on else NAVY
	_shadow(box, BUTTON_SHADOW if on else PRESSED_SHADOW)
	return box

#a button of the HUD with its own color (END TURN: red, PASS: gold...):
#ink outline, hard shadow, lighter on hover, pressed down
static func action_button(button: Button, bg: Color, text: Color, enabled := true) -> void:
	var box = StyleBoxFlat.new()
	box.set_border_width_all(OUTLINE)
	box.set_corner_radius_all(CORNER + 3)
	box.border_color = INK if enabled else DISABLED_BORDER
	box.bg_color = bg if enabled else DISABLED_BG
	_shadow(box, BUTTON_SHADOW if enabled else Vector2())
	var hover = box.duplicate()
	if enabled:
		hover.bg_color = bg.lightened(0.15)
	var pressed = box.duplicate()
	if enabled:
		_shadow(pressed, PRESSED_SHADOW)
	for state in ["normal", "focus", "disabled"]:
		button.add_stylebox_override(state, box)
	button.add_stylebox_override("hover", hover)
	button.add_stylebox_override("pressed", pressed)
	var color = text if enabled else DISABLED_TEXT
	for color_name in ["font_color", "font_color_hover", "font_color_pressed", "font_color_disabled", "font_color_focus"]:
		button.add_color_override(color_name, color)

#
# comic banner panel (UI 3-11): shared by the villain attack / scheme
# banner (VillainBanner.gd) and the phase banner (PhaseBanner.gd), each
# with its own reference drawing (points in a REF sized space), colors and
# timeline. Drawing only: no node, no input
#
#the phase banners: player (blue) / villain (red-purple)
const PAL_PHASE_PLAYER := Color("315C98")
const PAL_PHASE_PLAYER_LIGHT := Color("91B9E8")
const PAL_PHASE_VILLAIN := Color("8D3547")
const PAL_PHASE_VILLAIN_LIGHT := Color("F49B8A")

#a point of the reference drawing (ref: its size) in the panel's rect r
static func banner_point(p: Vector2, ref: Vector2, r: Rect2) -> Vector2:
	return r.position + Vector2(p.x / ref.x * r.size.x, p.y / ref.y * r.size.y)

#the halftone dots of a pattern (a dot every step, at offset in its cell)
#inside a reference polygon. Computed once by the caller (cached there)
static func banner_halftone(panel: PoolVector2Array, ref: Vector2, step: float, offset: float) -> Array:
	var dots = []
	var y = 0.0
	while y < ref.y:
		var x = 0.0
		while x < ref.x:
			var p = Vector2(x + offset, y + offset)
			if Geometry.is_point_in_polygon(p, panel):
				dots.append(p)
			x += step
		y += step
	return dots

#the halftone dots (banner_halftone) drawn once into a texture, for a panel
#of this size (pixels): white, the alpha is the dot's coverage (smooth
#edges). Drawn tinted with the dot color, a single draw call: one
#draw_circle per dot (500+ draw calls every frame the banner is on screen)
#took the game from 60 to 13-17 FPS (UI 3-11b). Built once per size by the
#banner (kept), never while it moves
static func banner_dot_texture(dots: Array, ref: Vector2, size: Vector2, dot_radius: float) -> ImageTexture:
	var w = int(ceil(size.x))
	var h = int(ceil(size.y))
	var img = Image.new()
	img.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	#(the same placement as banner_point: x and y scaled apart, round dots)
	var kx = size.x / ref.x
	var ky = size.y / ref.y
	var radius = dot_radius * kx
	img.lock()
	for p in dots:
		var c = Vector2(p.x * kx, p.y * ky)
		for y in range(max(0, int(floor(c.y - radius - 1))), min(h, int(ceil(c.y + radius + 1)))):
			for x in range(max(0, int(floor(c.x - radius - 1))), min(w, int(ceil(c.x + radius + 1)))):
				var cover = clamp(radius + 0.5 - Vector2(x + 0.5, y + 0.5).distance_to(c), 0.0, 1.0)
				if cover > 0.0:
					img.set_pixel(x, y, Color(1, 1, 1, cover))
	img.unlock()
	var texture = ImageTexture.new()
	texture.create_from_image(img, Texture.FLAG_FILTER)
	return texture

#a banner's dot texture for its panel size, from its cache (a Dictionary
#the banner keeps: {size: texture})
static func cached_dot_texture(cache: Dictionary, dots: Array, ref: Vector2, size: Vector2, dot_radius: float) -> ImageTexture:
	var key = Vector2(round(size.x), round(size.y))
	if !cache.has(key):
		cache[key] = banner_dot_texture(dots, ref, key, dot_radius)
	return cache[key]

#draws the panel on the canvas: hard shadow, the panel, its halftone dots
#(a texture: banner_dot_texture), its light accent lines, its ink outline.
#spec: {ref, panel, shadow (ref polygons), lines ([[from, to]...] in ref),
#base, light, dot (colors), dot_alpha, line_width, outline_width (ref
#units)}
static func draw_banner_panel(canvas: CanvasItem, r: Rect2, spec: Dictionary, dot_texture: Texture, a: float) -> void:
	var ref: Vector2 = spec["ref"]
	var k = r.size.x / ref.x
	var panel = PoolVector2Array()
	for p in spec["panel"]:
		panel.append(banner_point(p, ref, r))
	var shadow = PoolVector2Array()
	for p in spec["shadow"]:
		shadow.append(banner_point(p, ref, r))
	canvas.draw_colored_polygon(shadow, _alpha(PAL_SHADOW, a))
	canvas.draw_colored_polygon(panel, _alpha(spec["base"], a))
	if dot_texture:
		canvas.draw_texture_rect(dot_texture, r, false, _alpha(spec["dot"], spec["dot_alpha"] * a))
	var lw = max(2.0, spec["line_width"] * k)
	for line in spec["lines"]:
		canvas.draw_line(banner_point(line[0], ref, r), banner_point(line[1], ref, r), _alpha(spec["light"], a), lw, true)
	var outline = PoolVector2Array(panel)
	outline.append(panel[0])
	canvas.draw_polyline(outline, _alpha(PAL_INK, a), max(spec["outline_width"] * 0.5, spec["outline_width"] * k), true)

static func _alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)

#where a banner is at time t (seconds) of its timeline: in from the left
#(fast, slowing down) past its place, back to it (settle), held, out to the
#right (speeding up). timing: {in, settle, hold, out, overshoot (fraction
#of the view's width), peak_scale}. Returns {offset (from its place),
#scale, alpha}
static func banner_motion(t: float, timing: Dictionary, view_w: float, width: float, center_x: float) -> Dictionary:
	var in_t = timing["in"]
	var settle_t = timing["settle"]
	var hold_t = timing["hold"]
	var out_t = timing["out"]
	var start_x = -(view_w * center_x + width * 0.5 + 40)
	var over_x = view_w * timing["overshoot"]
	var end_x = view_w * (1.0 - center_x) + width * 0.5 + 40
	if t < in_t:
		var k = 1.0 - pow(1.0 - t / in_t, 3)
		return {"offset": Vector2(lerp(start_x, over_x, k), 0), "scale": lerp(1.0, timing["peak_scale"], k), "alpha": clamp(k * 1.6, 0.0, 1.0)}
	if t < in_t + settle_t:
		var k = (t - in_t) / settle_t
		k = k * k * (3 - 2 * k)
		return {"offset": Vector2(lerp(over_x, 0.0, k), 0), "scale": lerp(timing["peak_scale"], 1.0, k), "alpha": 1.0}
	if t < in_t + settle_t + hold_t:
		return {"offset": Vector2(), "scale": 1.0, "alpha": 1.0}
	var k = clamp((t - in_t - settle_t - hold_t) / out_t, 0.0, 1.0)
	return {"offset": Vector2(lerp(0.0, end_x, k * k * k), 0), "scale": 1.0, "alpha": 1.0 - k * k}
