#
# ProgressionManager: the progression system (unlocks, collection, play
# records, challenges). One node, child of cfc: cfc.progression
#
# - the game calls it at a few confirmed points (start / end of a battle,
#   card played, damage applied, threat removed, game saved / loaded); it
#   never changes the game
# - the menus ask it (is_hero_unlocked, get_challenge_progress...)
# - the progress data: ProgressionStore (user://progress.json)
# - the challenges: UnlockDefinitions + ChallengeEvaluator + RewardResolver
#
# See docs/PROGRESSION_SYSTEM.md
#
extends Node

const Store = preload("res://src/wc/progression/ProgressionStore.gd")
const GS = preload("res://src/wc/progression/GameplayStats.gd")
const Evaluator = preload("res://src/wc/progression/ChallengeEvaluator.gd")
const Definitions = preload("res://src/wc/progression/UnlockDefinitions.gd")
const Resolver = preload("res://src/wc/progression/RewardResolver.gd")

const PROGRESS_PATH := "user://progress.json"
const DEFINITIONS_PATH := "res://data/progression/unlock_conditions.json"
const TEST_DEFINITIONS_PATH := "res://data/progression/test/unlock_conditions_test.json"

# contexts whose records reach the real progress
const REAL_CONTEXTS := ["normal"]
# contexts recorded in the sandbox (memory) only
const SANDBOX_CONTEXTS := ["autotest", "developer"]

var store = null
var sandbox = null
var definitions = null
var evaluator = Evaluator.new()
var resolver = Resolver.new()
var session = null
var last_battle_result := {}
var setup_report := {}
var _settings_path := ""
var _pending_save := false
var _catalog = null
var _dev_allow := {"heroes": false, "scenarios": false, "cards": false}
var _next_context := ""
# a save was loaded before the battle started: begin_battle keeps it
var _restored_before_start := false

# the game's data as the validation / queries need it
class Catalog:
	var ready := false
	var heroes := {}
	var packs := {}
	func build() -> bool:
		if ready:
			return true
		if !cfc.all_loaded or !cfc.card_definitions:
			return false
		for id in cfc.card_definitions:
			var c = cfc.card_definitions[id]
			if c.get("type_code", "") == "hero":
				heroes[id] = true
			var pack = c.get("pack_code", "")
			if pack:
				packs[pack] = packs.get(pack, 0) + 1
		if !ScenarioDeckData.all_scenarios:
			ScenarioDeckData._load_card_scenarios()
		ready = true
		return true
	func has_hero(id: String) -> bool:
		return heroes.has(id)
	func has_scenario(id: String) -> bool:
		return id in ScenarioDeckData.all_scenarios or (id + "a") in ScenarioDeckData.all_scenarios
	func has_card(id: String) -> bool:
		return cfc.card_definitions.has(id)
	func has_pack(id: String) -> bool:
		return packs.has(id)

func _ready() -> void:
	setup()

# progress_path "": in memory (parallel test workers share user://)
func setup(progress_path: String = PROGRESS_PATH, settings_path: String = CFConst.SETTINGS_FILENAME,
		definitions_path: String = DEFINITIONS_PATH) -> void:
	_settings_path = settings_path
	_catalog = Catalog.new()
	if progress_path == PROGRESS_PATH and cfc.is_test_worker():
		progress_path = ""
	store = Store.new(progress_path)
	store.load_data()
	if store.last_error:
		_log_error(store.last_error)
	setup_report = {"progress": progress_path, "load_status": store.load_status, "migration": "not needed"}
	_migrate_if_needed()
	_record_recovery()
	definitions = Definitions.new()
	var _ok = definitions.load_file(definitions_path)
	_apply_initial_content(store)
	_flush()
	for e in definitions.errors:
		_log_error(e)
	print("[progression] ready: " + str(setup_report))

func _log_error(msg: String) -> void:
	push_warning("[progression] " + msg)
	cfc.LOG("[progression] " + msg, true)

# ------------------------------------------------------------------ migration

