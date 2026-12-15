# Generates the Korean card images: the English card image with the live
# Korean overlay (KoreanCardOverlay.gd, unchanged) drawn over it in an
# offscreen Viewport, saved as PNG. No layout of its own: what is drawn, and
# whether a card can be drawn at all, come from the overlay and the checker
# (KoreanCardChecker.check_card(): only PASS cards are generated; any other
# card keeps the English image + the live overlay in the game).
#
# Only the card's static picture is drawn: no card scene, so no tokens,
# damage, exhausted state, highlights, hover or other game UI.
#
# Output (root: user://Localized/<locale>/ by default):
#   cards/<pack>/<code>.png   one image per card face (same pack / code as
#                             the English image: faces a / b, linked cards and
#                             reprints each have their own code)
#   manifest.json             one entry per generated (or refused) card
#   logs/generate_<time>.json run report: every card's status and reason
# Files are written to "<name>.tmp.png" / "manifest.json.tmp", checked, then
# moved over the old file:
# an interrupted run never leaves a half written image or manifest.
#
# UI 4-3-5d — approved images are never replaced unreviewed: when a card has
# an approval with output_md5 (approval format 2), a new render that differs
# from the approved image is written as a CANDIDATE
# (candidates/<pack>/<code>.png, manifest entry "candidate") and the approved
# image and its entry stay as they are; a render identical to the approved
# image changes no file (UNCHANGED_OUTPUT). --approve promotes a reviewed
# candidate. A refused new render never deletes an approved image.
#
# Statuses: GENERATED, UP_TO_DATE, SKIPPED (with the reason: no Korean data,
# layout not supported, overlay verdict not PASS, English image missing...),
# FAILED (render / save error). With --dry-run: WOULD_GENERATE instead of
# GENERATED, nothing written. With --verify: OK / STALE / MISSING / DAMAGED.
#
# Used by src/wc/debug/CardImageGenerate.tscn. Never used during play.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Node

const Images = preload("res://src/wc/localization/LocalizedCardImages.gd")
const Layout = preload("res://src/wc/KoreanCardLayout.gd")
const OverlayScript = preload("res://src/wc/KoreanCardOverlay.gd")
const Checker = preload("res://src/wc/KoreanCardChecker.gd")

const GENERATED := "GENERATED"
const UP_TO_DATE := "UP_TO_DATE"
const SKIPPED := "SKIPPED"
const FAILED := "FAILED"
const WOULD_GENERATE := "WOULD_GENERATE"
#manifest written every N generated cards (and at the end)
const SAVE_EVERY := 20

var locale := "ko"
var root := ""
var scale := 1
var force := false
var dry_run := false
#FuncRef(text) for progress lines
var logger = null

var _manifest := {}
var _checker = null
var _viewport: Viewport = null
var _holder: Control = null
var _art: TextureRect = null
var _unsaved := 0

#parent of the overlay in the viewport: the overlay reads these two from its
#parent (CardFront has them)
const HOLDER_SOURCE := "extends Control\nvar art_filename := \"\"\nvar shader_active := false\n"

func _log(text: String) -> void:
	if logger:
		logger.call_func(text)
	else:
		print(text)

func setup(p_root: String, p_scale: int) -> void:
	root = p_root if p_root.ends_with("/") else p_root + "/"
	scale = p_scale
	_manifest = Images.read_manifest(root)
	if !_manifest:
		_manifest = {"format": Images.MANIFEST_FORMAT, "locale": locale, "cards": {}}
	_checker = Checker.new()

func cleanup() -> void:
	if _checker:
		_checker.cleanup()
		_checker = null
	if is_instance_valid(_viewport):
		_viewport.queue_free()

#
# which cards
#
#options: {all, cards: [ids], packs: [codes], types: [type codes], failed}
#Without all / cards / packs / types / failed: every card with Korean data
func select_cards(options: Dictionary) -> Array:
	var ids = {}
	var any_filter = options.get("cards", []) or options.get("packs", []) or options.get("types", []) or options.get("failed", false)
	if options.get("all", false) or !any_filter:
		#every card with Korean data: its own entry, or a reprint using its
		#original's (KoreanCardOverlay.korean_source_id())
		for id in cfc.card_definitions:
			if OverlayScript.has_korean_data(id):
				ids[id] = true
	for id in options.get("cards", []):
		ids[id] = true
	var packs = options.get("packs", [])
	var types = options.get("types", [])
	if packs or types:
		for id in cfc.card_definitions:
			var d = cfc.card_definitions[id]
			if packs and !(d.get("_set", "") in packs):
				continue
			if types and !(d.get("type_code", "") in types):
				continue
			ids[id] = true
	if options.get("failed", false):
		for id in _manifest["cards"]:
			var e = _manifest["cards"][id]
			if e.get("status", "") == FAILED or e.get("last_run", "") == FAILED:
				ids[id] = true
	var result = ids.keys()
	result.sort()
	return result

#
# one card
#
#{card_id, status, reason, ms}
func process_card(card_id: String) -> Dictionary:
	var t0 = OS.get_ticks_usec()
	var result = yield(_process_card(card_id), "completed")
	result["card_id"] = card_id
	result["ms"] = (OS.get_ticks_usec() - t0) / 1000.0
	return result

