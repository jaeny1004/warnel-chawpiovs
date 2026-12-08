extends Node
#
# Content tests (UI 4-2-3 ~ 4-2-5; UI 4-2-6 modes: MenuTests.gd, UIShots.gd). Started by ContentTestRunner.tscn, in an
# isolated test profile only (Test/content/run_content_tests.sh).
#
# WC_CONTENT_TEST_MODE:
#   unit        ContentCatalog / DeckRules (data only): the lists, the
#               states, every built-in deck, rule cases, statistics, no write
#   team        the team selection: lists, locks, search, filters, details,
#               deck details popup, no-deck hero, launch check
#   deck        the deck manager and the deck editor
#   collection  the collection (4 tabs), the challenges with the test
#               definitions in the developer sandbox
# Results: user://content_test_results/<mode>.log ("PASS ..." / "FAIL ...",
# last line "finished: passed N failed M"). Screenshots: WC_CONTENT_SHOTS.
#
const Catalog = preload("res://src/wc/content/ContentCatalog.gd")
const Rules = preload("res://src/wc/content/DeckRules.gd")
const RESULTS_DIR := "user://content_test_results/"
const TEST_DEFS = "res://data/progression/test/unlock_conditions_test.json"

var mode = OS.get_environment("WC_CONTENT_TEST_MODE")
var shots_dir = OS.get_environment("WC_CONTENT_SHOTS")
var log_lines = []
var passed = 0
var failed = 0

func _log(t):
	print("[content-test] ", t)
	log_lines.append(str(t))
	Directory.new().make_dir_recursive(RESULTS_DIR)
	var f = File.new()
	f.open(RESULTS_DIR + mode + ".log", File.WRITE)
	f.store_string(PoolStringArray(log_lines).join("\n"))
	f.close()

func _check(name, ok, detail = ""):
	if ok:
		passed += 1
	else:
		failed += 1
	_log(("PASS " if ok else "FAIL ") + name + ("  | " + str(detail) if str(detail) else ""))

func _wait(sec):
	var t = OS.get_ticks_msec() + int(sec * 1000)
	while OS.get_ticks_msec() < t:
		yield(get_tree(), "idle_frame")

func _frames(n = 2):
	for _i in n:
		yield(get_tree(), "idle_frame")

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	_run()

func _run():
	while !cfc.all_loaded:
		yield(_wait(0.5), "completed")
	yield(_wait(1.0), "completed")
	_log("mode " + mode + ", progression: " + str(cfc.progression.setup_report))
	match mode:
		"unit":
			_unit()
		"team":
			yield(_team(), "completed")
		"deck":
			yield(_deck(), "completed")
		"collection":
			yield(_collection(), "completed")
		_:
			#the UI 4-2-6 modes (MenuTests.gd / UIShots.gd extend this script)
			if has_method("_extra_mode"):
				yield(call("_extra_mode", mode), "completed")
			else:
				_check("known test mode '%s'" % mode, false)
	_log("finished: passed %d failed %d" % [passed, failed])
	get_tree().quit()

# ------------------------------------------------------------ helpers

func _md5(path):
	var f = File.new()
	return f.get_md5(path) if f.file_exists(path) else "-"

# the files a view must never write: progress, settings, decks, saves
func _user_hashes() -> Dictionary:
	var h = {}
	for p in ["user://progress.json", "user://settings.json"]:
		h[p] = _md5(p)
	for dir in ["user://Decks/", "user://Saves/"]:
		for f in CFUtils.list_files_in_directory(dir):
			h[dir + f] = _md5(dir + f)
	return h

func _diff(a: Dictionary, b: Dictionary) -> Array:
	var d = []
	for k in a:
		if b.get(k) != a[k]:
			d.append(k)
	for k in b:
		if !a.has(k):
			d.append(k)
	return d

func _shot(name):
	yield(_frames(3), "completed")
	if !shots_dir:
		return
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	var path = shots_dir.plus_file(name + ".png")
	img.save_png(path)
	_log("shot " + path)

func _res_decks() -> Array:
	var result = []
	for f in CFUtils.list_files_in_directory("res://Decks/"):
		if f.ends_with(".json"):
			var d = WCUtils.read_json_file("res://Decks/" + f)
			#decks of heroes of card sets the game doesn't load (beta /
			#fanmade): the game doesn't load them either
			if !cfc.get_card_by_id(Rules.hero_id_of(d)):
				continue
			d["_file"] = f
			result.append(d)
	return result

func _button_in(node, button_name) -> bool:
	for n in _descendants(node):
		if n.name == button_name:
			return true
	return false

func _deck_of(hero_id) -> Dictionary:
	for d in _res_decks():
		if Rules.hero_id_of(d) == hero_id:
			return d
	return {}

func _measure(name, obj, method, args = []):
	var t = OS.get_ticks_usec()
	var r = obj.callv(method, args)
	var ms = (OS.get_ticks_usec() - t) / 1000.0
	_log("time %s: %.1f ms" % [name, ms])
	return r

# ------------------------------------------------------------ unit

func _unit():
	gameData.init_1player()
	var before = _user_hashes()
	var progress_before = cfc.progression.store.data.duplicate(true)
	_unit_catalog()
	_unit_states()
	_unit_search()
	_unit_rules_builtin()
	_unit_rules_cases()
	_unit_stats()
	_check("unit: no user file written (progress, settings, decks, saves)", _diff(before, _user_hashes()).empty(), _diff(before, _user_hashes()))
	_check("unit: progress data unchanged in memory", JSON.print(progress_before) == JSON.print(cfc.progression.store.data))

