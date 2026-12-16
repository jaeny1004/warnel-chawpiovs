#
# ContinueStore: the files of the single "continue" save (UI 5-1, docs/ui5/
# 06_SAVE_CONTINUE_IMPLEMENTATION.md). File access only: the envelope is built
# and checked by ContinueSnapshot, the game is loaded by ContinueGame.
#
# user://Saves/continue/ (apart from the manual saves, the round saves of
# Saves/current_game and Saves/_restart.json, which are never touched here):
#   latest.json      the last good checkpoint (the one game offered)
#   latest.json.bak  the checkpoint before it, of the SAME game only
#   latest.json.tmp  the save being written (never read as a game)
#   latest.json.old  latest.json during the swap (read only when latest.json
#                    is missing: a save stopped between its two renames)
#   ledger.json (+.bak, .tmp)  the current game id and the closed ones
#                    (finished, or replaced by a new game): a closed game is
#                    never offered again, from any file
#
# save(): write .tmp, read it back and compare, then swap:
#   latest.json -> .old, .tmp -> latest.json (each a rename to a name that
#   doesn't exist: one MoveFile on Windows), .old back if the second rename
#   fails. Then .old becomes the .bak (same game), is kept aside (unreadable
#   or newer version: <file>.corrupt.<time>.json / .unsupported.<time>.json)
#   or removed (an other game: replaced). The ledger is written last.
#   Not a transaction on power loss: Godot's File doesn't flush to the disk
#   (no fsync), see the doc. Every step leaves a readable good file.
# find(): latest.json (or its .old, see above) if valid and not closed, else the .bak if it is the
#   game of the ledger (never a .bak of an other / closed game), else nothing.
#   Nothing is changed or removed when reading.
#
extends Reference

const Snapshot = preload("res://src/wc/save/ContinueSnapshot.gd")

const DEFAULT_DIR := "user://Saves/continue/"
const MAIN_NAME := "latest.json"
const LEDGER_NAME := "ledger.json"
const LEDGER_VERSION := 1
const LEDGER_KEEP := 100

var dir_path := DEFAULT_DIR
var last_error := ""
# tests only: the next save fails there: "write_tmp", "verify",
# "move_main" (latest.json -> .old), "place" (.tmp -> latest.json),
# "ledger"; "skip_reference_check" for validation without the card database
var simulate_failure := ""
# tests only: called with the name of each step of save() ("tmp_written",
# "main_moved", "placed"), e.g. to stop the process there (a crash)
var step_hook: FuncRef = null
var check_references := true
var _busy := false

func _init(path := DEFAULT_DIR) -> void:
	dir_path = path if path.ends_with("/") else path + "/"

func main_path() -> String:
	return dir_path + MAIN_NAME

func bak_path() -> String:
	return main_path() + ".bak"

func tmp_path() -> String:
	return main_path() + ".tmp"

func old_path() -> String:
	return main_path() + ".old"

func ledger_path() -> String:
	return dir_path + LEDGER_NAME

# ------------------------------------------------------------------ reading

# the text of a file (null: missing / unreadable)
static func _read_text(path: String):
	var f = File.new()
	if !f.file_exists(path) or f.open(path, File.READ) != OK:
		return null
	var text = f.get_as_text()
	f.close()
	return text

# {"exists", "status": "ok" | "missing" | "unreadable" | validation error
#  code, "envelope", "error"}
func read_envelope(path: String) -> Dictionary:
	var result = {"exists": false, "status": "missing", "envelope": {}, "error": ""}
	var f = File.new()
	if !f.file_exists(path):
		return result
	result["exists"] = true
	var text = _read_text(path)
	if text == null:
		result["status"] = "unreadable"
		return result
	var parsed = JSON.parse(text)
	if parsed.error != OK:
		result["status"] = "unreadable"
		result["error"] = "JSON line " + str(parsed.error_line)
		return result
	var check = Snapshot.validate(parsed.result, check_references)
	if typeof(parsed.result) == TYPE_DICTIONARY:
		result["envelope"] = parsed.result
	result["status"] = "ok" if check["ok"] else check["error"]
	result["error"] = check["detail"]
	return result

func read_ledger() -> Dictionary:
	for path in [ledger_path(), ledger_path() + ".bak"]:
		var text = _read_text(path)
		if text == null:
			continue
		var parsed = JSON.parse(text)
		if parsed.error == OK and _ledger_valid(parsed.result):
			return parsed.result
	return _empty_ledger()

static func _empty_ledger() -> Dictionary:
	return {"schema_version": LEDGER_VERSION, "current_game_id": "", "closed": []}

static func _ledger_valid(d) -> bool:
	return typeof(d) == TYPE_DICTIONARY and typeof(d.get("current_game_id", null)) == TYPE_STRING \
			and typeof(d.get("closed", null)) == TYPE_ARRAY

static func closed_ids(ledger: Dictionary) -> Array:
	var ids = []
	for entry in ledger.get("closed", []):
		if typeof(entry) == TYPE_DICTIONARY:
			ids.append(str(entry.get("game_id", "")))
	return ids