func _process_card(card_id: String):
	yield(get_tree(), "idle_frame")
	var card_data = cfc.get_card_by_id(card_id)
	if !card_data:
		return {"status": SKIPPED, "reason": "unknown card id"}
	if !OverlayScript.has_korean_data(card_id):
		#not recorded in the manifest: an untranslated card is never "done"
		return {"status": SKIPPED, "reason": "no Korean data"}
	var type_code = card_data.get("type_code", "")
	#can be drawn in Korean (data, template): display approval is not needed
	#to generate (the image is then for review: the game shows it only once
	#the card is approved, KoreanCardLayout.is_display_approved())
	var drawable = Layout.generation_check(card_id, type_code, true)
	var entry = _base_entry(card_id, card_data)
	if drawable:
		return _refuse(entry, "can't be drawn in Korean: " + drawable)
	var source = cfc.get_img_filename(card_id)
	var source_stamp = Images.file_stamp(source)
	if !source_stamp:
		return _refuse(entry, "English image missing: " + source)
	var hashes = Images.input_hashes(card_id)
	entry["source"] = source
	entry["source_size"] = source_stamp["size"]
	entry["source_mtime"] = source_stamp["mtime"]
	entry["hashes"] = hashes.duplicate()
	entry["hashes"].erase("input")
	entry["input_hash"] = hashes["input"]

	var old = _manifest["cards"].get(card_id, {})
	var output = root + entry["output"]
	var protected = _protected_approval(card_id, old, output)
	if !force and _is_current(old, entry, output):
		if old.get("display_approved", null) != entry["display_approved"]:
			old["display_approved"] = entry["display_approved"]
			_unsaved += 1
		return {"status": UP_TO_DATE, "reason": "" if entry["display_approved"] else "for review: not approved for display"}

	#what the game would draw: only a complete Korean card is generated
	var row = _checker.check_card(card_id)
	entry["verdict"] = row["verdict"]
	entry["kept_english"] = row["kept_english"]
	#UI 4-3-5d: generated, but a person must look at this part first
	if row.get("visual_review", ""):
		entry["visual_review"] = row["visual_review"]
	else:
		entry.erase("visual_review")
	if row["verdict"] != "PASS":
		if protected:
			return _refuse_keeping_approved(old, entry, "overlay verdict %s: %s" % [row["verdict"], row["reasons"]])
		return _refuse(entry, "overlay verdict %s: %s" % [row["verdict"], row["reasons"]])
	if dry_run:
		return {"status": WOULD_GENERATE, "reason": "changed" if old else "new"}

	var source_image = WCUtils.load_img(source)
	if !source_image:
		return _fail(entry, "English image not readable: " + source)
	source_image.convert(Image.FORMAT_RGBA8)
	var rendered = yield(_render(card_id, source, source_image), "completed")
	if rendered is String:
		return _fail(entry, rendered)
	if rendered is Dictionary:
		if protected:
			return _refuse_keeping_approved(old, entry, rendered["residue"])
		return _refuse(entry, rendered["residue"])
	if protected:
		return _store_beside_approved(card_id, old, entry, rendered, source, protected)
	var saved = _save_image(rendered, output)
	if saved:
		return _fail(entry, saved)
	var out_stamp = Images.file_stamp(output)
	entry["source_md5"] = File.new().get_md5(source)
	entry["output_size"] = out_stamp["size"]
	entry["output_md5"] = File.new().get_md5(output)
	entry["output_width"] = rendered.get_width()
	entry["output_height"] = rendered.get_height()
	entry["english_residue"] = last_residue
	_note_restoration(entry)
	entry["status"] = GENERATED
	entry["reason"] = ""
	entry["last_run"] = GENERATED
	_manifest["cards"][card_id] = entry
	_unsaved += 1
	if _unsaved >= SAVE_EVERY:
		save_manifest()
	return {"status": GENERATED, "reason": "" if entry["display_approved"] else "for review: not approved for display", "output": output}

#the approval whose image must be kept (format 2 with its image in place:
#same md5 as the manifest entry and the file), else {}
func _protected_approval(card_id: String, old: Dictionary, output: String) -> Dictionary:
	if card_id in Layout.ENABLED_CARDS:
		return {}
	var approval = Layout.approved_cards().get(card_id, null)
	if typeof(approval) != TYPE_DICTIONARY or !approval.get("output_md5", ""):
		return {}
	if old.get("status", "") != GENERATED or old.get("output_md5", "") != approval["output_md5"]:
		return {}
	if File.new().get_md5(output) != approval["output_md5"]:
		return {}
	return approval

static func candidate_output(relative: String) -> String:
	return "candidates/" + relative.trim_prefix("cards/")

#a card with an approved image: the new render is compared with it.
#Identical: no file changes, the entry gets the current inputs
#(UNCHANGED_OUTPUT: the reviewed image IS the current one; its approval can be
#carried to these inputs with --carry-approvals). Different: written as the
#candidate, the approved image and entry are kept (CANDIDATE)
func _store_beside_approved(card_id: String, old: Dictionary, entry: Dictionary, rendered: Image, source: String, approval: Dictionary) -> Dictionary:
	var rel = candidate_output(entry["output"])
	var cand_path = root + rel
	var saved = _save_image(rendered, cand_path)
	if saved:
		return _fail(entry, saved)
	var f = File.new()
	var md5 = f.get_md5(cand_path)
	var dir = Directory.new()
	if md5 == approval["output_md5"]:
		# warning-ignore:return_value_discarded
		dir.remove(cand_path)
		_remove_candidate(old.duplicate(true))
		var kept = entry.duplicate(true)
		for k in ["output_size", "output_md5", "output_width", "output_height"]:
			kept[k] = old.get(k)
		kept["source_md5"] = f.get_md5(source)
		kept["status"] = GENERATED
		kept["reason"] = ""
		kept["last_run"] = GENERATED
		kept["same_as_approved"] = true
		kept["english_residue"] = last_residue
		_manifest["cards"][card_id] = kept
		_unsaved += 1
		return {"status": "UNCHANGED_OUTPUT", "reason": "same image as approved"}
	var cand_stamp = Images.file_stamp(cand_path)
	var kept_old = old.duplicate(true)
	kept_old["candidate"] = {"output": rel, "output_md5": md5, "output_size": cand_stamp["size"],
			"output_width": rendered.get_width(), "output_height": rendered.get_height(),
			"input_hash": entry["input_hash"], "hashes": entry["hashes"], "source": entry["source"],
			"source_size": entry["source_size"], "source_mtime": entry["source_mtime"],
			"source_md5": f.get_md5(source), "scale": scale, "verdict": entry.get("verdict", ""),
			"kept_english": entry.get("kept_english", ""), "english_residue": last_residue, "renderer_version": Images.RENDERER_VERSION,
			"generated_at": _now()}
	_note_restoration(kept_old["candidate"])
	kept_old.erase("candidate_refused")
	kept_old["last_run"] = "CANDIDATE"
	_manifest["cards"][card_id] = kept_old
	_unsaved += 1
	return {"status": "CANDIDATE", "reason": "differs from the approved image: to review", "output": cand_path}

