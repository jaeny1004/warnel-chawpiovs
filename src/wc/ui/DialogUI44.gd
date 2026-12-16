#
# UI 4-4: the card selection windows of the battle (SelectionWindow: pay
# resources, choose a defender, targets, mulligan, discard...)
# (ui44_design_pack/mockups/07_payment_dialog.png)
#
# - a header with a short title (Pay resources, Choose a defender...,
#   else the card's name)
# - the instruction, translated, under it, with the count chosen so far
#   ("2 / 3", the same count as the OK button's check: get_count /
#   get_selection_count, so a resource giving 2 counts 2)
# - OK in gold, Cancel in the normal skin
#
# Display only: the window's own title (window_title: the game recorder,
# the tests) stays as it is; the cards keep their order (the hand's).
#
extends Reference

const UI44 = preload("res://src/wc/ui/UI44.gd")

#display scale of the selection windows (UI 4-4-1)
const SCALE := 1.32

#a size on screen -> the size to give inside the scaled window
static func _px(on_screen: float) -> int:
	return int(round(on_screen / SCALE))

const COUNTED_TYPES := ["min", "equal", "max", "as_much_as_possible", "as_evenly_as_possible"]

static func update(window) -> void:
	if !is_instance_valid(window) or !window.is_inside_tree():
		return
	var title: Label = window.get_node_or_null("%Title")
	if !title:
		return
	var parts = _parts(window)
	if !window.has_meta("ui44_decorated"):
		_decorate(window, title)
	var row = window.get_meta("ui44_row")
	if !is_instance_valid(row):
		return
	if title.text != parts[0]:
		title.text = parts[0]
	var prompt: Label = row.get_node("Prompt")
	if prompt.text != parts[1]:
		prompt.text = parts[1]
	var counter: Label = row.get_node("Counter")
	var counter_text = ""
	if window.selection_type in COUNTED_TYPES and !window._assign_mode:
		var required = window.get_selection_count(window.selected_cards)
		#(no count to reach, e.g. the mulligan: no counter)
		if required > 0:
			counter_text = "%d / %d" % [window.get_count(window.selected_cards), required]
	elif window.selection_type in COUNTED_TYPES:
		var required = window.get_selection_count()
		if required > 0:
			counter_text = "%d / %d" % [window.get_count(window.card_array), required]
	#UI 4-4-3: no "0 / 1" for a single choice (a defender, one target...);
	#kept for several cards and always for a payment (display only: the
	#selection and the OK button's check are unchanged)
	if counter_text and !_is_payment(window, parts) and _required(window) <= 1:
		counter_text = ""
	if counter.text != counter_text:
		counter.text = counter_text
	#the in-game theme gives the title its own header box when the window
	#opens: the UI 4-4 header over it
	if title.get_stylebox("normal") != window.get_meta("ui44_header_box"):
		title.add_stylebox_override("normal", window.get_meta("ui44_header_box"))
		title.add_color_override("font_color", UI44.IVORY)
	_style_buttons(window)

static func _decorate(window, title: Label) -> void:
	window.set_meta("ui44_decorated", true)
	#UI 4-4-1: the whole window shown larger (cards easier to read, as in
	#the mockup), bounded by the screen in SelectionWindow.popup_centered;
	#the font sizes below are divided by it (same text size on screen)
	window.set_meta("ui44_scale", SCALE)
	var header = UI44.flat(UI44.SURFACE, Color(0, 0, 0, 0), 0, Vector2(18, 10))
	header.border_width_top = 3
	header.border_color = UI44.GOLD
	window.set_meta("ui44_header_box", header)
	title.add_font_override("font", UI44.title_font(_px(32)))
	title.align = Label.ALIGN_LEFT
	var row = HBoxContainer.new()
	row.name = "UI44PromptRow"
	row.add_constant_override("separation", 20)
	var prompt = Label.new()
	prompt.name = "Prompt"
	prompt.autowrap = true
	prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt.add_font_override("font", UI44.body_font(_px(25)))
	prompt.add_color_override("font_color", UI44.IVORY)
	row.add_child(prompt)
	var counter = Label.new()
	counter.name = "Counter"
	counter.align = Label.ALIGN_RIGHT
	counter.add_font_override("font", UI44.title_font(_px(34)))
	counter.add_color_override("font_color", UI44.GOLD)
	row.add_child(counter)
	var box = title.get_parent()
	box.add_child(row)
	box.move_child(row, title.get_index() + 1)
	window.set_meta("ui44_row", row)
	var panel = window.get_node_or_null("Panel")
	if panel:
		var style = UI44.panel_box(0)
		style.shadow_color = Color(0, 0, 0, 0.55)
		style.shadow_size = 18
		panel.add_stylebox_override("panel", style)

