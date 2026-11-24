# PROTOTYPE: draws the Korean name, type, traits and ability text directly
# on top of a card image, hiding the English text printed on it.
# Only in KO, for the cards accepted by KoreanCardLayout.should_apply().
#
# Safety: every part (name, subname, type, text box) is drawn only when it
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
#no Korean bold/italic font: bold = drawn twice, slightly shifted;
#italic = drawn with a skew transform
const ITALIC_SKEW := 0.18

var card_id := ""
var art: TextureRect = null
#why some parts were not drawn: {part: reason}
var diagnostics := {}
var _fonts := {}
#textures used by _draw() must stay referenced: draw commands only keep
#their RID, a texture freed after _draw() is drawn as nothing
var _icons := {}

static func is_enabled_for(id: String) -> bool:
	if TranslationServer.get_locale() != OVERLAY_LOCALE:
		return false
	var card_data = cfc.get_card_by_id(id)
	if !card_data:
		return false
	var has_korean_data = cfc.card_translations.get(OVERLAY_LOCALE, {}).has(id)
	return Layout.should_apply(id, card_data.get("type_code", ""), has_korean_data) == ""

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

func _get_font(size_in_units: float) -> DynamicFont:
	var pixel_size = int(max(6, round(size_in_units * _scale())))
	if !_fonts.has(pixel_size):
		var font = DynamicFont.new()
		font.font_data = load(FONT_PATH)
		font.size = pixel_size
		font.use_filter = true
		_fonts[pixel_size] = font
	return _fonts[pixel_size]

#
# texts (translation data only)
#
func _get_texts(card_data: Dictionary) -> Dictionary:
	var ko_data = cfc.card_translations.get(OVERLAY_LOCALE, {}).get(card_id, {})
	var result = {
		"name": ko_data.get("Name", ""),
		"subname": ko_data.get("subname", ""),
		"ability": "",
		"flavor": ko_data.get("flavor", ""),
		"type": "",
		"traits": "",
	}
	if ko_data.has("text"):
		result["ability"] = WCUtils.get_translated_property(card_id, "text", OVERLAY_LOCALE)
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
		traits.append(translated + ".")
	result["traits"] = PoolStringArray(traits).join(" ")
	return result

#
# drawing
#
func _draw() -> void:
	diagnostics = {}
	if !art or !art.texture or !art.visible:
		return
	var card_data = cfc.get_card_by_id(card_id)
	if !card_data:
		return
	#only over English card images (images_fr, images_es... are printed in
	#their language, and a Korean image would need no overlay)
	var art_filename = get_parent().get("art_filename")
	if art_filename and !("Sets/images/" in art_filename):
		_fail("image", "not an English card image: " + str(art_filename))
		return
	var template = Layout.get_template(card_id, card_data.get("type_code", ""))
	var has_subname = card_data.get("subname", "") != ""
	var analysis = Layout.analyze(card_id, art.texture, template, has_subname)
	if analysis.has("error"):
		_fail("image", analysis["error"])
		return
	var texts = _get_texts(card_data)
	var texture = art.texture

	#title (and subname): only with a Korean name
	var title = analysis.get("title", {})
	var title_ok = texts["name"] != "" and Layout.part_ok(title)
	if texts["name"] and !title_ok:
		_fail("title", title.get("error", "not measured"))
	#subname: the English one stays printed unless a Korean subname exists
	var subname = analysis.get("subname", {})
	var subname_ok = title_ok and texts["subname"] != "" and Layout.part_ok(subname)
	if title_ok and texts["subname"] and !subname_ok:
		_fail("subname", subname.get("error", "not measured"))
	var tag = analysis.get("type_tag", {})
	var type_ok = texts["type"] != "" and Layout.part_ok(tag)
	if texts["type"] and !type_ok:
		_fail("type", tag.get("error", "not measured"))

	#text box: which paragraph is which, from the card data; the Korean text
	#must fit before anything is hidden
	var box = analysis.get("text_box", {})
	var box_ok = texts["ability"] != ""
	var has_traits = card_data.get("traits", "") != ""
	var has_flavor = card_data.get("flavor", "") != ""
	var traits_rect := Rect2()
	var ability_rect := Rect2()
	var fit = {}
	if box_ok and !Layout.part_ok(box):
		box_ok = false
		_fail("text_box", box.get("error", "not measured"))
	elif box_ok and has_flavor and !texts["flavor"]:
		box_ok = false
		_fail("text_box", "flavor not translated")
	if box_ok:
		var clusters: Array = box["clusters"]
		#at least: traits, ability (one or more paragraphs), flavor
		var expected = 1 + int(has_traits) + int(has_flavor)
		if clusters.size() < expected:
			box_ok = false
			_fail("text_box", "%d paragraphs found, at least %d expected (paragraphs too close?)" % [clusters.size(), expected])
		else:
			if has_traits:
				traits_rect = clusters[0]
			ability_rect = clusters[int(has_traits)]
			fit = _fit_text(texts, template, ability_rect.position.y, template["text_box"]["region"].end.y - 2, box["keep_out"])
			if !fit["ok"]:
				box_ok = false
				_fail("text_box", "Korean text too long, even at the minimum font size")

	#1. hide the English text
	if title_ok:
		_cover_stretch(texture, title)
	if subname_ok:
		_cover_stretch(texture, subname)
	if type_ok:
		_cover_stretch(texture, tag)
	if box_ok:
		var top = ability_rect.position.y
		if has_traits and texts["traits"]:
			top = traits_rect.position.y
		var bottom = box["clusters"].back().end.y
		_cover_rows(texture, Rect2(box["left"], top - 2, box["width"], bottom - top + 4), box["source_rows"], box["keep_out"])

	#2. Korean texts
	if title_ok:
		_draw_name(texts["name"], title, template["name_style"], texture, card_data.get("is_unique", false))
	if subname_ok:
		var sub_style = template.get("subname_style", template["name_style"])
		_draw_centered(texts["subname"], subname["text"], sub_style)
	if type_ok:
		var tag_rect: Rect2 = tag["text"]
		var type_style = template["type_style"]
		var type_font = _get_font(type_style["size"])
		_draw_text(type_font, _to_local(Vector2(tag_rect.position.x, _baseline_for_center(tag_rect, type_font))), texts["type"], type_style["color"], true, false)
	if box_ok:
		if has_traits and texts["traits"]:
			var traits_style = template["traits_style"]
			var traits_font = _get_font(traits_style["size"])
			var width = traits_font.get_string_size(texts["traits"]).x / _scale()
			var center_x = traits_rect.position.x + traits_rect.size.x / 2.0
			_draw_text(traits_font, _to_local(Vector2(center_x - width / 2.0, _baseline_for_center(traits_rect, traits_font))), texts["traits"], traits_style["color"], true, true)
		_draw_lines(fit["ability_layout"], _get_font(fit["size"]), template["ability_style"]["left"], template["ability_style"]["color"])
		if fit["flavor_layout"]:
			_draw_lines(fit["flavor_layout"], _get_font(fit["flavor_size"]), template["flavor_style"]["left"], template["flavor_style"]["color"])
	_report_diagnostics()