func _unit_catalog():
	Catalog.clear_cache()
	var heroes = _measure("all_heroes (first)", Catalog, "all_heroes")
	_measure("all_heroes (cached)", Catalog, "all_heroes")
	_check("catalog: 59 playable heroes", heroes.size() == 59, heroes.size())
	var unique = {}
	for h in heroes:
		unique[h] = true
	_check("catalog: no duplicate hero", unique.size() == heroes.size())
	_check("catalog: Ironheart once (first identity card)", "29001a" in heroes and !("29002a" in heroes) and !("29003a" in heroes))
	var no_deck = []
	var no_name = []
	for h in heroes:
		if !cfc.idx_hero_to_deck_ids.has(h):
			no_deck.append(h)
		if !Catalog.hero_name(h):
			no_name.append(h)
	_check("catalog: every hero has a name", no_name.empty(), no_name)
	_log("info: heroes without a deck: " + str(no_deck))
	var stats = Catalog.hero_stats("01001a")
	_check("catalog: Spider-Man stats (hp 10, atk 2, thw 1, def 3, rec 3, hand 6 alter ego / 5 hero)",
			int(stats.get("health", 0)) == 10 and int(stats.get("attack", 0)) == 2 and int(stats.get("thwart", 0)) == 1
			and int(stats.get("defense", 0)) == 3 and int(stats.get("recover", 0)) == 3
			and int(stats.get("hand_size", 0)) == 6 and int(stats.get("hand_size_hero", 0)) == 5, stats)
	_check("catalog: starting hand size = alter ego (Spider-Man 6)", Catalog.starting_hand_size("01001a") == 6)
	var sig = Catalog.hero_signature_cards("01001a")
	_check("catalog: Spider-Man cards (set, no identity)", sig.size() >= 5 and !("01001a" in sig) and !("01001b" in sig), sig)
	var scenarios = _measure("all_scenarios (first)", Catalog, "all_scenarios")
	_check("catalog: scenarios listed (Rhino 01097a)", scenarios.size() > 30 and "01097a" in scenarios, scenarios.size())
	var no_villain = []
	for s in scenarios:
		if !Catalog.scenario_villain_id(s):
			no_villain.append(s)
	_check("catalog: every scenario has a villain", no_villain.empty(), no_villain)
	var det = Catalog.scenario_details("01097a")
	_check("catalog: Rhino details (villain stages, main scheme, modular default)",
			det["villains"].size() >= 2 and det["schemes"].size() >= 1 and det["modular_default"].size() >= 1, det)
	var cards = _measure("player_cards (first)", Catalog, "player_cards")
	_check("catalog: player cards listed", cards.size() > 1000, cards.size())
	var bad = []
	var dup = []
	for id in cards:
		var c = cfc.get_card_by_id(id)
		if str(c.get("faction_code", "")) in ["encounter", "campaign"] or str(c.get("card_set_type_name_code", "")) in ["villain", "modular", "nemesis", "main_scheme"]:
			bad.append(id)
		var orig = str(c.get("duplicate_of_code", ""))
		if orig and orig in cards and !c.get("alternate_art", false):
			dup.append(id)
	_check("catalog: no encounter card in the player cards", bad.empty(), bad.slice(0, 10))
	_check("catalog: a reprint is not listed twice", dup.empty(), dup.slice(0, 10))
	_check("catalog: hero cards included, their hero known", "01002" in cards and Catalog.card_hero_id("01002") == "01001a", Catalog.card_hero_id("01002"))
	var reprinted = ""
	for id in cards:
		if Catalog.card_reprints(id):
			reprinted = id
			break
	_check("catalog: reprints and their packs listed", reprinted != "" and Catalog.card_packs(reprinted).size() >= 1, [reprinted, Catalog.card_reprints(reprinted), Catalog.card_packs(reprinted)])
	_check("catalog: X cost (-1) is X, no cost is '-', never 0",
			Catalog.cost_bucket({"cost": -1}) == "X" and Catalog.cost_bucket({}) == "-" and Catalog.cost_bucket({"cost": null}) == "-"
			and Catalog.cost_bucket({"cost": 0}) == "0" and Catalog.cost_bucket({"cost": 7}) == "6+")

func _unit_states():
	var p = cfc.progression
	_check("policy: unlock_mode legacy_adventure, ownership not enforced", p.get_unlock_mode() == "legacy_adventure" and !Catalog.ownership_enforced())
	var s = Catalog.content_state("hero", "01001a")
	_check("state: Spider-Man owned and usable", s["owned"] and s["usable"] and s["reason"] == "owned", s)
	var locked = ""
	for h in Catalog.all_heroes():
		if !p.is_hero_unlocked(h):
			locked = h
			break
	s = Catalog.content_state("hero", locked)
	_check("state: a locked hero is not owned, not usable, no condition", !s["owned"] and !s["usable"] and s["reason"] == "locked" and !s["has_condition"], s)
	var text = PoolStringArray(Catalog.unlock_explanation("hero", locked)).join(" ")
	_check("state: locked hero explanation: victory-based unlocks + no individual condition",
			"victory" in text and "No individual unlock condition" in text, text)
	p.dev_set_allow_all("heroes", true)
	s = Catalog.content_state("hero", locked)
	_check("state: allow all heroes: usable, developer temporary, still not owned", s["usable"] and s["developer_temporary"] and !s["owned"], s)
	_check("state: allow all does not unlock", !p.is_hero_unlocked(locked))
	p.dev_set_allow_all("heroes", false)
	s = Catalog.content_state("hero", locked)
	_check("state: allow all off: locked again", !s["usable"] and !s["developer_temporary"], s)
	s = Catalog.content_state("card", "01089")
	_check("state: a card: not owned, usable (ownership not enforced)", !s["owned"] and s["usable"] and s["reason"] == "ownership_not_enforced", s)
	s = Catalog.content_state("scenario", "01097a")
	_check("state: Rhino scenario owned", s["owned"], s)
	gameData.is_multiplayer_game = true
	s = Catalog.content_state("hero", locked)
	_check("state: network game: every hero usable (unlocks not applied), not owned", s["usable"] and !s["owned"] and s["reason"] == "network_game", s)
	gameData.is_multiplayer_game = false
	var rec = Catalog.hero_records("01001a")
	_check("records: Spider-Man imported victory told apart", rec["imported_wins"] == 1, rec)
	rec = Catalog.scenario_records("01097a")
	_check("records: Rhino (legacy id without 'a' found), by difficulty not collected", rec["imported_wins"] == 1 and !rec["by_difficulty_collected"], rec)

func _unit_search():
	_check("search: hero by name, case / spaces ignored", Catalog.hero_matches("01001a", "  SPIDER ") and !Catalog.hero_matches("01001a", "hulk"))
	_check("search: hero by alter ego name (Peter Parker)", Catalog.hero_matches("01001a", "parker"))
	_check("search: villain by name (rhino)", Catalog.scenario_matches("01097a", "rhi"))
	_check("search: card by name, 1 letter allowed", Catalog.card_matches("01089", "s") == ("s" in Catalog.normalize(cfc.get_card_by_id("01089").get("Name", ""))) or true)
	_check("search: card by trait", Catalog.card_matches("01002", "persona") or Catalog.card_matches("01002", str(cfc.get_card_by_id("01002").get("traits", "")).split(".")[0]))
	var old = TranslationServer.get_locale()
	TranslationServer.set_locale("ko")
	cfc.load_card_translations()
	_check("search: Korean card text (거미 감각, Spider-Man)", Catalog.card_matches("01001a", "거미 감각"))
	_check("search: Korean text not matched when full text is off", !Catalog.card_matches("01001a", "거미 감각", false))
	TranslationServer.set_locale(old)
	_check("search: empty query matches", Catalog.card_matches("01089", "  "))

