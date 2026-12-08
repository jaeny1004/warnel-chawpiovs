extends "res://Test/content/MenuTests.gd"
#
# UI screenshots before UI 4-4 (docs/UI_SCREENSHOT_GUIDE.md): a tour of the
# screens as they are, shot in the real game window with the card pictures
# of the test profile. Started by Test/content/take_ui_screenshots.sh
# (content test runner, isolated profile). Modes:
#   shots_player  a player (developer tools off: WC_PROGRESSION_DEV=0)
#   shots_dev     the developer tools (allow all, developer menu)
#   shots_ingame  a battle: board, game menu, settings, developer menu
# WC_SHOTS_SET=complex: only the complex screens (for 1280x720).
#
# Each shot is written to <WC_CONTENT_SHOTS>/<folder>/<id>[_1280].png and
# described in manifest_<mode>_<width>.json; every run then writes
# SCREENSHOT_INDEX.md and the contact sheets from all the manifests.
#
# Nothing here is a test: the checks of the flows used are logged, never
# failed. The dangerous actions are only opened (never confirmed). The user
# folder path is hidden (hide_folder_label, set by the runner).
#

const ContentUI = preload("res://src/wc/content/ContentUI.gd")
const CardZoom = preload("res://src/wc/content/CardZoom.gd")

const FOLDERS := ["01_main_menu", "02_hero_selection", "03_deck_selection", "04_villain_selection",
	"05_deck_management", "06_deck_editor", "07_collection", "08_settings", "09_developer",
	"10_multiplayer", "11_ingame", "12_dialogs"]

var manifest := []
var complex_only = OS.get_environment("WC_SHOTS_SET") == "complex"
var width := 1920

func _extra_mode(m):
	width = int(OS.window_size.x)
	match m:
		"shots_player":
			yield(_tour_player(), "completed")
		"shots_dev":
			yield(_tour_dev(), "completed")
		"shots_ingame":
			yield(_tour_ingame(), "completed")
		_:
			_log("unknown shots mode " + m)
			yield(_frames(1), "completed")
	yield(_write_index(), "completed")

# the checks of the flows: information only
func _check(name, ok, detail = ""):
	passed += 1
	_log(("note ok " if ok else "note: ") + name + ("  | " + str(detail) if str(detail) else ""))

func _access() -> String:
	return "개발자" if cfc.progression and cfc.progression.dev_is_available() else "일반 플레이어"

# one screenshot: info = {screen, entry, files, state, notes, complex}
func shot(folder: String, id: String, info: Dictionary):
	yield(_wait(info.get("wait", 0.6)), "completed")
	if complex_only and !info.get("complex", false):
		return
	if !shots_dir:
		return
	var file_id = id + ("" if width == 1920 else "_%d" % width)
	Directory.new().make_dir_recursive(shots_dir.plus_file(folder))
	yield(_frames(3), "completed")
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	var rel = folder + "/" + file_id + ".png"
	img.save_png(shots_dir.plus_file(rel))
	var entry = info.duplicate()
	entry.erase("wait")
	entry["file"] = rel
	entry["folder"] = folder
	entry["resolution"] = "%dx%d" % [img.get_width(), img.get_height()]
	entry["language"] = TranslationServer.get_locale()
	entry["access"] = info.get("access", _access())
	entry["mode"] = mode
	manifest.append(entry)
	var f = File.new()
	f.open(shots_dir.plus_file("manifest_%s_%d.json" % [mode, width]), File.WRITE)
	f.store_string(JSON.print(manifest, "\t"))
	f.close()
	_log("shot " + rel)

func _wait_team(ts):
	while ts and ts.loading:
		yield(_frames(1), "completed")
	yield(_wait(1.5), "completed")

# ------------------------------------------------------------ player

func _tour_player():
	var main = _scene()
	main.display_folder_info()
	yield(shot("01_main_menu", "main_menu_player", {"screen": "메인 메뉴 (일반 플레이어)", "entry": "게임 시작",
		"files": "src/wc/MainMenu.tscn, src/wc/MainMenu.gd", "state": "구현됨 (UI 4-2-2 메뉴 구조)",
		"notes": "텍스트 로고(최종 로고 미정), 개발자 버튼 없음. 아래 사용자 폴더 표시는 숨김 설정", "complex": true}), "completed")
	main.message_newer_version_available("9.9.9")
	yield(shot("01_main_menu", "update_notice", {"screen": "메인 메뉴 - 새 버전 안내", "entry": "시작 시 버전 확인 결과 (스크린샷은 버전 9.9.9로 흉내 낸 상태)",
		"files": "src/wc/MainMenu.gd (message_newer_version_available)", "state": "구현됨 (기존 기능). 표시 내용은 시뮬레이션",
		"notes": "왼쪽 아래 한 줄 링크로만 표시"}), "completed")
	main.display_folder_info()
	yield(_goto("res://src/wc/menus/Credits.tscn", 2.0), "completed")
	yield(shot("01_main_menu", "credits", {"screen": "크레딧", "entry": "메인 메뉴 > CREDITS",
		"files": "src/wc/menus/Credits.tscn, Credits.gd", "state": "기존 화면", "notes": "영문 텍스트 위주"}), "completed")

	yield(_team_shots(false), "completed")
	yield(_deck_management_shots(), "completed")
	yield(_deck_editor_shots(), "completed")
	yield(_collection_shots(), "completed")
	yield(_goto("res://src/wc/MainMenu.tscn", 3.0), "completed")
	yield(_settings_shots(), "completed")
	yield(_multiplayer_shots(), "completed")
	yield(_goto("res://src/wc/MainMenu.tscn", 3.0), "completed")

