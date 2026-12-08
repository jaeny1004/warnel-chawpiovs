#
# ProgressionStore: the progress data on disk (user://progress.json), kept
# apart from the settings (user://settings.json).
#
# - save: written to <path>.tmp, read back and checked, the previous good
#   file copied to <path>.bak, then the .tmp replaces the file. A failed
#   save leaves the previous file (and the data in memory) as it was.
# - load: a file that can't be read is never overwritten: it is copied aside
#   (<path>.corrupt.<time>.json, checked) and the .bak is used; an unreadable
#   .bak is copied aside too. When nothing is readable the manager rebuilds
#   what it can and records the loss ("recovery"). A file that can't be copied
#   aside makes the store read only. A newer schema is used read only.
# - path "": a store in memory only (tests, developer sandbox).
#
extends Reference

const SCHEMA_VERSION := 1
# the copy of settings.json made before the migration (next to it):
# user://settings.pre_progress_v1.json
const SETTINGS_BACKUP_SUFFIX := ".pre_progress_v1.json"
# the legacy unlock keys of settings.json (Adventure Mode)
const LEGACY_KEYS := ["unlocked_heroes", "unlocked_villains", "hero_victories",
		"heroes_used_for_unlocks", "villain_defeats", "villains_used_for_unlocks"]

var path := ""
var data := {}
# "new", "loaded", "recovered_backup", "corrupt_no_backup", "newer_schema",
# "corrupt_unpreserved" (a broken file that could not be copied aside: read
# only, nothing written)
var load_status := ""
# what was unreadable at load and where the copies are (see load_data)
var recovery := {}
var read_only := false
var last_error := ""
var corrupt_copy := ""
# tests only: "write_tmp", "verify", "replace" make the next save fail there,
# "copy" the next copy of an unreadable file
var simulate_failure := ""

func _init(_path: String = "") -> void:
	path = _path

static func empty_data() -> Dictionary:
	var GS = load("res://src/wc/progression/GameplayStats.gd")
	return {
		"schema_version": SCHEMA_VERSION,
		"created_at": OS.get_unix_time(),
		"updated_at": OS.get_unix_time(),
		"profile": {"id": "local"},
		# content id -> {"source": ..., "at": unix time}
		"unlocked": {"heroes": {}, "scenarios": {}},
		# cards: card id -> {"source", "at", "count"}; packs: pack code -> {...}
		"owned": {"cards": {}, "card_packs": {}},
		"stats": {
			"cumulative": GS.empty_counters(),
			# hero id -> {"games", "wins", "losses", "counters": {...}}
			"heroes": {},
			# scenario (main scheme) id -> {"games", "wins", "losses"}
			"scenarios": {},
			"difficulties": {},
		},
		"challenges": {
			# id -> {"at", "battle_id"}
			"completed": {},
			# id -> {...} reserved for conditions that need a stored state
			"state": {},
		},
		# challenge id -> [rewards actually given]
		"rewards_granted": {},
		# every battle ever added (never trimmed): id -> {"at", "result", "context"}
		"battles": {"applied": {}, "order": []},
		# the state of the legacy Adventure Mode unlocks (compatibility mode)
		"legacy_adventure": {"heroes_used_for_unlocks": {}, "villains_used_for_unlocks": {}},
		"initial_content_applied": {"heroes": [], "scenarios": [], "cards": [], "card_packs": []},
		"migration": {},
		# the last recovery from an unreadable file (see ProgressionManager.get_recovery_status)
		"recovery": {},
	}

# the sections of an older / partial file are completed, nothing is removed
static func upgrade(d: Dictionary) -> Dictionary:
	var base = empty_data()
	for key in base:
		if !d.has(key) or typeof(d[key]) != typeof(base[key]):
			d[key] = base[key]
		elif typeof(base[key]) == TYPE_DICTIONARY:
			for sub in base[key]:
				if !d[key].has(sub) or typeof(d[key][sub]) != typeof(base[key][sub]):
					d[key][sub] = base[key][sub]
	for m in base["stats"]["cumulative"]:
		if !d["stats"]["cumulative"].has(m):
			d["stats"]["cumulative"][m] = 0
	d["schema_version"] = int(d["schema_version"])
	return d