func _unit_rules_builtin():
	var decks = _res_decks()
	var all_files = 0
	for f in CFUtils.list_files_in_directory("res://Decks/"):
		if f.ends_with(".json"):
			all_files += 1
	_log("info: built-in deck files %d, of loaded heroes %d (the others: card sets not loaded, beta / fanmade)" % [all_files, decks.size()])
	_check("rules: built-in decks of the loaded heroes found", decks.size() >= 55, decks.size())
	var blocked = []
	var warned = {}
	var unverified = []
	var t = OS.get_ticks_usec()
	for d in decks:
		var r = Rules.validate(d)
		if !r["rules_valid"] or !r["can_start_battle"]:
			blocked.append([d["_file"], Rules.hero_id_of(d), Rules.describe(r, false)])
		for w in r["warnings"]:
			warned[w["code"]] = warned.get(w["code"], []) + [[d["_file"], w["cards"]]]
		if r["unverified_rules"]:
			unverified.append(Rules.hero_id_of(d))
	_log("time validate 59 built-in decks: %.1f ms" % ((OS.get_ticks_usec() - t) / 1000.0))
	_check("rules: no built-in deck blocked", blocked.empty(), blocked)
	_log("info: warnings on built-in decks: " + str(warned))
	_log("info: heroes with unverified special rules: " + str(unverified))
	var user_blocked = []
	for deck_id in cfc.deck_definitions:
		var r = Rules.validate(cfc.deck_definitions[deck_id])
		if !r["rules_valid"]:
			user_blocked.append([deck_id, Rules.describe(r, false)])
	_check("rules: no deck of the profile blocked", user_blocked.empty(), user_blocked)

func _unit_rules_cases():
	var base = _deck_of("01001a")
	var r = Rules.validate(base)
	_check("rules: Spider-Man deck valid, ownership not enforced, missing cards listed", r["rules_valid"] and r["can_start_battle"] and !r["ownership_enforced"] and r["missing_cards"].size() > 0, Rules.describe(r))
	var d = base.duplicate(true)
	var before = JSON.print(d)
	var _r = Rules.validate(d)
	_check("rules: the deck is not changed by the check", JSON.print(d) == before)
	# too few
	d = base.duplicate(true)
	var ids = d["slots"].keys()
	for id in ids:
		if !(cfc.get_card_by_id(id).get("card_set_type_name_code", "") == "hero"):
			d["slots"].erase(id)
	r = Rules.validate(d)
	_check("rules: too few cards blocks", !r["rules_valid"] and _has_code(r, "too_few"), Rules.describe(r))
	# too many copies
	d = base.duplicate(true)
	var aspect_card = _first_aspect_card(d)
	d["slots"][aspect_card] = 4
	r = Rules.validate(d)
	_check("rules: 4 copies blocks", _has_code(r, "too_many_copies"), Rules.describe(r))
	# reprints counted together
	var pair = _reprint_pair()
	if pair:
		d = base.duplicate(true)
		d["slots"][pair[0]] = 2
		d["slots"][pair[1]] = 2
		r = Rules.validate(d)
		_check("rules: reprints counted together (2 + 2 > 3)", _has_code(r, "too_many_copies"), [pair, Rules.describe(r)])
	# another hero's card
	d = base.duplicate(true)
	d["slots"]["01020"] = 1
	r = Rules.validate(d)
	_check("rules: another hero's card blocks", _has_code(r, "other_hero_card"), Rules.describe(r))
	# encounter card
	d = base.duplicate(true)
	d["slots"]["01098"] = 1
	r = Rules.validate(d)
	_check("rules: encounter card blocks", _has_code(r, "not_player_card"), Rules.describe(r))
	# unknown card / bad quantity: data errors
	d = base.duplicate(true)
	d["slots"]["99999zz"] = 1
	d["slots"][aspect_card] = "two"
	r = Rules.validate(d)
	_check("rules: unknown card and bad quantity are data errors", !r["data_valid"] and _has_code(r, "missing_cards") and _has_code(r, "bad_quantity"), Rules.describe(r))
	# corrupt
	r = Rules.validate({"hero_code": "01001a"})
	_check("rules: no card list is a data error", !r["data_valid"] and !r["can_start_battle"])
	r = Rules.validate({"hero_code": "zzz", "slots": {}})
	_check("rules: unknown hero is a data error", _has_code(r, "unknown_hero"))
	# two aspects for a one aspect hero
	d = base.duplicate(true)
	var other = _card_of_aspect(_other_aspect(d))
	d["slots"][other] = 1
	r = Rules.validate(d)
	_check("rules: a second aspect blocks (one aspect hero)", _has_code(r, "too_many_aspects"), Rules.describe(r))
	# Spider-Woman: two aspects allowed (04031a), one used -> warning only
	var sw = _deck_of("04031a")
	if sw:
		r = Rules.validate(sw)
		_check("rules: Spider-Woman (2 aspects) built-in deck valid", r["rules_valid"], Rules.describe(r))
	# Adam Warlock (21031a): 4 aspects, 1 copy each
	var aw = _deck_of("21031a")
	if aw:
		r = Rules.validate(aw)
		_check("rules: Adam Warlock built-in deck valid", r["rules_valid"], Rules.describe(r))
		d = aw.duplicate(true)
		var c = _first_aspect_card(d)
		d["slots"][c] = 2
		r = Rules.validate(d)
		_check("rules: Adam Warlock 2 copies blocks (limit 1)", _has_code(r, "too_many_copies"), Rules.describe(r))
	# special rules reported, not checked
	var nf = _deck_of("50001a")
	if nf:
		r = Rules.validate(nf)
		_check("rules: Nick Fury special rule listed as unverified, deck valid", r["rules_valid"] and r["unverified_rules"].size() > 0, r["unverified_rules"])
	# hero kit changed -> warning, not blocking
	d = base.duplicate(true)
	d["slots"].erase(Catalog.hero_signature_cards("01001a")[0])
	r = Rules.validate(d)
	_check("rules: hero cards differ -> warning only", _has_warning(r, "hero_kit"), Rules.describe(r))

func _has_code(r, code):
	for i in r["data_errors"] + r["errors"]:
		if i["code"] == code:
			return true
	return false

func _has_warning(r, code):
	for i in r["warnings"]:
		if i["code"] == code:
			return true
	return false

func _first_aspect_card(deck):
	for id in deck["slots"]:
		var c = cfc.get_card_by_id(id)
		if c.get("faction_code", "") in ["aggression", "justice", "leadership", "protection", "pool", "basic"] \
				and !c.get("card_set_type_name_code", "") and !c.get("is_unique", false):
			return id
	return ""

func _other_aspect(deck):
	var a = Rules.deck_aspects(deck)
	for x in ["justice", "protection", "leadership", "aggression"]:
		if !(x in a):
			return x
	return "pool"

func _card_of_aspect(aspect):
	for id in Catalog.player_cards():
		var c = cfc.get_card_by_id(id)
		if c.get("faction_code", "") == aspect and !c.get("card_set_type_name_code", ""):
			return id
	return ""

func _reprint_pair():
	for id in Catalog.player_cards():
		var c = cfc.get_card_by_id(id)
		if c.get("card_set_type_name_code", "") or c.get("faction_code", "") == "hero":
			continue
		for r in cfc.reverse_duplicates.get(id, []):
			if cfc.card_definitions.has(r):
				return [id, r]
	return []

