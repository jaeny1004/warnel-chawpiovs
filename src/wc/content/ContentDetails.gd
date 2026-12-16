#
# ContentDetails: the detail views of a hero, a scenario, a card and a
# challenge, built into any container. The team selection (popups) and the
# collection (side panel) use the same views, so the states read the same
# everywhere. Read only: nothing here changes the progress.
#
extends Reference

const Catalog = preload("res://src/wc/content/ContentCatalog.gd")
const UI = preload("res://src/wc/content/ContentUI.gd")
const Rules = preload("res://src/wc/content/DeckRules.gd")

const METRIC_NAMES := {
	"games_completed": "Games played",
	"games_won": "Games won",
	"games_lost": "Games lost",
	"event_cards_played": "Event cards played",
	"ally_cards_played": "Ally cards played",
	"upgrade_cards_played": "Upgrade cards played",
	"support_cards_played": "Support cards played",
	"damage_dealt": "Damage dealt",
	"threat_removed": "Threat removed",
	"max_attack_damage": "Damage of one attack",
	"hero_games": "Games with a hero",
	"hero_wins": "Victories with a hero",
	"hero_losses": "Defeats with a hero",
	"scenario_games": "Games against a villain",
	"scenario_wins": "Victories against a villain",
	"scenario_losses": "Defeats against a villain",
	"difficulty_games": "Games in a difficulty",
	"difficulty_wins": "Victories in a difficulty",
	"difficulty_losses": "Defeats in a difficulty",
	"distinct_scenarios_won": "Different villains defeated",
}

const STAT_NAMES := [["health", "CONTENT_HEALTH"], ["attack", "Attack"], ["thwart", "Thwart"],
		["defense", "Defense"], ["recover", "Recover"], ["hand_size", "Hand size (alter ego)"],
		["hand_size_hero", "Hand size (hero)"]]

static func t(text: String) -> String:
	return TranslationServer.translate(text)

static func _row(box: Container, text: String, size: int = 20, color = null) -> Label:
	var l = UI.label(text, size, color, true)
	box.add_child(l)
	return l

const UI44 = preload("res://src/wc/ui/UI44.gd")

#"Type:" (gold, the title font) | value (body font, wraps)
static func _info_row(grid: GridContainer, caption: String, value: String) -> void:
	var c = Label.new()
	c.text = caption.trim_suffix(":").trim_suffix(" :")
	c.add_font_override("font", UI44.title_font(21))
	c.add_color_override("font_color", UI44.GOLD)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(c)
	var v = UI.label(value, 21, null, true)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(v)

static func _section(box: Container, text: String) -> void:
	var l = UI.title(text, 30)
	l.add_color_override("font_color", UI.COLOR_GOLD)
	box.add_child(l)

static func _state_row(box: Container, state: Dictionary) -> void:
	_row(box, UI.state_text(state), 22, UI.state_color(state))

static func _thumbs(box: Container, ids: Array, size: Vector2, keep: bool = true) -> HFlowContainer:
	var flow = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in ids:
		flow.add_child(UI.card_thumb(id, size, keep))
	box.add_child(flow)
	return flow

# ------------------------------------------------------------------ hero

static func fill_hero(box: Container, hero_id: String) -> void:
	UI.clear(box)
	var state = Catalog.content_state("hero", hero_id)
	_row(box, Catalog.hero_display_name(hero_id), 30)
	_state_row(box, state)
	var top = HBoxContainer.new()
	top.add_constant_override("separation", 16)
	box.add_child(top)
	var ae = Catalog.alter_ego_id(hero_id)
	top.add_child(UI.card_thumb(hero_id, Vector2(250, 350)))
	if ae:
		top.add_child(UI.card_thumb(ae, Vector2(250, 350)))
	#the stats under the pictures (fits the narrow collection panel too)
	var stats_box = HFlowContainer.new()
	stats_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(stats_box)
	var stats = Catalog.hero_stats(hero_id)
	for pair in STAT_NAMES:
		if stats.has(pair[0]):
			var l = UI.label(t(pair[1]) + ": " + str(stats[pair[0]]) + "    ", 20)
			stats_box.add_child(l)
	_section(box, t("CONTENT_RECORDS"))
	_records(box, Catalog.hero_records(hero_id))
	_section(box, t("How to unlock"))
	_unlock(box, "hero", hero_id, state)
	_section(box, t("Hero cards"))
	_row(box, t("Viewing the cards does not unlock them."), 18, UI.COLOR_MUTED)
	_thumbs(box, Catalog.hero_signature_cards(hero_id), Vector2(150, 210), false)

