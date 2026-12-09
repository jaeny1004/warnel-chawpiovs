# PROTOTYPE: draws the Korean name, type, traits and ability text directly
# on top of a card image, hiding the English text printed on it.
# Only in KO, for the cards accepted by KoreanCardLayout.should_apply().
#
# Safety: every part (name, type, traits, text box) is drawn only when it
# can be done safely; otherwise that part keeps the English printed text,
# and the reason is kept in `diagnostics` (also printed once per card).
#
# Where to draw comes from KoreanCardLayout.gd: a template per card type,
# plus measurements made on the card image (no per-card coordinates).
# What to draw comes from the translation data only:
# - Lang/card_data_ko.json: Name, text, flavor
# - Lang/translation.ko.csv: card type (same key as the UI, e.g. "Event")
#   and traits (TRAIT_<NAME> keys)
# A part without a Korean translation keeps the English printed text.
# Some parts always keep it (KoreanCardLayout.KEEP_ENGLISH and the
# template's keep_english: subnames, identity names), whatever the data.
#
# Scale independence: every decision (line breaks, font size, does it fit)
# is made in card units with a reference font (REF_PX_PER_UNIT pixels per
# card unit), never with the font of the current display size. Drawing uses
# that same reference font, scaled down by a transform: the text looks the
# same, line for line, on small, normal and enlarged cards.
#
# compute_plan() holds all these decisions; _draw() only draws its result,
# and KoreanCardChecker.gd uses the same compute_plan() for its reports.
#
# How the English text is hidden: parts of the same card image without
# text are redrawn over it (stretched or repeated), so the backgrounds keep
# their gradient and paper texture. The image file is never modified.
#
# This is a Node2D drawing everything in _draw(): it has no Control
# children (the focus viewer's resize_recursively() doesn't touch it) and
# never receives mouse input.
extends Node2D

const Layout = preload("res://src/wc/KoreanCardLayout.gd")
const OVERLAY_LOCALE := "ko"
const FONT_PATH := "res://fonts/korean/NanumGothic-Regular.ttf"
#same icons as the deck builder (CompactDeckContainer.gd)
const RESOURCE_ICONS := {
	"physical": "res://assets/icons/resource_red.png",
	"mental": "res://assets/icons/resource_blue.png",
	"wild": "res://assets/icons/resource_green.png",
	"energy": "res://assets/icons/resource_yellow.png",
}
#icons without an image in the project, drawn as shapes (see _draw_shape)
#boost_star: the star of boost abilities ([star] in the card data, see
#overlay_bbcode())
const SHAPE_ICONS := ["per_hero", "boost_star"]
#width of the shape icons, in icon heights
const SHAPE_WIDTHS := {"per_hero": 0.7, "boost_star": 0.95}
#no Korean bold/italic font: bold = drawn twice, slightly shifted;
#italic = drawn with a skew transform
const ITALIC_SKEW := 0.18
#text is measured and drawn with fonts of this many pixels per card unit,
#then scaled to the display (font sizes in card units are multiples of 0.5,
#so the reference pixel sizes are exact integers)
const REF_PX_PER_UNIT := 4.0

var card_id := ""
var art: TextureRect = null
#why some parts were not drawn: {part: reason}
var diagnostics := {}
var _fonts := {}
#textures used by _draw() must stay referenced: draw commands only keep
#their RID, a texture freed after _draw() is drawn as nothing
var _icons := {}
#the template being drawn is "rotated" (horizontal cards: see
#KoreanCardLayout): its coordinates are in landscape units
var _rotated := false
#text box covers (UI 4-3-4): fully covered COVER_MARGIN card units around the
#English text, then fading out over COVER_FEATHER units (inside the box)
const COVER_MARGIN := 3.0
const COVER_FEATHER := 4

static func is_enabled_for(id: String) -> bool:
	if TranslationServer.get_locale() != OVERLAY_LOCALE:
		return false
	var card_data = cfc.get_card_by_id(id)
	if !card_data:
		return false
	return Layout.should_apply(id, card_data.get("type_code", ""), has_korean_data(id)) == ""

func setup(id: String, art_node: TextureRect) -> void:
	card_id = id
	art = art_node
	if !art.is_connected("item_rect_changed", self, "update"):
		# warning-ignore:return_value_discarded
		art.connect("item_rect_changed", self, "update")
	update()

#
# coordinates: card units -> local, following TextureRect STRETCH_KEEP_ASPECT_COVERED
#
func _scale() -> float:
	return max(art.rect_size.x / Layout.CARD_UNITS.x, art.rect_size.y / Layout.CARD_UNITS.y)

func _to_local(p: Vector2) -> Vector2:
	var s = _scale()
	var offset = art.rect_position + (art.rect_size - Layout.CARD_UNITS * s) / 2.0
	return offset + p * s

func _to_local_rect(r: Rect2) -> Rect2:
	return Rect2(_to_local(r.position), r.size * _scale())

func _to_texture_rect(r: Rect2, texture: Texture) -> Rect2:
	var k = texture.get_size() / Layout.CARD_UNITS
	return Rect2(r.position * k, r.size * k)

#template coordinates ("logical": the card as it is read) -> card units.
#Same for portrait cards; a rotated (horizontal) card is stored turned a
#quarter turn: landscape (u, v) is portrait (v, 419 - u)
func _card_rect(r: Rect2) -> Rect2:
	if !_rotated:
		return r
	return Rect2(r.position.y, Layout.CARD_UNITS.y - r.end.x, r.size.y, r.size.x)

#template coordinates -> local coordinates, as a transform (for text and
#icons, drawn turned with the card when it is rotated)
func _logical_transform() -> Transform2D:
	var s = _scale()
	if _rotated:
		return Transform2D(Vector2(0, -s), Vector2(s, 0), _to_local(Vector2(0, Layout.CARD_UNITS.y)))
	return Transform2D(Vector2(s, 0), Vector2(0, s), _to_local(Vector2.ZERO))

#the reference font of a size given in card units (independent of the
#display: see REF_PX_PER_UNIT)
func _ref_font(size_in_units: float) -> DynamicFont:
	var pixel_size = int(max(6, round(size_in_units * REF_PX_PER_UNIT)))
	if !_fonts.has(pixel_size):
		var font = DynamicFont.new()
		font.font_data = load(FONT_PATH)
		font.size = pixel_size
		font.use_filter = true
		#drawn scaled down: mipmaps keep small text smooth
		font.use_mipmaps = true
		_fonts[pixel_size] = font
	return _fonts[pixel_size]

#width of a text in card units
func _width(font: Font, text: String) -> float:
	return font.get_string_size(text).x / REF_PX_PER_UNIT

#
# texts (translation data only)
#
#Korean card text -> the BBCode the overlay lays out. Same conversion as
#cfc.load_card_translations() (text_cleanup, convert_to_bbcode), except for
#two tags of the card data that the game's cleanup can't keep apart:
#[star] (made "*" by CFControlExtended.cleanup_bb_code: an asterisk of the
#text would look the same) and <hr /> (the line above a boost ability, left
#as "[hr /]"). They are renamed before the conversion: [boost_star], [hr]
static func overlay_bbcode(raw_text: String) -> String:
	var text = raw_text.replace("[star]", "[boost_star]")
	var regex = RegEx.new()
	regex.compile("<hr\\s*/?>")
	text = regex.sub(text, "[hr]", true)
	return cfc.convert_to_bbcode(cfc.text_cleanup(text))

#this card's Korean data for the overlay: Lang/card_data_ko.json (with the
#user override, as cfc reads it) read as is, its text converted by
#overlay_bbcode(). {} without Korean data. The file is read once
static func _korean_raw() -> Dictionary:
	if !Engine.has_meta("korean_card_data_raw"):
		Engine.set_meta("korean_card_data_raw", WCUtils.read_json_file_with_user_override("Lang/card_data_" + OVERLAY_LOCALE + ".json"))
	return Engine.get_meta("korean_card_data_raw")

