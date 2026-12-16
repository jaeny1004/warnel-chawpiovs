#
# CollectionMenu: the collection (UI 4-2-5, docs/COLLECTION_SYSTEM.md).
#
# One screen, four tabs: Heroes, Villains, Cards, Challenges. A list on the
# left (search and filters), the details of the chosen entry on the right
# (the same views as the team selection: ContentDetails).
#
# Read only: everything comes from the progression queries (cfc.progression)
# and the card database each time the screen opens; nothing here changes the
# progress, unlocks anything or claims a reward. Counts are the real unlocks:
# what the developer tools allow for a while ("DEV") is never counted.
# Open to every player (main menu "Collection").
#
extends Panel

const MAIN_MENU := "res://src/wc/MainMenu.tscn"
const Catalog = preload("res://src/wc/content/ContentCatalog.gd")
const UI = preload("res://src/wc/content/ContentUI.gd")
const Details = preload("res://src/wc/content/ContentDetails.gd")
const LockBadge = preload("res://src/wc/content/LockBadge.gd")
const UI44 = preload("res://src/wc/ui/UI44.gd")

const TABS := ["heroes", "villains", "cards", "challenges"]
const TAB_NAMES := {"heroes": "CONTENT_TAB_HEROES", "villains": "CONTENT_TAB_VILLAINS", "cards": "CONTENT_TAB_CARDS", "challenges": "CONTENT_TAB_CHALLENGES"}
const LOCK_FILTERS := ["All", "CONTENT_UNLOCKED", "CONTENT_LOCKED"]
const OWNED_FILTERS := ["Owned and not owned", "CONTENT_OWNED", "CONTENT_NOT_OWNED"]
const KIND_FILTERS := ["Hero and aspect cards", "Hero cards", "Aspect and basic cards"]
const CHALLENGE_FILTERS := ["All", "CONTENT_IN_PROGRESS", "CONTENT_COMPLETED"]
const CARDS_PER_PAGE := 40
const DETAIL_WIDTH := 640
#UI 4-4-1: bigger card thumbnails (6 a row, the list scrolls)
const CARD_THUMB := Vector2(162, 226)

var current_tab := ""
var selected_id := ""
var card_page := 0

var summary_label: Label
var tab_buttons := {}
var filter_bar: HBoxContainer
var notice_label: Label
var list_scroll: ScrollContainer
var list_flow: HFlowContainer
var empty_label: Label
var page_bar: HBoxContainer
var page_label: Label
var prev_button: Button
var next_button: Button
var detail_scroll: ScrollContainer
var detail_box: VBoxContainer
var back_button: Button
var list_header: Control
var detail_header: Control

# filters (rebuilt with the tab)
var search: LineEdit
var lock_filter: OptionButton
var owned_filter: OptionButton
var kind_filter: OptionButton
var pack_filter: OptionButton
var challenge_filter: OptionButton

var _cards := []           # the cards of the current filters (cards tab)
var _shown_ids := []       # ids in the list now (tests)

func _ready():
	Catalog.set_progress_view(true)
	_build()
	_update_summary()
	show_tab("heroes")
	get_viewport().connect("size_changed", self, "_on_size_changed")
	_on_size_changed()