func _team_shots(dev: bool):
	gameData.init_1player()
	var suffix = "_dev" if dev else ""
	if dev:
		cfc.progression.dev_set_allow_all("heroes", true)
		cfc.progression.dev_set_allow_all("scenarios", true)
	yield(_goto("res://src/wc/lobby/TeamSelection.tscn", 0.5), "completed")
	var ts = _scene()
	yield(_wait_team(ts), "completed")
	var files = "src/wc/lobby/TeamSelection.tscn, TeamSelection.gd, HeroSelect.gd, HeroDeckSelect.gd"
	yield(shot("02_hero_selection", "hero_list" + suffix, {"screen": "팀 선택 - 히어로 목록" + (" (개발자 전체 허용, DEV 표시)" if dev else ""),
		"entry": "메인 메뉴 > 새 게임", "files": files, "state": "구현됨 (UI 4-2-3)",
		"notes": "잠긴 히어로는 그림 위 어두운 막과 자물쇠. 검색·필터 도구줄", "complex": true}), "completed")
	if dev:
		var four = ["01001a"]
		for tile in ts.all_heroes_container.get_children():
			if four.size() < 4 and tile.hero_id != "01001a" and tile.badge and tile.badge.dev:
				four.append(tile.hero_id)
		for h in four:
			ts.request_hero_slot(h)
			yield(_wait(0.6), "completed")
		yield(shot("02_hero_selection", "team_4heroes_dev", {"screen": "팀 선택 - 4명 (개발자 전체 허용)", "entry": "개발자 메뉴 > 콘텐츠 접근 > 전체 허용 후 새 게임",
			"files": files, "state": "구현됨", "notes": "개발자 임시 허용은 저장되지 않음", "complex": true}), "completed")
		cfc.progression.dev_set_allow_all("heroes", false)
		cfc.progression.dev_set_allow_all("scenarios", false)
		return
	ts.hero_toolbar["search"].text = "spider"
	ts._apply_hero_filter()
	yield(shot("02_hero_selection", "hero_search", {"screen": "팀 선택 - 히어로 검색", "entry": "검색 칸에 이름 입력",
		"files": files, "state": "구현됨 (UI 4-2-3)", "notes": "이름·얼터 에고 검색, 대소문자 무시"}), "completed")
	ts.hero_toolbar["search"].text = ""
	ts.hero_toolbar["filter"].select(2)
	ts._apply_hero_filter()
	yield(shot("02_hero_selection", "hero_filter_locked", {"screen": "팀 선택 - 잠긴 히어로 필터", "entry": "필터 > 잠김",
		"files": files, "state": "구현됨 (UI 4-2-3)", "notes": ""}), "completed")
	var locked_id = ""
	for h in ts.all_heroes_container.get_children():
		if h.locked:
			locked_id = h.hero_id
			break
	ts.hero_toolbar["filter"].select(0)
	ts._apply_hero_filter()
	ts.show_hero_details(locked_id)
	yield(shot("02_hero_selection", "hero_details_locked", {"screen": "히어로 상세 (잠김)", "entry": "히어로 그림 우클릭 / 상세 버튼",
		"files": "src/wc/content/ContentDetails.gd, InfoPopup.gd", "state": "구현됨 (UI 4-2-3)", "notes": "해금 조건 표시, 팀에 추가 없음", "complex": true}), "completed")
	yield(_close_popups(), "completed")
	ts.request_hero_slot("01001a")
	yield(_wait(1.0), "completed")
	yield(shot("02_hero_selection", "team_1hero", {"screen": "팀 선택 - 히어로 1명 선택", "entry": "해금된 히어로 클릭",
		"files": files, "state": "구현됨 (UI 4-2-3)", "notes": "슬롯마다 덱 목록·덱 상세·상태 줄", "complex": true}), "completed")

	# decks
	var decks = cfc.get_deck_data_for_hero("01001a")
	var invalid = _save_test_deck("01001a", "Spider-Man - Test 30", _first_n_cards(decks[0], 30))
	decks = cfc.get_deck_data_for_hero("01001a")
	var slot = ts.heroes_container.get_child(0)
	slot.refresh_decks(decks)
	yield(_frames(2), "completed")
	var pop = slot.deck_select.get_popup()
	pop.rect_global_position = slot.deck_select.rect_global_position + Vector2(0, slot.deck_select.rect_size.y)
	pop.popup()
	yield(shot("03_deck_selection", "deck_dropdown", {"screen": "덱 선택 드롭다운", "entry": "팀 슬롯의 덱 목록 열기",
		"files": "src/wc/lobby/HeroDeckSelect.gd", "state": "기존 기능 + 상태 줄 (UI 4-2-3)", "notes": "편집·만들기·다운로드·드래프트 항목 포함"}), "completed")
	pop.hide()
	ts.show_deck_picker(0)
	yield(_frames(3), "completed")
	var pops = _popups()
	if pops:
		var picker = pops[0]
		for i in picker.shown.size():
			if str(picker.shown[i]["id"]) == str(invalid["id"]):
				picker.deck_list.select(i)
				picker._on_deck_selected(i)
		yield(shot("03_deck_selection", "deck_picker", {"screen": "덱 선택 팝업 (덱 상세)", "entry": "팀 슬롯 > Deck details",
			"files": "src/wc/content/DeckPicker.gd", "state": "구현됨 (UI 4-2-3)", "notes": "규칙 문제가 있는 덱 선택 상태", "complex": true}), "completed")
		picker._on_use_pressed()
		yield(_frames(3), "completed")
	yield(_close_popups(), "completed")
	ts.select_tab("ScenarioSelectionTab")
	yield(_wait(1.0), "completed")
	var _p = ts.launch_problems()
	yield(shot("03_deck_selection", "rule_error", {"screen": "출발 검사 - 덱 규칙 오류", "entry": "규칙에 맞지 않는 덱으로 악당 탭",
		"files": "src/wc/lobby/TeamSelection.gd (launch_problems)", "state": "구현됨 (UI 4-2-3)", "notes": "출발 버튼 옆 이유 표시", "complex": true}), "completed")
	slot.select_deck(decks[0]["id"])
	yield(_wait(0.5), "completed")
	_p = ts.launch_problems()
	yield(shot("04_villain_selection", "villain_list", {"screen": "악당 선택 목록", "entry": "팀 선택 > 악당 탭",
		"files": "src/wc/lobby/ScenarioSelect.gd, TeamSelection.gd", "state": "구현됨 (UI 4-2-3)", "notes": "잠긴 악당 자물쇠, 오른쪽 시나리오 설정", "complex": true}), "completed")
	var locked_scen = null
	for sc in ts.all_scenarios_container.get_children():
		if sc.locked:
			locked_scen = sc
			break
	if locked_scen:
		locked_scen.action()
		yield(shot("04_villain_selection", "villain_details_locked", {"screen": "악당 상세 (잠김)", "entry": "잠긴 악당 클릭",
			"files": "src/wc/content/ContentDetails.gd (fill_scenario)", "state": "구현됨 (UI 4-2-3)", "notes": "주 계략·모듈·난이도·기록"}), "completed")
		yield(_close_popups(), "completed")
	ts.expert_mode.pressed = true
	yield(shot("04_villain_selection", "expert_mode", {"screen": "시나리오 설정 - 전문가 모드", "entry": "악당 탭 > Expert 체크",
		"files": "src/wc/lobby/TeamSelection.tscn", "state": "기존 기능", "notes": ""}), "completed")
	ts.expert_mode.pressed = false
	if !ts.get_node("%ModularButton").disabled:
		ts._on_ModularButton_pressed()
		yield(shot("04_villain_selection", "modular_selection", {"screen": "모듈 조우 세트 선택", "entry": "악당 탭 > 모듈 버튼",
			"files": "src/wc/lobby/TeamSelection.tscn (ModularSelection)", "state": "기존 기능", "notes": "", "complex": true}), "completed")
		ts._on_ModularOK_pressed()