# the game to continue. {"status", "source": "main" | "backup" | "",
# "envelope", "main_status", "backup_status", "error"}
# status: "ok", "recovered_backup" (latest.json unreadable or missing, the
# .bak of the same game is used), "none" (nothing; also only a .tmp, or the
# files of a closed game), "corrupt" (unreadable, no usable backup),
# "unsupported_version", "unknown_reference" (cards of this save missing)
# finished_battle_ids: the battles the progress already applied (a game
# that ended is never offered, even if its files remain)
func find(finished_battle_ids := {}) -> Dictionary:
	var ledger = read_ledger()
	var closed = closed_ids(ledger)
	var main = read_envelope(main_path())
	var source = "main"
	if !main["exists"]:
		#a save stopped between its two renames: latest.json moved to .old,
		#the new file not placed yet. The .old is the last good checkpoint
		var old = read_envelope(old_path())
		if old["status"] == "ok":
			main = old
			source = "interrupted_save"
	var bak = read_envelope(bak_path())
	var out = {"status": "none", "source": "", "envelope": {}, "main_status": main["status"],
			"backup_status": bak["status"], "error": ""}
	if main["status"] == "ok":
		if _usable(main["envelope"], closed, finished_battle_ids):
			out["status"] = "ok"
			out["source"] = source
			out["envelope"] = main["envelope"]
		return out
	if main["exists"] and main["status"] in ["unsupported_version", "unknown_reference"]:
		var id = str(main["envelope"].get("game_id", ""))
		if !(id in closed):
			#kept as it is, never replaced silently: the player is told why
			out["status"] = main["status"]
			out["error"] = main["error"]
		return out
	#latest.json missing or unreadable: the backup of the current game only
	if bak["status"] == "ok" and ledger.get("current_game_id", "") \
			and str(bak["envelope"].get("game_id", "")) == ledger["current_game_id"] \
			and _usable(bak["envelope"], closed, finished_battle_ids):
		out["status"] = "recovered_backup"
		out["source"] = "backup"
		out["envelope"] = bak["envelope"]
		return out
	if main["exists"] and ledger.get("current_game_id", "") and !(ledger["current_game_id"] in closed):
		#a broken save of a game still in progress (not a leftover)
		out["status"] = "corrupt"
		out["error"] = main["error"] if main["error"] else main["status"]
	return out

static func _usable(envelope: Dictionary, closed: Array, finished_battle_ids: Dictionary) -> bool:
	if str(envelope.get("game_id", "")) in closed:
		return false
	var battle_id = str(envelope.get("battle_id", ""))
	if battle_id and finished_battle_ids.has(battle_id):
		return false
	return true

# ------------------------------------------------------------------ writing

# writes the checkpoint of a game. {"ok", "error", "replaced_game_id"}.
# A failed save leaves the files as they were: the previous good game stays
# the one offered
func save(envelope: Dictionary) -> Dictionary:
	var out = {"ok": false, "error": "", "replaced_game_id": ""}
	if _busy:
		#(one save at a time: GDScript runs one call at a time, a second save
		#can only come from the same call chain)
		out["error"] = "a save is already running"
		return out
	_busy = true
	out = _save(envelope, out)
	_busy = false
	last_error = out["error"]
	return out

