extends Node
#
# Progression system tests (unlocks, records, challenges, rewards, progress.json).
# Started by ProgressionTestRunner.tscn, in an isolated test profile only
# (see Test/progression/run_progression_tests.sh and docs/PROGRESSION_SYSTEM.md).
#
# WC_PROGRESSION_TEST_MODE:
#   unit      the progression classes (store, migration, recovery, definitions,
#             challenges, rewards, contexts, developer tools, ownership)
#   suite     the real engine through the TestSuite (scenarios/*.json): what is
#             recorded for each card play / damage / thwart
#   realgame  a real game (WC_PROGRESSION_TEST_SCENARIO = rhino | klaw): save,
#             load, rollback, victory, defeat, try again, debug, main menu
#   menu      the team selection lists and an existing deck
# Results: user://progression_test_results/<mode>[_<scenario>].log ("PASS ..." / "FAIL ...",
# last line "finished: passed N failed M")
#
const PM = preload("res://src/wc/progression/ProgressionManager.gd")
const Store = preload("res://src/wc/progression/ProgressionStore.gd")
const GS = preload("res://src/wc/progression/GameplayStats.gd")
const Defs = preload("res://src/wc/progression/UnlockDefinitions.gd")
const TEST_DEFS = "res://data/progression/test/unlock_conditions_test.json"
const RESULTS_DIR := "user://progression_test_results/"
const SCENARIOS_DIR := "res://Test/progression/scenarios/"
var mode = OS.get_environment("WC_PROGRESSION_TEST_MODE")
var scenario = OS.get_environment("WC_PROGRESSION_TEST_SCENARIO")
var log_name = mode + ("_" + scenario if mode == "realgame" and scenario else "")
var log_lines = []
var passed = 0
var failed = 0
const T = "user://progression_test_tmp/"

func _log(t):
	print("[progression-test] ", t)
	log_lines.append(str(t))
	Directory.new().make_dir_recursive(RESULTS_DIR)
	var f = File.new()
	f.open(RESULTS_DIR + log_name + ".log", File.WRITE)
	f.store_string(PoolStringArray(log_lines).join("\n"))
	f.close()

func _check(name, ok, detail = ""):
	if ok:
		passed += 1
	else:
		failed += 1
	_log(("PASS " if ok else "FAIL ") + name + ("  | " + str(detail) if str(detail) else ""))

func _wait(sec):
	var t = OS.get_ticks_msec() + int(sec * 1000)
	while OS.get_ticks_msec() < t:
		yield(get_tree(), "idle_frame")

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	_run()

func _run():
	while !cfc.all_loaded:
		yield(_wait(0.5), "completed")
	yield(_wait(1.0), "completed")
	_log("mode " + mode + ", global progression: " + str(cfc.progression.setup_report) + " adventure %s multiplayer %s" % [str(cfc.game_settings.get("adventure_mode")), str(gameData.is_multiplayer_game)])
	match mode:
		"unit":
			_unit()
		"suite":
			yield(_suite(), "completed")
		"realgame":
			yield(_realgame(), "completed")
		"menu":
			yield(_menu(), "completed")
		_:
			_check("known test mode '%s'" % mode, false)
	_log("finished: passed %d failed %d" % [passed, failed])
	get_tree().quit()

# ------------------------------------------------------------ helpers

func _write(path, text):
	var f = File.new()
	f.open(path, File.WRITE)
	f.store_string(text)
	f.close()

func _md5(path):
	var f = File.new()
	return f.get_md5(path) if f.file_exists(path) else "-"

func _exists(path):
	return File.new().file_exists(path)

func _clean_dir():
	var d = Directory.new()
	d.make_dir_recursive(T)
	for f in CFUtils.list_files_in_directory(T):
		d.remove(T + f)

func _mgr(progress, settings, defs = PM.DEFINITIONS_PATH):
	var m = PM.new()
	m.setup(progress, settings, defs)
	return m

const LEGACY := {
	"adventure_mode": true,
	"unlocked_heroes": ["01001a", "01019a", "22001a"],
	"unlocked_villains": ["01097", "01116a"],
	"hero_victories": {"01001a": 5},
	"heroes_used_for_unlocks": {"01001a": true},
	"villain_defeats": {"01097a": 5},
	"villains_used_for_unlocks": {"01097a": true},
	"music_volume": 7,
}

func _session(result, counters = {}, opts = {}):
	var s = GS.new()
	var heroes = opts.get("heroes", [{"slot": 1, "hero_id": "01001a", "player_id": 1, "local": true}])
	s.begin(opts.get("id", "t_%d_%d" % [OS.get_ticks_usec(), randi()]), opts.get("context", "normal"),
			{"scenario_id": opts.get("scenario", "01097a"), "expert": opts.get("expert", false), "heroes": heroes})
	for m in counters:
		var _ok = s.add(m, counters[m], opts.get("slot", 1))
	s.tainted = opts.get("tainted", "")
	if result:
		s.set_result(result)
	return s

# ------------------------------------------------------------ unit tests

