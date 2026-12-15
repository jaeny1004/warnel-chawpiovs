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
#UI 4-3-5d: the renderer's code is part of every card's input hash ("code",
#code_hash()): a change of the drawing / measuring code makes every generated
#image stale (to generate again and compare), without bumping
#RENDERER_VERSION by hand. What decides whether an image may be SHOWN is no
#longer the renderer inputs but the image itself: an approval records the
#reviewed image's md5 (output_md5) and the inputs that carry the card's
#meaning (SEMANTIC_PARTS). See approval_state() and _validate()
const SEMANTIC_PARTS := ["translation", "card_data", "terms"]
const RENDER_PARTS := ["layout", "assets", "code"]
#source files whose code draws the image. Layout: from its first function on
#(its templates are hashed per card in "layout"). Generator: between the
#markers (the rendering itself, not the manifest / approval bookkeeping)
const GENERATOR_SCRIPT := "res://src/wc/localization/CardImageGenerator.gd"
const RENDER_CODE_BEGIN := "#<render-code>"
const RENDER_CODE_END := "#</render-code>"
const LAYOUT_SCRIPT := "res://src/wc/KoreanCardLayout.gd"
const OVERLAY_SCRIPT := "res://src/wc/KoreanCardOverlay.gd"
#English card data fields the overlay reads (KoreanCardOverlay.compute_plan(),
#_get_texts(), KoreanCardLayout.template_variant())
const CARD_FIELDS := ["Name", "shortname", "subname", "type_code", "type_name", "traits",
		"text", "real_text", "flavor", "is_unique", "stage", "original_stage", "_horizontal"]

#false: always the English image (+ overlay). Debug / measures only
var enabled := true
#tests only (UI 4-3-5d): another folder instead of user://Localized/<locale>/
var root_override := ""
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

#md5 of the drawing code (KoreanCardOverlay.gd, the functions of
#KoreanCardLayout.gd, the render part of CardImageGenerator.gd), once per run.
#"" in an exported game (no script sources): the game doesn't need it (an
#approved image is checked by its md5), only the generator and the live
#overlay's "same renderer as reviewed" test do
static func code_hash() -> String:
	if Engine.has_meta("localized_images_code_hash"):
		return Engine.get_meta("localized_images_code_hash")
	var parts = []
	var overlay = _read_text(OVERLAY_SCRIPT)
	var layout = _read_text(LAYOUT_SCRIPT)
	var generator = _read_text(GENERATOR_SCRIPT)
	var result = ""
	if overlay and layout and generator:
		parts.append(overlay)
		var first_func = layout.find("\nstatic func ")
		parts.append(layout.substr(first_func) if first_func >= 0 else layout)
		var b = generator.find(RENDER_CODE_BEGIN)
		var e = generator.find(RENDER_CODE_END)
		parts.append(generator.substr(b, e - b) if b >= 0 and e > b else generator)
		result = _md5(PoolStringArray(parts).join("\n|\n"))
	Engine.set_meta("localized_images_code_hash", result)
	return result

static func _read_text(path: String) -> String:
	var f = File.new()
	if !f.file_exists(path) or f.open(path, File.READ) != OK:
		return ""
	var text = f.get_as_text()
	f.close()
	return text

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
#- code: the drawing code (code_hash())
#input: all of them; the image is current when its input hash is the same.
#translation / card_data / terms carry what the card SAYS (SEMANTIC_PARTS);
#layout / assets / code only how it is drawn (RENDER_PARTS)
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
		"code": code_hash(),
	}
	result["input"] = _md5("%s|%s|%s|%s|%s|%s" % [result["translation"], result["card_data"], result["terms"], result["layout"], result["assets"], result["code"]])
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
# display approval (UI 4-3-4b, UI 4-3-5d)
#
#An approval in the approval file (KoreanCardLayout.APPROVAL_FILE) records
#what was reviewed: the inputs (input_hash and its parts, input_hashes()), the
#English image's md5, the scale and (UI 4-3-5d, approval format 2) the md5 /
#size of the reviewed image itself (output_md5, output_size).
#- status (approval_state()): APPROVED while what the card SAYS is the same
#  (SEMANTIC_PARTS: translation, English card data, drawn terms), the English
#  image and the scale too; else REVIEW_NEEDED (English image shown). A
#  changed meaning always needs a review, even if the image came out the same.
#- the generated image is shown only if it IS the reviewed one (format 2:
#  same output_md5, _validate()). A changed renderer (layout / assets / code)
#  thus never puts an unreviewed image on screen: the new image is a
#  candidate (CardImageGenerator) until approved, the reviewed one stays.
#- the live overlay (no generated image) is drawn by the current renderer: it
#  is used only while the renderer inputs are those reviewed
#  (render_changed empty, is_live_overlay_approved()).
#An approval of format 1 (no output_md5) keeps the old rule: its image is
#shown only while the full input hash is the one approved and current.
#The cards of KoreanCardLayout.ENABLED_CARDS (verified before UI 4-3-4) are
#LEGACY: approved whatever their inputs.
#Checked once per card (cached until reset_approval_states()): the input
#hashes and one md5 of the English image, no image analysis
const APPROVAL_LEGACY := "LEGACY"
const APPROVAL_OK := "APPROVED"
const APPROVAL_REVIEW := "REVIEW_NEEDED"
const APPROVAL_NONE := "NOT_APPROVED"