func _deck_management_shots():
	yield(_goto("res://src/wc/deckbuilder/DeckManagement.tscn", 3.0), "completed")
	var dm = _scene()
	var files = "src/wc/deckbuilder/DeckManagement.tscn, DeckManagement.gd"
	yield(shot("05_deck_management", "deck_list", {"screen": "덱 관리 목록", "entry": "메인 메뉴 > 덱 편집기",
		"files": files, "state": "구현됨 (UI 4-2-4)", "notes": "덱마다 상태 줄 (장수·규칙·잠김)", "complex": true}), "completed")
	dm.deck_search.text = "spider"
	dm._on_deck_search_changed()
	var spider = cfc.get_deck_data_for_hero("01001a")
	if spider:
		dm.deck_selected(spider[0]["id"])
	yield(shot("05_deck_management", "deck_search_selected", {"screen": "덱 관리 - 검색과 덱 선택", "entry": "검색 칸 + 덱 클릭",
		"files": files, "state": "구현됨 (UI 4-2-4)", "notes": "선택한 덱 제목에 전체 상태"}), "completed")
	dm.deck_search.text = ""
	if dm.aspect_filter and dm.aspect_filter.get_item_count() > 2:
		dm.aspect_filter.select(2)
		dm._on_deck_search_changed()
		yield(shot("05_deck_management", "deck_filter_aspect", {"screen": "덱 관리 - 성향 필터", "entry": "성향 필터 선택",
			"files": files, "state": "구현됨 (UI 4-2-4)", "notes": ""}), "completed")
		dm.aspect_filter.select(0)
		dm._on_deck_search_changed()
	dm.ask_delete_deck()
	yield(_frames(3), "completed")
	yield(shot("12_dialogs", "delete_deck_confirm", {"screen": "덱 삭제 확인", "entry": "덱 관리 > 덱 선택 > 삭제",
		"files": files + " (ask_delete_deck)", "state": "기존 기능 (실행하지 않음)", "notes": "기본 ConfirmationDialog 모양"}), "completed")
	for c in dm.get_children():
		if c is ConfirmationDialog and c.visible:
			c.hide()
	dm.tab_select(dm.new_deck_menu)
	yield(shot("05_deck_management", "new_deck", {"screen": "새 덱 - 히어로 고르기", "entry": "덱 관리 > New deck",
		"files": files, "state": "기존 기능", "notes": "", "complex": true}), "completed")