func _unit():
	#single player, as the team selection sets it (Adventure Mode is off in multiplayer)
	gameData.init_1player()
	_clean_dir()
	var settings = T + "settings.json"
	var progress = T + "progress.json"
	var legacy_text = JSON.print(LEGACY, "\t")

	# --- new user (no settings): progress created, initial content only
	var m = _mgr(T + "new_progress.json", T + "missing_settings.json")
	var d = Store.read_json(T + "new_progress.json")
	_check("new user: progress.json created and valid", Store.is_valid(d), m.setup_report)
	_check("new user: initial content Spider-Man / Rhino only", d and d["unlocked"]["heroes"].keys() == ["01001a"] and d["unlocked"]["scenarios"].keys() == ["01097"], d["unlocked"] if d else "")
	_check("new user: no play record invented", d and int(d["stats"]["cumulative"]["games_won"]) == 0 and d["stats"]["heroes"].empty())

	# --- migration of the legacy settings
	_write(settings, legacy_text)
	var settings_md5 = _md5(settings)
	m = _mgr(progress, settings)
	d = Store.read_json(progress)
	_check("migration: report", m.setup_report["migration"].begins_with("migrated {"), m.setup_report)
	_check("migration: settings backup written first, identical", _md5(Store.settings_backup_path(settings)) == settings_md5, Store.settings_backup_path(settings))
	_check("migration: settings.json itself unchanged", _md5(settings) == settings_md5)
	for h in LEGACY["unlocked_heroes"]:
		_check("migration: hero %s still unlocked" % h, d["unlocked"]["heroes"].has(h))
	for v in LEGACY["unlocked_villains"]:
		_check("migration: villain %s still unlocked" % v, d["unlocked"]["scenarios"].has(v))
	_check("migration: victories kept (Spider-Man 5 wins, games won 5)", int(d["stats"]["heroes"]["01001a"]["wins"]) == 5 and int(d["stats"]["cumulative"]["games_won"]) == 5, d["stats"])
	_check("migration: Rhino 5 defeats kept", int(d["stats"]["scenarios"]["01097a"]["wins"]) == 5)
	_check("migration: no defeats / other counters invented", int(d["stats"]["cumulative"]["games_lost"]) == 0 and int(d["stats"]["cumulative"]["event_cards_played"]) == 0 and !d["stats"]["difficulties"])
	_check("migration: legacy adventure state kept", d["legacy_adventure"]["heroes_used_for_unlocks"].get("01001a", false) and d["legacy_adventure"]["villains_used_for_unlocks"].get("01097a", false))
	_check("migration: no card / pack ownership invented", d["owned"]["cards"].empty() and d["owned"]["card_packs"].empty())
	_check("migration: marked done", d["migration"]["from_settings"]["done"] == true)

	# --- again: no double import
	m = _mgr(progress, settings)
	d = Store.read_json(progress)
	_check("migration twice: not imported again", m.setup_report["migration"] == "done before" and int(d["stats"]["cumulative"]["games_won"]) == 5, m.setup_report)

	# --- the settings reset (the settings file deleted): unlocks kept
	Directory.new().remove(settings)
	m = _mgr(progress, settings)
	_check("settings reset: unlocks kept in progress", m.get_unlocked_hero_ids().size() == 3 and m.get_stat("games_won") == 5, m.get_unlocked_hero_ids())
	_write(settings, legacy_text)

	# --- corrupt file, a backup exists
	var good = _md5(progress)
	var save_ok = m.store.save(m.store.data)  # makes progress.json.bak
	_write(progress, "{ this is not json")
	m = _mgr(progress, settings)
	var copies = []
	for f in CFUtils.list_files_in_directory(T):
		if f.begins_with("progress.json.corrupt."):
			copies.append(f)
	_check("corrupt file: backup used", save_ok and m.store.load_status == "recovered_backup", m.store.load_status)
	_check("corrupt file: the broken file kept aside, not overwritten with empty data", copies.size() == 1, copies)
	_check("corrupt file: unlocks intact", m.get_unlocked_hero_ids().size() == 3 and m.get_stat("games_won") == 5)
	_check("corrupt file: progress.json valid again", Store.is_valid(Store.read_json(progress)))

	# --- corrupt file, no backup: kept aside, data rebuilt from the legacy settings
	Directory.new().remove(progress + ".bak")
	_write(progress, "[1,2")
	m = _mgr(progress, settings)
	_check("corrupt, no backup: not emptied (rebuilt from the legacy settings)", m.store.load_status == "corrupt_no_backup" and m.get_unlocked_hero_ids().size() == 3 and m.get_stat("games_won") == 5, [m.store.load_status, m.setup_report])
	_check("corrupt, no backup: the possible loss recorded", m.get_recovery_status()["status"] == "rebuilt_from_settings" and m.get_recovery_status()["possible_data_loss"], m.get_recovery_status())

	# --- save failures: the file on disk stays as it was
	for where in ["write_tmp", "verify", "replace"]:
		var before = _md5(progress)
		var data_before = JSON.print(m.store.data)
		var next = m.store.data.duplicate(true)
		next["unlocked"]["heroes"]["99999x"] = {"source": "test"}
		m.store.simulate_failure = where
		var ok = m.store.save(next)
		_check("save failure (%s): refused, file unchanged, memory unchanged" % where, !ok and _md5(progress) == before and JSON.print(m.store.data) == data_before, m.store.last_error)

	# --- a newer schema: used read only
	var newer = m.store.data.duplicate(true)
	newer["schema_version"] = 99
	_write(T + "newer.json", JSON.print(newer))
	var newer_md5 = _md5(T + "newer.json")
	var mn = _mgr(T + "newer.json", T + "missing_settings.json")
	_check("newer schema: read only, not rewritten", mn.store.read_only and !mn.store.save(mn.store.data) and _md5(T + "newer.json") == newer_md5)

	# --- Adventure Mode OFF in the legacy settings: nothing more than the lists
	_write(T + "settings_off.json", JSON.print({"adventure_mode": false, "unlocked_heroes": ["01001a"], "unlocked_villains": ["01097"]}))
	var moff = _mgr(T + "progress_off.json", T + "settings_off.json")
	_check("Adventure Mode OFF: only the recorded unlocks (not every hero)", moff.get_unlocked_hero_ids() == ["01001a"], moff.get_unlocked_hero_ids())

	_unit_battle_ids()
	_unit_recovery()
	_unit_definitions()
	_unit_challenges()
	_unit_contexts_and_dev()
	_unit_ownership()

# the finished battles are kept for good: an old save finished again is refused
func _unit_battle_ids():
	var path = T + "battles_progress.json"
	var m = _mgr(path, T + "missing_settings.json")
	var count = 205
	var first = "battle_0000"
	var all_ok = true
	for i in count:
		var r = m._apply_session(_session("victory" if i % 2 else "defeat", {}, {"id": "battle_%04d" % i}))
		all_ok = all_ok and r.get("applied", false)
	var d = Store.read_json(path)
	_check("%d battles applied and saved" % count, all_ok and d["battles"]["applied"].size() == count and d["battles"]["order"].size() == count, d["battles"]["applied"].size())
	var md5 = _md5(path)
	var r = m._apply_session(_session("victory", {"event_cards_played": 3}, {"id": first}))
	_check("after %d battles the first battle id is still refused" % count, !r["applied"] and r["reason"] == "already applied" and _md5(path) == md5, r.get("reason"))
	m = _mgr(path, T + "missing_settings.json")
	r = m._apply_session(_session("victory", {}, {"id": first}))
	_check("after a restart (reloaded file) the first battle id is still refused", !r["applied"] and r["reason"] == "already applied")
	_check("games completed counted once per battle (%d)" % count, m.get_stat("games_completed") == count, m.get_stat("games_completed"))
	# a file of the previous version (only the last 200 ids kept): loaded as it is
	var old = Store.read_json(path)
	var order = old["battles"]["order"]
	var trimmed = order.slice(order.size() - 200, order.size() - 1)
	var applied = {}
	for id in trimmed:
		applied[id] = old["battles"]["applied"][id]
	old["battles"] = {"applied": applied, "order": trimmed}
	var old_path = T + "old_battles_progress.json"
	_write(old_path, JSON.print(old, "\t"))
	var mo = _mgr(old_path, T + "missing_settings.json")
	_check("old file (200 ids): loaded, nothing invented for the ids removed before", mo.store.load_status == "loaded" and mo.store.data["battles"]["applied"].size() == 200 and !mo.store.data["battles"]["applied"].has(first))
	r = mo._apply_session(_session("victory", {}, {"id": "battle_new"}))
	_check("old file: new battles kept with the old ones (201)", r["applied"] and Store.read_json(old_path)["battles"]["applied"].size() == 201)

