#
# ContinueGame: the "CONTINUE" entry of the main menu (UI 4-2-2).
#
# Planned (docs/MENU_SYSTEM.md, "이어하기"): one battle in progress per single
# player profile, saved automatically at safe points, resumed from the main
# menu after quitting or a crash. NOT IMPLEMENTED YET: there is no reliable
# automatic save, so CONTINUE is never offered.
#
# The existing files are NOT continue saves and are never read here:
# user://Saves/*.json (manual saves), the round saves (rollback) and
# user://Saves/_restart.json.
#
# Connection points when the autosave exists:
# - is_supported(): true once the autosave is written by the game
# - has_continue(): a valid autosave of an unfinished single player battle
# - get_info(): what the menu shows before resuming
# - start(): load it and go to the board (GameData.load_gamedata path)
# - MainMenu: the "Continue" button (hidden while has_continue() is false),
#   and "New Game" asks for a confirmation when a battle is in progress
#
extends Reference

const SUPPORTED := false

static func is_supported() -> bool:
	return SUPPORTED

static func has_continue() -> bool:
	if !is_supported():
		return false
	return false

# {"heroes": [hero ids], "villain": scheme id, "round": int, "phase": step
#  name, "saved_at": unix time}; {} when there is nothing to continue
static func get_info() -> Dictionary:
	if !has_continue():
		return {}
	return {}

# resumes the battle; false when there is nothing to continue (nothing done)
static func start() -> bool:
	if !has_continue():
		return false
	return false
