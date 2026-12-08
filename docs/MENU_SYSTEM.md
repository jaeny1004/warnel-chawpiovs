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
| 5 | 컬렉션 COLLECTION | `%Collection` | `menus/CollectionMenu.tscn` | [구현, UI 4-2-5] 모든 플레이어 |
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
- 일반 메뉴의 사용자 폴더 경로는 숨겼습니다. 개발자 환경의 하단과 개발자 메뉴 Debug에서 볼 수 있습니다(`hide_folder_label`이면 숨김). 일반 플레이어는 설정 > 데이터 관리의 "사용자 폴더 열기"로 폴더를 엽니다.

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
├─ DECK BUILDER ─→ DeckManagement ⇄ DeckEdit (⇄ 덱 정보 팝업);  DeckManagement Back ─→ Main Menu
├─ COLLECTION ─→ CollectionMenu (히어로 / 악당 / 카드 / 도전 과제 탭) ─→ Back(Esc) ─→ Main Menu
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

### 개발자 메뉴 (`src/wc/menus/DeveloperMenu.tscn`) [구현, UI 4-2-6 개편]
열 때와 모든 동작 직전에 `cfc.progression.dev_is_available()`를 다시 확인합니다. 권한이 없으면 열리지 않고, 열린 채 권한이 사라지면 아무 동작도 하지 않고 닫힙니다. 개발자 도구라서 영어로만 표시합니다. 메인 메뉴(하단 DEVELOPER)와 게임 메뉴(Developer, 개발자에게만 보임)가 같은 장면을 씁니다(`in_game`).

| 섹션 | 내용 |
|---|---|
| Tests | 테스트 필터 입력, Run tests. 메인 메뉴에서는 `MainMenu._on_Tests_pressed(filters)`(sanity가 아니면 단일 창), 게임 중에는 기존 `gameData.start_tests` |
| Content access | 임시 전체 허용 (히어로 / 악당 / 카드), 해금 정보. `dev_set_allow_all()`: 메모리에만 있고 progress.json의 획득 목록은 바뀌지 않음. 켠 전투는 `developer_allow_all`로 기록 제외 |
| Debug | 디버그 모드(기존 인게임 DEBUG), 인게임 디버그 입력창, 정보(해금 모드, 소유권, progress.json 상태, 사용자 폴더는 `hide_folder_label`이면 숨김), 복구 안내 보기 |
| Performance | FPS, 성능 측정(`perf_profiling`), 측정 결과 |
| Advanced | 고급 내부 설정(아래), 위험 작업 |

- **임시 전체 허용**은 켜져 있으면 개발자 메뉴와 메인 메뉴 상단(`DEV: ALL HEROES / VILLAINS (TEMPORARY)`)에 표시됩니다. 카드 허용은 `ownership_enforced`가 켜질 때부터 효과가 있습니다.
- **고급 내부 설정**: 플레이어 설정이 다루지 않는 settings.json 키(`SettingsModel.advanced_keys`). Apply는 모든 값을 먼저 검사하고(`validate_advanced`: 원래 타입 유지, 알려진 숫자는 범위 확인) 하나라도 틀리면 아무것도 저장하지 않고 오류를 표시합니다. Cancel은 저장된 값으로 되돌립니다.
- **위험 작업**: 캐시 비우기, 카드 이미지 삭제, 모드 팩 삭제(다음 시작 시), settings.json 삭제, 사용자 폴더 전체 삭제. 각각 무엇이 지워지는지 설명한 `ConfirmationDialog`로 확인받습니다(`OptionalConfirmation` 아님). 자세한 내용: `docs/SETTINGS_SYSTEM.md`.

### 앞으로 개발자 메뉴로 옮길 것 [예정]
- 개발용 저장·불러오기·라운드 롤백(일반 플레이어용 수동 Save/Load를 없앤 뒤)
- 진행 시스템 테스트 도구(샌드박스, 강제 달성): API는 이미 있음
- FORCE RESYNC: 게임 메뉴에 숨긴 채(기존 조건) 남아 있음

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

## 8. 컬렉션과 덱 편집기

