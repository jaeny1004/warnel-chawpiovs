#
# ChallengeEvaluator: checks and evaluates the conditions of the challenges
# (data/progression/*.json). No code in the data, no eval: each condition
# "type" is a pair of functions registered in CONDITION_TYPES:
#   _validate_<type>(condition, catalog, errors, path)
#   _evaluate_<type>(condition, ctx) -> {"met", "current", "target", ...}
# A new condition type = one entry + these two functions.
#
extends Reference

const GS = preload("res://src/wc/progression/GameplayStats.gd")

# type -> the scopes it can be evaluated in ("battle": needs the battle that
# just ended; "cumulative": the progress data alone)
const CONDITION_TYPES := {
	"counter": ["cumulative", "battle"],
	"result": ["battle"],
	"hero_used": ["battle"],
	"villain_defeated": ["battle"],
	"difficulty": ["battle"],
	"all": [],
	"any": [],
}
const OPERATORS := ["gte", "gt", "eq", "lte", "lt"]
const SCOPES := ["cumulative", "battle"]
const RESULTS := ["victory", "defeat", "completed"]
const MAX_DEPTH := 8

# ---------------------------------------------------------------- validation

# errors: Array of strings, filled; returns true when the condition is usable
func validate(condition, catalog, errors: Array, path: String = "condition", depth: int = 0) -> bool:
	var count = errors.size()
	if typeof(condition) != TYPE_DICTIONARY:
		errors.append(path + ": not an object")
		return false
	if depth > MAX_DEPTH:
		errors.append(path + ": nested too deep (max %d)" % MAX_DEPTH)
		return false
	var type = str(condition.get("type", ""))
	if !CONDITION_TYPES.has(type):
		errors.append(path + ": unsupported condition type '" + type + "'")
		return false
	call("_validate_" + type, condition, catalog, errors, path, depth)
	return errors.size() == count

func _validate_number(condition, key, errors, path) -> void:
	var v = condition.get(key)
	if !(typeof(v) in [TYPE_INT, TYPE_REAL]) or float(v) != floor(float(v)):
		errors.append(path + ": '" + key + "' must be a whole number")
	elif v < 0:
		errors.append(path + ": '" + key + "' must not be negative")

func _validate_counter(condition, catalog, errors, path, _depth) -> void:
	var metric = str(condition.get("metric", ""))
	if !GS.is_known_metric(metric):
		errors.append(path + ": unknown metric '" + metric + "'")
	elif !GS.is_collected_metric(metric):
		errors.append(path + ": metric '" + metric + "' is not collected yet (the condition could never be met)")
	var scope = str(condition.get("scope", ""))
	if !(scope in SCOPES):
		errors.append(path + ": invalid scope '" + scope + "' (cumulative / battle)")
	var op = str(condition.get("operator", "gte"))
	if !(op in OPERATORS):
		errors.append(path + ": invalid operator '" + op + "' " + str(OPERATORS))
	_validate_number(condition, "target", errors, path)
	if GS.KEYED_METRICS.has(metric):
		var key = str(condition.get("key", ""))
		match GS.KEYED_METRICS[metric][0]:
			"heroes":
				if !catalog.has_hero(key):
					errors.append(path + ": unknown hero id '" + key + "'")
			"scenarios":
				if !catalog.has_scenario(key):
					errors.append(path + ": unknown scenario id '" + key + "'")
			"difficulties":
				if !(key in GS.DIFFICULTIES):
					errors.append(path + ": unknown difficulty '" + key + "'")
	elif condition.has("key"):
		errors.append(path + ": metric '" + metric + "' takes no 'key'")
	if condition.has("hero"):
		if !GS.COLLECTED_METRICS.has(metric):
			errors.append(path + ": 'hero' only works with the counted metrics")
		elif !catalog.has_hero(str(condition["hero"])):
			errors.append(path + ": unknown hero id '" + str(condition["hero"]) + "'")

func _validate_result(condition, _catalog, errors, path, _depth) -> void:
	if !(str(condition.get("result", "")) in RESULTS):
		errors.append(path + ": 'result' must be one of " + str(RESULTS))

func _validate_hero_used(condition, catalog, errors, path, _depth) -> void:
	if !catalog.has_hero(str(condition.get("hero_id", ""))):
		errors.append(path + ": unknown hero id '" + str(condition.get("hero_id", "")) + "'")

func _validate_villain_defeated(condition, catalog, errors, path, _depth) -> void:
	if !catalog.has_scenario(str(condition.get("scenario_id", ""))):
		errors.append(path + ": unknown scenario id '" + str(condition.get("scenario_id", "")) + "'")

func _validate_difficulty(condition, _catalog, errors, path, _depth) -> void:
	if !(str(condition.get("difficulty", "")) in GS.DIFFICULTIES):
		errors.append(path + ": 'difficulty' must be one of " + str(GS.DIFFICULTIES))

