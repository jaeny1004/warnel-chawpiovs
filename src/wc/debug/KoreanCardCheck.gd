# Debug tool: runs KoreanCardChecker over many cards and writes a report.
# Never used during normal play (only when this scene is started).
# The window stays grey: this scene draws nothing, progress goes to the
# console and to <out>/korean_card_check_progress.log.
#
# Run (from the editor: open this scene and press F6, or from a terminal):
#   <godot> --path <project> res://src/wc/debug/KoreanCardCheck.tscn
#       [--korean-check-out=<folder>]      report folder (default: user://korean_card_check)
#       [--korean-check-sets=core,...]     sets to check (default: core); every card
#                                          with Korean data is checked too
#       [--korean-check-cards=01002,...]   these cards too
#       [--korean-check-only]              check only the chosen sets and cards (not
#                                          every card with Korean data); a reprint is
#                                          checked with its original's Korean data
#       [--korean-check-extra=<file.json>] temporary Korean card data, same format as
#                                          Lang/card_data_ko.json, used in memory only
#       [--korean-check-timeout=<s>]       give up after this many seconds (default 300)
#       [--korean-check-quit]              quit when done (also after an error or
#                                          the timeout)
#       [--require-test-profile]           refuse to run (exit code 2) unless user://
#                                          is an isolated test profile (marker file
#                                          user://wc_content_test_profile.txt)
# Output: korean_card_check.csv (one line per card, sorted, no date: the same
# input gives the same file), korean_card_check_summary.json and
# korean_card_check_progress.log.
# The game language is set to Korean for this run only (not saved).
extends Node

const Checker = preload("res://src/wc/KoreanCardChecker.gd")

var _out_dir := ""
var _log_lines := []
var _start_ms := 0
var _done := false
var _menu = null

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_args():
		if a.begins_with("--" + name + "="):
			return a.split("=", true, 1)[1]
	return default

#console + progress log file (rewritten each time: readable while running)
func _log(text: String) -> void:
	var line = "[korean card check %6.1fs] %s" % [(OS.get_ticks_msec() - _start_ms) / 1000.0, text]
	print(line)
	_log_lines.append(line)
	var dir = Directory.new()
	# warning-ignore:return_value_discarded
	dir.make_dir_recursive(_out_dir)
	var f = File.new()
	if f.open(_out_dir.plus_file("korean_card_check_progress.log"), File.WRITE) == OK:
		f.store_string(PoolStringArray(_log_lines).join("\n") + "\n")
		f.close()

const TEST_PROFILE_MARKER := "user://wc_content_test_profile.txt"

func _ready():
	_start_ms = OS.get_ticks_msec()
	if ("--require-test-profile" in OS.get_cmdline_args()) and !File.new().file_exists(TEST_PROFILE_MARKER):
		#nothing written, not even the progress log
		print("[korean check] ERROR: --require-test-profile: %s is not an isolated test profile (no %s); nothing done"
				% [OS.get_user_data_dir(), TEST_PROFILE_MARKER.get_file()])
		_done = true
		get_tree().quit(2)
		return
	_out_dir = _arg("korean-check-out", "user://korean_card_check")
	#watchdog: a timer node, independent of the steps below, so the run
	#always ends even if a step never completes
	var watchdog = Timer.new()
	watchdog.one_shot = true
	watchdog.wait_time = float(_arg("korean-check-timeout", "300"))
	watchdog.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(watchdog)
	# warning-ignore:return_value_discarded
	watchdog.connect("timeout", self, "_on_watchdog")
	watchdog.start()
	_log("started, report folder: " + ProjectSettings.globalize_path(_out_dir))
	call_deferred("_run")

func _on_watchdog():
	if _done:
		return
	var status = ""
	if is_instance_valid(_menu):
		status = " (main menu load status %s, cards loaded %s/%s)" % [str(_menu.get("_load_status")), str(cfc._cards_loaded), str(cfc._total_cards)]
	_log("TIMEOUT: not finished, giving up" + status)
	_finish(false)

func _run():
	#the card database is loaded by the main menu (same as starting the game)
	_log("loading the card database through the main menu")
	_menu = load("res://src/wc/MainMenu.tscn").instance()
	add_child(_menu)
	var last_report = 0
	while !cfc.all_loaded and !_done:
		yield(get_tree().create_timer(0.5), "timeout")
		var elapsed = (OS.get_ticks_msec() - _start_ms) / 1000
		if elapsed - last_report >= 5:
			last_report = elapsed
			_log("waiting for the card database: main menu load status %s, cards %s/%s" % [str(_menu.get("_load_status")), str(cfc._cards_loaded), str(cfc._total_cards)])
	if _done:
		return
	_log("card database loaded (%d cards)" % cfc.card_definitions.size())
	TranslationServer.set_locale("ko")
	cfc.load_card_translations()

	var sets = _arg("korean-check-sets", "core").split(",", false)
	var extra = {}
	var extra_path = _arg("korean-check-extra")
	if extra_path:
		var f = File.new()
		if f.open(extra_path, File.READ) == OK:
			var parsed = parse_json(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				extra = parsed
				_log("temporary Korean data: %d cards from %s" % [extra.size(), extra_path])
			else:
				_log("WARNING: %s is not a JSON object, ignored" % extra_path)
		else:
			_log("WARNING: can't read " + extra_path)

	var only = "--korean-check-only" in OS.get_cmdline_args()
	var cards = _arg("korean-check-cards").split(",", false)
	var ids = {}
	for id in cfc.card_definitions:
		if cfc.card_definitions[id].get("_set", "") in sets:
			ids[id] = true
	for id in cards:
		if cfc.card_definitions.has(id):
			ids[id] = true
		else:
			_log("WARNING: unknown card " + id)
	if !only:
		for id in cfc.card_translations.get("ko", {}):
			ids[id] = true
		for id in extra:
			ids[id] = true
	_log("checking %d cards (sets %s%s%s)" % [ids.size(), str(sets), (", cards " + str(cards)) if cards else "", ", only these" if only else ""])

	var checker = Checker.new()
	var summary = checker.run(ids.keys(), _out_dir, extra, funcref(self, "_on_progress"))
	checker.cleanup()
	if !summary:
		_log("ERROR: the report could not be written")
		_finish(false)
		return
	_log("done: %d cards, %s" % [summary.get("cards", 0), str(summary.get("verdicts", {}))])
	_finish(true)

func _on_progress(done: int, total: int) -> void:
	if done % 25 == 0 or done == total:
		_log("checked %d / %d cards" % [done, total])

func _finish(ok: bool) -> void:
	if _done:
		return
	_done = true
	if "--korean-check-quit" in OS.get_cmdline_args():
		_log("quitting (%s)" % ("ok" if ok else "with errors"))
		get_tree().quit(0 if ok else 1)