func _migrate_if_needed() -> void:
	if store.read_only:
		setup_report["migration"] = "skipped (newer schema, read only)"
		return
	if store.data["migration"].get("from_settings", {}).get("done", false):
		setup_report["migration"] = "done before"
		return
	var legacy = Store.read_legacy_settings(_settings_path)
	var has_legacy = false
	for key in Store.LEGACY_KEYS:
		if legacy.has(key):
			has_legacy = true
	var backup_path = Store.settings_backup_path(_settings_path) if has_legacy and store.path else ""
	if backup_path:
		#the original first: a copy of settings.json, kept (never overwritten)
		var dir = Directory.new()
		if !dir.file_exists(backup_path) and dir.copy(_settings_path, backup_path) != OK:
			_log_error("settings backup failed: migration postponed, the legacy data is used in memory")
			store.data = Store.migrate_legacy(store.data.duplicate(true), legacy, backup_path)
			store.data["migration"]["from_settings"]["done"] = false
			setup_report["migration"] = "in memory only (backup failed)"
			return
	var next = Store.migrate_legacy(store.data.duplicate(true), legacy, backup_path)
	if store.save(next):
		#checked from the disk: every legacy unlock is in the new file
		var check = Store.read_json(store.path) if store.path else next
		var missing = []
		for hero_id in Store._as_list(legacy.get("unlocked_heroes", [])):
			if !check["unlocked"]["heroes"].has(hero_id):
				missing.append(hero_id)
		for scenario_id in Store._as_list(legacy.get("unlocked_villains", [])):
			if !check["unlocked"]["scenarios"].has(scenario_id):
				missing.append(scenario_id)
		setup_report["migration"] = "migrated %s" % str(next["migration"]["from_settings"]["imported"]) \
				if !missing else "migrated, missing after check: " + str(missing)
		if missing:
			_log_error("migration check: missing " + str(missing))
	else:
		#nothing lost: the legacy unlocks are used in memory, saved later
		store.data = next
		_pending_save = true
		setup_report["migration"] = "in memory, save failed: " + store.last_error
		_log_error("migration save failed: " + store.last_error)

# an unreadable progress file was found at load: what could be recovered is
# written in the progress data ("recovery") and in the log, never silently.
# The broken files are kept (ProgressionStore: *.corrupt.<time>.json)
func _record_recovery() -> void:
	if !store.recovery:
		return
	var r = store.recovery.duplicate(true)
	r["at"] = OS.get_unix_time()
	r["pending_notice"] = true
	match r["status"]:
		"recovered_from_backup":
			r["message"] = "progress.json was unreadable: restored from progress.json.bak (the last save may be missing)"
		"unrecoverable":
			var imported = store.data["migration"].get("from_settings", {}).get("imported", {})
			var count = 0
			for k in imported:
				count += int(imported[k])
			if count:
				r["status"] = "rebuilt_from_settings"
				r["source"] = _settings_path
				r["message"] = "progress.json and its backup were unreadable: rebuilt from the legacy unlocks of settings.json. Everything recorded after the first migration may be lost (unlocks, play records, completed challenges, the list of finished battles)"
			else:
				r["status"] = "started_empty"
				r["message"] = "progress.json and its backup were unreadable and there was nothing to rebuild from: the progress starts again (initial content only)"
		"corrupt_unpreserved":
			r["message"] = "progress.json was unreadable and could not be copied aside: nothing is saved this session"
	var previous = store.data.get("recovery", {})
	r["history"] = previous.get("history", []) if typeof(previous) == TYPE_DICTIONARY else []
	if typeof(previous) == TYPE_DICTIONARY and previous.get("status", ""):
		r["history"].append({"status": previous["status"], "at": previous.get("at", 0)})
	store.data["recovery"] = r
	setup_report["recovery"] = r["status"]
	_log_error("RECOVERY " + r["status"] + ": " + r["message"] + " | broken files kept: " + str(r.get("corrupt_files", [])))
	if !store.read_only:
		_pending_save = true

# for a future menu notice: {"status": "none"} when nothing happened;
# otherwise status, message, possible_data_loss, corrupt_files, at,
# pending_notice (true until acknowledge_recovery_notice)
func get_recovery_status() -> Dictionary:
	var r = store.data.get("recovery", {})
	if typeof(r) != TYPE_DICTIONARY or !r.get("status", ""):
		return {"status": "none", "pending_notice": false}
	return r.duplicate(true)

func acknowledge_recovery_notice() -> bool:
	var r = store.data.get("recovery", {})
	if typeof(r) != TYPE_DICTIONARY or !r.get("pending_notice", false):
		return false
	r["pending_notice"] = false
	_pending_save = true
	return _flush()