func _validate_all(condition, catalog, errors, path, depth) -> void:
	_validate_group(condition, catalog, errors, path, depth)

func _validate_any(condition, catalog, errors, path, depth) -> void:
	_validate_group(condition, catalog, errors, path, depth)

func _validate_group(condition, catalog, errors, path, depth) -> void:
	var children = condition.get("conditions")
	if typeof(children) != TYPE_ARRAY or children.empty():
		errors.append(path + ": '" + condition["type"] + "' needs a non empty 'conditions' list")
		return
	for i in children.size():
		var _ok = validate(children[i], catalog, errors, path + ".conditions[%d]" % i, depth + 1)

# true when the condition can only be decided at the end of a battle
func needs_battle(condition) -> bool:
	var type = condition.get("type", "")
	if type in ["all", "any"]:
		for c in condition.get("conditions", []):
			if needs_battle(c):
				return true
		return false
	if type == "counter":
		return condition.get("scope", "") == "battle"
	return true

# ---------------------------------------------------------------- evaluation

# ctx: {"data": progress data (this battle already added), "session":
# GameplayStats of the battle that ended, or null}
func evaluate(condition: Dictionary, ctx: Dictionary) -> Dictionary:
	var type = str(condition.get("type", ""))
	if !CONDITION_TYPES.has(type):
		return {"type": type, "met": false, "current": 0, "target": 1, "error": "unsupported"}
	var result = call("_evaluate_" + type, condition, ctx)
	result["type"] = type
	return result

static func compare(op: String, value: int, target: int) -> bool:
	match op:
		"gt":
			return value > target
		"eq":
			return value == target
		"lte":
			return value <= target
		"lt":
			return value < target
	return value >= target

static func cumulative_value(data: Dictionary, metric: String, key: String = "", hero: String = "") -> int:
	var stats = data.get("stats", {})
	if GS.COLLECTED_METRICS.has(metric):
		if hero:
			return int(stats.get("heroes", {}).get(hero, {}).get("counters", {}).get(metric, 0))
		return int(stats.get("cumulative", {}).get(metric, 0))
	if GS.KEYED_METRICS.has(metric):
		var where = GS.KEYED_METRICS[metric]
		return int(stats.get(where[0], {}).get(key, {}).get(where[1], 0))
	if metric == "distinct_scenarios_won":
		var n = 0
		for id in stats.get("scenarios", {}):
			if int(stats["scenarios"][id].get("wins", 0)) > 0:
				n += 1
		return n
	return 0

func _evaluate_counter(condition, ctx) -> Dictionary:
	var metric = str(condition.get("metric", ""))
	var key = str(condition.get("key", ""))
	var hero = str(condition.get("hero", ""))
	var target = int(condition.get("target", 0))
	var value = 0
	if condition.get("scope", "") == "battle":
		var session = ctx.get("session")
		value = session.get_value(metric, key, hero) if session else 0
	else:
		value = cumulative_value(ctx.get("data", {}), metric, key, hero)
	return {"met": compare(str(condition.get("operator", "gte")), value, target),
			"current": value, "target": target, "metric": metric, "scope": condition.get("scope", "")}

func _session_flag(ctx, ok: bool) -> Dictionary:
	var met = ok and ctx.get("session") != null
	return {"met": met, "current": 1 if met else 0, "target": 1}

func _evaluate_result(condition, ctx) -> Dictionary:
	var session = ctx.get("session")
	var wanted = condition.get("result", "")
	var ok = session and session.result and (wanted == "completed" or session.result == wanted)
	return _session_flag(ctx, bool(ok))

func _evaluate_hero_used(condition, ctx) -> Dictionary:
	var session = ctx.get("session")
	return _session_flag(ctx, session != null and condition.get("hero_id", "") in session.local_hero_ids())

func _evaluate_villain_defeated(condition, ctx) -> Dictionary:
	var session = ctx.get("session")
	var ok = session != null and session.result == "victory" and session.scenario_id == condition.get("scenario_id", "")
	return _session_flag(ctx, ok)

func _evaluate_difficulty(condition, ctx) -> Dictionary:
	var session = ctx.get("session")
	return _session_flag(ctx, session != null and session.difficulty == condition.get("difficulty", ""))

func _evaluate_all(condition, ctx) -> Dictionary:
	return _evaluate_group(condition, ctx, true)

func _evaluate_any(condition, ctx) -> Dictionary:
	return _evaluate_group(condition, ctx, false)

func _evaluate_group(condition, ctx, need_all: bool) -> Dictionary:
	var parts = []
	var met_count = 0
	for c in condition.get("conditions", []):
		var r = evaluate(c, ctx)
		parts.append(r)
		if r["met"]:
			met_count += 1
	var met = (met_count == parts.size()) if need_all else (met_count > 0)
	return {"met": met and parts.size() > 0, "current": met_count,
			"target": parts.size() if need_all else 1, "parts": parts}