func _copies_of(file_name):
	var copies = []
	for f in CFUtils.list_files_in_directory(T):
		if f.begins_with(file_name + ".corrupt."):
			copies.append(T + f)
	return copies

func _set_text(path, text):
	_write(path, text)
	return _md5(path)

# unreadable progress.json / backup: the files kept, the loss recorded, a status for the menu
func _unit_recovery():
	var settings = T + "rec_settings.json"
	_write(settings, JSON.print(LEGACY))
	# main file broken, backup good
	var path = T + "rec_a.json"
	var m = _mgr(path, settings)
	var _r = m._apply_session(_session("victory", {"event_cards_played": 2}, {"id": "rec_a_1"}))
	_r = m._apply_session(_session("victory", {"event_cards_played": 2}, {"id": "rec_a_2"}))
	var broken_md5 = _set_text(path, "{ broken")
	var bak_md5 = _md5(path + ".bak")
	m = _mgr(path, settings)
	var st = m.get_recovery_status()
	var copies = _copies_of("rec_a.json")
	_check("main broken: restored from the backup", st["status"] == "recovered_from_backup" and m.store.load_status == "recovered_backup" and m.get_stat("games_won") == 6, [st, m.get_stat("games_won")])
	_check("main broken: the broken file kept as it was", copies.size() == 1 and _md5(copies[0]) == broken_md5, copies)
	_check("main broken: the good backup not overwritten by the broken file", Store.is_valid(Store.read_json(path + ".bak")) and _md5(path + ".bak") == bak_md5)
	_check("main broken: possible loss of the last save reported, notice pending", st["possible_data_loss"] and st["pending_notice"] and st["message"].find(".bak") >= 0)
	_check("main broken: the status saved in progress.json", Store.read_json(path)["recovery"].get("status", "") == "recovered_from_backup")
	_check("acknowledge the notice: saved, status kept", m.acknowledge_recovery_notice() and !_mgr(path, settings).get_recovery_status()["pending_notice"] and _mgr(path, settings).get_recovery_status()["status"] == "recovered_from_backup")
	_check("normal load after a recovery: no new recovery", _mgr(path, settings).store.load_status == "loaded")
	# both broken, legacy settings available: rebuilt from them, the loss recorded
	path = T + "rec_b.json"
	m = _mgr(path, settings)
	_r = m._apply_session(_session("victory", {"ally_cards_played": 4}, {"id": "rec_b_1"}))
	_r = m._apply_session(_session("victory", {}, {"id": "rec_b_2"}))
	broken_md5 = _set_text(path, "[1, 2")
	var broken_bak_md5 = _set_text(path + ".bak", "not json either")
	m = _mgr(path, settings)
	st = m.get_recovery_status()
	var kept = _copies_of("rec_b.json") + _copies_of("rec_b.json.bak")
	var kept_md5 = []
	for f in kept:
		kept_md5.append(_md5(f))
	_log("recovery (both broken): " + str(st))
	_check("both broken: the two broken files kept as they were", kept.size() == 2 and broken_md5 in kept_md5 and broken_bak_md5 in kept_md5, kept)
	_check("both broken: rebuilt from settings.json, status 'rebuilt_from_settings'", st["status"] == "rebuilt_from_settings" and m.get_unlocked_hero_ids().size() == 3 and m.get_stat("games_won") == 5, [st["status"], m.get_unlocked_hero_ids()])
	_check("both broken: the records after the first migration reported as possibly lost", st["possible_data_loss"] and st["message"].find("after the first migration") >= 0 and m.get_stat("ally_cards_played") == 0)
	_check("both broken: progress.json valid again, the status in it", Store.is_valid(Store.read_json(path)) and Store.read_json(path)["recovery"]["status"] == "rebuilt_from_settings")
	_check("both broken: status still there after a restart", _mgr(path, settings).get_recovery_status()["status"] == "rebuilt_from_settings")
	# both broken, nothing to rebuild from
	path = T + "rec_c.json"
	m = _mgr(path, T + "missing_settings.json")
	_r = m._apply_session(_session("victory", {}, {"id": "rec_c_1"}))
	_set_text(path, "")
	_set_text(path + ".bak", "{")
	m = _mgr(path, T + "missing_settings.json")
	st = m.get_recovery_status()
	_check("nothing readable, no legacy settings: 'started_empty' recorded, files kept", st["status"] == "started_empty" and st["possible_data_loss"] and (_copies_of("rec_c.json") + _copies_of("rec_c.json.bak")).size() == 2, st)
	# a broken file that can't be copied aside: nothing written
	path = T + "rec_d.json"
	var d_md5 = _set_text(path, "{ broken")
	var store = Store.new(path)
	store.simulate_failure = "copy"
	var _d = store.load_data()
	_check("broken file not copyable: read only, the file left untouched", store.read_only and store.load_status == "corrupt_unpreserved" and !store.save(store.data) and _md5(path) == d_md5, store.load_status)
	# a normal file: no recovery status
	_check("no problem: recovery status 'none'", _mgr(T + "rec_e.json", settings).get_recovery_status()["status"] == "none")

