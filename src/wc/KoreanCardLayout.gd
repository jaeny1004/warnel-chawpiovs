# PROTOTYPE: layout of the Korean card overlay (see KoreanCardOverlay.gd).
#
# Instead of per-card coordinates, a card uses its type's template, which
# only gives the regions of the card image (title band, type tag, text box).
# Where the English text actually is inside those regions, and which parts
# of the regions are free of text (used to hide it), is measured on the
# card image itself. Per-card overrides are possible but should stay rare.
#
# All coordinates are "card units": the card image scaled to 300x419.
extends Reference

const CARD_UNITS := Vector2(300, 419)
#images with another aspect ratio (other image servers, borders...) are
#not handled: no overlay for them
const MAX_ASPECT_DIFFERENCE := 0.02

#cards that get the overlay (rollout list, not coordinates). The template
#comes from the card's type_code
const ENABLED_CARDS := ["01005", "01003", "01060", "01061", "01087"]

const TEMPLATES := {
	#measured on the core set event cards (hero, justice, basic aspects):
	#same frame for all of them, only the text inside changes
	"event": {
		#white title band (from its slanted left end); the English name is
		#centered in it, long names start at the left end (Great Responsibility)
		"title": {"region": Rect2(62, 15, 236, 21), "ink_rows": Vector2(17, 34), "ink": "dark"},
		#black "EVENT" tag; the clean part of the tag is used to hide the text
		"type_tag": {"region": Rect2(2, 57, 64, 13), "ink": "light"},
		#text box: traits, ability text and flavor, top to bottom
		"text_box": {"region": Rect2(22, 254, 268, 108), "ink_columns": Vector2(26, 286), "ink": "dark"},
		"name_style": {"size": 18.5, "min_size": 12.0, "color": Color("3a3637"), "max_width": 210},
		"type_style": {"size": 10.0, "color": Color("f4f2f0")},
		"traits_style": {"size": 10.5, "color": Color("1e1d1b")},
		"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 27, "right": 278, "color": Color("1e1d1b")},
		"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 29, "right": 278, "color": Color("3c3a38"), "gap": 6},
	},
}

#per card exceptions: same keys as a template, merged over it
const CARD_OVERRIDES := {}

static func is_enabled_card(card_id: String) -> bool:
	return card_id in ENABLED_CARDS

static func get_template(card_id: String, type_code: String) -> Dictionary:
	if !TEMPLATES.has(type_code):
		return {}
	var template = TEMPLATES[type_code].duplicate(true)
	for key in CARD_OVERRIDES.get(card_id, {}):
		template[key] = CARD_OVERRIDES[card_id][key]
	return template

#measures the English text on the card image. Returns {} when the image
#doesn't look like the template (then no overlay is drawn).
#Results are cached per card and texture size (Engine metadata: GDScript 3
#has no static variables)
static func analyze(card_id: String, texture: Texture, template: Dictionary) -> Dictionary:
	if !texture or !template:
		return {}
	var size = texture.get_size()
	if abs(size.x / size.y - CARD_UNITS.x / CARD_UNITS.y) > MAX_ASPECT_DIFFERENCE:
		return {}
	if !Engine.has_meta("korean_card_layout_cache"):
		Engine.set_meta("korean_card_layout_cache", {})
	var cache: Dictionary = Engine.get_meta("korean_card_layout_cache")
	var key = card_id + "_" + str(size)
	if cache.has(key):
		return cache[key]
	var image: Image = texture.get_data()
	if !image:
		return {}
	image.lock()
	var k = size / CARD_UNITS
	var result = {}
	result["title"] = _analyze_band(image, k, template["title"])
	result["type_tag"] = _analyze_band(image, k, template["type_tag"])
	result["text_box"] = _analyze_text_box(image, k, template["text_box"])
	image.unlock()
	if !result["title"] or !result["text_box"]:
		result = {}
	cache[key] = result
	return result

static func _is_ink(image: Image, k: Vector2, x: float, y: float, ink: String) -> bool:
	var c = image.get_pixel(int(x * k.x), int(y * k.y))
	var lum = (c.r + c.g + c.b) / 3.0
	if ink == "light":
		return lum > 0.72
	return lum < 0.45