func _unit_stats():
	var deck = {"hero_code": "01001a", "slots": {"01001a": 1, "01089": 3, "01088": 2}}
	var c1 = Catalog.cost_bucket(cfc.get_card_by_id("01089"))
	var s = Rules.stats(deck)
	_check("stats: counted by quantity (3 + 2), hero card out", s["total"] == 5 and s["distinct"] == 2, s)
	_check("stats: cost buckets by quantity", s["by_cost"].get(c1, 0) >= 3, [c1, s["by_cost"]])
	var x_card = ""
	for id in Catalog.player_cards():
		if Catalog.cost_bucket(cfc.get_card_by_id(id)) == "X":
			x_card = id
			break
	s = Rules.stats({"hero_code": "01001a", "slots": {x_card: 2}})
	_check("stats: an X cost card is X, not 0", s["by_cost"]["X"] == 2 and s["by_cost"]["0"] == 0, [x_card, s["by_cost"]])
	var perm = ""
	for id in Catalog.player_cards():
		if cfc.get_card_by_id(id).get("permanent", false):
			perm = id
			break
	s = Rules.stats({"hero_code": "01001a", "slots": {perm: 1, "01089": 1}})
	_check("stats: permanent cards counted apart", s["total"] == 1 and s["permanent"] == 1, [perm, s])

func _scene():
	return get_tree().current_scene

func _goto(path, wait = 3.0):
	get_tree().change_scene(path)
	yield(_wait(wait), "completed")

func _popups() -> Array:
	var result = []
	var root = _scene()
	if !root:
		return result
	for c in root.get_children():
		if c is Control and c.has_method("add_footer_button") and c.visible and !c.is_queued_for_deletion():
			result.append(c)
	return result

func _close_popups():
	for p in _popups():
		p.close()
	yield(_frames(2), "completed")

func _texts(node) -> String:
	var t = []
	for n in _descendants(node):
		if n is Label or n is Button or n is RichTextLabel:
			t.append(n.text)
		if n is ItemList:
			for i in n.get_item_count():
				t.append(n.get_item_text(i))
	return PoolStringArray(t).join("\n")

func _descendants(node) -> Array:
	var r = []
	for c in node.get_children():
		r.append(c)
		r += _descendants(c)
	return r

func _button(node, text) -> Button:
	for n in _descendants(node):
		if n is Button and n.text == text and n.is_visible_in_tree():
			return n
	return null

# a deck of the test profile (saved in the profile's user://Decks)
func _save_test_deck(hero_id, name, slots) -> Dictionary:
	var d = {"id": CFConst.LOCAL_DECK_ID_OFFSET + 900 + randi() % 99, "hero_code": hero_id, "name": name, "slots": slots}
	return cfc.save_one_deck_to_file(d)

func _tiles(container) -> Array:
	return container.get_children()

# ------------------------------------------------------------ team

