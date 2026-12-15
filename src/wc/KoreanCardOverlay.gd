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
#overlay_bbcode()). boost (UI 4-3-5d, R14): the boost icon ([boost], 02030)
const SHAPE_ICONS := ["per_hero", "boost_star", "boost"]
#width of the shape icons, in icon heights
const SHAPE_WIDTHS := {"per_hero": 0.7, "boost_star": 0.95, "boost": 0.8}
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
#UI 4-3-5d: covers_only: the covers are drawn, not the Korean text (the
#card image generator checks what is left of the English text, see
#english_text_pixels()). last_plan: the plan of the last draw
var covers_only := false
var last_plan := {}
var _fonts := {}
#textures used by _draw() must stay referenced: draw commands only keep
#their RID, a texture freed after _draw() is drawn as nothing
var _icons := {}
#the template being drawn is "rotated" (horizontal cards: see
#KoreanCardLayout): its coordinates are in landscape units
var _rotated := false
#UI 4-3-5d (R16): the card units of the drawn template (Layout.units_for)
var _units := Vector2(300, 419)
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

#the live overlay itself (no generated image shown): also needs the renderer
#to be the one reviewed (KoreanCardLayout.is_live_overlay_approved())
static func is_live_enabled_for(id: String) -> bool:
	return is_enabled_for(id) and Layout.is_live_overlay_approved(id)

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
	return max(art.rect_size.x / _units.x, art.rect_size.y / _units.y)

func _to_local(p: Vector2) -> Vector2:
	var s = _scale()
	var offset = art.rect_position + (art.rect_size - _units * s) / 2.0
	return offset + p * s

func _to_local_rect(r: Rect2) -> Rect2:
	return Rect2(_to_local(r.position), r.size * _scale())

func _to_texture_rect(r: Rect2, texture: Texture) -> Rect2:
	var k = texture.get_size() / _units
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
	#UI 4-3-5d (R18): the flavor's <i>/<b> tags (14 flavors, from the card
	#data) were drawn as letters ("<i>" on the approved 16062a). Only these
	#tags are converted (overlay_bbcode() would also change the flavors'
	#quotes and attributions): a flavor without them stays as it is
	if result.get("flavor", ""):
		result["flavor"] = flavor_bbcode(str(result["flavor"]))
	return result

static func flavor_bbcode(flavor: String) -> String:
	for tag in ["b", "i"]:
		flavor = flavor.replace("<" + tag + ">", "[" + tag + "]").replace("</" + tag + ">", "[/" + tag + "]")
	return flavor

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
	#(a card printed on another type's frame: the printed type, see
	#Layout.CARD_PRINTED_TYPES)
	type_name = Layout.CARD_PRINTED_TYPES.get(card_id, {}).get("type_name", type_name)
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
	var plan = _compute_plan_once(card_data, ko_data, texture, art_filename, false)
	#P11: local restoration (see _restored_patch), only when every other way
	#to do the text box failed (the template, the measured panel, the
	#fallback region) and only for its English text: the same analysis with
	#inpaint_fallback, where no background rows to repeat were found
	var box_error = str(plan["diagnostics"].get("text_box", ""))
	var box_restorable = !plan["box_ok"] and ("text-free rows" in box_error or "touches the frame" in box_error)
	#(the type band: whenever it failed with a Korean type to draw)
	var type_restorable = !plan["type_ok"] and plan["diagnostics"].has("type")
	var title_restorable = !plan["title_ok"] and plan["diagnostics"].has("title") and !card_data.get("is_unique", false)
	if plan["image_ok"] and (box_restorable or type_restorable or title_restorable):
		var restored = _compute_plan_once(card_data, ko_data, texture, art_filename, true)
		var parts = []
		if restored["title_ok"] and restored["analysis"].get("title", {}).get("inpaint", false):
			parts.append("title")
			restored["visual_review"].append("title: English letters taken out by local restoration (P11): check the band")
		if restored["type_ok"] and restored["analysis"]["type_tag"].get("inpaint", false):
			parts.append("type_tag")
			restored["visual_review"].append("type band: English letters taken out by local restoration (P11): check the band")
		#(never worse than the plan without restoration: the box must still be
		#done if it was)
		var type_error = restored["analysis"].get("type_tag", {}).get("restore_error", "") if restored.has("analysis") else ""
		if type_error and plan["diagnostics"].has("type"):
			plan["diagnostics"]["type"] += " (P11 " + type_error + ")"
		if parts and (restored["box_ok"] or !plan["box_ok"]) and !(restored["box_ok"] and restored["analysis"]["text_box"].get("inpaint", false)):
			restored["inpaint"] = PoolStringArray(parts).join(",")
			return restored
		if restored["box_ok"] and restored["analysis"]["text_box"].get("inpaint", false) and _cut_text_at_region(restored, texture):
			#(the plan without restoration, its reason kept)
			plan["diagnostics"]["text_box"] = str(plan["diagnostics"].get("text_box", "")) + " (P11 restoration: the text goes on past the region's edge, cut letters would stay)"
			return plan
		if restored["box_ok"] and restored["analysis"]["text_box"].get("inpaint", false):
			parts.append("text_box")
			restored["inpaint"] = PoolStringArray(parts).join(",")
			restored["visual_review"].append("text box: English letters taken out by local restoration (P11%s): check the background%s" % [", letters touching the frame" if restored["analysis"]["text_box"].get("touching", false) else ", no background rows", " and the frame / art next to the text" if restored["analysis"]["text_box"].get("touching", false) else ""])
			return restored
	return plan

#P11: a restored text box whose text goes on past the region's top or
#bottom edge: the restoration only covers the region, the cut letters' rest
#would stay in English (13031, 32047, 35020: the last line's lower half under
#the region's bottom edge). Measured on the CUT_EDGE_ROWS rows past each
#edge, the region's columns less CUT_SIDE_MARGIN (its corners): cut letters
#are a band of at least CUT_MIN_ROWS rows from the edge, each with ink (under
#0.45) on CUT_INK_MIN..CUT_INK_MAX of the columns, ended by a clean row (ink
#under CUT_CLEAN of them; lighter rows between: the letters' tapering
#ends). The box's border (ink on most columns), halftone
#going on (no clean row) and specks (under CUT_INK_MIN) are no letters
const CUT_EDGE_ROWS := 6
const CUT_SIDE_MARGIN := 12
const CUT_MIN_ROWS := 2
const CUT_INK_MIN := 0.08
const CUT_INK_MAX := 0.4
const CUT_CLEAN := 0.02
func _cut_text_at_region(restored: Dictionary, texture: Texture) -> bool:
	var image: Image = texture.get_data() if texture else null
	if !image:
		return false
	var region: Rect2 = restored["template"]["text_box"]["region"]
	var was_rotated = _rotated
	var was_units = _units
	_rotated = restored["template"].get("rotated", false)
	_units = Layout.units_for(restored["template"])
	var x0 = int(region.position.x) + CUT_SIDE_MARGIN
	var x1 = int(region.end.x) - CUT_SIDE_MARGIN
	var cut = false
	image.lock()
	for step in [1, -1]:
		var start = int(region.end.y) if step == 1 else int(region.position.y) - 1
		var band = 0
		for k in CUT_EDGE_ROWS:
			var y = start + step * k
			var ink = 0
			for x in range(x0, x1):
				if _template_lum(image, texture, x, y) < 0.45:
					ink += 1
			var share = float(ink) / max(1, x1 - x0)
			if share >= CUT_INK_MIN and share <= CUT_INK_MAX and band == k:
				band += 1
			elif share < CUT_CLEAN and band >= CUT_MIN_ROWS:
				cut = true
				break
			elif share < CUT_INK_MIN and band >= CUT_MIN_ROWS:
				#(the letters' tapering bottoms before the clean row: 32047)
				continue
			else:
				break
		if cut:
			break
	image.unlock()
	_rotated = was_rotated
	_units = was_units
	return cut

#luminance of the card image at a template point (image locked)
func _template_lum(image: Image, texture: Texture, x: float, y: float) -> float:
	var t = _to_texture_rect(_card_rect(Rect2(x, y, 1, 1)), texture)
	var p = (t.position + t.size / 2.0).floor()
	if p.x < 0 or p.y < 0 or p.x >= image.get_width() or p.y >= image.get_height():
		return 1.0
	var c = image.get_pixelv(p)
	return (c.r + c.g + c.b) / 3.0

