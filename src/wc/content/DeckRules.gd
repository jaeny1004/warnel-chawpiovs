#
# DeckRules: deck validation and statistics shared by the deck editor, the
# deck details of the team selection and the battle launch check.
# docs/DECK_SYSTEM.md
#
# The rules are the ones the deck editor already checked
# (DeckEdit.final_rules_check_error, WCUtils.can_add_card_to_deck), in one
# place, with a result per kind:
#   data_errors      the deck cannot be read / used (missing card, bad data)
#   errors           a clear deck building rule is broken (blocks a battle)
#   warnings         maybe not as intended, never blocks
#   unverified_rules special rules of a hero this check does not verify
#   ownership        a separate result (cards not owned); blocks only when
#                    the ownership rule is enforced (not now)
# The deck itself is never changed.
#
extends Reference

const Catalog = preload("res://src/wc/content/ContentCatalog.gd")

const MIN_CARDS := 40
const MAX_CARDS := 50
const DEFAULT_LIMIT := 3

static func _t(text: String) -> String:
	return TranslationServer.translate(text)

static func _issue(code: String, message: String, cards: Array = []) -> Dictionary:
	return {"code": code, "message": message, "cards": cards}

static func hero_id_of(deck: Dictionary) -> String:
	return str(deck.get("hero_code", deck.get("investigator_code", "")))

