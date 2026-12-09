# Pre-generated Korean card images (display only).
#
# Two users of this script:
# - the generator (src/wc/localization/CardImageGenerator.gd) writes
#   user://Localized/<locale>/cards/<pack>/<code>.png and manifest.json, with
#   the input hashes computed here;
# - the game (cfc.get_display_img_filename()) asks display_filename() which
#   file to show for a card: the generated image when it is current, else the
#   English image (shown with the live KoreanCardOverlay, as before).
# Both compute the hashes with the same functions (input_hashes()), so "is
# this image current" means the same thing for both.
#
# Never used by the game rules: card ids, card data, scripts, saves and the
# network never see these paths. The English images are only read.
#
# Validity is checked once per card and kept until reset() (language change,
# cfc.change_locale()): no file hashing, manifest reading or JSON parsing per
# displayed card.
#(no class_name: preloaded by CFControlExtended, keeps project.godot unchanged)
extends Reference

const ROOT := "user://Localized/"
#languages with generated images (the overlay is Korean only)
const LOCALES := ["ko"]
const MANIFEST_FORMAT := 1
#bump when KoreanCardOverlay.gd / KoreanCardLayout.gd / the generator change
#what is drawn (template data, styles and assets are hashed per card: see
#input_hashes()); every generated image then counts as changed
#2 (UI 4-3-4): text box covers cut to the English text, faded edges
#3 (UI 4-3-4b): background rows away from the text, row brightness matched,
#thinner traits line, templates of environment / player side scheme /
#leader / evidence
#4 (UI 4-3-5b): text box covers kept on the box's paper (never over a
#slanted / rounded frame: KoreanCardLayout._paper_spans)
const RENDERER_VERSION := 4
const LAYOUT_SCRIPT := "res://src/wc/KoreanCardLayout.gd"
const OVERLAY_SCRIPT := "res://src/wc/KoreanCardOverlay.gd"
#English card data fields the overlay reads (KoreanCardOverlay.compute_plan(),
#_get_texts(), KoreanCardLayout.template_variant())
const CARD_FIELDS := ["Name", "shortname", "subname", "type_code", "type_name", "traits",
		"text", "real_text", "flavor", "is_unique", "stage", "original_stage", "_horizontal"]

#false: always the English image (+ overlay). Debug / measures only
var enabled := true
var _locale := ""
var _manifest := {}
var _manifest_loaded := false
#card id -> generated path, or "" (use the English image)
var _checked := {}
#generated path that failed to load -> its English image
var _bad := {}
#generated path -> English image path (for the fallback)
var _source_of := {}

#
# paths
#
static func root_for(locale: String) -> String:
	return ROOT + locale + "/"

#folders the generator never writes into: the game's own files (res://),
#the English images and card data (user://Sets, a reset of the images
#deletes user://Sets/images), user pictures and translation overrides.
#"" when the output folder is allowed
const PROTECTED_FOLDERS := ["res://", "user://Sets/", "user://Sets_fanmade/", "user://Gfx/", "user://Lang/"]
static func out_folder_error(root: String) -> String:
	var out = _folder_key(root)
	if out == "":
		return "no output folder"
	for p in PROTECTED_FOLDERS:
		var key = _folder_key(p)
		if key != "" and out.begins_with(key):
			return "output folder %s is inside %s (game files, English images, card data or user files): refused" % [root, p]
	return ""

static func _folder_key(path: String) -> String:
	var g = ProjectSettings.globalize_path(path).replace("\\", "/").to_lower()
	if g == "":
		return ""
	return g if g.ends_with("/") else g + "/"

static func manifest_path(root: String) -> String:
	return root.plus_file("manifest.json")

#relative to the root: cards/<pack>/<code>.png (the same pack / code as the
#English image: Sets/images/<pack>/<code>.png)
static func relative_output(card_data: Dictionary) -> String:
	return "cards/%s/%s.png" % [card_data.get("_set", ""), card_data.get("_code", "")]

static func is_generated_path(path: String) -> bool:
	return path.begins_with(ROOT)

#
# input hashes (shared by the generator and the game)
#
#the cfc singleton, looked up when used (this script is preloaded by cfc
#itself: the autoload name can't be used here)
static func _cfc() -> Node:
	return Engine.get_main_loop().root.get_node("cfc")

static func _md5(text: String) -> String:
	return text.md5_text()

static func _file_md5(path: String) -> String:
	var f = File.new()
	if !f.file_exists(path):
		return ""
	return f.get_md5(path)

#renderer, fonts and icons: the same for every card, computed once per run
static func assets_hash() -> String:
	if Engine.has_meta("localized_images_assets_hash"):
		return Engine.get_meta("localized_images_assets_hash")
	var Overlay = load(OVERLAY_SCRIPT)
	var parts = ["renderer %d" % RENDERER_VERSION, _file_md5(Overlay.FONT_PATH)]
	var icons = Overlay.RESOURCE_ICONS.keys()
	icons.sort()
	for k in icons:
		parts.append(k + " " + _file_md5(Overlay.RESOURCE_ICONS[k]))
	parts.append(str(Overlay.SHAPE_ICONS))
	var result = _md5(PoolStringArray(parts).join("|"))
	Engine.set_meta("localized_images_assets_hash", result)
	return result

