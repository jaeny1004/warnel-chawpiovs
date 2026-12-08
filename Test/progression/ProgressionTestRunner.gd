extends Node
#
# Entry scene of the progression tests (Test/progression/run_progression_tests.sh).
# Runs only in an isolated test profile: the runner script writes
# user://wc_progression_test_profile.txt there; without it (a real player
# profile) nothing is done and the game quits.
#
const MARKER := "user://wc_progression_test_profile.txt"

func _ready():
	if OS.get_environment("WC_PROGRESSION_TEST") != "1" or !File.new().file_exists(MARKER):
		printerr("[progression-test] refused: not an isolated test profile (run Test/progression/run_progression_tests.sh)")
		get_tree().quit(2)
		return
	var res = OS.get_environment("WC_TEST_RESOLUTION")
	if !res:
		res = "1600x900"
	var parts = res.split("x")
	OS.window_fullscreen = false
	OS.window_size = Vector2(int(parts[0]), int(parts[1]))
	OS.center_window()
	var tests = load("res://Test/progression/ProgressionTests.gd").new()
	tests.name = "ProgressionTests"
	get_tree().root.call_deferred("add_child", tests)
	get_tree().call_deferred("change_scene", "res://src/wc/MainMenu.tscn")
