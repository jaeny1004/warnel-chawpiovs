#
# ContentCatalog: the content lists and their states, shared by the team
# selection, the deck editor and the collection (UI 4-2-3 ~ 4-2-5).
# docs/COLLECTION_SYSTEM.md, docs/DECK_SYSTEM.md
#
# Static functions only (no node, no Autoload). It reads the card database
# (cfc), the scenario data (ScenarioDeckData) and the progression queries
# (cfc.progression); it never writes anything (no unlock, no progress save).
#
# Content state: what the player has (owned / not), what can be used now
# (usable) and why, kept apart. The developer "allow all" makes content
# usable, never owned.
#
extends Reference

# static caches (Godot 3: a const container keeps its content)
const _cache := {}

const PLAYER_CARD_TYPES := ["ally", "event", "resource", "support", "upgrade", "player_side_scheme"]
const NOT_PLAYER_FACTIONS := ["campaign", "encounter"]

static func clear_cache() -> void:
	_cache.clear()

# ------------------------------------------------------------------ heroes

# every playable hero: one per hero set (Ironheart has three identity cards
# in its set, the first one is the hero), the same "implemented" test as
# the deck manager. Sorted by display name (current language).
static func all_heroes() -> Array:
	var key = "heroes_" + TranslationServer.get_locale()
	if _cache.has(key):
		return _cache[key].duplicate()
	var by_set = {}
	for hero_id in cfc.hero_ids:
		var card = cfc.get_card_by_id(hero_id)
		if !card:
			continue
		var alter_ego_id = card.get("back_card_code", "undef")
		if !cfc.unmodified_set_scripts.get(hero_id, {}) and !cfc.unmodified_set_scripts.get(alter_ego_id, {}):
			continue
		var set_code = str(card.get("card_set_code", hero_id))
		if !by_set.has(set_code) or hero_id < by_set[set_code]:
			by_set[set_code] = hero_id
	var names = {}
	for set_code in by_set:
		var hero_id = by_set[set_code]
		names[hero_id] = hero_display_name(hero_id).to_lower() + " " + hero_id
	var ids = by_set.values()
	ids.sort_custom(_Sorter.new(names), "by_key")
	_cache[key] = ids
	return ids.duplicate()

class _Sorter:
	var keys
	func _init(_keys):
		keys = _keys
	func by_key(a, b):
		return keys[a] < keys[b]

static func is_playable_hero(hero_id: String) -> bool:
	return hero_id in all_heroes()

static func hero_name(hero_id: String) -> String:
	return str(WCUtils.get_translated_property(hero_id, "shortname"))

static func alter_ego_id(hero_id: String) -> String:
	var card = cfc.get_card_by_id(hero_id)
	var ae = card.get("back_card_code", "") if card else ""
	if ae and cfc.get_card_by_id(ae):
		return ae
	var data = cfc.get_alter_ego_data(hero_id) if card else {}
	return data.get("_code", "") if data else ""

static func alter_ego_name(hero_id: String) -> String:
	var ae = alter_ego_id(hero_id)
	return str(WCUtils.get_translated_property(ae, "shortname")) if ae else ""

static func hero_display_name(hero_id: String) -> String:
	var name = hero_name(hero_id)
	var ae_name = alter_ego_name(hero_id)
	if ae_name and ae_name != name:
		return name + " - " + ae_name
	return name

# printed values (hero side; hand size / recover on the alter ego side, where
# the game starts). Missing values are left out, never invented.
static func hero_stats(hero_id: String) -> Dictionary:
	var hero = cfc.get_card_by_id(hero_id)
	var ae = cfc.get_card_by_id(alter_ego_id(hero_id))
	if !hero:
		return {}
	var result = {}
	for pair in [["health", hero], ["attack", hero], ["thwart", hero], ["defense", hero],
			["recover", ae], ["hand_size", ae]]:
		var card = pair[1]
		if card and card.get(pair[0]) != null:
			result[pair[0]] = card[pair[0]]
	if hero.get("hand_size") != null:
		result["hand_size_hero"] = hero["hand_size"]
	return result