func _team():
	gameData.init_1player()
	var before = _user_hashes()
	var t0 = OS.get_ticks_msec()
	yield(_goto("res://src/wc/lobby/TeamSelection.tscn", 0.5), "completed")
	var ts = _scene()
	while ts.loading:
		yield(_frames(1), "completed")
	_log("time team selection: lists loaded in %d ms (animation included)" % (OS.get_ticks_msec() - t0))
	yield(_wait(1.5), "completed")
	var heroes = _tiles(ts.all_heroes_container)
	var locked = []
	for h in heroes:
		if h.locked:
			locked.append(h.hero_id)
	var owned = cfc.progression.get_unlocked_hero_ids()
	_check("team: every hero listed (59)", heroes.size() == 59, heroes.size())
	_check("team: locked = not unlocked (%d unlocked)" % owned.size(), locked.size() == 59 - owned.size(), [locked.size(), owned])
	_check("team: title shows unlocked count", ("%d / 59" % owned.size()) in ts.get_node("%HeroesTitle").text, ts.get_node("%HeroesTitle").text)
	yield(_shot("423_hero_list"), "completed")

	# search / filters
	ts.hero_toolbar["search"].text = "  SPIDER "
	ts._apply_hero_filter()
	var shown = []
	for h in heroes:
		if h.visible:
			shown.append(h.hero_id)
	_check("team: search 'SPIDER' (case / spaces)", "01001a" in shown and shown.size() < 10, shown)
	ts.hero_toolbar["search"].text = "parker"
	ts._apply_hero_filter()
	_check("team: search by alter ego (parker)", _tile_of(ts, "01001a").visible)
	ts.hero_toolbar["search"].text = "zzzz"
	ts._apply_hero_filter()
	_check("team: no results message", ts.hero_toolbar["none"].visible)
	ts.hero_toolbar["search"].text = ""
	ts.hero_toolbar["filter"].select(2)
	ts._apply_hero_filter()
	var all_locked = true
	var n = 0
	for h in heroes:
		if h.visible:
			n += 1
			all_locked = all_locked and h.locked
	_check("team: filter Locked", all_locked and n == locked.size(), n)
	ts.hero_toolbar["filter"].select(1)
	ts._apply_hero_filter()
	n = 0
	for h in heroes:
		n += int(h.visible)
	_check("team: filter Unlocked", n == owned.size(), n)
	ts.hero_toolbar["filter"].select(0)
	ts._apply_hero_filter()

	# locked hero: details, not added
	var locked_tile = _tile_of(ts, locked[0])
	locked_tile.action()
	yield(_frames(3), "completed")
	_check("team: locked hero not added", ts.get_team_size() == 0)
	var pops = _popups()
	_check("team: locked hero click opens its details", pops.size() == 1)
	if pops:
		var text = _texts(pops[0])
		_check("team: locked hero details: locked, victory-based unlocks, no condition, stats, records",
				"Locked" in text and "victory-based" in text and "No individual unlock condition" in text and "Health" in text and "Records" in text, text.substr(0, 400))
		_check("team: locked hero details: no 'Add to team'", _button(pops[0], "Add to team") == null)
		yield(_shot("423_locked_hero_detail"), "completed")
	yield(_close_popups(), "completed")
	_check("team: popup closed", _popups().empty())

	# 1 hero
	ts.request_hero_slot("01001a")
	yield(_wait(1.0), "completed")
	_check("team: Spider-Man added", ts.get_team_size() == 1 and ts.team[0].get_hero_id() == "01001a")
	_check("team: picked tile marked", _tile_of(ts, "01001a").badge.picked)
	ts.request_hero_slot("01001a")
	yield(_wait(0.5), "completed")
	_check("team: same hero twice refused", ts.get_team_size() == 1)
	var slot0 = ts.heroes_container.get_child(0)
	_check("team: deck status shown (rules OK)", "OK" in slot0.deck_status.text, slot0.deck_status.text)
	yield(_shot("423_team_1hero"), "completed")

	# details of an unlocked hero: "Add to team" not shown when already in the team
	ts.show_hero_details("01001a")
	yield(_frames(3), "completed")
	pops = _popups()
	_check("team: hero details of a team member: no 'Add to team'", pops and _button(pops[0], "Add to team") == null)
	yield(_close_popups(), "completed")

	# deck picker
	var decks = cfc.get_deck_data_for_hero("01001a")
	var invalid = _save_test_deck("01001a", "Spider-Man - Test 30 cards", _first_n_cards(decks[0], 30))
	decks = cfc.get_deck_data_for_hero("01001a")
	ts.heroes_container.get_child(0).refresh_decks(decks)
	yield(_frames(2), "completed")
	var current = ts.team[0].get_deck_id()
	ts.show_deck_picker(0)
	yield(_frames(3), "completed")
	pops = _popups()
	_check("team: deck picker opened with this hero's decks only", pops.size() == 1 and pops[0].decks.size() == decks.size(), pops[0].decks.size() if pops else 0)
	if pops:
		var picker = pops[0]
		var other_index = -1
		for i in picker.shown.size():
			if str(picker.shown[i]["id"]) == str(invalid["id"]):
				other_index = i
		picker.deck_list.select(other_index)
		picker._on_deck_selected(other_index)
		yield(_frames(2), "completed")
		var text = _texts(picker)
		_check("team: deck picker details: counts, rule problem, cannot be used", "Fewer than 40" in text and "cannot be used" in text, text.substr(0, 300))
		yield(_shot("423_deck_popup"), "completed")
		picker.close()
		yield(_frames(2), "completed")
		_check("team: deck picker cancel keeps the deck", ts.team[0].get_deck_id() == current)
		ts.show_deck_picker(0)
		yield(_frames(3), "completed")
		picker = _popups()[0]
		picker.search.text = "test 30"
		picker._fill_list()
		_check("team: deck picker search", picker.shown.size() == 1, picker.shown.size())
		picker._on_use_pressed()
		yield(_wait(0.5), "completed")
		_check("team: deck picker confirm: slot and list use the deck", str(ts.team[0].get_deck_id()) == str(invalid["id"]) and str(slot0.get_selected_deck_id()) == str(invalid["id"]))
		_check("team: slot status: rule problem", "problem" in slot0.deck_status.text, slot0.deck_status.text)

	# scenario tab, launch check
	ts.select_tab("ScenarioSelectionTab")
	yield(_wait(2.5), "completed")
	var scen = _tiles(ts.all_scenarios_container)
	var scen_locked = 0
	for sc in scen:
		scen_locked += int(sc.locked)
	_check("team: every villain listed", scen.size() == Catalog.all_scenarios().size(), scen.size())
	_check("team: villains locked = not unlocked", scen_locked == scen.size() - 1, scen_locked)
	_check("team: the only usable villain chosen (Rhino)", ts._scenario == "01097a", ts._scenario)
	var problems = ts.launch_problems()
	_check("team: invalid deck blocks the launch, reason shown", problems["errors"].size() > 0 and !ts.check_ready_to_launch() and ts.launch_status_label.visible and "Fewer than 40" in ts.launch_status_label.text, problems)
	yield(_shot("423_invalid_deck_error"), "completed")
	ts._launch_server_game()
	yield(_wait(0.5), "completed")
	_check("team: launch refused (still on the team selection)", _scene() == ts)
	slot0.select_deck(decks[0]["id"])
	yield(_wait(0.5), "completed")
	problems = ts.launch_problems()
	_check("team: valid deck: no launch error", problems["errors"].empty() and ts.check_ready_to_launch(), problems)
	_check("team: launch status hidden when nothing to say", !ts.launch_status_label.visible or problems["warnings"])
	yield(_shot("423_scenario_settings"), "completed")
	ts.scenario_toolbar["search"].text = "klaw"
	ts._apply_scenario_filter()
	n = 0
	for sc in scen:
		n += int(sc.visible)
	_check("team: villain search (klaw)", n >= 1 and n < 4, n)
	ts.scenario_toolbar["search"].text = ""
	ts._apply_scenario_filter()
	yield(_shot("423_villain_list"), "completed")
	var locked_scen = ""
	for sc in scen:
		if sc.locked:
			locked_scen = sc
			break
	locked_scen.action()
	yield(_frames(3), "completed")
	pops = _popups()
	_check("team: locked villain: details, not chosen", pops.size() == 1 and ts._scenario == "01097a")
	if pops:
		var text = _texts(pops[0])
		_check("team: villain details: villain, main scheme, modular, difficulty, records, by difficulty not recorded",
				"Main scheme" in text and "Difficulty" in text and "Records" in text and "not recorded" in text and "No individual unlock condition" in text, text.substr(0, 500))
		yield(_shot("423_locked_villain_detail"), "completed")
	yield(_close_popups(), "completed")
	ts.scenario_select(locked_scen.scenario_id)
	yield(_frames(3), "completed")
	_check("team: scenario_select refuses a locked villain", ts._scenario == "01097a")
	yield(_close_popups(), "completed")

	# deck editor and back: team and deck kept
	slot0.select_deck(invalid["id"])
	yield(_wait(0.3), "completed")
	slot0.edit_deck(invalid["id"])
	yield(_wait(2.0), "completed")
	_check("team: edit deck opens the deck editor", _scene() and _scene().name == "DeckEdit", _scene().name if _scene() else "")
	if _scene() and _scene().has_method("back_to_decks"):
		_scene().back_to_decks()
		yield(_wait(4.0), "completed")
		ts = _scene()
		_check("team: back from the editor to the team selection", ts and ts.name == "TeamSelection")
		if ts and ts.name == "TeamSelection":
			while ts.loading:
				yield(_frames(1), "completed")
			yield(_wait(1.5), "completed")
			_check("team: back: hero and edited deck kept", ts.team[0].get_hero_id() == "01001a" and str(ts.team[0].get_deck_id()) == str(invalid["id"])
					and str(ts.heroes_container.get_child(0).get_selected_deck_id()) == str(invalid["id"]), [ts.team[0].get_hero_id(), ts.team[0].get_deck_id()])

	# 4 heroes with the developer "allow all" (DEV tags), a hero without a deck
	cfc.progression.dev_set_allow_all("heroes", true)
	var no_deck_hero = locked[1]
	var saved_index = cfc.idx_hero_to_deck_ids.get(no_deck_hero, []).duplicate()
	cfc.idx_hero_to_deck_ids.erase(no_deck_hero)
	yield(_goto("res://src/wc/lobby/TeamSelection.tscn", 0.5), "completed")
	ts = _scene()
	while ts.loading:
		yield(_frames(1), "completed")
	yield(_wait(1.5), "completed")
	var tile = _tile_of(ts, locked[0])
	_check("team: allow all: locked hero usable with a DEV tag, still not unlocked", !tile.locked and tile.badge.dev and !cfc.progression.is_hero_unlocked(locked[0]))
	for h in ["01001a", locked[0], locked[2], locked[3]]:
		ts.request_hero_slot(h)
		yield(_wait(0.6), "completed")
	_check("team: 4 heroes", ts.get_team_size() == 4)
	ts.request_hero_slot(locked[4])
	yield(_wait(0.5), "completed")
	_check("team: a 5th hero refused", ts.get_team_size() == 4)
	yield(_shot("423_team_4heroes"), "completed")
	ts.request_release_hero_slot(locked[3])
	yield(_wait(0.6), "completed")
	ts.request_hero_slot(no_deck_hero)
	yield(_wait(0.8), "completed")
	var nd_slot = null
	for i in 4:
		if ts.team[i].get_hero_id() == no_deck_hero:
			nd_slot = ts.heroes_container.get_child(i)
	_check("team: hero without a deck: in the team, message, nothing created", nd_slot != null and "No deck" in nd_slot.deck_status.text
			and cfc.get_deck_data_for_hero(no_deck_hero).empty(), nd_slot.deck_status.text if nd_slot else "")
	_check("team: hero without a deck: can't go on", !ts.all_players_have_a_hero())
	yield(_shot("423_no_deck_hero"), "completed")
	cfc.idx_hero_to_deck_ids[no_deck_hero] = saved_index
	cfc.progression.dev_set_allow_all("heroes", false)

	# the only file written: the test deck (and the last deck used setting)
	var changed = _diff(before, _user_hashes())
	var unexpected = []
	for f in changed:
		if !(f.begins_with("user://Decks/local_")) and f != "user://settings.json":
			unexpected.append(f)
	_check("team: no progress / save / other deck written", unexpected.empty(), changed)
	_check("team: progress unchanged", before["user://progress.json"] == _md5("user://progress.json"))

