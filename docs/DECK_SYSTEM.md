# 덱 시스템 (UI 4-2-3 ~ 4-2-4)

덱 선택(팀 선택), 덱 관리, 덱 편집, 덱 규칙 검사를 설명합니다.
진행·해금·소유권 자체는 `docs/PROGRESSION_SYSTEM.md`, 메뉴 흐름은 `docs/MENU_SYSTEM.md`를 보세요.

## 1. 파일

| 파일 | 역할 |
|---|---|
| `src/wc/content/DeckRules.gd` | 덱 규칙 검사 (팀 선택·덱 관리·덱 편집·덱 선택 팝업이 같은 결과를 씀) |
| `src/wc/content/DeckPicker.gd` | 팀 선택의 덱 상세/선택 팝업 |
| `src/wc/content/ContentDetails.gd` | 덱 요약·규칙·카드 목록 표시 (`fill_deck_summary`, `fill_rules`, `fill_deck_cards`) |
| `src/wc/deckbuilder/DeckManagement.gd` | 덱 관리 (검색·성향 필터·덱 수·덱 상태) |
| `src/wc/deckbuilder/DeckEdit.gd` | 덱 편집 (필터·검색·덱 정보·저장 확인) |
| `src/wc/lobby/HeroDeckSelect.gd` | 팀 선택 슬롯의 덱 목록, "Deck details", 상태 줄 |
| `Test/content/` | 집중 테스트 (`run_content_tests.sh unit / team / deck / collection / all / deck_return`) |

새 스크립트는 `class_name` 없이 `preload` 상수로 씁니다(project.godot를 바꾸지 않기 위해).

## 2. 덱 규칙 검사 (`DeckRules.validate(deck)`)

결과: `rules_checked`, `rules_valid`, `data_valid`, `data_errors`, `errors`, `warnings`, `unverified_rules`, `ownership_enforced`, `missing_cards`, `ownership_ok`, `stats`, `can_start_battle`. 각 문제는 `{code, message, cards}`입니다.

| 구분 | 코드 | 내용 |
|---|---|---|
| 데이터 오류 | `bad_data`, `unknown_hero`, `missing_cards`, `bad_quantity` | 손상된 덱, 데이터에 없는 히어로·카드, 잘못된 수량. 사용자의 덱 파일은 고치지 않고 표시만 |
| 오류 (전투 차단) | `not_player_card` | 조우·캠페인 카드 등 플레이어 덱에 넣을 수 없는 카드 (연결 영구 카드는 허용: Phoenix Force 등) |
| | `other_hero_card` | 다른 히어로의 전용 카드 |
| | `too_few` / `too_many` | 40장 미만 / 50장 초과 (영구·아이덴티티 카드 제외) |
| | `too_many_copies` | `deck_limit`, 히어로 카드 제한, "Max 1/2 per deck" 초과. 재수록 카드는 합산 |
| | `starting` | Starting 카드 2장 이상 |
| | `too_many_aspects` | 히어로가 허용하는 성향 수 초과 |
| 경고 | `few_aspects` | 쓸 수 있는 성향보다 적음 |
| | `hero_kit` | 히어로 전용 카드 구성이 히어로 세트와 다름 (양면 카드 뒷면 제외) |
| 미검증 | `deck_option` | 히어로 특수 덱 규칙(18001a, 33001a, 40001a, 50001a 등): 표시만 |

- 팩 수량 제한은 없습니다.
- 소유권: `ownership_enforced`가 false(현재)이면 미소유 카드는 표시만 하고 막지 않습니다.
- 통계(`stats`): 총 장수(영구 제외), 영구, 서로 다른 카드, 히어로 카드, 종류별, 성향별, 비용별(0~5, 6+, X, -), 미소유, 알 수 없는 카드. 모두 수량 기준입니다. X 비용(데이터 -1)은 "X", 비용 없는 카드는 "-"로 따로 셉니다.
- 기본 제공 덱 59개(로드되는 히어로의 덱)는 모두 오류·경고 없이 통과합니다.

## 3. 팀 선택에서 (UI 4-2-3)

- 슬롯마다 "Deck details" 버튼과 상태 줄("Cards: 40  Deck rules: OK"). 3~4명일 때는 버튼 글자색과 툴팁으로 표시합니다.
- 덱 선택 팝업(`DeckPicker`): 이 히어로의 덱만, 검색·성향 필터, 상세(통계·규칙·소유권·전투 사용 가능 여부·카드 목록, 카드 클릭 = 확대), "Use this deck" / "Edit deck" / 취소.
- 덱 없는 히어로: "(no deck)" 항목과 만들기/다운로드/드래프트. 진행할 수 없고 덱을 자동으로 만들지 않습니다.
- 출발 검사(`TeamSelection.launch_problems`): 싱글 플레이는 잠긴 콘텐츠와 덱 규칙·데이터 오류를 막고 이유를 표시합니다. 네트워크 게임은 새로 막지 않고 경고만 합니다. 자동 테스트는 검사를 건너뜁니다.