# deck: a deck dictionary (as saved, or the deck editor's copy, which also
# holds the hero card in its slots)
static func validate(deck) -> Dictionary:
	var result = {
		"rules_checked": true,
		"rules_valid": true,
		"data_valid": true,
		"data_errors": [],
		"errors": [],
		"warnings": [],
		"unverified_rules": [],
		"ownership_enforced": Catalog.ownership_enforced(),
		"missing_cards": [],
		"ownership_ok": true,
		"stats": {},
	}
	if typeof(deck) != TYPE_DICTIONARY or typeof(deck.get("slots")) != TYPE_DICTIONARY:
		result["data_errors"].append(_issue("bad_data", _t("The deck data is damaged (no card list).")))
		return _finish(result)
	var hero_id = hero_id_of(deck)
	var hero = cfc.get_card_by_id(hero_id) if hero_id else {}
	if !hero or str(hero.get("type_code", "")) != "hero":
		result["data_errors"].append(_issue("unknown_hero", _t("The deck's hero is not in the card database."), [hero_id]))
		return _finish(result)
	var hero_set = str(hero.get("card_set_code", "")).to_lower()
	var requirements = hero.get("deck_requirements", {})
	if typeof(requirements) == TYPE_ARRAY:
		requirements = requirements[0] if requirements else {}
	if typeof(requirements) != TYPE_DICTIONARY:
		requirements = {}
	var aspects_allowed = int(requirements.get("aspects", 1))
	var hero_limit = int(requirements.get("limit", 0))
	var excluded_types = []
	for option in hero.get("deck_options", []):
		if typeof(option) != TYPE_DICTIONARY:
			continue
		excluded_types += option.get("type", [])
		result["unverified_rules"].append(_issue("deck_option",
				_t("Special deck building rule of this hero, not checked here:") + " " + _describe_option(option)))

	var slots = deck["slots"]
	var missing = []
	var counted = {}   # card id -> quantity (main deck, identity / permanent out)
	var by_group = {}  # original card id (reprints together) -> quantity
	var starting = []
	var other_hero = []
	var not_player = []
	var bad_quantity = []
	for card_id in slots:
		var q = slots[card_id]
		if !(typeof(q) in [TYPE_INT, TYPE_REAL]) or int(q) != q or int(q) < 1:
			bad_quantity.append(str(card_id))
			continue
		q = int(q)
		var card = cfc.card_definitions.get(card_id, {})
		if !card:
			missing.append(str(card_id))
			continue
		var type = str(card.get("type_code", ""))
		if type in ["hero", "alter_ego"]:
			continue
		if !Catalog.is_player_card(card, true):
			#encounter / campaign cards are not deck cards
			not_player.append(card_id)
			continue
		var set_type = str(card.get("card_set_type_name_code", ""))
		if set_type == "hero" and str(card.get("card_set_code", "")).to_lower() != hero_set:
			other_hero.append(card_id)
		if card.get("permanent", false):
			continue
		counted[card_id] = q
		if card.get("starting", false):
			starting.append(card_id)
		var group = str(card.get("duplicate_of_code", ""))
		if !group or !cfc.card_definitions.has(group):
			group = card_id
		by_group[group] = by_group.get(group, 0) + q
	if missing:
		result["data_errors"].append(_issue("missing_cards", _t("Some cards are not in the card database."), missing))
	if bad_quantity:
		result["data_errors"].append(_issue("bad_quantity", _t("Some card quantities are invalid."), bad_quantity))
	if not_player:
		result["errors"].append(_issue("not_player_card", _t("Some cards cannot be put in a player deck."), not_player))
	if other_hero:
		result["errors"].append(_issue("other_hero_card", _t("Some cards belong to another hero."), other_hero))

	var total = 0
	for card_id in counted:
		total += counted[card_id]
	if total < MIN_CARDS:
		result["errors"].append(_issue("too_few", _t("Fewer than 40 cards (permanent and identity cards are not counted).")))
	elif total > MAX_CARDS:
		result["errors"].append(_issue("too_many", _t("More than 50 cards (permanent and identity cards are not counted).")))

	#copies: each card's own deck limit (the card data), the hero's limit
	#(deck_requirements), 3 otherwise; reprints counted together; the hero's
	#own cards come as a set (their quantities are the set's)
	var over = []
	for group in by_group:
		var card = cfc.get_card_by_id(group)
		if str(card.get("card_set_type_name_code", "")) == "hero":
			continue
		var limit = DEFAULT_LIMIT
		if card.get("deck_limit") != null and int(card["deck_limit"]) > 0:
			limit = int(card["deck_limit"])
		if hero_limit:
			limit = int(min(limit, hero_limit))
		var text = str(card.get("real_text", "")).to_lower()
		if "max 1 per deck" in text:
			limit = 1
		elif "max 2 per deck" in text:
			limit = int(min(limit, 2))
		if by_group[group] > limit:
			over.append(group)
	if over:
		result["errors"].append(_issue("too_many_copies", _t("Some cards have more copies than allowed."), over))
	if starting.size() > 1:
		result["errors"].append(_issue("starting", _t("Only one card with Starting is allowed."), starting))

	var aspects = aspects_of(deck, excluded_types)
	if aspects.size() > aspects_allowed:
		result["errors"].append(_issue("too_many_aspects",
				_t("More aspects than this hero allows:") + " " + str(aspects.size()) + " / " + str(aspects_allowed), aspects.keys()))
	elif aspects.size() < aspects_allowed:
		result["warnings"].append(_issue("few_aspects",
				_t("Fewer aspects than this hero can use:") + " " + str(aspects.size()) + " / " + str(aspects_allowed), aspects.keys()))

	#the hero's own cards: the set as printed
	var kit = HeroDeckData.get_hero_base_deck(hero_id).get("slots", {})
	var kit_diff = []
	for card_id in kit:
		#the back side of a double-sided card (12345b / 12345c, front 12345a
		#or 12345): decks list
		#the front side only
		if _is_back_side(card_id):
			continue
		var have = 0
		for id in [card_id] + Catalog.card_reprints(card_id):
			have += int(slots.get(id, 0)) if typeof(slots.get(id, 0)) in [TYPE_INT, TYPE_REAL] else 0
		if have != int(kit[card_id]):
			kit_diff.append(card_id)
	if kit_diff:
		result["warnings"].append(_issue("hero_kit", _t("The hero's own cards differ from the hero's set."), kit_diff))

	#ownership (separate): not enforced now, shown only
	for card_id in counted:
		if !cfc.progression.is_card_owned(card_id):
			result["missing_cards"].append(card_id)
	result["ownership_ok"] = !result["ownership_enforced"] or result["missing_cards"].empty() \
			or cfc.progression.dev_get_allow_all().get("cards", false)
	result["stats"] = stats(deck)
	return _finish(result)

static func _is_back_side(card_id: String) -> bool:
	var last = card_id.right(card_id.length() - 1)
	if !(last in ["b", "c", "d", "e"]):
		return false
	var base = card_id.left(card_id.length() - 1)
	#front: 12345a, or 12345 (a double-sided card printed without "a")
	return cfc.card_definitions.has(base + "a") or cfc.card_definitions.has(base)