#English fields that must be the same for a reprint to use its original's
#Korean entry (docs/localization/glossary_ko.md F)
const REPRINT_FIELDS := ["shortname", "subname", "type_code", "text", "flavor", "traits"]

#UI 4-3-4: which Korean entry a card uses: its own, else, for a reprint
#(duplicate_of_code) whose English texts are the same as its original's, the
#original's (no copy in card_data_ko.json). "" when none. The reprint keeps
#its own card id, image, generated image and display approval. Cached
#(Engine metadata, cleared with the Korean data)
static func korean_source_id(id: String) -> String:
	var raw = _korean_raw()
	if raw.has(id):
		return id
	if !Engine.has_meta("korean_reprint_sources"):
		Engine.set_meta("korean_reprint_sources", {})
	var cache: Dictionary = Engine.get_meta("korean_reprint_sources")
	if cache.has(id):
		return cache[id]
	var result = ""
	var data = cfc.get_card_by_id(id)
	var original = str(data.get("duplicate_of_code", "")) if data else ""
	#UI 4-3-4b: a printed difference the card data doesn't show (45018: its
	#own flavor) keeps the reprint from using its original's entry
	if print_differences(id).get("differs", []):
		original = ""
	if original and original != id and raw.has(original):
		var original_data = cfc.get_card_by_id(original)
		if original_data:
			result = original
			for k in REPRINT_FIELDS:
				if str(data.get(k, "")) != str(original_data.get(k, "")):
					result = ""
					break
	cache[id] = result
	return result

#UI 4-3-4b: Lang/card_print_differences.json: what a reprint's print differs
#in from its original, when the card data doesn't show it
const PRINT_DIFFERENCES_FILE := "Lang/card_print_differences.json"

static func print_differences(id: String) -> Dictionary:
	if !Engine.has_meta("card_print_differences"):
		var data = WCUtils.read_json_file(PRINT_DIFFERENCES_FILE) if File.new().file_exists("res://" + PRINT_DIFFERENCES_FILE) else {}
		Engine.set_meta("card_print_differences", data.get("cards", {}) if typeof(data) == TYPE_DICTIONARY else {})
	var entry = Engine.get_meta("card_print_differences").get(id, {})
	return entry if typeof(entry) == TYPE_DICTIONARY else {}

#UI 4-3-4b: the Korean entry whose name a card shows in the UI (deck editor,
#search, deck lists, collection, card details): its own, else its original's
#when it is a reprint with the same English name, subname and type (a
#different printed flavor doesn't change the name). "" when none
static func korean_name_source_id(id: String) -> String:
	var source = korean_source_id(id)
	if source:
		return source
	var raw = _korean_raw()
	var data = cfc.get_card_by_id(id)
	var original = str(data.get("duplicate_of_code", "")) if data else ""
	if !original or original == id or !raw.has(original):
		return ""
	var original_data = cfc.get_card_by_id(original)
	if !original_data:
		return ""
	for k in ["shortname", "subname", "type_code"]:
		if str(data.get(k, "")) != str(original_data.get(k, "")):
			return ""
	return original

static func has_korean_data(id: String) -> bool:
	return korean_source_id(id) != ""

static func korean_data(id: String) -> Dictionary:
	var raw = _korean_raw()
	var source = korean_source_id(id)
	if !source:
		return {}
	var result = raw[source].duplicate()
	if result.has("text"):
		result["text"] = overlay_bbcode(result["text"])
	return result

#number of [star] and <hr /> tags of a card data text (raw: English
#real_text) or of an overlay text ([boost_star], [hr])
static func _boost_tags(text: String, raw: bool) -> Vector2:
	if raw:
		var regex = RegEx.new()
		regex.compile("<hr\\s*/?>")
		return Vector2(text.count("[star]"), regex.search_all(text).size())
	return Vector2(text.count("[boost_star]"), text.count("[hr]"))

#ko_data: this card's entry of the Korean card data (already converted to
#BBCode, as cfc.load_card_translations() does)
func _get_texts(card_data: Dictionary, ko_data: Dictionary) -> Dictionary:
	var result = {
		"name": ko_data.get("Name", ""),
		"ability": ko_data.get("text", ""),
		"flavor": ko_data.get("flavor", ""),
		"type": "",
		"traits": "",
	}
	#UI 4-3-5a: the flavor left out of the card image only (user policy:
	#rules > readability > design > flavor; card_flavor_omitted holds the
	#reason). The English flavor is still hidden; the Korean flavor stays
	#for the other texts (e.g. a main scheme's flavor is the scenario
	#description)
	if ko_data.get("card_flavor_omitted", ""):
		result["flavor"] = ""
	var type_name = card_data.get("type_name", "")
	if type_name and TranslationServer.translate(type_name) != type_name:
		result["type"] = TranslationServer.translate(type_name)
	var traits = []
	var traits_str = card_data.get("traits", "")
	for t in (cfc._split_traits(traits_str) if traits_str else []):
		if !t:
			continue
		#key: TRAIT_ + upper case trait, without dots (S.H.I.E.L.D. -> SHIELD)
		var key = "TRAIT_" + t.to_upper().replace(".", "").replace("-", "_")
		var translated = TranslationServer.translate(key)
		if translated == key:
			#one trait without translation: keep the English line
			traits = []
			break
		#each trait ends with a dot, as printed. A translation kept as the
		#original name may already end with one (S.H.I.E.L.D., A.I.M.):
		#no second dot
		traits.append(translated if translated.ends_with(".") else translated + ".")
	result["traits"] = PoolStringArray(traits).join(" ")
	#traits printed on the card but missing from the card data (e.g. 01172
	#Whiplash, printed CRIMINAL.): the Korean data gives the Korean line
	if !traits_str and ko_data.get("traits", ""):
		result["traits"] = ko_data["traits"]
	return result

#a printed property with a value (card data can hold null for missing ones)
static func _has(card_data: Dictionary, property: String) -> bool:
	var value = card_data.get(property, "")
	return value != null and str(value) != ""

