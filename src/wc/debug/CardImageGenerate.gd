# Development tool: generates the Korean card images (CardImageGenerator.gd)
# for the cards chosen on the command line. Never used during normal play.
# It needs a window (the images are drawn by the GPU): run it normally, not
# with --no-window. See docs/CARD_IMAGE_GENERATOR.md.
#
#   <godot> --path <project> res://src/wc/debug/CardImageGenerate.tscn [options]
#
# Which cards (combined; none of them: every card with Korean data):
#   --all                 every card with Korean data
#   --card=01002,01003    these cards
#   --pack=core,...       every card of these packs
#   --type=ally,...       every card of these types
#   --failed              the cards whose last generation FAILED
# What to do:
#   (default)             generate the cards that changed (= --changed):
#                         no image yet, or other English image, translation,
#                         terms, layout, renderer or scale
#   --changed             same as the default (explicit)
#   --force               generate again even when up to date
#   --dry-run             only say what would be done; nothing written
#   --verify              generate nothing: check the generated images (file,
#                         md5, English image, input hashes)
#   --review              generate nothing: review status of the chosen
#                         cards (LEGACY / APPROVED / REVIEW_NEEDED + what
#                         changed / READY_FOR_REVIEW / NOT_READY + why)
#   --unapprove           generate nothing: remove the chosen cards from the
#                         approval file (same --approve-to)
#   --approve             generate nothing: approve the chosen cards for
#                         display in the game after review (their image must
#                         be GENERATED and current). Written to
#                         res://Lang/card_review_ko.json, or with
#                         --approve-to=user to user://Lang/ (this profile only)
#   --allow-held          with --approve: also cards of the hold list
#                         (Lang/card_review_hold_ko.json), named explicitly
#   --migrate-approvals   generate nothing (UI 4-3-5d, once): add the md5 of
#                         the approved image to approvals of format 1, only
#                         where the manifest image is the approved one
#   --carry-approvals     generate nothing (UI 4-3-5d): approvals whose image
#                         came out identical after a renderer change get the
#                         new renderer inputs (meaning unchanged, same md5)
#   --review-report=<csv> with --review: also write every row to this file
#   --migrate-legacy      with --approve: also record the hashes of cards of
#                         ENABLED_CARDS (LEGACY, status MIGRATED), so they can
#                         later be removed from ENABLED_CARDS and stay approved
#                         for these inputs only. --review shows, for LEGACY
#                         cards, their state without ENABLED_CARDS
# Output:
#   --out=<folder>        default user://Localized/ko (the folder the game
#                         reads; another folder is never used by the game).
#                         Refused: res://, user://Sets*, user://Gfx, user://Lang
#   --scale=1|2           1: the English image's size (default), 2: twice
#   --timeout=<s>         give up after this many seconds (default 1800)
#   --exit-when-done      quit at the end (also after an error / timeout)
#   --require-test-profile  refuse to run (exit code 2) unless user:// is an
#                         isolated test profile (it holds the marker file
#                         user://wc_content_test_profile.txt, see
#                         Test/content/ContentTestRunner.gd). Tool runs use it so
#                         a wrong APPDATA never writes into a player's profile
# The game language is set to Korean for this run only (not saved).
extends Node

const Generator = preload("res://src/wc/localization/CardImageGenerator.gd")

var _root := ""
var _log_lines := []
var _start_ms := 0
var _done := false
var _menu = null
var _generator = null

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_args():
		if a.begins_with("--" + name + "="):
			return a.split("=", true, 1)[1]
	return default

func _flag(name: String) -> bool:
	return ("--" + name) in OS.get_cmdline_args()

func _list(name: String) -> Array:
	var result = []
	for v in _arg(name).split(",", false):
		result.append(v.strip_edges())
	return result

func _log(text: String) -> void:
	var line = "[card images %7.1fs] %s" % [(OS.get_ticks_msec() - _start_ms) / 1000.0, text]
	print(line)
	_log_lines.append(line)

const TEST_PROFILE_MARKER := "user://wc_content_test_profile.txt"

