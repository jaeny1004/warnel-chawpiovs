# 02. 저장 시스템 분석

> 기준 커밋: `d04c00f`. 실험은 모두 격리 프로필(`APPDATA` 교체)에서 했고, 사용자 실제 저장 데이터는 읽거나 쓰지 않았습니다.

## 1. 결론 요약

| 질문 | 답 |
|---|---|
| 저장 기능이 있는가 | **있습니다.** 직렬화(`save_gamedata`)와 복원(`remote_load_gamedata`)이 모두 구현되어 있습니다. |
| 자동 저장이 있는가 | **부분적으로 있습니다.** 라운드가 끝날 때마다 `user://Saves/current_game/round_N.json`을 자동으로 씁니다. 용도는 **되감기(rollback)와 멀티플레이 불일치 복구**이고, 이어하기용이 아닙니다. |
| 이어하기가 있는가 | **없습니다.** `ContinueGame.SUPPORTED = false`라 메인 메뉴 버튼이 숨겨져 있습니다. 게임 시작 시 "지난 게임 불러오기" 제안 코드는 `return false`로 막혀 있습니다(원작자 이슈 #2 "loading games is flaky"). |
| 수동 저장이 있는가 | **있습니다.** 인게임 메뉴 Save/Load 버튼에서 파일 대화상자로 `user://Saves/*.json`에 저장합니다. |
| 저장 형식 | **JSON 텍스트**입니다(`JSON.print(savedata, "\t")`, `GameData.gd` 3509행). 테스트 시나리오 파일(`Test/*.json`)과 같은 형식이라 테스트 도구가 같은 로더를 씁니다. |
| 안전 저장(백업/손상 감지) | 게임 저장에는 **없습니다**(파일을 직접 덮어씀). 진행 기록(`progress.json`)에는 있습니다. |

## 2. 저장 기능

### 2-1. 진입점과 실제 함수

| 진입점 | 호출 위치 | 대상 파일 | 시점 |
|---|---|---|---|
| 게임 시작 시 재시작용 저장 | `Board.gd` 921행 (`post_cards_moved_load` 끝) | `user://Saves/_restart.json` | 게임 준비 완료 직후, 멀리건 전 |
| 라운드 자동 저장 | `PhaseContainer._systems_check()` 808행 → `GameData.systems_check()` 3647행 → `save_round(current_round - 1)` 977행 | `user://Saves/current_game/round_N.json` | 라운드 종료 후 `SYSTEMS_CHECK` 단계(1인 즉시, 멀티는 상태 비교 후 호스트만, 3675행) |
| 수동 저장 | `OptionsMenu.save_game()` 288행 → 파일 대화상자 → 333행 `gameData.save_gamedata_to_file(path)` | 사용자가 고른 `user://Saves/*.json` | 아무 때나(인게임 메뉴, 게임 일시정지 상태) |
| 동기 점검(파일 아님) | `GameData.get_my_system_status()` 3692행 | 메모리 → 해시 | 라운드마다 클라이언트끼리 비교 |
| 게임 기록(디버그) | `GameRecorder.gd` 40·56행 | `recorded_gameplay*.txt` | 시작/종료 |

실제 직렬화 순서(`GameData.save_gamedata()` 3453행)는 다음과 같습니다.

1. `phaseContainer.savestate_to_json()` → `{"phase": "PLAYER_TURN"}` (`PhaseContainer.gd` 794행, **단계 이름만** 저장)
2. 영웅마다 `HeroDeckData.savestate_to_json()` → 소유자, 덱 데이터 전체, 영웅 ID (`HeroDeckData.gd` 124행)
3. `cfc.NMAP.board.savestate_to_json()` (`Board.gd` 1675행): 모든 격자·더미·손패의 카드 목록을 **순서대로**, 어디에도 속하지 않은 카드는 `others`로
4. `scenario.save_to_json()` → 악당 계획 ID, 모듈 세트, 전문가 모드, 옵션 (`ScenarioDeckData.gd` 927행)
5. `round`, `rng`(시드 문자열), `rng_state`(RNG 내부 상태)
6. `theGameObserver.export_to_json()` → 지속 효과, 함수 재정의, 해제 조건, 추가 스크립트 보유 카드
7. (파일 저장일 때만) `cfc.progression.save_state()` → 이 전투의 진행 기록 세션(중복 집계 방지용)

> 진행 기록은 일부러 `save_gamedata()` 밖에 둡니다. 클라이언트끼리 해시를 비교할 때 기기별로 다른 값이 섞이지 않게 하기 위해서입니다(3503~3505행 주석).

### 2-2. 파일 경로와 폴더 관리

- `init_save_folder()`(949행)
  - 새 게임마다 기존 `current_game/`을 `previous_game/`으로 옮깁니다(`archive_save_folder()` 928행).
  - 그 뒤 `current_game/`을 비웁니다.
  - 그래서 **직전 한 판의 라운드 저장만 보존**됩니다.
- `get_ongoing_game()`(963행)은 `current_game/`에서 이름순 마지막 파일을 읽습니다. 다만 이 함수를 쓰는 `offer_to_load_last_game()`이 막혀 있어 실제로는 쓰이지 않습니다.
- **슬롯:** 자동 저장은 라운드별 파일입니다(되감기용). 이어하기 슬롯 개념은 없습니다. 수동 저장은 파일 이름 자체가 슬롯 역할을 합니다.
- **덮어쓰기:** `File.WRITE`로 바로 씁니다(3511행). 임시 파일, 검증, 백업이 없습니다. 쓰는 도중 프로그램이 죽으면 파일이 잘린 채 남을 수 있습니다(실험하지 않음, 코드 기준 판단).

### 2-3. 실측(격리 프로필, 1인, Spider-Man vs Rhino, 게임 시작 직후)

| 항목 | 값 |
|---|---|
| 시작 직후 `user://Saves/` | `_restart.json`, `current_game/round_0.json`, `previous_game/` |
| `save_gamedata()` 시간 | 약 1.6 ms |
| 파일 저장 전체(JSON 변환+쓰기) | 약 16 ms |
| 파일 크기 | 10,883 바이트 |
| 최상위 키 | `phase, heroes, board, scenario, round, rng, rng_state, game_observer, progression` |

> 정정: `round_0.json`은 `SYSTEMS_CHECK` 저장이 아니라, 게임 시작 직후 단계 진행에서 `systems_check()`가 한 번 불린 결과로 보입니다(`current_round - 1 = 0`). 정확한 첫 호출 경로는 추적하지 않았습니다.

## 3. 실제 저장 데이터 구조 (실측 파일 발췌)

아래는 이번에 격리 프로필에서 실제로 저장한 파일의 일부입니다. 실제 형식은 JSON입니다. 덱 데이터와 일부 더미는 줄였습니다.

```json
{
  "phase": "PLAYER_TURN",
  "heroes": [
    {"herodeckdata": {"owner": 1, "hero": "01001a",
                      "deck_data": {"id": 5, "name": "Spider-Man - Justice - Starter Deck", "hero_code": "01001a", "slots": {"…": 1}}}}
  ],
  "board": {
    "villain":   [{"card": "Rhino - 1 #01094", "owner_hero_id": 0, "guid": "guid_79"}],
    "schemes":   [{"card": "The Break-In! - 1B #01097b", "owner_hero_id": 0, "guid": "guid_82"}],
    "identity1": [{"card": "Peter Parker #01001b", "owner_hero_id": 1, "guid": "guid_47",
                   "tokens": {"_peter_resource": 1, "__can_change_form": 1}}],
    "hand1":     [{"card": "Heroic Intuition #01065", "owner_hero_id": 1, "guid": "guid_29"}],
    "deck1":     [{"card": "Strength #01090", "owner_hero_id": 1, "guid": "guid_37"}],
    "deck_villain": ["… 31장, 순서대로 …"],
    "set_aside": ["… 7장 …"], "removed_from_game": ["… 1장 …"],
    "discard1": [], "allies1": [], "upgrade_support1": [], "enemies1": [], "encounters_reveal1": []
  },
  "scenario": {"scheme_id": "01097a", "modular_encounters": ["bomb_scare"], "expert_mode": false,
               "scenario_options": {"expert_mode": false, "standard_override": "standard"}},
  "round": 1,
  "rng": ",N{7OY15t/",
  "rng_state": 5069003168084579300,
  "game_observer": {"removal_conditions": [], "extra_script_removal_conditions": [],
                    "cards_with_extra_scripts": [], "function_overrides": {}, "_objects": []},
  "progression": {"version": 1, "session": {"battle_id": "…"}}
}
```

카드 한 장에 저장될 수 있는 필드는 `WCCard.export_to_json()`(`src/wc/CardTemplate.gd` 5817~5871행) 기준으로 다음과 같습니다.

| 필드 | 의미 |
|---|---|
| `card` | `"이름 #카드ID"` (불러올 때 ID로 다시 찾음) |
| `owner_hero_id` | 소유 영웅 번호 |
| `guid` | 저장 시점의 인스턴스 ID |
| `exhausted` | 소진 |
| `inactive_attachment` | 비활성 부착물 |
| `is_viewed` | 공개 여부 표시 |
| `tokens` | 피해, 위협, 가속, 기절/혼란/강인함, 카운터, `__used_once_per_round` 같은 사용 표식 |
| `host`, `host_guid` | 부착 대상 |
| `encounter_status` | 조우 카드 상태 |
| `facedown_properties` | 뒷면으로 놓인 카드의 속성 |
| `script_variables` | 카드가 기억하는 값(배열이면 GUID 목록으로 변환) |
| `extra_scripts`, `extra_scripts_uid` | 다른 효과가 붙여 준 추가 능력 |
| `_dummy_alterants_cache` | 일부 수치 변경 캐시(시각 전용은 제외) |

## 4. 불러오기 기능

### 4-1. 실제 함수와 흐름

| 단계 | 함수 | 하는 일 |
|---|---|---|
| 1 | `WCUtils.read_json_file()` (`WCUtils.gd` 33행) | 파일 읽기, JSON 검증. 실패하면 `{}` 반환, `json_parse_error` 시그널 |
| 2 | `GameData.load_gamedata()` 3516행 | 실수를 정수로 되돌리고(`replace_real_to_int`) **모든 클라이언트에** `remote_load_gamedata` RPC |
| 3 | `remote_load_gamedata()` 3531행 | `cleanup_post_game()`으로 판 초기화 → 단계 → 팀(`HeroDeckData`) → 시나리오 → 보드 → 관찰자 → RNG → 시작 영웅 → 진행 기록 순으로 복원 |
| 4 | `Board.loadstate_from_json()` 1729행 | 보드 초기화 → 격자/더미별로 카드를 새로 생성(GUID 새로 발급, 옛 GUID→새 GUID 변환표 `_guid_translation`) → 부착 대상 연결 → `second_pass_load_json()`으로 GUID를 쓰는 스크립트 변수 복원 → `CARDS_PRELOADED_SKIP_LOAD` 단계 신호 |
| 5 | 보드 준비 단계 → `START_GAME` → `GameData.start_game()` 173행 | 게임 재개. 끝에 `remote_load_finalize()` → 요청자에게 완료 보고 → 모두 완료 시 `all_clients_game_loaded` |

### 4-2. 메인 메뉴 이어하기 활성화 조건

- `MainMenu._button_allowed("Continue")`(`MainMenu.gd` 299행)는 `ContinueGame.has_continue()`를 확인합니다.
- `ContinueGame.SUPPORTED = false`이므로 **항상 숨김**입니다.
- `ContinueGame.gd`에는 앞으로 연결할 인터페이스만 정의되어 있습니다: `is_supported()`, `has_continue()`, `get_info()`, `start()`.

### 4-3. 실패와 호환성

| 상황 | 현재 동작(코드 기준) |
|---|---|
| 파일 없음 | `read_json_file`이 `{}`를 반환합니다. 수동 Load(`OptionsMenu` 328행)는 `{}`를 그대로 `load_gamedata`에 넘깁니다. `remote_load_gamedata`는 `json_data["heroes"]`(3546행)를 바로 읽어 **스크립트 오류가 날 수 있습니다**. 라운드 되감기는 `!json`이면 메시지만 표시하고 멈춥니다(993행). |
| JSON 손상 | 위와 같이 `{}`가 반환됩니다. 손상 파일 격리나 백업 대체는 없습니다. |
| 일부 키 누락 | `scenario` 누락 시 악당 카드에서 시나리오를 추정합니다(3567~3576행, 테스트용 축약 파일 지원). `herodeckdata.owner` 누락 시 기본값을 씁니다. |
| 이전 버전 저장 | **저장 파일에 버전 필드가 없습니다.** 키가 없으면 기본값을 쓰는 방식의 느슨한 호환만 있습니다. 진행 기록만 `progression.version`을 가집니다. |
| 불러오기 중 실패 | 롤백이 없습니다. `cleanup_post_game()`으로 기존 판을 지운 뒤 복원하므로 **중간에 실패하면 이전 판도 사라진 상태**가 됩니다. 원작자 TODO "sanity check of the save file"(3539행)이 남아 있습니다. |
| 다른 인원수의 저장 | `offer_to_load_last_game()`에는 영웅 수 확인 코드가 있지만 실행되지 않습니다. 수동 Load에는 확인이 없습니다. |

## 5. 호출 흐름 (Mermaid)

### 5-1. 저장

```mermaid
sequenceDiagram
    autonumber
    participant PC as PhaseContainer
    participant GD as gameData
    participant BD as Board
    participant CARD as WCCard ×N
    participant OBS as GameObserver
    participant PM as ProgressionManager
    participant FS as user://Saves

    Note over PC: 라운드 종료 → ROUND_END(round+1) → SYSTEMS_CHECK
    PC->>PC: _systems_check(): would_be_ready_for_next_phase() 될 때까지 2초 간격 대기
    PC->>GD: systems_check()
    alt 1인
        GD->>GD: save_round(current_round-1)
    else 멀티
        GD->>GD: 모든 클라이언트 상태 해시 수집·비교
        GD->>GD: 호스트만 save_round(...)
    end
    GD->>GD: save_gamedata_to_file(path)
    GD->>PC: savestate_to_json() → {"phase"}
    GD->>GD: HeroDeckData.savestate_to_json() ×영웅
    GD->>BD: savestate_to_json()
    BD->>CARD: refresh_dummy_alterants(), export_to_json() (더미·격자 순서대로)
    GD->>GD: scenario.save_to_json(), round, rng, rng_state
    GD->>OBS: export_to_json()
    GD->>PM: save_state() (파일 저장일 때만)
    GD->>FS: JSON.print → File.WRITE (직접 덮어쓰기)
```

### 5-2. 불러오기

```mermaid
sequenceDiagram
    autonumber
    participant U as 사용자/되감기
    participant GD as gameData (요청자)
    participant ALL as gameData (모든 클라이언트)
    participant BD as Board
    participant PC as PhaseContainer
    participant PM as ProgressionManager

    U->>GD: read_json_file(path) → Dictionary
    U->>GD: load_gamedata(json)
    GD->>GD: replace_real_to_int(json)
    GD->>ALL: rpc remote_load_gamedata(json)
    ALL->>ALL: 일시정지, cleanup_post_game() (현재 판 전부 정리)
    ALL->>PC: loadstate_from_json() (단계 이름 → current_step, 완료 표시)
    ALL->>ALL: HeroDeckData 재생성 → set_team_data()
    ALL->>ALL: scenario.load_from_dict()
    ALL->>BD: loadstate_from_json()
    BD->>BD: reset_board(), 카드 새로 생성(새 GUID), 옛→새 GUID 변환표
    BD->>BD: 부착 연결, second_pass_load_json()
    BD-->>ALL: ready_for_step(CARDS_PRELOADED_SKIP_LOAD)
    ALL->>ALL: GameObserver.load_from_json(), set_seed(rng, rng_state)
    ALL->>PC: reset(false), assign_starting_hero()
    ALL->>PM: on_game_loaded(json) (같은 battle_id 유지 → 중복 집계 방지)
    BD->>BD: post_load_move → SCENARIO_DESCRIPTION → START_GAME
    BD->>ALL: gameData.start_game() → remote_load_finalize()
    ALL-->>GD: remote_load_game_data_finished
    GD-->>BD: (모두 완료) all_clients_game_loaded → 로딩 화면 해제
```

## 6. 게임 상태 직렬화 현황

분류 기준은 다음과 같습니다.

- **완료:** 저장·복원 확인
- **검증 필요:** 저장은 되지만 복원 동작은 확인하지 않음
- **일부:** 일부만 저장
- **미저장**
- **확인 불가**
- **불필요**

근거는 코드이고, ✔ 표시는 이번 왕복 실험으로 확인한 항목입니다.

| 항목 | 분류 | 근거 / 설명 |
|---|---|---|
| 히어로·일상 형태 | 완료 ✔ | 정체 카드 ID 자체가 형태입니다(`Peter Parker #01001b`). 형태 전환 가능 표식은 토큰 `__can_change_form`입니다. |
| 체력(피해) | 완료 ✔ | `tokens.damage`(실험에서 저장/복원 일치) |
| 소진 상태 | 완료 | `exhausted` 필드 → `exhaustme()` (5892행) |
| 손패·카드 순서 | 완료 ✔ | 더미 순서대로 배열로 저장합니다. 왕복 후 순서 일치. |
| 덱·카드 순서 | 완료 ✔ | `deck1` 34장 순서 일치 |
| 버린 더미 | 완료 | 더미 단위 저장(`discard1`, `discard_villain`) |
| 동료·지원·강화 | 완료 | 격자 단위 저장(`allies1`, `upgrade_support1`) |
| 악당·악당 단계 | 완료 ✔ | 단계별로 카드 ID가 다릅니다(`01094` = Rhino 1). |
| 하수인 | 완료 | `enemies1` 격자 |
| 부착물 | 검증 필요 | `host_guid` → 변환표로 다시 연결(`Board.gd` 1782~1786행). 이번 실험 상태에는 부착물이 없었습니다. |
| 주요/부가 음모 | 완료 ✔ | `schemes` |
| 위협·가속 토큰 | 완료 | 토큰. 가속은 주요 음모의 `acceleration` 토큰입니다(`GameData.gd` 644행). |
| 기절·혼란·강인함 | 완료 | 토큰 이름(`stunned`, `confused`, `tough`) |
| 카드별 카운터 | 완료 | 토큰 |
| 능력 사용 횟수 | 일부 | 카드 단위 "라운드/페이즈당 1회"는 토큰(`__used_once_per_round` 등)이라 저장됩니다. **카드 이름 단위 "라운드당 N장" 제한(`max_per_round`)은 `gameData.cards_played_this_round`를 쓰는데, 이 목록은 저장되지 않습니다**(`ScriptingEngine.gd` 4281~4290행). |
| 지속·일시 효과 | 일부 / 검증 필요 | 카드에 붙은 효과(`extra_scripts`, `_dummy_alterants_cache`, `script_variables`)와 `GameObserver`의 효과/해제 조건은 저장됩니다. 카드의 `temp_properties_modifiers`(`core/CardTemplate.gd` 248행)는 `export_to_json`에 없습니다. 실제로 이 값을 언제 쓰는지는 추적하지 않았습니다. |
| 라운드 | 완료 ✔ | `round` |
| 페이즈 | 일부 | **단계 이름만** 저장합니다. 그 단계의 진행 정도(예: 악당 활성화 중 몇 번째 공격자)는 없습니다. 불러오면 그 단계를 "완료"로 표시합니다(806행). 그래서 턴 시작/라운드 시작이 아닌 단계의 저장은 의미가 깨질 수 있습니다. |
| 현재 플레이어 | 일부 | 저장하지 않고 복원 시 `assign_starting_hero()`(3297행)가 내가 조작 가능한 첫 영웅을 고릅니다. |
| **선 플레이어** | **미저장** | `_first_player_hero_id`는 저장하지 않고, 불러올 때 `cleanup_post_game()`에서 1로 초기화됩니다(3427행). **2인 이상에서 라운드 저장을 불러오면 선 플레이어가 영웅 1로 돌아갑니다**(코드 확인, 실행 미검증). |
| 행동을 마친 플레이어 | 미저장 | `HeroPhase.current_state`(ACTIVE/FINISHED)를 저장하지 않습니다. 불러오면 모두 ACTIVE입니다. 라운드 저장 시점에는 모두 ACTIVE라 문제없고, 턴 중 수동 저장에서만 문제가 됩니다. |
| 조우 덱·부스트 | 일부 | 조우 덱(`deck_villain`)과 놓인 카드는 저장됩니다. **진행 중인 조우(`immediate_encounters`, `_current_encounter`)는 저장하지 않습니다.** 원작자가 "심각한 문제를 일으켜" 주석 처리했습니다(3484~3491행). 부스트로 붙은 카드는 `encounter_status`·부착으로 저장되지만 부스트 공개 과정 중의 상태는 없습니다. |
| 무작위 상태 | **일부(정밀도 손실)** | `rng`(시드)와 `rng_state`를 저장하지만, 64비트 정수가 JSON 숫자(배정밀도 실수)를 거치며 **하위 자릿수를 잃습니다**. 실측: 저장 전 `-2045440408714358792` → 불러온 후 `-2045440408714358784`. 불러온 뒤의 셔플·무작위 결과는 "저장하지 않았다면 나왔을 결과"와 달라집니다. 같은 파일을 모든 클라이언트가 같은 방식으로 읽으면 클라이언트끼리는 일치합니다. |
| 처리 중인 효과(스택) | 미저장 | `GlobalScriptStack.stack`과 `yield` 중인 코루틴은 직렬화할 수 없습니다. |
| 미해결 선택·난입·반응 | 미저장 | 선택 창 노드와 대기 중인 함수에만 존재합니다. |
| 공격자 목록·악당 대상 | 미저장 | `attackers`, `_villain_current_hero_target`(악당 단계 진행 상태) |
| 게임 진행 중 표시 상태(시각 전용 효과) | 불필요 | `VISUAL_DUMMY_ALTERANTS`는 일부러 제외합니다(5860~5867행). 불러온 뒤 다시 계산됩니다. |
| 패배한 영웅 | 불필요(현재 규칙) | 영웅이 하나라도 쓰러지면 즉시 패배하도록 구현되어 있습니다(`hero_died`, 3074~3081행). |
| 캠페인 데이터 | 불필요(미구현) | 캠페인 모드가 구현되어 있지 않습니다(`Board.gd` 815~820행 "Setup Step 13 … #TODO"). |
| 진행 기록(이 전투의 기록) | 완료 | `progression.session`. 불러온 뒤 같은 `battle_id`를 유지해 보상이 중복 지급되지 않습니다(`ProgressionManager.on_game_loaded` 307행). |

### 6-1. 왕복 실험 결과

실험 방법은 다음과 같습니다(격리 프로필, 1인 실제 게임 시작 → 멀리건 유지 → 턴 시작 상태).

1. `save_gamedata()` → `save_gamedata_to_file()` → 파일을 다시 읽어 `load_gamedata()`를 호출합니다.
2. 불러온 상태에서 다시 `save_gamedata()`를 합니다.
3. 두 결과를 재귀 비교합니다.

| 결과 | 값 |
|---|---|
| GUID 포함 비교 | 차이 다수. 불러올 때 GUID를 1번부터 **새로 발급**하기 때문이며, 의도된 동작입니다(옛→새 변환표 사용). |
| GUID 제외 비교 | **차이 0건** |
| 덱 순서 | 34장 일치 |
| 런타임 상태(라운드, 단계, 영웅 상태, 스택, 대기 조우) | 일치 |
| RNG 내부 상태 | **불일치**(위 표의 정밀도 손실) |
| 불러온 뒤 게임 진행 | `game_started = true`, PLAYER_TURN 유지 |

로그: `docs/ui5/evidence/r5_save.log` (요약 줄만 발췌)

### 6-2. Godot 런타임 참조가 저장에 미치는 영향

- **Node/Object 참조는 JSON에 그대로 넣을 수 없습니다.** 그래서 코드는 참조를 **GUID 문자열로 바꿔 저장**하고, 불러올 때 새 GUID로 번역합니다.
  - `script_variables`의 배열: `guidMaster.array_of_objects_to_guid()` (5852행)
  - 부착 대상: `host_guid`
  - `GameObserver`의 `owner_guid`: `GameObserver.gd` 228·277행
- **GUID는 "만든 순서"로 정해집니다**(`GUID.gd` 1~5행 주석). 그래서 모든 클라이언트가 같은 순서로 카드를 만들어야 같은 번호가 나옵니다. 저장/불러오기 후에는 번호가 바뀌므로 **GUID를 영구 식별자로 쓰면 안 됩니다**(UI 6 설계 시 주의).
- **Signal 연결, Tween, 코루틴(GDScriptFunctionState)은 저장되지 않습니다.**
  - 그래서 불러오기는 "판을 다시 조립하고, 진행 장치(PhaseContainer)를 처음부터 다시 돌리는" 방식입니다.
  - 효과 처리 중인 순간은 저장해도 복원할 수 없습니다.
- **Resource(텍스처 등)는 저장하지 않습니다.** 카드 ID로 다시 찾습니다.
- **숫자 타입 문제.** Godot 3의 JSON은 모든 숫자를 실수로 읽습니다.
  - 코드가 `replace_real_to_int()`로 되돌리지만, 2^53을 넘는 정수(`rng_state`)는 이미 정밀도를 잃은 뒤입니다.

## 7. 자동 저장 시점 분석

### 7-1. 안전성 판단에 쓸 수 있는 기존 함수·상태

| 함수/상태 | 위치 | 의미 |
|---|---|---|
| `PhaseContainer.would_be_ready_for_next_phase()` | 524행 | 스택이 다음 단계를 허용하고, 대기 조우가 없고, UI/애니메이션 활동이 없음 |
| `gameData.theStack.is_phasecontainer_allowed_to_next_step()` | GlobalScriptStack | 스택 처리 완료 |
| `gameData.gui_activity_ongoing()` | 3349행 | 입력 대기(`user_input_ongoing`), 모달 창, 카드 애니메이션, 연출 |
| `gameData.immediate_encounters`, `_current_encounter`, `attackers` | GameData | 악당 단계 진행 중 여부 |
| `gameData.get_sequence_scripts(true)` | PhaseContainer 352행 근처 | 대기 중인 연속 스크립트 |
| `scripting_bus` 시그널 `stack_idle` | GameData.gd 453·1209행 | 스택이 일정 시간 비어 있음 |
| `scripting_bus` 시그널 `round_ended`, `step_started`, `phase_ended` | ScriptingBus.gd | 단계 경계 |
| `CFConst.PHASE_STEP.SYSTEMS_CHECK` | CFConst 1149행 | **이미 "안전한 라운드 경계"로 쓰이는 단계**(멀티 상태 비교와 라운드 저장이 여기서 일어남) |

### 7-2. 후보 시점별 평가

| 시점 | 저장 가능 | 일관성 | 처리 중 효과 | 불러올 때 중복 위험 | 빈도/성능 | 평가 |
|---|---|---|---|---|---|---|
| 게임 준비 완료(멀리건 전) | 가능(이미 `_restart.json`) | 좋음 | 없음 | 낮음(불러오면 멀리건부터?) | 1회 | 이미 있음. 단, 저장된 단계에서 다시 시작하는지 검증 필요 |
| 멀리건 완료 직후 | 가능 | 좋음 | 없음 | 낮음 | 1회 | 후보. 첫 턴 시작(`PLAYER_TURN` 진입 후 `would_be_ready…` 참)으로 잡으면 아래 항목과 같아짐 |
| 카드 사용·효과 처리 완료(`stack_idle`) | 가능 | 대체로 좋음 | 없음 | **중** — `cards_played_this_round`, 선 플레이어, 행동 완료 영웅, 페이즈 내 진행이 저장되지 않음 | 높음(행동마다) | 현재 직렬화 범위로는 **부적합**. 저장 범위를 넓힌 뒤 고려 |
| 플레이어 행동 완료 | 위와 같음 | 위와 같음 | — | 위와 같음 | 높음 | 위와 같음 |
| 플레이어 턴 종료(영웅 1명 FINISHED) | 가능 | **불완전** — FINISHED 상태가 저장되지 않음 | 없음 | 중 — 불러오면 그 영웅이 다시 행동 가능 | 중 | 부적합(현재) |
| 악당 행동 완료 | 부분 | **나쁨** — 악당 단계 내부 상태(공격자, 대상, 조우) 미저장, 불러오면 단계를 "완료"로 처리 | 끝났다면 없음 | 높음(조우/공격 누락·반복 가능) | 낮음 | 부적합 |
| **라운드 종료(`SYSTEMS_CHECK`)** | **가능(이미 구현)** | **가장 좋음** — 모든 영웅 ACTIVE, 스택·조우·공격자 비어 있음, `cards_played_this_round` 초기화 직후 | 없음(진입 전 `would_be_ready_for_next_phase()` 대기) | 낮음. 남는 문제는 선 플레이어(2인 이상)와 RNG 정밀도 | 라운드당 1회, 약 16 ms | **최적** |
| 게임 메뉴로 나가기 | 상황에 따라 | 상태 아무 데나 | 있을 수 있음 | 높음 | 드묾 | 이 시점에 새로 저장하지 말고 **마지막 안전 저장을 유지**하는 쪽이 안전 |
| 정상 종료(창 닫기) | 위와 같음 | 위와 같음 | 위와 같음 | 위와 같음 | 드묾 | 위와 같음 |

### 7-3. 특정 상황의 안전성

| 상황 | 저장 안전? | 이유 |
|---|---|---|
| 자원 지불 창 열림 | 아니오 | 지불 중인 카드는 이미 스택/선택 코루틴 안에 있습니다. 창과 대기 함수는 저장되지 않습니다. 불러오면 카드가 손패에 있지만 지불 과정은 사라집니다. |
| 방어자 선택 창 열림 | 아니오 | 악당 공격 처리 중입니다(공격자 목록, 대상 미저장). |
| 카드 효과 처리 중 | 아니오 | 스택/코루틴 미저장 |
| 난입·반응 처리 중 | 아니오 | `_current_interrupted_event` 등 스택 내부 상태 |
| 악당 공격·부스트 처리 중 | 아니오 | `attackers`, `_current_enemy_attack_step`, 부스트 공개 미저장 |
| 카드 공개 애니메이션 중 | 아니오 | `immediate_encounters` / `_current_encounter`가 비어 있지 않습니다. 원작자가 직접 막아 둔 부분입니다. |
| 여러 플레이어 행동 중(멀티) | 아니오 | 호스트 한 곳에서만 저장해도 다른 클라이언트 요청이 비행 중일 수 있습니다. 현재 구조는 `SYSTEMS_CHECK`에서 **모든 클라이언트 상태 해시가 같을 때만** 저장합니다(3672~3690행). |

### 7-4. 제안(구현하지 않음)

**"라운드 경계 체크포인트" 방식**을 추천합니다.

1. **언제:** 이미 있는 `SYSTEMS_CHECK` 저장(`save_round`) 직후에 "이어하기용 체크포인트"를 한 번 더 기록합니다.
   - 같은 Dictionary를 재사용합니다.
   - 첫 체크포인트는 멀리건이 끝나고 첫 턴에 들어가는 시점으로 잡습니다.
2. **무엇을 더 저장할지:** 최소 보강은 `_first_player_hero_id`와 RNG 상태 정밀도 두 가지입니다. 라운드 경계에서는 나머지 미저장 항목이 모두 비어 있거나 초기값이라 영향이 없습니다.
   - RNG 상태는 문자열로 저장하는 방안을 검토합니다(저장 형식 변경이므로 버전 필드와 함께).
3. **어떻게:** `ProgressionStore`의 안전 저장 방식(.tmp → 다시 읽어 검증 → .bak → 교체)을 그대로 씁니다.
4. **나갈 때:** 메뉴로 나가거나 창을 닫을 때 새로 저장하지 않습니다. 마지막 체크포인트가 이어하기 지점이 됩니다.
   - 대가: 진행 중이던 라운드의 행동은 잃습니다(최대 한 라운드).
   - 이 손실이 받아들일 만한지는 사용자와 정해야 합니다(05 문서).
5. **턴 중간 저장**은 저장 범위(행동 완료 영웅, 이번 라운드 사용 카드, 선 플레이어, 페이즈 내 진행)를 늘린 다음 단계로 미룹니다. 그때도 `would_be_ready_for_next_phase()`와 `stack_idle`가 둘 다 참인 순간에만 저장합니다.

## 8. 현재 문제점 정리

1. **이어하기가 없습니다.** 메뉴 버튼은 숨겨져 있고, 불러오기 제안은 막혀 있습니다(원작자 이슈 #2).
2. **파일 쓰기가 안전하지 않습니다.** 직접 덮어쓰기라 백업, 검증, 손상 감지가 없습니다.
3. **불러오기가 원자적이지 않습니다.** 현재 판을 먼저 지우고 복원합니다. 빈 파일이나 손상 파일을 넣으면 오류가 납니다(수동 Load 경로).
4. **저장 형식에 버전이 없습니다.**
5. **선 플레이어가 저장되지 않습니다**(2인 이상).
6. **RNG 상태가 JSON에서 정밀도를 잃습니다.**
7. **턴·악당 단계 중간 상태는 직렬화 대상이 아닙니다.** 이것은 버그라기보다 구조적 한계입니다.
8. **수동 저장 시점에 제한이 없습니다.** 인게임 메뉴에서 아무 때나 저장할 수 있어, 위의 "안전하지 않은 상황"에서도 저장 파일이 만들어집니다.
9. `_restart.json`, 라운드 저장, 수동 저장이 모두 `user://Saves/` 아래에 섞여 있습니다. 이어하기 파일의 위치와 이름 규칙이 아직 없습니다.
