#
# UnlockDefinitions: loads and checks a definitions file
# (res://data/progression/unlock_conditions.json).
#
# A broken challenge is disabled (never given, never crashes the game) and
# its errors are written to the log ("[progression]"). A broken / missing
# file falls back to FALLBACK (the legacy Adventure Mode, no challenge).
#
extends Reference

const SCHEMA_VERSION := 1
const UNLOCK_MODES := ["legacy_adventure", "challenges"]
const REWARD_TYPES := ["hero", "scenario", "card", "card_pack"]
const CONTENT_KINDS := {"heroes": "hero", "scenarios": "scenario", "cards": "card", "card_packs": "card_pack"}
const FALLBACK := {
	"schema_version": 1,
	"unlock_mode": "legacy_adventure",
	"ownership_enforced": false,
	#the defaults of the legacy Adventure Mode (CFConst.DEFAULT_SETTINGS)
	"initial_content": {"heroes": ["01001a"], "scenarios": ["01097"], "cards": [], "card_packs": []},
	"challenges": [],
}

var source_path := ""
var raw := {}
var unlock_mode := "legacy_adventure"
var ownership_enforced := false
var initial_content := {"heroes": [], "scenarios": [], "cards": [], "card_packs": []}
# id -> challenge (as written + "enabled", "errors", "needs_battle")
var challenges := {}
# ids in file order
var order := []
# file level errors / warnings
var errors := []
var warnings := []
var validated := false

func load_file(path: String) -> bool:
	source_path = path
	errors = []
	var file = File.new()
	var parsed = null
	if file.file_exists(path) and file.open(path, File.READ) == OK:
		var result = JSON.parse(file.get_as_text())
		file.close()
		if result.error == OK:
			parsed = result.result
		else:
			errors.append("%s: JSON error line %d: %s" % [path, result.error_line, result.error_string])
	else:
		errors.append(path + ": missing")
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append(path + ": unusable, the legacy Adventure Mode fallback is used")
		set_data(FALLBACK.duplicate(true))
		return false
	set_data(parsed)
	return true

func set_data(d: Dictionary) -> void:
	raw = d
	validated = false
	unlock_mode = str(d.get("unlock_mode", "legacy_adventure"))
	if !(unlock_mode in UNLOCK_MODES):
		errors.append("unknown unlock_mode '" + unlock_mode + "', legacy_adventure used")
		unlock_mode = "legacy_adventure"
	ownership_enforced = bool(d.get("ownership_enforced", false))
	initial_content = {"heroes": [], "scenarios": [], "cards": [], "card_packs": []}
	var ic = d.get("initial_content", {})
	if typeof(ic) == TYPE_DICTIONARY:
		for kind in initial_content:
			if typeof(ic.get(kind, [])) == TYPE_ARRAY:
				for id in ic.get(kind, []):
					initial_content[kind].append(str(id))
	challenges = {}
	order = []
	var list = d.get("challenges", [])
	if typeof(list) != TYPE_ARRAY:
		errors.append("'challenges' must be a list")
		list = []
	for i in list.size():
		var c = list[i]
		if typeof(c) != TYPE_DICTIONARY:
			errors.append("challenges[%d]: not an object, ignored" % i)
			continue
		var id = str(c.get("id", ""))
		if !id:
			errors.append("challenges[%d]: no id, ignored" % i)
			continue
		if challenges.has(id):
			#both disabled: which one was meant is unknown
			errors.append("duplicate challenge id '" + id + "': both disabled")
			challenges[id]["enabled"] = false
			challenges[id]["errors"].append("duplicate id")
			continue
		var entry = c.duplicate(true)
		entry["declared_enabled"] = bool(c.get("enabled", true))
		entry["enabled"] = entry["declared_enabled"]
		entry["errors"] = []
		challenges[id] = entry
		order.append(id)

# catalog: has_hero / has_scenario / has_card / has_pack (the game's data)
func validate(catalog, evaluator) -> void:
	for kind in initial_content:
		for id in initial_content[kind]:
			if !_content_exists(catalog, CONTENT_KINDS[kind], id):
				warnings.append("initial_content.%s: unknown id '%s' (ignored)" % [kind, id])
	for id in order:
		var c = challenges[id]
		if c["errors"]:
			continue
		var errs = []
		var _ok = evaluator.validate(c.get("condition"), catalog, errs)
		var rewards = c.get("rewards")
		if typeof(rewards) != TYPE_ARRAY or rewards.empty():
			errs.append("rewards: empty (a challenge must give something)")
		else:
			var seen = {}
			for i in rewards.size():
				var r = rewards[i]
				if typeof(r) != TYPE_DICTIONARY:
					errs.append("rewards[%d]: not an object" % i)
					continue
				var type = str(r.get("type", ""))
				var rid = str(r.get("id", ""))
				if !(type in REWARD_TYPES):
					errs.append("rewards[%d]: unsupported reward type '%s'" % [i, type])
				elif !_content_exists(catalog, type, rid):
					errs.append("rewards[%d]: unknown %s id '%s'" % [i, type, rid])
				elif seen.has(type + ":" + rid):
					errs.append("rewards[%d]: the same reward twice" % i)
				seen[type + ":" + rid] = true
		if errs:
			c["errors"] = errs
			c["enabled"] = false
		else:
			c["needs_battle"] = evaluator.needs_battle(c["condition"])
	#room for later checks over the whole set (challenges depending on other
	#challenges: cycles; rewards nobody can reach...): see _check_graph
	_check_graph()
	validated = true

func _check_graph() -> void:
	#no condition refers to another challenge yet: nothing can loop. When a
	#"challenge_completed" condition type is added, look for cycles here.
	pass

func _content_exists(catalog, type: String, id: String) -> bool:
	match type:
		"hero":
			return catalog.has_hero(id)
		"scenario":
			return catalog.has_scenario(id)
		"card":
			return catalog.has_card(id)
		"card_pack":
			return catalog.has_pack(id)
	return false

func enabled_ids() -> Array:
	var result = []
	for id in order:
		if challenges[id]["enabled"]:
			result.append(id)
	return result

func get_challenge(id: String) -> Dictionary:
	return challenges.get(id, {})

func all_errors() -> Array:
	var result = []
	for e in errors:
		result.append(source_path + ": " + e)
	for w in warnings:
		result.append(source_path + " (warning): " + w)
	for id in order:
		for e in challenges[id]["errors"]:
			result.append("%s: challenge '%s' disabled: %s" % [source_path, id, e])
	return result