#the raw Korean entry of a card (Lang/card_data_ko.json, with the user
#override), as the overlay reads it ({} without one). A reprint without its
#own entry uses its original's (KoreanCardOverlay.korean_source_id()): the
#entry then also names it, and a change of the original's entry changes the
#reprint's translation hash
static func raw_korean_entry(card_id: String) -> Dictionary:
	var Overlay = load(OVERLAY_SCRIPT)
	var source = Overlay.korean_source_id(card_id) #loads the file once (Engine metadata)
	if !source:
		return {}
	var raw: Dictionary = Engine.get_meta("korean_card_data_raw") if Engine.has_meta("korean_card_data_raw") else {}
	var entry = raw.get(source, {})
	if source != card_id:
		return {"reprint_of": source, "entry": entry}
	return entry

#{translation, card_data, terms, layout, assets, input}: each an md5.
#- translation: the card's own Korean entry
#- card_data: the English fields the overlay reads
#- terms: the texts the overlay draws once translated (type name and traits
#  from translation.ko.csv, the converted Korean text): a changed CSV term
#  changes only the cards that use it
#- layout: the card's template (with its variant and CARD_OVERRIDES entry)
#  and the parts always kept in English
#- assets: renderer version, font, icons
#input: all of them; the image is current when its input hash is the same.
#The English image itself is checked apart (source size / time / md5)
static func input_hashes(card_id: String) -> Dictionary:
	var card_data = _cfc().get_card_by_id(card_id)
	if !card_data:
		return {}
	var Layout = load(LAYOUT_SCRIPT)
	var Overlay = load(OVERLAY_SCRIPT)
	var fields = {}
	for k in CARD_FIELDS:
		fields[k] = card_data.get(k, null)
	var raw = raw_korean_entry(card_id)
	var converted = Overlay.korean_data(card_id)
	#the overlay's own resolution of the translated texts (one throwaway
	#node: _get_texts() is an instance method)
	var probe = Overlay.new()
	var texts = probe._get_texts(card_data, converted)
	probe.free()
	var type_code = card_data.get("type_code", "")
	var template = Layout.get_template(card_id, type_code, Layout.template_variant(card_data))
	var result = {
		"translation": _md5(JSON.print(raw, "", true)),
		"card_data": _md5(JSON.print(fields, "", true)),
		"terms": _md5(JSON.print(texts, "", true)),
		"layout": _md5(var2str(template) + "|" + str(Layout.KEEP_ENGLISH)),
		"assets": assets_hash(),
	}
	result["input"] = _md5("%s|%s|%s|%s|%s" % [result["translation"], result["card_data"], result["terms"], result["layout"], result["assets"]])
	return result

#size and modification time of a file (cheap: no hashing), {} if missing
static func file_stamp(path: String) -> Dictionary:
	var f = File.new()
	if !f.file_exists(path):
		return {}
	var stamp = {"mtime": f.get_modified_time(path)}
	if f.open(path, File.READ) != OK:
		return {}
	stamp["size"] = f.get_len()
	f.close()
	return stamp

static func read_manifest(root: String) -> Dictionary:
	var f = File.new()
	var path = manifest_path(root)
	if !f.file_exists(path) or f.open(path, File.READ) != OK:
		return {}
	var parsed = parse_json(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("format", 0)) != MANIFEST_FORMAT:
		return {}
	return parsed

#
# display approval (UI 4-3-4b): an approval is tied to what was reviewed
#
#An approval in the approval file (KoreanCardLayout.APPROVAL_FILE) records the
#inputs of the reviewed image: input_hash (translation, card data fields,
#terms, layout, renderer / fonts / icons: input_hashes()), the English
#image's md5 and the output scale. It holds while they are the same: an
#image generated again from the same inputs keeps its approval, while a
#changed translation, term, layout, renderer, English image or scale needs a
#new review (REVIEW_NEEDED: neither the generated image nor the live overlay
#is shown, the English image is). Changes that don't change the drawn card
#(another card's translation, an unused term, the UI) keep the approval.
#The cards of KoreanCardLayout.ENABLED_CARDS (verified before UI 4-3-4) are
#LEGACY: approved whatever their inputs (their generated image is still
#only used while current, else the live overlay).
#Checked once per card (cached until reset_approval_states()): the input
#hashes and one md5 of the English image, no image analysis
const APPROVAL_LEGACY := "LEGACY"
const APPROVAL_OK := "APPROVED"
const APPROVAL_REVIEW := "REVIEW_NEEDED"
const APPROVAL_NONE := "NOT_APPROVED"