# initial content: given once each (additive: a later change of the list
# never takes anything back)
func _apply_initial_content(target) -> bool:
	if target.read_only:
		return false
	var changed = false
	var applied = target.data["initial_content_applied"]
	var kinds = {"heroes": "hero", "scenarios": "scenario", "cards": "card", "card_packs": "card_pack"}
	for kind in kinds:
		for id in definitions.initial_content[kind]:
			if id in applied[kind]:
				continue
			var _new = Resolver.grant(target.data, kinds[kind], id, "initial")
			applied[kind].append(id)
			changed = true
	if changed and target == store:
		_pending_save = true
	return changed

func _flush() -> bool:
	if !_pending_save:
		return true
	if store.save(store.data):
		_pending_save = false
		return true
	_log_error("save failed: " + store.last_error)
	return false

# validation needs the cards (loaded in a thread): done at the first query
func _ensure_validated() -> bool:
	if definitions.validated:
		return true
	if !_catalog.build():
		return false
	definitions.validate(_catalog, evaluator)
	for e in definitions.all_errors():
		_log_error(e)
	return true

# ------------------------------------------------------------------- contexts

func detect_context() -> String:
	if _next_context:
		return _next_context
	if gameData.is_multiplayer_game:
		return "network"
	if gameData.testSuite or gameData.run_auto_tests or cfc.is_test_worker():
		return "autotest"
	if sandbox:
		return "developer"
	return "normal"

func _target_store(s):
	if s.tainted:
		return null
	if s.context in REAL_CONTEXTS:
		return store
	if s.context in SANDBOX_CONTEXTS:
		if !sandbox:
			sandbox = _new_sandbox(false)
		return sandbox
	return null

# ---------------------------------------------------------- battle lifecycle

func begin_battle() -> void:
	if _restored_before_start and session:
		_restored_before_start = false
		return
	_restored_before_start = false
	var s = GS.new()
	var id = "b%d_%d_%d" % [OS.get_unix_time(), OS.get_ticks_usec(), get_instance_id()]
	s.begin(id, detect_context(), _battle_info())
	_next_context = ""
	if cfc._debug:
		s.tainted = "debug"
	elif dev_allow_all_active():
		s.tainted = "developer_allow_all"
	session = s
	last_battle_result = {}

func _battle_info() -> Dictionary:
	var heroes = []
	var me = cfc.get_network_unique_id()
	for slot in gameData.team:
		var hero_data = gameData.team[slot]["hero_data"]
		var owner = hero_data.owner
		var player_id = owner.network_id if owner else me
		heroes.append({"slot": int(slot), "hero_id": hero_data.get_hero_id(),
				"player_id": player_id, "local": player_id == me})
	var scenario = gameData.scenario
	return {"scenario_id": scenario.scheme_card_id if scenario else "",
			"expert": scenario.is_expert_mode if scenario else false, "heroes": heroes}

# saved inside a save file / round save (GameData.save_gamedata_to_file)
func save_state() -> Dictionary:
	if !session:
		return {}
	return {"version": 1, "session": session.to_json()}

# after a save file / round save was loaded (load, rollback, restart): the
# battle and its records come back to that point
func on_game_loaded(json_data: Dictionary) -> void:
	var saved = json_data.get("progression", {})
	var context = session.context if session else detect_context()
	var tainted = session.tainted if session else ""
	var s = GS.new()
	s.begin("", context, _battle_info())
	if typeof(saved) == TYPE_DICTIONARY and saved.get("session", {}).get("battle_id", ""):
		s.restore(saved["session"])
	else:
		#a save from before the progression system: the same file always
		#gives the same battle (applied once), its records start here
		s.battle_id = "save_%d" % JSON.print(json_data).hash()
		s.origin = "loaded_legacy_save"
	if tainted and !s.tainted:
		s.tainted = tainted
	session = s
	last_battle_result = {}
	_restored_before_start = !gameData.is_game_started()

# the game was left (main menu, restart, try again): a battle not finished is
# not applied (see the doc: the policy for abandoned battles is not decided)
func on_game_closed() -> void:
	if session and !session.result:
		print("[progression] battle %s left unfinished: not applied" % session.battle_id)
	session = null
	_restored_before_start = false

func is_recording() -> bool:
	return session != null and !session.result

# ---- records (called right after the game applied the rule)