func _compute_plan_once(card_data: Dictionary, ko_data: Dictionary, texture: Texture, art_filename: String, inpaint: bool) -> Dictionary:
	var plan = {"diagnostics": {}, "untranslated": [], "kept_english": [], "image_ok": false,
			"title_ok": false, "type_ok": false, "traits_ok": false, "box_ok": false,
			#UI 4-3-5d: what the analysis can't rule out (English left outside the
			#covers): the card needs a visual review, never shown as checked
			"visual_review": []}
	#only over English card images (images_fr, images_es... are printed in
	#their language, and a Korean image would need no overlay)
	if art_filename and !("Sets/images/" in art_filename):
		plan["diagnostics"]["image"] = "not an English card image: " + str(art_filename)
		return plan
	var template = Layout.get_template(card_id, card_data.get("type_code", ""), Layout.template_variant(card_data))
	if !template:
		plan["diagnostics"]["image"] = "no template for type " + str(card_data.get("type_code", ""))
		return plan
	if inpaint:
		template = template.duplicate()
		#(titles: not on unique cards, their star is no letter to take out)
		for key in ["text_box", "text_box_fallback", "type_tag"] + ([] if card_data.get("is_unique", false) else ["title"]):
			if template.has(key):
				template[key] = template[key].duplicate()
				template[key]["inpaint_fallback"] = true
	#UI 4-3-5d: frames measured on the card itself (main schemes, see
	#KoreanCardLayout.adapt_template()). Used when its text box can be done;
	#else the template as it is (never worse than before)
	var adapted = Layout.adapt_template(card_id, texture, template)
	if adapted.has("panel_adapted"):
		var adapted_plan = _plan_with_template(card_data, ko_data, texture, adapted, plan.duplicate(true))
		if adapted_plan["box_ok"]:
			adapted_plan["panel_adapted"] = adapted["panel_adapted"]
			return adapted_plan
	#UI 4-3-5d (R2): text_box_fallback: the region used before it was widened
	#(main schemes: art reaching into the panel next to short text, 01097b),
	#tried only when the template's own text box can't be done
	if template.has("text_box_fallback"):
		var first = _plan_with_template(card_data, ko_data, texture, template, plan.duplicate(true))
		if first["box_ok"]:
			return first
		var narrow = template.duplicate()
		narrow["text_box"] = template["text_box_fallback"]
		for key in ["ability_style", "flavor_style"]:
			if template.has(key + "_fallback"):
				narrow[key] = template[key + "_fallback"]
		var second = _plan_with_template(card_data, ko_data, texture, narrow, plan.duplicate(true))
		if second["box_ok"]:
			second["text_box_fallback"] = true
			return second
		return first
	return _plan_with_template(card_data, ko_data, texture, template, plan)

func _plan_with_template(card_data: Dictionary, ko_data: Dictionary, texture: Texture, template: Dictionary, plan: Dictionary) -> Dictionary:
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
	#UI 4-3-5d (R7): wrap_left_frame: a frame part reaching only a little into
	#the text's left edge (the attachments' ATK / SCH badge, to u ~58, the
	#text from u 56) no longer ends the text above it on the whole width:
	#the lines beside it start right of it (keep_out, see _layout). It cut
	#3-4 lines off the attachments' boxes (60 "too long")
	if template.get("wrap_left_frame", 0) and box.get("frame", []):
		box = box.duplicate()
		var left = template["ability_style"]["left"]
		var right = template["ability_style"]["right"]
		var wrapped = []
		for r in box["frame"]:
			#also at the right edge (the boost star's corner, u 265-281 from
			#v 366 on 16096): the lines beside it are narrower (_line_width)
			#UI 4-3-5d: and the narrow pieces near the right edge ending inside
			#it (a slanted border's steps, u 267-273 v 225-233 on 27103: they
			#ended the text at v 224, nothing fitted)
			if (r.position.x < left and r.end.x <= left + template["wrap_left_frame"]) or (r.position.x >= right - 18 and (r.end.x > right or r.size.x <= 22)):
				wrapped.append(r)
		box["keep_out"] = box.get("keep_out", []) + wrapped
		box["wrapped_frame"] = wrapped
		analysis = analysis.duplicate()
		analysis["text_box"] = box
		plan["analysis"] = analysis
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
		#UI 4-3-5d: a rule line printed on the card that the card data
		#doesn't have (print_differences printed_rule_lines, 45078: the line
		#above the boost ability): the data is checked as printed, and the
		#Korean image text gets the line before its boost ability (image
		#only: the card data and its Korean entry are unchanged)
		var printed_rules = int(print_differences(card_id).get("printed_rule_lines", -1))
		if printed_rules >= 0 and printed_rules != int(english_tags.y):
			english_tags.y = printed_rules
			if printed_rules == 1 and texts["ability"].count("[hr]") == 0 and texts["ability"].count("[boost_star]") == 1:
				var at = texts["ability"].find("[boost_star]")
				texts["ability"] = texts["ability"].substr(0, at) + "[hr]" + texts["ability"].substr(at)
		var korean_tags = _boost_tags(texts["ability"], false)
		if english_tags != korean_tags:
			box_ok = false
			diag["text_box"] = "boost icons / rule lines: the card data has %d [star], %d <hr />, the Korean text %d, %d" % [english_tags.x, english_tags.y, korean_tags.x, korean_tags.y]
		elif int(korean_tags.y) != box.get("rules", []).size():
			box_ok = false
			diag["text_box"] = "%d rule line(s) in the card data, %d found on the image" % [korean_tags.y, box.get("rules", []).size()]
	if box_ok and box.get("rules", []):
		var rule_diag = diag.duplicate()
		box_ok = _plan_rule_box(plan, texts, template, box, has_flavor, has_traits and !traits_band)
		#P10: failed with the traits line in a paragraph of its own: once more
		#with the first paragraph's first line as the traits line (04101: the
		#traits and the first ability line as one cluster, the Korean ability
		#laid out from the second line, "too long")
		if !box_ok and has_traits and !traits_band and !plan.get("traits_split", false):
			var saved = diag.duplicate()
			diag.clear()
			for key in rule_diag:
				diag[key] = rule_diag[key]
			box_ok = _plan_rule_box(plan, texts, template, box, has_flavor, true, true)
			if !box_ok:
				plan.erase("traits_split")
				diag.clear()
				for key in saved:
					diag[key] = saved[key]
	elif box_ok and box.get("graphics", []) and template.get("inline_graphics", false):
		box_ok = _plan_inline_graphics_box(plan, texts, template, box, has_flavor, has_traits and !traits_band)
	elif box_ok and box.get("graphics", []):
		box_ok = _plan_split_box(plan, texts, template, box, has_flavor, has_text)
	elif box_ok:
		var clusters: Array = box["clusters"]
		#at least: traits (unless on their own band), ability (one or more
		#paragraphs), flavor
		var in_box_traits = has_traits and !traits_band
		var expected = int(has_text) + int(in_box_traits) + int(has_flavor)
		#UI 4-3-5d (R20): one_cover_paragraphs (main schemes): the Korean
		#flavor and rules are laid out from the first English line, under one
		#cover down to the last: their paragraphs needn't be told apart (the
		#flavor is 9-10 rows above the rules on 02005a, 16083b: under the gap
		#threshold, 53 faces). All the panel's text is still measured (the
		#region is the whole panel, outside_text_check for the rest)
		if template.get("one_cover_paragraphs", false) and !in_box_traits:
			expected = min(expected, 1)
		var simple = _plan_simple_box(plan, texts, template, box, clusters, expected, in_box_traits)
		#UI 4-3-5d/e (P10), only when the box can't be done as measured:
		#1. the traits line printed close to the first ability paragraph (one
		#cluster: the Korean ability was laid out from the next paragraph, or
		#too few paragraphs found): its first text line is the traits line
		#2. frame parts reaching only a little into the text's edges (a slanted
		#corner, a crack: they ended the Korean text at their top) are kept
		#out of the lines beside them (_wrap_edge_frame) instead
		if !simple["ok"] and in_box_traits and clusters:
			var split = _split_first_line(clusters[0], box.get("ink_runs", []))
			if split:
				var again = _plan_simple_box(plan, texts, template, box, [split[0], split[1]] + clusters.slice(1, clusters.size() - 1), expected, true)
				again["traits_split"] = true
				if again["ok"]:
					simple = again
				elif again.get("reached_fit", false) and !simple.get("reached_fit", false):
					simple = again
		if !simple["ok"] and simple.get("reached_fit", false) and box.get("frame", []):
			var wrapped_box = _wrap_edge_frame(box, template["ability_style"])
			if wrapped_box:
				var again = _plan_simple_box(plan, texts, template, wrapped_box, simple["clusters"], expected, in_box_traits)
				if again["ok"]:
					again["frame_wrapped"] = wrapped_box["wrapped_frame"].size()
					again["traits_split"] = simple.get("traits_split", false)
					simple = again
					box = wrapped_box
					var wrapped_analysis = plan["analysis"].duplicate()
					wrapped_analysis["text_box"] = box
					plan["analysis"] = wrapped_analysis
		if !simple["ok"]:
			box_ok = false
			diag["text_box"] = simple["error"]
			if simple.has("fit"):
				plan["fit"] = simple["fit"]
		else:
			plan["has_traits"] = in_box_traits
			plan["traits_rect"] = simple["clusters"][0] if in_box_traits else Rect2()
			plan["fit"] = simple["fit"]
			plan["box_cover"] = simple["cover"]
			for key in ["traits_split", "frame_wrapped", "paragraphs_from_lines"]:
				if simple.get(key, false):
					plan[key] = simple[key]
	if box_ok:
		_tighten_covers(plan, box)
		if box.get("slant_ink", false):
			plan["visual_review"].append("text box: English ink at the slanted left frame (covers widened to it: check the left edge)")
	plan["box_ok"] = box_ok
	return plan

