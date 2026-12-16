#
# ContentUI: small UI pieces shared by the team selection, the deck editor,
# the deck test and the collection (UI 4-2-3 ~ 4-2-5). Functional look on the
# existing dark theme; the comic style comes later (UI 4-4).
#
# Static helpers here; the pieces in their own files:
#   LockBadge.gd  dark veil + padlock over a locked content picture (the
#                 picture stays visible), or a "DEV" tag for content the
#                 developer tools allow for now
#   CardZoom.gd   a card shown large over the screen (click / Esc closes)
#   CardThumb.gd  a card picture button (click: CardZoom)
#   InfoPopup.gd  a modal panel with a scrollable body (Esc / Close closes,
#                 the focus goes back where it was)
#
extends Reference

const Catalog = preload("res://src/wc/content/ContentCatalog.gd")
const UI44 = preload("res://src/wc/ui/UI44.gd")
#UI 4-4: the titles in the menu title font (NanumSquare Bold), the colors of
#the design tokens (src/wc/ui/UI44.gd, docs/DESIGN_SYSTEM.md)
const TITLE_FONT := "res://fonts/korean/NanumSquareB.ttf"
const BODY_FONT := "res://fonts/korean/NanumGothic-Regular.ttf"

const COLOR_LOCK := Color(0.02, 0.03, 0.08, 0.62)
const COLOR_GOLD := Color("ffd23f")
const COLOR_OK := Color("8dd5aa")
const COLOR_ERROR := Color("ff7b6e")
const COLOR_WARN := Color("ffd23f")
const COLOR_MUTED := Color("a9b9d0")
const COLOR_PANEL := Color("14243c")

static func t(text: String) -> String:
	return TranslationServer.translate(text)

static func label(text: String, size: int = 0, color = null, wrap: bool = false) -> Label:
	var l = Label.new()
	l.text = text
	if size:
		l.add_font_override("font", cfc.get_font(BODY_FONT, size))
	if color != null:
		l.add_color_override("font_color", color)
	if wrap:
		l.autowrap = true
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func title(text: String, size: int = 40) -> Label:
	var l = Label.new()
	l.text = text
	l.add_font_override("font", cfc.get_font(TITLE_FONT, size))
	return l

static func button(text: String, size: int = 22) -> Button:
	var b = Button.new()
	b.text = text
	b.rect_min_size = Vector2(0, size + 18)
	UI44.style_button(b, "normal", size, size + 18)
	b.add_font_override("font", cfc.get_font(BODY_FONT, size))
	return b

static func line_edit(placeholder: String, size: int = 20) -> LineEdit:
	var e = LineEdit.new()
	e.placeholder_text = placeholder
	e.clear_button_enabled = true
	e.add_font_override("font", cfc.get_font(BODY_FONT, size))
	e.rect_min_size = Vector2(240, size + 14)
	return e

static func option_button(items: Array, size: int = 20) -> OptionButton:
	var o = OptionButton.new()
	o.add_font_override("font", cfc.get_font(BODY_FONT, size))
	for i in items.size():
		o.add_item(str(items[i]), i)
	return o

static func panel_style(color: Color = COLOR_PANEL, border: Color = Color("526783")) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s

# "Locked", "Unlocked", "Temporarily allowed (developer)"...: one wording
# for the team selection and the collection
static func state_text(state: Dictionary) -> String:
	if state.get("type") == "card":
		if state["owned"]:
			return t("CONTENT_OWNED")
		if !state["ownership_enforced"]:
			return t("Not registered (ownership not enforced: usable)")
		if state["developer_temporary"]:
			return t("Not owned - temporarily allowed (developer)")
		return t("CONTENT_NOT_OWNED")
	if state["owned"]:
		return t("CONTENT_UNLOCKED")
	if state["reason"] == "network_game":
		return t("Available in network games")
	if state["developer_temporary"]:
		return t("Locked - temporarily allowed (developer)")
	return t("CONTENT_LOCKED")

static func state_color(state: Dictionary) -> Color:
	if state["owned"]:
		return COLOR_OK
	if state["developer_temporary"] or (state.get("type") == "card" and !state["ownership_enforced"]):
		return COLOR_WARN
	return COLOR_ERROR

static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

const LockBadge = preload("res://src/wc/content/LockBadge.gd")
const CardZoom = preload("res://src/wc/content/CardZoom.gd")
const CardThumb = preload("res://src/wc/content/CardThumb.gd")
const InfoPopup = preload("res://src/wc/content/InfoPopup.gd")

static func popup(owner: Node, title_text: String, size := Vector2(1400, 880)):
	var p = InfoPopup.new()
	p.setup(size)
	p.title_label.text = title_text
	owner.get_tree().current_scene.add_child(p)
	return p

# a clickable card picture (zoom on click)
static func card_thumb(card_id: String, size: Vector2, keep_texture: bool = true):
	var b = CardThumb.new()
	b.setup(card_id, size, keep_texture)
	return b

static func zoom(from: Node, card_id: String) -> void:
	CardZoom.open(from, card_id)