# the starting hand size of the deck test: the alter ego side (the game
# starts in alter ego form), as CardTemplate.get_max_hand_size
static func starting_hand_size(hero_id: String) -> int:
	var ae = cfc.get_card_by_id(alter_ego_id(hero_id))
	var card = ae if ae else cfc.get_card_by_id(hero_id)
	if !card:
		return 0
	var hand = int(card.get("hand_size", 0) if card.get("hand_size") != null else 0)
	var max_hand = int(card.get("max_hand_size", 0) if card.get("max_hand_size") != null else 0)
	if max_hand:
		hand = int(min(max_hand, hand))
	return hand

# the hero's own cards (its set), the identity cards left out
static func hero_signature_cards(hero_id: String) -> Array:
	var hero = cfc.get_card_by_id(hero_id)
	if !hero:
		return []
	var set_code = str(hero.get("card_set_code", "")).to_lower()
	var result = []
	for card in cfc.cards_by_set.get(set_code, []):
		var type = str(card.get("type_code", ""))
		if type in ["hero", "alter_ego"]:
			continue
		result.append(card["_code"])
	return result

# ---------------------------------------------------------------- scenarios

# every scenario the team selection can load (a villain found), sorted by name
static func all_scenarios() -> Array:
	var key = "scenarios_" + TranslationServer.get_locale()
	if _cache.has(key):
		return _cache[key].duplicate()
	if !ScenarioDeckData.all_scenarios:
		ScenarioDeckData._load_card_scenarios()
	var names = {}
	var ids = []
	for scenario_id in ScenarioDeckData.all_scenarios:
		if scenario_id in ids:
			continue
		if !ScenarioDeckData.get_first_villain_from_scheme(scenario_id):
			continue
		ids.append(scenario_id)
		names[scenario_id] = scenario_name(scenario_id).to_lower() + " " + scenario_id
	ids.sort_custom(_Sorter.new(names), "by_key")
	_cache[key] = ids
	return ids.duplicate()

static func scenario_villain_id(scenario_id: String) -> String:
	var villain = ScenarioDeckData.get_first_villain_from_scheme(scenario_id)
	return villain["_code"] if villain else ""

static func scenario_name(scenario_id: String) -> String:
	var display_name = tr_static(ScenarioDeckData.get_scenario_display_name(scenario_id))
	if display_name:
		return display_name
	var villain_id = scenario_villain_id(scenario_id)
	if villain_id:
		return str(WCUtils.get_translated_property(villain_id, "shortname"))
	return str(WCUtils.get_translated_property(scenario_id, "shortname"))

static func tr_static(text) -> String:
	if !text:
		return ""
	return TranslationServer.translate(str(text))

# villain stages / main scheme stages / encounter sets, as the scenario data
# lists them (no random choice: the recommended modular sets are the
# "modular_default" list)
static func scenario_details(scenario_id: String) -> Dictionary:
	var villains = []
	for group in ScenarioDeckData.get_villain_id_groups_from_scheme(scenario_id):
		for id in group:
			if !(id in villains):
				villains.append(id)
	var schemes = []
	for card in ScenarioDeckData.get_schemes(scenario_id):
		if typeof(card) == TYPE_DICTIONARY and card.get("_code") and !(card["_code"] in schemes):
			schemes.append(card["_code"])
	var expert_villains = []
	for group in ScenarioDeckData.get_villain_id_groups_from_scheme(scenario_id, true):
		for id in group:
			if !(id in expert_villains):
				expert_villains.append(id)
	return {
		"villains": villains,
		"expert_villains": expert_villains,
		"schemes": schemes,
		"encounter_sets": ScenarioDeckData.get_array_data(scenario_id, "encounter_sets"),
		"modular_default": ScenarioDeckData.get_array_data(scenario_id, "modular_default"),
		"modular_rules": ScenarioDeckData.get_dict_data(scenario_id, "modular_rules"),
		"options": ScenarioDeckData.get_scenario_options(scenario_id),
		# the game has one difficulty switch (Expert) for every scenario
		"difficulties": ["standard", "expert"],
	}