#P11: how the image was made when local restoration was used (which parts,
#the letters left, always to review: never approved automatically, like any
#new image). Nothing for the other images
func _note_restoration(entry: Dictionary) -> void:
	entry.erase("restoration")
	if last_inpaint:
		entry["restoration"] = {"method": "local letter restoration (P11)", "parts": last_inpaint,
				"letters_left": last_restored_residue, "review_needed": true}

#an approved card whose new render is refused: the approved image stays
func _refuse_keeping_approved(old: Dictionary, entry: Dictionary, reason: String) -> Dictionary:
	if dry_run:
		return {"status": SKIPPED, "reason": reason}
	var kept = old.duplicate(true)
	kept["candidate_refused"] = reason
	kept["last_input_hash"] = entry.get("input_hash", "")
	kept["last_run"] = SKIPPED
	_remove_candidate(kept)
	_manifest["cards"][entry["card_id"]] = kept
	_unsaved += 1
	return {"status": SKIPPED, "reason": "approved image kept; new render refused: " + reason}

func _remove_candidate(e: Dictionary) -> void:
	var c = e.get("candidate", {})
	if typeof(c) == TYPE_DICTIONARY and c.get("output", ""):
		var dir = Directory.new()
		if dir.file_exists(root + c["output"]):
			# warning-ignore:return_value_discarded
			dir.remove(root + c["output"])
	e.erase("candidate")

func _base_entry(card_id: String, card_data: Dictionary) -> Dictionary:
	var code = str(card_data.get("_code", card_id))
	var face = ""
	var last = code.right(code.length() - 1)
	if last.to_lower() != last.to_upper():
		face = last.to_lower()
	return {
		"card_id": card_id,
		"face": face,
		"linked_to": str(card_data.get("linked_to_code", card_data.get("back_card_code", ""))),
		"duplicate_of": str(card_data.get("duplicate_of_code", "")),
		#the Korean entry used (a reprint: its original's)
		"korean_source": OverlayScript.korean_source_id(card_id),
		#shown in the game? (not part of the image: checked by the game itself)
		"display_approved": Layout.is_display_approved(card_id),
		"pack": card_data.get("_set", ""),
		"type": card_data.get("type_code", ""),
		"locale": locale,
		"scale": scale,
		"output": Images.relative_output(card_data),
		"renderer_version": Images.RENDERER_VERSION,
		"generated_at": _now(),
	}

#an image made from the same English image, data, layout, renderer and scale
func _is_current(old: Dictionary, entry: Dictionary, output: String) -> bool:
	#(a card whose last run failed is always tried again)
	if old.get("status", "") != GENERATED or old.get("last_run", "") == FAILED:
		return false
	#an approved image kept beside a candidate / refused render made from
	#the current inputs: nothing more to do
	var cand = old.get("candidate", {})
	if typeof(cand) == TYPE_DICTIONARY and cand and str(cand.get("input_hash", "")) == str(entry.get("input_hash", "")) \
			and str(cand.get("source_mtime", "")) == str(entry.get("source_mtime", "")) and int(cand.get("scale", 1)) == scale:
		return File.new().get_md5(root + str(cand.get("output", ""))) == cand.get("output_md5", "")
	if old.get("candidate_refused", "") and old.get("last_input_hash", "") == entry.get("input_hash", ""):
		return true
	for k in ["source", "source_size", "source_mtime", "input_hash", "scale", "output"]:
		if str(old.get(k, "")) != str(entry.get(k, "")):
			return false
	var stamp = Images.file_stamp(output)
	if !stamp or int(stamp["size"]) != int(old.get("output_size", -1)):
		return false
	#the image file itself (a damaged file of the same size); cheap here, not
	#done by the game
	return File.new().get_md5(output) == old.get("output_md5", "")

#a card that is not generated: recorded (with why), its old image removed so
#that the game can't show an outdated one (it is stale anyway: the game
#checks the hashes too)
func _refuse(entry: Dictionary, reason: String) -> Dictionary:
	if dry_run:
		return {"status": SKIPPED, "reason": reason}
	entry["status"] = SKIPPED
	entry["reason"] = reason
	_replace_entry(entry)
	return {"status": SKIPPED, "reason": reason}

#a render / save error: the previous image and its entry are kept as they
#were (an image still current for its inputs stays usable by the game; a
#stale one is refused by the game's hash check anyway). The failure is noted
#in last_run / last_failure (--failed selects these cards)
func _fail(entry: Dictionary, reason: String) -> Dictionary:
	var old = _manifest["cards"].get(entry["card_id"], {})
	var kept = old.duplicate(true) if old else entry
	if !old:
		kept["status"] = FAILED
		kept["reason"] = reason
	kept["last_run"] = FAILED
	kept["last_failure"] = reason
	kept["last_failure_at"] = _now()
	_manifest["cards"][entry["card_id"]] = kept
	_unsaved += 1
	return {"status": FAILED, "reason": reason}

func _replace_entry(entry: Dictionary) -> void:
	var old = _manifest["cards"].get(entry["card_id"], {})
	if old.get("output", ""):
		var dir = Directory.new()
		if dir.file_exists(root + old["output"]):
			# warning-ignore:return_value_discarded
			dir.remove(root + old["output"])
	_manifest["cards"][entry["card_id"]] = entry
	_unsaved += 1

#
# rendering
#
#<render-code> (hashed into every card's input: LocalizedCardImages.code_hash())
func _ensure_viewport(size: Vector2) -> void:
	if !is_instance_valid(_viewport):
		_viewport = Viewport.new()
		_viewport.transparent_bg = true
		_viewport.usage = Viewport.USAGE_2D
		_viewport.disable_3d = true
		_viewport.hdr = false
		#read back the right way up (get_data() gives the rows as rendered)
		_viewport.render_target_v_flip = true
		_viewport.render_target_update_mode = Viewport.UPDATE_DISABLED
		add_child(_viewport)
		var script = GDScript.new()
		script.source_code = HOLDER_SOURCE
		# warning-ignore:return_value_discarded
		script.reload()
		_holder = Control.new()
		_holder.set_script(script)
		_viewport.add_child(_holder)
		_art = TextureRect.new()
		_art.expand = true
		_art.stretch_mode = TextureRect.STRETCH_SCALE
		_holder.add_child(_art)
	_viewport.size = size
	_holder.rect_size = size
	_art.rect_position = Vector2.ZERO
	_art.rect_size = size

