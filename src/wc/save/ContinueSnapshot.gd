#
# ContinueSnapshot: the "continue" save of a single player battle (UI 5-1,
# docs/ui5/06_SAVE_CONTINUE_IMPLEMENTATION.md). Data only: no file access
# (ContinueStore), no game access except reading the card database for the
# reference check.
#
# An envelope around the existing save data (GameData.build_savedata(), the
# same dictionary as a manual save or a round save):
#   {"format": "wc_continue", "schema_version": 1, "game_version",
#    "game_id", "created_at", "saved_at", "checkpoint": {...},
#    "summary": {...}, "battle_id", "state_md5", "state": {save data}}
# The state is never changed by the envelope: GameData.load_gamedata()
# takes the envelope (unwrapped there) or a plain save as before.
#
# The state holds everything of the battle, hidden information included
# (deck orders, the random state): it is private to the player who saved it.
#
extends Reference

const FORMAT := "wc_continue"
const SCHEMA_VERSION := 1

# the envelope of a save made at a checkpoint (data: GameData.build_savedata())
static func make_envelope(state: Dictionary, session: Dictionary, checkpoint: Dictionary) -> Dictionary:
	return {
		"format": FORMAT,
		"schema_version": SCHEMA_VERSION,
		"game_version": CFConst.GAME_VERSION,
		"game_id": str(session.get("game_id", "")),
		"created_at": int(session.get("created_at", 0)),
		"saved_at": OS.get_unix_time(),
		"checkpoint": checkpoint,
		"summary": summary_of(state),
		"battle_id": str(state.get("progression", {}).get("session", {}).get("battle_id", "")),
		"state_md5": state_md5(state),
		"state": state,
	}

# what the menu and the checks need without reading the board
static func summary_of(state: Dictionary) -> Dictionary:
	var heroes = []
	for item in state.get("heroes", []):
		if typeof(item) == TYPE_DICTIONARY:
			heroes.append(str(item.get("herodeckdata", {}).get("hero", "")))
	var scenario = state.get("scenario", {})
	var expert = bool(scenario.get("expert_mode", false))
	return {
		"heroes": heroes,
		"scheme_id": str(scenario.get("scheme_id", "")),
		"modular_encounters": scenario.get("modular_encounters", []),
		"difficulty": "expert" if expert else "standard",
		"round": int(state.get("round", 1)),
		"phase": str(state.get("phase", "")),
		"first_player": int(state.get("first_player", 1)),
	}

# the checksum of the state as it reads back from JSON (numbers parse as
# floats, keys sorted): the same text before writing and after reading
static func state_md5(state: Dictionary) -> String:
	var parsed = JSON.parse(JSON.print(state))
	if parsed.error != OK:
		return ""
	return JSON.print(parsed.result, "", true).md5_text()

# ------------------------------------------------------------- validation

# {"ok": bool, "error": code, "detail": text}. Codes: "not_a_dictionary",
# "wrong_format", "unsupported_version" (written by a newer game: never
# changed), "missing_data", "checksum", "invalid_rng", "unknown_reference"
# (a card / hero / scenario that this game doesn't have), "not_single_player"
static func validate(envelope, with_references := true) -> Dictionary:
	if typeof(envelope) != TYPE_DICTIONARY:
		return _fail("not_a_dictionary")
	if envelope.get("format", "") != FORMAT:
		return _fail("wrong_format")
	var version = envelope.get("schema_version", null)
	if !(typeof(version) in [TYPE_INT, TYPE_REAL]):
		return _fail("missing_data", "schema_version")
	if int(version) > SCHEMA_VERSION:
		return _fail("unsupported_version", str(int(version)))
	if int(version) < 1:
		return _fail("missing_data", "schema_version")
	var game_id = envelope.get("game_id", "")
	if typeof(game_id) != TYPE_STRING or !game_id:
		return _fail("missing_data", "game_id")
	var state = envelope.get("state", null)
	if typeof(state) != TYPE_DICTIONARY:
		return _fail("missing_data", "state")
	var state_check = validate_state(state)
	if !state_check["ok"]:
		return state_check
	if envelope.get("state_md5", "") != state_md5(state):
		return _fail("checksum")
	for item in state.get("heroes", []):
		#continue: single player battles only (UI 5): one player, who may
		#play several heroes (all owned by player 1)
		if int(item["herodeckdata"].get("owner", 1)) != 1:
			return _fail("not_single_player", str(item["herodeckdata"].get("owner", "")))
	if with_references:
		var refs = check_references(state)
		if !refs["ok"]:
			return refs
	return {"ok": true, "error": "", "detail": ""}

# the save data itself (also a manual save / round save): what
# GameData.remote_load_gamedata reads without a default
static func validate_state(state) -> Dictionary:
	if typeof(state) != TYPE_DICTIONARY:
		return _fail("missing_data", "state")
	var heroes = state.get("heroes", null)
	if typeof(heroes) != TYPE_ARRAY or heroes.empty():
		return _fail("missing_data", "heroes")
	for item in heroes:
		if typeof(item) != TYPE_DICTIONARY or typeof(item.get("herodeckdata", null)) != TYPE_DICTIONARY \
				or !item["herodeckdata"].get("hero", ""):
			return _fail("missing_data", "herodeckdata")
	if typeof(state.get("board", null)) != TYPE_DICTIONARY or state["board"].empty():
		return _fail("missing_data", "board")
	if typeof(state.get("phase", null)) != TYPE_STRING or !(state["phase"] in CFConst.PHASE_STEP.keys()):
		return _fail("missing_data", "phase")
	var scenario = state.get("scenario", null)
	if typeof(scenario) != TYPE_DICTIONARY or !scenario.get("scheme_id", ""):
		return _fail("missing_data", "scenario")
	if !(typeof(state.get("round", null)) in [TYPE_INT, TYPE_REAL]) or int(state["round"]) < 1:
		return _fail("missing_data", "round")
	if typeof(state.get("rng", null)) != TYPE_STRING:
		return _fail("missing_data", "rng")
	if !rng_state_from_json(state.get("rng_state", null))["ok"]:
		return _fail("invalid_rng", str(state.get("rng_state", null)))
	if state.has("first_player"):
		var fp = state["first_player"]
		if !(typeof(fp) in [TYPE_INT, TYPE_REAL]) or int(fp) < 1 or int(fp) > heroes.size():
			return _fail("missing_data", "first_player")
	return {"ok": true, "error": "", "detail": ""}