#the text box without pictures or rule lines: traits (in the box), ability
#from the first paragraph after them, flavor after it, under one cover.
#{"ok", "clusters", "fit", "cover", "error"}; reached_fit: the paragraphs
#were found (the text was laid out)
func _plan_simple_box(plan: Dictionary, texts: Dictionary, template: Dictionary, box: Dictionary, clusters: Array, expected: int, in_box_traits: bool) -> Dictionary:
	var result = {"ok": false, "clusters": clusters}
	if clusters.size() < expected:
		#UI 4-3-5d/e (P10): paragraphs printed closer than the gap rows (the
		#flavor right under the ability: 32082, 25011): enough text lines for
		#the parts after the traits (the traits line its own paragraph). The
		#parts are laid out in the data's order anyway: only the ability's top
		#is taken from the image
		var after = clusters.slice(int(in_box_traits), clusters.size() - 1) if clusters.size() > int(in_box_traits) else []
		if !after or _lines_in(after, plan["analysis"]["text_box"].get("ink_runs", [])) < expected - int(in_box_traits):
			result["error"] = "%d paragraphs found, at least %d expected (paragraphs too close?)" % [clusters.size(), expected]
			return result
		result["paragraphs_from_lines"] = true
	result["reached_fit"] = true
	var ability_rect: Rect2 = clusters[int(in_box_traits)]
	#never over a frame part (frame_components; none on other frames)
	var bottom_limit = _frame_limit(box, template["ability_style"], ability_rect.position.y, template["text_box"]["region"].end.y - 2)
	var fit = _fit_text(texts, template, ability_rect.position.y, bottom_limit, box.get("text_keep_out", box["keep_out"]))
	result["fit"] = fit
	if !fit["ok"]:
		result["error"] = "Korean text too long, even at the minimum font size"
		return result
	var top = ability_rect.position.y
	if in_box_traits and texts["traits"]:
		top = clusters[0].position.y
	var bottom = clusters.back().end.y
	result["cover"] = Rect2(box["left"], top - 2, box["width"], bottom - top + 4)
	result["ok"] = true
	return result

#P10: the text lines (KoreanCardLayout ink_runs) inside some paragraphs
static func _lines_in(clusters: Array, runs: Array) -> int:
	var n = 0
	for r in runs:
		for c in clusters:
			if r.x >= c.position.y and r.y <= c.end.y - 1:
				n += 1
				break
	return n

#P10: a paragraph's first text line and the rest of it: [line, rest], [] if
#it holds one line only or its first line is not one line high (4 to
#FIRST_LINE_MAX_ROWS rows: the traits line, bold capitals, 7-10 rows)
const FIRST_LINE_MAX_ROWS := 12
static func _split_first_line(cluster: Rect2, runs: Array) -> Array:
	var inside = []
	for r in runs:
		if r.x >= cluster.position.y and r.y <= cluster.end.y - 1:
			inside.append(r)
	if inside.size() < 2:
		return []
	var first: Vector2 = inside[0]
	var rows = first.y - first.x + 1
	#(the cluster may start a few rows higher: a border or crack at its side)
	if rows < 4 or rows > FIRST_LINE_MAX_ROWS or first.x > cluster.position.y + 10:
		return []
	var rest_top = inside[1].x
	return [Rect2(cluster.position.x, first.x, cluster.size.x, rows),
			Rect2(cluster.position.x, rest_top, cluster.size.x, cluster.end.y - rest_top)]

#P10: frame parts reaching at most EDGE_WRAP units into the text's left or
#right edge (a slanted corner, a crack ornament: 60112 u 269-280 v 265-290,
#27117b u 273-280) end the Korean text at their top (_frame_limit): kept
#out of the lines beside them instead (narrower lines, 2 units from them),
#like wrap_left_frame. They stay holes in the covers (never covered).
#A copy of the box ({} when no part is wrapped)
const EDGE_WRAP := 24.0
static func _wrap_edge_frame(box: Dictionary, style: Dictionary) -> Dictionary:
	var wrapped = box.get("wrapped_frame", []).duplicate()
	var layout_out = []
	for r in box.get("frame", []):
		if r in wrapped or r.end.x <= style["left"] or r.position.x >= style["right"]:
			continue
		if r.position.x <= style["left"] + 2 and r.end.x - style["left"] <= EDGE_WRAP:
			wrapped.append(r)
			#(from left of the text's edge: a line indent, see _line_indent)
			layout_out.append(Rect2(min(r.position.x, style["left"] - 1), r.position.y, r.end.x - min(r.position.x, style["left"] - 1), r.size.y))
		elif r.end.x >= style["right"] - 2 and style["right"] - r.position.x <= EDGE_WRAP and r.position.x > style["left"]:
			wrapped.append(r)
			layout_out.append(r)
	if !layout_out:
		return {}
	var result = box.duplicate()
	result["wrapped_frame"] = wrapped
	result["text_keep_out"] = box.get("text_keep_out", box.get("keep_out", [])) + layout_out
	return result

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
	#P10: the ability and the flavor printed closer than the gap rows (04108,
	#36032): enough text lines above the picture for them
	if above.size() < expected_above and (!above or _lines_in(above, box.get("ink_runs", [])) < expected_above):
		diag["text_box"] = "%d paragraph(s) printed above the picture, at least %d expected" % [above.size(), expected_above]
		return false
	if above.size() < expected_above:
		plan["paragraphs_from_lines"] = true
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

#UI 4-3-5d (inline_graphics): an icon printed between the paragraphs
#(Galactic Artifacts 16124, Jormungand 21189b...). Never covered (its rows,
#full width, are a hole in the covers). The Korean paragraphs go where the
#English ones are printed: as many above the icon as English paragraphs
#(traits left out) above it, the others under it; both blocks the same size
func _plan_inline_graphics_box(plan: Dictionary, texts: Dictionary, template: Dictionary, box: Dictionary, has_flavor: bool, in_box_traits: bool) -> bool:
	var diag = plan["diagnostics"]
	var graphics: Array = box["graphics"]
	if graphics.size() != 1:
		diag["text_box"] = "%d pictures in the text box: not supported" % graphics.size()
		return false
	var picture: Rect2 = graphics[0]
	var region: Rect2 = template["text_box"]["region"]
	var above = []
	var below = []
	for c in box["clusters"]:
		if c.end.y < picture.position.y:
			above.append(c)
		elif c.position.y > picture.end.y:
			below.append(c)
	var paragraphs = Array(texts["ability"].split("\n")) if texts["ability"] else []
	#P10: traits line and first paragraph as one cluster (see _split_first_line)
	if in_box_traits and above.size() == 1:
		var split = _split_first_line(above[0], box.get("ink_runs", []))
		if split:
			above = split
			plan["traits_split"] = true
	var n_above = above.size() - int(in_box_traits)
	#under the picture: more paragraphs, nothing, or only the flavor
	var flavor_below = has_flavor and below.size() == 1 and paragraphs.size() == n_above
	if !below:
		n_above = paragraphs.size()
	if n_above < 1 or (below and !flavor_below and paragraphs.size() < n_above + 1) or (has_flavor and !flavor_below):
		diag["text_box"] = "picture: %d paragraph(s) above (traits %s), %d under, %d Korean paragraph(s)" % [above.size(), str(in_box_traits), below.size(), paragraphs.size()]
		return false
	plan["has_traits"] = in_box_traits
	plan["traits_rect"] = above[0] if in_box_traits else Rect2()
	var first: Rect2 = above[int(in_box_traits)]
	var upper = {"ability": PoolStringArray(paragraphs.slice(0, n_above - 1)).join("\n"), "flavor": ""}
	var lower = {"ability": PoolStringArray(paragraphs.slice(n_above, paragraphs.size() - 1)).join("\n") if n_above < paragraphs.size() else "",
			"flavor": texts["flavor"] if flavor_below else ""}
	var style = template["ability_style"]
	var keep_out = box["keep_out"]
	var limit = _frame_limit(box, style, first.position.y, picture.position.y - 3)
	var fit = _fit_text(upper, template, first.position.y, limit, keep_out)
	var fit2 = {}
	var limit2 = 0.0
	if below and (lower["ability"] or lower["flavor"]):
		limit2 = _frame_limit(box, style, below[0].position.y, region.end.y - 2)
		fit2 = _fit_text(lower, template, below[0].position.y, limit2, keep_out)
	if fit2 and fit["ok"] and fit2["ok"] and fit["size"] != fit2["size"]:
		var size = min(fit["size"], fit2["size"])
		fit = _fit_text(upper, template, first.position.y, limit, keep_out, size)
		fit2 = _fit_text(lower, template, below[0].position.y, limit2, keep_out, size)
	plan["fit"] = fit
	if fit2:
		plan["fit2"] = fit2
	for part in [[fit, "above"], [fit2, "under"]]:
		if part[0] and !part[0]["ok"]:
			diag["text_box"] = "Korean text too long, even at the minimum font size (%s the picture)" % part[1]
			return false
	var top = plan["traits_rect"].position.y if in_box_traits and texts["traits"] else first.position.y
	plan["box_cover"] = Rect2(box["left"], top - 2, box["width"], above.back().end.y - top + 4)
	if below:
		plan["box_cover2"] = Rect2(box["left"], below[0].position.y - 2, box["width"], below.back().end.y - below[0].position.y + 4)
	plan["inline_bands"] = [Rect2(region.position.x - 40, picture.position.y - 2, region.size.x + 80, picture.size.y + 4)]
	return true