#UI 4-3-5d: English text ink pixels allowed to stay unchanged after the
#covers (see _render)
#(measured on the 194 main scheme faces: 0-7 where nothing is left, 63-711
#where English letters or stripes stay: 16073b, 04129a, 27116a, 27101a)
const MAX_RESIDUE_PIXELS := 20
#the residue of the last _render() (-1: no text box cover)
var last_residue := -1
#P11: the part of it found in restored areas, and how the last render was
#made (the overlay's plan "inpaint": "" when not restored)
var last_restored_residue := -1
var last_inpaint := ""
#the image (Image), an error (String) or {"residue": reason} (English text
#left visible: not drawable, like a check that fails)
func _render(card_id: String, source: String, source_image: Image):
	var out_size = source_image.get_size() * scale
	_ensure_viewport(out_size)
	var texture = ImageTexture.new()
	#filtered: smooth when drawn bigger (2x)
	texture.create_from_image(source_image, Texture.FLAG_FILTER)
	_art.texture = texture
	_holder.art_filename = source
	var overlay = OverlayScript.new()
	overlay.name = "KoreanCardOverlay"
	_holder.add_child(overlay)
	overlay.setup(card_id, _art)
	_viewport.render_target_update_mode = Viewport.UPDATE_ALWAYS
	#two drawn frames: the overlay's _draw() runs in the first one
	for _i in 2:
		yield(VisualServer, "frame_post_draw")
	var image: Image = _viewport.get_texture().get_data()
	#UI 4-3-5d: what is left of the English text: drawn again with the covers
	#only, the English text's ink pixels still dark there are counted (the covers' paper
	#is light)
	#(the analysis can't see covers that don't draw: 16084b, 16083b showed
	#English letters under or beside the Korean, checked PASS)
	var residue = 0
	last_residue = -1
	last_restored_residue = -1
	last_inpaint = str(overlay.last_plan.get("inpaint", ""))
	var english = overlay.english_text_pixels()
	var band_points = overlay.english_band_pixels()
	#P11: parts whose letters were restored (KoreanCardOverlay._draw_restored)
	var restored = overlay.last_plan.get("inpaint", "") != ""
	if english or band_points or restored:
		overlay.covers_only = true
		overlay.update()
		for _i in 2:
			yield(VisualServer, "frame_post_draw")
		var covered: Image = _viewport.get_texture().get_data()
		covered.convert(Image.FORMAT_RGBA8)
		covered.lock()
		#a pixel still dark counts unless it is on a straight dark line, or
		#(P10) part of a dark shape much larger than a letter: the frame's
		#ornaments and borders the text lines touch (16101, 21030: 23-41
		#"residue" pixels, no English there); a letter left is a shape of its
		#own (16073b's first letters still count)
		var unit_px = scale * source_image.get_width() / overlay._units.x
		var shapes = {}
		for p in english:
			var q = (p * scale).floor()
			if q.x >= covered.get_width() or q.y >= covered.get_height():
				continue
			var b = covered.get_pixelv(q)
			if (b.r + b.g + b.b) / 3.0 < 0.45 and !_on_straight_line(covered, p, scale) and !_in_frame_shape(covered, q, unit_px, shapes):
				residue += 1
		#titles, type tags: a pixel of the English text unchanged after the
		#cover and unlike the band's clean column on its row (the band's own
		#borders are like it: not counted)
		source_image.lock()
		for pair in band_points:
			var p = pair[0]
			var q = (p * scale).floor()
			if q.x >= covered.get_width() or q.y >= covered.get_height():
				continue
			var a = source_image.get_pixelv(p)
			var b = covered.get_pixelv(q)
			var c = source_image.get_pixelv(pair[1])
			if abs(a.r - b.r) + abs(a.g - b.g) + abs(a.b - b.b) < 0.2 and abs(a.r - c.r) + abs(a.g - c.g) + abs(a.b - c.b) > 0.6:
				residue += 1
		source_image.unlock()
		covered.unlock()
		#P11: letters left where they were restored (the same detector as the
		#restoration, more sensitive)
		if restored:
			last_restored_residue = overlay.restored_letter_pixels(covered, scale)
			residue += last_restored_residue
	_viewport.render_target_update_mode = Viewport.UPDATE_DISABLED
	var diagnostics = overlay.diagnostics.duplicate()
	_holder.remove_child(overlay)
	overlay.free()
	_art.texture = null
	if !image or image.get_size() != out_size:
		return "render failed: no image or wrong size"
	if diagnostics:
		return "render differs from the check: " + str(diagnostics)
	last_residue = residue
	if residue > MAX_RESIDUE_PIXELS:
		return {"residue": "English text left visible after the covers: %d of its %d ink pixels" % [residue, english.size()]}
	image.convert(Image.FORMAT_RGBA8)
	_restore_edges(image, source_image)
	return image

#the rounded corners and soft edges of the English image (alpha < 1) are
#copied as they are: drawing them over a transparent viewport darkens their
#colours. Never under the Korean text (no text at the card's edges)
func _restore_edges(image: Image, source_image: Image) -> void:
	var src = source_image
	if src.get_size() != image.get_size():
		src = source_image.duplicate()
		src.resize(int(image.get_width()), int(image.get_height()), Image.INTERPOLATE_BILINEAR)
	image.lock()
	src.lock()
	var w = image.get_width()
	var h = image.get_height()
	for y in h:
		var x = 0
		while x < w and src.get_pixel(x, y).a < 0.999:
			image.set_pixel(x, y, src.get_pixel(x, y))
			x += 1
		var stop = x
		x = w - 1
		while x >= stop and src.get_pixel(x, y).a < 0.999:
			image.set_pixel(x, y, src.get_pixel(x, y))
			x -= 1
	image.unlock()
	src.unlock()