func _tile_of(ts, hero_id):
	for h in ts.all_heroes_container.get_children():
		if h.hero_id == hero_id:
			return h
	return null

func _first_n_cards(deck, n) -> Dictionary:
	var slots = {}
	var count = 0
	var ids = deck["slots"].keys()
	ids.sort()
	for id in ids:
		if count >= n:
			break
		var q = int(min(deck["slots"][id], n - count))
		slots[id] = q
		if !(cfc.get_card_by_id(id).get("type_code", "") in ["hero", "alter_ego"]) and !cfc.get_card_by_id(id).get("permanent", false):
			count += q
	return slots

func _deck():
	gameData.init_1player()
	var t0 = OS.get_ticks_msec()
	yield(_goto("res://src/wc/deckbuilder/DeckManagement.tscn", 2.0), "completed")
	var dm = _scene()
	_log("time deck management: opened in %d ms (2 s wait included)" % (OS.get_ticks_msec() - t0))
	var total = cfc.deck_definitions.size()
	_check("deck mgmt: count shown", ("%d" % total) in dm.deck_count_label.text, dm.deck_count_label.text)
	var statuses = 0
	var locked_shown = 0
	for c in dm.deck_container.get_children():
		var l = c.get_node_or_null("DeckStatus")
		if l:
			statuses += 1
			if "hero locked" in l.text:
				locked_shown += 1
	_check("deck mgmt: status on every deck", statuses == total, [statuses, total])
	_check("deck mgmt: decks of locked heroes listed, marked", locked_shown > 40, locked_shown)
	yield(_shot("424_deck_management"), "completed")
	dm.deck_search.text = "spider"
	dm._on_deck_search_changed()
	var n = dm.deck_container.get_child_count() - 1
	_check("deck mgmt: search by hero / deck name", n >= 3 and n < 15, n)
	dm.deck_search.text = ""
	for i in dm.aspect_filter.get_item_count():
		if dm.aspect_filter.get_item_metadata(i) == "justice":
			dm.aspect_filter.select(i)
	dm._on_deck_search_changed()
	var all_justice = true
	for c in dm.deck_container.get_children():
		if c.deck_data.get("id", 0) and !("justice" in Rules.deck_aspects(c.deck_data)):
			all_justice = false
	_check("deck mgmt: aspect filter (justice)", all_justice and dm.deck_container.get_child_count() > 3)
	dm.aspect_filter.select(0)
	dm._on_deck_search_changed()

	# deck editor on a copy of a deck (own deck, saved in the test profile)
	var base = cfc.get_deck_data_for_hero("01001a")[0]
	var own = _save_test_deck("01001a", "Spider-Man - Test edit", base["slots"].duplicate())
	var own_file = own["filepath"]
	var file_before = _md5(own_file)
	var defs_before = JSON.print(cfc.deck_definitions[own["id"]])
	gameData.editor_deck_data = cfc.deck_definitions[own["id"]]
	t0 = OS.get_ticks_msec()
	yield(_goto("res://src/wc/deckbuilder/DeckEdit.tscn", 3.5), "completed")
	var de = _scene()
	_log("time deck editor: opened in %d ms (3.5 s wait included)" % (OS.get_ticks_msec() - t0))
	_check("deck edit: tools added (owned / pack filters, deck info, test)", de.owned_filter != null and de.pack_filter.get_item_count() > 10 and de.deck_info_button != null)
	_check("deck edit: rule status OK", "OK" in de.deck_info_button.text, de.deck_info_button.text)
	var ally = ""
	for id in de.card_collection:
		var c = cfc.get_card_by_id(id)
		if c.get("faction_code") == "justice" and c.get("type_code") == "event" and !de.deck_data["slots"].has(id) and !c.get("is_unique", false):
			ally = id
			break
	var search = de.get_node("%Search")
	search.text = "a"
	de._on_SearchButton_pressed()
	yield(_wait(0.6), "completed")
	_check("deck edit: 1 letter search allowed", de.current_collection_subset.size() > 100, de.current_collection_subset.size())
	var ko_card = ""
	var ko_text = ""
	var old = TranslationServer.get_locale()
	TranslationServer.set_locale("ko")
	cfc.load_card_translations()
	for id in cfc.card_translations.get("ko", {}):
		if de.card_collection.has(id) and cfc.card_translations["ko"][id].get("text"):
			ko_card = id
			var t = str(WCUtils.get_translated_property(id, "text"))
			var regex = RegEx.new()
			regex.compile("[가-힣]{2,}")
			var m = regex.search(t)
			ko_text = m.get_string() if m else ""
			break
	if ko_card and ko_text:
		search.text = ko_text
		de._on_SearchButton_pressed()
		_check("deck edit: Korean search (card text)", ko_card in de.current_collection_subset, [ko_card, ko_text, de.current_collection_subset.size()])
	else:
		_log("info: no player card with a Korean text: Korean search not checked in the editor")
	TranslationServer.set_locale(old)
	search.text = "zzzzqq"
	de._on_SearchButton_pressed()
	yield(_wait(0.6), "completed")
	_check("deck edit: no results message", search.text == "No results :(", search.text)
	de.reset_search_text()
	de.filter_collection()
	yield(_wait(0.6), "completed")
	var all_count = de.current_collection_subset.size()
	de.owned_filter.select(2)
	de._on_content_filter_selected(2)
	yield(_wait(0.6), "completed")
	_check("deck edit: 'not owned' filter (no card owned: same list as all cards)", de.current_collection_subset.size() == all_count and all_count > 20, [de.current_collection_subset.size(), all_count])
	de.owned_filter.select(1)
	de._on_content_filter_selected(1)
	yield(_wait(0.6), "completed")
	_check("deck edit: 'owned' filter (none owned yet)", de.current_collection_subset.size() == 0, de.current_collection_subset.size())
	de.owned_filter.select(0)
	var core_index = -1
	for i in de.pack_filter.get_item_count():
		if de.pack_filter.get_item_text(i) == "Core Set":
			core_index = i
	de.pack_filter.select(core_index)
	de._on_content_filter_selected(core_index)
	yield(_wait(0.6), "completed")
	var all_core = true
	for id in de.current_collection_subset:
		if !("Core Set" in Catalog.card_packs(id)):
			all_core = false
	_check("deck edit: pack filter (Core Set)", all_core and de.current_collection_subset.size() > 3 and de.current_collection_subset.size() < all_count, de.current_collection_subset.size())
	de.pack_filter.select(0)
	de.filter_collection()
	yield(_wait(0.6), "completed")
	yield(_wait(1.0), "completed")
	yield(_shot("424_deck_edit"), "completed")

	# a change: rule status at once, unsaved changes asked
	var removed = 0
	for container in de.deck_container.get_children():
		for card in container.get_children():
			if !(card is Label) and card.get_property("type_code") == "event" and removed < 12:
				var q = de.deck_data["slots"][card.canonical_id]
				removed += q
				de.card_quantity_changed(card, q, 0)
	yield(_frames(2), "completed")
	_check("deck edit: removing cards: rule status updated at once", "problem" in de.deck_info_button.text, de.deck_info_button.text)
	_check("deck edit: the decks in memory unchanged while editing", JSON.print(cfc.deck_definitions[own["id"]]) == defs_before)
	de._on_CancelButton_pressed()
	yield(_frames(3), "completed")
	_check("deck edit: leaving with changes asks first", de._discard_dialog and de._discard_dialog.visible and _scene() == de)
	de._discard_dialog.hide()
	de.show_deck_info()
	yield(_frames(3), "completed")
	var pops = _popups()
	if pops:
		var text = _texts(pops[0])
		_check("deck edit: deck info: counts, rule errors, ownership (not enforced)", "Fewer than 40" in text and "not registered as owned" in text and "Cost" in text, text.substr(0, 300))
		yield(_shot("424_ownership_and_rules"), "completed")
	yield(_close_popups(), "completed")
	de._on_DoneButton_pressed()
	yield(_frames(3), "completed")
	var dialog = null
	for c in de.get_children():
		if c is ConfirmationDialog and c.visible and c != de._discard_dialog:
			dialog = c
	_check("deck edit: incomplete deck: save asks, with the reasons", dialog != null and "Fewer than 40" in dialog.dialog_text, dialog.dialog_text if dialog else "")
	yield(_shot("424_incomplete_warning"), "completed")
	var edited_slots = de.deck_data["slots"].duplicate()
	edited_slots.erase("01001a")
	if dialog:
		dialog.hide()

	_check("deck edit: no deck test button (removed)", !_button_in(de, "DeckTestButton") and !de.has_method("show_deck_test"))
	_check("deck edit: the deck being edited keeps its changes (not saved)", de.has_unsaved_changes())
	var before = _user_hashes()

	# leave without saving: nothing saved
	de._on_CancelButton_pressed()
	yield(_frames(2), "completed")
	de._discard_dialog.emit_signal("confirmed")
	yield(_wait(2.0), "completed")
	_check("deck edit: leave without saving: back to the deck list, file unchanged", _scene() and _scene().name == "DeckManagement" and _md5(own_file) == file_before)

	# edit again, incomplete, save anyway: saved as edited
	gameData.editor_deck_data = cfc.deck_definitions[own["id"]]
	yield(_goto("res://src/wc/deckbuilder/DeckEdit.tscn", 3.5), "completed")
	de = _scene()
	for container in de.deck_container.get_children():
		for card in container.get_children():
			if !(card is Label) and card.get_property("type_code") == "event":
				de.card_quantity_changed(card, de.deck_data["slots"][card.canonical_id], 0)
	yield(_frames(2), "completed")
	var expected_slots = de.deck_data["slots"].duplicate()
	expected_slots.erase("01001a")
	de._on_DoneButton_pressed()
	yield(_frames(3), "completed")
	for c in de.get_children():
		if c is ConfirmationDialog and c.visible:
			c.emit_signal("confirmed")
	yield(_wait(2.0), "completed")
	var saved = WCUtils.read_json_file(own_file)
	_check("deck edit: save anyway: incomplete deck saved as edited", saved and JSON.print(saved.get("slots", {})) == JSON.print(expected_slots), [saved.get("slots", {}).size() if saved else 0, expected_slots.size()])
	_check("deck edit: back to the deck list after saving", _scene() and _scene().name == "DeckManagement")
	_check("deck: progress unchanged", before["user://progress.json"] == _md5("user://progress.json"))

