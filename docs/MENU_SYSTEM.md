# 메뉴 시스템

메인 메뉴와 하위 화면의 기능 구조, 화면 전환, 앞으로 연결할 기능의 위치를 정리한 문서입니다.
진행(해금·성장) 데이터는 `docs/PROGRESSION_SYSTEM.md`, 화면 디자인 규칙은 `docs/DESIGN_SYSTEM.md`를 참고하세요.

> 상태 표기: **[구현]** 동작하고 테스트됨 · **[기반]** 버튼·함수·연결 위치만 있음 · **[예정]** 기획 확정, 구현 안 됨 · **[유지]** 기존 기능 그대로

---

## 1. 메인 메뉴 구조

| 순서 | 메뉴 | 노드 (`MainMenu.tscn`) | 연결 | 상태 |
|---|---|---|---|---|
| 1 | 이어하기 CONTINUE | `%Continue` | `menus/ContinueGame.gd` | [기반] 항상 숨김 (자동 저장 미구현) |
| 2 | 새 게임 NEW GAME | `%SinglePlayer` | `lobby/TeamSelection.tscn` (싱글 플레이) | [구현] |
| 3 | 멀티플레이 MULTIPLAYER | `%Multiplayer` | `menus/MultiplayerMenu1.tscn` | [유지] |
| 4 | 덱 편집기 DECK BUILDER | `%DeckBuilder` | `deckbuilder/DeckManagement.tscn` | [유지] |
| 5 | 컬렉션 COLLECTION | `%Collection` | `menus/CollectionMenu.tscn` | [기반] 개발자에게만 보임, 임시 화면 |
| 6 | 설정 SETTINGS | `%Options` | `menus/OptionsMenu.tscn` (메인 메뉴 위에 열림) | [구현] |
| 7 | 게임 종료 EXIT GAME | `%Exit` | 종료 (로딩 오류 시 "Clear Cache & Exit") | [유지] |

부가 기능 (하단 정보 영역, `Main/Footer`):