# a parsed file is usable: a dictionary with the main sections
static func is_valid(d) -> bool:
	if typeof(d) != TYPE_DICTIONARY:
		return false
	if !d.has("schema_version") or !(typeof(d["schema_version"]) in [TYPE_INT, TYPE_REAL]):
		return false
	for key in ["unlocked", "owned", "stats"]:
		if !d.has(key) or typeof(d[key]) != TYPE_DICTIONARY:
			return false
	return true

static func read_json(file_path: String):
	var file = File.new()
	if !file.file_exists(file_path):
		return null
	if file.open(file_path, File.READ) != OK:
		return null
	var text = file.get_as_text()
	file.close()
	var parsed = JSON.parse(text)
	if parsed.error != OK:
		return null
	return parsed.result

func load_data() -> Dictionary:
	last_error = ""
	read_only = false
	recovery = {}
	if !path:
		load_status = "new"
		data = empty_data()
		return data
	var dir = Directory.new()
	var main_exists = dir.file_exists(path)
	var main_corrupt = false
	if main_exists:
		var d = read_json(path)
		if is_valid(d):
			if int(d["schema_version"]) > SCHEMA_VERSION:
				#a newer game wrote it: used as it is, never written over
				read_only = true
				load_status = "newer_schema"
				data = upgrade(d)
				return data
			load_status = "loaded"
			data = upgrade(d)
			return data
		main_corrupt = true
		corrupt_copy = _keep_copy(path)
		if !corrupt_copy:
			return _unpreserved(path)
		last_error = "progress file unreadable, kept as " + corrupt_copy
	var bak_path = path + ".bak"
	var backup = read_json(bak_path)
	if is_valid(backup) and int(backup["schema_version"]) <= SCHEMA_VERSION:
		load_status = "recovered_backup"
		data = upgrade(backup)
		recovery = {
			"status": "recovered_from_backup",
			#the backup is the file before the last save: that save is lost
			"possible_data_loss": true,
			"corrupt_files": [corrupt_copy] if corrupt_copy else [],
			"missing_file": !main_exists,
		}
		#the broken file is kept as a copy: removed so that the save below
		#doesn't copy it over the good backup
		if main_corrupt:
			dir.remove(path)
		var _ok = save(data)
		return data
	var corrupt_files = [corrupt_copy] if corrupt_copy else []
	if dir.file_exists(bak_path):
		var bak_copy = _keep_copy(bak_path)
		if !bak_copy:
			return _unpreserved(bak_path)
		corrupt_files.append(bak_copy)
		dir.remove(bak_path)
	if !corrupt_files:
		load_status = "new"
		data = empty_data()
		return data
	#nothing readable left: the copies are kept, the manager rebuilds what it
	#can (the legacy settings) and records the loss (never silent)
	if main_corrupt:
		dir.remove(path)
	load_status = "corrupt_no_backup"
	data = empty_data()
	recovery = {"status": "unrecoverable", "possible_data_loss": true, "corrupt_files": corrupt_files,
			"missing_file": !main_exists}
	return data

# a broken file that can't be copied aside: nothing is written this session
func _unpreserved(broken_path: String) -> Dictionary:
	read_only = true
	load_status = "corrupt_unpreserved"
	last_error = "unreadable file could not be copied aside: " + broken_path + " (nothing will be written)"
	data = empty_data()
	recovery = {"status": "corrupt_unpreserved", "possible_data_loss": true, "corrupt_files": [broken_path]}
	return data

# a copy of an unreadable file, next to it: <file>.corrupt.<time>.json
func _keep_copy(file_path: String) -> String:
	var dir = Directory.new()
	var copy_path = file_path + ".corrupt." + str(OS.get_unix_time()) + ".json"
	var n = 1
	while dir.file_exists(copy_path):
		copy_path = file_path + ".corrupt." + str(OS.get_unix_time()) + "_" + str(n) + ".json"
		n += 1
	if simulate_failure == "copy" or dir.copy(file_path, copy_path) != OK:
		simulate_failure = ""
		return ""
	var f = File.new()
	if f.get_md5(copy_path) != f.get_md5(file_path):
		return ""
	return copy_path