**컬렉션 [구현, UI 4-2-5]** (자세한 내용: `docs/COLLECTION_SYSTEM.md`)
- 메인 메뉴 COLLECTION은 모든 플레이어에게 보입니다(`MainMenu._button_allowed("Collection")` = true). 개발자 메뉴는 그대로 개발자 전용입니다.
- 한 화면에 탭 4개: 히어로 / 악당 / 카드 / 도전 과제. 왼쪽 목록(검색·필터), 오른쪽 상세(팀 선택 상세와 같은 `ContentDetails`), 위쪽 요약(실제 해금 수만, 개발자 임시 허용 제외).
- 읽기 전용: 들어올 때마다 `cfc.progression`에서 새로 읽고, 진행 데이터·해금·보상을 바꾸지 않습니다. 받기 버튼 없음(보상은 완료 시 자동 지급).
- 실제 게임 정의에는 도전 과제가 없으므로 도전 과제 탭은 "아직 등록된 도전 과제가 없습니다."를 표시합니다.

**덱 편집기 [구현, UI 4-2-4]** (자세한 내용: `docs/DECK_SYSTEM.md`)
- 기존 기능 유지: 덱 생성·편집·복제·삭제·내보내기, MarvelCDB 가져오기, 히어로 필터, "Enforce Deckbuilding rules", "Save anyway". 게임패드 입력일 때 비활성화되는 기존 동작도 같습니다.
- 덱 관리: 이름·히어로 검색, 성향 필터, 덱 수, 덱마다 규칙 상태·히어로 잠김 표시(잠긴 히어로의 덱도 보이고 편집 가능).
- 덱 편집: 소유·팩 필터, 1글자부터 현재 언어 검색, 카드 목록의 "덱에 n장", 덱 정보(종류·비용 분포·규칙 오류/경고·소유권), 저장하지 않은 변경 확인. 편집은 사본에서 하고 저장할 때만 반영합니다.
- 덱 테스트 [삭제]: UI 4-2-4에서 만들었으나 활용도가 낮다는 판단으로 UI 4-2-6 작업 중 기능 전체를 삭제했습니다(`docs/DECK_SYSTEM.md` 6절). 재구현 예정 없음.

---

## 9. 설정과 개발자 메뉴 구분 [구현, UI 4-2-6]

자세한 내용: `docs/SETTINGS_SYSTEM.md`.

**설정 (`src/wc/settings/SettingsPanel.gd`, `OptionsMenu` 안에서 열림)**
- 메인 메뉴 설정과 게임 중 설정이 같은 화면입니다. 6개 분류 탭: 게임플레이 / 화면 및 그래픽 / 사운드 / 언어 / 사용자 그래픽 및 모드 / 데이터 관리.
- 메인 메뉴에서는 설정이 바로 열리고, 아래 버튼이 닫기입니다. 게임 중에는 게임 메뉴 > 설정으로 열리고, 아래 버튼이 게임 메뉴로 돌아갑니다.
- 언어를 바꾸면 설정 화면이 그 언어로 다시 만들어집니다(같은 탭 유지).
- 개발자 기능(TESTS, DEBUG, 고급 설정, 위험 작업)은 일반 설정에 없습니다.

**게임 메뉴 (`OptionsMenu`, 게임 중)**

| 항목 | 노드 | 비고 |
|---|---|---|
| 설정 | `%SettingsButton` | 공통 설정 화면 |
| 불러오기 / 저장 / 재시작 | 기존 버튼 | [유지] 수동 저장. 자동 저장 안내 없음 |
| 개발자 | `%DeveloperButton` | 개발자에게만 보임, 개발자 메뉴(`in_game`) |
| 메인 메뉴 | 기존 버튼 | [유지] |
| 닫기 | 기존 버튼 | 게임으로 돌아가기 |

- 열려 있는 동안의 일시 정지 동작은 기존과 같습니다.
- TESTS / DEBUG / 성능 / 고급 설정은 일반 게임 메뉴에서 빠지고 개발자 메뉴로 옮겼습니다.
- 이어하기(`ContinueGame`)는 그대로 비활성입니다. 게임을 끌 때 자동 저장된다는 안내는 표시하지 않습니다(자동 저장 미구현).

---

## 10. 사용자 데이터 경로 유지 원칙