func _ready():
	_start_ms = OS.get_ticks_msec()
	if _flag("require-test-profile") and !File.new().file_exists(TEST_PROFILE_MARKER):
		_log("ERROR: --require-test-profile: %s is not an isolated test profile (no %s); nothing done"
				% [OS.get_user_data_dir(), TEST_PROFILE_MARKER.get_file()])
		_done = true
		get_tree().quit(2)
		return
	_root = _arg("out", Generator.Images.root_for("ko"))
	#(never into the game's files, the English images or user files; no
	#log written there either)
	var refused = Generator.Images.out_folder_error(_root)
	if refused:
		_log("ERROR: " + refused)
		_done = true
		if _flag("exit-when-done"):
			get_tree().quit(1)
		return
	var watchdog = Timer.new()
	watchdog.one_shot = true
	watchdog.wait_time = float(_arg("timeout", "1800"))
	watchdog.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(watchdog)
	# warning-ignore:return_value_discarded
	watchdog.connect("timeout", self, "_on_watchdog")
	watchdog.start()
	_log("output folder: " + ProjectSettings.globalize_path(_root))
	call_deferred("_run")

func _on_watchdog():
	if _done:
		return
	_log("TIMEOUT: not finished, giving up (images done so far are kept)")
	if _generator:
		# warning-ignore:return_value_discarded
		_generator.save_manifest()
	_finish(false, {})

func _run():
	_log("loading the card database through the main menu")
	_menu = load("res://src/wc/MainMenu.tscn").instance()
	add_child(_menu)
	while !cfc.all_loaded and !_done:
		yield(get_tree().create_timer(0.5), "timeout")
	if _done:
		return
	_menu.visible = false
	_log("card database loaded (%d cards)" % cfc.card_definitions.size())
	TranslationServer.set_locale("ko")
	cfc.load_card_translations()

	_generator = Generator.new()
	add_child(_generator)
	_generator.logger = funcref(self, "_log")
	_generator.force = _flag("force")
	_generator.dry_run = _flag("dry-run")
	var scale = int(_arg("scale", "1"))
	if !(scale in [1, 2]):
		_log("ERROR: --scale must be 1 or 2")
		_finish(false, {})
		return
	_generator.setup(_root, scale)
	var options = {"all": _flag("all"), "cards": _list("card"), "packs": _list("pack"),
			"types": _list("type"), "failed": _flag("failed")}
	var ids = _generator.select_cards(options)
	if _flag("review"):
		var reviewed = []
		var rcounts = {}
		for id in ids:
			var r = _generator.review_card(id)
			reviewed.append(r)
			rcounts[r["status"]] = rcounts.get(r["status"], 0) + 1
			if r["status"] != "LEGACY" or ids.size() <= 40:
				_log("%s %s %s%s" % [id, r["status"], r["reason"], (" | without ENABLED_CARDS: " + r["without_legacy"]) if r.has("without_legacy") else ""])
		var display_counts = {}
		for r in reviewed:
			display_counts[r.get("display", "")] = display_counts.get(r.get("display", ""), 0) + 1
		_log("display: " + str(display_counts))
		_log("done: " + str(rcounts))
		if _arg("review-report"):
			_write_review_report(_arg("review-report"), reviewed)
		_finish(true, {"mode": "review", "results": reviewed, "counts": rcounts})
		return
	for special in ["migrate-approvals", "carry-approvals"]:
		if _flag(special):
			var starget = "user://" if _arg("approve-to", "res") == "user" else "res://"
			var done = _generator.migrate_approvals(ids, starget) if special == "migrate-approvals" else _generator.carry_approvals(ids, starget)
			var scounts = {}
			for r in done:
				scounts[r["status"]] = scounts.get(r["status"], 0) + 1
				if !(r["status"] in ["MIGRATED_OUTPUT", "CARRIED", "ALREADY_FORMAT_2", "ALREADY_CURRENT"]) or ids.size() <= 40:
					_log("%s %s %s" % [r["card_id"], r["status"], r.get("reason", "")])
			_log("done: " + str(scounts))
			_finish(true, {"mode": special, "target": starget, "results": done, "counts": scounts})
			return
	if _flag("unapprove"):
		var utarget = "user://" if _arg("approve-to", "res") == "user" else "res://"
		var removed = _generator.unapprove_cards(ids, utarget)
		var ucounts = {}
		for r in removed:
			ucounts[r["status"]] = ucounts.get(r["status"], 0) + 1
			_log("%s %s %s" % [r["card_id"], r["status"], r["reason"]])
		_log("done: " + str(ucounts))
		_finish(true, {"mode": "unapprove", "target": utarget, "results": removed, "counts": ucounts})
		return
	if _flag("approve"):
		var target = "user://" if _arg("approve-to", "res") == "user" else "res://"
		var approved = _generator.approve_cards(ids, target, _flag("migrate-legacy"), _flag("allow-held"))
		var acounts = {}
		for r in approved:
			acounts[r["status"]] = acounts.get(r["status"], 0) + 1
			_log("%s %s %s" % [r["card_id"], r["status"], r["reason"]])
		_log("done: " + str(acounts))
		_finish(true, {"mode": "approve", "target": target, "results": approved, "counts": acounts})
		return
	var mode = "verify" if _flag("verify") else ("dry-run" if _generator.dry_run else ("force" if _generator.force else "changed"))
	_log("%s: %d card(s), scale %dx" % [mode, ids.size(), scale])

	var results = []
	var counts = {}
	var t0 = OS.get_ticks_msec()
	for i in ids.size():
		var r
		if _flag("verify"):
			r = _generator.verify_card(ids[i])
		else:
			r = yield(_generator.process_card(ids[i]), "completed")
		results.append(r)
		counts[r["status"]] = counts.get(r["status"], 0) + 1
		if r["status"] in ["GENERATED", "FAILED", "STALE", "MISSING", "DAMAGED", "SOURCE_CHANGED", "WOULD_GENERATE"] or ids.size() <= 40:
			_log("%s %s %s%s" % [ids[i], r["status"], r.get("reason", ""), (" (%.0f ms)" % r["ms"]) if r.has("ms") else ""])
		if (i + 1) % 25 == 0:
			_log("%d / %d" % [i + 1, ids.size()])
		if _done:
			return
	if !_flag("verify"):
		if !_generator.save_manifest():
			counts["MANIFEST_ERROR"] = 1
	var summary = {"mode": mode, "scale": scale, "root": _root, "cards": ids.size(), "counts": counts,
			"seconds": (OS.get_ticks_msec() - t0) / 1000.0, "results": results,
			"options": options, "finished_at": Generator._now()}
	_log("done: " + str(counts))
	_finish(!counts.has("FAILED") and !counts.has("MANIFEST_ERROR"), summary)