static func _records(box: Container, rec: Dictionary) -> void:
	if !rec["recorded"]:
		_row(box, t("No battle recorded yet."), 20, UI.COLOR_MUTED)
		return
	_row(box, t("Games: %d   Victories: %d   Defeats: %d") % [rec["games"], rec["wins"], rec["losses"]], 20)
	if rec.get("imported_wins", 0):
		_row(box, t("Includes %d victories imported from the previous version (their defeats were not recorded).") % rec["imported_wins"], 18, UI.COLOR_MUTED)

static func _unlock(box: Container, type: String, id: String, state: Dictionary) -> void:
	for line in Catalog.unlock_explanation(type, id):
		_row(box, line, 20)
	for progress in state.get("challenges", []):
		if !progress.get("enabled", false) and !cfc.progression.dev_is_available():
			continue
		var panel = VBoxContainer.new()
		box.add_child(panel)
		fill_challenge(panel, progress)

# -------------------------------------------------------------- scenario

static func fill_scenario(box: Container, scenario_id: String) -> void:
	UI.clear(box)
	var state = Catalog.content_state("scenario", scenario_id)
	var details = Catalog.scenario_details(scenario_id)
	_row(box, Catalog.scenario_name(scenario_id), 30)
	_state_row(box, state)
	_section(box, t("Villain"))
	_thumbs(box, details["villains"], Vector2(200, 280))
	_section(box, t("Main scheme"))
	_thumbs(box, details["schemes"], Vector2(280, 200))
	_section(box, t("Encounter sets"))
	if details["encounter_sets"]:
		_row(box, ", ".join(PoolStringArray(details["encounter_sets"])), 20)
	if details["modular_default"]:
		_row(box, t("Recommended modular sets:") + " " + ", ".join(PoolStringArray(details["modular_default"])), 20)
	_row(box, t("Difficulty: Standard, Expert"), 20)
	var option_names = []
	for o in details["options"]:
		if typeof(o) == TYPE_DICTIONARY:
			option_names.append(t(str(o.get("display_name", o.get("name", "")))))
	if option_names:
		_row(box, t("Scenario options:") + " " + ", ".join(PoolStringArray(option_names)), 20)
	_section(box, t("CONTENT_RECORDS"))
	var rec = Catalog.scenario_records(scenario_id)
	_records(box, rec)
	_row(box, t("Victories by difficulty against this villain are not recorded."), 18, UI.COLOR_MUTED)
	_section(box, t("How to unlock"))
	_unlock(box, "scenario", scenario_id, state)

# ------------------------------------------------------------------ card