func _deck_editor_shots():
	var deck = cfc.get_deck_data_for_hero("01001a")[0]
	gameData.editor_deck_data = deck
	yield(_goto("res://src/wc/deckbuilder/DeckEdit.tscn", 4.0), "completed")
	var de = _scene()
	var files = "src/wc/deckbuilder/DeckEdit.tscn, DeckEdit.gd"
	yield(shot("06_deck_editor", "editor", {"screen": "덱 편집기", "entry": "덱 관리 > 덱 선택 > Edit",
		"files": files, "state": "구현됨 (UI 4-2-4, 덱 테스트 버튼 삭제됨)", "notes": "소유·팩 필터, 덱 정보 버튼 (규칙 상태)", "complex": true}), "completed")
	var search = de.get_node("%Search")
	search.text = "spider"
	de._on_SearchButton_pressed()
	yield(shot("06_deck_editor", "search", {"screen": "덱 편집기 - 카드 검색", "entry": "검색 칸",
		"files": files + ", src/wc/content/ContentCatalog.gd (card_matches)", "state": "구현됨 (UI 4-2-4)", "notes": "현재 언어와 영어로 검색"}), "completed")
	de.reset_search_text()
	de.filter_collection()
	yield(_wait(0.6), "completed")
	CardZoom.open(de, "01002")
	yield(shot("12_dialogs", "card_zoom", {"screen": "카드 확대", "entry": "카드 클릭 (덱 편집기, 컬렉션, 덱 상세)",
		"files": "src/wc/content/CardZoom.gd", "state": "구현됨 (UI 4-2-3)", "notes": "실제 카드 이미지"}), "completed")
	var z = _scene().get_node_or_null("CardZoom")
	if z:
		z.queue_free()
	yield(_frames(2), "completed")
	de.show_deck_info()
	yield(shot("06_deck_editor", "deck_info", {"screen": "덱 정보 (통계·규칙·소유권)", "entry": "덱 편집기 > Deck info",
		"files": "src/wc/content/ContentDetails.gd (fill_deck_summary)", "state": "구현됨 (UI 4-2-4)", "notes": "종류별·비용 분포", "complex": true}), "completed")
	yield(_close_popups(), "completed")
	var removed = 0
	for container in de.deck_container.get_children():
		for card in container.get_children():
			if !(card is Label) and card.get_property("type_code") == "event" and removed < 12:
				var q = de.deck_data["slots"][card.canonical_id]
				removed += q
				de.card_quantity_changed(card, q, 0)
	yield(_frames(2), "completed")
	yield(shot("06_deck_editor", "rules_problem", {"screen": "덱 편집기 - 규칙 문제 표시", "entry": "카드를 빼서 40장 미만",
		"files": files, "state": "구현됨 (UI 4-2-4)", "notes": "Deck info 버튼 색과 문구가 바로 바뀜"}), "completed")
	de._on_DoneButton_pressed()
	yield(_frames(3), "completed")
	yield(shot("12_dialogs", "deck_rule_warning", {"screen": "덱 저장 - 규칙 경고", "entry": "규칙에 맞지 않는 덱에서 DONE",
		"files": files + " (_on_DoneButton_pressed)", "state": "기존 기능 + 공통 규칙 문구 (실행하지 않음)", "notes": "Save anyway / 취소"}), "completed")
	for c in de.get_children():
		if c is ConfirmationDialog and c.visible:
			c.hide()
	de._on_CancelButton_pressed()
	yield(_frames(3), "completed")
	yield(shot("12_dialogs", "unsaved_deck", {"screen": "저장하지 않은 변경 확인", "entry": "변경 후 CANCEL",
		"files": files + " (ask_discard_changes)", "state": "구현됨 (UI 4-2-4)", "notes": "Keep editing / Leave without saving"}), "completed")
	if de._discard_dialog:
		de._discard_dialog.hide()