#
# decisions (no drawing, independent of the display size)
#
#everything _draw() needs: which parts are drawn, the measurements, the text
#layout, and why parts are kept in English (diagnostics). Used as is by
#KoreanCardChecker.gd, so the report says exactly what the screen shows.
#art_filename: path of the displayed image ("" to skip the English image check)
func compute_plan(card_data: Dictionary, ko_data: Dictionary, texture: Texture, art_filename := "") -> Dictionary:
	var plan = {"diagnostics": {}, "untranslated": [], "kept_english": [], "image_ok": false,
			"title_ok": false, "type_ok": false, "traits_ok": false, "box_ok": false}
	#only over English card images (images_fr, images_es... are printed in
	#their language, and a Korean image would need no overlay)
	if art_filename and !("Sets/images/" in art_filename):
		plan["diagnostics"]["image"] = "not an English card image: " + str(art_filename)
		return plan
	var template = Layout.get_template(card_id, card_data.get("type_code", ""), Layout.template_variant(card_data))
	if !template:
		plan["diagnostics"]["image"] = "no template for type " + str(card_data.get("type_code", ""))
		return plan
	var has_subname = _has(card_data, "subname")
	var analysis = Layout.analyze(card_id, texture, template, has_subname)
	if analysis.has("error"):
		plan["diagnostics"]["image"] = analysis["error"]
		return plan
	plan["image_ok"] = true
	var texts = _get_texts(card_data, ko_data)
	plan["template"] = template
	plan["analysis"] = analysis
	plan["texts"] = texts
	var diag = plan["diagnostics"]

	#printed parts kept in English by the localization policy (not a
	#missing translation): their Korean data, if any, is not used
	var keep_english = Layout.KEEP_ENGLISH + template.get("keep_english", [])
	#character names stay in English (localization policy): a "Korean" name
	#that is the English name keeps the printed title (shortname: the name
	#without the subname, e.g. "Daredevil" for "Daredevil - Matt Murdock")
	if texts["name"] and texts["name"] in [card_data.get("Name", ""), card_data.get("shortname", "")]:
		keep_english.append("name")
	if "name" in keep_english:
		texts["name"] = ""
	for part in [["name", _has(card_data, "Name")], ["subname", has_subname]]:
		if part[1] and part[0] in keep_english:
			plan["kept_english"].append(part[0])

	#printed English parts without a Korean translation (kept as printed)
	#traits printed but missing from the card data: see _get_texts()
	var has_traits = _has(card_data, "traits") or ko_data.get("traits", "") != ""
	var has_flavor = _has(card_data, "flavor")
	for part in [["name", _has(card_data, "Name") and !texts["name"]],
			["type", _has(card_data, "type_name") and !texts["type"]],
			["traits", has_traits and !texts["traits"]],
			["text", _has(card_data, "text") and !texts["ability"]]]:
		if part[1] and !(part[0] in keep_english):
			plan["untranslated"].append(part[0])
	#the flavor text may be left untranslated (localization policy: no game
	#effect). The printed English flavor is still hidden with the rest of
	#the text box; only the Korean ability text is drawn
	plan["flavor_omitted"] = has_flavor and !texts["flavor"]

	#title: only with a Korean name (and a title region in the template)
	var title = analysis.get("title", {})
	plan["title_ok"] = texts["name"] != "" and Layout.part_ok(title)
	if texts["name"] and !plan["title_ok"]:
		diag["title"] = title.get("error", "not measured")
	var tag = analysis.get("type_tag", {})
	plan["type_ok"] = texts["type"] != "" and Layout.part_ok(tag)
	if texts["type"] and !plan["type_ok"]:
		diag["type"] = tag.get("error", "not measured")
	#traits on their own band (identities): independent of the text box
	var traits_band = template.has("traits")
	if traits_band and has_traits and texts["traits"]:
		var traits_part = analysis.get("traits", {})
		plan["traits_ok"] = Layout.part_ok(traits_part)
		if !plan["traits_ok"]:
			diag["traits"] = traits_part.get("error", "not measured")

	#text box: which paragraph is which, from the card data; the Korean text
	#must fit before anything is hidden
	var box = analysis.get("text_box", {})
	#cards without printed ability text (e.g. Rhino I: traits and flavor)
	var has_text = _has(card_data, "text")
	var box_ok = texts["ability"] != "" or (!has_text and texts["flavor"] != "")
	if box_ok and !Layout.part_ok(box):
		box_ok = false
		diag["text_box"] = box.get("error", "not measured")
	elif box_ok and _unsupported_tags(texts["ability"]):
		#an icon the overlay can't draw would be missing from the text
		box_ok = false
		diag["text_box"] = "icon not supported: " + str(_unsupported_tags(texts["ability"]))
	elif box_ok:
		#boost star icons and rule lines: the Korean text must have the same
		#ones as the card data (the printed card), and the image the rule
		#lines of the data, else the text box stays in English
		var english_tags = _boost_tags(str(card_data.get("real_text", "")), true)
		#UI 4-3-5a: a card whose image is the print of another card
		#(Lang/card_print_differences.json printed_text_of: 01144, the
		#Android Efficiency entry without boost, has the 01144a print) is
		#checked against that card's text
		var printed_as = str(print_differences(card_id).get("printed_text_of", ""))
		if printed_as and cfc.get_card_by_id(printed_as):
			english_tags = _boost_tags(str(cfc.get_card_by_id(printed_as).get("real_text", "")), true)
		var korean_tags = _boost_tags(texts["ability"], false)
		if english_tags != korean_tags:
			box_ok = false
			diag["text_box"] = "boost icons / rule lines: the card data has %d [star], %d <hr />, the Korean text %d, %d" % [english_tags.x, english_tags.y, korean_tags.x, korean_tags.y]
		elif int(korean_tags.y) != box.get("rules", []).size():
			box_ok = false
			diag["text_box"] = "%d rule line(s) in the card data, %d found on the image" % [korean_tags.y, box.get("rules", []).size()]
	if box_ok and box.get("rules", []):
		box_ok = _plan_rule_box(plan, texts, template, box, has_flavor, has_traits and !traits_band)
	elif box_ok and box.get("graphics", []):
		box_ok = _plan_split_box(plan, texts, template, box, has_flavor, has_text)
	elif box_ok:
		var clusters: Array = box["clusters"]
		#at least: traits (unless on their own band), ability (one or more
		#paragraphs), flavor
		var in_box_traits = has_traits and !traits_band
		var expected = int(has_text) + int(in_box_traits) + int(has_flavor)
		if clusters.size() < expected:
			box_ok = false
			diag["text_box"] = "%d paragraphs found, at least %d expected (paragraphs too close?)" % [clusters.size(), expected]
		else:
			plan["has_traits"] = in_box_traits
			plan["traits_rect"] = clusters[0] if in_box_traits else Rect2()
			var ability_rect: Rect2 = clusters[int(in_box_traits)]
			#never over a frame part (frame_components; none on other frames)
			var bottom_limit = _frame_limit(box, template["ability_style"], ability_rect.position.y, template["text_box"]["region"].end.y - 2)
			var fit = _fit_text(texts, template, ability_rect.position.y, bottom_limit, box["keep_out"])
			plan["fit"] = fit
			if !fit["ok"]:
				box_ok = false
				diag["text_box"] = "Korean text too long, even at the minimum font size"
			else:
				var top = ability_rect.position.y
				if in_box_traits and texts["traits"]:
					top = plan["traits_rect"].position.y
				var bottom = clusters.back().end.y
				plan["box_cover"] = Rect2(box["left"], top - 2, box["width"], bottom - top + 4)
	if box_ok:
		_tighten_covers(plan, box)
	plan["box_ok"] = box_ok
	return plan

#UI 4-3-4: the text box covers are cut to the English text they hide (its
#paragraphs, COVER_MARGIN around them) instead of the box's whole width.
#Covering the whole width repeated the box's own border ornaments and
#shading over it (patterned boxes, e.g. 01168: a lighter rectangle with
#repeated notches at its right edge). plan["cover_bounds"]: the box's width,
#where the covers may fade out (_draw_cover)
func _tighten_covers(plan: Dictionary, box: Dictionary) -> void:
	#(with their faint ends: KoreanCardLayout._faint_extent)
	var clusters: Array = box.get("cover_clusters", box.get("clusters", []))
	plan["cover_bounds"] = Vector2(box["left"], box["left"] + box["width"])
	for key in ["box_cover", "box_cover2"]:
		if plan.has(key):
			plan[key] = _tight_cover(plan[key], clusters)
	if plan.has("extra_covers"):
		var tight = []
		for c in plan["extra_covers"]:
			tight.append(_tight_cover(c, clusters))
		plan["extra_covers"] = tight

static func _tight_cover(cover: Rect2, clusters: Array) -> Rect2:
	var x0 = INF
	var x1 = -INF
	for c in clusters:
		if c.position.y < cover.end.y and c.end.y > cover.position.y:
			x0 = min(x0, c.position.x)
			x1 = max(x1, c.end.x)
	if x0 == INF:
		return cover
	var left = max(cover.position.x, x0 - COVER_MARGIN)
	var right = min(cover.end.x, x1 + COVER_MARGIN)
	if right <= left:
		return cover
	return Rect2(left, cover.position.y, right - left, cover.size.y)

