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
	if !force and _is_current(old, entry, output):
		if old.get("display_approved", null) != entry["display_approved"]:
			old["display_approved"] = entry["display_approved"]
			_unsaved += 1
		return {"status": UP_TO_DATE, "reason": "" if entry["display_approved"] else "for review: not approved for display"}

	#what the game would draw: only a complete Korean card is generated
	var row = _checker.check_card(card_id)
	entry["verdict"] = row["verdict"]
	entry["kept_english"] = row["kept_english"]
	if row["verdict"] != "PASS":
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
	var saved = _save_image(rendered, output)
	if saved:
		return _fail(entry, saved)
	var out_stamp = Images.file_stamp(output)
	entry["source_md5"] = File.new().get_md5(source)
	entry["output_size"] = out_stamp["size"]
	entry["output_md5"] = File.new().get_md5(output)
	entry["output_width"] = rendered.get_width()
	entry["output_height"] = rendered.get_height()
	entry["status"] = GENERATED
	entry["reason"] = ""
	entry["last_run"] = GENERATED
	_manifest["cards"][card_id] = entry
	_unsaved += 1
	if _unsaved >= SAVE_EVERY:
		save_manifest()
	return {"status": GENERATED, "reason": "" if entry["display_approved"] else "for review: not approved for display", "output": output}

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

#the image (Image) or an error (String)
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
	_viewport.render_target_update_mode = Viewport.UPDATE_DISABLED
	var diagnostics = overlay.diagnostics.duplicate()
	_holder.remove_child(overlay)
	overlay.free()
	_art.texture = null
	if !image or image.get_size() != out_size:
		return "render failed: no image or wrong size"
	if diagnostics:
		return "render differs from the check: " + str(diagnostics)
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
func approve_cards(ids: Array, target_root: String, migrate_legacy := false) -> Array:
	var path = target_root + Layout.APPROVAL_FILE
	var data = _read_approvals(path)
	var results = []
	for id in ids:
		var e = _manifest["cards"].get(id, {})
		var r = {"card_id": id}
		var state = Images.approval_state(id)
		var legacy = state["status"] == Images.APPROVAL_LEGACY
		if legacy and !migrate_legacy:
			r["status"] = "ALREADY_APPROVED"
			r["reason"] = "in ENABLED_CARDS (legacy approval; --migrate-legacy records its hashes)"
		elif legacy and data["approved"].has(id) and data["approved"][id].get("input_hash", "") == e.get("input_hash", "") 				and Images.approval_changes(id, data["approved"][id], Images.input_hashes(id), Images._file_md5(cfc.get_img_filename(id)), int(e.get("scale", 1))).empty():
			r["status"] = "ALREADY_APPROVED"
			r["reason"] = "in ENABLED_CARDS, hashes already recorded for these inputs"
		elif state["status"] == Images.APPROVAL_OK and data["approved"].has(id) and data["approved"][id].get("input_hash", "") == e.get("input_hash", ""):
			r["status"] = "ALREADY_APPROVED"
			r["reason"] = "approved for these inputs"
		elif e.get("status", "") != GENERATED:
			r["status"] = "NOT_APPROVED"
			r["reason"] = "no generated image (" + str(e.get("status", "no entry")) + ")"
		elif verify_card(id)["status"] != "OK":
			r["status"] = "NOT_APPROVED"
			r["reason"] = "image not current: " + str(verify_card(id))
		else:
			data["approved"][id] = {"input_hash": e["input_hash"], "hashes": e.get("hashes", {}),
					"source_md5": e.get("source_md5", ""), "scale": int(e.get("scale", 1)),
					"renderer_version": int(e.get("renderer_version", Images.RENDERER_VERSION)),
					"at": _now(), "image": e.get("output", "")}
			r["status"] = "MIGRATED" if legacy else "APPROVED"
			r["reason"] = "hashes recorded; ENABLED_CARDS still decides until the card is removed from it" if legacy else ""
		results.append(r)
	if !_write_approvals(path, data):
		for r in results:
			if r["status"] in ["APPROVED", "MIGRATED"]:
				r["status"] = "NOT_APPROVED"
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

#review status of a card, nothing written:
#- LEGACY: in ENABLED_CARDS
#- APPROVED: approved for its current inputs (approved_input_hash)
#- REVIEW_NEEDED: approved, but inputs changed since (changed: which)
#- READY_FOR_REVIEW: generated and current, not approved
#- NOT_READY: not generated / stale / refused (reason: the manifest's)
func review_card(card_id: String) -> Dictionary:
	var e = _manifest["cards"].get(card_id, {})
	var state = Images.approval_state(card_id)
	var approval = Layout.approved_cards().get(card_id, {})
	var r = {"card_id": card_id, "pack": e.get("pack", ""), "input_hash": e.get("input_hash", ""),
			"approved_input_hash": approval.get("input_hash", "") if typeof(approval) == TYPE_DICTIONARY else "",
			"approved_at": approval.get("at", "") if typeof(approval) == TYPE_DICTIONARY else ""}
	if state["status"] == Images.APPROVAL_LEGACY:
		r["status"] = "LEGACY"
		r["reason"] = "ENABLED_CARDS; image " + verify_card(card_id)["status"]
		#UI 4-3-5a: the state the card would have without ENABLED_CARDS
		#(LEGACY migration): from its record in the approval file, if any
		if typeof(approval) == TYPE_DICTIONARY and approval:
			var changed = Images.approval_changes(card_id, approval, Images.input_hashes(card_id), Images._file_md5(cfc.get_img_filename(card_id)), int(e.get("scale", 1)))
			r["without_legacy"] = "REVIEW_NEEDED " + str(changed) if changed else "APPROVED"
		else:
			r["without_legacy"] = "NOT_APPROVED (no hashes recorded: --approve --migrate-legacy after review)"
	elif state["status"] == Images.APPROVAL_OK:
		r["status"] = "APPROVED"
		r["reason"] = "image " + verify_card(card_id)["status"]
	elif state["status"] == Images.APPROVAL_REVIEW:
		r["status"] = "REVIEW_NEEDED"
		r["reason"] = "changed since the approval: " + str(state["changed"])
	elif e.get("status", "") == GENERATED and verify_card(card_id)["status"] == "OK":
		r["status"] = "READY_FOR_REVIEW"
		r["reason"] = ""
	else:
		r["status"] = "NOT_READY"
		var v = verify_card(card_id)
		r["reason"] = "%s %s" % [e.get("status", "no entry"), e.get("reason", "")] if e.get("status", "") != GENERATED else "image " + v["status"] + " " + v["reason"]
	return r

func _read_approvals(path: String) -> Dictionary:
	var data = WCUtils.read_json_file(path) if File.new().file_exists(path) else {}
	if typeof(data) != TYPE_DICTIONARY:
		data = {}
	data["format"] = 1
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