#a horizontal band (title, tag): text extent, and the widest text-free
#column range (stretched over the text to hide it)
static func _analyze_band(image: Image, k: Vector2, spec: Dictionary) -> Dictionary:
	var region: Rect2 = spec["region"]
	var rows = spec.get("ink_rows", Vector2(region.position.y, region.end.y - 1))
	var ink_columns = []
	for x in range(int(region.position.x), int(region.end.x)):
		var has_ink = false
		for y in range(int(rows.x), int(rows.y) + 1):
			if _is_ink(image, k, x, y, spec["ink"]):
				has_ink = true
				break
		ink_columns.append(has_ink)
	var first = ink_columns.find(true)
	var last = ink_columns.find_last(true)
	if first < 0:
		return {}
	#widest run of text-free columns, at least 3 wide
	var best_start = -1
	var best_len = 0
	var run_start = -1
	for i in ink_columns.size() + 1:
		var clean = i < ink_columns.size() and !ink_columns[i]
		if clean and run_start < 0:
			run_start = i
		elif !clean and run_start >= 0:
			if i - run_start > best_len:
				best_len = i - run_start
				best_start = run_start
			run_start = -1
	if best_len < 3:
		return {}
	var x0 = region.position.x
	#keep one column margin on each side of the clean run (anti-aliasing)
	return {
		"text": Rect2(x0 + first, region.position.y, last - first + 1, region.size.y),
		"cover": Rect2(max(region.position.x, x0 + first - 2), region.position.y,
				min(region.end.x, x0 + last + 3) - max(region.position.x, x0 + first - 2), region.size.y),
		"source": Rect2(x0 + best_start + 1, region.position.y, max(1, best_len - 2), region.size.y),
	}

#the text box: groups of text lines (clusters), the area to hide and the
#text-free rows used to hide it (repeated vertically)
static func _analyze_text_box(image: Image, k: Vector2, spec: Dictionary) -> Dictionary:
	var region: Rect2 = spec["region"]
	var cols = spec["ink_columns"]
	var ink_rows = []
	for y in range(int(region.position.y), int(region.end.y)):
		var count = 0
		for x in range(int(cols.x), int(cols.y) + 1):
			if _is_ink(image, k, x, y, spec["ink"]):
				count += 1
		ink_rows.append(count > 0)
	#clusters = paragraphs: lines of a paragraph are 6-7 rows apart, while
	#traits / ability / flavor are 10+ rows apart (measured on event cards)
	var clusters = []
	var start = -1
	var last_ink = -100
	for i in ink_rows.size():
		if ink_rows[i]:
			if start < 0:
				start = i
			elif i - last_ink > 8:
				clusters.append(Vector2(start, last_ink))
				start = i
			last_ink = i
	if start >= 0:
		clusters.append(Vector2(start, last_ink))
	if !clusters:
		return {}
	var y0 = region.position.y
	var result_clusters = []
	for c in clusters:
		#horizontal extent of each cluster (to center the traits line)
		var min_x = 9999
		var max_x = -1
		for y in range(int(c.x), int(c.y) + 1):
			for x in range(int(cols.x), int(cols.y) + 1):
				if _is_ink(image, k, x, y0 + y, spec["ink"]):
					min_x = min(min_x, x)
					max_x = max(max_x, x)
		#ignore specks (frame corners...)
		if max_x - min_x < 4:
			continue
		result_clusters.append(Rect2(min_x, y0 + c.x, max_x - min_x + 1, c.y - c.x + 1))
	#text-free rows (2 rows margin around the text, for anti-aliasing):
	#the longest run below the text, else the longest anywhere
	var runs = []
	var run_start = -1
	for i in ink_rows.size() + 1:
		var clean = i < ink_rows.size() and !ink_rows[i]
		if clean and run_start < 0:
			run_start = i
		elif !clean and run_start >= 0:
			runs.append(Vector2(run_start + 2, i - 2))
			run_start = -1
	var best = Vector2(-1, -1)
	for below_only in [true, false]:
		for r in runs:
			if below_only and r.x <= clusters.back().y:
				continue
			if r.y - r.x > best.y - best.x:
				best = r
		if best.y - best.x >= 4:
			break
	if best.y - best.x < 4 or !result_clusters:
		return {}
	return {
		"clusters": result_clusters,
		"source_rows": Vector2(y0 + best.x, y0 + best.y),
		"left": region.position.x,
		"width": region.size.x,
	}
