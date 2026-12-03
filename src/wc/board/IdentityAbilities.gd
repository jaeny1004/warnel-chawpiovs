# The identity's own abilities shown by its action menu (IdentityActionMenu),
# read from the card's scripts and text only (no per character code):
# - action abilities: its "manual" options other than the basic ones
#   (attack, thwart, recover, change form). Used from the menu, by the
#   game's usual path.
# - resource abilities: its "resource" trigger. Shown (available / used),
#   never run from the menu: they are used where resources are, when a cost
#   is paid (the game's payment window), as before.
# Interrupts, responses, forced and constant abilities are other triggers,
# used by the game at their own timing: never listed.
#
# A use limit (once per round...) is a token the ability spends as a cost
# on the identity itself ("_" token: mod_tokens on self, negative): its
# count is the uses left. That token's own display on the card is hidden
# (Token.gd): the menu shows it instead. The token and its rules are
# unchanged.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Reference

const BASIC_KEYS := ["attack", "thwart", "recover"]
#printed ability kinds ("Name — <b>Kind</b>: ..."), in English and Korean
const RESOURCE_KINDS := ["resource", "자원"]
const ACTION_KINDS := ["action", "행동"]

static func is_basic_key(key: String) -> bool:
	return key in BASIC_KEYS or key.to_lower().begins_with("change form")

#the tasks of a script option (array of tasks, or a dictionary of options)
static func _tasks(script) -> Array:
	if typeof(script) == TYPE_ARRAY:
		return script
	return []

#the "_" token a script option spends as a cost on the card itself, or ""
static func limit_token(script) -> String:
	for task in _tasks(script):
		if typeof(task) != TYPE_DICTIONARY:
			continue
		if task.get("name", "") != "mod_tokens" or !task.get("is_cost", false):
			continue
		if task.get("subject", "") != "self":
			continue
		var token = str(task.get("token_name", ""))
		if token.begins_with("_") and !token.begins_with("__") and int(task.get("modification", 0)) < 0:
			return token
	return ""

#the "_" limit tokens of an identity's abilities (both of its sides: the
#token stays on the card when it changes form)
static func limit_tokens(card) -> Array:
	var result = []
	var ids = [card.canonical_id]
	var id = str(card.canonical_id)
	if id.ends_with("a"):
		ids.append(id.substr(0, id.length() - 1) + "b")
	elif id.ends_with("b"):
		ids.append(id.substr(0, id.length() - 1) + "a")
	for one_id in ids:
		var scripts = cfc.set_scripts.get(one_id, {})
		for trigger in ["manual", "resource"]:
			var state_scripts = scripts.get(trigger, {}).get("board", {})
			var options = state_scripts.values() if typeof(state_scripts) == TYPE_DICTIONARY else [state_scripts]
			for option in options:
				var token = limit_token(option)
				if token and !(token in result):
					result.append(token)
	return result

#the printed name of an ability of a kind ("Scientist — <b>Resource</b>"),
#in the game's language when the card is translated, "" when not found
static func ability_name(card, kinds: Array) -> String:
	var text = ""
	if card.has_method("get_translated_property"):
		text = str(card.get_translated_property("text"))
	if !text:
		text = str(card.get_property("text", ""))
	var regex = RegEx.new()
	#(<b>Kind</b> in the card data, [b]Kind[/b] once made ready for display)
	regex.compile("([^\\n>\\].:]+?)\\s*[—–-]\\s*[<\\[]b[>\\]]([^<\\[]+)[<\\[]/b[>\\]]")
	for m in regex.search_all(text):
		var kind = m.get_string(2).to_lower()
		for k in kinds:
			if k in kind:
				return m.get_string(1).strip_edges()
	return ""

#{key, name, uses_left (-1: no limit)} of the identity's resource abilities
static func resource_abilities(card) -> Array:
	var result = []
	var scripts = card.retrieve_scripts("resource")
	var state_scripts = card.retrieve_current_state_scripts(scripts)["state_scripts"] if scripts else []
	var options = {}
	if typeof(state_scripts) == TYPE_DICTIONARY:
		options = state_scripts
	elif state_scripts:
		options = {"resource": state_scripts}
	for key in options.keys():
		if key in ["_rules", "macro_name"]:
			continue
		var token = limit_token(options[key])
		var name = ability_name(card, RESOURCE_KINDS)
		result.append({
			"key": key,
			"name": name if name else TranslationServer.translate("Resource"),
			"uses_left": card.tokens.get_token_count(token) if token else -1,
		})
	return result

#{name, uses_left} of an action ability (a manual option)
static func action_ability(card, key: String, script) -> Dictionary:
	var token = limit_token(script)
	var name = ability_name(card, ACTION_KINDS)
	return {
		"name": name if name else TranslationServer.translate(key),
		"uses_left": card.tokens.get_token_count(token) if token else -1,
	}
