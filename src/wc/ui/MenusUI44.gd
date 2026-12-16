#
# UI 4-4: the smaller menu screens in the menu style: multiplayer (host /
# join), join a game, the network lobby, the developer tools window.
# Only their look: the background, the top bar with the screen's title,
# the menu theme (buttons, fields, lists), the old title label hidden. Same
# nodes, names and signals.
#
extends Reference

const UI44 = preload("res://src/wc/ui/UI44.gd")

#a full screen menu: theme, background, top bar; content: the node to put
#below the top bar (its margins), old_title: the scene's own title label
static func screen(root: Control, title: String, content: Control = null, old_title: Control = null, with_footer := false) -> Dictionary:
	root.theme = UI44.menu_theme()
	root.add_stylebox_override("panel", UI44.flat(UI44.INK))
	var frame = UI44.add_screen_frame(root, title, "", "menu", with_footer)
	if old_title:
		old_title.visible = false
	if content:
		if content is MarginContainer:
			content.add_constant_override("margin_top", UI44.HEADER_H + 20)
			content.add_constant_override("margin_left", UI44.MARGIN)
			content.add_constant_override("margin_right", UI44.MARGIN)
		var rect = content.get_node_or_null("ColorRect")
		if rect is ColorRect:
			rect.visible = false
	return frame

#the multiplayer menu (Host, Join...): the main menu's big buttons
static func multiplayer_menu(menu) -> void:
	var box = menu.get_node("CenterContainer/VBox")
	var frame = screen(menu, UI44.t("BTN_MULTIPLAYER", "Multiplayer"), null, box.get_node("Label"))
	box.add_constant_override("separation", 18)
	var note = box.get_node("Label2")
	note.text = UI44.t("UI44_MULTIPLAYER_NOTE", note.text)
	note.autowrap = true
	note.align = Label.ALIGN_CENTER
	note.rect_min_size.x = 900
	note.add_font_override("font", UI44.body_font(22))
	note.add_color_override("font_color", UI44.WARNING)
	var texts = {"Host": ["UI44_HOST", "Host"], "Join": ["UI44_JOIN", "Join"], "JoinTests": ["", "Tests (Join)"], "Cancel": ["MENU_MAIN_MENU", "Main menu"]}
	for b in box.get_node("VButtons").get_children():
		if b is Button:
			b.rect_min_size = Vector2(760, 84)
			UI44.style_button(b, "normal", 40, 84)
			if texts.has(b.name) and texts[b.name][0]:
				b.text = UI44.t(texts[b.name][0], texts[b.name][1])
	var folder = box.get_node_or_null("HBoxContainer/FolderLabel")
	if folder:
		folder.add_font_override("font", UI44.body_font(16))
		folder.add_color_override("font_color", UI44.MUTED)

#join a game: the room list, direct IP
static func join_menu(menu) -> void:
	var main = menu.get_node("MainMenu")
	screen(menu, UI44.t("UI44_JOIN_GAME", "Join game"), main, menu.get_node("MainMenu/VBox/Margin/Label"))
	var buttons = menu.get_node("MainMenu/VBox/Center/VButtons")
	buttons.add_constant_override("separation", 16)
	for n in UI44_all(buttons):
		if n is Button and !(n is CheckBox):
			var h = 60
			n.rect_min_size.y = max(n.rect_min_size.y, h)
			UI44.style_button(n, "normal", 26, h)
		elif n is Label:
			n.add_font_override("font", UI44.body_font(24))

#the network lobby
static func lobby(menu) -> void:
	var main = menu.get_node("MainMenu")
	screen(menu, UI44.t("UI44_LOBBY", "Lobby"), main, menu.get_node("MainMenu/HBox/VBox/Margin/Label"))
	for n in UI44_all(menu.get_node("MainMenu/HBox/VBox/Center/VButtons")):
		if n is Button:
			n.rect_min_size = Vector2(max(n.rect_min_size.x, 420), 72)
			UI44.style_button(n, "primary" if n.name == "Launch" else "normal", 32, 72)
	var status = menu.get_node_or_null("MainMenu/HBox/StatusLabel")
	if status:
		status.add_stylebox_override("normal", UI44.panel_box(16))

#the developer window: menu panel, header, skinned buttons
static func developer(menu) -> void:
	menu.theme = UI44.menu_theme()
	var panel = menu.get_node("CenterContainer/Panel")
	var box = UI44.panel_box(0)
	box.border_width_top = 4
	box.border_color = UI44.GOLD
	box.shadow_color = Color(0, 0, 0, 0.55)
	box.shadow_size = 22
	panel.add_stylebox_override("panel", box)
	var title = menu.get_node("CenterContainer/Panel/Margin/VBox/Title")
	title.add_font_override("font", UI44.title_font(36))
	title.add_color_override("font_color", UI44.GOLD)
	var close = menu.get_node("%Close")
	close.text = UI44.t("CONTENT_CLOSE", "Close")
	close.rect_min_size.y = 60
	UI44.style_button(close, "primary", 26, 60)

static func UI44_all(node: Node) -> Array:
	var out = [node]
	for c in node.get_children():
		out += UI44_all(c)
	return out