#{status, changed: [what differs from the approval]}
static func approval_state(card_id: String) -> Dictionary:
	var Layout = load(LAYOUT_SCRIPT)
	if card_id in Layout.ENABLED_CARDS:
		return {"status": APPROVAL_LEGACY, "changed": []}
	var approval = Layout.approved_cards().get(card_id, null)
	if typeof(approval) != TYPE_DICTIONARY:
		return {"status": APPROVAL_NONE, "changed": []}
	if !Engine.has_meta("korean_approval_states"):
		Engine.set_meta("korean_approval_states", {})
	var cache: Dictionary = Engine.get_meta("korean_approval_states")
	if cache.has(card_id):
		return cache[card_id]
	var changed = approval_changes(card_id, approval, input_hashes(card_id), _file_md5(_cfc().get_img_filename(card_id)))
	var state = {"status": APPROVAL_REVIEW if changed else APPROVAL_OK, "changed": changed}
	cache[card_id] = state
	return state

#what differs between an approval and the current inputs: [] when none.
#An approval without recorded inputs (hand written) is never current
static func approval_changes(card_id: String, approval: Dictionary, hashes: Dictionary, source_md5: String, scale := 1) -> Array:
	if !approval.get("input_hash", ""):
		return ["no input_hash recorded"]
	if !hashes:
		return ["card unknown"]
	var changed = []
	if approval["input_hash"] != hashes.get("input", ""):
		var parts = approval.get("hashes", {})
		if typeof(parts) != TYPE_DICTIONARY or !parts:
			#(an approval of UI 4-3-4: only the input hash was recorded)
			parts = {}
			changed.append("input (parts not recorded)")
		for k in (["translation", "card_data", "terms", "layout", "assets"] if parts else []):
			if parts.get(k, "") != hashes.get(k, ""):
				changed.append(k)
		if !changed:
			changed.append("input")
	if approval.get("source_md5", "") != source_md5:
		changed.append("english_image" if approval.get("source_md5", "") else "english_image (not recorded)")
	if int(approval.get("scale", 1)) != int(scale):
		changed.append("scale")
	return changed

static func reset_approval_states() -> void:
	if Engine.has_meta("korean_approval_states"):
		Engine.remove_meta("korean_approval_states")

#
# the game: which file to show
#
func reset() -> void:
	reset_approval_states()
	_locale = ""
	_manifest = {}
	_manifest_loaded = false
	_checked = {}
	_bad = {}
	_source_of = {}

#source: the English image path (cfc.get_img_filename()). Returns the
#generated image when it is current, else source. Other languages: source
func display_filename(card_id: String, source: String) -> String:
	if !enabled or !source:
		return source
	var locale = TranslationServer.get_locale()
	if !(locale in LOCALES):
		return source
	if locale != _locale:
		reset()
		_locale = locale
	if !_checked.has(card_id):
		_checked[card_id] = _validate(card_id, source)
	var generated: String = _checked[card_id]
	if !generated or _bad.has(generated):
		return source
	return generated

func _validate(card_id: String, source: String) -> String:
	if !_manifest_loaded:
		_manifest = read_manifest(root_for(_locale)).get("cards", {})
		_manifest_loaded = true
	var entry = _manifest.get(card_id, {})
	if entry.get("status", "") != "GENERATED":
		return ""
	#approved for display (UI 4-3-4): an image generated for review only is
	#never shown (the live overlay isn't either: English image)
	var card_data = _cfc().get_card_by_id(card_id)
	if !card_data or !load(OVERLAY_SCRIPT).is_enabled_for(card_id):
		return ""
	#an approval is for the image reviewed: same scale (and, through the
	#approval's input hash and English image md5, same inputs)
	var approval = load(LAYOUT_SCRIPT).approved_cards().get(card_id, null)
	if typeof(approval) == TYPE_DICTIONARY and !(card_id in load(LAYOUT_SCRIPT).ENABLED_CARDS):
		if approval.get("input_hash", "") != entry.get("input_hash", "") or approval.get("source_md5", "") != entry.get("source_md5", "") or int(approval.get("scale", 1)) != int(entry.get("scale", 1)):
			return ""
	#the English image it was made from: same file, same size and time
	if entry.get("source", "") != source:
		return ""
	var stamp = file_stamp(source)
	if !stamp or int(stamp["size"]) != int(entry.get("source_size", -1)) or int(stamp["mtime"]) != int(entry.get("source_mtime", -1)):
		return ""
	var output = root_for(_locale) + str(entry.get("output", ""))
	var out_stamp = file_stamp(output)
	if !out_stamp or int(out_stamp["size"]) != int(entry.get("output_size", -1)):
		return ""
	#the current translation, terms, layout and renderer
	if input_hashes(card_id).get("input", "") != entry.get("input_hash", ""):
		return ""
	_source_of[output] = source
	return output

#a generated image that could not be loaded: the English one from now on
#(until reset())
func mark_bad(path: String) -> void:
	if _source_of.has(path):
		_bad[path] = _source_of[path]
		push_warning("generated card image not readable, English image used: " + path)

func is_bad(path: String) -> bool:
	return _bad.has(path)

func source_for(path: String) -> String:
	return _source_of.get(path, "")