#UI 4-3-5d: true if the dark pixel of the covered render at texture pixel p
#is on a straight dark run (in texture pixel steps) of at least 15 pixels
#up and down or 40 across: a frame line, border, set bar or icon outline
#(04130, 27030a, 20023, 45064 were counted for them). Letters' strokes are
#shorter, also when they touch a frame line (letters left at the edge of a
#cover: 27101a, 50172; dark areas were tried, those letters joined the line)
#P10: the dark (under 0.45) 8-connected shape of covered at q is larger
#than any letter: FRAME_SHAPE_UNITS high or wide (card units, unit_px pixels
#each). Searched up to that size (then it is a frame), results kept per
#pixel in seen (a shape is searched once)
const FRAME_SHAPE_UNITS := Vector2(60, 16)
static func _in_frame_shape(covered: Image, q: Vector2, unit_px: float, seen: Dictionary) -> bool:
	if seen.has(q):
		return seen[q]
	var limit = FRAME_SHAPE_UNITS * unit_px
	var shape = [q]
	var inside = {q: true}
	var lo = q
	var hi = q
	var large = false
	var n = 0
	while n < shape.size() and !large:
		var p: Vector2 = shape[n]
		n += 1
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var r = p + Vector2(dx, dy)
				if inside.has(r) or r.x < 0 or r.y < 0 or r.x >= covered.get_width() or r.y >= covered.get_height():
					continue
				var c = covered.get_pixelv(r)
				if (c.r + c.g + c.b) / 3.0 >= 0.45:
					continue
				inside[r] = true
				shape.append(r)
				lo = Vector2(min(lo.x, r.x), min(lo.y, r.y))
				hi = Vector2(max(hi.x, r.x), max(hi.y, r.y))
				if hi.x - lo.x + 1 > limit.x or hi.y - lo.y + 1 > limit.y:
					large = true
	#(a large shape's pixels found so far are of it too)
	for p in inside:
		seen[p] = large
	return large

static func _on_straight_line(covered: Image, p: Vector2, scale: float) -> bool:
	for dirs in [[Vector2(0, 1), Vector2(0, -1), 15], [Vector2(1, 0), Vector2(-1, 0), 40]]:
		var run = 1
		for d in [dirs[0], dirs[1]]:
			var n = p + d
			while run < dirs[2]:
				var q = (n * scale).floor()
				if n.x < 0 or n.y < 0 or q.x >= covered.get_width() or q.y >= covered.get_height():
					break
				var c = covered.get_pixelv(q)
				if (c.r + c.g + c.b) / 3.0 >= 0.45:
					break
				run += 1
				n += d
		if run >= dirs[2]:
			return true
	return false

#</render-code>

#"" or an error. Written next to the target, read back, then moved over it
func _save_image(image: Image, output: String) -> String:
	var dir = Directory.new()
	# warning-ignore:return_value_discarded
	dir.make_dir_recursive(output.get_base_dir())
	#(Image.load() picks the format from the extension: .png last)
	var tmp = output.get_basename() + ".tmp.png"
	if image.save_png(tmp) != OK:
		return "can't write " + tmp
	var check = Image.new()
	if check.load(tmp) != OK or check.get_size() != image.get_size():
		# warning-ignore:return_value_discarded
		dir.remove(tmp)
		return "written image not readable: " + tmp
	if dir.file_exists(output) and dir.remove(output) != OK:
		# warning-ignore:return_value_discarded
		dir.remove(tmp)
		return "can't replace " + output
	if dir.rename(tmp, output) != OK:
		return "can't move %s to %s" % [tmp, output]
	return ""

#
# manifest
#
func save_manifest() -> bool:
	_unsaved = 0
	if dry_run:
		return true
	_manifest["format"] = Images.MANIFEST_FORMAT
	_manifest["locale"] = locale
	_manifest["renderer_version"] = Images.RENDERER_VERSION
	_manifest["updated_at"] = _now()
	var path = Images.manifest_path(root)
	var dir = Directory.new()
	# warning-ignore:return_value_discarded
	dir.make_dir_recursive(root)
	var tmp = path + ".tmp"
	var f = File.new()
	if f.open(tmp, File.WRITE) != OK:
		_log("ERROR: can't write " + tmp)
		return false
	f.store_string(JSON.print(_manifest, "\t", true))
	f.close()
	#read back before replacing the current manifest
	if f.open(tmp, File.READ) != OK or typeof(parse_json(f.get_as_text())) != TYPE_DICTIONARY:
		f.close()
		_log("ERROR: written manifest not readable, the old one is kept")
		return false
	f.close()
	if dir.file_exists(path) and dir.remove(path) != OK:
		_log("ERROR: can't replace " + path)
		return false
	return dir.rename(tmp, path) == OK

#
# verify (nothing generated): is each GENERATED image still the one the game
# would use?
#
#{card_id, status (OK / STALE / MISSING / DAMAGED / SOURCE_CHANGED), reason}
func verify_card(card_id: String) -> Dictionary:
	var entry = _manifest["cards"].get(card_id, {})
	if entry.get("status", "") != GENERATED:
		return {"card_id": card_id, "status": "NOT_GENERATED", "reason": entry.get("status", "no entry")}
	var output = root + str(entry.get("output", ""))
	var f = File.new()
	if !f.file_exists(output):
		return {"card_id": card_id, "status": "MISSING", "reason": output}
	if f.get_md5(output) != entry.get("output_md5", ""):
		return {"card_id": card_id, "status": "DAMAGED", "reason": "output md5 differs"}
	var check = Image.new()
	if check.load(output) != OK:
		return {"card_id": card_id, "status": "DAMAGED", "reason": "not readable"}
	var source = cfc.get_img_filename(card_id)
	if source != entry.get("source", "") or !f.file_exists(source) or f.get_md5(source) != entry.get("source_md5", ""):
		return {"card_id": card_id, "status": "SOURCE_CHANGED", "reason": source}
	var hashes = Images.input_hashes(card_id)
	if hashes.get("input", "") != entry.get("input_hash", ""):
		var changed = []
		for k in entry.get("hashes", {}):
			if hashes.get(k, "") != entry["hashes"][k]:
				changed.append(k)
		return {"card_id": card_id, "status": "STALE", "reason": "changed: " + str(changed)}
	return {"card_id": card_id, "status": "OK", "reason": ""}