func _unit_definitions():
	var m = _mgr("", T + "missing_settings.json", TEST_DEFS)
	var ids = m.get_challenge_ids()
	_check("test definitions: 8 challenges enabled, mode challenges", ids.size() == 8 and m.get_unlock_mode() == "challenges", [ids, m.definitions.all_errors()])
	_check("production definitions: legacy mode, no challenge", _mgr("", T + "missing_settings.json").get_challenge_ids().empty() and _mgr("", T + "missing_settings.json").get_unlock_mode() == "legacy_adventure")
	var bad = {
		"schema_version": 1, "unlock_mode": "challenges",
		"initial_content": {"heroes": ["nohero"]},
		"challenges": [
			{"id": "ok", "condition": {"type": "counter", "metric": "games_won", "scope": "cumulative", "operator": "gte", "target": 1}, "rewards": [{"type": "hero", "id": "01010a"}]},
			{"id": "dup", "condition": {"type": "result", "result": "victory"}, "rewards": [{"type": "hero", "id": "01010a"}]},
			{"id": "dup", "condition": {"type": "result", "result": "victory"}, "rewards": [{"type": "hero", "id": "01019a"}]},
			{"id": "bad_hero", "condition": {"type": "hero_used", "hero_id": "zzz"}, "rewards": [{"type": "hero", "id": "01010a"}]},
			{"id": "bad_type", "condition": {"type": "javascript", "code": "1"}, "rewards": [{"type": "hero", "id": "01010a"}]},
			{"id": "bad_scope", "condition": {"type": "counter", "metric": "games_won", "scope": "forever", "target": 1}, "rewards": [{"type": "hero", "id": "01010a"}]},
			{"id": "bad_operator", "condition": {"type": "counter", "metric": "games_won", "scope": "cumulative", "operator": "~=", "target": 1}, "rewards": [{"type": "hero", "id": "01010a"}]},
			{"id": "negative", "condition": {"type": "counter", "metric": "games_won", "scope": "cumulative", "target": -2}, "rewards": [{"type": "hero", "id": "01010a"}]},
			{"id": "fraction", "condition": {"type": "counter", "metric": "games_won", "scope": "cumulative", "target": 1.5}, "rewards": [{"type": "hero", "id": "01010a"}]},
			{"id": "no_rewards", "condition": {"type": "result", "result": "victory"}, "rewards": []},
			{"id": "empty_all", "condition": {"type": "all", "conditions": []}, "rewards": [{"type": "hero", "id": "01010a"}]},
			{"id": "bad_child", "condition": {"type": "any", "conditions": [{"type": "result", "result": "victory"}, 5]}, "rewards": [{"type": "hero", "id": "01010a"}]},
			{"id": "planned_metric", "condition": {"type": "counter", "metric": "healing_done", "scope": "cumulative", "target": 3}, "rewards": [{"type": "hero", "id": "01010a"}]},
			{"id": "unknown_metric", "condition": {"type": "counter", "metric": "fun", "scope": "cumulative", "target": 3}, "rewards": [{"type": "hero", "id": "01010a"}]},
			{"id": "bad_reward_ids", "condition": {"type": "result", "result": "victory"}, "rewards": [{"type": "card", "id": "nocard"}, {"type": "card_pack", "id": "nopack"}, {"type": "scenario", "id": "noscenario"}]},
			{"id": "bad_reward_type", "condition": {"type": "result", "result": "victory"}, "rewards": [{"type": "gold", "id": "100"}]},
		]
	}
	var defs = Defs.new()
	defs.set_data(bad)
	defs.validate(m._catalog, m.evaluator)
	var errs = defs.all_errors()
	_log("invalid definitions, errors:\n  " + PoolStringArray(errs).join("\n  "))
	_check("invalid definitions: only the valid challenge stays enabled", defs.enabled_ids() == ["ok"], defs.enabled_ids())
	for id in ["dup", "bad_hero", "bad_type", "bad_scope", "bad_operator", "negative", "fraction", "no_rewards", "empty_all", "bad_child", "planned_metric", "unknown_metric", "bad_reward_ids", "bad_reward_type"]:
		var c = defs.get_challenge(id)
		_check("invalid definitions: '%s' disabled with a reason" % id, c and !c["enabled"] and c["errors"], c.get("errors", []) if c else "missing")
	_check("invalid definitions: unknown initial content reported", str(errs).find("nohero") >= 0)
	var missing = Defs.new()
	var ok = missing.load_file("res://data/progression/nothing.json")
	_check("missing definitions file: legacy fallback, no challenge", !ok and missing.unlock_mode == "legacy_adventure" and missing.enabled_ids().empty() and missing.initial_content["heroes"] == ["01001a"])
	var broken_path = T + "broken_defs.json"
	_write(broken_path, "{\"challenges\": [ ,, ]")
	var broken = Defs.new()
	ok = broken.load_file(broken_path)
	_check("broken definitions file (bad JSON): fallback, reported", !ok and broken.errors.size() >= 1, broken.errors)
	# the game still uses a manager with broken definitions: nothing given
	var mb = _mgr("", T + "missing_settings.json", broken_path)
	var r = mb._apply_session(_session("victory", {"event_cards_played": 50}))
	_check("broken definitions: battle applied, nothing given by challenges", r["applied"] and r["completed_challenges"].empty(), r)

