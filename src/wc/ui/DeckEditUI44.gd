#
# UI 4-4: the deck editor (DeckEdit.tscn) in the menu style
# (ui44_design_pack/mockups/04_deck_editor.png)
#
# - left: the available cards (the existing collection pages, search and
#   filters), 6 columns x 3 rows, the "in deck" badges as before
# - right: "My deck": the hero card, the deck name, aspect / average cost,
#   the rules status, the cost distribution, then the cards by type in
#   rows that open and close (quantity - / + per card)
# - bottom bar: back to the deck list, deck info, save (Done)
#
# The deck itself is still edited by DeckEdit.gd: + and - call its
# can_add_card / card_quantity_changed with the deck's card (the same as
# the quantity editor of a deck card), so the deckbuilding rules, the
# unsaved changes check and the save are unchanged. The deck rows with the
# card pictures (DeckRows) are kept, hidden, as the editor's model.
#
extends Reference

const UI44 = preload("res://src/wc/ui/UI44.gd")
const ContentUI = preload("res://src/wc/content/ContentUI.gd")
const Rules = preload("res://src/wc/content/DeckRules.gd")

const LEFT_W := 1010
const CARD_SCALE := 0.72
const ROWS := 3
const COLUMNS := 6
const TYPE_KEYS := {
	"ally": "Ally", "event": "Event", "upgrade": "Upgrade", "support": "Support",
	"resource": "Resource", "player_side_scheme": "Player Side Scheme",
}