func _save(envelope: Dictionary, out: Dictionary) -> Dictionary:
	var check = Snapshot.validate(envelope, check_references)
	if !check["ok"]:
		out["error"] = "invalid snapshot: " + check["error"] + " " + check["detail"]
		return out
	var game_id = str(envelope["game_id"])
	var d = Directory.new()
	d.make_dir_recursive(dir_path)
	var ledger = read_ledger()
	if game_id in closed_ids(ledger):
		out["error"] = "game " + game_id + " is closed"
		return out
	# 1. the new file, written and read back
	var text = JSON.print(envelope, "\t")
	var f = File.new()
	if _fail_here("write_tmp") or f.open(tmp_path(), File.WRITE) != OK:
		out["error"] = "can't write " + tmp_path()
		return out
	f.store_string(text)
	f.close()
	_step("tmp_written")
	var back = _read_text(tmp_path())
	var back_check = read_envelope(tmp_path())
	if _fail_here("verify") or back != text or back_check["status"] != "ok" \
			or str(back_check["envelope"].get("game_id", "")) != game_id:
		d.remove(tmp_path())
		out["error"] = "verification of " + tmp_path() + " failed"
		return out
	# 2. what latest.json holds now
	var main = read_envelope(main_path())
	var main_game = str(main["envelope"].get("game_id", "")) if main["status"] == "ok" else ""
	# 3. the swap (a leftover .old of an interrupted swap is removed first:
	#    latest.json is the good file whenever it reads)
	if d.file_exists(old_path()):
		if main["status"] == "ok" or main["exists"]:
			d.remove(old_path())
		else:
			#latest.json missing: the .old is the last placed file
			d.rename(old_path(), main_path())
			main = read_envelope(main_path())
			main_game = str(main["envelope"].get("game_id", "")) if main["status"] == "ok" else ""
	var had_main = d.file_exists(main_path())
	if had_main:
		if _fail_here("move_main") or d.rename(main_path(), old_path()) != OK:
			d.remove(tmp_path())
			out["error"] = "can't move " + main_path() + " (previous file kept)"
			return out
		_step("main_moved")
	if _fail_here("place") or d.rename(tmp_path(), main_path()) != OK:
		if had_main:
			d.rename(old_path(), main_path())
		d.remove(tmp_path())
		out["error"] = "can't replace " + main_path() + " (previous file kept)"
		return out
	_step("placed")
	# 4. the previous file
	var replaced = ""
	if had_main:
		if main["status"] == "ok" and main_game == game_id:
			#the previous checkpoint of this game: the backup
			d.remove(bak_path())
			if d.rename(old_path(), bak_path()) != OK:
				d.remove(old_path())
		elif main["status"] == "ok":
			#an other game: replaced by this one
			replaced = main_game
			d.remove(old_path())
		elif main["status"] in ["unsupported_version", "unknown_reference"]:
			#a save this game can't read (newer version, missing cards): kept
			_keep_aside(old_path(), "unsupported")
		else:
			_keep_aside(old_path(), "corrupt")
	# a backup of an other game is never a recovery candidate of this one
	var bak = read_envelope(bak_path())
	if d.file_exists(bak_path()) and (bak["status"] != "ok" or str(bak["envelope"].get("game_id", "")) != game_id):
		if bak["status"] == "ok":
			if !replaced:
				replaced = str(bak["envelope"].get("game_id", ""))
			d.remove(bak_path())
		else:
			_keep_aside(bak_path(), "corrupt")
	# 5. the ledger: this game is the current one, the previous one closed
	var previous = str(ledger.get("current_game_id", ""))
	if previous != game_id or replaced:
		var closing = []
		if previous and previous != game_id:
			closing.append(previous)
		if replaced and !(replaced in closing) and replaced != game_id:
			closing.append(replaced)
		ledger["current_game_id"] = game_id
		for id in closing:
			_close_in(ledger, id, "replaced")
		if !_write_ledger(ledger):
			#latest.json is this game (it reads first): the ledger is written
			#again at the next checkpoint
			out["error"] = "ledger not written: " + last_error
	out["ok"] = true
	out["replaced_game_id"] = replaced
	return out

# the game is over (victory / defeat): never offered again. The ledger
# first (the files can't come back once it is written), then its files
func close_game(game_id: String, reason := "finished") -> bool:
	if !game_id:
		return false
	var ledger = read_ledger()
	_close_in(ledger, game_id, reason)
	if ledger.get("current_game_id", "") == game_id:
		ledger["current_game_id"] = ""
	var ledger_ok = _write_ledger(ledger)
	var d = Directory.new()
	for path in [main_path(), bak_path(), tmp_path(), old_path()]:
		var file = read_envelope(path)
		if file["exists"] and str(file["envelope"].get("game_id", "")) == game_id:
			d.remove(path)
	return ledger_ok

func is_closed(game_id: String) -> bool:
	return game_id in closed_ids(read_ledger())

static func _close_in(ledger: Dictionary, game_id: String, reason: String) -> void:
	if !game_id or game_id in closed_ids(ledger):
		return
	ledger["closed"].append({"game_id": game_id, "reason": reason, "at": OS.get_unix_time()})
	while ledger["closed"].size() > LEDGER_KEEP:
		ledger["closed"].pop_front()

func _write_ledger(ledger: Dictionary) -> bool:
	ledger["schema_version"] = LEDGER_VERSION
	var text = JSON.print(ledger, "\t")
	var path = ledger_path()
	var f = File.new()
	if _fail_here("ledger") or f.open(path + ".tmp", File.WRITE) != OK:
		last_error = "can't write " + path + ".tmp"
		return false
	f.store_string(text)
	f.close()
	if _read_text(path + ".tmp") != text:
		last_error = "verification of " + path + ".tmp failed"
		return false
	var d = Directory.new()
	if d.file_exists(path):
		d.remove(path + ".bak")
		if d.rename(path, path + ".bak") != OK:
			last_error = "can't back up " + path
			return false
	if d.rename(path + ".tmp", path) != OK:
		d.rename(path + ".bak", path)
		last_error = "can't replace " + path
		return false
	return true

# an unreadable / newer file is never removed: renamed next to it
func _keep_aside(path: String, kind: String) -> String:
	var d = Directory.new()
	var target = main_path() + "." + kind + "." + str(OS.get_unix_time()) + ".json"
	var n = 1
	while d.file_exists(target):
		target = main_path() + "." + kind + "." + str(OS.get_unix_time()) + "_" + str(n) + ".json"
		n += 1
	if d.rename(path, target) != OK:
		return ""
	return target

func _step(step: String) -> void:
	if step_hook and step_hook.is_valid():
		step_hook.call_func(step)

func _fail_here(step: String) -> bool:
	if simulate_failure == step:
		simulate_failure = ""
		return true
	return false