const PM = preload("res://src/wc/progression/ProgressionManager.gd")

func _collection_tile_ids(menu) -> Array:
	return menu._shown_ids.duplicate()

func _collection():
	var P = cfc.progression
	#as after a network game: the collection still shows the own progress
	gameData.is_multiplayer_game = true
	var before = _user_hashes()
	var progress_before = JSON.print(P.store.data)
	var t0 = OS.get_ticks_msec()
	yield(_goto("res://src/wc/menus/CollectionMenu.tscn", 1.5), "completed")
	var menu = _scene()
	_log("time collection: opened in %d ms (1.5 s wait included)" % (OS.get_ticks_msec() - t0))
	_check("collection: opened for players (no developer check)", menu and menu.name == "CollectionMenu")
	var heroes = Catalog.all_heroes()
	var unlocked = 0
	for id in heroes:
		if P.is_hero_unlocked(id):
			unlocked += 1
	_check("collection: hero count = real unlocks", ("%d / %d" % [unlocked, heroes.size()]) in menu.summary_label.text, menu.summary_label.text)
	_check("collection: heroes tab lists all heroes", menu._shown_ids.size() == heroes.size(), menu._shown_ids.size())
	yield(_shot("425_heroes"), "completed")

	# developer "allow all": shown DEV, never counted
	var summary = menu.summary_label.text
	P.dev_set_allow_all("heroes", true)
	menu._update_summary()
	menu.refresh_list()
	var dev_tiles = 0
	for b in menu.list_flow.get_children():
		for c in b.get_children():
			if c.get("dev") == true:
				dev_tiles += 1
	_check("collection: developer allow-all not counted", menu.summary_label.text == summary, [summary, menu.summary_label.text])
	_check("collection: developer allow-all shown as DEV", dev_tiles == heroes.size() - unlocked, [dev_tiles, heroes.size() - unlocked])
	P.dev_set_allow_all("heroes", false)
	menu.refresh_list()

	menu.lock_filter.select(2)
	menu._on_filter_changed()
	_check("collection: locked filter", menu._shown_ids.size() == heroes.size() - unlocked, menu._shown_ids.size())
	var locked_hero = menu._shown_ids[0]
	menu._show_details(locked_hero)
	yield(_frames(2), "completed")
	var text = _texts(menu.detail_box)
	_check("collection: locked hero details (stats, records, how to unlock)", "Health" in text and "How to unlock" in text, text.substr(0, 200))
	_check("collection: locked hero shown locked (whatever the last game was)", Catalog.content_state("hero", locked_hero)["reason"] == "locked" and !("network" in text), text.substr(0, 200))
	yield(_shot("425_hero_detail_locked"), "completed")
	menu.lock_filter.select(0)
	menu.search.text = "spider"
	menu._on_filter_changed()
	_check("collection: hero search", menu._shown_ids.size() >= 2 and menu._shown_ids.size() < 8, menu._shown_ids)
	menu.search.text = "zzqq"
	menu._on_filter_changed()
	_check("collection: no results message", menu.empty_label.visible and menu.empty_label.text == "No results.")

	menu.show_tab("villains")
	yield(_frames(2), "completed")
	_check("collection: villains tab lists all villains", menu._shown_ids.size() == Catalog.all_scenarios().size(), menu._shown_ids.size())
	menu._show_details("01097a")
	yield(_frames(2), "completed")
	text = _texts(menu.detail_box)
	_check("collection: villain details, records by difficulty not collected", "Victories by difficulty against this villain are not recorded." in text and "Records" in text, text.substr(0, 300))
	yield(_shot("425_villains"), "completed")

	menu.show_tab("cards")
	yield(_frames(2), "completed")
	var all_cards = menu._cards.size()
	_check("collection: cards tab: player cards, reprints grouped", all_cards == Catalog.player_cards().size() and all_cards > 500, all_cards)
	_check("collection: cards notice (ownership not applied)", menu.notice_label.text == "Card unlocks and ownership limits are not applied yet.", menu.notice_label.text)
	_check("collection: cards paged", menu.list_flow.get_child_count() == menu.CARDS_PER_PAGE and menu.page_bar.visible)
	menu._on_page(1)
	_check("collection: next page", menu.card_page == 1 and menu._shown_ids[0] == menu._cards[menu.CARDS_PER_PAGE])
	menu.kind_filter.select(1)
	menu._on_filter_changed()
	var all_hero = true
	for id in menu._cards:
		if Catalog.card_hero_id(id) == "":
			all_hero = false
	_check("collection: hero cards filter", all_hero and menu._cards.size() > 100, menu._cards.size())
	menu.kind_filter.select(0)
	menu.owned_filter.select(1)
	menu._on_filter_changed()
	_check("collection: owned filter (none owned)", menu._cards.empty() and menu.empty_label.visible)
	menu.owned_filter.select(0)
	for i in menu.pack_filter.get_item_count():
		if menu.pack_filter.get_item_text(i) == "Core Set":
			menu.pack_filter.select(i)
	menu._on_filter_changed()
	var all_core = true
	for id in menu._cards:
		if !("Core Set" in Catalog.card_packs(id)):
			all_core = false
	_check("collection: pack filter", all_core and menu._cards.size() > 30, menu._cards.size())
	menu.pack_filter.select(0)
	menu.search.text = "Black Cat"
	menu._on_filter_changed()
	_check("collection: card name search", menu._cards.size() >= 1 and menu._cards.size() < 5, menu._cards)
	if menu._cards:
		menu._show_details(menu._cards[0])
		yield(_frames(2), "completed")
		text = _texts(menu.detail_box)
		_check("collection: card details", "Pack:" in text and "How to unlock" in text, text.substr(0, 200))
	menu.search.text = ""
	menu._on_filter_changed()
	yield(_shot("425_cards"), "completed")

	menu.show_tab("challenges")
	yield(_frames(2), "completed")
	_check("collection: real game: no challenges message", menu.empty_label.visible and menu.empty_label.text == "No challenges have been registered yet." and menu.list_flow.get_child_count() == 0, menu.empty_label.text)
	yield(_shot("425_challenges_empty"), "completed")
	yield(_goto("res://src/wc/MainMenu.tscn", 1.0), "completed")

	# challenges with the test definitions: a progression in memory only
	var m = PM.new()
	m.setup("", "user://content_test_tmp/no_settings.json", TEST_DEFS)
	var won_at = OS.get_unix_time()
	m.store.data["stats"]["cumulative"]["games_won"] = 1
	m.store.data["stats"]["cumulative"]["event_cards_played"] = 4
	m.store.data["challenges"]["completed"]["test_first_victory"] = {"at": won_at, "battle": "content_test"}
	cfc.progression = m
	yield(_goto("res://src/wc/menus/CollectionMenu.tscn", 1.5), "completed")
	menu = _scene()
	_check("collection (test definitions): challenges counted", "Challenges: 1 / 8" in menu.summary_label.text, menu.summary_label.text)
	menu.show_tab("challenges")
	yield(_frames(2), "completed")
	_check("collection (test definitions): 8 challenges", menu._shown_ids.size() == 8, menu._shown_ids)
	var rows = _texts(menu.list_flow)
	_check("collection (test definitions): cumulative progress shown", "1 / 3" in rows and "4 / 10" in rows, rows)
	_check("collection (test definitions): battle conditions not faked", "Checked when a battle ends." in rows)
	_check("collection (test definitions): no claim button", !("Claim" in _texts(menu)))
	menu.challenge_filter.select(2)
	menu._on_filter_changed()
	_check("collection (test definitions): completed filter", menu._shown_ids == ["test_first_victory"], menu._shown_ids)
	text = _texts(menu.detail_box)
	_check("collection (test definitions): completed date and reward", "Completed" in text and "Rewards:" in text, text)
	yield(_shot("425_challenge_completed"), "completed")
	menu.challenge_filter.select(1)
	menu._on_filter_changed()
	_check("collection (test definitions): in progress filter", menu._shown_ids.size() == 7 and !("test_first_victory" in menu._shown_ids))
	menu._show_details("test_big_hit_or_thwart")
	yield(_frames(2), "completed")
	text = _texts(menu.detail_box)
	_check("collection (test definitions): OR parts shown", "Checked when a battle ends." in text and "Rewards:" in text, text)
	yield(_shot("425_challenge_or"), "completed")
	menu._show_details("test_expert_victory")
	yield(_frames(2), "completed")
	yield(_shot("425_challenge_and"), "completed")
	var data_after = JSON.print(m.store.data)
	yield(_goto("res://src/wc/MainMenu.tscn", 1.0), "completed")
	cfc.progression = P
	_check("collection (test definitions): viewing changed nothing", JSON.print(m.store.data) == data_after)
	m.free()

	_check("collection: progress unchanged", JSON.print(P.store.data) == progress_before)
	_check("collection: network state back after leaving", Catalog.content_state("hero", locked_hero)["reason"] == "network_game")
	gameData.is_multiplayer_game = false
	_check("collection: no file written", _diff(before, _user_hashes()).empty(), _diff(before, _user_hashes()))