func _build():
	#UI 4-4 (ui44_design_pack/mockups/08_collection.png): background, top
	#bar (title, summary), tabs, the list and the details as panels, bottom
	#bar (back, pages). Same nodes and behaviour as before
	theme = UI44.menu_theme()
	add_stylebox_override("panel", UI44.flat(UI44.INK))
	var frame = UI44.add_screen_frame(self, tr("BTN_COLLECTION"), "", "menu", true)
	var margin = MarginContainer.new()
	margin.name = "Margin"
	margin.anchor_right = 1.0
	margin.anchor_bottom = 1.0
	margin.add_constant_override("margin_left", UI44.MARGIN)
	margin.add_constant_override("margin_right", UI44.MARGIN)
	margin.add_constant_override("margin_top", UI44.HEADER_H + 16)
	margin.add_constant_override("margin_bottom", UI44.FOOTER_H + 14)
	margin.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(margin)
	var root = VBoxContainer.new()
	root.add_constant_override("separation", 12)
	margin.add_child(root)

	summary_label = frame.crumb
	summary_label.name = "Summary"
	summary_label.add_font_override("font", UI44.body_font(22))

	var tabs = HBoxContainer.new()
	tabs.add_constant_override("separation", 18)
	root.add_child(tabs)
	var group = ButtonGroup.new()
	for tab in TABS:
		var b = Button.new()
		b.text = tr(TAB_NAMES[tab])
		b.name = "Tab_" + tab
		b.toggle_mode = true
		b.group = group
		b.rect_min_size = Vector2(220, 60)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		UI44.style_button(b, "gold_tab", 28, 60)
		b.connect("pressed", self, "show_tab", [tab])
		tabs.add_child(b)
		tab_buttons[tab] = b

	var columns = HBoxContainer.new()
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	columns.add_constant_override("separation", UI44.GAP)
	root.add_child(columns)
	var left = VBoxContainer.new()
	left.name = "ListPanel"
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.add_constant_override("separation", 10)
	columns.add_child(left)
	UI44.draw_panel_behind(left)
	list_header = UI44.panel_header("", 26)
	left.add_child(list_header)
	var left_inner = MarginContainer.new()
	left_inner.size_flags_vertical = SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		left_inner.add_constant_override("margin_" + side, UI44.PANEL_PADDING)
	left_inner.add_constant_override("margin_bottom", 12)
	left.add_child(left_inner)
	var left_box = VBoxContainer.new()
	left_box.add_constant_override("separation", 10)
	left_inner.add_child(left_box)
	filter_bar = HBoxContainer.new()
	filter_bar.add_constant_override("separation", 12)
	left_box.add_child(filter_bar)
	notice_label = UI.label("", 18, UI.COLOR_MUTED, true)
	notice_label.name = "Notice"
	left_box.add_child(notice_label)
	list_scroll = ScrollContainer.new()
	list_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	list_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	list_scroll.scroll_horizontal_enabled = false
	left_box.add_child(list_scroll)
	left_box.size_flags_vertical = SIZE_EXPAND_FILL
	list_flow = HFlowContainer.new()
	list_flow.name = "List"
	list_flow.size_flags_horizontal = SIZE_EXPAND_FILL
	list_flow.add_constant_override("hseparation", 12)
	list_flow.add_constant_override("vseparation", 12)
	list_scroll.add_child(list_flow)
	empty_label = UI.label("", 22, UI.COLOR_MUTED, true)
	empty_label.name = "Empty"
	left_box.add_child(empty_label)

	var right = VBoxContainer.new()
	right.name = "DetailPanel"
	right.rect_min_size.x = DETAIL_WIDTH
	right.add_constant_override("separation", 10)
	columns.add_child(right)
	UI44.draw_panel_behind(right)
	detail_header = UI44.panel_header("", 26)
	right.add_child(detail_header)
	var right_inner = MarginContainer.new()
	right_inner.size_flags_vertical = SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		right_inner.add_constant_override("margin_" + side, UI44.PANEL_PADDING)
	right_inner.add_constant_override("margin_bottom", 12)
	right.add_child(right_inner)
	detail_scroll = ScrollContainer.new()
	detail_scroll.scroll_horizontal_enabled = false
	right_inner.add_child(detail_scroll)
	detail_box = VBoxContainer.new()
	detail_box.name = "Details"
	detail_box.size_flags_horizontal = SIZE_EXPAND_FILL
	detail_box.add_constant_override("separation", 6)
	detail_scroll.add_child(detail_box)

	#bottom bar: back (left), pages (middle)
	var footer = HBoxContainer.new()
	footer.name = "UI44FooterRow"
	footer.anchor_right = 1
	footer.anchor_bottom = 1
	footer.margin_left = UI44.MARGIN
	footer.margin_right = -UI44.MARGIN
	frame.footer.add_child(footer)
	back_button = Button.new()
	back_button.text = "<  " + UI44.t("MENU_MAIN_MENU", "Main menu")
	back_button.name = "Back"
	back_button.rect_min_size = Vector2(280, 58)
	back_button.size_flags_vertical = SIZE_SHRINK_CENTER
	UI44.style_button(back_button, "normal", 24, 58)
	back_button.connect("pressed", self, "back")
	footer.add_child(back_button)
	var middle = CenterContainer.new()
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(middle)
	page_bar = HBoxContainer.new()
	page_bar.alignment = BoxContainer.ALIGN_CENTER
	page_bar.add_constant_override("separation", 20)
	middle.add_child(page_bar)
	prev_button = Button.new()
	prev_button.text = "<  " + UI44.t("UI44_PREVIOUS_PAGE", "Previous page")
	prev_button.rect_min_size = Vector2(250, 58)
	UI44.style_button(prev_button, "normal", 24, 58)
	prev_button.connect("pressed", self, "_on_page", [-1])
	page_bar.add_child(prev_button)
	page_label = UI.label("", 24)
	page_label.add_color_override("font_color", UI44.IVORY)
	page_bar.add_child(page_label)
	next_button = Button.new()
	next_button.text = UI44.t("UI44_NEXT_PAGE", "Next page") + "  >"
	next_button.rect_min_size = Vector2(250, 58)
	UI44.style_button(next_button, "primary", 24, 58)
	next_button.connect("pressed", self, "_on_page", [1])
	page_bar.add_child(next_button)
	var balance = Control.new()
	balance.rect_min_size.x = 280
	balance.mouse_filter = MOUSE_FILTER_IGNORE
	footer.add_child(balance)