func save(new_data: Dictionary) -> bool:
	last_error = ""
	if read_only:
		last_error = "read only (newer schema)"
		return false
	new_data["updated_at"] = OS.get_unix_time()
	if !path:
		data = new_data
		return true
	var text = JSON.print(new_data, "\t")
	var tmp_path = path + ".tmp"
	var file = File.new()
	if simulate_failure == "write_tmp" or file.open(tmp_path, File.WRITE) != OK:
		simulate_failure = ""
		last_error = "can't write " + tmp_path
		return false
	file.store_string(text)
	file.close()
	var check = read_json(tmp_path)
	if simulate_failure == "verify" or !is_valid(check) \
			or JSON.print(check) != JSON.print(JSON.parse(text).result):
		simulate_failure = ""
		last_error = "verification of " + tmp_path + " failed"
		return false
	var dir = Directory.new()
	if dir.file_exists(path):
		if dir.copy(path, path + ".bak") != OK:
			last_error = "can't back up " + path
			return false
	if simulate_failure == "replace" or dir.rename(tmp_path, path) != OK:
		simulate_failure = ""
		last_error = "can't replace " + path + " (previous file kept)"
		return false
	data = new_data
	return true

# ------------------------------------------------------------- migration

# the legacy unlock data as written in settings.json (the file itself, not
# the settings merged with their defaults)
static func read_legacy_settings(settings_path: String) -> Dictionary:
	var d = read_json(settings_path)
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	var result = {}
	for key in LEGACY_KEYS + ["adventure_mode"]:
		if d.has(key):
			result[key] = d[key]
	return result

# legacy -> progress (in memory). Only what the settings recorded: the unlock
# lists, the victories; nothing is invented (no games played / defeats, no
# card ownership: there was none). Adventure Mode OFF unlocks nothing.
static func settings_backup_path(settings_path: String) -> String:
	return settings_path.get_basename() + SETTINGS_BACKUP_SUFFIX

static func migrate_legacy(d: Dictionary, legacy: Dictionary, backup_path: String = "") -> Dictionary:
	var now = OS.get_unix_time()
	var report = {"heroes": 0, "scenarios": 0, "hero_victories": 0, "villain_defeats": 0}
	for hero_id in _as_list(legacy.get("unlocked_heroes", [])):
		if !d["unlocked"]["heroes"].has(hero_id):
			d["unlocked"]["heroes"][hero_id] = {"source": "legacy_settings", "at": now}
			report["heroes"] += 1
	for scenario_id in _as_list(legacy.get("unlocked_villains", [])):
		if !d["unlocked"]["scenarios"].has(scenario_id):
			d["unlocked"]["scenarios"][scenario_id] = {"source": "legacy_settings", "at": now}
			report["scenarios"] += 1
	var wins_total = 0
	var hero_victories = legacy.get("hero_victories", {})
	if typeof(hero_victories) == TYPE_DICTIONARY:
		for hero_id in hero_victories:
			var n = int(hero_victories[hero_id])
			var rec = _record(d["stats"]["heroes"], hero_id)
			rec["wins"] += n
			rec["games"] += n
			wins_total += n
			report["hero_victories"] += n
	var villain_defeats = legacy.get("villain_defeats", {})
	if typeof(villain_defeats) == TYPE_DICTIONARY:
		for scenario_id in villain_defeats:
			var n = int(villain_defeats[scenario_id])
			var rec = _record(d["stats"]["scenarios"], scenario_id)
			rec["wins"] += n
			rec["games"] += n
			report["villain_defeats"] += n
	#each legacy victory was counted once (the team's first hero): a real
	#game won, its difficulty unknown
	d["stats"]["cumulative"]["games_won"] += wins_total
	d["stats"]["cumulative"]["games_completed"] += wins_total
	for key in ["heroes_used_for_unlocks", "villains_used_for_unlocks"]:
		var v = legacy.get(key, {})
		if typeof(v) == TYPE_DICTIONARY:
			for id in v:
				d["legacy_adventure"][key][id] = bool(v[id])
	d["migration"]["from_settings"] = {
		"done": true,
		"at": now,
		"backup": backup_path,
		"legacy_adventure_mode": legacy.get("adventure_mode", null),
		"imported": report,
		"legacy_values": legacy.duplicate(true),
	}
	return d

static func _as_list(v) -> Array:
	var result = []
	if typeof(v) == TYPE_ARRAY:
		for x in v:
			if typeof(x) == TYPE_STRING and x and !(x in result):
				result.append(x)
	return result

static func _record(section: Dictionary, id: String) -> Dictionary:
	if !section.has(id):
		section[id] = {"games": 0, "wins": 0, "losses": 0, "counters": {}}
	for k in ["games", "wins", "losses"]:
		if !section[id].has(k):
			section[id][k] = 0
	if !section[id].has("counters"):
		section[id]["counters"] = {}
	return section[id]
