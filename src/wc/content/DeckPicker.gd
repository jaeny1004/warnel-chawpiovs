#
# DeckPicker: the decks of one hero, with their details (team selection,
# "Deck details" of a hero slot). UI 4-2-3, docs/DECK_SYSTEM.md
#
# Left: this hero's decks (search by name, aspect filter), each with its
# card count and rule status. Right: the chosen deck: hero, aspects, built-in
# or own deck, counts by type and cost, rule check, ownership (shown only,
# not enforced), whether it can be used in a battle, its cards by type (a
# click shows the card large).
# "Use this deck": the slot takes it (same as the list of the slot).
# "Edit deck": the deck editor, back to the team selection afterwards.
# Close / Esc: nothing changes.
#
extends "res://src/wc/content/InfoPopup.gd"

signal deck_chosen(slot, deck_id)
signal edit_requested(slot, deck_id)

const Catalog = preload("res://src/wc/content/ContentCatalog.gd")
const UI = preload("res://src/wc/content/ContentUI.gd")
const Details = preload("res://src/wc/content/ContentDetails.gd")
const Rules = preload("res://src/wc/content/DeckRules.gd")

var hero_id := ""
var slot := 0
var decks := []          # deck dictionaries of the hero
var shown := []          # deck dictionaries in the list (filtered)
var current_id = 0       # deck of the slot now
var preview_id = 0       # deck shown on the right
var _results := {}       # deck id -> DeckRules result (computed once)

var deck_list := ItemList.new()
var search: LineEdit
var aspect_filter: OptionButton
var detail_box := VBoxContainer.new()
var detail_scroll := ScrollContainer.new()
var use_button: Button
var edit_button: Button
var empty_label: Label

func setup_picker(_lobby, _hero_id: String, _current_id, _slot: int):
	hero_id = _hero_id
	slot = _slot
	current_id = _current_id
	setup(Vector2(1600, 900))
	title_label.text = tr("Decks of") + " " + Catalog.hero_display_name(hero_id)
	decks = cfc.get_deck_data_for_hero(hero_id)
	for d in decks:
		_results[d["id"]] = Rules.validate(d)

	#replaces the scrolled body of InfoPopup with two columns
	scroll.visible = false
	var columns = HBoxContainer.new()
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	columns.add_constant_override("separation", 20)
	scroll.get_parent().add_child(columns)
	scroll.get_parent().move_child(columns, scroll.get_index() + 1)

	var left = VBoxContainer.new()
	left.rect_min_size.x = 520
	left.add_constant_override("separation", 8)
	columns.add_child(left)
	search = UI.line_edit(tr("Search decks"), 18)
	search.connect("text_changed", self, "_on_filter_changed")
	left.add_child(search)
	aspect_filter = OptionButton.new()
	aspect_filter.add_font_override("font", cfc.get_font(UI.BODY_FONT, 18))
	aspect_filter.add_item(tr("All aspects"))
	aspect_filter.set_item_metadata(0, "")
	var aspects = []
	for d in decks:
		for a in Rules.deck_aspects(d):
			if !(a in aspects):
				aspects.append(a)
	aspects.sort()
	for a in aspects:
		aspect_filter.add_item(tr(a.capitalize()))
		aspect_filter.set_item_metadata(aspect_filter.get_item_count() - 1, a)
	aspect_filter.connect("item_selected", self, "_on_filter_changed")
	left.add_child(aspect_filter)
	deck_list.size_flags_vertical = SIZE_EXPAND_FILL
	deck_list.add_font_override("font", cfc.get_font(UI.BODY_FONT, 18))
	deck_list.connect("item_selected", self, "_on_deck_selected")
	deck_list.connect("item_activated", self, "_on_deck_activated")
	left.add_child(deck_list)
	empty_label = UI.label(tr("No results."), 18, UI.COLOR_MUTED)
	empty_label.visible = false
	left.add_child(empty_label)

	detail_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	detail_scroll.scroll_horizontal_enabled = false
	columns.add_child(detail_scroll)
	detail_box.size_flags_horizontal = SIZE_EXPAND_FILL
	detail_box.add_constant_override("separation", 6)
	detail_scroll.add_child(detail_box)

	edit_button = add_footer_button(tr("Edit deck"), self, "_on_edit_pressed")
	use_button = add_footer_button(tr("Use this deck"), self, "_on_use_pressed")
	close_button.text = tr("Cancel")
	_fill_list()

func open(container_to_disable = null):
	.open(container_to_disable)
	deck_list.grab_focus()

func _on_filter_changed(_x = null):
	_fill_list()

func _fill_list():
	var query = Catalog.normalize(search.text)
	var aspect = aspect_filter.get_selected_metadata()
	deck_list.clear()
	shown = []
	for d in decks:
		if query and !(query in Catalog.normalize(d.get("name", ""))):
			continue
		if aspect and !(aspect in Rules.deck_aspects(d)):
			continue
		shown.append(d)
		var r = _results[d["id"]]
		var mark = "" if r["rules_valid"] else "  [" + tr("rule problem") + "]"
		var origin = tr("built-in") if Rules.deck_origin(d) == "built_in" else tr("own")
		var current = "> " if str(d["id"]) == str(current_id) else "   "
		deck_list.add_item(current + str(d.get("name", "")) + "  (" + str(r["stats"]["total"]) + ", " + origin + ")" + mark)
		if !r["rules_valid"]:
			deck_list.set_item_custom_fg_color(deck_list.get_item_count() - 1, UI.COLOR_ERROR)
	empty_label.visible = shown.empty()
	var index = -1
	for i in shown.size():
		if str(shown[i]["id"]) == str(preview_id if preview_id else current_id):
			index = i
	if index < 0 and shown:
		index = 0
	if index >= 0:
		deck_list.select(index)
		_show_deck(shown[index])
	else:
		_show_deck({})

func _on_deck_selected(index):
	if index >= 0 and index < shown.size():
		_show_deck(shown[index])

func _on_deck_activated(index):
	_on_deck_selected(index)
	_on_use_pressed()

func _show_deck(deck: Dictionary):
	UI.clear(detail_box)
	preview_id = deck.get("id", 0) if deck else 0
	use_button.disabled = !deck
	edit_button.disabled = !deck
	if !deck:
		return
	var result = _results[deck["id"]]
	Details.fill_deck_summary(detail_box, deck, result)
	if str(deck["id"]) == str(current_id):
		detail_box.add_child(UI.label(tr("This is the deck chosen now."), 18, UI.COLOR_GOLD))
	Details.fill_deck_cards(detail_box, deck)
	detail_scroll.scroll_vertical = 0

func _on_use_pressed():
	if !preview_id:
		return
	var id = preview_id
	close()
	emit_signal("deck_chosen", slot, id)

func _on_edit_pressed():
	if !preview_id:
		return
	var id = preview_id
	close()
	emit_signal("edit_requested", slot, id)