func _unit_challenges():
	var m = _mgr("", T + "missing_settings.json", TEST_DEFS)
	var heroes_before = m.get_unlocked_hero_ids().size()
	# defeat: cumulative counters kept, victory challenges not met
	var r = m._apply_session(_session("defeat", {"event_cards_played": 6, "upgrade_cards_played": 4}, {"expert": true}))
	_check("defeat: applied, records kept (events 6)", r["applied"] and m.get_stat("event_cards_played") == 6 and m.get_stat("games_lost") == 1, r)
	_check("defeat: 'expert victory' (AND victory + expert) not met", !m.get_challenge_progress("test_expert_victory")["completed"])
	_check("defeat: 'first victory' not met", !m.get_challenge_progress("test_first_victory")["completed"])
	var p = m.get_challenge_progress("test_events_10")
	_check("progress query: events 6 / 10", p["progress"]["current"] == 6 and p["progress"]["target"] == 10 and !p["completed"], p["progress"])
	# victory vs Rhino in expert with 2 allies and a big hit: many challenges at once
	r = m._apply_session(_session("victory", {"event_cards_played": 4, "ally_cards_played": 2, "max_attack_damage": 9}, {"expert": true, "id": "battle_A"}))
	var done = []
	for c in r["completed_challenges"]:
		done.append(c["challenge"])
	done.sort()
	_log("battle A completed: " + str(done) + " new content " + str(r["new_content"]))
	var expected = ["test_allies_2_in_one_battle", "test_big_hit_or_thwart", "test_defeat_rhino", "test_events_10", "test_expert_victory", "test_first_victory"]
	_check("one battle: 6 challenges completed together (cumulative events reached after a defeat)", done == expected, done)
	_check("several rewards of one challenge (Rhino: villain + hero + card)", m.is_scenario_unlocked("01137a") and m.is_hero_unlocked("01029a") and m.is_card_owned("01002"))
	_check("card pack reward (cap, core) owned", m.is_pack_owned("cap") and m.is_pack_owned("core"))
	_check("rewards granted recorded per challenge", m.store.data["rewards_granted"]["test_defeat_rhino"].size() == 3)
	var card_02 = m.store.data["owned"]["cards"].get("01002", {})
	_check("individual card vs pack: 01002 owned individually AND via pack core", card_02.get("source", "") == "challenge:test_defeat_rhino" and m.is_pack_owned("core"))
	# same battle again: nothing
	var snapshot = JSON.print(m.store.data["stats"])
	r = m._apply_session(_session("victory", {"event_cards_played": 4}, {"id": "battle_A"}))
	_check("same battle id twice: not applied again", !r["applied"] and r["reason"] == "already applied" and JSON.print(m.store.data["stats"]) == snapshot, r.get("reason"))
	# more victories: three victories, no reward twice
	r = m._apply_session(_session("victory", {"ally_cards_played": 3}))
	done = []
	for c in r["completed_challenges"]:
		done.append(c["challenge"])
	_check("2nd victory: completed challenges not given again", done.empty(), done)
	r = m._apply_session(_session("victory", {}))
	done = []
	for c in r["completed_challenges"]:
		done.append(c["challenge"])
	_check("3rd victory: 'three victories' (cumulative) completed", done == ["test_three_victories"] and m.is_scenario_unlocked("01116a"), done)
	_check("upgrades 4 < 10: not completed", !m.get_challenge_progress("test_upgrades_10")["completed"])
	# a reward already owned: listed, not given twice
	var m2 = _mgr("", T + "missing_settings.json", TEST_DEFS)
	var _g = m2.resolver.grant(m2.store.data, "hero", "01010a", "test")
	r = m2._apply_session(_session("victory", {}))
	var first = {}
	for c in r["completed_challenges"]:
		if c["challenge"] == "test_first_victory":
			first = c
	_check("reward already owned: challenge completed, the hero not given twice", first and first["granted"].empty() and first["already"].size() == 1, first)
	# save failure at the end of a battle: nothing given, nothing completed
	var m3 = _mgr(T + "fail_progress.json", T + "missing_settings.json", TEST_DEFS)
	var before = _md5(T + "fail_progress.json")
	m3.store.simulate_failure = "verify"
	r = m3._apply_session(_session("victory", {"ally_cards_played": 5}))
	_check("save failure at battle end: nothing given / completed / counted", !r["applied"] and !m3.is_hero_unlocked("01010a") and m3.store.data["challenges"]["completed"].empty() and m3.get_stat("games_won") == 0 and _md5(T + "fail_progress.json") == before, r.get("reason"))
	r = m3._apply_session(_session("victory", {}, {"id": "retry_after_failure"}))
	_check("next battle after a failure: applied normally", r["applied"] and m3.is_hero_unlocked("01010a"))
	# per hero cumulative and keyed conditions
	var m4 = _mgr("", T + "missing_settings.json", TEST_DEFS)
	var two = [{"slot": 1, "hero_id": "01001a", "player_id": 1, "local": true}, {"slot": 2, "hero_id": "01010a", "player_id": 1, "local": true}]
	var s = _session("", {}, {"heroes": two})
	var _a = s.add("event_cards_played", 2, 1)
	_a = s.add("ally_cards_played", 1, 2)
	_a = s.add("damage_dealt", 5, 2)
	s.set_result("victory")
	r = m4._apply_session(s)
	_check("local 2 heroes: the player's games won +1 (once)", m4.get_stat("games_won") == 1 and m4.get_stat("games_completed") == 1)
	_check("local 2 heroes: each hero +1 win", m4.get_stat("hero_wins", "01001a") == 1 and m4.get_stat("hero_wins", "01010a") == 1)
	_check("local 2 heroes: records per hero (Spider-Man events 2, Captain Marvel ally 1 damage 5)", m4.get_stat("event_cards_played", "", "01001a") == 2 and m4.get_stat("ally_cards_played", "", "01010a") == 1 and m4.get_stat("damage_dealt", "", "01010a") == 5 and m4.get_stat("event_cards_played", "", "01010a") == 0)
	_check("team totals: events 2, allies 1, damage 5", m4.get_stat("event_cards_played") == 2 and m4.get_stat("ally_cards_played") == 1 and m4.get_stat("damage_dealt") == 5)
	_check("difficulty / villain records", m4.get_stat("difficulty_wins", "standard") == 1 and m4.get_stat("scenario_wins", "01097a") == 1 and m4.get_stat("distinct_scenarios_won") == 1)
	# a remote hero (future multiplayer): never counted for the local player
	var s2 = _session("", {}, {"heroes": [{"slot": 1, "hero_id": "01001a", "player_id": 1, "local": true}, {"slot": 2, "hero_id": "01019a", "player_id": 2, "local": false}]})
	_check("remote hero's actions not recorded for the local player", !s2.add("event_cards_played", 1, 2) and s2.counters["event_cards_played"] == 0)
	_check("unsupported metric not recorded", !s2.add("healing_done", 3, 1) and !s2.counters.has("healing_done"))
	# legacy mode (production): a victory gives the legacy unlock, never the challenge rewards
	var ml = _mgr("", T + "missing_settings.json")
	r = ml._apply_session(_session("victory", {"event_cards_played": 50, "ally_cards_played": 9}))
	_check("legacy mode: no challenge reward, legacy unlock only", r["applied"] and r["completed_challenges"].empty() and r["legacy_unlocks"]["heroes"].size() >= 1, r["legacy_unlocks"])
	_log("legacy unlock: " + str(r["legacy_unlocks"]))
	# the test rewards never reach the normal player
	var real = cfc.progression
	_check("global (normal) progression uses the production definitions", real.get_unlock_mode() == "legacy_adventure" and real.get_challenge_ids().empty())

