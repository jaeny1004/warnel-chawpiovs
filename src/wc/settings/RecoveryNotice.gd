#
# RecoveryNotice (UI 4-2-6, docs/SETTINGS_SYSTEM.md 6): what happened when
# progress.json couldn't be read (ProgressionManager.get_recovery_status()).
# Opened by the main menu when a notice is pending, and from Settings > Data
# at any time.
#
# Never deletes anything (the broken copies and the backup stay), never
# acknowledges by itself: only the "I understand" button calls
# acknowledge_recovery_notice(). Close keeps the notice pending (shown again
# at the next start).
#
extends "res://src/wc/content/InfoPopup.gd"

const ContentUI = preload("res://src/wc/content/ContentUI.gd")

# status -> the explanation (English: the translation key)
const MESSAGES := {
	"none": "Your progress was read normally: no recovery was needed.",
	"recovered_from_backup": "progress.json could not be read. Your progress was restored from its backup copy (progress.json.bak). The last changes made before the problem may be missing.",
	"rebuilt_from_settings": "progress.json and its backup could not be read. Your progress was rebuilt from the old unlocks kept in settings.json. Unlocks, play records and challenges recorded after the update to the new progress file may be lost.",
	"started_empty": "progress.json and its backup could not be read, and nothing could be rebuilt: your progress started again with the initial content.",
	"corrupt_unpreserved": "progress.json could not be read and could not be put aside. To protect it, nothing is saved during this session (read only). Close the game and check the user folder.",
}
const TITLES := {
	"none": "No recovery",
	"recovered_from_backup": "Restored from backup",
	"rebuilt_from_settings": "Restored from the old settings",
	"started_empty": "Progress started again",
	"corrupt_unpreserved": "Read only",
}

var status := {}
var acknowledge_button: Button = null
var result_label: Label = null

static func t(text: String) -> String:
	return TranslationServer.translate(text)

# the notice of the current progress (or of a status given by a test)
func setup_notice(recovery_status = null):
	setup(Vector2(1200, 700))
	name = "RecoveryNotice"
	if recovery_status == null:
		recovery_status = cfc.progression.get_recovery_status() if cfc.progression else {"status": "none"}
	status = recovery_status
	var key = str(status.get("status", "none"))
	title_label.text = t("Progress recovery") + ": " + t(TITLES.get(key, key))
	var message = t(MESSAGES[key]) if MESSAGES.has(key) \
			else t("An unexpected problem happened while reading progress.json (%s).") % key
	var message_label = ContentUI.label(message, 22, null, true)
	message_label.name = "MessageLabel"
	body.add_child(message_label)
	if key != "none":
		if status.get("possible_data_loss", false):
			body.add_child(ContentUI.label(t("Some progress may have been lost."), 22, ContentUI.COLOR_WARN, true))
		if is_read_only():
			body.add_child(ContentUI.label(t("Read only: progress is not saved during this session."), 22, ContentUI.COLOR_ERROR, true))
		var kept = status.get("corrupt_files", [])
		if kept:
			body.add_child(ContentUI.label(t("The unreadable files were kept in the user folder (%d file(s)): nothing was deleted.") % kept.size(), 20, ContentUI.COLOR_MUTED, true))
		var at = int(status.get("at", 0))
		if at:
			var d = OS.get_datetime_from_unix_time(at)
			body.add_child(ContentUI.label(t("When: %04d-%02d-%02d %02d:%02d (UTC)") % [d["year"], d["month"], d["day"], d["hour"], d["minute"]], 18, ContentUI.COLOR_MUTED))
		if status.get("pending_notice", false):
			acknowledge_button = add_footer_button(t("I understand"), self, "acknowledge")
			acknowledge_button.name = "AcknowledgeButton"
		else:
			body.add_child(ContentUI.label(t("This notice was already read."), 18, ContentUI.COLOR_MUTED))
	result_label = ContentUI.label("", 20, ContentUI.COLOR_WARN, true)
	result_label.name = "ResultLabel"
	body.add_child(result_label)

func is_read_only() -> bool:
	if status.get("status", "") == "corrupt_unpreserved":
		return true
	return cfc.progression != null and cfc.progression.store != null and cfc.progression.store.read_only

# the notice is marked as read (progress.json, recovery.pending_notice)
func acknowledge():
	var ok = cfc.progression != null and cfc.progression.acknowledge_recovery_notice()
	if ok:
		close()
	else:
		result_label.text = t("The notice could not be marked as read (read only): it will be shown again.")