#{status, changed: [what differs that needs a review],
# render_changed: [renderer inputs that differ: layout / assets / code]}
static func approval_state(card_id: String) -> Dictionary:
	var Layout = load(LAYOUT_SCRIPT)
	if card_id in Layout.ENABLED_CARDS:
		return {"status": APPROVAL_LEGACY, "changed": [], "render_changed": []}
	var approval = Layout.approved_cards().get(card_id, null)
	if typeof(approval) != TYPE_DICTIONARY:
		return {"status": APPROVAL_NONE, "changed": [], "render_changed": []}
	if !Engine.has_meta("korean_approval_states"):
		Engine.set_meta("korean_approval_states", {})
	var cache: Dictionary = Engine.get_meta("korean_approval_states")
	if cache.has(card_id):
		return cache[card_id]
	var hashes = input_hashes(card_id)
	var changed = approval_changes(card_id, approval, hashes, _file_md5(_cfc().get_img_filename(card_id)))
	var state = {"status": APPROVAL_REVIEW if changed else APPROVAL_OK, "changed": changed,
			"render_changed": render_changes(approval, hashes)}
	cache[card_id] = state
	return state

#what differs between an approval and the current inputs that needs a new
#review: [] when none. Format 2 (output_md5 recorded): the semantic parts,
#English image and scale. Format 1: any input (the image is tied to the
#inputs). An approval without recorded inputs (hand written) is never current
static func approval_changes(card_id: String, approval: Dictionary, hashes: Dictionary, source_md5: String, scale := 1) -> Array:
	if !approval.get("input_hash", ""):
		return ["no input_hash recorded"]
	if !hashes:
		return ["card unknown"]
	var changed = []
	var parts = approval.get("hashes", {})
	if typeof(parts) != TYPE_DICTIONARY:
		parts = {}
	if approval.get("output_md5", "") and parts:
		for k in SEMANTIC_PARTS:
			if parts.get(k, "") != hashes.get(k, ""):
				changed.append(k)
	elif approval["input_hash"] != hashes.get("input", ""):
		if !parts:
			#(an approval of UI 4-3-4: only the input hash was recorded)
			changed.append("input (parts not recorded)")
		for k in (SEMANTIC_PARTS + RENDER_PARTS if parts else []):
			if parts.get(k, "") != hashes.get(k, ""):
				changed.append(k)
		if !changed:
			changed.append("input")
	if approval.get("source_md5", "") != source_md5:
		changed.append("english_image" if approval.get("source_md5", "") else "english_image (not recorded)")
	if int(approval.get("scale", 1)) != int(scale):
		changed.append("scale")
	return changed

#renderer inputs that differ from the approval (layout / assets / code):
#the reviewed image may still be shown (format 2), the live overlay may not
static func render_changes(approval: Dictionary, hashes: Dictionary) -> Array:
	if !hashes:
		return ["card unknown"]
	if approval.get("input_hash", "") == hashes.get("input", ""):
		return []
	var parts = approval.get("hashes", {})
	if typeof(parts) != TYPE_DICTIONARY or !parts:
		return ["input"]
	var changed = []
	for k in RENDER_PARTS:
		if parts.get(k, "") != hashes.get(k, ""):
			changed.append(k)
	return changed if changed else ["input"]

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

func _root() -> String:
	return root_override if root_override else root_for(_locale)

func _validate(card_id: String, source: String) -> String:
	if !_manifest_loaded:
		_manifest = read_manifest(_root()).get("cards", {})
		_manifest_loaded = true
	var entry = _manifest.get(card_id, {})
	if entry.get("status", "") != "GENERATED":
		return ""
	#approved for display (UI 4-3-4): an image generated for review only is
	#never shown (the live overlay isn't either: English image). The approval
	#must hold for what the card says now (approval_state())
	var card_data = _cfc().get_card_by_id(card_id)
	if !card_data or !load(OVERLAY_SCRIPT).is_enabled_for(card_id):
		return ""
	var Layout = load(LAYOUT_SCRIPT)
	var approval = Layout.approved_cards().get(card_id, null)
	var legacy = card_id in Layout.ENABLED_CARDS
	var by_output = !legacy and typeof(approval) == TYPE_DICTIONARY and approval.get("output_md5", "") != ""
	if typeof(approval) == TYPE_DICTIONARY and !legacy:
		#the image is the one reviewed: same English image and scale and
		#(format 2) the same image file contents as approved
		if approval.get("source_md5", "") != entry.get("source_md5", "") or int(approval.get("scale", 1)) != int(entry.get("scale", 1)):
			return ""
		if by_output and approval["output_md5"] != entry.get("output_md5", ""):
			return ""
		if !by_output and approval.get("input_hash", "") != entry.get("input_hash", ""):
			return ""
	#the English image it was made from: same file, same size and time
	if entry.get("source", "") != source:
		return ""
	var stamp = file_stamp(source)
	if !stamp or int(stamp["size"]) != int(entry.get("source_size", -1)) or int(stamp["mtime"]) != int(entry.get("source_mtime", -1)):
		return ""
	var output = _root() + str(entry.get("output", ""))
	var out_stamp = file_stamp(output)
	if !out_stamp or int(out_stamp["size"]) != int(entry.get("output_size", -1)):
		return ""
	if by_output:
		#the file itself, once per card until reset() (a damaged / replaced
		#image of the same size is never shown)
		if _file_md5(output) != approval["output_md5"]:
			return ""
	elif input_hashes(card_id).get("input", "") != entry.get("input_hash", ""):
		#format 1 / legacy: the current translation, terms, layout and renderer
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