#
# display approval (after review): writes the approval file
# (KoreanCardLayout.APPROVAL_FILE) in res:// (the project: to commit) or
# user:// (this profile only, e.g. tests). Only a card whose image is
# GENERATED and current can be approved: what was reviewed is what is shown.
# UI 4-3-4b: the approval records the reviewed image's inputs (input hash and
# its parts, English image md5, scale, renderer version): it holds while they
# are the same (LocalizedCardImages.approval_state())
#
#{card_id, status (APPROVED / ALREADY_APPROVED / NOT_APPROVED), reason}
#migrate_legacy (UI 4-3-5a): the cards of ENABLED_CARDS (LEGACY) get a
#hash approval too, after review, like any other card (status MIGRATED).
#ENABLED_CARDS still decides while they are in it; the record makes them
#stay approved (for these inputs only) once removed from it
#the candidate of an approved card (UI 4-3-5d): OK when its file is intact
#and made from the current inputs
func verify_candidate(card_id: String) -> Dictionary:
	var c = _manifest["cards"].get(card_id, {}).get("candidate", {})
	if typeof(c) != TYPE_DICTIONARY or !c:
		return {"card_id": card_id, "status": "NO_CANDIDATE", "reason": ""}
	var f = File.new()
	var path = root + str(c.get("output", ""))
	if !f.file_exists(path):
		return {"card_id": card_id, "status": "MISSING", "reason": path}
	if f.get_md5(path) != c.get("output_md5", ""):
		return {"card_id": card_id, "status": "DAMAGED", "reason": "candidate md5 differs"}
	var source = cfc.get_img_filename(card_id)
	if source != c.get("source", "") or f.get_md5(source) != c.get("source_md5", ""):
		return {"card_id": card_id, "status": "SOURCE_CHANGED", "reason": source}
	if Images.input_hashes(card_id).get("input", "") != c.get("input_hash", ""):
		return {"card_id": card_id, "status": "STALE", "reason": "inputs changed since the candidate"}
	return {"card_id": card_id, "status": "OK", "reason": ""}

#on approval of a candidate: it replaces the approved image and its entry
func _promote_candidate(card_id: String) -> String:
	var e = _manifest["cards"][card_id]
	var c = e["candidate"]
	var dir = Directory.new()
	var out = root + e["output"]
	var cand = root + c["output"]
	var tmp = out.get_basename() + ".tmp.png"
	if dir.copy(cand, tmp) != OK:
		return "can't copy the candidate"
	if File.new().get_md5(tmp) != c["output_md5"]:
		# warning-ignore:return_value_discarded
		dir.remove(tmp)
		return "copied candidate differs"
	if dir.file_exists(out) and dir.remove(out) != OK:
		return "can't replace " + out
	if dir.rename(tmp, out) != OK:
		return "can't move the candidate"
	# warning-ignore:return_value_discarded
	dir.remove(cand)
	for k in ["output_md5", "output_size", "output_width", "output_height", "input_hash", "hashes", "source",
			"source_size", "source_mtime", "source_md5", "scale", "verdict", "kept_english", "renderer_version", "generated_at"]:
		if c.has(k):
			e[k] = c[k]
	e.erase("candidate")
	e.erase("same_as_approved")
	e.erase("candidate_refused")
	e["last_run"] = GENERATED
	e["status"] = GENERATED
	_unsaved += 1
	return ""

func approve_cards(ids: Array, target_root: String, migrate_legacy := false, allow_held := false) -> Array:
	var path = target_root + Layout.APPROVAL_FILE
	var data = _read_approvals(path)
	var results = []
	for id in ids:
		var e = _manifest["cards"].get(id, {})
		var r = {"card_id": id}
		var state = Images.approval_state(id)
		var legacy = state["status"] == Images.APPROVAL_LEGACY
		var current = data["approved"].get(id, {})
		if legacy and !migrate_legacy:
			r["status"] = "ALREADY_APPROVED"
			r["reason"] = "in ENABLED_CARDS (legacy approval; --migrate-legacy records its hashes)"
		elif state["status"] == Images.APPROVAL_OK and current and !e.has("candidate") \
				and current.get("input_hash", "") == e.get("input_hash", "") \
				and current.get("output_md5", "") == e.get("output_md5", ""):
			r["status"] = "ALREADY_APPROVED"
			r["reason"] = "approved for these inputs and this image"
		elif Layout.held_cards().has(id) and !allow_held:
			r["status"] = "NOT_APPROVED"
			r["reason"] = "held (%s): %s" % [Layout.HOLD_FILE, Layout.held_cards()[id]]
		elif e.has("candidate"):
			var vc = verify_candidate(id)
			if vc["status"] != "OK":
				r["status"] = "NOT_APPROVED"
				r["reason"] = "candidate not current: " + str(vc)
			else:
				var err = _promote_candidate(id)
				if err:
					r["status"] = "NOT_APPROVED"
					r["reason"] = err
				else:
					data["approved"][id] = _approval_record(_manifest["cards"][id])
					r["status"] = "APPROVED"
					r["reason"] = "candidate approved (replaces the previous approved image)"
		elif e.get("status", "") != GENERATED:
			r["status"] = "NOT_APPROVED"
			r["reason"] = "no generated image (" + str(e.get("status", "no entry")) + ")"
		elif verify_card(id)["status"] != "OK":
			r["status"] = "NOT_APPROVED"
			r["reason"] = "image not current: " + str(verify_card(id))
		else:
			data["approved"][id] = _approval_record(e)
			r["status"] = "MIGRATED" if legacy else "APPROVED"
			r["reason"] = "hashes recorded; ENABLED_CARDS still decides until the card is removed from it" if legacy else ""
		results.append(r)
	if _unsaved:
		# warning-ignore:return_value_discarded
		save_manifest()
	if !_write_approvals(path, data):
		for r in results:
			if r["status"] in ["APPROVED", "MIGRATED"]:
				r["status"] = "NOT_APPROVED"
				r["reason"] = "can't write " + path
	return results

#approval format 2: what was reviewed, including the image itself
func _approval_record(e: Dictionary) -> Dictionary:
	return {"input_hash": e["input_hash"], "hashes": e.get("hashes", {}),
			"source_md5": e.get("source_md5", ""), "scale": int(e.get("scale", 1)),
			"output_md5": e.get("output_md5", ""), "output_size": int(e.get("output_size", 0)),
			"renderer_version": int(e.get("renderer_version", Images.RENDERER_VERSION)),
			"at": _now(), "image": e.get("output", "")}