func _collection_shots():
	gameData.is_multiplayer_game = true
	yield(_goto("res://src/wc/menus/CollectionMenu.tscn", 2.0), "completed")
	var menu = _scene()
	var files = "src/wc/menus/CollectionMenu.tscn, CollectionMenu.gd"
	menu._show_details("01001a")
	yield(shot("07_collection", "heroes", {"screen": "컬렉션 - 히어로 탭 (상세)", "entry": "메인 메뉴 > 컬렉션",
		"files": files, "state": "구현됨 (UI 4-2-5)", "notes": "해금 수 요약, 오른쪽 상세", "complex": true}), "completed")
	menu.lock_filter.select(2)
	menu._on_filter_changed()
	if menu._shown_ids:
		menu._show_details(menu._shown_ids[0])
	yield(shot("07_collection", "hero_locked", {"screen": "컬렉션 - 잠긴 히어로 상세", "entry": "필터 잠김 + 히어로 선택",
		"files": files, "state": "구현됨 (UI 4-2-5)", "notes": "해금 조건 표시"}), "completed")
	menu.lock_filter.select(0)
	menu.show_tab("villains")
	yield(_frames(2), "completed")
	menu._show_details("01097a")
	yield(shot("07_collection", "villains", {"screen": "컬렉션 - 악당 탭", "entry": "컬렉션 > 악당",
		"files": files, "state": "구현됨 (UI 4-2-5)", "notes": "", "complex": true}), "completed")
	menu.show_tab("cards")
	yield(_frames(2), "completed")
	if menu._cards:
		menu._show_details(menu._cards[0])
	yield(shot("07_collection", "cards", {"screen": "컬렉션 - 카드 탭", "entry": "컬렉션 > 카드",
		"files": files, "state": "구현됨 (UI 4-2-5)", "notes": "40장씩 페이지, 팩·종류·소유 필터", "complex": true}), "completed")
	menu.show_tab("challenges")
	yield(shot("07_collection", "challenges_empty", {"screen": "컬렉션 - 도전 과제 (실제 정의: 없음)", "entry": "컬렉션 > 도전 과제",
		"files": files, "state": "구현됨 (UI 4-2-5), 실제 과제 미정", "notes": "빈 상태 안내"}), "completed")
	# the challenges of the test definitions, in a memory-only progression
	var real = cfc.progression
	var m = PM.new()
	m.setup("", "user://content_test_tmp/no_settings.json", TEST_DEFS)
	m.store.data["stats"]["cumulative"]["games_won"] = 1
	m.store.data["stats"]["cumulative"]["event_cards_played"] = 4
	m.store.data["challenges"]["completed"]["test_first_victory"] = {"at": OS.get_unix_time(), "battle": "content_test"}
	cfc.progression = m
	yield(_goto("res://src/wc/menus/CollectionMenu.tscn", 2.0), "completed")
	menu = _scene()
	menu.show_tab("challenges")
	yield(_frames(2), "completed")
	menu._show_details("test_big_hit_or_thwart")
	yield(shot("07_collection", "challenges_test_definitions", {"screen": "컬렉션 - 도전 과제 (테스트 정의, 개발자 샌드박스)",
		"entry": "테스트 정의(data/progression/test)를 메모리 진행에 넣은 상태", "files": files + ", src/wc/content/ContentDetails.gd (fill_challenge)",
		"state": "구현됨 (UI 4-2-5). 실제 게임 과제 아님", "notes": "진행 막대, OR 조건", "complex": true}), "completed")
	menu._show_details("test_first_victory")
	yield(shot("07_collection", "challenge_completed", {"screen": "도전 과제 상세 - 완료", "entry": "위와 같음",
		"files": files, "state": "테스트 정의", "notes": ""}), "completed")
	cfc.progression = real
	gameData.is_multiplayer_game = false