static func fill_card(box: Container, card_id: String) -> void:
	UI.clear(box)
	var card = cfc.get_card_by_id(card_id)
	if !card:
		_row(box, t("Some cards are not in the card database.") + " " + card_id, 20, UI.COLOR_ERROR)
		return
	#UI 4-4-1: a bigger card picture, the information under it in a larger
	#font (collection detail panel)
	var name_label = _row(box, str(WCUtils.get_translated_property(card_id, "Name")), 32)
	name_label.add_font_override("font", UI44.heavy_font(32, UI44.IVORY))
	var state = Catalog.content_state("card", card_id)
	_state_row(box, state)
	var horizontal = card.get("_horizontal", false)
	var pic_row = CenterContainer.new()
	pic_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(pic_row)
	pic_row.add_child(UI.card_thumb(card_id, Vector2(470, 336) if horizontal else Vector2(336, 470), false))
	var info = GridContainer.new()
	info.columns = 2
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_constant_override("hseparation", 14)
	info.add_constant_override("vseparation", 4)
	box.add_child(info)
	_info_row(info, t("Type:"), str(card.get("type_name", card.get("type_code", ""))))
	_info_row(info, t("Cost:"), Catalog.cost_bucket(card))
	_info_row(info, t("Aspect:"), str(card.get("faction_name", card.get("faction_code", ""))))
	var hero = Catalog.card_hero_id(card_id)
	if hero:
		_info_row(info, t("Hero:"), Catalog.hero_display_name(hero))
	if card.get("traits"):
		_info_row(info, t("Traits:"), str(card["traits"]))
	_info_row(info, t("Pack:"), ", ".join(PoolStringArray(Catalog.card_packs(card_id))))
	var reprints = Catalog.card_reprints(card_id)
	if reprints:
		_row(box, t("Also printed as:") + " " + ", ".join(PoolStringArray(reprints)), 19, UI.COLOR_MUTED)
	_section(box, t("How to unlock"))
	_unlock(box, "card", card_id, state)

# ------------------------------------------------------------- challenge

static func challenge_title(progress: Dictionary) -> String:
	var key = str(progress.get("title_key", ""))
	var text = t(key) if key else ""
	return text if text and text != key else (key if key else str(progress.get("id", "")))

static func fill_challenge(box: Container, progress: Dictionary) -> void:
	var title = challenge_title(progress)
	var done = progress.get("completed", false)
	_row(box, ("● " if done else "") + title, 24, UI.COLOR_OK if done else null)
	var desc_key = str(progress.get("description_key", ""))
	if desc_key and t(desc_key) != desc_key:
		_row(box, t(desc_key), 18, UI.COLOR_MUTED)
	if !progress.get("enabled", true):
		_row(box, t("Disabled: the condition has errors.") + " " + str(progress.get("errors", [])), 18, UI.COLOR_ERROR)
		return
	if done:
		var at = int(progress.get("completed_at", 0))
		_row(box, t("CONTENT_COMPLETED") + ((" - " + _date(at)) if at else ""), 18, UI.COLOR_OK)
	var c = cfc.progression.definitions.get_challenge(str(progress.get("id", ""))).get("condition", {}) \
			if cfc.progression.definitions else {}
	_condition(box, c, progress.get("progress", {}), 0, done)
	var rewards = progress.get("rewards", [])
	if rewards:
		_row(box, t("Rewards:"), 20)
		var flow = HFlowContainer.new()
		box.add_child(flow)
		for r in rewards:
			_reward(flow, r)

static func _date(unix: int) -> String:
	var d = OS.get_datetime_from_unix_time(unix)
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]