#text box with a picture (side scheme icons). The printed text is matched
#with the card data, never guessed:
#- text printed under the picture: the icon's reminder, the last
#  paragraph(s) of the card text. The Korean text is cut the same way: its
#  last paragraphs go under the picture (as many as the printed English
#  paragraphs there), the rest and the flavor above
#- nothing printed under the picture (01126, 01128, 01156, 01166): the whole
#  Korean text and the flavor go above it, nothing is hidden under it
#- flavor only (no card text, e.g. 01156): the flavor above the picture
#When the printed paragraphs and the data don't match (text under the
#picture but no Korean paragraph for it, or not enough paragraphs above),
#the text box stays in English. Both blocks have the same font size; the
#picture and the frame parts (see KoreanCardLayout frame_components) are
#never covered nor written over
func _plan_split_box(plan: Dictionary, texts: Dictionary, template: Dictionary, box: Dictionary, has_flavor: bool, has_text: bool) -> bool:
	var diag = plan["diagnostics"]
	var graphics: Array = box["graphics"]
	if !template.get("split_at_graphic", false) or graphics.size() != 1:
		diag["text_box"] = "%d picture(s) in the text box, not supported by this template" % graphics.size()
		return false
	var picture: Rect2 = graphics[0]
	var above = []
	var below = []
	for c in box["clusters"]:
		if c.end.y < picture.position.y:
			above.append(c)
		elif c.position.y > picture.end.y:
			below.append(c)
	#no Korean card text: no paragraph at all (not one empty paragraph)
	var paragraphs = Array(texts["ability"].split("\n")) if texts["ability"] else []
	if below and !has_text:
		diag["text_box"] = "%d paragraph(s) printed under the picture, but the card has no text" % below.size()
		return false
	if paragraphs.size() < below.size():
		diag["text_box"] = "%d paragraph(s) printed under the picture, %d Korean paragraph(s)" % [below.size(), paragraphs.size()]
		return false
	var cut = paragraphs.size() - below.size()
	#the text printed under a scheme icon is the icon's reminder, in
	#parentheses: the Korean paragraphs put there must be one too (else the
	#data doesn't match the printed card, e.g. a missing reminder)
	for i in range(cut, paragraphs.size()):
		if !_is_reminder(paragraphs[i]):
			diag["text_box"] = "Korean paragraph %d would go under the picture, but it is not a reminder in parentheses" % (i + 1)
			return false
	var upper = {"ability": PoolStringArray(paragraphs.slice(0, cut - 1) if cut > 0 else []).join("\n"), "flavor": texts["flavor"]}
	var lower = {"ability": PoolStringArray(paragraphs.slice(cut, paragraphs.size() - 1) if below else []).join("\n"), "flavor": ""}
	var expected_above = int(has_flavor) + int(upper["ability"] != "")
	#printed_flavor_merged (per card, KoreanCardLayout.CARD_OVERRIDES): the
	#flavor and the ability are printed as one paragraph there (hidden
	#together, the Korean texts drawn in their place)
	if template.get("printed_flavor_merged", false) and has_flavor and upper["ability"] != "":
		expected_above -= 1
	if above.size() < expected_above:
		diag["text_box"] = "%d paragraph(s) printed above the picture, at least %d expected" % [above.size(), expected_above]
		return false
	if !above and !below:
		diag["text_box"] = "no text around the picture"
		return false
	if above and expected_above == 0:
		#the English there would be hidden with nothing in its place
		diag["text_box"] = "%d paragraph(s) printed above the picture, no Korean text for them" % above.size()
		return false
	var keep_out = box["keep_out"]
	var style = template["ability_style"]
	var region_bottom = template["text_box"]["region"].end.y - 2
	var fit = {}
	var fit2 = {}
	if above:
		var limit = _frame_limit(box, style, above[0].position.y, picture.position.y - 3)
		fit = _fit_text(upper, template, above[0].position.y, limit, keep_out)
	if below:
		var limit2 = _frame_limit(box, style, below[0].position.y, region_bottom)
		fit2 = _fit_text(lower, template, below[0].position.y, limit2, keep_out)
		#same size for both blocks: the smaller one
		if above and fit["ok"] and fit2["ok"] and fit["size"] != fit2["size"]:
			var size = min(fit["size"], fit2["size"])
			fit = _fit_text(upper, template, above[0].position.y, _frame_limit(box, style, above[0].position.y, picture.position.y - 3), keep_out, size)
			fit2 = _fit_text(lower, template, below[0].position.y, limit2, keep_out, size)
	#the drawing code and the checker read "fit" first: with text under the
	#picture only, it is that block
	if !fit:
		fit = fit2
		fit2 = {}
	plan["fit"] = fit
	if fit2:
		plan["fit2"] = fit2
	for part in [[fit, "above" if above else "under"], [fit2, "under"]]:
		if part[0] and !part[0]["ok"]:
			diag["text_box"] = "Korean text too long, even at the minimum font size (%s the picture)" % part[1]
			return false
	if above:
		plan["box_cover"] = Rect2(box["left"], above[0].position.y - 2, box["width"], above.back().end.y - above[0].position.y + 4)
	if fit2:
		var left2 = box.get("left2", box["left"])
		plan["box_cover2"] = Rect2(left2, below[0].position.y - 2, box["left"] + box["width"] - left2, below.back().end.y - below[0].position.y + 4)
	elif !above:
		var left2 = box.get("left2", box["left"])
		plan["box_cover"] = Rect2(left2, below[0].position.y - 2, box["left"] + box["width"] - left2, below.back().end.y - below[0].position.y + 4)
	plan["has_traits"] = false
	plan["traits_rect"] = Rect2()
	return true

#text box with rule lines (the line above a boost ability: <hr /> in the
#card data, found on the image by KoreanCardLayout rule_lines). The Korean
#text is cut at its [hr] tags (as many as the rule lines: checked by
#compute_plan()); each part is laid out between the lines, where its
#printed English paragraphs are, all parts with the same font size. The
#lines themselves are never covered: the printed line stays. Traits (on
#attachments) are the first paragraph above the first line. Flavor text
#with rule lines is not measured yet: the text box stays in English
func _plan_rule_box(plan: Dictionary, texts: Dictionary, template: Dictionary, box: Dictionary, has_flavor: bool, in_box_traits: bool) -> bool:
	var diag = plan["diagnostics"]
	var rules: Array = box["rules"]
	if box.get("graphics", []):
		diag["text_box"] = "rule lines and pictures in the same text box: not supported"
		return false
	if has_flavor:
		diag["text_box"] = "flavor text on a card with rule lines: not supported yet"
		return false
	var parts = []
	for p in texts["ability"].split("[hr]"):
		parts.append(p.strip_edges())
	#the English paragraphs between the lines
	var groups = []
	for i in rules.size() + 1:
		groups.append([])
	for c in box["clusters"]:
		var i = 0
		while i < rules.size() and c.position.y > rules[i].position.y:
			i += 1
		groups[i].append(c)
	plan["has_traits"] = in_box_traits and texts["traits"] != ""
	plan["traits_rect"] = groups[0][0] if in_box_traits and groups[0] else Rect2()
	if in_box_traits and !texts["traits"]:
		diag["text_box"] = "traits not translated"
		return false
	var style = template["ability_style"]
	var region_bottom = template["text_box"]["region"].end.y - 2
	var tops = []
	var limits = []
	for i in parts.size():
		var text_clusters = groups[i].slice(1, groups[i].size() - 1) if i == 0 and in_box_traits else groups[i]
		if !text_clusters or !parts[i]:
			diag["text_box"] = "part %d of the text (around the rule lines): %d English paragraph(s), Korean text %s" % [i + 1, text_clusters.size(), "present" if parts[i] else "empty"]
			return false
		tops.append(text_clusters[0].position.y)
		var limit = rules[i].position.y - 3 if i < rules.size() else region_bottom
		limits.append(_frame_limit(box, style, text_clusters[0].position.y, limit))
	var fits = []
	var size = 0.0
	for i in parts.size():
		var fit = _fit_text({"ability": parts[i], "flavor": ""}, template, tops[i], limits[i], box["keep_out"])
		if !fit["ok"]:
			diag["text_box"] = "Korean text too long, even at the minimum font size (part %d, between the rule lines)" % (i + 1)
			return false
		size = fit["size"] if i == 0 else min(size, fit["size"])
		fits.append(fit)
	#same size for every part: the smallest one
	for i in parts.size():
		if fits[i]["size"] != size:
			fits[i] = _fit_text({"ability": parts[i], "flavor": ""}, template, tops[i], limits[i], box["keep_out"], size)
	plan["fit"] = fits[0]
	plan["extra_fits"] = fits.slice(1, fits.size() - 1)
	var covers = []
	for i in parts.size():
		var g: Array = groups[i]
		var top = g[0].position.y
		var bottom = g.back().end.y
		covers.append(Rect2(box["left"], top - 2, box["width"], bottom - top + 4))
	plan["box_cover"] = covers[0]
	plan["extra_covers"] = covers.slice(1, covers.size() - 1)
	return true

