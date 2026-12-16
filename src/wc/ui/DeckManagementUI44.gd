#
# UI 4-4: the deck list (DeckManagement.tscn) in the menu style
# (ui44_design_pack/mockups/09_deck_management.png)
#
# Same deck tiles, filters, search, new deck, MarvelCDB download, edit,
# clone, export, delete and reset: the buttons are moved to the bottom bar
# (same nodes, names and signals), the texts are translated.
#
extends Reference

const UI44 = preload("res://src/wc/ui/UI44.gd")
const Rules = preload("res://src/wc/content/DeckRules.gd")
const WARN_ICON = preload("res://assets/icons/cant_play.png")
#UI 4-4-1: deck tiles (mockup 09): 5 a row, each its own panel
const COLUMNS := 5
const GAP := 16
const TILE_W := 340

static func apply(dm) -> void:
	dm.theme = UI44.menu_theme()
	dm.add_stylebox_override("panel", UI44.flat(UI44.INK))
	dm.get_node("ColorRect").visible = false
	var frame = UI44.add_screen_frame(dm, "", "", "menu", true)
	dm.set_meta("ui44_frame", frame)
	var main = dm.get_node("MainMenu")
	main.margin_top = UI44.HEADER_H + 10
	main.margin_bottom = -UI44.FOOTER_H - 10
	main.margin_left = UI44.MARGIN
	main.margin_right = -UI44.MARGIN
	var outer = main.get_node("Outercontainer")
	outer.add_constant_override("separation", 12)
	#the big "My decks" title: in the top bar now
	outer.get_node("FiltersContainer/Filters/Title").visible = false
	outer.get_node("FiltersContainer/Filters").add_constant_override("separation", 14)
	var decks = outer.get_node("DecksContainer")
	for path in ["VBoxContainer/ColorRect2", "VBoxContainer/ColorRect3", "VBoxContainer/MarginContainer/ColorRect"]:
		var n = decks.get_node_or_null(path)
		if n:
			n.visible = false
	UI44.draw_panel_behind(decks.get_node("VBoxContainer"))
	var deck_margin = decks.get_node("VBoxContainer/MarginContainer")
	for side in ["left", "right", "top", "bottom"]:
		deck_margin.add_constant_override("margin_" + side, 14)
	#actions: the selected deck's title stays above the bottom bar, with
	#the MarvelCDB download
	var actions = outer.get_node("ActionsContainer")
	var dl = dm.get_node("%DownloadDeckNumber").get_parent().get_parent().get_parent()
	dl.add_stylebox_override("panel", UI44.panel_box(12))
	var footer_row = HBoxContainer.new()
	footer_row.name = "UI44FooterRow"
	footer_row.anchor_right = 1
	footer_row.anchor_bottom = 1
	footer_row.margin_left = UI44.MARGIN
	footer_row.margin_right = -UI44.MARGIN
	footer_row.add_constant_override("separation", 16)
	frame.footer.add_child(footer_row)
	var back: Button = dm.back_button
	UI44.reparent(back.get_parent(), footer_row)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_row.add_child(spacer)
	for b in [dm.edit_button, dm.clone_button, dm.export_button, dm.delete_button]:
		UI44.reparent(b, footer_row)
	#UI 4-4-1: "Reset all decks" is no deck action: it goes with the data
	#tools (MarvelCDB import box), away from the deck buttons. Same button,
	#same signal, same confirmation.
	var dl_row = dm.get_node("%DownloadDeckNumber").get_parent()
	var sep = VSeparator.new()
	sep.add_constant_override("separation", 24)
	dl_row.add_child(sep)
	UI44.reparent(dm.reset_all_button, dl_row)
	dm.reset_all_button.size_flags_horizontal = 0
	dm.reset_all_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dm.reset_all_button.rect_min_size = Vector2(200, 50)
	UI44.style_button(dm.reset_all_button, "danger", 20, 50)
	dm.get_node("%Decks").columns = COLUMNS
	dm.get_node("%Decks").add_constant_override("hseparation", GAP)
	dm.get_node("%Decks").add_constant_override("vseparation", GAP)
	for b in [back, dm.edit_button, dm.clone_button, dm.export_button, dm.delete_button]:
		b.size_flags_horizontal = 0
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.rect_min_size = Vector2(230, 60)
		var kind = "normal"
		if b == dm.edit_button:
			kind = "primary"
		elif b == dm.delete_button:
			kind = "danger"
		UI44.style_button(b, kind, 24, 60)
	back.rect_min_size.x = 270
	back.get_parent().size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI44.style_button(dm.download_button, "normal", 22, 50)
	dm.download_button.rect_min_size = Vector2(200, 50)
	update_texts(dm)

static func after_resize(dm) -> void:
	if !dm.has_meta("ui44_frame"):
		return
	dm.deck_scroll.rect_min_size = Vector2(1840 - 28, 1080 - UI44.HEADER_H - UI44.FOOTER_H - 20 - 70 - 190)