# one line per condition; numbers only where the records have them (a
# condition of one battle is checked when a battle ends: no fake progress)
static func _condition(box: Container, c, p, depth: int, done: bool) -> void:
	if typeof(c) != TYPE_DICTIONARY:
		return
	if typeof(p) != TYPE_DICTIONARY:
		p = {}
	var indent = "    ".repeat(depth)
	var type = str(c.get("type", ""))
	var met = p.get("met", false)
	var mark = "● " if met else "○ "
	match type:
		"all", "any":
			var head = t("All of these:") if type == "all" else t("One of these:")
			_row(box, indent + head, 20)
			var parts = p.get("parts", [])
			var children = c.get("conditions", [])
			for i in children.size():
				_condition(box, children[i], parts[i] if i < parts.size() else {}, depth + 1, done)
		"counter":
			var metric = str(c.get("metric", ""))
			var name = t(METRIC_NAMES.get(metric, metric))
			var key = str(c.get("key", ""))
			if key:
				name += " (" + _content_name(metric, key) + ")"
			if c.get("hero"):
				name += " - " + Catalog.hero_name(str(c["hero"]))
			var target = int(c.get("target", 0))
			if str(c.get("scope", "")) == "battle":
				_row(box, indent + mark + name + " " + str(target) + " " + t("in one battle"), 20)
				_row(box, indent + "    " + t("Checked when a battle ends."), 16, UI.COLOR_MUTED)
			else:
				var current = int(p.get("current", 0))
				_row(box, indent + mark + name + ": " + str(min(current, target) if !done else current) + " / " + str(target), 20)
				var bar = ProgressBar.new()
				bar.max_value = max(1, target)
				bar.value = min(current, target)
				bar.percent_visible = false
				bar.rect_min_size = Vector2(400, 14)
				box.add_child(bar)
		"result":
			_row(box, indent + mark + t("Battle result:") + " " + t(str(c.get("result", ""))), 20)
			_row(box, indent + "    " + t("Checked when a battle ends."), 16, UI.COLOR_MUTED)
		"hero_used":
			_row(box, indent + mark + t("Play with") + " " + Catalog.hero_name(str(c.get("hero_id", ""))), 20)
		"villain_defeated":
			_row(box, indent + mark + t("Defeat") + " " + Catalog.scenario_name(str(c.get("scenario_id", ""))), 20)
		"difficulty":
			_row(box, indent + mark + t("Difficulty:") + " " + t(str(c.get("difficulty", ""))), 20)
		_:
			_row(box, indent + mark + type, 20)

static func _content_name(metric: String, key: String) -> String:
	if metric.begins_with("hero_"):
		return Catalog.hero_name(key)
	if metric.begins_with("scenario_"):
		return Catalog.scenario_name(key) if Catalog.scenario_villain_id(key) else key
	return t(key)

static func _reward(flow: Container, r) -> void:
	if typeof(r) != TYPE_DICTIONARY:
		return
	var type = str(r.get("type", ""))
	var id = str(r.get("id", ""))
	var v = VBoxContainer.new()
	flow.add_child(v)
	var picture_id = ""
	var name = id
	match type:
		"hero":
			picture_id = id
			name = t("Hero:") + " " + Catalog.hero_display_name(id)
		"scenario":
			picture_id = Catalog.scenario_villain_id(id) if Catalog.scenario_villain_id(id) else Catalog.scenario_villain_id(id + "a")
			name = t("Villain:") + " " + Catalog.scenario_name(id if Catalog.scenario_villain_id(id) else id + "a")
		"card":
			picture_id = id
			name = t("Card:") + " " + str(WCUtils.get_translated_property(id, "Name"))
		"card_pack":
			name = t("Card pack:") + " " + id
	if picture_id and cfc.get_card_by_id(picture_id):
		v.add_child(UI.card_thumb(picture_id, Vector2(120, 168)))
	v.add_child(UI.label(name, 16, null, false))

# ------------------------------------------------------------------ deck

# summary lines of a deck (deck details, deck editor, deck manager)
static func fill_deck_summary(box: Container, deck: Dictionary, result = null) -> Dictionary:
	if result == null:
		result = Rules.validate(deck)
	var stats = result["stats"]
	var hero_id = Rules.hero_id_of(deck)
	var aspects = Rules.deck_aspects(deck)
	var aspect_names = []
	for a in aspects:
		aspect_names.append(t(a.capitalize()))
	_row(box, str(deck.get("name", "")), 26)
	_row(box, t("Hero:") + " " + Catalog.hero_display_name(hero_id) + "   " + t("Aspect:") + " " +
			(", ".join(PoolStringArray(aspect_names)) if aspect_names else t("CONTENT_BASIC")), 20)
	var origin = {"built_in": t("Built-in deck"), "user": t("Your deck"), "imported": t("Imported deck")}[Rules.deck_origin(deck)]
	_row(box, origin + "   " + t("Cards: %d") % stats["total"] + ((" (+%d " % stats["permanent"]) + t("permanent") + ")" if stats["permanent"] else ""), 20)
	var types = []
	for type in HeroDeckData.ORDERED_PLAYER_TYPES:
		if stats["by_type"].get(type, 0):
			types.append(t(type.capitalize().replace("_", " ")) + " " + str(stats["by_type"][type]))
	_row(box, ", ".join(PoolStringArray(types)), 18)
	var costs = []
	for b in Catalog.COST_BUCKETS:
		if stats["by_cost"].get(b, 0):
			costs.append(b + ": " + str(stats["by_cost"][b]))
	_row(box, t("Cost:") + " " + "  ".join(PoolStringArray(costs)), 18)
	fill_rules(box, result)
	return result