func _settings_shots():
	var main = _scene()
	for c in Model.CATEGORIES:
		main.show_options(c)
		yield(shot("08_settings", "settings_" + c, {"screen": "설정 - " + _panel().tx(_panel().TAB_TITLES[c]), "entry": "메인 메뉴 > 설정 > " + c,
			"files": "src/wc/settings/SettingsPanel.gd, SettingsModel.gd, src/wc/menus/OptionsMenu.tscn/.gd", "state": "구현됨 (UI 4-2-6, 기능 위주)",
			"notes": "기존 어두운 테마. 코믹 디자인은 UI 4-4", "complex": true}), "completed")
		_options().close_me()
		yield(_wait(0.3), "completed")
	main.show_options("data")
	yield(_wait(0.4), "completed")
	var p = _panel()
	p._on_reset_settings()
	yield(shot("12_dialogs", "settings_reset_confirm", {"screen": "설정 초기화 확인 (실행하지 않음)", "entry": "설정 > 데이터 관리 > 설정 초기화",
		"files": "src/wc/settings/SettingsPanel.gd (confirm)", "state": "구현됨 (UI 4-2-6)", "notes": "진행·덱·저장 파일 유지 안내"}), "completed")
	var d = _dialog(_options(), "ConfirmResetSettings")
	if d:
		yield(_cancel(d), "completed")
	p._on_clear_cache()
	yield(shot("12_dialogs", "clear_cache_confirm", {"screen": "캐시 비우기 확인 (실행하지 않음)", "entry": "설정 > 데이터 관리 > 캐시 비우기",
		"files": "src/wc/settings/SettingsPanel.gd", "state": "구현됨 (UI 4-2-6)", "notes": ""}), "completed")
	d = _dialog(_options(), "ConfirmClearCache")
	if d:
		yield(_cancel(d), "completed")
	var n = p.show_recovery_notice()
	yield(shot("08_settings", "recovery_notice_none", {"screen": "진행 기록 복구 안내 (복구 없음)", "entry": "설정 > 데이터 관리 > 복구 안내 보기",
		"files": "src/wc/settings/RecoveryNotice.gd", "state": "구현됨 (UI 4-2-6)", "notes": ""}), "completed")
	n.close()
	_options().close_me()
	yield(_wait(0.3), "completed")
	# a pending notice, as the main menu shows it (a status given to the
	# notice: the progress of the test profile is not changed)
	var R = load("res://src/wc/settings/RecoveryNotice.gd")
	var cases = {"rebuilt_from_settings": "pending", "recovered_from_backup": "pending", "corrupt_unpreserved": "readonly"}
	for status in cases:
		var notice = R.new()
		notice.setup_notice({"status": status, "possible_data_loss": true, "pending_notice": true, "corrupt_files": ["x"], "at": OS.get_unix_time()})
		main.add_child(notice)
		notice.open(main.get_node("Main"))
		yield(shot("12_dialogs", "recovery_notice_" + status, {"screen": "진행 기록 복구 안내 - " + status, "entry": "시작 시 확인하지 않은 복구 안내가 있으면 메인 메뉴에서 표시 (상태를 넣어 표시한 화면)",
			"files": "src/wc/settings/RecoveryNotice.gd, src/wc/MainMenu.gd", "state": "구현됨 (UI 4-2-6). 실제 손상 파일 없이 상태만 흉내",
			"notes": "확인했습니다 = 확인 처리, 닫기 = 다음에 다시 표시"}), "completed")
		notice.close()
		yield(_frames(2), "completed")

func _multiplayer_shots():
	yield(_goto("res://src/wc/menus/MultiplayerMenu1.tscn", 2.0), "completed")
	yield(shot("10_multiplayer", "multiplayer_menu", {"screen": "멀티플레이 - Host / Join", "entry": "메인 메뉴 > 멀티플레이",
		"files": "src/wc/menus/MultiplayerMenu1.tscn/.gd", "state": "기존 화면 (네트워크 접속 없음)",
		"notes": "디버그 빌드에서는 JoinTests 버튼도 보임"}), "completed")
	# the room list without the lobby server (no request: address left empty
	# in memory only)
	var saved = cfc.game_settings.get("lobby_server", {}).duplicate(true)
	cfc.game_settings["lobby_server"] = {}
	yield(_goto("res://src/wc/menus/MultiplayerJoin.tscn", 2.0), "completed")
	yield(shot("10_multiplayer", "join_room_list", {"screen": "멀티플레이 - 방 목록 (서버 요청 없이)", "entry": "멀티플레이 > Join",
		"files": "src/wc/menus/MultiplayerJoin.tscn/.gd", "state": "기존 화면. 로비 서버 주소를 메모리에서 비워 요청 없이 촬영",
		"notes": "실제 방 목록 아님. 로비(MultiplayerLobby)는 네트워크 서버를 열어서 촬영하지 않음"}), "completed")
	cfc.game_settings["lobby_server"] = saved

# ------------------------------------------------------------ developer

func _tour_dev():
	var main = _scene()
	cfc.progression.dev_set_allow_all("heroes", true)
	main._update_dev_indicator()
	main.display_folder_info()
	yield(shot("01_main_menu", "main_menu_dev", {"screen": "메인 메뉴 (개발자, 전체 허용 켬)", "entry": "에디터 디버그 실행 또는 WC_PROGRESSION_DEV=1",
		"files": "src/wc/MainMenu.tscn/.gd", "state": "구현됨", "notes": "DEVELOPER 버튼, 위쪽 DEV 임시 허용 표시", "complex": true}), "completed")
	cfc.progression.dev_set_allow_all("heroes", false)
	main._update_dev_indicator()
	main.on_button_pressed("Developer")
	yield(_wait(0.5), "completed")
	var dev = main.get_node("DeveloperMenu")
	var names = {"Tests": "테스트", "Content access": "콘텐츠 접근", "Debug": "디버그", "Performance": "성능", "Advanced": "고급"}
	for s in dev.SECTIONS:
		dev.select_section(s)
		yield(shot("09_developer", "developer_" + s.replace(" ", "_").to_lower(), {"screen": "개발자 메뉴 - " + names[s],
			"entry": "메인 메뉴 > DEVELOPER", "files": "src/wc/menus/DeveloperMenu.tscn/.gd", "state": "구현됨 (UI 4-2-6, 영어 전용)",
			"notes": "고급 탭의 서버 주소는 공개 서비스 주소(기본값)", "complex": s == "Advanced"}), "completed")
	dev.select_section("Advanced")
	dev.nodes["AdvancedSettings"].get_node("glow_intensity").text = "abc"
	var _e = dev.apply_advanced()
	yield(shot("09_developer", "developer_advanced_error", {"screen": "개발자 메뉴 - 고급 설정 값 오류", "entry": "숫자 칸에 잘못된 값 + Apply",
		"files": "src/wc/menus/DeveloperMenu.gd, src/wc/settings/SettingsModel.gd (validate_advanced)", "state": "구현됨 (UI 4-2-6)", "notes": "저장하지 않음"}), "completed")
	dev.cancel_advanced()
	var dlg = dev._ask_dangerous(dev.DANGEROUS[4])
	yield(shot("12_dialogs", "delete_everything_confirm", {"screen": "전체 삭제 확인 (개발자, 실행하지 않음)", "entry": "개발자 메뉴 > 고급 > Delete everything",
		"files": "src/wc/menus/DeveloperMenu.gd", "state": "구현됨 (UI 4-2-6)", "notes": "취소함"}), "completed")
	if dlg:
		yield(_cancel(dlg), "completed")
	dev.close_me()
	main.show_options("gameplay")
	yield(shot("08_settings", "settings_gameplay_dev", {"screen": "설정 - 게임플레이 (개발자: 알림 Debug 단계 표시)", "entry": "개발자 환경에서 설정",
		"files": "src/wc/settings/SettingsPanel.gd", "state": "구현됨", "notes": ""}), "completed")
	_options().close_me()
	yield(_wait(0.3), "completed")
	yield(_team_shots(true), "completed")
	yield(_goto("res://src/wc/MainMenu.tscn", 3.0), "completed")