func record_card_played(card) -> void:
	if !is_recording() or !is_instance_valid(card):
		return
	var metric = GS.PLAYED_TYPE_METRIC.get(card.get_property("type_code", ""), "")
	if !metric:
		return
	var slot = card.get_controller_hero_id()
	if !slot:
		slot = card.get_owner_hero_id()
	_add(metric, 1, slot)

# amount: the damage really added to the card
func record_damage(attacker, target, amount: int, tags: Array) -> void:
	if !is_recording() or amount <= 0 or !is_instance_valid(attacker) or !is_instance_valid(target):
		return
	var slot = attacker.get_controller_hero_id()
	if !slot or target.get_controller_hero_id():
		return
	if !(target.get_property("type_code", "") in ["villain", "minion"]):
		return
	_add("damage_dealt", amount, slot)
	if "attack" in tags:
		_add("max_attack_damage", amount, slot)

# amount: the threat really removed from the scheme
func record_threat_removed(source, amount: int) -> void:
	if !is_recording() or amount <= 0 or !is_instance_valid(source):
		return
	var slot = source.get_controller_hero_id()
	if slot:
		_add("threat_removed", amount, slot)

func _add(metric: String, amount: int, slot: int) -> void:
	if cfc._debug and !session.tainted:
		session.tainted = "debug"
	var _ok = session.add(metric, amount, slot)

# the end of the battle (GameData.end_game): the battle is added to the
# progress once; returns what it gave (for the game over screen)
func finish_battle(game_over: String) -> Dictionary:
	if !session:
		return last_battle_result
	if session.result:
		return last_battle_result
	var result = {"victory": "victory", "defeat": "defeat"}.get(game_over, "")
	if !result:
		return {}
	if cfc._debug and !session.tainted:
		session.tainted = "debug"
	session.set_result(result)
	last_battle_result = _apply_session(session)
	cfc.LOG("[progression] battle end: " + str(last_battle_result))
	return last_battle_result

func _empty_content() -> Dictionary:
	return {"heroes": [], "scenarios": [], "cards": [], "card_packs": []}

func _apply_session(s) -> Dictionary:
	var out = {"applied": false, "battle_id": s.battle_id, "context": s.context,
			"result": s.result, "new_content": _empty_content(), "completed_challenges": [],
			"legacy_unlocks": {"heroes": [], "scenario": ""}}
	var target = _target_store(s)
	if !target:
		out["reason"] = "not recorded: " + (s.tainted if s.tainted else s.context)
		return out
	if target.data["battles"]["applied"].has(s.battle_id):
		out["reason"] = "already applied"
		return out
	var next = target.data.duplicate(true)
	_add_session_stats(next, s)
	var _validated = _ensure_validated()
	if definitions.unlock_mode == "legacy_adventure":
		if s.result == "victory" and cfc.is_adventure_mode():
			out["legacy_unlocks"] = _legacy_victory_unlocks(next, s)
			out["new_content"]["heroes"] += out["legacy_unlocks"]["heroes"]
			if out["legacy_unlocks"]["scenario"]:
				out["new_content"]["scenarios"].append(out["legacy_unlocks"]["scenario"])
	else:
		_evaluate_challenges(next, s, out)
	#kept for good (a few dozen bytes each): an old save file finished again
	#is never added twice
	next["battles"]["applied"][s.battle_id] = {"at": OS.get_unix_time(), "result": s.result, "context": s.context}
	next["battles"]["order"].append(s.battle_id)
	if !target.save(next):
		_log_error("battle not saved (nothing given): " + target.last_error)
		out["reason"] = "save failed: " + target.last_error
		out["new_content"] = _empty_content()
		out["completed_challenges"] = []
		out["legacy_unlocks"] = {"heroes": [], "scenario": ""}
		return out
	out["applied"] = true
	return out

func _evaluate_challenges(next: Dictionary, s, out: Dictionary) -> void:
	if !definitions.validated:
		return
	var ctx = {"data": next, "session": s}
	for id in definitions.enabled_ids():
		if next["challenges"]["completed"].has(id):
			continue
		var c = definitions.get_challenge(id)
		if !evaluator.evaluate(c["condition"], ctx)["met"]:
			continue
		var given = resolver.complete(next, c, s.battle_id if s else "")
		if !given:
			continue
		out["completed_challenges"].append(given)
		var kinds = {"hero": "heroes", "scenario": "scenarios", "card": "cards", "card_pack": "card_packs"}
		for item in given["granted"]:
			out["new_content"][kinds[item["type"]]].append(item["id"])