#UI 4-3-5d, once: an approval of format 1 (no output_md5) gets the md5 of the
#image it approved. Only when the manifest entry is that image: generated
#from the approved inputs (same input_hash), same English image and scale,
#and the file still has the md5 recorded at generation. Nothing else is
#changed (MIGRATED_OUTPUT); otherwise NOT_MIGRATED with why
func migrate_approvals(ids: Array, target_root: String) -> Array:
	var path = target_root + Layout.APPROVAL_FILE
	var data = _read_approvals(path)
	var results = []
	var f = File.new()
	for id in ids:
		var a = data["approved"].get(id, {})
		var e = _manifest["cards"].get(id, {})
		var r = {"card_id": id}
		if !a:
			r["status"] = "NOT_IN_FILE"
		elif a.get("output_md5", ""):
			r["status"] = "ALREADY_FORMAT_2"
		elif e.get("status", "") != GENERATED:
			r["status"] = "NOT_MIGRATED"
			r["reason"] = "no generated image"
		elif a.get("input_hash", "") != e.get("input_hash", ""):
			r["status"] = "NOT_MIGRATED"
			r["reason"] = "the image was not generated from the approved inputs"
		elif a.get("source_md5", "") != e.get("source_md5", "") or int(a.get("scale", 1)) != int(e.get("scale", 1)):
			r["status"] = "NOT_MIGRATED"
			r["reason"] = "English image / scale differ from the approval"
		elif f.get_md5(root + e.get("output", "")) != e.get("output_md5", ""):
			r["status"] = "NOT_MIGRATED"
			r["reason"] = "image file differs from its manifest md5"
		else:
			a["output_md5"] = e["output_md5"]
			a["output_size"] = int(e.get("output_size", 0))
			a["migrated_at"] = _now()
			r["status"] = "MIGRATED_OUTPUT"
		r["reason"] = r.get("reason", "")
		results.append(r)
	if !_write_approvals(path, data):
		for r in results:
			if r["status"] == "MIGRATED_OUTPUT":
				r["status"] = "ERROR"
				r["reason"] = "can't write " + path
	return results

#UI 4-3-5d: after the renderer changed, an approved card whose image came out
#IDENTICAL (UNCHANGED_OUTPUT: same output_md5) keeps its approval for the new
#renderer inputs: only the record's render inputs are updated (CARRIED). Never
#when what the card says changed (status REVIEW_NEEDED), when the image
#differs (candidate) or when the image isn't current
func carry_approvals(ids: Array, target_root: String) -> Array:
	var path = target_root + Layout.APPROVAL_FILE
	var data = _read_approvals(path)
	var results = []
	for id in ids:
		var a = data["approved"].get(id, {})
		var e = _manifest["cards"].get(id, {})
		var r = {"card_id": id, "reason": ""}
		var hashes = Images.input_hashes(id)
		if !a:
			r["status"] = "NOT_IN_FILE"
		elif !a.get("output_md5", ""):
			r["status"] = "NOT_CARRIED"
			r["reason"] = "approval format 1 (--migrate-approvals first)"
		elif a.get("input_hash", "") == hashes.get("input", "") and a.get("input_hash", "") == e.get("input_hash", ""):
			r["status"] = "ALREADY_CURRENT"
		elif Images.approval_changes(id, a, hashes, Images._file_md5(cfc.get_img_filename(id)), int(e.get("scale", 1))):
			r["status"] = "NOT_CARRIED"
			r["reason"] = "needs review: " + str(Images.approval_changes(id, a, hashes, Images._file_md5(cfc.get_img_filename(id)), int(e.get("scale", 1))))
		elif e.has("candidate"):
			r["status"] = "NOT_CARRIED"
			r["reason"] = "the new image differs (candidate to review)"
		elif e.get("output_md5", "") != a["output_md5"]:
			r["status"] = "NOT_CARRIED"
			r["reason"] = "manifest image differs from the approved one"
		elif verify_card(id)["status"] != "OK":
			r["status"] = "NOT_CARRIED"
			r["reason"] = "image not current: " + str(verify_card(id))
		else:
			a["carried_from"] = a.get("input_hash", "")
			a["input_hash"] = e["input_hash"]
			a["hashes"] = e.get("hashes", {})
			a["carried_at"] = _now()
			r["status"] = "CARRIED"
		results.append(r)
	if !_write_approvals(path, data):
		for r in results:
			if r["status"] == "CARRIED":
				r["status"] = "ERROR"
				r["reason"] = "can't write " + path
	return results

#removes the approvals of these cards (ENABLED_CARDS can't be removed here:
#they are in KoreanCardLayout.gd). {card_id, status (UNAPPROVED /
#NOT_IN_FILE / LEGACY), reason}
func unapprove_cards(ids: Array, target_root: String) -> Array:
	var path = target_root + Layout.APPROVAL_FILE
	var data = _read_approvals(path)
	var results = []
	for id in ids:
		if id in Layout.ENABLED_CARDS and data["approved"].has(id):
			#a record of --migrate-legacy: removed; ENABLED_CARDS still applies
			data["approved"].erase(id)
			results.append({"card_id": id, "status": "UNAPPROVED", "reason": "migration record removed; still in ENABLED_CARDS (KoreanCardLayout.gd)"})
		elif id in Layout.ENABLED_CARDS:
			results.append({"card_id": id, "status": "LEGACY", "reason": "in ENABLED_CARDS (KoreanCardLayout.gd), not in the approval file"})
		elif data["approved"].has(id):
			data["approved"].erase(id)
			results.append({"card_id": id, "status": "UNAPPROVED", "reason": ""})
		else:
			results.append({"card_id": id, "status": "NOT_IN_FILE", "reason": path})
	if !_write_approvals(path, data):
		for r in results:
			if r["status"] == "UNAPPROVED":
				r["status"] = "ERROR"
				r["reason"] = "can't write " + path
	return results