static func _style_buttons(window) -> void:
	var buttons = window.get_node_or_null("%buttons")
	if !buttons or buttons.has_meta("ui44_styled"):
		return
	buttons.set_meta("ui44_styled", true)
	buttons.add_constant_override("separation", 24)
	for b in buttons.get_children():
		if b is Button:
			var kind = "primary" if b.name == "ok" else "normal"
			b.rect_min_size.y = max(b.rect_min_size.y, _px(64))
			b.rect_min_size.x = max(b.rect_min_size.x, _px(220))
			UI44.style_button(b, kind, _px(30), _px(64))
			b.set_meta("ui44_kind", kind)
	var ok = window.get_node_or_null("%ok")
	if ok and ok.text == "OK":
		ok.text = UI44.t("UI44_OK", "OK")
	var cancel = window.get_node_or_null("%cancel")
	if cancel and cancel.text == "Cancel":
		cancel.text = UI44.t("UI44_CANCEL", "Cancel")

#[header, instruction]
static func _is_payment(window, parts: Array) -> bool:
	return parts[0] == UI44.t("UI44_PAY_TITLE", "Pay resources") \
			or (window.my_script and str(window.my_script.script_name) == "pay_as_resource")

static func _required(window) -> int:
	if window._assign_mode:
		return int(window.get_selection_count())
	return int(window.get_selection_count(window.selected_cards))

static func _parts(window) -> Array:
	var text = str(window.window_title)
	var re = RegEx.new()
	#pay resources
	re.compile("^(.*) - Select at least (\\d+) resources(.*)\\.\\s*$")
	var m = re.search(text)
	if m:
		return [UI44.t("UI44_PAY_TITLE", "Pay resources"),
				UI44.t("UI44_PAY_PROMPT", "Select at least %s resources%s.") % [m.get_string(2), m.get_string(3)]]
	#a defender
	re.compile("^(.*) attacks(.*)\\. Choose 1 defender or cancel for undefended$")
	m = re.search(text)
	if m:
		#(UI 4-4-3: the title says what to choose: only who attacks whom)
		return [UI44.t("UI44_DEFENDER_TITLE", "Choose a defender"), _attack(m)]
	re.compile("^(.*) attacks(.*)\\. (.*)$")
	m = re.search(text)
	if m:
		return [UI44.t("UI44_DEFENDER_TITLE", "Choose a defender"), _attack(m) + " " + m.get_string(3)]
	#discard at the end of the player phase
	re.compile("^(.*): Player phase end\\. Choose cards to discard( or cancel to keep your hand)?\\.?$")
	m = re.search(text)
	if m:
		var prompt = UI44.t("UI44_DISCARD_PROMPT", "End of the player phase: choose the cards to discard.")
		if m.get_string(2):
			prompt += " " + UI44.t("UI44_DISCARD_KEEP", "Cancel to keep your hand.")
		return [UI44.t("UI44_DISCARD_TITLE", "Discard"), prompt]
	if window.my_script and str(window.my_script.script_name) == "pay_as_resource":
		return [UI44.t("UI44_PAY_TITLE", "Pay resources"), _base(text)]
	#"<card> - <instruction>"
	var cut = text.find(" - ")
	if cut > 0:
		return [text.substr(0, cut), _base(text.substr(cut + 3))]
	if text.begins_with(TranslationServer.translate("Mulligan phase: discard as many cards from your hand as you want, then draw that many from your deck.").substr(0, 8)):
		return [UI44.t("UI44_PHASE_MULLIGAN", "Mulligan"), text]
	return [UI44.t("UI44_SELECT_TITLE", "Choose cards"), _base(text)]