func _unit_contexts_and_dev():
	var m = _mgr(T + "ctx_progress.json", T + "missing_settings.json", TEST_DEFS)
	var real_md5 = _md5(T + "ctx_progress.json")
	for ctx in ["autotest", "developer"]:
		var r = m._apply_session(_session("victory", {"ally_cards_played": 5}, {"context": ctx}))
		_check("context %s: recorded in the sandbox, real progress file unchanged" % ctx, r["applied"] and _md5(T + "ctx_progress.json") == real_md5 and m.store.data["stats"]["cumulative"]["games_won"] == 0, r.get("context"))
	_check("sandbox has the test records", m.sandbox.data["stats"]["cumulative"]["games_won"] == 2)
	for ctx in ["network", "deck_test"]:
		var r = m._apply_session(_session("victory", {"ally_cards_played": 5}, {"context": ctx}))
		_check("context %s: not recorded anywhere" % ctx, !r["applied"] and _md5(T + "ctx_progress.json") == real_md5, r.get("reason"))
	var r = m._apply_session(_session("victory", {"ally_cards_played": 5}, {"tainted": "debug"}))
	_check("debug-tainted battle: not recorded", !r["applied"] and _md5(T + "ctx_progress.json") == real_md5, r.get("reason"))
	# developer tools
	_check("developer tools available (editor binary, debug build)", m.dev_is_available(), [OS.is_debug_build(), OS.has_feature("editor")])
	_check("before: She-Hulk not usable", !m.is_hero_usable("01019a"))
	m.dev_set_allow_all("heroes", true)
	m.dev_set_allow_all("scenarios", true)
	m.dev_set_allow_all("cards", true)
	_check("allow all: every hero usable, not recorded as unlocked", m.is_hero_usable("01019a") and !m.is_hero_unlocked("01019a") and _md5(T + "ctx_progress.json") == real_md5)
	m.dev_set_allow_all("heroes", false)
	m.dev_set_allow_all("scenarios", false)
	m.dev_set_allow_all("cards", false)
	_check("allow all off: back to the real unlocks", !m.is_hero_usable("01019a") and m.is_hero_usable("01001a"))
	# a battle played with "allow all" is never recorded (on at the start, or turned on during it)
	m.dev_set_allow_all("heroes", true)
	m.begin_battle()
	_check("allow all at the battle start: battle marked, not recorded", m.session.tainted == "developer_allow_all" and m.dev_allow_all_active(), m.session.tainted)
	m.session.set_result("victory")
	var ra = m._apply_session(m.session)
	_check("allow all battle: nothing applied, progress file unchanged", !ra["applied"] and _md5(T + "ctx_progress.json") == real_md5, ra.get("reason"))
	m.dev_set_allow_all("heroes", false)
	m.begin_battle()
	_check("allow all off: a normal battle again", m.session.tainted == "" and !m.dev_allow_all_active())
	m.dev_set_allow_all("scenarios", true)
	_check("allow all turned on during a battle: battle marked", m.session.tainted == "developer_allow_all")
	m.dev_set_allow_all("scenarios", false)
	m.session = null
	m.dev_use_sandbox(true)
	var f = m.dev_force_complete("test_upgrades_10")
	_check("force complete (sandbox): reward given in the sandbox only", f.get("granted", []).size() == 1 and m.sandbox.data["unlocked"]["heroes"].has("01019a") and !m.is_hero_unlocked("01019a"), f)
	f = m.dev_force_complete("test_upgrades_10")
	_check("force complete twice: refused", f.has("error"), f)
	m.dev_reset_sandbox()
	_check("sandbox reset: test progress cleared, real progress untouched", !m.sandbox.data["unlocked"]["heroes"].has("01019a") and _md5(T + "ctx_progress.json") == real_md5)
	_check("dev progress view", m.dev_get_progress("sandbox").has("stats") and m.dev_get_progress("real").has("stats"))
	m.dev_use_sandbox(false)
	# the global manager: the same with the real (iso) user data
	var g = cfc.progression
	var g_md5 = _md5("user://progress.json")
	g.dev_set_allow_all("heroes", true)
	var all_heroes = cfc.get_unlocked_heroes().size()
	g.dev_set_allow_all("heroes", false)
	var unlocked = cfc.get_unlocked_heroes().size()
	_check("menu list (cfc.get_unlocked_heroes): all with allow all (%d), real unlocks after (%d); progress.json unchanged" % [all_heroes, unlocked], all_heroes > unlocked and unlocked >= 1 and _md5("user://progress.json") == g_md5)

func _unit_ownership():
	var m = _mgr("", T + "missing_settings.json", TEST_DEFS)
	var data = m.store.data
	_check("nothing owned at first (Black Cat)", !m.is_card_owned("01002"))
	var _g = m.resolver.grant(data, "card_pack", "core", "test")
	_check("card via its pack: Black Cat (core)", m.get_card_ownership("01002")["via"] == "pack:core")
	# a reprint: a card with duplicate_of_code -> the original's pack counts
	var reprint = ""
	var original = ""
	for id in cfc.card_definitions:
		var c = cfc.card_definitions[id]
		var o = c.get("duplicate_of_code", "")
		if o and cfc.card_definitions.get(o, {}).get("pack_code", "") == "core" and c.get("pack_code", "") != "core":
			reprint = id
			original = o
			break
	_check("reprint %s (copy of core %s): owned through the original" % [reprint, original], reprint and m.get_card_ownership(reprint)["via"] == "reprint:" + original, m.get_card_ownership(reprint))
	_check("battle use: allowed (ownership not enforced yet)", m.can_use_card_in_battle("03002") and !m.is_card_owned("03002"))
	var deck_id = cfc.idx_hero_to_deck_ids.get("01001a", [null])[0]
	var st = m.get_deck_ownership_status(deck_id)
	_log("deck status %s: %s" % [str(deck_id), str(st)])
	_check("deck status: ownership and rules apart; usable in battle while not enforced", st["found"] and st.has("missing_cards") and st["rules"]["checked"] == false and st["battle_usable"] == true)
	var info = m.get_unlock_info("hero", "01010a")
	_check("unlock info for a hero: condition + progress", info["has_condition"] and info["challenges"][0]["id"] == "test_first_victory" and !info["unlocked"], info)
	var info2 = m.get_unlock_info("hero", "01009a")
	_check("unlock info, no condition defined: locked and not given", !info2["has_condition"] and !info2["unlocked"])

# ------------------------------------------------------------ suite (real engine)

var _per_test := {}
func _install_scenarios():
	#the TestSuite runs the files listed in user://Test/_tests.txt (test profile)
	var dir = Directory.new()
	dir.make_dir_recursive("user://Test/")
	var names = []
	for f in CFUtils.list_files_in_directory(SCENARIOS_DIR, "test_"):
		if f.ends_with(".json"):
			var _ok = dir.copy(SCENARIOS_DIR + f, "user://Test/" + f)
			names.append(f)
	names.sort()
	_write("user://Test/_tests.txt", PoolStringArray(names).join("\n"))
	return names

func _suite():
	var names = _install_scenarios()
	_check("suite: %d scenarios installed in the test profile" % names.size(), names.size() == 9, names)
	get_tree().current_scene._start_test_run(["all"], false)
	var ts = null
	var real_before = JSON.print(cfc.progression.store.data["stats"])
	var real_md5 = _md5("user://progress.json")
	while true:
		yield(get_tree(), "idle_frame")
		ts = gameData.get("testSuite")
		if !ts:
			continue
		var s = cfc.progression.session
		if s and ts.current_test_file:
			_per_test[ts.current_test_file.get_file()] = s.describe().duplicate(true)
		if ts.finished:
			break
	var expect = {
		"test_1p_prog_t1_event_damage.json": {"event_cards_played": 1, "damage_dealt": 8, "max_attack_damage": 8, "ally_cards_played": 0},
		"test_1p_prog_t2a_upgrade.json": {"upgrade_cards_played": 1, "ally_cards_played": 0},
		"test_1p_prog_t2b_ally.json": {"ally_cards_played": 1, "upgrade_cards_played": 0},
		"test_1p_prog_t3_stunned.json": {"event_cards_played": 1, "damage_dealt": 0},
		"test_1p_prog_t4_thwart.json": {"threat_removed": 1, "damage_dealt": 0},
		"test_1p_prog_t5_cancel.json": {"event_cards_played": 0, "damage_dealt": 0},
		"test_1p_prog_t7_support.json": {"support_cards_played": 1, "ally_cards_played": 0},
		"test_1p_prog_t8_event_thwart.json": {"event_cards_played": 1, "threat_removed": 3},
		"test_1p_prog_t6_two_heroes.json": {"upgrade_cards_played": 1, "ally_cards_played": 1},
	}
	for f in expect:
		var s = _per_test.get(f, {})
		_log("%s: %s" % [f, str(s)])
		if !s:
			_check(f + ": session seen", false)
			continue
		_check(f + ": context autotest", s["context"] == "autotest", s["context"])
		for m in expect[f]:
			_check("%s: %s = %d" % [f, m, expect[f][m]], int(s["counters"][m]) == expect[f][m], s["counters"][m])
	var two = _per_test.get("test_1p_prog_t6_two_heroes.json", {})
	if two:
		_check("2 heroes: both local, hero 1 upgrade, hero 2 ally", two["heroes"].size() == 2 and two["heroes"][1]["local"] and int(two["per_hero"]["1"]["upgrade_cards_played"]) == 1 and int(two["per_hero"]["2"]["ally_cards_played"]) == 1 and int(two["per_hero"]["1"]["ally_cards_played"]) == 0, two["per_hero"])
	_check("autotest: real progress unchanged", JSON.print(cfc.progression.store.data["stats"]) == real_before and _md5("user://progress.json") == real_md5)
	_log("test suite: passed %d failed %d" % [ts.passed.size(), ts.failed.size()])