#text box with rule lines (the line above a boost ability: <hr /> in the
#card data, found on the image by KoreanCardLayout rule_lines). The Korean
#text is cut at its [hr] tags (as many as the rule lines: checked by
#compute_plan()); each part is laid out between the lines, where its
#printed English paragraphs are, all parts with the same font size. The
#lines themselves are never covered: the printed line stays. Traits (on
#attachments) are the first paragraph above the first line. UI 4-3-5d
#(R15): flavor text is printed under the last part (after the boost
#ability: 04131, 45070, 56184... all 17 measured), or above the first one
#with flavor_first: it is laid out with that part
func _plan_rule_box(plan: Dictionary, texts: Dictionary, template: Dictionary, box: Dictionary, has_flavor: bool, in_box_traits: bool, force_split := false) -> bool:
	var diag = plan["diagnostics"]
	var rules: Array = box["rules"]
	#UI 4-3-5d: a picture too (a side scheme's icon between its paragraphs,
	#21068, 32157: 11 faces refused): it becomes a keep_out area of a copy
	#of the box (2 units margin): the Korean lines go around it (_layout)
	#and the covers leave it as printed (holes)
	if box.get("graphics", []):
		box = box.duplicate()
		box["keep_out"] = box.get("keep_out", []) + Layout._grown(box["graphics"], 2)
		var analysis = plan["analysis"].duplicate()
		analysis["text_box"] = box
		plan["analysis"] = analysis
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
	#P10: the traits line printed close to the first paragraph (one cluster
	#above the first line: "0 English paragraph(s)", 16118, 04116): its first
	#text line is the traits line (see _split_first_line)
	if in_box_traits and groups[0] and (groups[0].size() == 1 or force_split):
		var split = _split_first_line(groups[0][0], box.get("ink_runs", []))
		if split:
			groups[0] = split + groups[0].slice(1, groups[0].size() - 1)
			plan["traits_split"] = true
	plan["has_traits"] = in_box_traits and texts["traits"] != ""
	plan["traits_rect"] = groups[0][0] if in_box_traits and groups[0] else Rect2()
	if in_box_traits and !texts["traits"]:
		diag["text_box"] = "traits not translated"
		return false
	var style = template["ability_style"]
	var region_bottom = template["text_box"]["region"].end.y - 2
	var tops = []
	var limits = []
	var flavor_part = -1
	if has_flavor:
		flavor_part = 0 if template.get("flavor_first", false) else parts.size() - 1
	#P10: a part with neither English text nor Korean text (a side scheme's
	#icon above the line over its boost ability, printed_rule_lines: 02009,
	#16111) has nothing to hide or draw: left out
	var skipped = []
	for i in parts.size():
		var text_clusters = groups[i].slice(1, groups[i].size() - 1) if i == 0 and in_box_traits else groups[i]
		if !text_clusters and !parts[i] and !(i == 0 and in_box_traits) and i != flavor_part:
			skipped.append(i)
			tops.append(0.0)
			limits.append(0.0)
			continue
		if !text_clusters or !parts[i]:
			diag["text_box"] = "part %d of the text (around the rule lines): %d English paragraph(s), Korean text %s" % [i + 1, text_clusters.size(), "present" if parts[i] else "empty"]
			return false
		tops.append(text_clusters[0].position.y)
		var limit = rules[i].position.y - 3 if i < rules.size() else region_bottom
		limits.append(_frame_limit(box, style, text_clusters[0].position.y, limit))
	var fits = []
	var size = 0.0
	var sized = false
	for i in parts.size():
		if i in skipped:
			fits.append({})
			continue
		var fit = _fit_text({"ability": parts[i], "flavor": texts["flavor"] if i == flavor_part else ""}, template, tops[i], limits[i], box["keep_out"])
		if !fit["ok"]:
			diag["text_box"] = "Korean text too long, even at the minimum font size (part %d, between the rule lines)" % (i + 1)
			return false
		size = fit["size"] if !sized else min(size, fit["size"])
		sized = true
		fits.append(fit)
	if skipped:
		var kept_fits = []
		var kept_parts = []
		for i in parts.size():
			if !(i in skipped):
				kept_fits.append(fits[i])
				kept_parts.append(i)
		var kept_covers = []
		for i in kept_parts:
			var kept_g: Array = groups[i]
			kept_covers.append(Rect2(box["left"], kept_g[0].position.y - 2, box["width"], kept_g.back().end.y - kept_g[0].position.y + 4))
		for j in kept_fits.size():
			var i = kept_parts[j]
			if kept_fits[j]["size"] != size:
				kept_fits[j] = _fit_text({"ability": parts[i], "flavor": texts["flavor"] if i == flavor_part else ""}, template, tops[i], limits[i], box["keep_out"], size)
		plan["fit"] = kept_fits[0]
		plan["extra_fits"] = kept_fits.slice(1, kept_fits.size() - 1)
		plan["box_cover"] = kept_covers[0]
		plan["extra_covers"] = kept_covers.slice(1, kept_covers.size() - 1)
		plan["rule_parts_skipped"] = skipped.size()
		return true
	#same size for every part: the smallest one
	for i in parts.size():
		if fits[i]["size"] != size:
			fits[i] = _fit_text({"ability": parts[i], "flavor": texts["flavor"] if i == flavor_part else ""}, template, tops[i], limits[i], box["keep_out"], size)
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
	var wrapped = box.get("wrapped_frame", [])
	for r in box.get("frame", []):
		if r.end.x <= style["left"] or r.position.x >= style["right"] or r.end.y <= top_y:
			continue
		if r in wrapped:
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
	last_plan = plan
	if !plan["image_ok"]:
		_report_diagnostics()
		return
	var texture = art.texture
	var template = plan["template"]
	var analysis = plan["analysis"]
	var texts = plan["texts"]
	_rotated = template.get("rotated", false)
	_units = Layout.units_for(template)

	#1. hide the English text
	_restored_areas = []
	if plan["title_ok"]:
		if analysis["title"].get("inpaint", false):
			#P11: the title's letters restored (never on unique cards: their
			#star stays, see _compute_plan_once)
			_draw_restored(texture, [analysis["title"]["cover"]], analysis["title"].get("holes", []), analysis["title"]["dark_text"], _band_along(analysis["title"]))
		else:
			_cover_stretch(texture, _title_for(analysis["title"], card_data.get("is_unique", false)))
	if plan["type_ok"]:
		if analysis["type_tag"].get("inpaint", false):
			#P11: the band's letters restored (see Layout._restorable_band)
			#(filled along the band: across the texture's rows, down its
			#columns for rotated templates)
			_draw_restored(texture, [analysis["type_tag"]["cover"]], analysis["type_tag"].get("holes", []), analysis["type_tag"]["dark_text"], _band_along(analysis["type_tag"]))
		else:
			_cover_stretch(texture, analysis["type_tag"])
	if plan["traits_ok"]:
		_cover_stretch(texture, analysis["traits"])
	if plan["box_ok"]:
		var box = analysis["text_box"]
		#frame parts (frame_components) are never covered
		#rule lines (boost abilities) are never covered either: the printed
		#line stays
		var holes = box["keep_out"] + plan.get("inline_bands", []) + box.get("frame", []) + Layout._grown(box.get("rules", []), 1)
		var mirror = box.get("source_mirror", false)
		var bounds: Vector2 = plan.get("cover_bounds", Vector2(-INF, INF))
		var covers = [plan["box_cover"]] + ([plan["box_cover2"]] if plan.has("box_cover2") else []) + plan.get("extra_covers", [])
		if box.get("inpaint", false):
			#P11: no rows repeated: the letters themselves are restored
			_draw_restored(texture, covers, _restore_holes(plan, box), template["text_box"]["ink"] == "dark")
		else:
			_levels = box.get("row_levels", [])
			_levels_top = box.get("levels_top", 0.0)
			_spans = box.get("paper_spans", [])
			for cover in covers:
				_draw_cover(texture, cover, box["source_rows"], holes, mirror, bounds)
			_levels = []
			_spans = []
	if covers_only:
		return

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
			#UI 4-3-5d (R15): the flavor laid out with the last part
			if extra.get("flavor_layout", {}):
				_draw_lines(extra["flavor_layout"], _ref_font(extra["flavor_size"]), template["flavor_style"]["left"], template["flavor_style"]["color"])
	_report_diagnostics()