# ------------------------------------------------------------ content state

# type: "hero" / "scenario" / "card"
# owned: the player has it for good (progress.json)
# usable: can be picked for a battle now (single player: owned or the
#   developer "allow all"; network games: every hero / villain, as before;
#   cards: the ownership rule is not enforced yet -> every card)
# reason: why it is usable / not
# the collection shows the player's own progress whatever the last game was
# (gameData.is_multiplayer_game stays as the last game left it): no
# "network game" state there
static func set_progress_view(enabled: bool) -> void:
	_cache["progress_view"] = enabled

static func content_state(type: String, content_id: String) -> Dictionary:
	var p = cfc.progression
	var owned = false
	var usable = true
	var dev_allowed = false
	var reason = ""
	match type:
		"hero":
			owned = p.is_hero_unlocked(content_id)
			dev_allowed = p.dev_get_allow_all().get("heroes", false)
		"scenario":
			owned = p.is_scenario_unlocked(content_id)
			dev_allowed = p.dev_get_allow_all().get("scenarios", false)
		"card":
			owned = p.is_card_owned(content_id)
			dev_allowed = p.dev_get_allow_all().get("cards", false)
	var enforced = ownership_enforced()
	if type == "card":
		usable = p.can_use_card_in_battle(content_id)
		if owned:
			reason = "owned"
		elif !enforced:
			reason = "ownership_not_enforced"
		elif dev_allowed:
			reason = "developer_temporary"
		else:
			reason = "not_owned"
	elif !cfc.is_adventure_mode() and !_cache.get("progress_view", false):
		usable = true
		reason = "network_game"
	elif owned:
		reason = "owned"
	elif dev_allowed:
		usable = true
		reason = "developer_temporary"
	else:
		usable = false
		reason = "locked"
	var info = p.get_unlock_info(type, content_id)
	return {
		"type": type, "id": content_id,
		"owned": owned, "usable": usable, "reason": reason,
		"developer_temporary": dev_allowed and !owned,
		"has_condition": info.get("has_condition", false),
		"challenges": info.get("challenges", []),
		"initial": info.get("initial", false),
		"unlock_mode": p.get_unlock_mode(),
		"ownership_enforced": enforced,
	}

static func ownership_enforced() -> bool:
	var p = cfc.progression
	return p.definitions != null and bool(p.definitions.ownership_enforced)

# how the content can be obtained, in facts only (no invented condition)
static func unlock_explanation(type: String, content_id: String) -> Array:
	var state = content_state(type, content_id)
	var lines = []
	if state["owned"]:
		lines.append(TranslationServer.translate("Unlocked."))
	if state["developer_temporary"]:
		lines.append(TranslationServer.translate("Temporarily allowed by the developer tools (not unlocked)."))
	if state["owned"]:
		return lines
	if type == "card":
		if !state["ownership_enforced"]:
			lines.append(TranslationServer.translate("Card ownership is not enforced yet: every card can be used in decks and battles."))
		if !state["has_condition"]:
			lines.append(TranslationServer.translate("No individual unlock condition is set yet."))
		return lines
	if state["has_condition"]:
		return lines
	if state["unlock_mode"] == "legacy_adventure":
		if type == "hero":
			lines.append(TranslationServer.translate("Can be obtained through the existing victory-based unlocks (a random hero after a victory)."))
		else:
			lines.append(TranslationServer.translate("Can be obtained through the existing victory-based unlocks (the next villain after defeating one)."))
	lines.append(TranslationServer.translate("No individual unlock condition is set yet."))
	return lines

# --------------------------------------------------------------- records

# the play records of a hero: games / wins / losses since the progress data
# exists, the victories imported from the former Adventure Mode (their
# losses were never recorded) told apart
static func hero_records(hero_id: String) -> Dictionary:
	var p = cfc.progression
	var stats = p.store.data.get("stats", {}).get("heroes", {}).get(hero_id, {})
	var imported = _legacy_value("hero_victories", [hero_id])
	return {
		"recorded": !stats.empty(),
		"games": int(stats.get("games", 0)),
		"wins": int(stats.get("wins", 0)),
		"losses": int(stats.get("losses", 0)),
		"imported_wins": imported,
	}

