#
# ContinueGame: the "CONTINUE" entry of the main menu (UI 4-2-2, UI 5-2,
# docs/ui5/06_SAVE_CONTINUE_IMPLEMENTATION.md).
#
# One battle in progress per single player profile: the continue save
# written at the start of each round (save/ContinueAutosave.gd) in
# user://Saves/continue/ (save/ContinueStore.gd). CONTINUE loads it at once
# (no list, no slots); a new single player game replaces it only once its
# own first checkpoint is saved.
#
# The other files are NOT continue saves and are never read here:
# user://Saves/*.json (manual saves), the round saves (rollback) and
# user://Saves/_restart.json.
#
# - is_supported(): the continue save exists in this version
# - has_continue(): a game can be continued (its save, or the backup of the
#   same game when the save is damaged)
# - get_status(): the full answer of the store (also the problems: a damaged
#   save without backup, a save of a newer version, missing cards)
# - get_info(): what the menu shows before resuming
# - start(): load it and go to the board (GameData.load_gamedata path)
# - MainMenu: the "Continue" button (hidden while has_continue() is false),
#   TeamSelection: "Launch" asks for a confirmation when a battle is in
#   progress
#
extends Reference

const Store = preload("res://src/wc/save/ContinueStore.gd")

const SUPPORTED := true

static func is_supported() -> bool:
	return SUPPORTED

# the battles already added to the progress (a game that ended is never
# offered, even when its continue files could not be removed)
static func _finished_battles() -> Dictionary:
	if !cfc.progression or !cfc.progression.store:
		return {}
	var battles = cfc.progression.store.data.get("battles", {})
	if typeof(battles) != TYPE_DICTIONARY:
		return {}
	var applied = battles.get("applied", {})
	return applied if typeof(applied) == TYPE_DICTIONARY else {}

# see ContinueStore.find (status "ok", "recovered_backup", "none", "corrupt",
# "unsupported_version", "unknown_reference")
static func get_status(store = null) -> Dictionary:
	if !is_supported():
		return {"status": "none", "source": "", "envelope": {}}
	if !store:
		store = Store.new()
	return store.find(_finished_battles())

static func has_continue() -> bool:
	return get_status()["status"] in ["ok", "recovered_backup"]

# {"heroes": [hero ids], "villain": scheme id, "round": int, "phase": step
#  name, "saved_at": unix time, "recovered": bool}; {} when there is nothing
#  to continue
static func get_info() -> Dictionary:
	var found = get_status()
	if !(found["status"] in ["ok", "recovered_backup"]):
		return {}
	var envelope = found["envelope"]
	var summary = envelope.get("summary", {})
	return {
		"heroes": summary.get("heroes", []),
		"villain": summary.get("scheme_id", ""),
		"round": int(summary.get("round", 1)),
		"phase": summary.get("phase", ""),
		"difficulty": summary.get("difficulty", ""),
		"saved_at": int(envelope.get("saved_at", 0)),
		"game_id": envelope.get("game_id", ""),
		"recovered": found["status"] == "recovered_backup",
	}

# resumes the battle: the team and the scenario of the save, then the board
# (which loads the checkpoint instead of its new setup: Board.
# offer_to_load_last_game). {"ok", "status", "error"}; nothing is done when
# not ok
static func start(found = null) -> Dictionary:
	if found == null:
		found = get_status()
	if !(found.get("status", "") in ["ok", "recovered_backup"]):
		return {"ok": false, "status": found.get("status", "none"), "error": found.get("error", "")}
	var envelope = WCUtils.replace_real_to_int(found["envelope"])
	var state = envelope["state"]
	gameData.disconnect_from_network()
	gameData.init_1player()
	var team = {}
	var slot = 1
	for item in state["heroes"]:
		var saved_item = item.duplicate(true)
		saved_item["herodeckdata"]["owner"] = 1
		var hero_data = HeroDeckData.new()
		if !hero_data.loadstate_from_json(saved_item):
			return {"ok": false, "status": "unknown_reference", "error": "hero " + str(item)}
		team[slot] = hero_data
		slot += 1
	gameData.set_team_data(team)
	gameData.set_scenario_data(state["scenario"])
	gameData.pending_continue = envelope
	cfc.LOG("{continue} continue game " + str(envelope.get("game_id", "")) + " round " \
			+ str(state.get("round", "")) + " from " + str(found.get("source", "")))
	cfc.get_tree().change_scene(CFConst.PATH_CUSTOM + 'menus/GetReady.tscn')
	return {"ok": true, "status": found["status"], "error": ""}