#
# P11: local restoration (inpainting) of the English letters
#
#Used where no clean background can be repeated over the text (no text-free
#rows: text filling the box, a textured or watermarked background). Only the
#letters change; the background, its gradient, texture, watermark, the
#frame and the pictures around them stay as printed:
#1. the background of each pixel is estimated without the letters: a grey
#   closing (dark letters: the brightest value within RESTORE_RADIUS, then
#   the darkest of those) takes out every stroke narrower than
#   2 * RESTORE_RADIUS + 1 pixels; wider shapes (watermarks, rays, art) stay
#2. letter pixels: darker than that background by RESTORE_DELTA (light
#   letters: lighter), and their anti-aliased edge (1 pixel around them)
#3. each letter pixel gets the colours of the nearest non-letter pixels left,
#   right, above and under it (within RESTORE_REACH), weighted by 1 / d^2:
#   the background's gradient and colour go on through the letter
#Holes (frame parts, rule lines, pictures, keep_out) are never changed and
#never used as colours. The result is a patch of the card image drawn over
#the cover area (the image file is never changed)
const RESTORE_RADIUS := 3
const RESTORE_DELTA := 0.08
#the letters' anti-aliased edge and JPEG ringing: pixels around them
const RESTORE_EDGE := 2
const RESTORE_REACH := 16
const RESTORE_PASSES := 3
const RESTORE_MARGIN := 4
#what is left of the letters after the restoration (see
#restored_letter_pixels()): a letter pixel still dark as ink (the
#generator's own rule, CardImageGenerator: under 0.45) or still darker than
#the restored background around it by RESTORE_RESIDUE_DELTA (a visible
#ghost of the letter, also on darker backgrounds)
const RESTORE_RESIDUE_DELTA := 0.12
const RESTORE_RESIDUE_LIGHT := 0.72
const RESTORE_RESIDUE_DARK := 0.45
var _restored := {}
#[[texture rect, dark letters, holes (texture rects)]...] of the last draw
var _restored_areas := []

#the parts never changed by the restoration: keep_out, inline pictures,
#rule lines and pictures (2 units), and the frame parts. Letters touching
#the frame (box "touching") are part of its components: the frame pixels
#inside the text's lines (1 unit around them) are left to the letter mask
#there (the frame's thin lines are kept by _drop_lines, its wide parts are
#no letters)
func _restore_holes(plan: Dictionary, box: Dictionary) -> Array:
	var holes = box["keep_out"] + plan.get("inline_bands", []) + Layout._grown(box.get("rules", []), 1) + Layout._grown(box.get("graphics", []), 2)
	var lines = Layout._grown(box.get("clusters", []), 1)
	for r in box.get("frame", []):
		var in_line = false
		if box.get("touching", false):
			for c in lines:
				if c.intersects(r):
					in_line = true
					break
		if !in_line:
			holes.append(r)
	return holes

#a restored band's fill direction in the texture: along it (across the
#texture's rows; down its columns for vertical bands or rotated templates,
#not both)
func _band_along(band: Dictionary) -> Vector2:
	return Vector2(0, 1) if band.get("vertical", false) != _rotated else Vector2(1, 0)

func _draw_restored(texture: Texture, covers: Array, holes: Array, dark_text: bool, along := Vector2()) -> void:
	var image: Image = texture.get_data()
	if !image:
		return
	var k = texture.get_size() / _units
	var hole_px = []
	for h in holes:
		hole_px.append(_to_texture_rect(_card_rect(h), texture))
	for i in covers.size():
		var t = _to_texture_rect(_card_rect(covers[i]), texture)
		var area = Rect2(floor(t.position.x), floor(t.position.y), ceil(t.end.x) - floor(t.position.x), ceil(t.end.y) - floor(t.position.y)).clip(Rect2(Vector2.ZERO, image.get_size()))
		if area.size.x < 1 or area.size.y < 1:
			continue
		var key = "%s|%s|%s|%s" % [card_id, str(area), str(dark_text), str(along)]
		if !_restored.has(key):
			var patch = restored_patch(image, area, hole_px, dark_text, along)
			var tex = ImageTexture.new()
			tex.create_from_image(patch[0], Texture.FLAG_FILTER)
			_restored[key] = [tex, patch[1]]
		_restored_areas.append([area, dark_text, hole_px, _restored[key][1]])
		#texture pixels -> card units -> local
		var card_area = Rect2(area.position / k, area.size / k)
		if _rotated:
			#(the texture rect of a rotated template's cover: back to the
			#template's units is not needed, _card_rect gave texture space)
			pass
		draw_texture_rect(_restored[key][0], _to_local_rect(card_area), false)

#the restored image of area (texture pixels) of image (see above), and the
#letter pixels found there (area-sized, without their edge): [Image, PoolByteArray]
#along: the fill's direction for a band (its letters fill nearly all its
#rows: colours from above and under them are the band's edge, stripes), both
#ways; Vector2() for all four
static func restored_patch(image: Image, area: Rect2, holes: Array, dark_text: bool, along := Vector2()) -> Array:
	var directions = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
	if along != Vector2():
		directions = [along, -along]
	var x0 = int(max(0, area.position.x - RESTORE_MARGIN))
	var y0 = int(max(0, area.position.y - RESTORE_MARGIN))
	var x1 = int(min(image.get_width(), area.end.x + RESTORE_MARGIN))
	var y1 = int(min(image.get_height(), area.end.y + RESTORE_MARGIN))
	var w = x1 - x0
	var h = y1 - y0
	image.lock()
	var cols = []
	var lum = PoolRealArray()
	lum.resize(w * h)
	var hole = PoolByteArray()
	hole.resize(w * h)
	for y in h:
		for x in w:
			var c = image.get_pixel(x0 + x, y0 + y)
			cols.append(c)
			lum[y * w + x] = (c.r + c.g + c.b) / 3.0
			var p = Vector2(x0 + x + 0.5, y0 + y + 0.5)
			var in_hole = 0
			for r in holes:
				if r.has_point(p):
					in_hole = 1
					break
			hole[y * w + x] = in_hole
	image.unlock()
	var inner = Rect2(area.position.x - x0, area.position.y - y0, area.size.x, area.size.y)
	var bg = _background(lum, w, h, dark_text)
	var core = letter_mask(lum, hole, w, h, inner, dark_text, RESTORE_DELTA, false, bg)
	#straight lines (the box's own border, a frame edge, a bar's edge) are
	#narrow too: kept as printed, never a colour source (they were smeared
	#over by the paper and pulled the dark bar under them into it)
	#(pool arrays are values: both come back)
	var dropped = _drop_lines(core, hole, w, h, lum)
	core = dropped[0]
	hole = dropped[1]
	#only shapes with ink in them are letters: a watermark's grey strokes
	#(the (R) of the resources' V, 21046) and the background's rays are
	#narrow too, but never as dark as the printed text
	core = _inked_shapes(core, lum, w, h, dark_text)
	var mask = _grown_mask(core, hole, w, h, inner, RESTORE_EDGE)
	#later passes change only pixels near the letters
	var allowed = _grown_mask(mask, hole, w, h, inner, 2)
	var ax = int(area.position.x) - x0
	var ay = int(area.position.y) - y0
	#3. fill, in passes: a thick glyph (the boost star, a bold letter wider
	#than the window) keeps a dark middle after the first pass, smaller then:
	#found again on the restored pixels and filled (near the letters only)
	for restore_pass in RESTORE_PASSES:
		if restore_pass > 0:
			bg = _background(lum, w, h, dark_text)
			var again = letter_mask(lum, hole, w, h, inner, dark_text, RESTORE_DELTA, false, bg)
			var left = _zeros(w * h)
			var any = false
			for i in w * h:
				if again[i] and allowed[i]:
					left[i] = 1
					any = true
			if !any:
				break
			var grown = _grown_mask(left, hole, w, h, inner, 1)
			mask = _zeros(w * h)
			for i in w * h:
				if grown[i] and allowed[i]:
					mask[i] = 1
		var filled = {}
		for y in int(area.size.y):
			for x in int(area.size.x):
				var i = (ay + y) * w + ax + x
				if !mask[i]:
					continue
				var sum = Color(0, 0, 0, 0)
				var weight = 0.0
				for d in directions:
					var px = ax + x
					var py = ay + y
					for step in range(1, RESTORE_REACH + 1):
						px += int(d.x)
						py += int(d.y)
						if px < 0 or py < 0 or px >= w or py >= h:
							break
						var j = py * w + px
						if hole[j]:
							break
						#a pixel much darker (lighter) than this one's background
						#is no background for it: a bar, the art, a frame (the
						#dark set bar under the last line was pulled up into it)
						if !mask[j] and ((dark_text and lum[j] < bg[i] - 2.0 * RESTORE_DELTA) or (!dark_text and lum[j] > bg[i] + 2.0 * RESTORE_DELTA)):
							break
						if !mask[j]:
							var wt = 1.0 / float(step * step)
							var c2: Color = cols[j]
							sum = Color(sum.r + c2.r * wt, sum.g + c2.g * wt, sum.b + c2.b * wt, sum.a + c2.a * wt)
							weight += wt
							break
				if weight > 0.0:
					filled[i] = Color(sum.r / weight, sum.g / weight, sum.b / weight, sum.a / weight)
		for i in filled:
			var c3: Color = filled[i]
			cols[i] = c3
			lum[i] = (c3.r + c3.g + c3.b) / 3.0
	var out = Image.new()
	out.create(int(area.size.x), int(area.size.y), false, Image.FORMAT_RGBA8)
	out.lock()
	for y in int(area.size.y):
		for x in int(area.size.x):
			out.set_pixel(x, y, cols[(ay + y) * w + ax + x])
	out.unlock()
	var letters = PoolByteArray()
	letters.resize(int(area.size.x) * int(area.size.y))
	for y in int(area.size.y):
		for x in int(area.size.x):
			letters[y * int(area.size.x) + x] = core[(ay + y) * w + ax + x]
	return [out, letters]

