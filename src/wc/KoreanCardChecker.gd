# Debug tool: checks the Korean card overlay of many cards at once and writes
# a report. It makes no decision of its own: it uses the same functions as
# the game (KoreanCardLayout.should_apply(), KoreanCardOverlay.compute_plan()),
# so a report line says what the screen shows for that card.
#
# Verdicts:
#   PASS     every printed English part is replaced by Korean, except the
#            parts kept in English by the localization policy (names of
#            identities, subnames: kept_english column)
#   PARTIAL  some parts are replaced, others stay in English (see reasons)
#   FAIL     Korean data exists but nothing can be drawn safely, or the card
#            image is missing / not usable
#   SKIP     no Korean data, or a card type without template
# The card image analysis also runs for SKIP cards with a template, to show
# how ready they are (image_analysis column).
#
# Used by src/wc/debug/KoreanCardCheck.tscn. Never used during normal play.
extends Reference

const Layout = preload("res://src/wc/KoreanCardLayout.gd")
const OverlayScript = preload("res://src/wc/KoreanCardOverlay.gd")
const OVERLAY_LOCALE := "ko"
const COLUMNS := ["card_id", "name", "type", "korean_data", "active_in_game", "image",
		"image_analysis", "text_fit", "kept_english", "verdict", "reasons", "visual_review"]

#an overlay node is needed for compute_plan() (fonts, text layout); it is
#never added to the scene tree and never drawn
var _overlay = null

func _init():
	_overlay = OverlayScript.new()

func cleanup() -> void:
	if is_instance_valid(_overlay):
		_overlay.free()

#temporary Korean data (e.g. for tests of the tool): converted like the
#overlay converts the real data (KoreanCardOverlay.overlay_bbcode()), never
#written anywhere
static func _converted(data: Dictionary) -> Dictionary:
	var result = data.duplicate()
	if result.has("text"):
		result["text"] = OverlayScript.overlay_bbcode(result["text"])
	return result

func _load_texture(path: String) -> Texture:
	if path.begins_with("res://"):
		if !ResourceLoader.exists(path):
			return null
		return load(path) as Texture
	var image = Image.new()
	if image.load(path) != OK:
		return null
	var texture = ImageTexture.new()
	texture.create_from_image(image, 0)
	return texture

#one report line for one card. extra_korean: temporary Korean card data
#({card_id: {Name, text...}}), used instead of the real data when present
func check_card(card_id: String, extra_korean := {}) -> Dictionary:
	var row = {}
	for c in COLUMNS:
		row[c] = ""
	row["card_id"] = card_id
	var card_data = cfc.get_card_by_id(card_id)
	if !card_data:
		row["verdict"] = "FAIL"
		row["reasons"] = "unknown card id"
		return row
	var type_code = card_data.get("type_code", "")
	row["name"] = card_data.get("Name", "")
	row["type"] = type_code
	var ko_data = {}
	if extra_korean.has(card_id):
		ko_data = _converted(extra_korean[card_id])
		row["korean_data"] = "temporary"
	elif OverlayScript.has_korean_data(card_id):
		#the same text as the overlay draws (see KoreanCardOverlay.korean_data():
		#a reprint can use its original's entry)
		ko_data = OverlayScript.korean_data(card_id)
		var source = OverlayScript.korean_source_id(card_id)
		row["korean_data"] = "yes" if source == card_id else "reprint of " + source
	else:
		row["korean_data"] = "no"
	var rollout = Layout.should_apply(card_id, type_code, !ko_data.empty())
	row["active_in_game"] = "yes" if rollout == "" else "no (%s)" % rollout

	var template = Layout.get_template(card_id, type_code, Layout.template_variant(card_data))
	var path = cfc.get_img_filename(card_id)
	var texture = _load_texture(path) if path else null
	row["image"] = "ok" if texture else "missing"
	if !template:
		row["verdict"] = "SKIP"
		row["reasons"] = "no template for type " + type_code
		return row
	if !texture:
		row["verdict"] = "FAIL" if ko_data else "SKIP"
		row["reasons"] = "card image not available locally: " + str(path)
		return row

	_overlay.card_id = card_id
	var plan = _overlay.compute_plan(card_data, ko_data, texture, path)
	row["image_analysis"] = _analysis_summary(plan)
	row["kept_english"] = PoolStringArray(plan["kept_english"]).join(", ")
	if plan.has("fit"):
		var fit = plan["fit"]
		var lines = fit["ability_layout"]["lines"].size()
		if fit["flavor_layout"]:
			lines += fit["flavor_layout"]["lines"].size()
		row["text_fit"] = "%s, size %s, %d lines, bottom %.1f" % ["ok" if fit["ok"] else "too long", str(fit["size"]), lines, fit["bottom"]]
		#text under a picture (side scheme icons)
		if plan.has("fit2"):
			var fit2 = plan["fit2"]
			row["text_fit"] += " + under the picture: %s, size %s, %d lines, bottom %.1f" % ["ok" if fit2["ok"] else "too long", str(fit2["size"]), fit2["ability_layout"]["lines"].size(), fit2["bottom"]]
		#text under rule lines (boost abilities)
		for extra in plan.get("extra_fits", []):
			row["text_fit"] += " + under a rule line: %s, size %s, %d lines, bottom %.1f" % ["ok" if extra["ok"] else "too long", str(extra["size"]), extra["ability_layout"]["lines"].size(), extra["bottom"]]

	var reasons = []
	for part in plan["diagnostics"]:
		reasons.append("%s: %s" % [part, plan["diagnostics"][part]])
	if plan["untranslated"]:
		reasons.append("no Korean data for: " + PoolStringArray(plan["untranslated"]).join(", "))
	#not a failure (localization policy): reported only
	if plan.get("flavor_omitted", false):
		reasons.append("flavor not translated (allowed; the English flavor is hidden)")
	row["reasons"] = PoolStringArray(reasons).join(" | ")
	#UI 4-3-5d: not a failure, but not proof either: a person must look
	var review = Array(plan.get("visual_review", []))
	#main schemes: the outside-text check misses English past a word gap at
	#the line ends and lines under the text further right (60151b, 02018b,
	#60134a: generated with English left). Never "checked" without a person
	if type_code == "main_scheme" and plan.get("box_ok", false):
		review.append("main scheme: English may remain past the covers (line ends, lines under the text)")
	row["visual_review"] = PoolStringArray(review).join(" | ")
	if !ko_data:
		row["verdict"] = "SKIP"
		row["reasons"] = "no Korean data"
	elif !plan["image_ok"]:
		row["verdict"] = "FAIL"
	elif !(plan["title_ok"] or plan["type_ok"] or plan["traits_ok"] or plan["box_ok"]):
		row["verdict"] = "FAIL"
	elif plan["diagnostics"] or plan["untranslated"]:
		row["verdict"] = "PARTIAL"
	else:
		row["verdict"] = "PASS"
	return row