static func apply(de) -> void:
	de.theme = UI44.menu_theme()
	de.add_stylebox_override("panel", UI44.flat(UI44.INK))
	de.get_node("ColorRect").visible = false
	var frame = UI44.add_screen_frame(de, UI44.t("BTN_DECK_EDITOR", "Deck editor"), "", "menu", true)
	de.set_meta("ui44_frame", frame)
	var main = de.get_node("%MainMenu")
	main.margin_top = UI44.HEADER_H + 10
	main.margin_bottom = -UI44.FOOTER_H - 10
	main.margin_left = UI44.MARGIN
	main.margin_right = -UI44.MARGIN
	var outer = main.get_node("Outercontainer")
	var top = outer.get_node("TopSection")
	var bottom = outer.get_node("BottomSection")
	#left / right
	var body = HBoxContainer.new()
	body.name = "UI44Body"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_constant_override("separation", UI44.GAP)
	outer.add_child(body)
	outer.move_child(body, 0)
	UI44.reparent(top, body)
	top.rect_min_size.x = LEFT_W
	top.size_flags_horizontal = 0
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.get_node("TextureRect").visible = false
	var top_margin = top.get_node("MarginContainer")
	top_margin.add_constant_override("margin_left", UI44.PANEL_PADDING)
	top_margin.add_constant_override("margin_right", UI44.PANEL_PADDING)
	top_margin.add_constant_override("margin_top", 0)
	top_margin.add_constant_override("margin_bottom", 10)
	var top_box = top_margin.get_node("TopSectionContainer")
	top_box.add_constant_override("separation", 10)
	UI44.draw_panel_behind(top)
	#left panel header, search line above the filters
	var left_header = UI44.panel_header(UI44.t("UI44_AVAILABLE_CARDS", "Available cards"), 26)
	left_header.name = "UI44CardsHeader"
	top_box.add_child(left_header)
	top_box.move_child(left_header, 0)
	var filters = de.get_node("%CostFilter").get_parent().get_parent()
	var search_row = de.get_node("%Search").get_parent()
	UI44.reparent(search_row, top_box, 2)
	de.get_node("%Search").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filters.add_constant_override("separation", 10)
	#UI 4-4-1: search and filters readable (same controls, same items)
	_readable_controls(filters)
	_readable_controls(search_row)
	de.get_node("%Search").placeholder_text = TranslationServer.translate("Search cards (name or text)")
	de.get_node("%SearchButton").text = UI44.t("UI44_SEARCH", "Search")
	de.get_node("%CostFilter").get_parent().add_constant_override("separation", 8)
	UI44.style_button(de.get_node("%SearchButton"), "normal", 22, 44)
	de.get_node("%SearchButton").rect_min_size = Vector2(120, 44)
	for arrow in [de.collection_left_button, de.collection_right_button]:
		arrow.rect_min_size = Vector2(44, 120)
		arrow.add_font_override("font", UI44.title_font(28))
	#the collection: 6 x 3
	de.collection_grid.columns = COLUMNS
	de.COLLECTION_CARD_SCALE = CARD_SCALE
	de.COLLECTION_ROWS = ROWS
	#right panel
	var right = VBoxContainer.new()
	right.name = "UI44DeckPanel"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_constant_override("separation", 12)
	body.add_child(right)
	UI44.draw_panel_behind(right)
	var header = UI44.panel_header("", 26)
	header.name = "UI44DeckHeader"
	right.add_child(header)
	var inner = MarginContainer.new()
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		inner.add_constant_override("margin_" + side, UI44.PANEL_PADDING)
	inner.add_constant_override("margin_bottom", 14)
	right.add_child(inner)
	var col = VBoxContainer.new()
	col.name = "UI44DeckColumn"
	col.add_constant_override("separation", 12)
	inner.add_child(col)
	var hero_row = HBoxContainer.new()
	hero_row.name = "HeroRow"
	hero_row.add_constant_override("separation", 18)
	col.add_child(hero_row)
	var hero_id = str(gameData.editor_deck_data.get("hero_code", "")) if gameData.editor_deck_data else ""
	if hero_id:
		var thumb = ContentUI.card_thumb(hero_id, Vector2(100, 140))
		thumb.name = "HeroThumb"
		hero_row.add_child(thumb)
	var hero_info = VBoxContainer.new()
	hero_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_info.add_constant_override("separation", 6)
	hero_row.add_child(hero_info)
	var name_edit: LineEdit = de.deck_name
	UI44.reparent(name_edit, hero_info)
	name_edit.expand_to_text_length = false
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.add_font_override("font", UI44.title_font(26))
	var info = Label.new()
	info.name = "DeckInfoLine"
	info.add_font_override("font", UI44.body_font(20))
	info.add_color_override("font_color", UI44.GOLD)
	hero_info.add_child(info)
	var status = Label.new()
	status.name = "RulesLine"
	status.autowrap = true
	status.add_font_override("font", UI44.body_font(20))
	hero_info.add_child(status)
	var show_hero = de.get_node("%ShowHeroCards")
	UI44.reparent(show_hero, hero_info)
	show_hero.add_font_override("font", UI44.body_font(18))
	#cost distribution
	var costs = HBoxContainer.new()
	costs.name = "CostRow"
	costs.add_constant_override("separation", 14)
	var cost_label = Label.new()
	cost_label.name = "CostLabel"
	cost_label.add_font_override("font", UI44.title_font(20))
	cost_label.add_color_override("font_color", UI44.MUTED)
	costs.add_child(cost_label)
	var bars = load("res://src/wc/ui/CostBars44.gd").new()
	bars.name = "CostBars"
	bars.rect_min_size = Vector2(420, 64)
	costs.add_child(bars)
	col.add_child(costs)
	#types
	var scroll = ScrollContainer.new()
	scroll.name = "TypeScroll"
	scroll.scroll_horizontal_enabled = false
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var types = VBoxContainer.new()
	types.name = "Types"
	types.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	types.add_constant_override("separation", 8)
	scroll.add_child(types)
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	#the deck rows with the pictures: kept, hidden (the editor's model)
	bottom.visible = false
	bottom.size_flags_vertical = 0
	#bottom bar
	var footer_row = HBoxContainer.new()
	footer_row.name = "UI44FooterRow"
	footer_row.anchor_right = 1
	footer_row.anchor_bottom = 1
	footer_row.margin_left = UI44.MARGIN
	footer_row.margin_right = -UI44.MARGIN
	frame.footer.add_child(footer_row)
	var back: Button = de.back_button
	var done: Button = de.done_button
	UI44.reparent(back, footer_row)
	var mid = CenterContainer.new()
	mid.name = "Middle"
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_row.add_child(mid)
	UI44.reparent(done, footer_row)
	back.rect_min_size = Vector2(280, 58)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.size_flags_horizontal = 0
	UI44.style_button(back, "normal", 24, 58)
	done.rect_min_size = Vector2(320, 66)
	done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	done.size_flags_horizontal = 0
	UI44.style_button(done, "primary", 28, 66)
	update_texts(de)

#the deck info button (made by DeckEdit._add_content_tools) to the middle of
#the bottom bar
static func place_tools(de) -> void:
	if !de.has_meta("ui44_frame") or !de.deck_info_button:
		return
	var tools = de.deck_info_button.get_parent()
	var mid = de.get_meta("ui44_frame").footer.find_node("Middle", true, false)
	if mid and tools.get_parent() != mid:
		UI44.reparent(tools, mid)
	de.deck_info_button.rect_min_size = Vector2(300, 58)
	UI44.style_button(de.deck_info_button, "normal", 24, 58)