func _add_session_stats(d: Dictionary, s) -> void:
	var cumulative = d["stats"]["cumulative"]
	for m in GS.COLLECTED_METRICS:
		var v = int(s.counters.get(m, 0))
		if GS.COLLECTED_METRICS[m] == "max":
			cumulative[m] = max(int(cumulative.get(m, 0)), v)
		else:
			cumulative[m] = int(cumulative.get(m, 0)) + v
	var won = 1 if s.result == "victory" else 0
	var lost = 1 if s.result == "defeat" else 0
	#each local hero of the team: one game / win / loss each, its own
	#records (a hero twice in a team: counted once, records added up); the
	#player's total above counts the game once
	var per_hero_id = {}
	for h in s.heroes:
		if !h.get("local", false):
			continue
		var hc = s.per_hero.get(str(h["slot"]), {})
		if !per_hero_id.has(h["hero_id"]):
			per_hero_id[h["hero_id"]] = GS.empty_counters()
		var acc = per_hero_id[h["hero_id"]]
		for m in GS.COLLECTED_METRICS:
			var v = int(hc.get(m, 0))
			if GS.COLLECTED_METRICS[m] == "max" or m in ["games_completed", "games_won", "games_lost"]:
				acc[m] = max(acc[m], v)
			else:
				acc[m] += v
	for hero_id in per_hero_id:
		var rec = Store._record(d["stats"]["heroes"], hero_id)
		rec["games"] = int(rec["games"]) + 1
		rec["wins"] = int(rec["wins"]) + won
		rec["losses"] = int(rec["losses"]) + lost
		var acc = per_hero_id[hero_id]
		for m in GS.COLLECTED_METRICS:
			var old = int(rec["counters"].get(m, 0))
			rec["counters"][m] = max(old, acc[m]) if GS.COLLECTED_METRICS[m] == "max" else old + acc[m]
	for pair in [["scenarios", s.scenario_id], ["difficulties", s.difficulty]]:
		if !pair[1]:
			continue
		var rec = Store._record(d["stats"][pair[0]], pair[1])
		rec.erase("counters")
		rec["games"] = int(rec["games"]) + 1
		rec["wins"] = int(rec["wins"]) + won
		rec["losses"] = int(rec["losses"]) + lost

# ------------------------------------------- legacy Adventure Mode (compat)
# The unlock rules of the former GameOver.victory(), unchanged: the first
# hero's first victory unlocks a random hero (two when few heroes are left
# to win with); otherwise a villain's first defeat unlocks the next villain.

func _usable_unlocked_heroes(d: Dictionary) -> Array:
	var result = []
	for hero_id in d["unlocked"]["heroes"]:
		if cfc.idx_hero_to_deck_ids.has(hero_id):
			result.append(hero_id)
	return result

func _legacy_heroes_who_can_unlock(d: Dictionary) -> Array:
	var result = []
	var used = d["legacy_adventure"]["heroes_used_for_unlocks"]
	for hero_id in _usable_unlocked_heroes(d):
		if !used.get(hero_id, false):
			result.append(hero_id)
	return result

func _legacy_random_hero(d: Dictionary) -> String:
	var candidates = cfc.idx_hero_to_deck_ids.keys().duplicate()
	for hero_id in d["unlocked"]["heroes"]:
		candidates.erase(hero_id)
	if !candidates:
		return ""
	var hero_id = candidates[randi() % candidates.size()]
	var _new = Resolver.grant(d, "hero", hero_id, "legacy_adventure")
	return hero_id

func _corrected_scenarios(ids) -> Array:
	var result = []
	for key in ids:
		key = ScenarioDeckData._get_corrected_scheme_card_id(key)
		if key and !(key in result):
			result.append(key)
	return result

func _legacy_next_scenario(d: Dictionary) -> String:
	if !ScenarioDeckData.all_scenarios:
		ScenarioDeckData._load_card_scenarios()
	var candidates = ScenarioDeckData.all_scenarios.duplicate()
	for scenario_id in _corrected_scenarios(d["unlocked"]["scenarios"].keys()):
		candidates.erase(scenario_id)
	if !candidates:
		return ""
	var _new = Resolver.grant(d, "scenario", candidates[0], "legacy_adventure")
	return candidates[0]