# scenario records: legacy ids may lack the scheme card "a"
static func scenario_records(scenario_id: String) -> Dictionary:
	var p = cfc.progression
	var all_stats = p.store.data.get("stats", {}).get("scenarios", {})
	var keys = [scenario_id]
	if scenario_id.ends_with("a"):
		keys.append(scenario_id.substr(0, scenario_id.length() - 1))
	var games = 0
	var wins = 0
	var losses = 0
	var recorded = false
	for k in keys:
		if all_stats.has(k):
			recorded = true
			games += int(all_stats[k].get("games", 0))
			wins += int(all_stats[k].get("wins", 0))
			losses += int(all_stats[k].get("losses", 0))
	return {
		"recorded": recorded, "games": games, "wins": wins, "losses": losses,
		"imported_wins": _legacy_value("villain_defeats", keys),
		# per difficulty victories of one villain: not collected (the
		# records have one list per difficulty for every scenario together)
		"by_difficulty_collected": false,
	}

static func _legacy_value(key: String, ids: Array) -> int:
	var legacy = cfc.progression.store.data.get("migration", {}).get("from_settings", {}).get("legacy_values", {})
	var values = legacy.get(key, {})
	var n = 0
	if typeof(values) == TYPE_DICTIONARY:
		for id in ids:
			n += int(values.get(id, 0))
	return n

# ------------------------------------------------------------------- cards

# the player cards of the collection (and the deck editor's source): the
# player card types, no encounter / campaign card, no linked card (they come
# with their card), one entry per card: a reprint (duplicate_of_code, same
# card) is listed under its original, never counted twice. Hero cards (a
# hero's own set) included: "hero_id" tells whose.
static func player_cards() -> Array:
	if _cache.has("player_cards"):
		return _cache["player_cards"]
	var ids = []
	for card_id in cfc.card_definitions:
		var card = cfc.card_definitions[card_id]
		if !is_player_card(card):
			continue
		var original = str(card.get("duplicate_of_code", ""))
		if original and cfc.card_definitions.has(original) and !card.get("alternate_art", false):
			continue
		ids.append(card_id)
	ids.sort()
	_cache["player_cards"] = ids
	return ids

# allow_linked: a linked card (the other side of a card, e.g. Phoenix Force)
# is in some decks; the battle sets it aside. The lists leave it out.
static func is_player_card(card, allow_linked: bool = false) -> bool:
	if !card:
		return false
	if !(str(card.get("type_code", "")) in PLAYER_CARD_TYPES):
		return false
	if str(card.get("faction_code", "")) in NOT_PLAYER_FACTIONS:
		return false
	if !allow_linked and (card.get("linked_to_code", "") or card.get("linked_to", "")):
		return false
	var set_type = str(card.get("card_set_type_name_code", ""))
	if set_type and set_type != "hero":
		return false
	return true

# the hero whose set the card belongs to ("" for an aspect / basic card)
static func card_hero_id(card_id: String) -> String:
	var map = _hero_by_set()
	var card = cfc.get_card_by_id(card_id)
	if !card or str(card.get("card_set_type_name_code", "")) != "hero":
		return ""
	return map.get(str(card.get("card_set_code", "")).to_lower(), "")

static func _hero_by_set() -> Dictionary:
	if _cache.has("hero_by_set"):
		return _cache["hero_by_set"]
	var map = {}
	for hero_id in all_heroes():
		var card = cfc.get_card_by_id(hero_id)
		map[str(card.get("card_set_code", "")).to_lower()] = hero_id
	_cache["hero_by_set"] = map
	return map