#a paragraph that is a reminder: in parentheses, BBCode tags aside
static func _is_reminder(bbcode: String) -> bool:
	var regex = RegEx.new()
	regex.compile("\\[[^\\]]*\\]")
	var plain = regex.sub(bbcode, "", true).strip_edges()
	return plain.begins_with("(") and plain.ends_with(")")

#the lowest a block of Korean text starting at top_y may go (at most limit):
#above any frame part (frame, art reaching into the panel, see
#KoreanCardLayout frame_components) in the text's columns, so the Korean
#text is never written over it. A frame part already at top_y makes it
#top_y (nothing fits: the text box stays in English)
static func _frame_limit(box: Dictionary, style: Dictionary, top_y: float, limit: float) -> float:
	for r in box.get("frame", []):
		if r.end.x <= style["left"] or r.position.x >= style["right"] or r.end.y <= top_y:
			continue
		limit = min(limit, max(top_y, r.position.y - 1))
	return limit

#icon tags of a text that the overlay can't draw (they would be missing).
#[boost_star] and [hr] come from overlay_bbcode() (the card data's [star]
#and <hr />). A text converted by the game's cleanup instead has "*" (an
#asterisk can't be told apart from a [star] there) and "[hr /]": both are
#reported, never guessed
func _unsupported_tags(bbcode: String) -> Array:
	var regex = RegEx.new()
	regex.compile("\\[([a-z_]+)\\]")
	var result = []
	if "*" in bbcode:
		result.append("star")
	if "[hr /]" in bbcode.to_lower() or "[hr/]" in bbcode.to_lower():
		result.append("hr")
	for m in regex.search_all(bbcode.to_lower()):
		var tag = m.get_string(1)
		if !(tag in ["b", "i", "u", "hr"]) and !RESOURCE_ICONS.has(tag) and !(tag in SHAPE_ICONS) and !(tag in result):
			result.append(tag)
	return result

#
# drawing
#
func _draw() -> void:
	#while the card image changes with a transition (e.g. an identity
	#changing form), the old image is drawn over the new one: nothing is
	#drawn until the transition ends (CardFront.end_texture_transition())
	if get_parent() and get_parent().get("shader_active"):
		return
	diagnostics = {}
	_drawn_screen_scale = _screen_scale_now()
	if !art or !art.texture or !art.visible:
		return
	var card_data = cfc.get_card_by_id(card_id)
	if !card_data:
		return
	#the overlay's own conversion of the Korean data (see overlay_bbcode())
	var ko_data = korean_data(card_id)
	var art_filename = get_parent().get("art_filename")
	var plan = compute_plan(card_data, ko_data, art.texture, art_filename if art_filename else "")
	diagnostics = plan["diagnostics"]
	if !plan["image_ok"]:
		_report_diagnostics()
		return
	var texture = art.texture
	var template = plan["template"]
	var analysis = plan["analysis"]
	var texts = plan["texts"]
	_rotated = template.get("rotated", false)

	#1. hide the English text
	if plan["title_ok"]:
		_cover_stretch(texture, _title_for(analysis["title"], card_data.get("is_unique", false)))
	if plan["type_ok"]:
		_cover_stretch(texture, analysis["type_tag"])
	if plan["traits_ok"]:
		_cover_stretch(texture, analysis["traits"])
	if plan["box_ok"]:
		var box = analysis["text_box"]
		#frame parts (frame_components) are never covered
		#rule lines (boost abilities) are never covered either: the printed
		#line stays
		var holes = box["keep_out"] + box.get("frame", []) + Layout._grown(box.get("rules", []), 1)
		var mirror = box.get("source_mirror", false)
		var bounds: Vector2 = plan.get("cover_bounds", Vector2(-INF, INF))
		_levels = box.get("row_levels", [])
		_levels_top = box.get("levels_top", 0.0)
		_spans = box.get("paper_spans", [])
		_draw_cover(texture, plan["box_cover"], box["source_rows"], holes, mirror, bounds)
		if plan.has("box_cover2"):
			_draw_cover(texture, plan["box_cover2"], box["source_rows"], holes, mirror, bounds)
		for cover in plan.get("extra_covers", []):
			_draw_cover(texture, cover, box["source_rows"], holes, mirror, bounds)
		_levels = []
		_spans = []

	#2. Korean texts
	if plan["title_ok"]:
		_draw_name(texts["name"], _title_for(analysis["title"], card_data.get("is_unique", false)), template["name_style"], texture, card_data.get("is_unique", false))
	if plan["type_ok"]:
		var tag_rect: Rect2 = analysis["type_tag"]["text"]
		var type_style = template["type_style"]
		if analysis["type_tag"].get("vertical", false):
			_draw_vertical_centered(texts["type"], tag_rect, type_style, true)
		elif type_style.get("align", "") == "center":
			_draw_centered(texts["type"], tag_rect, type_style, true, false)
		elif type_style.get("align", "") == "right":
			#ends where the English text ended (evidence: right aligned tag)
			var right_font = _ref_font(type_style["size"])
			var right_size = type_style["size"]
			while right_size > type_style.get("min_size", right_size) and _width(right_font, texts["type"]) > type_style.get("max_width", 999):
				right_size -= 0.5
				right_font = _ref_font(right_size)
			_draw_text(right_font, Vector2(tag_rect.end.x - _width(right_font, texts["type"]), _baseline_for_center(tag_rect, right_font)), texts["type"], type_style["color"], true, false)
		else:
			var type_font = _ref_font(type_style["size"])
			_draw_text(type_font, Vector2(tag_rect.position.x, _baseline_for_center(tag_rect, type_font)), texts["type"], type_style["color"], true, false)
	if plan["traits_ok"]:
		_bold_scale = TRAITS_BOLD_SCALE
		_draw_centered(texts["traits"], analysis["traits"]["text"], template["traits_style"], true, true)
		_bold_scale = 1.0
	if plan["box_ok"]:
		if plan["has_traits"] and texts["traits"]:
			var traits_rect: Rect2 = plan["traits_rect"]
			var traits_style = template["traits_style"]
			var traits_font = _ref_font(traits_style["size"])
			var width = _width(traits_font, texts["traits"])
			var center_x = traits_rect.position.x + traits_rect.size.x / 2.0
			_bold_scale = TRAITS_BOLD_SCALE
			_draw_text(traits_font, Vector2(center_x - width / 2.0, _baseline_for_center(traits_rect, traits_font)), texts["traits"], traits_style["color"], true, true)
			_bold_scale = 1.0
		var fit = plan["fit"]
		_draw_lines(fit["ability_layout"], _ref_font(fit["size"]), template["ability_style"]["left"], template["ability_style"]["color"])
		if fit["flavor_layout"]:
			_draw_lines(fit["flavor_layout"], _ref_font(fit["flavor_size"]), template["flavor_style"]["left"], template["flavor_style"]["color"])
		if plan.has("fit2"):
			_draw_lines(plan["fit2"]["ability_layout"], _ref_font(plan["fit2"]["size"]), template["ability_style"]["left"], template["ability_style"]["color"])
		for extra in plan.get("extra_fits", []):
			_draw_lines(extra["ability_layout"], _ref_font(extra["size"]), template["ability_style"]["left"], template["ability_style"]["color"])
	_report_diagnostics()

#printed once per card and reason set (draws happen often)
func _report_diagnostics() -> void:
	if !diagnostics:
		return
	if !Engine.has_meta("korean_overlay_diagnostics"):
		Engine.set_meta("korean_overlay_diagnostics", {})
	var all: Dictionary = Engine.get_meta("korean_overlay_diagnostics")
	if all.get(card_id, {}).hash() == diagnostics.hash():
		return
	all[card_id] = diagnostics.duplicate()
	print("[korean overlay] %s kept in English: %s" % [card_id, str(diagnostics)])