#a part kept in English, and why
func _fail(part: String, reason: String) -> void:
	diagnostics[part] = reason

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
func _draw_centered(line_text: String, english: Rect2, style: Dictionary) -> void:
	var s = _scale()
	var size = style["size"]
	var font = _get_font(size)
	while size > style.get("min_size", size) and font.get_string_size(line_text).x / s > style.get("max_width", 999):
		size -= 0.5
		font = _get_font(size)
	var width = font.get_string_size(line_text).x / s
	var center_x = english.position.x + english.size.x / 2.0
	_draw_text(font, _to_local(Vector2(center_x - width / 2.0, _baseline_for_center(english, font))), line_text, style["color"], false, false)

#stretches the text-free part of a band over its text
func _cover_stretch(texture: Texture, band: Dictionary) -> void:
	draw_texture_rect_region(texture, _to_local_rect(band["cover"]), _to_texture_rect(band["source"], texture))

#repeats text-free rows of the text box over the text, around keep_out areas
func _cover_rows(texture: Texture, dest: Rect2, source_rows: Vector2, keep_out: Array) -> void:
	var src_height = source_rows.y - source_rows.x
	for piece in _subtract_rects(dest, keep_out):
		var y = piece.position.y
		while y < piece.end.y:
			var h = min(src_height, piece.end.y - y)
			draw_texture_rect_region(texture,
				_to_local_rect(Rect2(piece.position.x, y, piece.size.x, h)),
				_to_texture_rect(Rect2(piece.position.x, source_rows.x, piece.size.x, h), texture))
			y += h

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
	var s = _scale()
	return rect.position.y + rect.size.y / 2.0 + (font.get_ascent() - font.get_descent()) / 2.0 / s

#name: where the English name was (centered, or for vertical titles ending
#where it ended), smaller if too long. The printed star of unique cards is
#copied from the image next to the Korean name
func _draw_name(name_text: String, title: Dictionary, style: Dictionary, texture: Texture, is_unique: bool) -> void:
	var s = _scale()
	var size = style["size"]
	var font = _get_font(size)
	while size > style["min_size"] and font.get_string_size(name_text).x / s > style["max_width"]:
		size -= 0.5
		font = _get_font(size)
	var width = font.get_string_size(name_text).x / s
	var english: Rect2 = title["text"]
	if title.get("vertical", false):
		#reads upwards: rotated -90 degrees, glyph tops towards the left
		var vcenter_x = english.position.x + english.size.x / 2.0
		var baseline_x = vcenter_x + (font.get_ascent() - font.get_descent()) / 2.0 / s
		draw_set_transform(_to_local(Vector2(baseline_x, english.end.y)), -PI / 2, Vector2(1, 1))
		_draw_text(font, Vector2.ZERO, name_text, style["color"], true, false)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var center_x = english.position.x + english.size.x / 2.0
	var baseline = _baseline_for_center(english, font)
	var marker = title.get("marker", null)
	if is_unique and marker:
		var gap = 4.0
		var start_x = center_x - (marker.size.x + gap + width) / 2.0
		draw_texture_rect_region(texture, _to_local_rect(Rect2(start_x, marker.position.y, marker.size.x, marker.size.y)), _to_texture_rect(marker, texture))
		_draw_text(font, _to_local(Vector2(start_x + marker.size.x + gap, baseline)), name_text, style["color"], true, false)
		return
	_draw_text(font, _to_local(Vector2(center_x - width / 2.0, baseline)), name_text, style["color"], true, false)