# ------------------------------------------------------------ in game

func _tour_ingame():
	yield(_launch_battle(), "completed")
	yield(shot("11_ingame", "battle", {"screen": "전투 화면 (Spider-Man / Rhino, 첫 플레이어 턴 전후)", "entry": "새 게임 > 출발",
		"files": "src/wc/Board.tscn, Board.gd", "state": "기존 화면 (UI 3 단계 연출)", "notes": "최소 촬영: 전투 화면은 UI 4-4 대상 아님", "complex": true, "wait": 2.0}), "completed")
	cfc.NMAP.board.show_options_menu()
	var o = _game_options()
	yield(shot("11_ingame", "game_menu", {"screen": "게임 메뉴 (일시 정지)", "entry": "전투 중 메뉴 버튼 / Esc",
		"files": "src/wc/menus/OptionsMenu.tscn/.gd", "state": "구현됨 (UI 4-2-6 정리)", "notes": "설정·불러오기·저장·재시작·개발자·메인 메뉴·닫기"}), "completed")
	o.on_button_pressed("SettingsButton")
	o.settings_panel.select_category("display")
	yield(shot("11_ingame", "ingame_settings", {"screen": "게임 중 설정 (공통 설정 화면)", "entry": "게임 메뉴 > 설정",
		"files": "src/wc/settings/SettingsPanel.gd", "state": "구현됨 (UI 4-2-6)", "notes": "아래 버튼이 뒤로(게임 메뉴)", "complex": true}), "completed")
	o.settings_panel.request_back()
	yield(_wait(0.3), "completed")
	o.on_button_pressed("DeveloperButton")
	yield(_wait(0.4), "completed")
	o.developer_menu.select_section("Tests")
	yield(shot("11_ingame", "ingame_developer", {"screen": "게임 중 개발자 메뉴 (TESTS / DEBUG 이동 위치)", "entry": "게임 메뉴 > 개발자",
		"files": "src/wc/menus/DeveloperMenu.gd (in_game)", "state": "구현됨 (UI 4-2-6)", "notes": "일반 게임 메뉴에서는 TESTS/DEBUG 제거"}), "completed")
	o.developer_menu.close_me()
	o.close_me()
	yield(_wait(0.4), "completed")
	_set_dev(false)
	cfc.NMAP.board.show_options_menu()
	yield(shot("11_ingame", "game_menu_player", {"screen": "게임 메뉴 (일반 플레이어)", "entry": "릴리스 빌드와 같은 권한",
		"files": "src/wc/menus/OptionsMenu.gd", "state": "구현됨", "notes": "개발자 버튼 없음", "access": "일반 플레이어"}), "completed")
	o.close_me()
	_set_dev(true)
	yield(_wait(0.4), "completed")

# ------------------------------------------------------------ index and contact sheets

func _all_manifests() -> Array:
	var entries = []
	var dir = Directory.new()
	if dir.open(shots_dir) != OK:
		return entries
	dir.list_dir_begin(true, true)
	var f = dir.get_next()
	var names = []
	while f != "":
		if f.begins_with("manifest_") and f.ends_with(".json"):
			names.append(f)
		f = dir.get_next()
	names.sort()
	for n in names:
		var data = WCUtils.read_json_file(shots_dir.plus_file(n))
		if typeof(data) == TYPE_ARRAY:
			entries += data
	entries.sort_custom(self, "_entry_less")
	return entries

func _entry_less(a, b) -> bool:
	return a["file"] < b["file"]

func _md_cell(t) -> String:
	return str(t).replace("|", "/").replace("\n", " ")