#a single line centered on where the English text was, smaller if too wide
func _draw_centered(line_text: String, english: Rect2, style: Dictionary, bold: bool, italic: bool) -> void:
	var size = style["size"]
	var font = _ref_font(size)
	while size > style.get("min_size", size) and _width(font, line_text) > style.get("max_width", 999):
		size -= 0.5
		font = _ref_font(size)
	var width = _width(font, line_text)
	var center_x = english.position.x + english.size.x / 2.0
	_draw_text(font, Vector2(center_x - width / 2.0, _baseline_for_center(english, font)), line_text, style["color"], bold, italic)

#a single line reading upwards (glyph tops towards the left, like vertical
#names), centered on where the English text was, smaller if too long
func _draw_vertical_centered(line_text: String, english: Rect2, style: Dictionary, bold: bool) -> void:
	var size = style["size"]
	var font = _ref_font(size)
	while size > style.get("min_size", size) and _width(font, line_text) > style.get("max_width", 999):
		size -= 0.5
		font = _ref_font(size)
	var width = _width(font, line_text)
	var baseline_x = english.position.x + english.size.x / 2.0 + (font.get_ascent() - font.get_descent()) / 2.0 / REF_PX_PER_UNIT
	var start_y = english.position.y + english.size.y / 2.0 + width / 2.0
	_draw_text(font, Vector2(baseline_x, start_y), line_text, style["color"], bold, false, -PI / 2)

#stretches the text-free part of a band over its text
func _cover_stretch(texture: Texture, band: Dictionary) -> void:
	draw_texture_rect_region(texture, _to_local_rect(_card_rect(band["cover"])), _to_texture_rect(_card_rect(band["source"]), texture))

#a text box cover and, left and right of it, COVER_FEATHER one unit wide
#strips fading out (never outside bounds: the box's width, which the cover
#used to fill). Same rows as the cover: the strips continue its tiling
func _draw_cover(texture: Texture, dest: Rect2, source_rows: Vector2, keep_out: Array, mirror: bool, bounds: Vector2) -> void:
	_cover_rows(texture, dest, source_rows, keep_out, mirror)
	for i in COVER_FEATHER:
		var alpha = 1.0 - float(i + 1) / float(COVER_FEATHER + 1)
		var left_x = dest.position.x - i - 1
		if left_x >= bounds.x:
			_cover_rows(texture, Rect2(left_x, dest.position.y, 1, dest.size.y), source_rows, keep_out, mirror, alpha)
		var right_x = dest.end.x + i
		if right_x + 1 <= bounds.y:
			_cover_rows(texture, Rect2(right_x, dest.position.y, 1, dest.size.y), source_rows, keep_out, mirror, alpha)

#repeats text-free rows of the text box over the text, around keep_out areas.
#mirror (template source_mirror): every other repetition is drawn upside
#down, so the rows meeting at a seam are the same row (a box whose
#background gets darker downwards showed a line at the seams).
#UI 4-3-4b: drawn one row at a time, each row's brightness scaled to the
#background of the row it is drawn over (_row_gain: the box's row levels,
#KoreanCardLayout._row_levels): no lighter / darker patch where the box is
#shaded
func _cover_rows(texture: Texture, dest: Rect2, source_rows: Vector2, keep_out: Array, mirror := false, alpha := 1.0) -> void:
	var src_height = source_rows.y - source_rows.x
	var holes = []
	for hole in keep_out:
		if hole.intersects(dest):
			holes.append(hole)
	for piece in _subtract_rects(dest, holes):
		var y = piece.position.y
		while y < piece.end.y:
			#the pieces around a hole keep the tiling of the whole cover: a
			#piece starting mid-cover doesn't restart at the first source row
			#(the edge of the source rows, next to the English text above
			#them, showed as a dotted line there)
			var t = y - dest.position.y
			var offset = fposmod(t, src_height)
			var h = min(min(1.0, src_height - offset), piece.end.y - y)
			var src_y = source_rows.x + offset
			if mirror and int(floor(t / src_height)) % 2 == 1:
				src_y = source_rows.y - offset - h
			var g = _row_gain(y + h / 2.0, src_y + h / 2.0)
			#UI 4-3-5b: only on the paper of both rows (see _paper_columns)
			var columns = _paper_columns(piece.position.x, piece.end.x, y + h / 2.0, src_y + h / 2.0)
			if columns.y > columns.x:
				draw_texture_rect_region(texture,
						_to_local_rect(_card_rect(Rect2(columns.x, y, columns.y - columns.x, h))),
						_to_texture_rect(_card_rect(Rect2(columns.x, src_y, columns.y - columns.x, h)), texture), Color(g, g, g, alpha))
				#paper (or text to hide) here, but not in the source row (its
				#frame or shading there): the source row's last paper column,
				#stretched (never a piece of frame, the text still hidden)
				var dest_cols = _paper_columns(piece.position.x, piece.end.x, y + h / 2.0, y + h / 2.0)
				for side in [[dest_cols.x, columns.x, columns.x], [columns.y, dest_cols.y, columns.y - 1]]:
					if side[1] > side[0]:
						draw_texture_rect_region(texture,
								_to_local_rect(_card_rect(Rect2(side[0], y, side[1] - side[0], h))),
								_to_texture_rect(_card_rect(Rect2(side[2], src_y, 1, h)), texture), Color(g, g, g, alpha))
			y += h

#UI 4-3-5b: the text box's paper spans while its covers are drawn
#(KoreanCardLayout._paper_spans, from _levels_top; [] : the whole cover).
#A cover row is drawn on the columns that are paper both where it is drawn
#and in the source row repeated there: never over the frame, never a piece
#of frame brought in from the source row (slanted or rounded frames)
var _spans := []
func _paper_columns(x0: float, x1: float, dest_y: float, src_y: float) -> Vector2:
	if !_spans:
		return Vector2(x0, x1)
	for row_y in [dest_y, src_y]:
		var i = int(floor(row_y - _levels_top))
		if i < 0 or i >= _spans.size():
			continue
		var span: Vector2 = _spans[i]
		x0 = max(x0, span.x)
		x1 = min(x1, span.y + 1)
	return Vector2(x0, x1)

#the text box's row levels while its covers are drawn ([] : no scaling)
var _levels := []
var _levels_top := 0.0
const MAX_ROW_GAIN := 0.12
#brightness factor for a source row drawn over another row: ratio of their
#background levels, within 1 +- MAX_ROW_GAIN
func _row_gain(dest_y: float, src_y: float) -> float:
	var a = _level_at(dest_y)
	var b = _level_at(src_y)
	if a <= 0.0 or b <= 0.0:
		return 1.0
	return clamp(a / b, 1.0 - MAX_ROW_GAIN, 1.0 + MAX_ROW_GAIN)

func _level_at(y: float) -> float:
	if !_levels:
		return -1.0
	var i = int(clamp(floor(y - _levels_top), 0, _levels.size() - 1))
	return _levels[i]

#rect minus some rects: the remaining parts, as rects
static func _subtract_rects(rect: Rect2, holes: Array) -> Array:
	var pieces = [rect]
	for hole in holes:
		var result = []
		for p in pieces:
			if !p.intersects(hole):
				result.append(p)
				continue
			var i = p.clip(hole)
			for part in [Rect2(p.position.x, p.position.y, p.size.x, i.position.y - p.position.y),
					Rect2(p.position.x, i.end.y, p.size.x, p.end.y - i.end.y),
					Rect2(p.position.x, i.position.y, i.position.x - p.position.x, i.size.y),
					Rect2(i.end.x, i.position.y, p.end.x - i.end.x, i.size.y)]:
				if part.size.x > 0 and part.size.y > 0:
					result.append(part)
		pieces = result
	return pieces

#baseline (card units) that vertically centers a font's text on a rect
func _baseline_for_center(rect: Rect2, font: Font) -> float:
	return rect.position.y + rect.size.y / 2.0 + (font.get_ascent() - font.get_descent()) / 2.0 / REF_PX_PER_UNIT

