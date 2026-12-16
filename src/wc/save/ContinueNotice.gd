#
# ContinueNotice: the few messages of the continue save (UI 5-2): the backup
# used, a save that can't be continued, the confirmations (new game replaces
# the battle in progress, leaving the game since the last checkpoint, a manual
# save while an effect is running). The InfoPopup panel of the game (title,
# text, footer buttons, Esc / Close = cancel): no new kind of window.
#
# Texts: translation keys (Lang/translation.*.csv) with their English text.
#
extends "res://src/wc/content/InfoPopup.gd"

const ContentUI = preload("res://src/wc/content/ContentUI.gd")
const UI44 = preload("res://src/wc/ui/UI44.gd")

const TEXTS := {
	"CONTINUE_TITLE": "Continue",
	"CONTINUE_RECOVERED_TEXT": "The last automatic save could not be read. The game continues from the automatic save made before it.",
	"CONTINUE_ERROR_TITLE": "Can't continue",
	"CONTINUE_ERR_CORRUPT": "The automatic save could not be read and no backup of it can be used. The file was kept (nothing was deleted).",
	"CONTINUE_ERR_VERSION": "The automatic save was made by a newer version of the game: this version can't use it. The file was kept as it is.",
	"CONTINUE_ERR_CARDS": "The automatic save uses cards or a scenario that this game doesn't have (a card set is missing or turned off). The file was kept as it is.",
	"CONTINUE_ERR_FAILED": "The game could not be continued.",
	"CONTINUE_NEW_GAME_TITLE": "New game",
	"CONTINUE_NEW_GAME_TEXT": "Starting a new game replaces the progress of the previous game. Do you want to continue?",
	"CONTINUE_NEW_GAME_OK": "Start new game",
	"CONTINUE_EXIT_TITLE": "Leave the game",
	"CONTINUE_EXIT_TEXT": "Progress made after the last automatic save is not saved. Do you want to leave?",
	"CONTINUE_EXIT_OK": "Leave",
	"CONTINUE_UNSAFE_SAVE_TITLE": "Save",
	"CONTINUE_UNSAFE_SAVE_TEXT": "An effect or a choice is still in progress. A save made now may not be restored exactly. Save anyway?",
	"CONTINUE_UNSAFE_SAVE_OK": "Save anyway",
	"CONTINUE_LOAD_INVALID": "This file is not a save game: it could not be loaded.",
	"CONTINUE_CANCEL": "Cancel",
	"CONTINUE_RESTART_TITLE": "Restart",
	"CONTINUE_RESTART_TEXT": "Restarting loses the progress of the current game, and the automatic save is replaced by the new game. Restart?",
	"CONTINUE_RESTART_TEXT_MP": "Restarting loses the progress of the current game. Restart?",
	"CONTINUE_RESTART_OK": "Restart",
	"CONTINUE_RESTART_FAILED": "The game could not be restarted (the start of this game is not available). The current game goes on.",
	"CONTINUE_LOAD_TITLE": "Load",
	"CONTINUE_LOAD_TEXT": "Loading this file loses the progress of the current game, and the automatic save is replaced by the loaded game. Load?",
	"CONTINUE_LOAD_TEXT_MP": "Loading this file loses the progress of the current game. Load?",
	"CONTINUE_LOAD_OK": "Load",
}

# the error text of a ContinueStore status
const STATUS_TEXTS := {
	"corrupt": "CONTINUE_ERR_CORRUPT",
	"unsupported_version": "CONTINUE_ERR_VERSION",
	"unknown_reference": "CONTINUE_ERR_CARDS",
}

var ok_button: Button = null

static func text(key: String) -> String:
	return UI44.t(key, TEXTS.get(key, key))

static func status_text(status: String) -> String:
	return text(STATUS_TEXTS.get(status, "CONTINUE_ERR_FAILED"))

# a message (Close only), or a confirmation when ok_key is given: ok calls
# target.method, Close / Esc does nothing
func setup_notice(title_key: String, text_key_or_text: String, ok_key := "", target: Object = null, method := ""):
	setup(Vector2(960, 300))
	name = "ContinueNotice"
	title_label.text = text(title_key)
	var message = text(text_key_or_text) if TEXTS.has(text_key_or_text) else text_key_or_text
	var label = ContentUI.label(message, 24, null, true)
	label.name = "MessageLabel"
	body.add_child(label)
	if ok_key:
		close_button.text = text("CONTINUE_CANCEL")
		ok_button = add_footer_button(text(ok_key), self, "_on_ok", [target, method])
		ok_button.name = "OkButton"
		#the safe choice first under the keyboard / gamepad
		footer.move_child(close_button, 0)

func _on_ok(target: Object, method: String):
	close()
	if target and is_instance_valid(target) and method:
		target.call(method)

# opens a notice over parent (a Control screen)
static func show_notice(parent: Node, title_key: String, text_key_or_text: String, ok_key := "",
		target: Object = null, method := "", container_to_disable = null):
	var notice = load("res://src/wc/save/ContinueNotice.gd").new()
	notice.setup_notice(title_key, text_key_or_text, ok_key, target, method)
	if parent is Control:
		parent.add_child(notice)
	else:
		#(the in-game menu is a Node2D: the full screen anchors need a layer
		#of their own, above the menu; it goes with the notice)
		var layer = CanvasLayer.new()
		layer.name = "ContinueNoticeLayer"
		layer.layer = 100
		parent.add_child(layer)
		layer.add_child(notice)
		notice.connect("closed", layer, "queue_free")
	notice.open(container_to_disable)
	return notice