#P11: pixels of the mask on a straight run of at least RESTORE_LINE_ACROSS
#pixels across or RESTORE_LINE_DOWN down (a letter is at most ~10 high and
#its strokes are shorter: letters are 1+ pixel apart) become holes (with 1
#pixel around them), out of the mask
const RESTORE_LINE_ACROSS := 30
const RESTORE_LINE_DOWN := 15
static func _drop_lines(mask: PoolByteArray, hole: PoolByteArray, w: int, h: int, lum: PoolRealArray) -> Array:
	var line = _zeros(w * h)
	for y in h:
		var x = 0
		while x < w:
			if !mask[y * w + x]:
				x += 1
				continue
			var e = x
			while e < w and mask[y * w + e]:
				e += 1
			if e - x >= RESTORE_LINE_ACROSS and _thin_run(mask, w, h, x, e, y, true):
				for i in range(x, e):
					line[y * w + i] = 1
			x = e
	for x in w:
		var y = 0
		while y < h:
			if !mask[y * w + x]:
				y += 1
				continue
			var e = y
			while e < h and mask[e * w + x]:
				e += 1
			if e - y >= RESTORE_LINE_DOWN and _thin_run(mask, w, h, y, e, x, false):
				for i in range(y, e):
					line[i * w + x] = 1
			y = e
	for y in h:
		for x in w:
			if !line[y * w + x]:
				continue
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var nx = x + dx
					var ny = y + dy
					if nx >= 0 and ny >= 0 and nx < w and ny < h:
						hole[ny * w + nx] = 1
						mask[ny * w + nx] = 0
	return [mask, hole]

#a run of the mask (from, to: along a row when across, else a column, at
#other) is a line when it is thin: on 80% of it the mask is at most
#RESTORE_LINE_THICK pixels thick across it (a bold word's letters touching
#each other make long runs too, 6+ pixels thick: 16090's TECHNIQUE stayed)
const RESTORE_LINE_THICK := 3
static func _thin_run(mask: PoolByteArray, w: int, h: int, from: int, to: int, other: int, across: bool) -> bool:
	var thin = 0
	for p in range(from, to):
		var thick = 1
		for step in [-1, 1]:
			var q = other + step
			while (q >= 0 and q < (h if across else w)) and mask[(q * w + p) if across else (p * w + q)]:
				thick += 1
				q += step
		if thick <= RESTORE_LINE_THICK:
			thin += 1
	return thin >= (to - from) * 0.8

#P11: the shapes (8-connected) of the mask with at least one pixel as dark as
#ink (dark letters: under 0.45, light letters: over 0.72, as KoreanCardLayout
#_is_ink); the others are left out
static func _inked_shapes(mask: PoolByteArray, lum: PoolRealArray, w: int, h: int, dark_text: bool) -> PoolByteArray:
	var result = _zeros(w * h)
	var seen = _zeros(w * h)
	for start in w * h:
		if !mask[start] or seen[start]:
			continue
		var shape = [start]
		seen[start] = 1
		var inked = false
		var n = 0
		while n < shape.size():
			var i = shape[n]
			n += 1
			if (dark_text and lum[i] < 0.45) or (!dark_text and lum[i] > 0.72):
				inked = true
			var x = i % w
			var y = i / w
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var nx = x + dx
					var ny = y + dy
					if nx >= 0 and ny >= 0 and nx < w and ny < h:
						var j = ny * w + nx
						if mask[j] and !seen[j]:
							seen[j] = 1
							shape.append(j)
		if inked:
			for i in shape:
				result[i] = 1
	return result

#a byte array of n zeros (resize() leaves the new bytes undefined)
static func _zeros(n: int) -> PoolByteArray:
	var result = PoolByteArray()
	result.resize(n)
	for i in n:
		result[i] = 0
	return result

#a mask grown by n pixels (8 neighbours, n times), inside inner, holes left out
static func _grown_mask(mask: PoolByteArray, hole: PoolByteArray, w: int, h: int, inner: Rect2, n: int) -> PoolByteArray:
	var result = mask
	for _step in n:
		var grown = PoolByteArray()
		grown.resize(w * h)
		for y in h:
			for x in w:
				var i = y * w + x
				var on = result[i]
				if !on and x >= int(inner.position.x) and x < int(inner.end.x) and y >= int(inner.position.y) and y < int(inner.end.y) and !hole[i]:
					for dy in [-1, 0, 1]:
						for dx in [-1, 0, 1]:
							var nx = x + dx
							var ny = y + dy
							if nx >= 0 and ny >= 0 and nx < w and ny < h and result[ny * w + nx]:
								on = 1
				grown[i] = on
		result = grown
	return result

#1-2 above: the letter pixels (1) of the buffer, inside inner (buffer
#coordinates), holes left out. delta: how much darker (lighter) than the
#background a letter pixel is
static func letter_mask(lum: PoolRealArray, hole: PoolByteArray, w: int, h: int, inner: Rect2, dark_text: bool, delta: float, with_edge := true, bg := PoolRealArray()) -> PoolByteArray:
	if bg.size() != w * h:
		bg = _background(lum, w, h, dark_text)
	var core = PoolByteArray()
	core.resize(w * h)
	var ix0 = int(inner.position.x)
	var iy0 = int(inner.position.y)
	var ix1 = int(inner.end.x)
	var iy1 = int(inner.end.y)
	for y in h:
		for x in w:
			var i = y * w + x
			var on = 0
			if x >= ix0 and x < ix1 and y >= iy0 and y < iy1 and !hole[i]:
				if dark_text and lum[i] < bg[i] - delta:
					on = 1
				elif !dark_text and lum[i] > bg[i] + delta:
					on = 1
			core[i] = on
	if !with_edge:
		return core
	#the letters' anti-aliased edge: 1 pixel around them (inside, no hole)
	var mask = PoolByteArray()
	mask.resize(w * h)
	for y in h:
		for x in w:
			var i = y * w + x
			var on = core[i]
			if !on and x >= ix0 and x < ix1 and y >= iy0 and y < iy1 and !hole[i]:
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var nx = x + dx
						var ny = y + dy
						if nx >= 0 and ny >= 0 and nx < w and ny < h and core[ny * w + nx]:
							on = 1
			mask[i] = on
	return mask

