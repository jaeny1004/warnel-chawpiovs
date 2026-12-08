#
# GameplayStats: the play records of ONE battle (the "session"), collected at
# confirmed points of the game logic (see docs/PROGRESSION_SYSTEM.md, "기록
# 수집 시점"), and the list of the record types (metrics) the progression
# system knows.
#
# Not a node, no game rule: the game calls record_* after a rule was applied;
# nothing here changes the game. The cumulative records live in the progress
# data (ProgressionStore); a session is added to them once, at the end of the
# battle (ProgressionManager.finish_battle).
#
extends Reference

# metrics collected now: name -> how a battle adds to the cumulative value
# ("sum": added, "max": the highest value kept)
const COLLECTED_METRICS := {
	"games_completed": "sum",
	"games_won": "sum",
	"games_lost": "sum",
	"event_cards_played": "sum",
	"ally_cards_played": "sum",
	"upgrade_cards_played": "sum",
	"support_cards_played": "sum",
	"damage_dealt": "sum",
	"threat_removed": "sum",
	"max_attack_damage": "max",
}

# keyed metrics: derived from the per hero / scenario / difficulty records
# (condition: "metric" + "key")
const KEYED_METRICS := {
	"hero_games": ["heroes", "games"],
	"hero_wins": ["heroes", "wins"],
	"hero_losses": ["heroes", "losses"],
	"scenario_games": ["scenarios", "games"],
	"scenario_wins": ["scenarios", "wins"],
	"scenario_losses": ["scenarios", "losses"],
	"difficulty_games": ["difficulties", "games"],
	"difficulty_wins": ["difficulties", "wins"],
	"difficulty_losses": ["difficulties", "losses"],
}

# derived from the records, no key
const DERIVED_METRICS := ["distinct_scenarios_won"]

# known but NOT collected yet: a condition using one of them is disabled
# (it could never be reached), see the doc for the planned collection points
const PLANNED_METRICS := [
	"attacks_made",
	"enemies_defeated",
	"defenses_made",
	"damage_prevented",
	"healing_done",
	"action_abilities_used",
	"attack_events_played",
	"thwart_events_played",
	"resource_cards_used",
	"resources_spent",
	"stuns_given",
	"confuses_given",
	"form_changes",
	"cards_put_into_play",
]

# card type -> metric (a card PLAYED by a player: ScriptingEngine.play_card)
const PLAYED_TYPE_METRIC := {
	"event": "event_cards_played",
	"ally": "ally_cards_played",
	"upgrade": "upgrade_cards_played",
	"support": "support_cards_played",
}

const DIFFICULTIES := ["standard", "expert"]

static func is_known_metric(metric: String) -> bool:
	return COLLECTED_METRICS.has(metric) or KEYED_METRICS.has(metric) \
			or metric in DERIVED_METRICS or metric in PLANNED_METRICS

static func is_collected_metric(metric: String) -> bool:
	return COLLECTED_METRICS.has(metric) or KEYED_METRICS.has(metric) \
			or metric in DERIVED_METRICS

static func empty_counters() -> Dictionary:
	var result = {}
	for m in COLLECTED_METRICS:
		result[m] = 0
	return result

# ------------------------------------------------------------------ session

var battle_id := ""
# "normal", "autotest", "developer", "network", "deck_test"
var context := "normal"
# why the session must not reach the real progress ("" = clean)
var tainted := ""
var scenario_id := ""
var difficulty := "standard"
# [{slot, hero_id, player_id, local}]
var heroes := []
# team totals of the local player's heroes
var counters := empty_counters()
# slot (int, as a string key) -> counters
var per_hero := {}
var result := ""
# where the session comes from: "new", "loaded", "loaded_legacy_save"
var origin := "new"
var started_at := 0

func begin(_battle_id: String, _context: String, info: Dictionary) -> void:
	battle_id = _battle_id
	context = _context
	scenario_id = str(info.get("scenario_id", ""))
	difficulty = "expert" if info.get("expert", false) else "standard"
	heroes = info.get("heroes", []).duplicate(true)
	counters = empty_counters()
	per_hero = {}
	for h in heroes:
		per_hero[str(h["slot"])] = empty_counters()
	result = ""
	tainted = ""
	origin = "new"
	started_at = OS.get_unix_time()