#a vertical title of a unique card with its printed star found (see
#KoreanCardLayout._analyze_vertical_band): the star is not covered and the
#Korean name starts above it
static func _title_for(title: Dictionary, is_unique: bool) -> Dictionary:
	if !(is_unique and title.get("vertical", false) and title.has("text_without_marker")):
		return title
	var result = title.duplicate()
	result["text"] = title["text_without_marker"]
	result["cover"] = title["cover_without_marker"]
	return result

#name: where the English name was (centered, or for vertical titles ending
#where it ended), smaller if too long. The printed star of unique cards is
#copied from the image next to the Korean name
func _draw_name(name_text: String, title: Dictionary, style: Dictionary, texture: Texture, is_unique: bool) -> void:
	var size = style["size"]
	var font = _ref_font(size)
	while size > style["min_size"] and _width(font, name_text) > style["max_width"]:
		size -= 0.5
		font = _ref_font(size)
	var width = _width(font, name_text)
	var english: Rect2 = title["text"]
	if title.get("vertical", false):
		#reads upwards: rotated -90 degrees, glyph tops towards the left
		var vcenter_x = english.position.x + english.size.x / 2.0
		var baseline_x = vcenter_x + (font.get_ascent() - font.get_descent()) / 2.0 / REF_PX_PER_UNIT
		_draw_text(font, Vector2(baseline_x, english.end.y), name_text, style["color"], true, false, -PI / 2)
		return
	var center_x = english.position.x + english.size.x / 2.0
	var baseline = _baseline_for_center(english, font)
	var marker = title.get("marker", null)
	if is_unique and marker:
		var gap = 4.0
		var start_x = center_x - (marker.size.x + gap + width) / 2.0
		draw_texture_rect_region(texture, _to_local_rect(_card_rect(Rect2(start_x, marker.position.y, marker.size.x, marker.size.y))), _to_texture_rect(_card_rect(marker), texture))
		_draw_text(font, Vector2(start_x + marker.size.x + gap, baseline), name_text, style["color"], true, false)
		return
	_draw_text(font, Vector2(center_x - width / 2.0, baseline), name_text, style["color"], true, false)

#lays out the ability text then the flavor (the flavor first with the
#template's flavor_first), shrunk together until they fit above bottom_y.
#ok is false when they don't fit even at the minimum size. Either text can
#be empty. Card units only: the result doesn't depend on the display size
#max_size: start from this size instead of the style's (0: the style's)
func _fit_text(texts: Dictionary, template: Dictionary, top_y: float, bottom_y: float, keep_out := [], max_size := 0.0) -> Dictionary:
	var ability_style = template["ability_style"]
	var flavor_style = template["flavor_style"]
	var ability_runs = _parse_runs(texts["ability"])
	var flavor_runs = []
	if texts["flavor"]:
		flavor_runs = _parse_runs("[i]" + texts["flavor"] + "[/i]")
	var ratio = flavor_style["size"] / ability_style["size"]
	var flavor_first = template.get("flavor_first", false)
	var size = ability_style["size"] if max_size <= 0.0 else min(ability_style["size"], max_size)
	var result = {}
	while true:
		result = {"ok": false, "size": size, "flavor_size": 0.0, "flavor_layout": {},
				"ability_layout": {"lines": [], "bottom": top_y}}
		#flavor sizes stay multiples of 0.5 (exact reference font sizes)
		var fsize = max(flavor_style["min_size"], stepify(size * ratio, 0.5))
		var bottom = top_y
		var placed = false
		for part in (["flavor", "ability"] if flavor_first else ["ability", "flavor"]):
			if part == "ability" and ability_runs:
				result["ability_layout"] = _layout(ability_runs, _ref_font(size), ability_style["left"], ability_style["right"],
						bottom + (flavor_style["gap"] if placed else 0.0), size * ability_style["line_height"], ability_style.get("paragraph_gap", 0.0), keep_out)
				bottom = result["ability_layout"]["bottom"]
				placed = true
			elif part == "flavor" and flavor_runs:
				result["flavor_size"] = fsize
				result["flavor_layout"] = _layout(flavor_runs, _ref_font(fsize), flavor_style["left"], flavor_style["right"],
						bottom + (flavor_style["gap"] if placed else 0.0), fsize * flavor_style["line_height"], 0.0, keep_out)
				bottom = result["flavor_layout"]["bottom"]
				placed = true
		result["bottom"] = bottom
		if bottom <= bottom_y:
			result["ok"] = true
			return result
		if size <= ability_style["min_size"]:
			return result
		size -= 0.5
	return result

#draws the lines of a layout (see _layout)
func _draw_lines(layout: Dictionary, font: DynamicFont, left: float, color: Color) -> void:
	var ascent = font.get_ascent() / REF_PX_PER_UNIT
	var icon_size = font.get_height() / REF_PX_PER_UNIT * 0.95
	for line in layout["lines"]:
		var baseline = line["y"] + ascent
		for run in line["runs"]:
			var x = left + run["x"]
			if run.has("icon"):
				draw_set_transform_matrix(_logical_transform())
				draw_texture_rect(run["icon"], Rect2(x, baseline - ascent * 0.9, icon_size, icon_size), false)
				draw_set_transform_matrix(Transform2D.IDENTITY)
			elif run.has("shape"):
				_draw_shape(run["shape"], Rect2(x, baseline - ascent * 0.9, icon_size * SHAPE_WIDTHS.get(run["shape"], 0.7), icon_size), color)
			elif run["text"] == "→":
				#the font's arrow has a hairline shaft, lost on small cards
				#(Pepper Potts): drawn as a shape with the letters' stroke,
				#in the glyph's own width (the line layout doesn't change)
				_draw_arrow(Rect2(x, baseline - ascent, _width(font, "→"), ascent), color)
			else:
				_draw_text(font, Vector2(x, baseline), run["text"], color, run["bold"], run["italic"])

#an arrow (→) in rect r (template units: its width, ascent high): a shaft on
#the middle of the lower case letters and a filled head
func _draw_arrow(r: Rect2, color: Color) -> void:
	draw_set_transform_matrix(_logical_transform())
	var y = r.position.y + r.size.y * 0.62
	var stroke = r.size.y * 0.09
	var head = r.size.y * 0.30
	var left = r.position.x + r.size.x * 0.08
	var right = r.position.x + r.size.x * 0.92
	draw_rect(Rect2(left, y - stroke / 2.0, right - head * 0.8 - left, stroke), color)
	draw_colored_polygon(PoolVector2Array([Vector2(right - head, y - head * 0.6), Vector2(right, y), Vector2(right - head, y + head * 0.6)]), color)
	draw_set_transform_matrix(Transform2D.IDENTITY)

#icons drawn as shapes, in a rect (template units)
func _draw_shape(shape: String, r: Rect2, color: Color) -> void:
	draw_set_transform_matrix(_logical_transform())
	match shape:
		"per_hero":
			#a figure: head and shoulders, like the printed per hero icon
			var cx = r.position.x + r.size.x / 2.0
			draw_circle(Vector2(cx, r.position.y + r.size.y * 0.3), r.size.x * 0.27, color)
			var top = r.position.y + r.size.y * 0.58
			var bottom = r.position.y + r.size.y * 0.95
			draw_colored_polygon(PoolVector2Array([
				Vector2(cx - r.size.x * 0.22, top), Vector2(cx + r.size.x * 0.22, top),
				Vector2(cx + r.size.x * 0.48, top + r.size.y * 0.12), Vector2(cx + r.size.x * 0.5, bottom),
				Vector2(cx - r.size.x * 0.5, bottom), Vector2(cx - r.size.x * 0.48, top + r.size.y * 0.12)]), color)
		"boost_star":
			#the printed boost star: a filled five-pointed star, about as high
			#as a capital letter, on the text's middle (not an asterisk: its
			#points are wide triangles). The polygon is drawn as five points
			#plus the inner pentagon (convex pieces: no triangulation issue)
			var center = Vector2(r.position.x + r.size.x / 2.0, r.position.y + r.size.y * 0.47)
			var outer = r.size.y * 0.40
			var inner = outer * 0.45
			var points = []
			for i in 10:
				var angle = -PI / 2 + i * PI / 5
				points.append(center + Vector2(cos(angle), sin(angle)) * (outer if i % 2 == 0 else inner))
			var pentagon = PoolVector2Array()
			for i in 5:
				var p = PoolVector2Array([points[i * 2], points[(i * 2 + 1) % 10], points[(i * 2 + 9) % 10]])
				draw_colored_polygon(p, color)
				pentagon.append(points[i * 2 + 1])
			draw_colored_polygon(pentagon, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)