#the background without the letters: closing (dark letters) / opening
#(light letters), separable windows
static func _background(lum: PoolRealArray, w: int, h: int, dark_text: bool) -> PoolRealArray:
	var a = _window(lum, w, h, RESTORE_RADIUS, dark_text, true)
	a = _window(a, w, h, RESTORE_RADIUS, dark_text, false)
	a = _window(a, w, h, RESTORE_RADIUS, !dark_text, true)
	return _window(a, w, h, RESTORE_RADIUS, !dark_text, false)

#max (take_max) or min over 2 * radius + 1 pixels of each row (horizontal)
#or column
static func _window(values: PoolRealArray, w: int, h: int, radius: int, take_max: bool, horizontal: bool) -> PoolRealArray:
	var out = PoolRealArray()
	out.resize(w * h)
	for y in h:
		for x in w:
			var best = values[y * w + x]
			for d in range(-radius, radius + 1):
				var nx = x + d if horizontal else x
				var ny = y if horizontal else y + d
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var v = values[ny * w + nx]
				if (take_max and v > best) or (!take_max and v < best):
					best = v
			out[y * w + x] = best
	return out

#P11: letters touching the frame are part of its components: those past
#the measured text lines (TOUCH_REACH units beyond each line's ends, on its
#rows) are not in the restored areas. A letter shape (see _inked_shapes) of
#the English image still there, unchanged, on the render of the covers is
#counted (15004: "ter" of its last line, at the art, stayed)
const TOUCH_REACH := 12
#a letter is at least this many rows high (the frame's edge leaves specks of
#1-3 rows along it)
const TOUCH_MIN_ROWS := 4
func _touching_letters_left(covered: Image, scale: float) -> int:
	if !last_plan.get("box_ok", false) or !last_plan["analysis"]["text_box"].get("touching", false):
		return 0
	var texture = art.texture
	var image: Image = texture.get_data()
	if !image:
		return 0
	var box = last_plan["analysis"]["text_box"]
	var region: Rect2 = last_plan["template"]["text_box"]["region"]
	var count = 0
	for c in box.get("clusters", []):
		#(one row more above and under the line: a letter shape is inside it,
		#an art or frame shape goes on past it, see _contained_shapes)
		var zone = Rect2(c.position.x - TOUCH_REACH, c.position.y - 2, c.size.x + 2 * TOUCH_REACH, c.size.y + 4).clip(region.grow(TOUCH_REACH))
		var t = _to_texture_rect(_card_rect(zone), texture)
		var area = Rect2(floor(t.position.x), floor(t.position.y), ceil(t.size.x), ceil(t.size.y)).clip(Rect2(Vector2.ZERO, image.get_size()))
		var w = int(area.size.x)
		var h = int(area.size.y)
		if w < 3 or h < 3:
			continue
		var before = PoolRealArray()
		before.resize(w * h)
		var after = PoolRealArray()
		after.resize(w * h)
		var none = _zeros(w * h)
		image.lock()
		covered.lock()
		for y in h:
			for x in w:
				var a = image.get_pixel(int(area.position.x) + x, int(area.position.y) + y)
				before[y * w + x] = (a.r + a.g + a.b) / 3.0
				var q = ((area.position + Vector2(x, y)) * scale).floor()
				var b = covered.get_pixelv(q) if q.x < covered.get_width() and q.y < covered.get_height() else Color(1, 1, 1)
				after[y * w + x] = (b.r + b.g + b.b) / 3.0
		image.unlock()
		covered.unlock()
		var inner = Rect2(1, 1, w - 2, h - 2)
		var was = letter_mask(before, none, w, h, inner, true, RESTORE_DELTA, false)
		was = _drop_lines(was, none, w, h, before)[0]
		was = _inked_shapes(was, before, w, h, true)
		was = _contained_shapes(was, w, h, TOUCH_MIN_ROWS)
		var still = letter_mask(after, none, w, h, inner, true, RESTORE_RESIDUE_DELTA, false)
		for i in w * h:
			if was[i] and (still[i] or after[i] < RESTORE_RESIDUE_DARK) and abs(after[i] - before[i]) < 0.05:
				count += 1
	return count

#P11: a restored type band, checked apart from the restoration's own letter
#mask (a letter it missed, e.g. joined to the watermark's stripe across the
#band: 21116's SIDE, is no letter for it either): on the render of the
#covers, the pixels of the text's rows, Layout.RESTORE_BAND_CHECK units past its ends
#(a first or last letter left beside the measured text: 27008's U), unlike
#the band (its median there on the card) by Layout.RESTORE_BAND_CONTRAST
const BAND_LEFT_MIN := 4
const BAND_LEFT_PENALTY := 20
func _band_letters_left(covered: Image, scale: float) -> int:
	var count = 0
	for part in ["title", "type_tag"]:
		var band = last_plan.get("analysis", {}).get(part, {})
		if last_plan.get(part.replace("type_tag", "type") + "_ok", false) and band.get("inpaint", false):
			count += _band_part_letters_left(band, covered, scale)
	return count

func _band_part_letters_left(tag: Dictionary, covered: Image, scale: float) -> int:
	var texture = art.texture
	var image: Image = texture.get_data()
	if !image:
		return 0
	#(Layout._restorable_band's check area: the text's rows, 4 units past
	#its ends)
	var t = _to_texture_rect(_card_rect(tag["check"]), texture)
	var area = Rect2(floor(t.position.x), floor(t.position.y), ceil(t.size.x), ceil(t.size.y)).clip(Rect2(Vector2.ZERO, image.get_size()))
	var values = []
	image.lock()
	for y in int(area.size.y):
		for x in int(area.size.x):
			var c = image.get_pixel(int(area.position.x) + x, int(area.position.y) + y)
			values.append((c.r + c.g + c.b) / 3.0)
	image.unlock()
	if !values:
		return 0
	values.sort()
	var level = values[values.size() / 2]
	var count = 0
	covered.lock()
	for y in int(area.size.y):
		for x in int(area.size.x):
			var q = ((area.position + Vector2(x, y)) * scale).floor()
			if q.x >= covered.get_width() or q.y >= covered.get_height():
				continue
			var b = covered.get_pixelv(q)
			var lum = (b.r + b.g + b.b) / 3.0
			if (tag["dark_text"] and lum < level - Layout.RESTORE_BAND_CONTRAST) or (!tag["dark_text"] and lum > level + Layout.RESTORE_BAND_CONTRAST):
				count += 1
	covered.unlock()
	#a band's letters are small (an S: ~14 pixels): BAND_LEFT_MIN such pixels
	#are a letter left, counted over the generator's limit (20 pixels)
	if count >= BAND_LEFT_MIN:
		count += BAND_LEFT_PENALTY
	return count

#the shapes (8-connected) of a mask not reaching its first or last row, at
#least min_rows high
static func _contained_shapes(mask: PoolByteArray, w: int, h: int, min_rows := 1) -> PoolByteArray:
	var result = _zeros(w * h)
	var seen = _zeros(w * h)
	for start in w * h:
		if !mask[start] or seen[start]:
			continue
		var shape = [start]
		seen[start] = 1
		var inside = true
		var top = h
		var bottom = -1
		var n = 0
		while n < shape.size():
			var i = shape[n]
			n += 1
			var x = i % w
			var y = i / w
			top = min(top, y)
			bottom = max(bottom, y)
			if y == 0 or y == h - 1:
				inside = false
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var nx = x + dx
					var ny = y + dy
					if nx >= 0 and ny >= 0 and nx < w and ny < h:
						var j = ny * w + nx
						if mask[j] and !seen[j]:
							seen[j] = 1
							shape.append(j)
		if inside and bottom - top + 1 >= min_rows:
			for i in shape:
				result[i] = 1
	return result