static func fill_rules(box: Container, result: Dictionary) -> void:
	#(UI 4-4-3: nothing shown for a deck without problems)
	for issue in result["data_errors"] + result["errors"]:
		_row(box, "× " + issue["message"] + _cards_text(issue), 20, UI.COLOR_ERROR)
	for issue in result["warnings"]:
		_row(box, "! " + issue["message"] + _cards_text(issue), 18, UI.COLOR_WARN)
	for issue in result["unverified_rules"]:
		_row(box, "? " + issue["message"], 18, UI.COLOR_MUTED)
	if result["missing_cards"]:
		if result["ownership_enforced"]:
			_row(box, t("Cards not owned: %d") % result["missing_cards"].size(), 18, UI.COLOR_ERROR)
		else:
			_row(box, t("Cards not registered as owned: %d (ownership not enforced: the deck can be used)") % result["missing_cards"].size(), 18, UI.COLOR_MUTED)
	if !result["can_start_battle"]:
		_row(box, t("This deck cannot be used in a battle."), 20, UI.COLOR_ERROR)

static func _cards_text(issue: Dictionary) -> String:
	var names = []
	for id in issue.get("cards", []):
		if names.size() >= 6:
			names.append("...")
			break
		var card = cfc.get_card_by_id(str(id))
		names.append(str(WCUtils.get_translated_property(str(id), "Name")) if card else str(id))
	return (" (" + ", ".join(PoolStringArray(names)) + ")") if names else ""

# the cards of a deck, grouped by type, with quantity (read only)
static func fill_deck_cards(box: Container, deck: Dictionary, owner_for_zoom: Node = null) -> void:
	var slots = deck.get("slots", {})
	var by_type = {}
	for card_id in slots:
		var card = cfc.get_card_by_id(card_id)
		if !card or str(card.get("type_code", "")) in ["hero", "alter_ego"]:
			continue
		var type = str(card.get("type_code", ""))
		if !by_type.has(type):
			by_type[type] = []
		by_type[type].append(card_id)
	var order = HeroDeckData.ORDERED_PLAYER_TYPES.duplicate()
	for type in by_type:
		if !(type in order):
			order.append(type)
	for type in order:
		if !by_type.has(type):
			continue
		var ids = by_type[type]
		ids.sort_custom(_CostSorter, "by_cost")
		var n = 0
		for id in ids:
			n += int(slots[id])
		_row(box, t(type.capitalize().replace("_", " ")) + " (" + str(n) + ")", 22, UI.COLOR_GOLD)
		for id in ids:
			var b = Button.new()
			b.flat = true
			b.align = Button.ALIGN_LEFT
			var card = cfc.get_card_by_id(id)
			var owned = cfc.progression.is_card_owned(id)
			b.text = "%dx  %s   [%s]%s" % [int(slots[id]), str(WCUtils.get_translated_property(id, "Name")),
					Catalog.cost_bucket(card), "" if owned else "  · " + t("not registered")]
			b.add_font_override("font", cfc.get_font(UI.BODY_FONT, 18))
			b.connect("pressed", UI.CardZoom, "open", [b, id])
			box.add_child(b)

class _CostSorter:
	static func by_cost(a, b):
		var ca = cfc.get_card_by_id(a).get("cost", 99)
		var cb = cfc.get_card_by_id(b).get("cost", 99)
		ca = 99 if ca == null else int(ca)
		cb = 99 if cb == null else int(cb)
		if ca == cb:
			return str(cfc.get_card_by_id(a).get("Name", "")) < str(cfc.get_card_by_id(b).get("Name", ""))
		return ca < cb