func _on_size_changed():
	var w = get_viewport_rect().size.x
	detail_header.get_parent().rect_min_size.x = clamp(w * 0.36, 420, DETAIL_WIDTH)

# ------------------------------------------------------------- summary

func _update_summary():
	var P = cfc.progression
	var heroes = Catalog.all_heroes()
	var h = 0
	for id in heroes:
		if P.is_hero_unlocked(id):
			h += 1
	var scenarios = Catalog.all_scenarios()
	var s = 0
	for id in scenarios:
		if P.is_scenario_unlocked(id):
			s += 1
	var cards = Catalog.player_cards()
	var c = 0
	for id in cards:
		if P.is_card_owned(id):
			c += 1
	var ids = P.get_challenge_ids()
	var done = 0
	for id in ids:
		if P.get_challenge_progress(id).get("completed", false):
			done += 1
	var parts = [
		tr("Heroes: %d / %d") % [h, heroes.size()],
		tr("Villains: %d / %d") % [s, scenarios.size()],
		tr("Cards owned: %d / %d") % [c, cards.size()],
		tr("Challenges: %d / %d") % [done, ids.size()],
	]
	summary_label.text = "   ·   ".join(PoolStringArray(parts))

# ---------------------------------------------------------------- tabs

func show_tab(tab: String):
	current_tab = tab
	var list_titles = {"heroes": ["UI44_HERO_LIST", "Heroes"], "villains": ["UI44_VILLAIN_LIST", "Villains"],
			"cards": ["UI44_CARD_LIST", "Cards"], "challenges": ["UI44_CHALLENGE_LIST", "Challenges"]}
	list_header.get_node("Title").text = UI44.t(list_titles[tab][0], list_titles[tab][1])
	detail_header.get_node("Title").text = UI44.t("UI44_DETAILS", "Details")
	selected_id = ""
	card_page = 0
	tab_buttons[tab].pressed = true
	UI.clear(filter_bar)
	search = null
	lock_filter = null
	owned_filter = null
	kind_filter = null
	pack_filter = null
	challenge_filter = null
	notice_label.text = ""
	match tab:
		"heroes", "villains":
			search = _search_box(tr("Search heroes") if tab == "heroes" else tr("Search villains"))
			lock_filter = _filter(LOCK_FILTERS)
		"cards":
			search = _search_box(tr("Search cards (name or text)"))
			kind_filter = _filter(KIND_FILTERS)
			owned_filter = _filter(OWNED_FILTERS)
			pack_filter = OptionButton.new()
			pack_filter.add_font_override("font", cfc.get_font(UI.BODY_FONT, 20))
			pack_filter.add_item(tr("All packs"))
			var packs = {}
			for id in Catalog.player_cards():
				for p in Catalog.card_packs(id):
					packs[p] = true
			var names = packs.keys()
			names.sort()
			for n in names:
				pack_filter.add_item(n)
			pack_filter.connect("item_selected", self, "_on_filter_changed")
			filter_bar.add_child(pack_filter)
			if !Catalog.ownership_enforced():
				notice_label.text = tr("Card unlocks and ownership limits are not applied yet.")
		"challenges":
			challenge_filter = _filter(CHALLENGE_FILTERS)
	refresh_list()

func _search_box(placeholder) -> LineEdit:
	var l = UI.line_edit(placeholder, 20)
	l.name = "Search"
	l.rect_min_size.x = 420
	l.connect("text_changed", self, "_on_filter_changed")
	filter_bar.add_child(l)
	return l