#P11 residue: letter pixels left in the restored areas of the last draw, on
#a render of the covers (covered: the render, scale: its pixels per texture
#pixel), found with the same detector, more sensitive (RESTORE_RESIDUE_DELTA)
func restored_letter_pixels(covered: Image, scale: float) -> int:
	var count = _touching_letters_left(covered, scale) + _band_letters_left(covered, scale)
	for entry in _restored_areas:
		var area: Rect2 = entry[0]
		var w = int(area.size.x)
		var h = int(area.size.y)
		var lum = PoolRealArray()
		lum.resize(w * h)
		var hole = PoolByteArray()
		hole.resize(w * h)
		covered.lock()
		for y in h:
			for x in w:
				var q = ((area.position + Vector2(x, y)) * scale).floor()
				var c = covered.get_pixelv(q) if q.x < covered.get_width() and q.y < covered.get_height() else Color(1, 1, 1)
				lum[y * w + x] = (c.r + c.g + c.b) / 3.0
				var p = area.position + Vector2(x + 0.5, y + 0.5)
				var in_hole = 0
				for r in entry[2]:
					if r.grow(1).has_point(p):
						in_hole = 1
						break
				hole[y * w + x] = in_hole
		covered.unlock()
		#(the area's outer pixel ring left out: the window there reaches past
		#it). Counted on the letters' own pixels only: a background pattern
		#(rays, a watermark's edge) is not English left
		var mask = letter_mask(lum, hole, w, h, Rect2(1, 1, w - 2, h - 2), entry[1], RESTORE_RESIDUE_DELTA, false)
		#(and a light ghost of the letters: lighter than the restored
		#background around it by as much, 13031's halftone)
		var ghost = letter_mask(lum, hole, w, h, Rect2(1, 1, w - 2, h - 2), !entry[1], RESTORE_RESIDUE_DELTA, false)
		var letters: PoolByteArray = entry[3]
		for i in w * h:
			#(still ink: dark letters under RESTORE_RESIDUE_DARK, light letters
			#over Layout's light ink level 0.72)
			if letters[i] and (mask[i] or ghost[i] or (entry[1] and lum[i] < RESTORE_RESIDUE_DARK) or (!entry[1] and lum[i] > RESTORE_RESIDUE_LIGHT)):
				count += 1
	return count

#UI 4-3-5d: the English text box's ink pixels (texture pixels; dark ink in
#the measured text lines, frame parts (3 units margin: their anti-aliased
#edges), rule lines and pictures left out: they are kept on purpose) of the last draw. [] without a text box cover
func english_text_pixels() -> Array:
	var result = []
	if !last_plan.get("box_ok", false) or !art or !art.texture:
		return result
	#P11: in a restored text box, the restored areas are checked by
	#restored_letter_pixels(); the text's pixels outside them as on any box
	#(13031: its last line's lower half, under the restored area, stayed)
	var restored_rects = []
	if last_plan["analysis"]["text_box"].get("inpaint", false):
		for entry in _restored_areas:
			restored_rects.append(entry[0])
	var texture = art.texture
	var image = texture.get_data()
	if !image:
		return result
	image.lock()
	var box = last_plan["analysis"]["text_box"]
	var holes = []
	for r in box["keep_out"] + last_plan.get("inline_bands", []) + Layout._grown(box.get("frame", []), 3) + Layout._grown(box.get("rules", []), 2) + Layout._grown(box.get("graphics", []), 2):
		holes.append(_to_texture_rect(_card_rect(r), texture).grow(1))
	#(within the template's text columns: the panel's border past them, e.g.
	#a main scheme's line between panel and art, is no text)
	var cols: Vector2 = last_plan["template"]["text_box"].get("ink_columns", Vector2(-INF, INF))
	for c in box.get("cover_clusters", box.get("clusters", [])):
		var grown: Rect2 = c.grow(2)
		var x0 = max(grown.position.x, cols.x - 6)
		#UI 4-3-5d: never left of the text box region (the attachments' left
		#border, u 44-47, teal next to a dotted halftone: light enough to
		#break into short runs the straight-line rule misses; 50 "residue"
		#pixels on 16110, no English there: text out of the region is
		#refused by the analysis)
		#(residue_from_region: attachments only; on main schemes English
		#left of the region is real residue: 16073b, 16083b)
		if last_plan["template"]["text_box"].get("residue_from_region", false):
			x0 = max(x0, last_plan["template"]["text_box"]["region"].position.x)
		var x1 = min(grown.end.x, cols.y + 2)
		if x1 <= x0:
			continue
		var t = _to_texture_rect(_card_rect(Rect2(x0, grown.position.y, x1 - x0, grown.size.y)), texture)
		for y in range(int(max(0, t.position.y)), int(min(image.get_height(), t.end.y))):
			for x in range(int(max(0, t.position.x)), int(min(image.get_width(), t.end.x))):
				var px = image.get_pixel(x, y)
				if (px.r + px.g + px.b) / 3.0 >= 0.4:
					continue
				var hole = false
				for h in holes + restored_rects:
					if h.has_point(Vector2(x, y)):
						hole = true
						break
				if !hole:
					result.append(Vector2(x, y))
	image.unlock()
	return result

#UI 4-3-5d: the title and type tag covers (stretched from a clean column of
#their band): [[texture pixel of the English text, texture pixel of the
#clean column on its row]...] for the parts drawn in Korean in the last draw
func english_band_pixels() -> Array:
	var result = []
	if !last_plan or !art or !art.texture:
		return result
	var texture = art.texture
	var analysis = last_plan.get("analysis", {})
	var bands = []
	if last_plan.get("title_ok", false):
		bands.append(_title_for(analysis["title"], cfc.get_card_by_id(card_id).get("is_unique", false)))
	if last_plan.get("type_ok", false):
		bands.append(analysis["type_tag"])
	if last_plan.get("traits_ok", false):
		bands.append(analysis["traits"])
	for band in bands:
		if !band.has("text") or !band.has("source"):
			continue
		var t = _to_texture_rect(_card_rect(band["text"]), texture)
		var src = _to_texture_rect(_card_rect(band["source"]), texture)
		var size = texture.get_size()
		for y in range(int(max(0, t.position.y)), int(min(size.y, t.end.y))):
			for x in range(int(max(0, t.position.x)), int(min(size.x, t.end.x))):
				#the clean column: the source's middle, on the same row (or the
				#same column for vertical bands, stretched along their length)
				var ref = Vector2(floor(src.position.x + src.size.x / 2.0), y)
				if band.get("vertical", false) or _rotated:
					ref = Vector2(x, floor(src.position.y + src.size.y / 2.0))
				result.append([Vector2(x, y), ref])
	return result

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
		"boost":
			#the printed boost icon: a bold Y (two arms widening upwards to the
			#cap height, a stem down to the baseline), drawn as convex pieces
			var cx = r.position.x + r.size.x / 2.0
			var top = r.position.y + r.size.y * 0.12
			var fork = r.position.y + r.size.y * 0.52
			var bottom = r.position.y + r.size.y * 0.9
			var w = r.size.x
			draw_colored_polygon(PoolVector2Array([Vector2(cx - w * 0.5, top), Vector2(cx - w * 0.18, top),
					Vector2(cx + w * 0.06, fork), Vector2(cx - w * 0.1, fork + r.size.y * 0.08)]), color)
			draw_colored_polygon(PoolVector2Array([Vector2(cx + w * 0.18, top), Vector2(cx + w * 0.5, top),
					Vector2(cx + w * 0.1, fork + r.size.y * 0.08), Vector2(cx - w * 0.06, fork)]), color)
			draw_colored_polygon(PoolVector2Array([Vector2(cx - w * 0.11, fork - r.size.y * 0.02), Vector2(cx + w * 0.11, fork - r.size.y * 0.02),
					Vector2(cx + w * 0.11, bottom), Vector2(cx - w * 0.11, bottom)]), color)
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
		if x == 0:
			#UI 4-3-5d: a line never crosses a full-width band (an inline
			#picture, see _plan_inline_graphics_box): it starts under it
			lines.back()["y"] = _below_bands(lines.back()["y"], line_height, left, right, keep_out)
			lines.back()["indent"] = _line_indent(lines.back()["y"], line_height, left, right, keep_out)
		var indent = lines.back().get("indent", 0.0)
		if x > 0 and x + width > _line_width(lines.back()["y"], line_height, left, right, keep_out) - indent:
			lines.append({"y": _below_bands(lines.back()["y"] + line_height, line_height, left, right, keep_out), "runs": []})
			lines.back()["indent"] = _line_indent(lines.back()["y"], line_height, left, right, keep_out)
			indent = lines.back()["indent"]
			x = 0.0
			if run.get("text", "") == " ":
				continue
		var placed = run.duplicate()
		placed["x"] = indent + x
		placed["width"] = width
		lines.back()["runs"].append(placed)
		x += width
	return {"lines": lines, "bottom": lines.back()["y"] + line_height}

func _below_bands(y: float, line_height: float, left: float, right: float, keep_out: Array) -> float:
	var moved = true
	while moved:
		moved = false
		for area in keep_out:
			if area.position.x <= left and area.end.x >= right and y < area.end.y and y + line_height > area.position.y:
				y = area.end.y
				moved = true
	return y

#UI 4-3-5d (R7): lines beside an area at the left edge (from left or
#further left, not the whole width: the attachments' badge) start right of it
func _line_indent(y: float, line_height: float, left: float, right: float, keep_out: Array) -> float:
	var indent = 0.0
	for area in keep_out:
		if y < area.end.y and y + line_height > area.position.y and area.position.x <= left and area.end.x < right:
			indent = max(indent, area.end.x + 2 - left)
	return indent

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