# ------------------------------------------------------------ real game (normal context)

const GAMES := {
	"rhino": {"scheme_id": "01097a", "modular_encounters": ["bomb_scare"]},
	"klaw": {"scheme_id": "01116a", "modular_encounters": ["masters_of_evil"]},
}

#Spider-Man (core starter deck) against the villain asked, standard
func _rg_launch(game: String):
	gameData.init_1player()
	var hd = HeroDeckData.new()
	hd.set_hero_id("01001a")
	hd.load_deck_data_from_local_id(5)
	gameData.set_team_data({0: hd})
	var sc = GAMES.get(game, GAMES["rhino"])
	gameData.set_scenario_data({"team": {0: hd.savestate_to_json()}, "scheme_id": sc["scheme_id"],
			"modular_encounters": sc["modular_encounters"], "expert_mode": false,
			"scenario_options": {"expert_mode": false, "standard_override": "standard"}})
	get_tree().change_scene(CFConst.PATH_CUSTOM + "menus/GetReady.tscn")

func _read(path):
	var f = File.new()
	f.open(path, File.READ)
	var t = f.get_as_text()
	f.close()
	return t

func _wait_started():
	var t0 = OS.get_ticks_msec()
	while OS.get_ticks_msec() - t0 < 90000:
		yield(_wait(0.5), "completed")
		if gameData.is_game_started() and cfc.progression.session and gameData.phaseContainer and _step() == "PLAYER_TURN":
			break
		var modal = cfc.get_modal_menu()
		if modal and modal.has_method("_on_OptionalConfirmation_confirmed") and modal.visible:
			#a scenario setup confirmation (e.g. Klaw): accepted
			modal._on_OptionalConfirmation_confirmed()
			yield(_wait(1.0), "completed")
	yield(_wait(1.5), "completed")

func _step():
	return gameData.phaseContainer.StepStrings[gameData.phaseContainer.current_step] if is_instance_valid(gameData.phaseContainer) else ""

func _game_over_screen():
	if !cfc.NMAP.has("board") or !is_instance_valid(cfc.NMAP.board):
		return null
	for c in cfc.NMAP.board.get_children():
		if c is GameOver:
			return c
	return null

func _wait_game_over():
	var t0 = OS.get_ticks_msec()
	while OS.get_ticks_msec() - t0 < 30000:
		yield(_wait(0.3), "completed")
		if _game_over_screen():
			break
	yield(_wait(0.5), "completed")

func _stats():
	return Store.read_json("user://progress.json")