# the same card printed elsewhere (other pack)
static func card_reprints(card_id: String) -> Array:
	var card = cfc.get_card_by_id(card_id)
	if !card:
		return []
	var result = []
	var original = str(card.get("duplicate_of_code", ""))
	if original and original != card_id:
		result.append(original)
	if typeof(card.get("duplicated_by")) == TYPE_ARRAY:
		for id in card["duplicated_by"]:
			if !(id in result) and id != card_id:
				result.append(id)
	for id in cfc.reverse_duplicates.get(card_id, []):
		if !(id in result) and id != card_id:
			result.append(id)
	return result

# packs where the card (or a reprint of it) is printed
static func card_packs(card_id: String) -> Array:
	var result = []
	for id in [card_id] + card_reprints(card_id):
		var card = cfc.get_card_by_id(id)
		if card and card.get("pack_name") and !(card["pack_name"] in result):
			result.append(card["pack_name"])
	return result

# cost bucket of the statistics: "0".."5", "6+", "X" (the card data writes
# an X cost as -1), or "-" (no printed cost: resources, cards that come into
# play another way). Never 0 for an unknown or X cost.
static func cost_bucket(card) -> String:
	var cost = card.get("cost", card.get("Cost", null))
	if cost == null:
		return "-"
	if typeof(cost) == TYPE_STRING:
		if cost.strip_edges().to_upper() == "X":
			return "X"
		if !cost.is_valid_integer():
			return "-"
		cost = int(cost)
	if !(typeof(cost) in [TYPE_INT, TYPE_REAL]):
		return "-"
	if int(cost) < 0:
		return "X"
	return "6+" if int(cost) >= 6 else str(int(cost))

const COST_BUCKETS := ["0", "1", "2", "3", "4", "5", "6+", "X", "-"]

# ------------------------------------------------------------------ search

# case / spaces ignored; the current language name, the English name, the
# alter ego name (heroes), the subname / traits, the card text (full_text)
static func normalize(text) -> String:
	return str(text).strip_edges().to_lower()

static func card_matches(card_id: String, query: String, full_text: bool = true) -> bool:
	var q = normalize(query)
	if !q:
		return true
	var card = cfc.get_card_by_id(card_id)
	if !card:
		return false
	var fields = [WCUtils.get_translated_property(card_id, "Name"), card.get("Name", ""),
			card.get("real_name", ""), card.get("subname", ""), card.get("traits", "")]
	if full_text:
		fields += [WCUtils.get_translated_property(card_id, "text"), card.get("real_text", ""), card.get("text", "")]
	for f in fields:
		if f and q in normalize(f):
			return true
	return false

static func hero_matches(hero_id: String, query: String) -> bool:
	var q = normalize(query)
	if !q:
		return true
	var ae = alter_ego_id(hero_id)
	for f in [hero_name(hero_id), cfc.get_card_by_id(hero_id).get("Name", ""),
			alter_ego_name(hero_id), cfc.get_card_by_id(ae).get("Name", "") if ae else ""]:
		if f and q in normalize(f):
			return true
	return false

static func scenario_matches(scenario_id: String, query: String) -> bool:
	var q = normalize(query)
	if !q:
		return true
	var villain_id = scenario_villain_id(scenario_id)
	var fields = [scenario_name(scenario_id), ScenarioDeckData.get_scenario_display_name(scenario_id)]
	if villain_id:
		fields += [WCUtils.get_translated_property(villain_id, "shortname"), cfc.get_card_by_id(villain_id).get("Name", "")]
	for f in fields:
		if f and q in normalize(f):
			return true
	return false

# --------------------------------------------------------------- textures

# a card picture, null when the image is missing (never downloaded here).
# keep: the game's texture cache (kept for the session; few pictures such as
# heroes / villains). Long lists (card collection pages) pass false: the
# caller keeps the picture only while it is shown.
static func card_texture(card_id: String, keep: bool = true) -> Texture:
	if !card_id or cfc.get_setting("disable_card_images"):
		return null
	var filename = cfc.get_display_img_filename(card_id)
	if !filename or (!File.new().file_exists(filename) and !ResourceLoader.exists(filename)):
		return null
	if keep:
		return cfc.get_external_texture(filename)
	return cfc.get_external_texture_no_cache(filename)