const REPORT_COLUMNS := ["card_id", "pack", "status", "display", "reason", "changed", "render_changed", "held",
		"input_hash", "approved_input_hash", "output_md5", "approved_output_md5", "candidate_md5", "approved_at"]
func _write_review_report(path: String, rows: Array) -> void:
	var f = File.new()
	if f.open(path, File.WRITE) != OK:
		_log("ERROR: can't write " + path)
		return
	f.store_line(PoolStringArray(REPORT_COLUMNS).join(","))
	for r in rows:
		var cells = []
		for c in REPORT_COLUMNS:
			cells.append("\"" + str(r.get(c, "")).replace("\"", "\"\"") + "\"")
		f.store_line(PoolStringArray(cells).join(","))
	f.close()
	_log("review report: " + ProjectSettings.globalize_path(path))

func _finish(ok: bool, summary: Dictionary) -> void:
	if _done:
		return
	_done = true
	var logs = _root.plus_file("logs")
	var dir = Directory.new()
	# warning-ignore:return_value_discarded
	dir.make_dir_recursive(logs)
	var stamp = Generator._now().replace(":", "").replace("-", "")
	var f = File.new()
	if summary and f.open(logs.plus_file("generate_%s.json" % stamp), File.WRITE) == OK:
		f.store_string(JSON.print(summary, "\t"))
		f.close()
	if f.open(logs.plus_file("generate_%s.log" % stamp), File.WRITE) == OK:
		f.store_string(PoolStringArray(_log_lines).join("\n") + "\n")
		f.close()
	if _generator:
		_generator.cleanup()
	if _flag("exit-when-done"):
		get_tree().quit(0 if ok else 1)