static func update_texts(dm) -> void:
	if !dm.has_meta("ui44_frame"):
		return
	var frame = dm.get_meta("ui44_frame")
	frame.title.text = UI44.t("UI44_MY_DECKS", "My decks")
	frame.crumb.text = UI44.t("BTN_DECK_EDITOR", "Deck editor")
	dm.back_button.text = "<  " + UI44.t("MENU_MAIN_MENU", "Main menu")
	dm.edit_button.text = UI44.t("UI44_EDIT", "Edit")
	dm.clone_button.text = UI44.t("UI44_CLONE", "Clone")
	dm.export_button.text = UI44.t("UI44_EXPORT", "Export")
	dm.delete_button.text = UI44.t("UI44_DELETE", "Delete")
	dm.reset_all_button.text = UI44.t("UI44_RESET_ALL_DECKS", "Reset all decks")
	dm.download_button.text = UI44.t("UI44_IMPORT_MARVELCDB", "MarvelCDB import")
	var dl_label = dm.get_node("%DownloadDeckNumber").get_parent().get_parent().get_node_or_null("DLLabel")
	if dl_label:
		dl_label.text = UI44.t("UI44_MARVELCDB_PROMPT", "MarvelCDB deck number (e.g. 103)")


#
# UI 4-4-1: one deck tile (DeckData) as a panel: the hero's picture, the
# hero's name (big), the deck's name, its status (cards, rules, lock).
# Selected: a gold border.
#
static func style_tile(tile) -> void:
	tile.add_constant_override("separation", 2)
	var drawer_style = UI44.tile_box(false)
	UI44.draw_panel_behind(tile, drawer_style)
	tile._ui44_drawer = tile.get_node("UI44PanelDrawer")
	tile.get_node("Panel/HorizontalHighlights").visible = false
	tile.get_node("Panel/VerticalHighlights").visible = false
	var name_label: Label = tile.deck_label
	name_label.autowrap = false
	name_label.clip_text = true
	name_label.align = Label.ALIGN_LEFT
	name_label.add_stylebox_override("normal", _pad(10, 6))
	name_label.add_font_override("font", UI44.heavy_font(26, UI44.IVORY))
	name_label.add_color_override("font_color", UI44.IVORY)
	var sub = Label.new()
	sub.name = "UI44DeckSub"
	sub.clip_text = true
	sub.add_stylebox_override("normal", _pad(10, 0))
	sub.add_font_override("font", UI44.body_font(19))
	sub.add_color_override("font_color", Color(UI44.IVORY.r, UI44.IVORY.g, UI44.IVORY.b, 0.72))
	tile.add_child(sub)
	tile.move_child(sub, name_label.get_index() + 1)
	if tile.deck_data:
		var hero_name = cfc.get_card_name_by_id(tile.hero_id) if tile.hero_id else ""
		var deck_name = tile.simplified_deck_name()
		name_label.text = hero_name if hero_name else deck_name
		sub.text = deck_name if hero_name else ""
	else:
		name_label.align = Label.ALIGN_CENTER
		sub.text = ""
	var status = tile.get_node_or_null("DeckStatus")
	#UI 4-4-3: a deck that can't be used (rule problem, hero locked): a
	#small warning icon on its picture, the reasons in its tooltip
	if status and tile.deck_data and tile.main_screen:
		var r = tile.main_screen._deck_result(tile.deck_data)
		var hero = Rules.hero_id_of(tile.deck_data)
		var locked = cfc.get_card_by_id(hero) and !cfc.progression.is_hero_usable(hero)
		if !r["rules_valid"] or locked:
			var warn = TextureRect.new()
			warn.name = "UI44DeckWarning"
			warn.texture = WARN_ICON
			warn.expand = true
			warn.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			warn.rect_min_size = Vector2(30, 30)
			warn.size_flags_horizontal = Control.SIZE_SHRINK_END
			warn.size_flags_vertical = 0
			#(no input: the tile's picture keeps every click; the reasons
			#are in the status line's tooltip)
			warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.get_node("Panel").add_child(warn)
	if status:
		status.align = Label.ALIGN_LEFT
		status.add_stylebox_override("normal", _pad(10, 0, 8))
		status.add_font_override("font", UI44.body_font(18))
	else:
		var gap = Control.new()
		gap.rect_min_size.y = 8
		tile.add_child(gap)

static func _pad(x: int, top: int, bottom := 0) -> StyleBoxEmpty:
	var box = StyleBoxEmpty.new()
	box.content_margin_left = x
	box.content_margin_right = x
	box.content_margin_top = top
	box.content_margin_bottom = bottom
	return box

static func set_tile_selected(tile, selected: bool) -> void:
	tile._ui44_drawer.style = UI44.tile_box(selected)
	tile.update()