- `user://` 폴더(`app_userdata/WC`), `settings.json`, `progress.json`, `Decks/`, `Saves/`, `Gfx/`, `Mods/` 경로와 이름을 바꾸지 않습니다.
- 표시 이름을 바꿔도 내부 이름과 데이터 경로는 바꾸지 않습니다. 데이터 이관이 필요 없습니다.
- 메뉴 작업은 사용자 데이터를 지우거나 다시 만들지 않습니다.
- 설정 > 데이터 관리의 설정 초기화는 플레이어 설정만 기본값으로 돌립니다(언어·전체화면 유지, 진행·덱·저장 파일 유지). 파일을 지우는 작업은 개발자 메뉴 > Advanced의 위험 작업으로 옮겼습니다(`docs/SETTINGS_SYSTEM.md`).

---

## 11. 진행 데이터 복구 안내 [구현, UI 4-2-6]

- `src/wc/settings/RecoveryNotice.gd`: `cfc.progression.get_recovery_status()`의 상태(none / recovered_from_backup / rebuilt_from_settings / started_empty / corrupt_unpreserved)별 제목과 설명, 데이터 손실 가능성, 읽기 전용 여부, 보존한 손상 파일 수(경로는 표시 안 함), 시각.
- **메인 메뉴:** 로딩이 끝난 뒤 확인하지 않은 안내(`pending_notice`)가 있으면 한 번 엽니다(`MainMenu._progress_recovery_notice()`). 테스트 실행 창에서는 열지 않습니다.
- **설정 > 데이터 관리:** 복구 상태 한 줄과 "복구 안내 보기"로 언제든 다시 볼 수 있습니다. 개발자 메뉴 Debug에도 같은 버튼이 있습니다.
- **확인 처리:** "확인했습니다"를 누를 때만 `acknowledge_recovery_notice()`를 호출합니다. 닫기만 하면 다음에 다시 표시됩니다. 안내를 자동으로 지우지 않습니다. 손상 파일 보존본은 지우지 않습니다.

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
| UI 4-2-3 히어로·덱·빌런 선택 개편 | [완료] `TeamSelection`, `HeroDeckSelect`, `DeckPicker` |
| UI 4-2-4 덱 편집기 | [완료] `DeckManagement`, `DeckEdit` (`docs/DECK_SYSTEM.md`). 덱 테스트는 삭제 |
| UI 4-2-5 컬렉션 | [완료] `CollectionMenu` (`docs/COLLECTION_SYSTEM.md`). 실제 도전 과제 정의가 생기면 그대로 표시 |
| UI 4-2-6 설정·개발자 도구 | [완료] `SettingsPanel` 6분류, 게임 메뉴 정리, 개발자 메뉴 5섹션, 복구 안내 (`docs/SETTINGS_SYSTEM.md`). 롤백은 자동 저장 이후 |
| UI 4-4 디자인 자료 | 현재 화면 스크린샷: `docs/UI_SCREENSHOT_GUIDE.md` |
| 자동 저장·이어하기 | `ContinueGame.gd`, NEW GAME 확인 창 |
| UI 4-4 디자인 | 로고, 배경, 버튼 애니메이션, 코믹스 스타일 (`ComicTheme`, 전역 테마 교체 금지) |
| 멀티플레이 해금 | 6절 |

**알려진 결함 (이번 작업과 별개, 수정 안 함)**
- 게임 종료 정리 중 `CardTemplate.set_focus`의 "previously freed instance" 오류가 간혹 납니다.
- `OptionalConfirmation.force_select_by_title("yes")`가 확인 처리 뒤 취소 처리도 함께 호출합니다. (UI 4-2-4의 저장 확인·미저장 확인은 `ConfirmationDialog`를 써서 이 경로와 무관합니다.)
- 덱 편집 진입 시 "Signal '..._moved_to_board' is already connected" 엔진 로그가 납니다(기존).
- 1인 TestSuite에서 Web-Shooter 플레이가 실행되지 않습니다(테스트 도구 제약).
- 실행 직후 창 제목이 잠깐 project.godot의 이름("WC")으로 보일 수 있습니다. project.godot는 바꾸지 않는 원칙이라 메인 메뉴에서 바꿉니다.