#draws a text with its reference font: pos is the baseline start in
#template units; the font is scaled to the display (and skewed for italic,
#rotated for vertical names, turned with rotated cards) by the draw transform
#
#Small cards: the reference font (REF_PX_PER_UNIT) drawn ~10 times smaller
#was sampled from low mipmaps of its glyph atlas, which blend each glyph
#with its neighbours: the strokes became grey smears. A text drawn much
#smaller than its reference size is drawn with a font of its size on the
#screen instead (no mipmaps), stretched to the exact width of the reference
#text: the layout (line breaks, positions, sizes) stays the reference one.
func _draw_text(font: Font, pos: Vector2, line_text: String, color: Color, bold: bool, italic: bool, rotation := 0.0) -> void:
	var k = _scale() / REF_PX_PER_UNIT
	var draw_font = font
	#draw font pixels per reference pixel (x: also matches the width)
	var fx = 1.0
	var fy = 1.0
	var screen_px = font.size * k * _drawn_screen_scale
	if screen_px > 0 and screen_px < font.size * DISPLAY_FONT_BELOW:
		var display_size = int(max(MIN_DISPLAY_PX, round(screen_px)))
		draw_font = _display_font(display_size)
		fy = float(font.size) / display_size
		fx = fy
		var display_width = draw_font.get_string_size(line_text).x * fy
		if display_width > 0:
			fx = font.get_string_size(line_text).x / display_width * fy
	var x_axis = Vector2(fx, 0).rotated(rotation) / REF_PX_PER_UNIT
	var y_axis = Vector2((-ITALIC_SKEW if italic else 0.0) * fy, fy).rotated(rotation) / REF_PX_PER_UNIT
	draw_set_transform_matrix(_logical_transform() * Transform2D(x_axis, y_axis, pos))
	draw_string(draw_font, Vector2.ZERO, line_text, color)
	if bold:
		#same thickening as before: 5% of the size, at least 0.6 screen pixel
		#(times _bold_scale: thinner for the traits line)
		draw_string(draw_font, Vector2(max(0.6 / k, font.size * 0.05) * _bold_scale / fx, 0), line_text, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)

#UI 4-3-4b: the traits line (small bold italic) is thickened less: at the
#card's size (1x) its Korean glyphs ran together with the full thickening
const TRAITS_BOLD_SCALE := 0.6
var _bold_scale := 1.0

#a text drawn smaller than this part of its reference size uses a font of
#its screen size (see _draw_text)
const DISPLAY_FONT_BELOW := 0.75
const MIN_DISPLAY_PX := 5
var _display_fonts := {}
func _display_font(pixel_size: int) -> DynamicFont:
	if !_display_fonts.has(pixel_size):
		var font = DynamicFont.new()
		font.font_data = load(FONT_PATH)
		font.size = pixel_size
		font.use_filter = true
		_display_fonts[pixel_size] = font
	return _display_fonts[pixel_size]

#screen pixels per local unit of this overlay (card scale, board, window)
func _screen_scale_now() -> float:
	if !is_inside_tree():
		return 0.0
	var scale = get_global_transform_with_canvas().get_scale()
	var window = get_viewport().get_final_transform().get_scale()
	return abs(scale.x) * abs(window.x)

#the screen scale the text was drawn for: drawn again when the card's size
#on the screen changes much (hand card enlarged, closeup copy, board layout)
var _drawn_screen_scale := 0.0
const REDRAW_SCALE_CHANGE := 0.12
func _process(_delta: float) -> void:
	if !is_visible_in_tree():
		return
	var now = _screen_scale_now()
	#(drawn before it was in the tree / on screen)
	if _drawn_screen_scale <= 0.0:
		if now > 0.0:
			update()
		return
	if now > 0.0 and abs(now - _drawn_screen_scale) > _drawn_screen_scale * REDRAW_SCALE_CHANGE:
		update()

#word wrap (card units): lines of runs, each line with its y and each run
#with its x. "\n" starts a new paragraph (extra space: paragraph_gap line).
#Lines next to a keep_out area (e.g. an ally's health) are narrower
func _layout(runs: Array, font: DynamicFont, left: float, right: float, top_y: float, line_height: float, paragraph_gap: float, keep_out: Array) -> Dictionary:
	var lines = [{"y": top_y, "runs": []}]
	var x = 0.0
	for run in runs:
		if run.get("text", "") == "\n":
			lines.append({"y": lines.back()["y"] + line_height * (1.0 + paragraph_gap), "runs": []})
			x = 0.0
			continue
		var width = 0.0
		if run.has("icon"):
			width = font.get_height() * 1.05 / REF_PX_PER_UNIT
		elif run.has("shape"):
			width = font.get_height() * 0.95 * SHAPE_WIDTHS.get(run["shape"], 0.7) / REF_PX_PER_UNIT + 0.5
		else:
			width = _width(font, run["text"])
		if x > 0 and x + width > _line_width(lines.back()["y"], line_height, left, right, keep_out):
			lines.append({"y": lines.back()["y"] + line_height, "runs": []})
			x = 0.0
			if run.get("text", "") == " ":
				continue
		var placed = run.duplicate()
		placed["x"] = x
		placed["width"] = width
		lines.back()["runs"].append(placed)
		x += width
	return {"lines": lines, "bottom": lines.back()["y"] + line_height}

func _line_width(y: float, line_height: float, left: float, right: float, keep_out: Array) -> float:
	var width = right - left
	for area in keep_out:
		if y < area.end.y and y + line_height > area.position.y and area.position.x > left:
			width = min(width, area.position.x - 2 - left)
	return width

#BBCode -> runs of words / spaces / icons with bold and italic flags.
#[b], [i], resource icons ([mental]...) and shape icons ([per_hero]) are
#handled, other tags dropped (compute_plan() refuses texts with unknown
#icon tags: see _unsupported_tags())
const NO_BREAK_SPACE := "\u00a0"
func _parse_runs(bbcode: String) -> Array:
	#the card text cleanup (CFControlExtended.cleanup_bb_code) turns "→" into "-->"
	bbcode = bbcode.replace("-->", "→")
	var result = []
	var bold = false
	var italic = false
	var current = ""
	var i = 0
	while i < bbcode.length():
		var c = bbcode[i]
		if c == "[":
			var end = bbcode.find("]", i)
			if end > i:
				var tag = bbcode.substr(i + 1, end - i - 1).to_lower()
				if current:
					result.append({"text": current, "bold": bold, "italic": italic})
					current = ""
				match tag:
					"b":
						bold = true
					"/b":
						bold = false
					"i":
						italic = true
					"/i":
						italic = false
					_:
						if RESOURCE_ICONS.has(tag):
							if !_icons.has(tag):
								_icons[tag] = load(RESOURCE_ICONS[tag])
							result.append({"icon": _icons[tag], "bold": bold, "italic": italic})
						elif tag in SHAPE_ICONS:
							result.append({"shape": tag, "bold": bold, "italic": italic})
				i = end + 1
				continue
		if c == " " or c == "\n":
			if current:
				result.append({"text": current, "bold": bold, "italic": italic})
				current = ""
			result.append({"text": c, "bold": bold, "italic": italic})
		elif c == NO_BREAK_SPACE:
			#UI 4-3-5a: a no-break space (U+00A0 in the Korean data, e.g.
			#[[Black Panther]] on 01043a-d) keeps its words on one line: the
			#run isn't split there, and is drawn as a normal space (the
			#font's no-break space has no width)
			current += " "
		else:
			current += c
		i += 1
	if current:
		result.append({"text": current, "bold": bold, "italic": italic})
	return result