func _legacy_victory_unlocks(d: Dictionary, s) -> Dictionary:
	var out = {"heroes": [], "scenario": ""}
	var hero_id = s.heroes[0]["hero_id"] if s.heroes else ""
	var used_heroes = d["legacy_adventure"]["heroes_used_for_unlocks"]
	var can_unlock = _legacy_heroes_who_can_unlock(d)
	if hero_id and (!used_heroes.get(hero_id, false) or !can_unlock):
		var unlocked = _legacy_random_hero(d)
		if unlocked:
			out["heroes"].append(unlocked)
			if can_unlock.size() <= 1:
				unlocked = _legacy_random_hero(d)
				if unlocked:
					out["heroes"].append(unlocked)
		if out["heroes"]:
			used_heroes[hero_id] = true
	if !out["heroes"] and s.scenario_id:
		var used_villains = d["legacy_adventure"]["villains_used_for_unlocks"]
		var used_ids = []
		for key in used_villains:
			if used_villains[key]:
				used_ids.append(key)
		used_ids = _corrected_scenarios(used_ids)
		var gridlock = true
		for scenario_id in _corrected_scenarios(d["unlocked"]["scenarios"].keys()):
			if !(scenario_id in used_ids):
				gridlock = false
		if !(s.scenario_id in used_ids) or gridlock:
			out["scenario"] = _legacy_next_scenario(d)
			if out["scenario"]:
				used_villains[s.scenario_id] = true
	return out

# the legacy "nothing unlocked yet" cases (cfc.get_unlocked_heroes /
# ScenarioDeckData.get_unlocked_scenarios): saved at once
func legacy_unlock_random_hero_now() -> String:
	if store.read_only:
		return ""
	var hero_id = _legacy_random_hero(store.data)
	if hero_id:
		_pending_save = true
		var _ok = _flush()
	return hero_id

func legacy_unlock_next_scenario_now() -> String:
	if store.read_only:
		return ""
	var scenario_id = _legacy_next_scenario(store.data)
	if scenario_id:
		_pending_save = true
		var _ok = _flush()
	return scenario_id

func legacy_villains_used_for_unlocks() -> Array:
	var result = []
	var used = store.data["legacy_adventure"]["villains_used_for_unlocks"]
	for key in used:
		if used[key]:
			result.append(key)
	return result

# ----------------------------------------------------------------- queries
# (the real progress; the developer "allow all" is in the is_*_usable ones)

func get_unlock_mode() -> String:
	return definitions.unlock_mode

func is_hero_unlocked(hero_id: String) -> bool:
	return store.data["unlocked"]["heroes"].has(hero_id)

func is_scenario_unlocked(scenario_id: String) -> bool:
	return scenario_id in get_unlocked_scenario_ids()

func get_unlocked_hero_ids() -> Array:
	return store.data["unlocked"]["heroes"].keys()

# as recorded (legacy ids may lack the "a" of the scheme card)
func get_unlocked_scenario_ids_raw() -> Array:
	return store.data["unlocked"]["scenarios"].keys()

func get_unlocked_scenario_ids() -> Array:
	return _corrected_scenarios(get_unlocked_scenario_ids_raw())

func is_hero_usable(hero_id: String) -> bool:
	return _dev_allow["heroes"] or is_hero_unlocked(hero_id)

func is_scenario_usable(scenario_id: String) -> bool:
	return _dev_allow["scenarios"] or is_scenario_unlocked(scenario_id)

func is_pack_owned(pack_code: String) -> bool:
	return store.data["owned"]["card_packs"].has(pack_code)

# owned: the card itself, its pack, or a reprint of it (same card, other
# code: duplicate_of_code / duplicated_by)
func get_card_ownership(card_id: String) -> Dictionary:
	var owned_cards = store.data["owned"]["cards"]
	if owned_cards.has(card_id):
		return {"owned": true, "via": "card"}
	var card = cfc.card_definitions.get(card_id, {})
	if card.get("pack_code", "") and is_pack_owned(card["pack_code"]):
		return {"owned": true, "via": "pack:" + card["pack_code"]}
	var same = []
	if card.get("duplicate_of_code", ""):
		same.append(card["duplicate_of_code"])
	if typeof(card.get("duplicated_by")) == TYPE_ARRAY:
		same += card["duplicated_by"]
	for other_id in same:
		var other = cfc.card_definitions.get(other_id, {})
		if owned_cards.has(other_id) or (other.get("pack_code", "") and is_pack_owned(other["pack_code"])):
			return {"owned": true, "via": "reprint:" + other_id}
	return {"owned": false, "via": ""}