# every hero, the scenario and every card of the board exist in this game's
# card database (a pack removed or a fan-made set turned off since the save)
static func check_references(state: Dictionary) -> Dictionary:
	for item in state.get("heroes", []):
		var hero = str(item["herodeckdata"]["hero"])
		if !cfc.card_definitions.has(hero) and !cfc.get_corrected_card_id(hero, {"type_code": "hero"}, false):
			return _fail("unknown_reference", "hero " + hero)
	var scheme_id = str(state["scenario"]["scheme_id"])
	if !cfc.card_definitions.has(scheme_id):
		return _fail("unknown_reference", "scenario " + scheme_id)
	for container in state["board"]:
		var cards = state["board"][container]
		if typeof(cards) != TYPE_ARRAY:
			continue
		for card in cards:
			if typeof(card) != TYPE_DICTIONARY:
				continue
			var code = card_code(str(card.get("card", "")))
			if !code or !cfc.card_definitions.has(code):
				return _fail("unknown_reference", "card " + str(card.get("card", "")))
	return {"ok": true, "error": "", "detail": ""}

# a save file picked in the game menu (manual save, restart file): "" if it
# can be loaded, else why not. Checked before anything of the current game
# is removed (the game and the continue save stay as they are)
static func loadable_problem(json) -> String:
	if typeof(json) != TYPE_DICTIONARY or json.empty():
		return "not_a_dictionary"
	if json.get("format", "") == FORMAT:
		var check = validate(json)
		return "" if check["ok"] else check["error"]
	var heroes = json.get("heroes", null)
	if typeof(heroes) != TYPE_ARRAY or heroes.empty():
		return "missing_data"
	for item in heroes:
		if typeof(item) != TYPE_DICTIONARY or typeof(item.get("herodeckdata", null)) != TYPE_DICTIONARY \
				or !item["herodeckdata"].has("hero"):
			return "missing_data"
	if typeof(json.get("board", null)) != TYPE_DICTIONARY or json["board"].empty():
		return "missing_data"
	if typeof(json.get("scenario", null)) != TYPE_DICTIONARY or !json["scenario"].has("scheme_id"):
		return "missing_data"
	var refs = check_references(json)
	return "" if refs["ok"] else refs["error"]

# "Rhino - 1 #01094" -> "01094" (the form written by WCCard.export_to_json);
# a bare name -> its id
static func card_code(card_text: String) -> String:
	var at = card_text.find_last("#")
	if at >= 0:
		return card_text.substr(at + 1).strip_edges()
	return cfc.get_corrected_card_id(card_text, {}, false) if card_text else ""

static func _fail(code: String, detail := "") -> Dictionary:
	return {"ok": false, "error": code, "detail": detail}

# ------------------------------------------------------------ random state

# the 64 bit state of the game RNG as an exact decimal text: a JSON number is
# read back as a double (53 bits) and loses the last digits
static func rng_state_to_json(state: int) -> String:
	return str(state)

# {"ok", "value", "exact"}: a decimal text (exact), or a number of an older
# save (int, or a float that has already lost its last digits: "exact"
# false, the state can't be the original one). A text out of the 64 bit
# range or not a whole number is refused (no clamped value)
static func rng_state_from_json(value) -> Dictionary:
	match typeof(value):
		TYPE_NIL:
			return {"ok": true, "value": 0, "exact": false}
		TYPE_INT:
			return {"ok": true, "value": value, "exact": true}
		TYPE_REAL:
			#(an int past 2^53 written by an older version: approximate)
			if value != value or abs(value) > 9.2233720368547e18:
				return {"ok": false, "value": 0, "exact": false}
			return {"ok": true, "value": int(value), "exact": abs(value) < 9007199254740992.0}
		TYPE_STRING:
			var text = value.strip_edges()
			if !text.is_valid_integer():
				return {"ok": false, "value": 0, "exact": false}
			var digits = text.trim_prefix("+")
			var negative = digits.begins_with("-")
			if negative:
				digits = digits.substr(1)
			#leading zeros: "007" is 7
			while digits.length() > 1 and digits.begins_with("0"):
				digits = digits.substr(1)
			if digits.length() > 19:
				return {"ok": false, "value": 0, "exact": false}
			var normalized = ("-" if negative and digits != "0" else "") + digits
			var parsed = int(normalized) if digits.length() < 19 else _int19(normalized)
			if parsed == null or str(parsed) != normalized:
				#out of range (String.to_int clamps): refused
				return {"ok": false, "value": 0, "exact": false}
			return {"ok": true, "value": parsed, "exact": true}
	return {"ok": false, "value": 0, "exact": false}

# a 19 digit text: compared with the int64 limits before converting, so that
# no out of range value is converted (to_int would print an error and clamp)
static func _int19(normalized: String):
	var negative = normalized.begins_with("-")
	var digits = normalized.substr(1) if negative else normalized
	var limit = "9223372036854775808" if negative else "9223372036854775807"
	if digits > limit:
		return null
	return int(normalized)