func is_local_slot(slot: int) -> bool:
	for h in heroes:
		if int(h["slot"]) == slot:
			return bool(h.get("local", false))
	return false

func hero_id_of_slot(slot: int) -> String:
	for h in heroes:
		if int(h["slot"]) == slot:
			return str(h["hero_id"])
	return ""

func local_hero_ids() -> Array:
	var ids = []
	for h in heroes:
		if h.get("local", false) and !(h["hero_id"] in ids):
			ids.append(h["hero_id"])
	return ids

# a record of the hero in this slot; only the local player's heroes count
func add(metric: String, amount: int, slot: int) -> bool:
	if !COLLECTED_METRICS.has(metric) or amount <= 0:
		return false
	if !is_local_slot(slot):
		return false
	var hero_counters = per_hero.get(str(slot))
	if COLLECTED_METRICS[metric] == "max":
		counters[metric] = max(counters[metric], amount)
		hero_counters[metric] = max(hero_counters[metric], amount)
	else:
		counters[metric] += amount
		hero_counters[metric] += amount
	return true

func set_result(_result: String) -> void:
	result = _result
	counters["games_completed"] = 1
	counters["games_won"] = 1 if result == "victory" else 0
	counters["games_lost"] = 1 if result == "defeat" else 0
	for key in per_hero:
		per_hero[key]["games_completed"] = 1
		per_hero[key]["games_won"] = counters["games_won"]
		per_hero[key]["games_lost"] = counters["games_lost"]

# the value of a metric in this battle (battle scope conditions)
func get_value(metric: String, key: String = "", hero_id: String = "") -> int:
	if COLLECTED_METRICS.has(metric):
		if hero_id:
			var total = 0
			for h in heroes:
				if h["hero_id"] == hero_id and h.get("local", false):
					var v = per_hero.get(str(h["slot"]), {}).get(metric, 0)
					total = max(total, v) if COLLECTED_METRICS[metric] == "max" else total + v
			return total
		return int(counters.get(metric, 0))
	var won = 1 if result == "victory" else 0
	var lost = 1 if result == "defeat" else 0
	var played = 1 if result else 0
	var field = KEYED_METRICS.get(metric, ["", ""])[1]
	var per_game = {"games": played, "wins": won, "losses": lost}.get(field, 0)
	match KEYED_METRICS.get(metric, [""])[0]:
		"heroes":
			return per_game if key in local_hero_ids() else 0
		"scenarios":
			return per_game if key == scenario_id else 0
		"difficulties":
			return per_game if key == difficulty else 0
	if metric == "distinct_scenarios_won":
		return won
	return 0

# saved with the game (save file / round save): a load or a rollback brings
# the session back to that point, so nothing is counted twice
func to_json() -> Dictionary:
	return {
		"battle_id": battle_id,
		"scenario_id": scenario_id,
		"difficulty": difficulty,
		"counters": counters.duplicate(true),
		"per_hero": per_hero.duplicate(true),
		"tainted": tainted,
	}

func restore(json: Dictionary) -> void:
	battle_id = str(json.get("battle_id", battle_id))
	tainted = str(json.get("tainted", tainted))
	var saved_counters = json.get("counters", {})
	counters = empty_counters()
	for m in saved_counters:
		if counters.has(m):
			counters[m] = int(saved_counters[m])
	var saved_per_hero = json.get("per_hero", {})
	for slot in per_hero:
		per_hero[slot] = empty_counters()
		for m in saved_per_hero.get(slot, {}):
			if per_hero[slot].has(m):
				per_hero[slot][m] = int(saved_per_hero[slot][m])
	result = ""
	origin = "loaded"

func describe() -> Dictionary:
	return {
		"battle_id": battle_id, "context": context, "tainted": tainted,
		"scenario_id": scenario_id, "difficulty": difficulty, "heroes": heroes,
		"counters": counters, "per_hero": per_hero, "result": result, "origin": origin,
	}
