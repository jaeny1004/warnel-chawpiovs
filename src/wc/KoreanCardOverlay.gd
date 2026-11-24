# PROTOTYPE: draws the Korean name, type, traits and ability text directly
# on top of a card image, hiding the English text printed on it.
# Only in KO, only for the cards listed in KoreanCardLayout.ENABLED_CARDS.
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
var _fonts := {}
#textures used by _draw() must stay referenced: draw commands only keep
#their RID, a texture freed after _draw() is drawn as nothing
var _icons := {}

static func is_enabled_for(id: String) -> bool:
	if !Layout.is_enabled_card(id):
		return false
	if TranslationServer.get_locale() != OVERLAY_LOCALE:
		return false
	return cfc.card_translations.get(OVERLAY_LOCALE, {}).has(id)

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
	for t in card_data.get("traits", "").split(".", false):
		t = t.strip_edges()
		if !t:
			continue
		var key = "TRAIT_" + t.to_upper().replace(" ", "_").replace("-", "_")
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
	if !art or !art.texture or !art.visible:
		return
	var card_data = cfc.get_card_by_id(card_id)
	if !card_data:
		return
	var template = Layout.get_template(card_id, card_data.get("type_code", ""))
	var analysis = Layout.analyze(card_id, art.texture, template)
	if !analysis:
		return
	var texts = _get_texts(card_data)
	var texture = art.texture

	#which paragraph of the text box is which, from the card data
	var box = analysis["text_box"]
	var clusters: Array = box["clusters"]
	var has_traits = card_data.get("traits", "") != ""
	var has_flavor = card_data.get("flavor", "") != ""
	var expected = 1 + int(has_traits) + int(has_flavor)
	var box_ok = clusters.size() == expected and texts["ability"] != "" \
			and (!has_flavor or texts["flavor"] != "")
	var traits_rect := Rect2()
	var ability_rect := Rect2()
	if box_ok:
		if has_traits:
			traits_rect = clusters[0]
		ability_rect = clusters[int(has_traits)]

	#1. hide the English text
	if texts["name"]:
		_cover_stretch(texture, analysis["title"])
	if texts["type"] and analysis["type_tag"]:
		_cover_stretch(texture, analysis["type_tag"])
	if box_ok:
		var top = ability_rect.position.y
		if has_traits and texts["traits"]:
			top = traits_rect.position.y
		var bottom = clusters.back().end.y
		_cover_rows(texture, Rect2(box["left"], top - 2, box["width"], bottom - top + 4), box["source_rows"])

	#2. Korean texts
	if texts["name"]:
		_draw_name(texts["name"], analysis["title"], template["name_style"])
	if texts["type"] and analysis["type_tag"]:
		var tag_rect: Rect2 = analysis["type_tag"]["text"]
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
		_draw_ability_and_flavor(texts, template, ability_rect.position.y, template["text_box"]["region"].end.y - 2)

#stretches the text-free part of a band over its text
func _cover_stretch(texture: Texture, band: Dictionary) -> void:
	draw_texture_rect_region(texture, _to_local_rect(band["cover"]), _to_texture_rect(band["source"], texture))

#repeats text-free rows of the text box over the text
func _cover_rows(texture: Texture, dest: Rect2, source_rows: Vector2) -> void:
	var src_height = source_rows.y - source_rows.x
	var y = dest.position.y
	while y < dest.end.y:
		var h = min(src_height, dest.end.y - y)
		draw_texture_rect_region(texture,
			_to_local_rect(Rect2(dest.position.x, y, dest.size.x, h)),
			_to_texture_rect(Rect2(dest.position.x, source_rows.x, dest.size.x, h), texture))
		y += h

#baseline (card units) that vertically centers a font's text on a rect
func _baseline_for_center(rect: Rect2, font: Font) -> float:
	var s = _scale()
	return rect.position.y + rect.size.y / 2.0 + (font.get_ascent() - font.get_descent()) / 2.0 / s