func _filter(items: Array) -> OptionButton:
	var o = OptionButton.new()
	o.add_font_override("font", cfc.get_font(UI.BODY_FONT, 20))
	for i in items.size():
		o.add_item(tr(items[i]), i)
	o.connect("item_selected", self, "_on_filter_changed")
	filter_bar.add_child(o)
	return o

func _on_filter_changed(_x = null):
	card_page = 0
	refresh_list()

func _on_page(direction):
	card_page += direction
	refresh_list()
	list_scroll.scroll_vertical = 0

func _query() -> String:
	return Catalog.normalize(search.text) if search else ""

func refresh_list():
	UI.clear(list_flow)
	_shown_ids = []
	page_bar.visible = false
	empty_label.text = ""
	match current_tab:
		"heroes":
			_fill_content("hero", Catalog.all_heroes())
		"villains":
			_fill_content("scenario", Catalog.all_scenarios())
		"cards":
			_fill_cards()
		"challenges":
			_fill_challenges()
	if _shown_ids.empty() and !empty_label.text:
		empty_label.text = tr("No results.")
	empty_label.visible = empty_label.text != ""
	if selected_id and selected_id in _shown_ids:
		_show_details(selected_id)
	elif _shown_ids:
		_show_details(_shown_ids[0])
	else:
		UI.clear(detail_box)

# heroes / villains: picture, name, lock / DEV badge
func _fill_content(type: String, ids: Array):
	var q = _query()
	var wanted = lock_filter.get_selected_id() if lock_filter else 0
	for id in ids:
		if q:
			var ok = Catalog.hero_matches(id, q) if type == "hero" else Catalog.scenario_matches(id, q)
			if !ok:
				continue
		var state = Catalog.content_state(type, id)
		if wanted == 1 and !state["owned"]:
			continue
		if wanted == 2 and state["owned"]:
			continue
		var picture = id if type == "hero" else Catalog.scenario_villain_id(id)
		var caption = Catalog.hero_name(id) if type == "hero" else Catalog.scenario_name(id)
		var full = Catalog.hero_display_name(id) if type == "hero" else caption
		list_flow.add_child(_tile(id, picture, caption, Vector2(150, 210), !state["owned"], state["developer_temporary"], full))
		_shown_ids.append(id)

func _fill_cards():
	var q = _query()
	var kind = kind_filter.get_selected_id()
	var owned = owned_filter.get_selected_id()
	var pack = pack_filter.get_item_text(pack_filter.get_selected()) if pack_filter.get_selected() > 0 else ""
	_cards = []
	for id in Catalog.player_cards():
		if kind:
			var hero_card = Catalog.card_hero_id(id) != ""
			if hero_card != (kind == 1):
				continue
		if owned and cfc.progression.is_card_owned(id) != (owned == 1):
			continue
		if pack and !(pack in Catalog.card_packs(id)):
			continue
		if q and !Catalog.card_matches(id, q):
			continue
		_cards.append(id)
	var pages = max(1, int(ceil(float(_cards.size()) / CARDS_PER_PAGE)))
	card_page = int(clamp(card_page, 0, pages - 1))
	for i in range(card_page * CARDS_PER_PAGE, min(_cards.size(), (card_page + 1) * CARDS_PER_PAGE)):
		var id = _cards[i]
		var state = Catalog.content_state("card", id)
		var card_name = str(WCUtils.get_translated_property(id, "Name"))
		list_flow.add_child(_tile(id, id, "", CARD_THUMB, false, state["developer_temporary"], card_name))
		_shown_ids.append(id)
	page_bar.visible = pages > 1
	page_label.text = tr("Page %d / %d (%d cards)") % [card_page + 1, pages, _cards.size()]
	prev_button.disabled = card_page == 0
	next_button.disabled = card_page >= pages - 1