#review status of a card, nothing written (UI 4-3-5d):
#- LEGACY: in ENABLED_CARDS
#- APPROVED: approved, its image is the reviewed one and current
#- APPROVED_RENDER_OUTDATED: approved image shown; the renderer changed since
#  (generate again: identical -> UNCHANGED, else a candidate)
#- APPROVED_SAME_OUTPUT: generated again identical to the approved image:
#  --carry-approvals records the new renderer inputs
#- CHANGED_NEEDS_REVIEW: a candidate differs from the approved image (the
#  approved one is still shown)
#- REVIEW_NEEDED: approved, but what the card says / its English image changed
#  (English image shown)
#- IMAGE_INVALID: approved, but its image is missing / damaged / not the one
#  approved (English image shown)
#- READY_FOR_REVIEW: generated and current, not approved
#- HELD: generated, held after review (Layout.HOLD_FILE)
#- NOT_READY: not generated / stale / refused (reason: the manifest's)
#display: what the game shows (KOREAN_IMAGE / LIVE_OVERLAY / ENGLISH)
func review_card(card_id: String) -> Dictionary:
	var e = _manifest["cards"].get(card_id, {})
	var state = Images.approval_state(card_id)
	var approval = Layout.approved_cards().get(card_id, {})
	if typeof(approval) != TYPE_DICTIONARY:
		approval = {}
	var r = {"card_id": card_id, "pack": e.get("pack", ""), "input_hash": e.get("input_hash", ""),
			"approved_input_hash": approval.get("input_hash", ""), "approved_at": approval.get("at", ""),
			"approved_output_md5": approval.get("output_md5", ""), "output_md5": e.get("output_md5", ""),
			"candidate_md5": e.get("candidate", {}).get("output_md5", "") if typeof(e.get("candidate", {})) == TYPE_DICTIONARY else "",
			"held": Layout.held_cards().get(card_id, ""), "changed": str(state.get("changed", [])),
			"render_changed": str(state.get("render_changed", []))}
	var v = verify_card(card_id)
	if state["status"] == Images.APPROVAL_LEGACY:
		r["status"] = "LEGACY"
		r["reason"] = "ENABLED_CARDS; image " + v["status"]
		if approval:
			var changed = Images.approval_changes(card_id, approval, Images.input_hashes(card_id), Images._file_md5(cfc.get_img_filename(card_id)), int(e.get("scale", 1)))
			r["without_legacy"] = "REVIEW_NEEDED " + str(changed) if changed else "APPROVED"
		else:
			r["without_legacy"] = "NOT_APPROVED (no hashes recorded: --approve --migrate-legacy after review)"
	elif state["status"] == Images.APPROVAL_OK:
		var image_ok = e.get("status", "") == GENERATED and v["status"] in ["OK", "STALE"] \
				and (!approval.get("output_md5", "") or approval["output_md5"] == e.get("output_md5", ""))
		if !image_ok:
			r["status"] = "IMAGE_INVALID"
			r["reason"] = "approved image not usable: " + v["status"] + " " + v["reason"]
		elif e.has("candidate"):
			r["status"] = "CHANGED_NEEDS_REVIEW"
			r["reason"] = "candidate differs from the approved image (approved image still shown)"
		elif state["render_changed"].empty():
			r["status"] = "APPROVED"
			r["reason"] = "image " + v["status"]
		elif v["status"] == "OK" and e.get("same_as_approved", false):
			r["status"] = "APPROVED_SAME_OUTPUT"
			r["reason"] = "regenerated identical to the approved image (--carry-approvals)"
		else:
			r["status"] = "APPROVED_RENDER_OUTDATED"
			r["reason"] = "renderer changed since the approval: " + str(state["render_changed"]) + "; image " + v["status"]
		if e.get("candidate_refused", ""):
			r["reason"] += "; new render refused: " + str(e["candidate_refused"])
	elif state["status"] == Images.APPROVAL_REVIEW:
		r["status"] = "REVIEW_NEEDED"
		r["reason"] = "changed since the approval: " + str(state["changed"]) + ("; candidate ready" if e.has("candidate") else "")
	elif e.get("status", "") == GENERATED and v["status"] == "OK" and Layout.held_cards().has(card_id):
		r["status"] = "HELD"
		r["reason"] = str(Layout.held_cards()[card_id])
	elif e.get("status", "") == GENERATED and v["status"] == "OK":
		r["status"] = "READY_FOR_REVIEW"
		r["reason"] = ""
	else:
		r["status"] = "NOT_READY"
		r["reason"] = "%s %s" % [e.get("status", "no entry"), e.get("reason", "")] if e.get("status", "") != GENERATED else "image " + v["status"] + " " + v["reason"]
	if r["status"] in ["APPROVED", "APPROVED_RENDER_OUTDATED", "APPROVED_SAME_OUTPUT", "CHANGED_NEEDS_REVIEW", "LEGACY"]:
		r["display"] = "KOREAN_IMAGE" if approval.get("output_md5", "") or v["status"] == "OK" else "LIVE_OVERLAY"
	elif r["status"] == "IMAGE_INVALID" and state["render_changed"].empty():
		r["display"] = "LIVE_OVERLAY"
	else:
		r["display"] = "ENGLISH"
	return r

func _read_approvals(path: String) -> Dictionary:
	var data = WCUtils.read_json_file(path) if File.new().file_exists(path) else {}
	if typeof(data) != TYPE_DICTIONARY:
		data = {}
	#2 (UI 4-3-5d): approvals record the reviewed image (output_md5)
	data["format"] = 2
	if typeof(data.get("approved", null)) != TYPE_DICTIONARY:
		data["approved"] = {}
	return data

func _write_approvals(path: String, data: Dictionary) -> bool:
	Directory.new().make_dir_recursive(path.get_base_dir())
	var f = File.new()
	if f.open(path + ".tmp", File.WRITE) != OK:
		return false
	f.store_string(JSON.print(data, "\t", true))
	f.close()
	var dir = Directory.new()
	if dir.file_exists(path):
		dir.remove(path)
	var ok = dir.rename(path + ".tmp", path) == OK
	Layout.reload_approvals()
	return ok

func manifest_cards() -> Dictionary:
	return _manifest["cards"]

static func _now() -> String:
	var d = OS.get_datetime(true)
	return "%04d-%02d-%02dT%02d:%02d:%02dZ" % [d["year"], d["month"], d["day"], d["hour"], d["minute"], d["second"]]