static func update_texts(de) -> void:
	if !de.has_meta("ui44_frame"):
		return
	de.back_button.text = "<  " + UI44.t("UI44_DECK_LIST", "Deck list")
	de.done_button.text = UI44.t("UI44_SAVE_DECK", "Save deck")
	var header = de.find_node("UI44CardsHeader", true, false)
	if header:
		header.get_node("Title").text = UI44.t("UI44_AVAILABLE_CARDS", "Available cards")
	var frame = de.get_meta("ui44_frame")
	frame.title.text = UI44.t("BTN_DECK_EDITOR", "Deck editor")
	var hero_id = str(de.deck_data.get("hero_code", "")) if de.deck_data else ""
	var hero = WCUtils.get_translated_property(hero_id, "Name") if hero_id else ""
	frame.crumb.text = str(hero) + "  /  " + str(de.deck_name.text)
	de.get_node("%ShowHeroCards").text = UI44.t("UI44_SHOW_HERO_CARDS", "Show hero cards")

#after DeckEdit.resize(): the collection fits the left panel
static func after_resize(de) -> void:
	if !de.has_meta("ui44_frame"):
		return
	de.collection_grid.rect_min_size = Vector2(COLUMNS * CFConst.CARD_SIZE.x * CARD_SCALE + 20,
			ROWS * CFConst.CARD_SIZE.y * CARD_SCALE + 20)

#the right panel, from the deck (DeckEdit.reorganize_deck calls it)
static func refresh(de) -> void:
	if !de.has_meta("ui44_frame") or !de.deck_data:
		return
	var panel = de.find_node("UI44DeckPanel", true, false)
	if !panel:
		return
	update_texts(de)
	var slots = de.deck_data.get("slots", {})
	var hero_id = str(de.deck_data.get("hero_code", ""))
	var by_type = {}
	var cost_counts = [0, 0, 0, 0, 0, 0]
	var total = 0
	var total_cost = 0
	var counted_for_cost = 0
	for card_id in slots:
		var card = cfc.get_card_by_id(card_id)
		if !card:
			continue
		var type = str(card.get("type_code", ""))
		if type in ["hero", "alter_ego"]:
			continue
		var n = int(slots[card_id])
		var hero_card = _is_hero_card(card)
		if hero_card and !de.show_hero_cards:
			total += n
			continue
		if !by_type.has(type):
			by_type[type] = []
		by_type[type].append(card_id)
		total += n
		var cost = card.get("cost", null)
		if typeof(cost) in [TYPE_INT, TYPE_REAL] and !(type == "resource" and int(cost) == 0):
			cost_counts[min(int(cost), 5)] += n
			total_cost += int(cost) * n
			counted_for_cost += n
	#header and hero line
	panel.get_node("UI44DeckHeader/Title").text = UI44.t("UI44_MY_DECK", "My deck") + "  ·  %d / %d" % [total, Rules.MAX_CARDS]
	var info = panel.find_node("DeckInfoLine", true, false)
	var aspects = []
	for a in de._deck_aspects:
		if a and a != "basic" and a != "hero":
			aspects.append(TranslationServer.translate(str(a).capitalize()))
	var avg = stepify(float(total_cost) / float(counted_for_cost), 0.1) if counted_for_cost else 0.0
	info.text = (", ".join(PoolStringArray(aspects)) + "  ·  " if aspects else "") + UI44.t("UI44_AVERAGE_COST", "Average cost %s") % str(avg)
	var status = panel.find_node("RulesLine", true, false)
	var v = de.last_validation if de.last_validation else Rules.validate(de.deck_data)
	var problems = v.get("data_errors", []).size() + v.get("errors", []).size()
	if problems:
		status.text = UI44.t("UI44_DECK_RULES_PROBLEMS", "Deck rules: %d problem(s)") % problems
		status.add_color_override("font_color", ContentUI.COLOR_ERROR)
	elif v.get("warnings", []):
		status.text = UI44.t("UI44_DECK_RULES_WARNINGS", "Deck rules: %d warning(s)") % v["warnings"].size()
		status.add_color_override("font_color", UI44.WARNING)
	else:
		#UI 4-4-3: nothing shown for a deck without problems
		status.text = ""
	panel.find_node("CostLabel", true, false).text = UI44.t("UI44_COST_CURVE", "Cost")
	var bars = panel.find_node("CostBars", true, false)
	bars.counts = cost_counts
	bars.update()
	#types
	var types = panel.find_node("Types", true, false)
	var order = HeroDeckData.ORDERED_PLAYER_TYPES.duplicate()
	for type in by_type:
		if !(type in order):
			order.append(type)
	var open = de.get_meta("ui44_open_types") if de.has_meta("ui44_open_types") else {}
	for c in types.get_children():
		types.remove_child(c)
		c.queue_free()
	for type in order:
		if type in ["hero", "alter_ego"]:
			continue
		var ids = by_type.get(type, [])
		var n = 0
		for id in ids:
			n += int(slots[id])
		var row = Button.new()
		row.name = "Type_" + type
		row.toggle_mode = true
		row.pressed = open.get(type, false)
		row.align = Button.ALIGN_LEFT
		row.rect_min_size = Vector2(0, 54)
		row.text = "  " + TranslationServer.translate(TYPE_KEYS.get(type, type.capitalize()))
		row.add_stylebox_override("normal", UI44.flat(UI44.SURFACE, UI44.LINE, 1, Vector2(16, 6)))
		row.add_stylebox_override("hover", UI44.flat(UI44.SURFACE.lightened(0.08), UI44.GOLD, 1, Vector2(16, 6)))
		row.add_stylebox_override("pressed", UI44.flat(UI44.SURFACE.lightened(0.04), UI44.GOLD, 1, Vector2(16, 6)))
		row.add_stylebox_override("focus", UI44.flat(Color(0, 0, 0, 0), UI44.GOLD, 1))
		row.add_font_override("font", UI44.title_font(24))
		row.add_color_override("font_color", UI44.IVORY)
		row.add_color_override("font_color_pressed", UI44.IVORY)
		row.add_color_override("font_color_hover", UI44.IVORY)
		var count = Label.new()
		count.text = str(n) + ("   ˄" if row.pressed else "   ˅")
		count.align = Label.ALIGN_RIGHT
		count.valign = Label.VALIGN_CENTER
		count.anchor_left = 1
		count.anchor_right = 1
		count.anchor_bottom = 1
		count.margin_left = -160
		count.margin_right = -18
		count.add_font_override("font", UI44.title_font(24))
		count.add_color_override("font_color", UI44.GOLD)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(count)
		row.connect("toggled", de, "ui44_type_toggled", [type])
		types.add_child(row)
		if !row.pressed:
			continue
		ids.sort_custom(_CostSort, "by_cost")
		for id in ids:
			types.add_child(_card_line(de, id, int(slots[id])))