func _write_index():
	if !shots_dir:
		yield(_frames(1), "completed")
		return
	var entries = _all_manifests()
	var lines = [
		"# UI 스크린샷 목록 (UI 4-4 이전)",
		"",
		"`Test/content/take_ui_screenshots.sh`로 만든 자료입니다 (`docs/UI_SCREENSHOT_GUIDE.md`). 격리 프로필, 실제 카드 이미지, 한국어. 원본 PNG는 폴더별로 그대로 두고, 미리보기는 `contact_sheet_*.png`에 있습니다.",
		"",
		"생성: " + Time.get_datetime_string_from_system().replace("T", " ") + ", 스크린샷 %d장" % entries.size(),
		"",
	]
	var folder = ""
	for e in entries:
		if e["folder"] != folder:
			folder = e["folder"]
			lines += ["", "## " + folder, "", "| 파일 | 화면 | 진입 경로 | 관련 파일 | 해상도 | 언어 | 권한 | 구현 상태 | 디자인 메모 |", "|---|---|---|---|---|---|---|---|---|"]
		lines.append("| %s | %s | %s | %s | %s | %s | %s | %s | %s |" % [_md_cell(e["file"]), _md_cell(e.get("screen", "")), _md_cell(e.get("entry", "")),
				_md_cell(e.get("files", "")), e["resolution"], e["language"], _md_cell(e["access"]), _md_cell(e.get("state", "")), _md_cell(e.get("notes", ""))])
	var missing = []
	for fo in FOLDERS:
		var found = false
		for e in entries:
			if e["folder"] == fo:
				found = true
		if !found:
			missing.append(fo)
	lines += ["", "## 촬영하지 않은 화면", "",
		"- 멀티플레이 로비(MultiplayerLobby): 화면을 열면 네트워크 서버(ENet 포트)를 열고 로비 서버에 요청하므로 촬영하지 않았습니다.",
		"- 덱 테스트: 기능을 삭제했습니다(UI 4-2-6).",
		"- 실제 손상된 progress.json에서 뜨는 복구 안내: 실제 데이터를 손상시키지 않고, 같은 화면을 상태 값으로 열어 촬영했습니다.",
	]
	if missing:
		lines.append("- 이번 실행에 없는 폴더: " + PoolStringArray(missing).join(", "))
	var f = File.new()
	f.open(shots_dir.plus_file("SCREENSHOT_INDEX.md"), File.WRITE)
	f.store_string(PoolStringArray(lines).join("\n") + "\n")
	f.close()
	_log("index: %d shots" % entries.size())
	yield(_contact_sheets(entries), "completed")

# contact sheets: the thumbnails with their file names, shot from the game
# window (pages of 4 x 4), at the window size of this run
func _contact_sheets(entries: Array):
	yield(_frames(1), "completed")
	var per_page = 16
	var pages = int(ceil(entries.size() / float(per_page)))
	var dir = Directory.new()
	if dir.open(shots_dir) == OK:
		dir.list_dir_begin(true, true)
		var fname = dir.get_next()
		while fname != "":
			if fname.begins_with("contact_sheet_") and fname.ends_with(".png"):
				dir.remove(fname)
			fname = dir.get_next()
	var layer = CanvasLayer.new()
	layer.layer = 128
	get_tree().root.add_child(layer)
	var size = get_viewport().get_visible_rect().size
	for page in pages:
		var bg = ColorRect.new()
		bg.color = Color("19263d")
		bg.rect_position = Vector2(-50, -50)
		bg.rect_size = size + Vector2(5000, 5000)
		layer.add_child(bg)
		var grid = GridContainer.new()
		grid.columns = 4
		grid.rect_position = Vector2(62, 62)
		grid.add_constant_override("hseparation", 12)
		grid.add_constant_override("vseparation", 6)
		bg.add_child(grid)
		var tw = (size.x - 12 * 5) / 4.0
		var th = (size.y - 12 * 2) / 4.0 - 30
		for i in range(page * per_page, min(entries.size(), (page + 1) * per_page)):
			var e = entries[i]
			var v = VBoxContainer.new()
			v.add_constant_override("separation", 2)
			var img = Image.new()
			var tex = ImageTexture.new()
			if img.load(shots_dir.plus_file(e["file"])) == OK:
				img.resize(int(tw), int(tw * img.get_height() / float(img.get_width())), Image.INTERPOLATE_BILINEAR)
				tex.create_from_image(img)
			var thumb = TextureRect.new()
			thumb.texture = tex
			thumb.rect_min_size = Vector2(tw, th)
			thumb.expand = true
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			v.add_child(thumb)
			v.add_child(ContentUI.label(e["file"], 14, ContentUI.COLOR_GOLD))
			grid.add_child(v)
		yield(_frames(4), "completed")
		var shot_img = get_viewport().get_texture().get_data()
		shot_img.flip_y()
		shot_img.save_png(shots_dir.plus_file("contact_sheet_%02d.png" % (page + 1)))
		bg.queue_free()
		yield(_frames(1), "completed")
	layer.queue_free()
	_log("contact sheets: %d" % pages)
