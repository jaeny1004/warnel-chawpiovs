#
# DeveloperMenu: the developer entry of the main menu (UI 4-2-2).
#
# Shown only where cfc.progression.dev_is_available() says so (a debug build
# run from the editor, or WC_PROGRESSION_DEV=1 in a debug build): never in a
# release build. The permission check is the progression manager's, not
# repeated here.
#
# - temporary "allow all" (heroes / villains / cards): in memory for this
#   session, never written to progress.json; a battle played with it is not
#   recorded (ProgressionManager.begin_battle)
# - the test suite (the former main menu TESTS button)
# - information: progress mode, user folder, recovery status (read only)
#
# Developer tool: English only, not translated.
#
extends Control

signal run_tests_requested
signal allow_all_changed

const KINDS := {"AllowHeroes": "heroes", "AllowScenarios": "scenarios", "AllowCards": "cards"}

var _disabled_nodes := {}
var _disabled_container = null

func _ready():
	visible = false
	for node_name in KINDS:
		get_node("%" + node_name).connect("toggled", self, "_on_allow_toggled", [KINDS[node_name]])
	get_node("%RunTests").connect("pressed", self, "_on_run_tests")
	get_node("%Close").connect("pressed", self, "close_me")
	for node_name in KINDS.keys() + ["RunTests", "Close"]:
		var button = get_node("%" + node_name)
		button.connect("mouse_entered", button, "grab_focus")

func is_available() -> bool:
	return cfc.progression != null and cfc.progression.dev_is_available()

func show_me(container_to_disable = null):
	if !is_available():
		return
	if container_to_disable:
		_disabled_nodes = cfc.disable_focus_mode(container_to_disable)
		_disabled_container = container_to_disable
	refresh()
	visible = true
	get_node("%AllowHeroes").grab_focus()

func close_me():
	visible = false
	if _disabled_nodes:
		cfc.enable_focus_mode(_disabled_nodes)
		_disabled_nodes = {}
	if _disabled_container:
		cfc.default_button_focus(_disabled_container)

func _input(event):
	if visible and gamepadHandler.is_ui_cancel_pressed(event):
		get_tree().set_input_as_handled()
		close_me()

func refresh():
	var P = cfc.progression
	var allow = P.dev_get_allow_all()
	for node_name in KINDS:
		get_node("%" + node_name).set_pressed_no_signal(allow.get(KINDS[node_name], false))
	var status = get_node("%AllowStatus")
	if P.dev_allow_all_active():
		var on = []
		for node_name in KINDS:
			if allow.get(KINDS[node_name], false):
				on.append({"heroes": "heroes", "scenarios": "villains", "cards": "cards"}[KINDS[node_name]])
		status.text = "TEMPORARY UNLOCK ON: all " + PoolStringArray(on).join(", ") \
				+ ". Not saved, battles are not recorded."
		status.add_color_override("font_color", Color("#FFD54D"))
	else:
		status.text = "Temporary unlock off: the real unlocks of progress.json."
		status.add_color_override("font_color", Color("#FFF4D9"))
	var recovery = P.get_recovery_status()
	var lines = [
		"Unlock mode: %s, card ownership enforced: %s" % [P.get_unlock_mode(), str(P.definitions.ownership_enforced)],
		"Unlocked: %d heroes, %d villains" % [P.get_unlocked_hero_ids().size(), P.get_unlocked_scenario_ids().size()],
		"Progress file: %s (%s)" % [P.PROGRESS_PATH, str(P.setup_report.get("load_status", ""))],
		"Recovery: %s%s" % [recovery.get("status", "none"), " (notice pending)" if recovery.get("pending_notice", false) else ""],
		"User folder: " + ProjectSettings.globalize_path("user://"),
	]
	get_node("%InfoLabel").text = PoolStringArray(lines).join("\n")

func _on_allow_toggled(pressed: bool, kind: String):
	var _ok = cfc.progression.dev_set_allow_all(kind, pressed)
	refresh()
	emit_signal("allow_all_changed")

func _on_run_tests():
	close_me()
	emit_signal("run_tests_requested")