| 항목 | 노드 | 상태 |
|---|---|---|
| 개발자 메뉴 | `%Developer` | [구현] 승인된 디버그 환경에서만 보임 |
| 크레딧 | `%Credits` | [유지] `menus/Credits.tscn` |
| 업데이트 내역 | `%LinkButton` (What's New?) | [유지] 기존 링크, `hide_whats_new` 내부 설정도 그대로 |
| 버전 정보 | `%VersionLabel` | [유지] `v. 1.10.0 (N cards)` |
| 개발자 임시 해금 표시 | `%DevIndicator` | [구현] 전체 허용이 켜져 있을 때만 |
| 상태·오류 안내 | `%FolderLabel`, `%DownloadInfo` | [유지] 로딩 진행률, 다운로드 상태, 네트워크 오류, 새 버전 안내 |

- 노드 이름 `SinglePlayer`, `Options`는 기존 이름을 유지했습니다(테스트·외부 도구 호환). 표시 문구만 NEW GAME / SETTINGS입니다.
- 버튼 노출 규칙은 `MainMenu._button_allowed()` 한 곳에 있습니다.
- 메인 메뉴의 TESTS 버튼, 전체화면 체크박스, 언어 선택 버튼은 제거했습니다. 각각 개발자 메뉴와 설정으로 옮겼습니다.
- 일반 메뉴의 사용자 폴더 경로는 숨겼습니다. 개발자 환경의 하단, 개발자 메뉴, 설정 > Advanced Settings에서 볼 수 있습니다.

### 로딩 중 동작 [유지]
- 카드 DB 다운로드, 카드 로딩·캐시, 이미지·음악 다운로드, 사용자 폴더 생성 로직은 바꾸지 않았습니다.
- 로딩 중에는 종료 버튼만 보입니다. 메뉴 버튼, 크레딧, 개발자 버튼은 로딩이 끝난 뒤 나타납니다.
- 스크립트 오류가 나면 제목이 "SCRIPT ERROR :("로 바뀌고 종료 버튼이 "Clear Cache & Exit"가 됩니다.

---

## 2. 표시 이름

| 항목 | 값 | 비고 |
|---|---|---|
| 화면 표시 이름 | **Marvel Champions** | `CFConst.DISPLAY_NAME` |
| 메인 메뉴 제목 | `MARVEL CHAMPIONS` (Bangers 텍스트 로고, 임시) | 최종 로고는 UI 4-4 |
| 비제휴 문구 | "Unofficial fan-made digital version" (`MENU_UNOFFICIAL_NOTICE`) | 제목 아래 |
| 창 제목 | `OS.set_window_title(CFConst.DISPLAY_NAME)` (메인 메뉴 `_ready`) | 실행 직후 잠깐 기존 이름(WC)이 보일 수 있음 |
| 내부 이름 | `WC` (project.godot `config/name`) | **변경 금지** |
| 사용자 데이터 | `user://` = `.../app_userdata/WC` | **변경 금지**, 이관 없음 |

- 기존 로고 이미지(`assets/icons/title_720.png`, `title.png`)와 `%TextureRect` 노드는 지우지 않고 숨겨 두었습니다.
- 크레딧, 라이선스, 원작자 정보, 비제휴 고지(`Credits.tscn`)는 그대로입니다.

---

## 3. 화면 전환 구조

```
Main Menu
├─ NEW GAME ─→ TeamSelection (히어로·덱) ─→ (빌런·시나리오 탭) ─→ GetReady ─→ Board
│                 ├─ CANCEL ─→ Main Menu
│                 └─ 덱 "Edit this deck" / "Create" ─→ DeckEdit ─→ (뒤로) ─→ TeamSelection (팀 복원)
├─ MULTIPLAYER ─→ MultiplayerMenu1 ─→ Host ─→ MultiplayerLobby ─→ TeamSelection ─→ Board
│                                    ├─ Join ─→ MultiplayerJoin ─→ MultiplayerLobby
│                                    └─ Cancel ─→ Main Menu
├─ DECK BUILDER ─→ DeckManagement ⇄ DeckEdit;  DeckManagement Back ─→ Main Menu
├─ COLLECTION (개발자) ─→ CollectionMenu ─→ Back ─→ Main Menu
├─ SETTINGS ─→ OptionsMenu (같은 화면 위 오버레이) ─→ CLOSE
├─ Developer (하단) ─→ DeveloperMenu (오버레이) ─→ CLOSE
├─ Credits (하단) ─→ Credits ─→ Back ─→ Main Menu
└─ EXIT ─→ 종료
```

- 장면 사이 상태는 기존 방식대로 `gameData.menu_command`, `gameData.editor_deck_data`, `cfc`로 전달합니다.
- **팀 선택 → 덱 편집 → 복귀 [구현, UI 4-2-2]:** 이전에는 덱 편집을 마치면 덱 관리 화면으로 가서 고른 팀이 사라졌습니다.
  - 이제 `HeroDeckSelect._remember_team_for_deck_editor()`가 팀을 `gameData.deck_editor_return`에 담습니다.
  - `DeckEdit.back_to_team_selection()`이 팀 선택 화면으로 돌아가 팀을 복원합니다(Drafter와 같은 `menu_command` 콜백 구조).
  - 저장한 덱은 새 내용으로, 취소한 덱은 원래 덱으로 돌아옵니다.
  - 싱글 플레이에서만 동작합니다. 메인 메뉴에 들어오면 남은 복귀 정보를 지웁니다.
- 모든 "뒤로"를 메인 메뉴 재로딩으로 통일하지 않았습니다. 설정과 개발자 메뉴는 오버레이라서 닫으면 메인 메뉴의 포커스가 돌아옵니다.
- 화면 전환 애니메이션은 디자인 단계(UI 4-4)에서 다룹니다.

---

## 4. 일반 플레이와 개발자 플레이

| | 일반 플레이어 | 개발자 (승인된 디버그 환경) |
|---|---|---|
| 판정 | 릴리스 빌드, 또는 `WC_PROGRESSION_DEV=0` | 디버그 빌드 + (에디터 바이너리 또는 `WC_PROGRESSION_DEV=1`) |
| 판정 함수 | `cfc.progression.dev_is_available()` (중복 구현 없음) | 같음 |
| 메인 메뉴 | 6개 버튼 + 크레딧 | + COLLECTION(미리보기), 하단 Developer, 사용자 폴더 경로 |
| 해금 | progress.json의 실제 해금 | 실제 해금 + 임시 전체 허용(선택) |
| 전투 기록 | progress.json에 반영 | 전체 허용·디버그 사용 전투는 반영 안 함 |

### 개발자 메뉴 (`src/wc/menus/DeveloperMenu.tscn`) [구현]
- **임시 전체 허용** 토글: 모든 히어로 / 모든 빌런 / 모든 카드
  - `cfc.progression.dev_set_allow_all()`을 그대로 씁니다. 메모리에만 있고 progress.json의 획득 목록은 바뀌지 않습니다.
  - 켜져 있으면 개발자 메뉴 상단과 메인 메뉴 하단(`DEV: ALL HEROES / VILLAINS (TEMPORARY)`)에 표시됩니다. 팀 선택 제목은 "(all unlocked!)"가 됩니다.
  - 켠 상태로 시작했거나 전투 중에 켠 전투는 `developer_allow_all`로 표시되어 기록되지 않습니다.
  - 카드 허용은 `ownership_enforced`가 켜질 때부터 실제 효과가 있습니다(현재는 모든 카드 사용 가능).
- **테스트 실행**: 기존 메인 메뉴 TESTS와 같은 `MainMenu._on_Tests_pressed()`입니다(`res://Test/_tests.txt`가 있으면 단일 실행, 없으면 병렬 sanity).
- **정보**: 해금 모드, 소유권 적용 여부, 해금 수, progress.json 상태, 복구 상태(읽기만), 사용자 폴더.
- 개발자 도구라서 영어로만 표시하고 번역하지 않습니다.

### 앞으로 개발자 메뉴로 옮길 것 [예정, UI 4-2-6]
- 인게임 옵션의 Tests, DEBUG, FORCE RESYNC
- 성능 측정, 고급 내부 설정
- 개발용 저장·불러오기·라운드 롤백(일반 플레이어용 수동 Save/Load를 없앤 뒤)
- 진행 시스템 테스트 도구(샌드박스, 강제 달성): API는 이미 있음

---

## 5. FREE PLAY 제거와 해금 호환 모드

**확정 정책:** 일반 플레이어에게 FREE PLAY를 제공하지 않습니다. 싱글 플레이는 항상 해금 시스템을 씁니다.

**구현 [구현]**
- `cfc.is_adventure_mode()`는 싱글 플레이면 항상 true입니다. 설정값을 읽지 않습니다.
- 설정 > Gameplay의 Adventure Mode 체크박스는 숨겼고 저장하지 않습니다. `settings.json`의 기존 `adventure_mode` 값은 지우지 않습니다.
- 예전에 Adventure Mode OFF였던 사용자도 progress.json에 기록된 해금 목록만 쓸 수 있습니다. 전에 접근하던 콘텐츠를 영구 획득으로 바꾸지 않았고, 해금 기록과 덱은 그대로입니다.
- 팀 선택 화면의 안내 문구에서 "설정에서 adventure mode를 끄세요"와 설정 링크를 뺐습니다.

**기존 해금 호환 모드를 유지하는 이유**
- 콘텐츠별 정식 해금 조건이 아직 설계되지 않았습니다.
- 그래서 `unlock_mode: legacy_adventure`(무작위 히어로·순차 빌런 해금), `ownership_enforced: false`(모든 카드 사용)를 유지합니다. 정식 도전 과제도 추가하지 않습니다.
- 플레이 기록은 계속 수집합니다. 조건이 준비되면 `challenges` 모드로 바꿉니다(`docs/PROGRESSION_SYSTEM.md` 5절).

---

## 6. 멀티플레이 해금 정책

**현재 [유지]**
- 접속 방식(ENet, RPC, 로비 서버, 포트), 카드 DB 검증·동기화는 바뀌지 않았습니다.
- 멀티플레이는 기존처럼 모든 히어로와 빌런을 선택할 수 있습니다(`is_adventure_mode()`가 false).
- 네트워크 전투는 `network` 문맥이라 progress.json에 기록하지 않습니다.
- 경고 문구("Multiplayer mode is untested…")는 `MultiplayerMenu1.tscn`의 `Label2`에 그대로 있습니다. 번역할 때는 이 영어 문장을 CSV 키로 추가하면 Godot가 자동으로 바꿔 표시합니다. 디자인 개편 때 키 방식으로 바꿀 수 있습니다.

**확정된 향후 정책 [예정]**
- 각 플레이어는 자신이 해금한 히어로를 사용합니다.
- 각 플레이어는 자신이 획득한 카드로 덱을 구성합니다.
- 시나리오는 호스트가 해금한 빌런 중에서 고릅니다. 난이도와 조우 세트도 호스트가 정합니다.
- 해금 기록은 플레이어별로 따로 관리하고, 각자 달성한 조건에 따라 보상을 받습니다.
- 필요한 작업: 플레이어별 해금·소유 정보 교환과 검증(호스트), 검증된 결과만 기록하는 네트워크 문맥, 보상 동기화.

---

## 7. 자동 저장과 이어하기

**최종 정책 [예정]**
- 일반 플레이어용 수동 Save / Load는 없앱니다.
- 안전한 행동 완료 시점마다 자동으로 저장합니다.
- 게임을 끈 뒤 이어하기를 지원하고, 강제 종료 시 마지막 정상 저장 상태부터 재개합니다.
- 이전 라운드 롤백은 개발자 기능으로 분리합니다.
- 싱글 플레이에서 진행 중인 전투는 하나만 유지합니다. 기존 전투가 있을 때 새 게임을 시작하면 확인을 받습니다.
- 게임 종료(나중에 이어하기)와 전투 포기(패배 처리 또는 버림)를 구분합니다.
- 성장 기록은 progress.json에 따로 저장합니다(이미 구현).

**이번 단계 [기반]**
- `src/wc/menus/ContinueGame.gd`
  - `is_supported()`, `has_continue()`: 지금은 항상 false
  - `get_info()`: 향후 히어로, 빌런, 라운드, 페이즈, 저장 시각
  - `start()`: 지금은 아무것도 하지 않음
- 메인 메뉴 `%Continue` 버튼이 맨 위에 있지만 `has_continue()`가 false라 누구에게도 보이지 않습니다.
- 기존 파일(수동 저장 `user://Saves/*.json`, 라운드 저장, `_restart.json`)은 이어하기 파일로 보지 않고 읽지도 않습니다.

**기존 Save / Load / Restart를 유지하는 이유:** 안정적인 자동 저장과 이어하기가 생기기 전에는 수동 저장이 유일한 저장 수단입니다. 인게임 옵션의 Load / Save / Restart는 그대로 둡니다.

**구현할 때 연결 지점**
1. 자동 저장 작성(엔진의 안전 시점)
2. `ContinueGame.has_continue()` / `get_info()` / `start()` 구현
3. `MainMenu._button_allowed("Continue")`는 이미 `has_continue()`를 봄
4. NEW GAME 누를 때 진행 중 전투 확인 창 추가(`MainMenu.on_button_pressed("SinglePlayer")`)

---

## 8. 컬렉션과 덱 테스트

**컬렉션 [기반 → UI 4-2-5]**
- 탭(예정): 히어로 / 빌런 / 카드 / 도전 과제
- 표시할 정보(예정): 전체 수, 획득 수, 미획득 콘텐츠, 해금 조건과 진행도, 완료한 도전 과제, 받은 보상, 빌런별 전투 기록
- 사용할 API: `cfc.progression`의 `get_unlock_info`, `get_challenge_progress`, `get_challenges_for_content`, `get_stat`, `is_card_owned`, `get_card_ownership` 등(`docs/PROGRESSION_SYSTEM.md` 11절)
- 현재: 메인 메뉴 COLLECTION은 개발자에게만 보입니다. `CollectionMenu.tscn`은 개수만 보여 주는 개발자 미리보기입니다. 개발자가 아니면 화면에 들어와도 바로 메인 메뉴로 돌아갑니다(빈 화면 없음).

**덱 편집기 [유지 → 예정]**
- 현재 기능은 그대로입니다: 덱 생성·편집·복제·삭제·내보내기, MarvelCDB 가져오기, 히어로 필터, 저장·불러오기. 게임패드 입력일 때 비활성화되는 기존 동작도 같습니다.
- 예정 기능:
  - 모든 히어로·카드 열람, 미획득 카드 포함 구성과 저장
  - 보유 여부 표시, 덱 규칙 검사, 전투 사용 가능 여부(`get_deck_ownership_status`)
- 덱 테스트(예정): 빌런 없이 시작 손패, 멀리건, 추가 드로우, 버리기를 시험합니다. 기록하지 않습니다(`deck_test` 문맥).

---

## 9. 설정과 개발자 메뉴 구분

**설정 (`OptionsMenu`, 메인 메뉴와 인게임이 같은 장면)**

| 위치 | 메인 메뉴에서 | 인게임에서 |
|---|---|---|
| 전체화면, 언어 (`%MenuDisplayOptions`) | 보임 [구현] | 숨김 |
| Gameplay / Mods / Advanced Settings | 보임 | 보임 |
| Load / Save / Restart / Main Menu / DEBUG·Tests | 숨김 | 보임 [유지] |

- **전체화면**
  - 기존 `cfc.set_fullscreen()`을 씁니다. 게임패드 입력이거나 `can_toggle_fullscreen`이 false면 숨깁니다(기존 조건).
  - 기본값은 project.godot의 전체화면입니다.
  - 값은 `game_settings.fullscreen`에 들어가고, 다른 설정이 저장될 때 함께 저장됩니다. 저장된 값이 true면 다음 실행 때 전체화면으로 시작합니다. 창 모드는 저장되어도 기본 전체화면을 따릅니다(기존 동작).
- **언어**
  - EN / FR / ES / KO, 기존 `cfc.change_locale()`을 쓰고 `settings.json`의 `lang`에 저장합니다.
  - 바꾸는 즉시 메인 메뉴 문구가 갱신됩니다(`MainMenu._on_locale_changed`).
- 설정 패널 제목은 "Settings"(`BTN_SETTINGS`)입니다.
- **예정 분류 (UI 4-2-6):** 게임플레이 / 화면 및 그래픽 / 사운드 / 언어 / 모드 및 사용자 그래픽 / 데이터 관리(진행 데이터 복구 안내 포함)

**개발자 메뉴:** 4절 참고. 일반 설정에는 개발자 기능을 두지 않는 것이 목표입니다. 지금은 인게임 옵션에 DEBUG·Tests가 남아 있습니다.

---

## 10. 사용자 데이터 경로 유지 원칙

- `user://` 폴더(`app_userdata/WC`), `settings.json`, `progress.json`, `Decks/`, `Saves/`, `Gfx/`, `Mods/` 경로와 이름을 바꾸지 않습니다.
- 표시 이름을 바꿔도 내부 이름과 데이터 경로는 바꾸지 않습니다. 데이터 이관이 필요 없습니다.
- 메뉴 작업은 사용자 데이터를 지우거나 다시 만들지 않습니다. 설정의 초기화 기능(Reset Settings, Delete…, Reset Everything)은 기존 그대로입니다.

---

## 11. 진행 데이터 복구 안내 연결 위치

- `MainMenu._progress_recovery_notice()`: 로딩이 끝난 뒤 `cfc.progression.get_recovery_status()`를 **읽기만** 합니다. 안내가 남아 있으면 로그에 한 줄을 남깁니다.
- `acknowledge_recovery_notice()`는 호출하지 않습니다. `pending_notice`, 손상 파일 보존본, 정상 진행 데이터는 그대로 둡니다.
- 실제 안내 UI는 데이터 관리 설정(UI 4-2-6)에서 이 함수 자리에 연결합니다.

---

## 12. 번역

새 키는 `Lang/translation.{en,ko,fr,es}.csv`에만 추가했습니다.

| 키 | EN | KO |
|---|---|---|
| `BTN_NEW_GAME` | New Game | 새 게임 |
| `BTN_CONTINUE` | Continue | 이어하기 |
| `BTN_COLLECTION` | Collection | 컬렉션 |
| `BTN_SETTINGS` | Settings | 설정 |
| `BTN_DEVELOPER` | Developer | 개발자 |
| `MENU_UNOFFICIAL_NOTICE` | Unofficial fan-made digital version | 비공식 팬메이드 디지털 버전 |
| `OPT_LANGUAGE` | Language | 언어 |

- 번역 바이너리(`*.translation`)는 Godot 에디터가 CSV를 다시 가져올 때 만들어집니다.
- 바이너리에 키가 아직 없으면 코드가 영어 문구를 대신 표시합니다(`MainMenu.translated()`). 키 이름이 화면에 그대로 나오는 일은 없습니다.
- 문자열을 이어 붙이지 않고 문장 단위 키를 씁니다.

---

## 13. 남은 결함과 다음 단계 연동 지점

| 다음 단계 | 연결 지점 |
|---|---|
| UI 4-2-3 히어로·덱·빌런 선택 개편 | `TeamSelection`, `HeroDeckSelect` (덱 편집 복귀 구조 유지) |
| UI 4-2-5 컬렉션 | `CollectionMenu.tscn`을 실제 화면으로 바꾸고, `MainMenu._button_allowed("Collection")`을 모두에게 열기 |
| UI 4-2-6 설정·개발자 도구 | `OptionsMenu` 분류, 인게임 DEBUG·Tests·롤백을 개발자 메뉴로, 복구 안내(`_progress_recovery_notice`) |
| 자동 저장·이어하기 | `ContinueGame.gd`, NEW GAME 확인 창 |
| UI 4-4 디자인 | 로고, 배경, 버튼 애니메이션, 코믹스 스타일 (`ComicTheme`, 전역 테마 교체 금지) |
| 멀티플레이 해금 | 6절 |

**알려진 결함 (이번 작업과 별개, 수정 안 함)**
- 게임 종료 정리 중 `CardTemplate.set_focus`의 "previously freed instance" 오류가 간혹 납니다.
- `OptionalConfirmation.force_select_by_title("yes")`가 확인 처리 뒤 취소 처리도 함께 호출합니다.
- 1인 TestSuite에서 Web-Shooter 플레이가 실행되지 않습니다(테스트 도구 제약).
- 실행 직후 창 제목이 잠깐 project.godot의 이름("WC")으로 보일 수 있습니다. project.godot는 바꾸지 않는 원칙이라 메인 메뉴에서 바꿉니다.