#lays out the ability text then the flavor, shrunk together until they fit
#above bottom_y. ok is false when they don't fit even at the minimum size
func _fit_text(texts: Dictionary, template: Dictionary, top_y: float, bottom_y: float, keep_out := []) -> Dictionary:
	var ability_style = template["ability_style"]
	var flavor_style = template["flavor_style"]
	var ability_runs = _parse_runs(texts["ability"])
	var flavor_runs = []
	if texts["flavor"]:
		flavor_runs = _parse_runs("[i]" + texts["flavor"] + "[/i]")
	var ratio = flavor_style["size"] / ability_style["size"]
	var size = ability_style["size"]
	var result = {}
	while true:
		result = {"ok": false, "size": size, "flavor_size": 0.0, "flavor_layout": {}}
		result["ability_layout"] = _layout(ability_runs, _get_font(size), ability_style["left"], ability_style["right"], top_y,
				size * ability_style["line_height"], ability_style.get("paragraph_gap", 0.0), keep_out)
		var bottom = result["ability_layout"]["bottom"]
		if flavor_runs:
			var fsize = max(flavor_style["min_size"], size * ratio)
			result["flavor_size"] = fsize
			result["flavor_layout"] = _layout(flavor_runs, _get_font(fsize), flavor_style["left"], flavor_style["right"],
					bottom + flavor_style["gap"], fsize * flavor_style["line_height"], 0.0, keep_out)
			bottom = result["flavor_layout"]["bottom"]
		if bottom <= bottom_y:
			result["ok"] = true
			return result
		if size <= ability_style["min_size"]:
			return result
		size -= 0.5
	return result

#draws the lines of a layout (see _layout)
func _draw_lines(layout: Dictionary, font: DynamicFont, left: float, color: Color) -> void:
	var s = _scale()
	for line in layout["lines"]:
		var baseline = line["y"] + font.get_ascent() / s
		for run in line["runs"]:
			var pos = _to_local(Vector2(left + run["x"], baseline))
			if run.has("icon"):
				var icon_size = font.get_height() * 0.95
				draw_texture_rect(run["icon"], Rect2(pos - Vector2(0, font.get_ascent() * 0.9), Vector2(icon_size, icon_size)), false)
			else:
				_draw_text(font, pos, run["text"], color, run["bold"], run["italic"])

func _draw_text(font: Font, pos: Vector2, line_text: String, color: Color, bold: bool, italic: bool) -> void:
	if italic:
		#skew around the baseline: x' = x - skew * (y - baseline)
		draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-ITALIC_SKEW, 1), Vector2(ITALIC_SKEW * pos.y, 0)))
	draw_string(font, pos, line_text, color)
	if bold:
		draw_string(font, pos + Vector2(max(0.6, font.size * 0.05), 0), line_text, color)
	if italic:
		draw_set_transform_matrix(Transform2D.IDENTITY)

#word wrap (card units): lines of runs, each line with its y and each run
#with its x. "\n" starts a new paragraph (extra space: paragraph_gap line).
#Lines next to a keep_out area (e.g. an ally's health) are narrower
func _layout(runs: Array, font: DynamicFont, left: float, right: float, top_y: float, line_height: float, paragraph_gap: float, keep_out: Array) -> Dictionary:
	var s = _scale()
	var lines = [{"y": top_y, "runs": []}]
	var x = 0.0
	for run in runs:
		if run.get("text", "") == "\n":
			lines.append({"y": lines.back()["y"] + line_height * (1.0 + paragraph_gap), "runs": []})
			x = 0.0
			continue
		var width = 0.0
		if run.has("icon"):
			width = font.get_height() * 1.05 / s
		else:
			width = font.get_string_size(run["text"]).x / s
		if x > 0 and x + width > _line_width(lines.back()["y"], line_height, left, right, keep_out):
			lines.append({"y": lines.back()["y"] + line_height, "runs": []})
			x = 0.0
			if run.get("text", "") == " ":
				continue
		var placed = run.duplicate()
		placed["x"] = x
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
#[b], [i] and resource icons ([mental]...) are handled, other tags dropped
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
				i = end + 1
				continue
		if c == " " or c == "\n":
			if current:
				result.append({"text": current, "bold": bold, "italic": italic})
				current = ""
			result.append({"text": c, "bold": bold, "italic": italic})
		else:
			current += c
		i += 1
	if current:
		result.append({"text": current, "bold": bold, "italic": italic})
	return result