func _realgame():
	var P = cfc.progression
	var game = OS.get_environment("WC_PROGRESSION_TEST_SCENARIO")
	_log("real game: Spider-Man vs " + (game if game else "rhino"))
	_rg_launch(game)
	yield(_wait_started(), "completed")
	var s = P.session
	_check("real game: session started, context normal", s and s.context == "normal" and !s.tainted, P.get_session_info())
	_check("real game: hero recorded local (player %d)" % (s.heroes[0]["player_id"] if s else -1), s and s.heroes.size() == 1 and s.heroes[0]["local"] and s.heroes[0]["hero_id"] == "01001a")
	_log("scenario %s difficulty %s" % [s.scenario_id, s.difficulty])
	var battle = s.battle_id
	var before = _stats()
	# save file, records added after the save, load: back to the saved records
	var _a = s.add("event_cards_played", 2, 1)
	gameData.save_gamedata_to_file("user://Saves/progression_test_save.json")
	var saved = Store.read_json("user://Saves/progression_test_save.json")
	_check("save file carries the battle and its records", saved and saved.get("progression", {}).get("session", {}).get("battle_id", "") == battle and int(saved["progression"]["session"]["counters"]["event_cards_played"]) == 2)
	_check("the desync check data (save_gamedata) has no progression key", !gameData.save_gamedata().has("progression"))
	_a = P.session.add("event_cards_played", 3, 1)
	gameData.load_gamedata(saved)
	yield(_wait(3.0), "completed")
	_check("load: same battle, records back to the save (2, not 5)", P.session.battle_id == battle and P.session.counters["event_cards_played"] == 2, P.get_session_info()["counters"])
	# rollback (round save)
	gameData.save_round(50)
	_a = P.session.add("ally_cards_played", 4, 1)
	gameData.reload_round_savegame(50)
	yield(_wait(3.0), "completed")
	_check("rollback: records back to the round save (allies 0)", P.session.battle_id == battle and P.session.counters["ally_cards_played"] == 0 and P.session.counters["event_cards_played"] == 2, P.session.counters)
	# victory
	var adventure_before = before["unlocked"]["heroes"].size() + before["unlocked"]["scenarios"].size()
	gameData.victory()
	yield(_wait_game_over(), "completed")
	var after = _stats()
	var r = P.get_last_battle_result()
	_log("victory result: " + str(r))
	_check("victory: applied once", r.get("applied", false) and after["battles"]["applied"].has(battle))
	_check("victory: games won +1, completed +1", int(after["stats"]["cumulative"]["games_won"]) == int(before["stats"]["cumulative"]["games_won"]) + 1 and int(after["stats"]["cumulative"]["games_completed"]) == int(before["stats"]["cumulative"]["games_completed"]) + 1)
	_check("victory: events +2 (the records of the battle)", int(after["stats"]["cumulative"]["event_cards_played"]) == int(before["stats"]["cumulative"]["event_cards_played"]) + 2)
	_check("victory: Spider-Man wins +1", int(after["stats"]["heroes"]["01001a"]["wins"]) == int(before["stats"]["heroes"].get("01001a", {}).get("wins", 0)) + 1)
	_check("victory: villain + difficulty recorded", int(after["stats"]["scenarios"][s.scenario_id]["wins"]) >= 1 and int(after["stats"]["difficulties"][s.difficulty]["wins"]) >= 1)
	var adventure_after = after["unlocked"]["heroes"].size() + after["unlocked"]["scenarios"].size()
	_check("victory (legacy Adventure Mode): unlock as before (%d -> %d) %s" % [adventure_before, adventure_after, str(r.get("legacy_unlocks"))], adventure_after >= adventure_before and (adventure_after > adventure_before) == (r["new_content"]["heroes"].size() + r["new_content"]["scenarios"].size() > 0))
	var screen = _game_over_screen()
	_check("game over screen shows the unlock (as before)", screen and (screen.get_node("%UnlockMsg").visible == (adventure_after > adventure_before)), screen.get_node("%UnlockMsg").text if screen else "")
	# GameOver twice
	var md5 = _md5("user://progress.json")
	var r2 = P.finish_battle("victory")
	gameData.end_game("game over")
	yield(_wait(1.0), "completed")
	_check("game over handled twice: nothing applied again", _md5("user://progress.json") == md5 and r2 == r)
	# TRY AGAIN: a new battle; load the old save file in it and win: already applied
	gameData.restart_game(screen)
	yield(_wait_started(), "completed")
	_check("try again: a new battle id", P.session and P.session.battle_id != battle)
	gameData.load_gamedata(saved)
	yield(_wait(3.0), "completed")
	_check("old save loaded: its battle id", P.session.battle_id == battle)
	md5 = _md5("user://progress.json")
	gameData.victory()
	yield(_wait_game_over(), "completed")
	_check("same save won again: not applied twice", _md5("user://progress.json") == md5 and P.get_last_battle_result().get("reason", "") == "already applied", P.get_last_battle_result())
	# restart, defeat: cumulative records kept
	gameData.restart_game(_game_over_screen())
	yield(_wait_started(), "completed")
	var won_before = int(_stats()["stats"]["cumulative"]["games_won"])
	var events_before = int(_stats()["stats"]["cumulative"]["event_cards_played"])
	_a = P.session.add("event_cards_played", 1, 1)
	gameData.defeat()
	yield(_wait_game_over(), "completed")
	var d = _stats()
	_check("defeat: games lost +1, games won unchanged, records added", int(d["stats"]["cumulative"]["games_lost"]) >= 1 and int(d["stats"]["cumulative"]["games_won"]) == won_before and int(d["stats"]["cumulative"]["event_cards_played"]) == events_before + 1)
	# debug mode during a battle: not applied
	gameData.restart_game(_game_over_screen())
	yield(_wait_started(), "completed")
	_check("debug test: a new battle started", P.session != null and P.session.context == "normal")
	cfc._debug = true
	P._add("event_cards_played", 1, 1)
	cfc._debug = false
	md5 = _md5("user://progress.json")
	gameData.victory()
	yield(_wait_game_over(), "completed")
	_check("debug used during the battle: not applied", _md5("user://progress.json") == md5 and P.get_last_battle_result().get("reason", "").find("debug") >= 0, P.get_last_battle_result().get("reason"))
	# main menu in the middle of a battle: not applied
	gameData.restart_game(_game_over_screen())
	yield(_wait_started(), "completed")
	var left = P.session.battle_id
	md5 = _md5("user://progress.json")
	cfc.quit_game()
	get_tree().change_scene(CFConst.PATH_CUSTOM + "MainMenu.tscn")
	yield(_wait(3.0), "completed")
	_check("battle left for the main menu: not applied (session closed)", P.session == null and _md5("user://progress.json") == md5 and !_stats()["battles"]["applied"].has(left))


# ------------------------------------------------------------ team selection (existing menu)

func _menu():
	var P = cfc.progression
	get_tree().change_scene(CFConst.PATH_CUSTOM + "lobby/TeamSelection.tscn")
	yield(_wait(5.0), "completed")
	var scene = get_tree().current_scene
	var heroes_title = scene.get_node("%HeroesTitle").text
	var villain_title = scene.get_node("%ScenarioHeader").text
	var unlocked_with_decks = 0
	for h in P.get_unlocked_hero_ids():
		if cfc.idx_hero_to_deck_ids.has(h):
			unlocked_with_decks += 1
	var heroes_left = cfc.idx_hero_to_deck_ids.size() - unlocked_with_decks
	var scenarios = ScenarioDeckData.get_unlocked_scenarios()
	_log("team selection: '%s' / '%s'; unlocked heroes %s scenarios %s" % [heroes_title, villain_title, str(P.get_unlocked_hero_ids()), str(scenarios)])
	_check("team selection: heroes left to unlock from the progress data (%d)" % heroes_left, heroes_title.find("(%d left" % heroes_left) >= 0, heroes_title)
	_check("team selection: villains from the progress data (%d unlocked)" % scenarios.size(), villain_title.find("(%d left" % (ScenarioDeckData.all_scenarios.size() - scenarios.size())) >= 0, villain_title)
	_check("team selection: Spider-Man and Rhino available", cfc.get_unlocked_heroes().has("01001a") and ("01097a" in scenarios or "01097" in scenarios))
	# developer: every hero / villain for the session, nothing saved
	var md5 = _md5("user://progress.json")
	P.dev_set_allow_all("heroes", true)
	P.dev_set_allow_all("scenarios", true)
	get_tree().change_scene(CFConst.PATH_CUSTOM + "lobby/TeamSelection.tscn")
	yield(_wait(5.0), "completed")
	scene = get_tree().current_scene
	_log("team selection (allow all): '%s' / '%s'" % [scene.get_node("%HeroesTitle").text, scene.get_node("%ScenarioHeader").text])
	_check("allow all: every hero and villain in the menu", scene.get_node("%HeroesTitle").text.find("all unlocked") >= 0 and scene.get_node("%ScenarioHeader").text.find("all unlocked") >= 0)
	P.dev_set_allow_all("heroes", false)
	P.dev_set_allow_all("scenarios", false)
	get_tree().change_scene(CFConst.PATH_CUSTOM + "lobby/TeamSelection.tscn")
	yield(_wait(5.0), "completed")
	scene = get_tree().current_scene
	_check("allow all off: the menu back to the real unlocks, progress.json unchanged", scene.get_node("%HeroesTitle").text == heroes_title and _md5("user://progress.json") == md5)
	# an existing deck: loaded, ownership status available
	var deck_id = cfc.idx_hero_to_deck_ids.get("01001a", [null])[0]
	var st = P.get_deck_ownership_status(deck_id)
	_check("existing Spider-Man deck: loaded (%s), usable in battle, %d cards" % [str(deck_id), st.get("cards", 0)], st.get("found", false) and st["battle_usable"] and st["cards"] > 30, st)