func is_card_owned(card_id: String) -> bool:
	return get_card_ownership(card_id)["owned"]

# the card can be used in a real battle (the ownership rule is not enforced
# yet: every card, as before)
func can_use_card_in_battle(card_id: String) -> bool:
	return !definitions.ownership_enforced or _dev_allow["cards"] or is_card_owned(card_id)

# ownership and deck rules are two separate results
func get_deck_ownership_status(deck_id) -> Dictionary:
	var deck = cfc.deck_definitions.get(deck_id, {})
	if !deck:
		return {"deck_id": deck_id, "found": false}
	var hero_id = cfc.get_deck_hero_id(deck)
	var missing = []
	var total = 0
	var slots = deck.get("slots", {})
	for card_id in slots:
		total += int(slots[card_id])
		if !is_card_owned(card_id):
			missing.append(card_id)
	var cards_ok = missing.empty() or !definitions.ownership_enforced or _dev_allow["cards"]
	return {
		"deck_id": deck_id, "found": true, "hero_id": hero_id,
		"hero_unlocked": is_hero_unlocked(hero_id),
		"cards": total, "missing_cards": missing, "all_owned": missing.empty(),
		"ownership_enforced": definitions.ownership_enforced,
		"battle_usable": cards_ok and (is_hero_usable(hero_id) or !cfc.is_adventure_mode()),
		#deck building rules: not checked here (a separate validation, later)
		"rules": {"checked": false, "errors": []},
	}

func get_challenge_ids(include_disabled: bool = false) -> Array:
	var _v = _ensure_validated()
	return definitions.order.duplicate() if include_disabled else definitions.enabled_ids()

# progress of the cumulative part (the battle parts are only known at the
# end of a battle: "current" 0)
func get_challenge_progress(challenge_id: String) -> Dictionary:
	var _v = _ensure_validated()
	var c = definitions.get_challenge(challenge_id)
	if !c:
		return {"id": challenge_id, "defined": false}
	var completed = store.data["challenges"]["completed"].get(challenge_id, {})
	var progress = evaluator.evaluate(c["condition"], {"data": store.data, "session": null}) \
			if typeof(c.get("condition")) == TYPE_DICTIONARY and c["enabled"] else {}
	return {
		"id": challenge_id, "defined": true, "enabled": c["enabled"], "errors": c["errors"],
		"title_key": c.get("title_key", ""), "description_key": c.get("description_key", ""),
		"completed": !completed.empty(), "completed_at": completed.get("at", 0),
		"needs_battle": c.get("needs_battle", true),
		"progress": progress, "rewards": c.get("rewards", []),
	}

func get_challenge_rewards(challenge_id: String) -> Array:
	return definitions.get_challenge(challenge_id).get("rewards", [])

# the challenges that give this content (type: hero / scenario / card / card_pack)
func get_challenges_for_content(type: String, content_id: String) -> Array:
	var _v = _ensure_validated()
	var result = []
	for id in definitions.order:
		for r in definitions.get_challenge(id).get("rewards", []):
			if typeof(r) == TYPE_DICTIONARY and r.get("type") == type and str(r.get("id")) == content_id:
				result.append(id)
	return result

# everything a menu needs about one content
func get_unlock_info(type: String, content_id: String) -> Dictionary:
	var unlocked = false
	match type:
		"hero":
			unlocked = is_hero_unlocked(content_id)
		"scenario":
			unlocked = is_scenario_unlocked(content_id)
		"card":
			unlocked = is_card_owned(content_id)
		"card_pack":
			unlocked = is_pack_owned(content_id)
	var challenges = []
	for id in get_challenges_for_content(type, content_id):
		challenges.append(get_challenge_progress(id))
	return {"type": type, "id": content_id, "unlocked": unlocked,
			"initial": content_id in definitions.initial_content.get(
					{"hero": "heroes", "scenario": "scenarios", "card": "cards", "card_pack": "card_packs"}.get(type, ""), []),
			"has_condition": !challenges.empty(), "challenges": challenges}

func get_newly_unlocked_content() -> Dictionary:
	return last_battle_result.get("new_content", _empty_content())