#"ok (...)" when every measured part of the image is usable, else
#"partial (...)" with the parts that failed and why
static func _analysis_summary(plan: Dictionary) -> String:
	if !plan["image_ok"]:
		return "FAIL: " + str(plan["diagnostics"].get("image", "?"))
	var analysis = plan["analysis"]
	var items = []
	var errors = 0
	for part in ["title", "type_tag", "traits", "text_box"]:
		if !analysis.has(part):
			continue
		if Layout.part_ok(analysis[part]):
			if part == "text_box":
				items.append("%d paragraphs" % analysis["text_box"]["clusters"].size())
				if analysis["text_box"].get("graphics", []):
					items.append("%d picture(s)" % analysis["text_box"]["graphics"].size())
				#frame / art parts left out of the text (never covered)
				if analysis["text_box"].get("frame_parts", []):
					items.append("%d frame part(s) kept" % analysis["text_box"]["frame_parts"].size())
				#rule lines (above boost abilities: never covered)
				if analysis["text_box"].get("rules", []):
					items.append("%d rule line(s) kept" % analysis["text_box"]["rules"].size())
		else:
			errors += 1
			items.append("%s: %s" % [part, analysis[part].get("error", "?")])
	return "%s (%s)" % ["ok" if errors == 0 else "partial", PoolStringArray(items).join("; ")]

#checks the cards and writes <out_dir>/korean_card_check.csv (sorted by
#card id, no date: same input -> same file) and a summary json.
#Returns the summary
#progress: optional FuncRef called with (cards done, total)
func run(card_ids: Array, out_dir: String, extra_korean := {}, progress = null) -> Dictionary:
	var ids = card_ids.duplicate()
	ids.sort()
	var rows = []
	var counts = {"PASS": 0, "PARTIAL": 0, "FAIL": 0, "SKIP": 0}
	for id in ids:
		var row = check_card(id, extra_korean)
		rows.append(row)
		counts[row["verdict"]] = counts.get(row["verdict"], 0) + 1
		if progress:
			progress.call_func(rows.size(), ids.size())
	var dir = Directory.new()
	# warning-ignore:return_value_discarded
	dir.make_dir_recursive(out_dir)
	var csv = File.new()
	if csv.open(out_dir.plus_file("korean_card_check.csv"), File.WRITE) != OK:
		push_error("korean card check: can't write the report in " + out_dir)
		return {}
	csv.store_line(_csv_line(COLUMNS))
	for row in rows:
		var values = []
		for c in COLUMNS:
			values.append(str(row[c]))
		csv.store_line(_csv_line(values))
	csv.close()
	var by_type = {}
	for row in rows:
		var t = row["type"]
		if !by_type.has(t):
			by_type[t] = {"PASS": 0, "PARTIAL": 0, "FAIL": 0, "SKIP": 0}
		by_type[t][row["verdict"]] += 1
	var summary = {"cards": rows.size(), "verdicts": counts, "by_type": by_type,
			"rollout_mode": Layout.ROLLOUT_MODE, "temporary_korean_cards": extra_korean.keys()}
	var f = File.new()
	if f.open(out_dir.plus_file("korean_card_check_summary.json"), File.WRITE) == OK:
		f.store_string(JSON.print(summary, "\t"))
		f.close()
	return summary

static func _csv_line(values: Array) -> String:
	var cells = []
	for v in values:
		var s = str(v)
		if "," in s or "\"" in s or "\n" in s:
			s = "\"" + s.replace("\"", "\"\"") + "\""
		cells.append(s)
	return PoolStringArray(cells).join(",")