func _fill_challenges():
	var P = cfc.progression
	var ids = P.get_challenge_ids()
	if ids.empty():
		empty_label.text = tr("No challenges have been registered yet.")
		return
	var wanted = challenge_filter.get_selected_id()
	for id in ids:
		var progress = P.get_challenge_progress(id)
		var done = progress.get("completed", false)
		if wanted == 1 and done:
			continue
		if wanted == 2 and !done:
			continue
		var b = UI.button("", 20)
		b.name = "Challenge_" + id
		b.rect_min_size = Vector2(max(560, list_scroll.rect_size.x - 24), 64)
		b.clip_text = true
		b.align = Button.ALIGN_LEFT
		b.text = ("● " if done else "○ ") + Details.challenge_title(progress) + "   -   " + challenge_status(progress)
		if done:
			b.add_color_override("font_color", UI.COLOR_OK)
		b.connect("pressed", self, "_show_details", [id])
		b.connect("focus_entered", self, "_show_details", [id])
		list_flow.add_child(b)
		_shown_ids.append(id)

# "Completed", "3 / 10", "1 / 2 parts", "Checked when a battle ends."
static func challenge_status(progress: Dictionary) -> String:
	if progress.get("completed", false):
		return TranslationServer.translate("CONTENT_COMPLETED")
	if !progress.get("enabled", true):
		return TranslationServer.translate("CONTENT_DISABLED")
	var p = progress.get("progress", {})
	#a condition of one battle: no progress between battles (none shown)
	if progress.get("needs_battle", false):
		return TranslationServer.translate("Checked when a battle ends.")
	if p.has("parts"):
		return TranslationServer.translate("%d / %d parts") % [int(p.get("current", 0)), int(p.get("target", 0))]
	if p.get("scope", "") == "cumulative":
		return "%d / %d" % [int(p.get("current", 0)), int(p.get("target", 0))]
	return TranslationServer.translate("Checked when a battle ends.")

func _tile(id: String, picture_id: String, caption: String, size: Vector2, locked: bool, dev: bool, tooltip: String = "") -> Button:
	var b = Button.new()
	b.name = "Tile_" + id
	b.rect_min_size = size + Vector2(0, 36 if caption else 0)
	b.hint_tooltip = tooltip if tooltip else caption
	b.add_stylebox_override("normal", UI.panel_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0)))
	b.add_stylebox_override("hover", UI.panel_style(Color(1, 1, 1, 0.06), UI.COLOR_GOLD))
	b.add_stylebox_override("focus", UI.panel_style(Color(1, 1, 1, 0.06), UI.COLOR_GOLD))
	b.add_stylebox_override("pressed", UI.panel_style(Color(1, 1, 1, 0.1), UI.COLOR_GOLD))
	var pic = TextureRect.new()
	pic.expand = true
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.rect_position = Vector2.ZERO
	pic.rect_size = size
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	pic.texture = Catalog.card_texture(picture_id, current_tab != "cards")
	b.add_child(pic)
	if !pic.texture:
		var l = UI.label(tooltip if tooltip else caption, 16, null, true)
		l.rect_position = Vector2(6, 6)
		l.rect_size = size - Vector2(12, 12)
		l.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(l)
	var badge = LockBadge.new()
	badge.anchor_right = 0
	badge.anchor_bottom = 0
	badge.rect_size = size
	b.add_child(badge)
	badge.set_state(locked, dev, false)
	if caption:
		var l = UI.label(caption, 16, UI.COLOR_MUTED if locked else null)
		l.align = Label.ALIGN_CENTER
		l.clip_text = true
		l.rect_position = Vector2(0, size.y + 4)
		l.rect_size = Vector2(size.x, 28)
		l.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(l)
	b.connect("pressed", self, "_show_details", [id])
	b.connect("focus_entered", self, "_show_details", [id])
	return b

func _show_details(id: String):
	if selected_id == id and detail_box.get_child_count():
		return
	selected_id = id
	match current_tab:
		"heroes":
			Details.fill_hero(detail_box, id)
		"villains":
			Details.fill_scenario(detail_box, id)
		"cards":
			Details.fill_card(detail_box, id)
		"challenges":
			UI.clear(detail_box)
			Details.fill_challenge(detail_box, cfc.progression.get_challenge_progress(id))
			detail_box.add_child(UI.label(tr("Rewards are given automatically when the challenge is completed."), 16, UI.COLOR_MUTED, true))
	detail_scroll.scroll_vertical = 0

func _exit_tree():
	Catalog.set_progress_view(false)

func _input(event):
	if gamepadHandler.is_ui_cancel_pressed(event):
		#a card shown large closes first (CardZoom)
		var zoom = get_tree().current_scene.get_node_or_null("CardZoom")
		if zoom and zoom.visible:
			return
		get_tree().set_input_as_handled()
		back()

func back():
	get_tree().change_scene(MAIN_MENU)
