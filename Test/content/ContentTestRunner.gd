extends Node
#
# Entry scene of the content tests (Test/content/run_content_tests.sh).
# Runs only in an isolated test profile: the runner script writes
# user://wc_content_test_profile.txt there; without it (a real player
# profile) nothing is done and the game quits.
#
const MARKER := "user://wc_content_test_profile.txt"

func _ready():
	if OS.get_environment("WC_CONTENT_TEST") != "1" or !File.new().file_exists(MARKER):
		printerr("[content-test] refused: not an isolated test profile (run Test/content/run_content_tests.sh)")
		get_tree().quit(2)
		return
	var res = OS.get_environment("WC_TEST_RESOLUTION")
	if !res:
		res = "1920x1080"
	var parts = res.split("x")
	OS.window_fullscreen = false
	OS.window_size = Vector2(int(parts[0]), int(parts[1]))
	OS.center_window()
	#the UI 4-2-6 modes: settings / developer / game menu tests, screenshots
	var script = "res://Test/content/ContentTests.gd"
	var mode = OS.get_environment("WC_CONTENT_TEST_MODE")
	if mode in ["settings", "settings_restart", "ingame", "deck_return"]:
		script = "res://Test/content/MenuTests.gd"
	elif mode.begins_with("shots"):
		script = "res://Test/content/UIShots.gd"
	var tests = load(script).new()
	tests.name = "ContentTests"
	get_tree().root.call_deferred("add_child", tests)
	get_tree().call_deferred("change_scene", "res://src/wc/MainMenu.tscn")