static func _finish(result: Dictionary) -> Dictionary:
	result["data_valid"] = result["data_errors"].empty()
	result["rules_valid"] = result["data_valid"] and result["errors"].empty()
	result["can_start_battle"] = result["rules_valid"] and result.get("ownership_ok", true)
	return result

static func _describe_option(option: Dictionary) -> String:
	var parts = []
	for key in ["type", "trait", "limit", "name_limit", "use_deck_limit"]:
		if option.has(key):
			parts.append(key + ": " + str(option[key]))
	return ", ".join(PoolStringArray(parts)) if parts else str(option)

# aspect -> quantity (basic and hero cards out, the types a hero's special
# rule allows from any aspect out, as the deck editor counted)
static func aspects_of(deck: Dictionary, excluded_types: Array = []) -> Dictionary:
	var result = {}
	var slots = deck.get("slots", {})
	for card_id in slots:
		var card = cfc.card_definitions.get(card_id, {})
		if !card:
			continue
		var aspect = str(card.get("faction_code", ""))
		if aspect in ["basic", "hero", "encounter", "campaign", ""]:
			continue
		if str(card.get("card_set_type_name_code", "")) == "hero":
			continue
		if str(card.get("type_code", "")) in excluded_types:
			continue
		result[aspect] = result.get(aspect, 0) + int(slots[card_id]) if typeof(slots[card_id]) in [TYPE_INT, TYPE_REAL] else 0
	return result

# the deck's main aspect(s), for display ("basic" when none)
static func deck_aspects(deck: Dictionary) -> Array:
	var hero = cfc.get_card_by_id(hero_id_of(deck))
	var excluded = []
	if hero:
		for option in hero.get("deck_options", []):
			if typeof(option) == TYPE_DICTIONARY:
				excluded += option.get("type", [])
	var a = aspects_of(deck, excluded).keys()
	a.sort()
	return a

# statistics by quantity (not by distinct cards); identity cards out,
# permanent cards apart
static func stats(deck) -> Dictionary:
	var result = {"total": 0, "permanent": 0, "distinct": 0, "hero_cards": 0,
			"by_type": {}, "by_aspect": {}, "by_cost": {}, "not_owned": 0, "unknown_cards": 0}
	for b in Catalog.COST_BUCKETS:
		result["by_cost"][b] = 0
	if typeof(deck) != TYPE_DICTIONARY:
		return result
	var slots = deck.get("slots", {})
	if typeof(slots) != TYPE_DICTIONARY:
		return result
	for card_id in slots:
		var q = slots[card_id]
		if !(typeof(q) in [TYPE_INT, TYPE_REAL]) or int(q) < 1:
			continue
		q = int(q)
		var card = cfc.card_definitions.get(card_id, {})
		if !card:
			result["unknown_cards"] += q
			continue
		var type = str(card.get("type_code", ""))
		if type in ["hero", "alter_ego"]:
			continue
		if card.get("permanent", false):
			result["permanent"] += q
			continue
		result["total"] += q
		result["distinct"] += 1
		result["by_type"][type] = result["by_type"].get(type, 0) + q
		var aspect = str(card.get("faction_code", ""))
		if str(card.get("card_set_type_name_code", "")) == "hero":
			aspect = "hero"
			result["hero_cards"] += q
		result["by_aspect"][aspect] = result["by_aspect"].get(aspect, 0) + q
		var bucket = Catalog.cost_bucket(card)
		result["by_cost"][bucket] = result["by_cost"].get(bucket, 0) + q
		if !cfc.progression.is_card_owned(card_id):
			result["not_owned"] += q
	return result

# all the messages, one per line (the deck editor's save dialog)
static func describe(result: Dictionary, include_warnings: bool = true) -> String:
	var lines = []
	for key in ["data_errors", "errors"]:
		for issue in result.get(key, []):
			lines.append(issue["message"])
	if include_warnings:
		for issue in result.get("warnings", []):
			lines.append(_t("Warning:") + " " + issue["message"])
	return "\n".join(PoolStringArray(lines))

# where the deck comes from: "built_in" (copied from the game's res://Decks),
# "user" (created in the editor), "imported" (MarvelCDB download / other)
static func deck_origin(deck: Dictionary) -> String:
	var path = str(deck.get("filepath", ""))
	if path.find("local_") >= 0:
		return "user"
	if cfc.res_deck_ids.has(str(deck.get("id", ""))):
		return "built_in"
	return "imported"
