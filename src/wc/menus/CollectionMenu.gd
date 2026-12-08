#
# CollectionMenu: entry point of the future collection screen (UI 4-2-5).
#
# Planned tabs: heroes, villains, cards, challenges (docs/MENU_SYSTEM.md).
# For now a developer preview that only checks the connection to the
# progression queries (cfc.progression): counts, nothing else. Players never
# reach it (the main menu button is developer only; without the developer
# permission this screen goes straight back to the main menu).
#
extends Panel

const MAIN_MENU := "res://src/wc/MainMenu.tscn"

func _ready():
	if !cfc.progression or !cfc.progression.dev_is_available():
		get_tree().call_deferred("change_scene", MAIN_MENU)
		return
	get_node("%Back").connect("pressed", self, "back")
	get_node("%Back").grab_focus()
	var P = cfc.progression
	var heroes_total = cfc.idx_hero_to_deck_ids.size()
	var heroes_unlocked = 0
	for hero_id in cfc.idx_hero_to_deck_ids:
		if P.is_hero_unlocked(hero_id):
			heroes_unlocked += 1
	var villains_total = ScenarioDeckData.all_scenarios.size()
	var villains_unlocked = 0
	for scenario_id in ScenarioDeckData.all_scenarios:
		if P.is_scenario_unlocked(scenario_id):
			villains_unlocked += 1
	var challenges = P.get_challenge_ids()
	var completed = 0
	for id in challenges:
		if P.get_challenge_progress(id).get("completed", false):
			completed += 1
	var lines = [
		"Heroes: %d / %d unlocked" % [heroes_unlocked, heroes_total],
		"Villains: %d / %d unlocked" % [villains_unlocked, villains_total],
		"Cards: ownership not enforced (owned packs %d, cards %d)" % [P.store.data["owned"]["card_packs"].size(), P.store.data["owned"]["cards"].size()],
		"Challenges: %d / %d completed (unlock mode %s)" % [completed, challenges.size(), P.get_unlock_mode()],
		"",
		"Planned tabs: Heroes, Villains, Cards, Challenges (UI 4-2-5)",
	]
	get_node("%Summary").text = PoolStringArray(lines).join("\n")

func _input(event):
	if gamepadHandler.is_ui_cancel_pressed(event):
		get_tree().set_input_as_handled()
		back()

func back():
	get_tree().change_scene(MAIN_MENU)