#UI 4-4-3: "Klaw attacks Spider-Man." (the title already says what to
#choose). Attacker / target names as the game shows them, without the
#" - 1" instance number. The sentence and the particles come from the
#translations (UI44_ATTACKS, UI44_JOSA_*): Korean picks 이/가, 을/를 from
#the name's last sound
static func _attack(m) -> String:
	var attacker = _bare_name(m.get_string(1))
	var target = _bare_name(m.get_string(2))
	var values = {"a": attacker, "as": _josa(attacker, "UI44_JOSA_SUBJECT"),
			"t": target, "ts": _josa(target, "UI44_JOSA_OBJECT")}
	if target:
		return UI44.t("UI44_ATTACKS", "{a} attacks {t}.").format(values)
	return UI44.t("UI44_ATTACKS_NO_TARGET", "{a} attacks.").format(values)

static func _bare_name(text: String) -> String:
	var re = RegEx.new()
	re.compile("\\s+-\\s+\\d+$")
	return re.sub(text.strip_edges(), "").strip_edges()

#"<after a final consonant>|<after a vowel>" from the translations ("" if
#the language has none)
static func _josa(word: String, key: String) -> String:
	var pair = TranslationServer.translate(key)
	if pair == key or pair.find("|") < 0:
		return ""
	var forms = pair.split("|")
	return forms[0] if _ends_with_consonant(word) else forms[1]

static func _ends_with_consonant(word: String) -> bool:
	var w = word.strip_edges()
	while w and w[w.length() - 1] in [")", "]", "'", "\"", ".", "!", " "]:
		w = w.substr(0, w.length() - 1)
	if !w:
		return false
	var c = w.ord_at(w.length() - 1)
	#Hangul syllable: its final consonant
	if c >= 0xAC00 and c <= 0xD7A3:
		return (c - 0xAC00) % 28 != 0
	#digits as read in Korean: 0 영, 1 일, 3 삼, 6 육, 7 칠, 8 팔
	if c >= 48 and c <= 57:
		return char(c) in ["0", "1", "3", "6", "7", "8"]
	#Latin names: final l / m / n are heard as a final consonant (Spider-Man을),
	#other endings take the vowel forms (Klaw가, Thor가)
	return char(c).to_lower() in ["l", "m", "n"]

#the instructions of SelectionWindow.set_window_title
static func _base(text: String) -> String:
	var patterns = [
		["^Select at least (\\d+) cards\\.$", "UI44_SEL_MIN", "Select at least %s cards."],
		["^Select at most (\\d+) cards\\.$", "UI44_SEL_MAX", "Select at most %s cards."],
		["^Select exactly (\\d+) cards\\.$", "UI44_SEL_EQUAL", "Select exactly %s cards."],
		["^Assign (\\d+) points\\.$", "UI44_SEL_ASSIGN", "Assign %s points."],
		["^Select as many as possible, up to (\\d+) cards\\.$", "UI44_SEL_MANY", "Select as many as possible, up to %s cards."],
		["^Select as evenly as possible, up to (\\d+) cards\\.$", "UI44_SEL_EVENLY", "Select as evenly as possible, up to %s cards."],
	]
	var re = RegEx.new()
	for p in patterns:
		re.compile(p[0])
		var m = re.search(text)
		if m:
			return UI44.t(p[1], p[2]) % m.get_string(1)
	match text:
		"Press OK to continue":
			return UI44.t("UI44_SEL_DISPLAY", "Press OK to continue")
		"Select all cards - order matters":
			return UI44.t("UI44_SEL_ALL", "Select all cards - order matters")
	return text