static func _is_hero_card(card) -> bool:
	return card.get("faction_code") == "hero" or card.get("card_set_type_name_code") == "hero"

class _CostSort:
	static func by_cost(a, b) -> bool:
		var ca = cfc.get_card_by_id(a).get("cost", 0)
		var cb = cfc.get_card_by_id(b).get("cost", 0)
		ca = int(ca) if typeof(ca) in [TYPE_INT, TYPE_REAL] else -1
		cb = int(cb) if typeof(cb) in [TYPE_INT, TYPE_REAL] else -1
		if ca == cb:
			return str(a) < str(b)
		return ca < cb

#"2x  Black Cat   [2]   -  +"
static func _card_line(de, card_id: String, n: int) -> Control:
	var line = HBoxContainer.new()
	line.name = "Card_" + card_id
	line.add_constant_override("separation", 8)
	var name = Button.new()
	name.flat = true
	name.align = Button.ALIGN_LEFT
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	var card = cfc.get_card_by_id(card_id)
	var cost = card.get("cost", null)
	name.text = "   %dx  %s%s" % [n, str(WCUtils.get_translated_property(card_id, "Name")),
			("   [%s]" % str(cost)) if typeof(cost) in [TYPE_INT, TYPE_REAL] else ""]
	name.add_font_override("font", UI44.body_font(20))
	name.add_color_override("font_color", UI44.IVORY)
	name.connect("pressed", de, "ui44_zoom_card", [card_id])
	line.add_child(name)
	var deck_card = find_deck_card(de, card_id)
	var minus_ok = deck_card != null
	var plus_ok = deck_card != null and de.can_add_card(deck_card)
	if de.rules_enforced and deck_card:
		var hero_set = str(cfc.get_card_by_id(de.deck_data["hero_code"]).get("card_set_code", "")).to_lower()
		if str(card.get("card_set_code", "")).to_lower() == hero_set:
			minus_ok = false
			plus_ok = false
	for symbol in ["-", "+"]:
		var b = Button.new()
		b.name = "Minus" if symbol == "-" else "Plus"
		b.text = symbol
		b.rect_min_size = Vector2(44, 40)
		b.disabled = !(minus_ok if symbol == "-" else plus_ok)
		UI44.style_button(b, "normal", 22, 40)
		b.connect("pressed", de, "ui44_change_quantity", [card_id, -1 if symbol == "-" else 1])
		line.add_child(b)
	return line

static func find_deck_card(de, card_id: String):
	for container in de.deck_container.get_children():
		for c in container.get_children():
			if "canonical_id" in c and c.canonical_id == card_id:
				return c
	return null


#UI 4-4-1: the search line and the filter lists in a readable size
static func _readable_controls(node: Node) -> void:
	for c in node.get_children():
		if c is OptionButton or c is LineEdit:
			c.add_font_override("font", UI44.body_font(21))
			c.rect_min_size.y = max(c.rect_min_size.y, 46)
		elif c is CheckButton or c is CheckBox or c is Label:
			c.add_font_override("font", UI44.body_font(20))
		elif c is Container:
			_readable_controls(c)