func get_last_battle_result() -> Dictionary:
	return last_battle_result

func get_stat(metric: String, key: String = "", hero: String = "") -> int:
	return Evaluator.cumulative_value(store.data, metric, key, hero)

func get_session_info() -> Dictionary:
	return session.describe() if session else {}

# ------------------------------------------------------- developer tools
# Only in a debug build run from the editor binary (or with the environment
# variable WC_PROGRESSION_DEV=1 in a debug build). Nothing here writes the
# real progress: "allow all" lives in memory, the rest uses the sandbox.

# WC_PROGRESSION_DEV=0 hides them in the editor too (to see the player's menus)
func dev_is_available() -> bool:
	var env = OS.get_environment("WC_PROGRESSION_DEV")
	if env == "0":
		return false
	return OS.is_debug_build() and (OS.has_feature("editor") or env == "1")

func dev_set_allow_all(kind: String, allowed: bool) -> bool:
	if !dev_is_available() or !_dev_allow.has(kind):
		return false
	_dev_allow[kind] = allowed
	#a battle played with content the player doesn't have is never recorded
	if allowed and session and !session.tainted:
		session.tainted = "developer_allow_all"
	return true

func dev_get_allow_all() -> Dictionary:
	return _dev_allow.duplicate()

# true while any "allow all" toggle is on (menus show it, battles are not recorded)
func dev_allow_all_active() -> bool:
	for kind in _dev_allow:
		if _dev_allow[kind]:
			return true
	return false

func _new_sandbox(copy_real: bool):
	var s = Store.new("")
	s.load_data()
	if copy_real:
		s.data = store.data.duplicate(true)
	else:
		var _changed = _apply_initial_content(s)
	return s

# the developer battles / force completions go to a progress in memory
func dev_use_sandbox(enabled: bool, copy_real: bool = false) -> bool:
	if !dev_is_available():
		return false
	sandbox = _new_sandbox(copy_real) if enabled else null
	return true

func dev_reset_sandbox() -> bool:
	if !dev_is_available() or !sandbox:
		return false
	sandbox = _new_sandbox(false)
	return true

func dev_get_progress(which: String = "sandbox") -> Dictionary:
	if !dev_is_available():
		return {}
	var s = sandbox if which == "sandbox" else store
	return s.data.duplicate(true) if s else {}

# the next battle runs in this context ("developer", "deck_test"...)
func dev_set_next_context(context: String) -> bool:
	if !dev_is_available():
		return false
	_next_context = context
	return true

# other definitions (the test file): in memory, until called with ""
func dev_load_definitions(path: String = "") -> Dictionary:
	if !dev_is_available():
		return {}
	definitions = Definitions.new()
	var _ok = definitions.load_file(path if path else DEFINITIONS_PATH)
	var _v = _ensure_validated()
	return {"mode": definitions.unlock_mode, "enabled": definitions.enabled_ids(),
			"errors": definitions.all_errors()}

# completes a challenge in the sandbox, its condition not checked
func dev_force_complete(challenge_id: String) -> Dictionary:
	if !dev_is_available() or !sandbox:
		return {}
	var _v = _ensure_validated()
	var c = definitions.get_challenge(challenge_id)
	if !c or !c["enabled"]:
		return {"error": "unknown or disabled challenge"}
	var next = sandbox.data.duplicate(true)
	var given = resolver.complete(next, c, "dev_force")
	if given and sandbox.save(next):
		return given
	return {"error": "already completed" if !given else sandbox.last_error}

# the cumulative only challenges, checked now in the sandbox
func dev_evaluate_sandbox() -> Array:
	if !dev_is_available() or !sandbox:
		return []
	var _v = _ensure_validated()
	var next = sandbox.data.duplicate(true)
	var out = {"completed_challenges": []}
	var ids = []
	for id in definitions.enabled_ids():
		if !definitions.get_challenge(id).get("needs_battle", true):
			ids.append(id)
	for id in definitions.order:
		if !(id in ids):
			continue
		if next["challenges"]["completed"].has(id):
			continue
		var c = definitions.get_challenge(id)
		if evaluator.evaluate(c["condition"], {"data": next, "session": null})["met"]:
			out["completed_challenges"].append(resolver.complete(next, c, "dev_evaluate"))
	var _ok = sandbox.save(next)
	return out["completed_challenges"]