#name: centered where the English name was, smaller if too wide
func _draw_name(name_text: String, title: Dictionary, style: Dictionary) -> void:
	var size = style["size"]
	var font = _get_font(size)
	while size > style["min_size"] and font.get_string_size(name_text).x / _scale() > style["max_width"]:
		size -= 0.5
		font = _get_font(size)
	var width = font.get_string_size(name_text).x / _scale()
	var english: Rect2 = title["text"]
	var center_x = english.position.x + english.size.x / 2.0
	_draw_text(font, _to_local(Vector2(center_x - width / 2.0, _baseline_for_center(english, font))), name_text, style["color"], true, false)

#ability text then flavor, shrunk together until they fit above bottom_y
func _draw_ability_and_flavor(texts: Dictionary, template: Dictionary, top_y: float, bottom_y: float) -> void:
	var ability_style = template["ability_style"]
	var flavor_style = template["flavor_style"]
	var ability_runs = _parse_runs(texts["ability"])
	var flavor_runs = []
	if texts["flavor"]:
		flavor_runs = _parse_runs("[i]" + texts["flavor"] + "[/i]")
	var ratio = flavor_style["size"] / ability_style["size"]
	var size = ability_style["size"]
	var ability_lines = []
	var flavor_lines = []
	var fsize = 0.0
	while true:
		ability_lines = _wrap(ability_runs, _get_font(size), ability_style["right"] - ability_style["left"])
		var height = ability_lines.size() * size * ability_style["line_height"]
		if flavor_runs:
			fsize = max(flavor_style["min_size"], size * ratio)
			flavor_lines = _wrap(flavor_runs, _get_font(fsize), flavor_style["right"] - flavor_style["left"])
			height += flavor_style["gap"] + flavor_lines.size() * fsize * flavor_style["line_height"]
		if top_y + height <= bottom_y or size <= ability_style["min_size"]:
			break
		size -= 0.5
	var y = _draw_lines(ability_lines, _get_font(size), ability_style["left"], top_y, size * ability_style["line_height"], ability_style["color"])
	if flavor_lines:
		var _end = _draw_lines(flavor_lines, _get_font(fsize), flavor_style["left"], y + flavor_style["gap"], fsize * flavor_style["line_height"], flavor_style["color"])

#draws wrapped lines from top_y (card units); returns the y after the last line
func _draw_lines(lines: Array, font: DynamicFont, left: float, top_y: float, line_height: float, color: Color) -> float:
	var y = top_y
	var s = _scale()
	for line in lines:
		var baseline = y + font.get_ascent() / s
		for run in line:
			var pos = _to_local(Vector2(left + run["x"], baseline))
			if run.has("icon"):
				var icon_size = font.get_height() * 0.95
				draw_texture_rect(run["icon"], Rect2(pos - Vector2(0, font.get_ascent() * 0.9), Vector2(icon_size, icon_size)), false)
			else:
				_draw_text(font, pos, run["text"], color, run["bold"], run["italic"])
		y += line_height
	return y

func _draw_text(font: Font, pos: Vector2, line_text: String, color: Color, bold: bool, italic: bool) -> void:
	if italic:
		#skew around the baseline: x' = x - skew * (y - baseline)
		draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-ITALIC_SKEW, 1), Vector2(ITALIC_SKEW * pos.y, 0)))
	draw_string(font, pos, line_text, color)
	if bold:
		draw_string(font, pos + Vector2(max(0.6, font.size * 0.05), 0), line_text, color)
	if italic:
		draw_set_transform_matrix(Transform2D.IDENTITY)

#word wrap: returns lines of runs, each run with its x (card units)
func _wrap(runs: Array, font: DynamicFont, max_width: float) -> Array:
	var s = _scale()
	var lines = [[]]
	var x = 0.0
	for run in runs:
		if run.get("text", "") == "\n":
			lines.append([])
			x = 0.0
			continue
		var width = 0.0
		if run.has("icon"):
			width = font.get_height() * 1.05 / s
		else:
			width = font.get_string_size(run["text"]).x / s
		if x > 0 and x + width > max_width:
			lines.append([])
			x = 0.0
			if run.get("text", "") == " ":
				continue
		var placed = run.duplicate()
		placed["x"] = x
		lines.back().append(placed)
		x += width
	return lines

#BBCode -> runs of words / spaces / icons with bold and italic flags.
#[b], [i] and resource icons ([mental]...) are handled, other tags dropped
func _parse_runs(bbcode: String) -> Array:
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