## 4. 덱 관리 (UI 4-2-4)

- 위쪽: 히어로 필터(기존) + 덱 이름·히어로 이름 검색 + 성향 필터(기본 = 성향 없는 덱) + 덱 수.
- 덱마다 상태 줄: "40 cards · rules OK · hero locked". 색: 정상(초록) / 경고·잠긴 히어로(노랑) / 규칙 문제(빨강). 툴팁과 선택한 덱의 제목에는 소유권까지 포함한 전체 설명.
- 잠긴 히어로의 덱도 그대로 보이고 편집·복제·삭제·내보내기를 할 수 있습니다.
- 덱 ID 체계, 새 덱/복제/MarvelCDB 다운로드, 전체 초기화는 기존 그대로입니다.

## 5. 덱 편집 (UI 4-2-4)

- 편집은 덱의 사본(`gameData.editor_deck_data.duplicate(true)`)에서 합니다. 저장하기 전에는 메모리의 덱(`cfc.deck_definitions`)과 파일이 바뀌지 않습니다.
- 카드 목록 필터: 성향·종류·비용(기존) + 소유(전체/소유/미소유) + 팩. 모든 카드를 소유와 관계없이 볼 수 있습니다. 다른 히어로의 전용 카드는 기존대로 넣을 수 없습니다.
- 검색: 1글자부터, 대소문자·공백 무시, 이름·부제·특성·문구를 영어와 현재 언어(한국어 카드 문구 포함)로 찾습니다(`ContentCatalog.card_matches`). 결과 없음은 기존 문구 "No results :(".
- 카드 목록에서 덱에 들어 있는 카드는 "In deck: n" 표시.
- 아래 줄: "Deck info (OK / n problem(s) / n warning(s))" — 카드를 바꾸면 바로 다시 검사합니다. 누르면 덱 정보 팝업(종류별·비용 분포, 오류·경고, 소유권, 카드 목록).
- 저장(DONE): 기존 "Enforce Deckbuilding rules" 토글과 "Save anyway" 확인을 그대로 씁니다. 이유 문구만 공통 규칙(`DeckRules`)에서 옵니다. 미완성 덱도 입력 그대로 저장되며 자동으로 고치지 않습니다.
- 취소(CANCEL): 저장하지 않은 변경(이름 또는 카드)이 있으면 "Keep editing / Leave without saving"을 묻습니다. 이 확인은 `ConfirmationDialog`라서 `OptionalConfirmation`의 이중 호출 문제와 관계없습니다.

## 6. 덱 테스트 (삭제됨)

UI 4-2-4에서 덱 편집의 "Test deck"(시작 손패·멀리건·뽑기·버리기 미리보기)을 만들었으나, 사용자가 화면을 확인한 뒤 게임의 핵심 기능에 비해 활용도가 낮다고 판단해 **기능 전체를 삭제**했습니다(UI 4-2-6 작업 중).

- 삭제: `src/wc/content/DeckTest.gd`, `src/wc/content/DeckTestPanel.gd`, 덱 편집의 "Test deck" 버튼과 진입 코드, 덱 테스트 전용 번역 키, 덱 테스트 자동 테스트.
- 새로운 형태의 덱 테스트는 예정에 없습니다.
- 실제 전투의 손패·셔플·멀리건·뽑기·버리기는 원래부터 별개 코드이며 바뀌지 않았습니다.
- `ProgressionManager`의 `deck_test` 진행 문맥(기록하지 않는 문맥)은 일반 진행 보호 구조의 일부라서 그대로 둡니다. 현재 이 문맥을 쓰는 화면은 없습니다.

## 7. 테스트

```
GODOT=/c/Godot/Godot_v3.5.3-stable_win64.exe WC_TEST_PROFILE=<격리 폴더> bash Test/content/run_content_tests.sh deck
```

- `deck_return`: 팀 선택에서 "Edit this deck"로 덱 편집 → 변경 없이 취소(팀 유지, 파일 변경 없음) → 다시 편집해 이름을 바꾸고 저장(팀 선택으로 돌아오고 저장한 덱이 선택됨, progress.json 변경 없음). 덱 테스트 버튼이 없는 것도 확인합니다.
- 실제 사용자 폴더(APPDATA)는 거부합니다. 실행마다 테스트 폴더의 설정·진행·덱을 초기화합니다.
- `WC_TEST_RESOLUTION`(기본 1920x1080), `WC_CONTENT_SHOTS`(스크린샷 폴더), `WC_TEST_LOCALE`(화면 확인용 언어. 검사는 영어 문구 기준).
