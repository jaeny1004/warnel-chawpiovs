# 01. 현재 프로젝트 아키텍처 (UI 5-0 사전 분석)

> 기준 커밋: `d04c00f` (Godot 3.5.3, GDScript)
> 근거는 모두 실제 코드입니다. 줄 번호는 이 커밋 기준이며, 확인하지 못한 내용은 "미확인"으로 표시했습니다.

## 1. 한 줄 요약

이 게임은 **"게임 상태 = Godot 씬 트리의 노드"** 구조입니다.

- 카드 한 장은 `Area2D` 노드입니다.
- 토큰(피해, 위협, 기절 등)은 카드 아래 UI 노드에 들어 있습니다.
- 더미와 구역은 `Area2D` 컨테이너입니다.
- 규칙 엔진은 이 노드들을 직접 읽고 씁니다.

게임 상태를 독립적인 데이터 모델로 따로 두지 않습니다. 저장이 필요할 때만 노드를 훑어 JSON용 Dictionary를 **만들어 냅니다**(`savestate_to_json`). 불러올 때는 그 Dictionary로 노드를 **다시 만듭니다**(`loadstate_from_json`).

이 구조가 UI 5(저장/이어하기)와 UI 6(서버)의 거의 모든 판단에 영향을 줍니다.

## 2. 주요 구성 요소

### 2-1. 전역 싱글턴(autoload)

`project.godot` 585~593행에 정의돼 있습니다.

| 이름 | 파일 | 책임 |
|---|---|---|
| `cfc` | `src/wc/CFControlExtended.gd` (← `src/core/CFControl.gd`) | 카드 정의 로딩, 설정, 노드 맵(`cfc.NMAP`), RNG(`game_rng`), RPC 도우미(`_rpc`, `_rpc_id`), 로그 |
| `gameData` | `src/wc/GameData.gd` (3798행) | 게임 진행의 중심. 팀/플레이어, 라운드, 악당 활성화, 조우 처리, 저장/불러오기, 멀티플레이 동기 점검 |
| `scripting_bus` | `src/wc/ScriptingEngine/ScriptingBus.gd` | 규칙 이벤트용 시그널 버스(`step_started`, `round_ended`, `stack_idle` 등) |
| `guidMaster` | `src/multiplayer/GUID.gd` | 카드 인스턴스 ID(`guid_N`) 발급과 조회 |
| `gamepadHandler` | `src/wc/GamepadHandler.gd` | 컨트롤러 입력 |
| `fileDownloader`, `serverConfig` | `src/wc/data/` | 카드 이미지/원격 설정 HTTP 다운로드 |

### 2-2. 구성 요소별 책임

| 구성 요소 | 주요 파일 / 클래스 | 책임 | 의존 |
|---|---|---|---|
| 카드 데이터 관리 | `CFControlExtended.load_card_definitions()` (1218행), `Sets/SetDefinition_*.json`, `Sets/_cdb_patches.json`, `get_card_by_id()` (452행) | 카드 정적 데이터(이름, 비용, 특성) 로딩과 캐시 | 파일 시스템 |
| 카드 인스턴스 | `Card` (`src/core/CardTemplate.gd`, **extends Area2D**) → `WCCard` (`src/wc/CardTemplate.gd`, 6113행) | 한 장의 상태(앞/뒷면, 소진, 부착, 속성 수정값, 스크립트 변수)와 표시·애니메이션 | 씬 트리, `TokenDrawer` |
| 토큰 | `TokenDrawer` (`src/core/Card/TokenDrawer.gd`, extends Node2D), `Token` (`src/core/Token.gd`, **extends HBoxContainer**) | 피해, 위협, 가속, 기절/혼란/강인함, 사용 횟수 표식 등 숫자 상태. **값이 UI 노드에 저장됨** | 카드 노드 |
| 더미/구역 | `CardContainer`(Area2D) → `Pile`, `Hand`; 보드 격자 `BoardPlacementGrid` | 카드 순서(덱 순서 = 자식 노드 순서), 배치 | 씬 트리 |
| 보드 | `src/wc/Board.gd` (extends `Board` ← Control) | 게임 준비 단계(카드 생성·배치), 보드 상태 직렬화(1675행), 화면 전환 | 거의 전부 |
| 카드 효과 실행 | `ScriptingEngine` (`src/core/ScriptingEngine/ScriptingEngine.gd`, extends Reference) → `WCScriptingEngine` (`src/wc/ScriptingEngine/ScriptingEngine.gd`, 4572행), `ScriptTask`, `ScriptObject`, `SP` | JSON으로 정의된 카드 스크립트를 해석해 작업(task) 단위로 실행 | 카드 노드, 선택 창(UI) |
| 스택(우선순위/난입/반응) | `GlobalScriptStack` (`src/wc/ScriptingEngine/GlobalScriptStack.gd`, extends Node2D, 2232행) | 효과를 스택에 쌓고 처리, 난입·반응 창 관리, 멀티플레이 순서 합의 | `StackSync`, `gameData` |
| 지속 효과 / 시나리오 규칙 | `GameObserver` (`src/wc/ScriptingEngine/GameObserver.gd`, **extends Node2D**) | 카드에 붙지 않는 규칙과 일시 효과, 해제 조건 | 카드 GUID |
| 턴·페이즈 | `PhaseContainer` (`src/wc/PhaseContainer.gd`, extends Node2D), `HeroPhase` (`src/wc/board/HeroPhase.gd`, extends Control) | 단계 진행 상태 머신(`CFConst.PHASE_STEP`, `CFConst.gd` 1131행), 영웅별 행동 완료 여부 | `gameData`, 스택, UI 활동 여부 |
| 게임 상태 관리 | `gameData` (라운드, 선 플레이어, 공격자 목록, 대기 조우, 이번 라운드 사용 카드…) + 각 노드 | 런타임 상태가 여러 객체에 **흩어져** 있음 | — |
| UI·애니메이션 | `src/wc/board/*` (NotificationLayer, PhaseBanner, RevealSpotlight, CombatFx…), `src/wc/ui/*` (UI44), `SelectionWindow` | 표시, 입력, 연출 | 게임 상태(읽기) |
| 사용자 프로필 | `src/wc/progression/ProgressionManager.gd`, `ProgressionStore.gd` → `user://progress.json` | 해금, 승리 기록, 도전 과제 | 파일 |
| 설정 | `CFControl.init_settings_from_file()` (CFControl.gd 603행) → `user://settings.json` | 언어, 표시, 서버 주소 등 | 파일 |
| 덱 관리 | `src/wc/deckbuilder/*`, `src/wc/content/DeckRules.gd`, `CFConst.DECKS_PATH = "user://Decks/"` | 덱 편집, 유효성 검사, 저장 | 카드 데이터 |
| 저장/불러오기 | `GameData.save_gamedata()` (3453), `save_gamedata_to_file()` (3501), `load_gamedata()` (3516), `remote_load_gamedata()` (3531) | 게임 상태 직렬화·복원 | Board, PhaseContainer, HeroDeckData, ScenarioDeckData, GameObserver, 진행 기록 |
| 네트워크 | Godot High-level Multiplayer API + `NetworkedMultiplayerENet` (`GameData.init_as_server()` 916, `MultiplayerLobby._join_as_client()`), `cfc._rpc()` (CFControlExtended 2470), `StackSync` / `MultiplayerStackSync`, `UserInteractionAuthority` | 로비, 이벤트 전달, 동기 점검 | 거의 전부 |

## 3. 핵심 질문에 대한 답

### Q1. 게임 상태의 원본 데이터는 어디에 있는가?

**씬 트리의 노드들입니다.** 별도의 상태 객체는 없습니다.

- **카드 위치와 순서:** 어떤 컨테이너 노드의 몇 번째 자식인지가 곧 위치입니다. 덱 순서는 `move_child()`로 바뀝니다(`CardContainer.shuffle_cards()`, CardContainer.gd 304행).
- **피해, 위협 등:** `card.tokens`(`TokenDrawer`) 아래의 `Token` 노드 값입니다.
- **카드별 상태:** `WCCard`의 멤버 변수입니다(`exhausted`, `current_host_card`, `script_variables`, `extra_scripts`, `_dummy_alterants_cache`, `encounter_status` 등).
- **진행 상태:** `gameData`의 멤버 변수입니다(`current_round`, `_first_player_hero_id`, `cards_played_this_round`, `attackers`, `immediate_encounters`, `_current_encounter` 등; GameData.gd 38~172행).
- **단계와 영웅 상태:** `PhaseContainer.current_step`과 각 `HeroPhase.current_state`(ACTIVE/FINISHED)입니다.
- **처리 중인 효과:** `GlobalScriptStack.stack`(실행 중인 `ScriptingEngine` 객체 목록)과 GDScript의 `yield` 코루틴 상태입니다.

### Q2. 게임 상태와 화면 표시가 분리되어 있는가?

**분리되어 있지 않습니다.**

- `Card`는 `Area2D`이고, 같은 객체가 규칙 상태와 위치 애니메이션(tween), 마우스 입력을 모두 가집니다.
- 토큰 숫자는 `HBoxContainer` 기반 `Token` 노드에 저장됩니다.

일부는 데이터 클래스로 분리되어 있지만 범위가 좁습니다.

- `HeroDeckData`, `ScenarioDeckData`, `PlayerData`, `ManaCost/ManaPool`은 `Reference`(노드 아님)입니다.
- 다만 이것들은 덱 구성이나 시나리오 선택 같은 **설정 데이터**이고, 진행 중인 판 상태는 아닙니다.

### Q3. 카드 효과와 게임 규칙은 어느 계층에서 처리되는가?

- **카드 효과:** 카드 JSON 스크립트 → `WCScriptingEngine`(Reference) → `ScriptTask` → 대상 **카드 노드의 메서드 호출**(예: `card.tokens.mod_token()`, `card.move_to()`) 순으로 처리됩니다.
- **페이즈 규칙:** `PhaseContainer` 상태 머신과 `gameData`의 함수(`villain_init_attackers`, `reveal_encounter`, `end_round`…)가 처리합니다.
- **우선순위와 난입:** `GlobalScriptStack`이 처리합니다.

엔진 자체는 `Reference`이지만, 실행 대상과 결과 저장소가 모두 노드입니다. 그래서 규칙 계층과 표시 계층이 코드 수준에서 얽혀 있습니다.

### Q4. UI 노드 없이 게임 규칙을 실행할 수 있는가?

**현재 구조로는 불가능합니다.** 근거는 다음과 같습니다.

- 카드, 토큰, 더미가 노드라서 규칙이 노드 트리를 전제로 합니다.
- 선택이 필요한 효과는 `SelectionWindow` 씬을 만들고 `yield(selection, "confirmed")`로 **UI 입력을 기다립니다**(`OverridableUtils.select_card()`, `src/core/OverridableUtils.gd` 41~66행).
- 게임 준비 과정(`Board.gd`의 LOADING_STEPS)도 보드 씬을 전제로 합니다.

반면 **화면 렌더링 없이** 실행하는 것은 이미 가능합니다.

- 테스트 도구에 `--no-render`, `--no-window` 옵션이 있습니다(`src/wc/data/TestShards.gd` 1~20행).
- 이번 분석에서 `--no-window`로 번역 빌드 스크립트를 실제 실행했습니다.

즉 **"노드는 있지만 화면은 없는" 헤드리스 실행은 가능하고, "노드 자체가 없는" 순수 로직 실행은 불가능**합니다.

### Q5. UI 애니메이션이 게임 규칙 실행에 영향을 주는가?

**진행 타이밍에 영향을 줍니다.** 결과에는 원칙적으로 영향을 주지 않습니다.

- 다음 단계로 넘어갈지는 `PhaseContainer.would_be_ready_for_next_phase()`(524행)가 정합니다.
  - 이 함수는 `gameData.gui_activity_ongoing()`(GameData.gd 3349행)을 확인합니다.
  - 그 함수는 다시 `auto_gui_activity_ongoing_no_cache()`(3335행)에서 **`Board.are_cards_still_animating()`과 진행 중인 연출(`is_ongoing_blocking_announce`)이 끝날 때까지 기다립니다**.
- 스택도 연출 중에는 처리를 미룹니다(`GlobalScriptStack.gd` 1206행).
- 규칙 쪽에도 `create_timer()` 대기가 있습니다(예: `core/ScriptingEngine.gd` 885·913·1014행, `GameData.gd` 2104·2123행).
- 무작위 처리는 분리되어 있습니다.
  - 게임 RNG(`cfc.game_rng`, `CFUtils.randi()`/`shuffle_array()`)와 연출용 RNG(`Pile._cosmetic_rng`, 전역 `randi()`)가 따로 쓰입니다.
  - 그래서 애니메이션이 게임 결과의 무작위성을 바꾸지는 않도록 설계되어 있습니다.
- 확인하지 못한 점: 애니메이션이 진행 중일 때만 생기는 경합으로 결과가 바뀌는 사례는 이번에 확인하지 않았습니다. 이전 UI 작업에서 "애니메이션 중 턴 종료 누름" 같은 타이밍 문제를 따로 막은 이력이 있습니다(NotificationLayer).

### Q6. 게임 상태를 독립적인 데이터 구조로 표현할 수 있는가?

**턴 시작 같은 '조용한 시점'에 한해 이미 가능합니다.**

- `save_gamedata()`가 Dictionary로 표현합니다. JSON 파일로 저장되며 형식은 `02_SAVE_SYSTEM_ANALYSIS.md`에 정리했습니다.
- 이번 분석의 왕복 테스트 결과입니다(격리 프로필, 1인).
  - 턴 시작 상태를 저장 → 파일 → 불러오기 → 다시 저장한 결과, GUID 번호를 빼면 **보드, 영웅, 시나리오, 관찰자 데이터가 모두 일치**했습니다(차이 0건, 덱 순서 유지).
  - 예외로 RNG 상태가 JSON을 거치며 정밀도를 잃었습니다(02 문서 6절).

다음 상태는 Dictionary로 표현되지 않습니다.

- 처리 중인 효과(스택, `yield` 코루틴)
- 열려 있는 선택 창
- 대기 중인 조우와 공격자
- 선 플레이어
- 영웅별 턴 종료 여부 등

이 상태들은 **진행 중인 함수 호출 자체**에 들어 있어서 직렬화할 방법이 없습니다.

## 4. 현재 구조도

```mermaid
flowchart TB
    subgraph Autoload["전역 싱글턴 (autoload)"]
        CFC["cfc<br/>CFControlExtended<br/>카드 정의·설정·RNG·RPC 도우미"]
        GD["gameData<br/>GameData<br/>라운드·팀·악당/조우 진행·저장/불러오기·동기 점검"]
        BUS["scripting_bus<br/>규칙 시그널"]
        GUID["guidMaster<br/>카드 인스턴스 ID"]
    end

    subgraph Scene["씬 트리 (게임 화면 = 게임 상태)"]
        BOARD["Board (Control)<br/>준비 단계·보드 직렬화"]
        PC["PhaseContainer (Node2D)<br/>단계 상태 머신"]
        HP["HeroPhase ×N (Control)<br/>영웅별 ACTIVE/FINISHED"]
        PILES["Pile / Hand / Grid (Area2D)<br/>카드 순서 = 자식 순서"]
        CARD["WCCard (Area2D)<br/>카드 상태 + 표시 + 입력"]
        TOK["TokenDrawer / Token (UI 노드)<br/>피해·위협·상태 토큰 값"]
        STACK["GlobalScriptStack (Node2D)<br/>스택·난입·반응"]
        SYNC["StackSync / MultiplayerStackSync"]
        OBS["GameObserver (Node2D)<br/>지속 효과·시나리오 규칙"]
        UI["UI 계층<br/>SelectionWindow·NotificationLayer·연출"]
    end

    subgraph Logic["규칙 실행 (Reference 객체)"]
        SE["WCScriptingEngine / ScriptTask<br/>카드 효과 실행"]
    end

    subgraph Data["설정 데이터 (Reference)"]
        HDD["HeroDeckData / PlayerData"]
        SDD["ScenarioDeckData"]
    end

    subgraph Disk["user:// 파일"]
        SETF["settings.json"]
        PROGF["progress.json (+ .bak/.tmp)"]
        DECKF["Decks/*.json"]
        SAVEF["Saves/ (_restart.json, current_game/round_N.json, 수동 저장)"]
    end

    CFC --> CARD
    GD --> PC
    GD --> STACK
    GD --> BOARD
    PC --> HP
    BOARD --> PILES --> CARD --> TOK
    STACK --> SE
    SE -->|노드 메서드 직접 호출| CARD
    SE -->|선택 필요 시 yield| UI
    STACK --> SYNC
    OBS --> SE
    PC -->|"다음 단계 전 애니메이션·연출 대기"| UI
    GD --> HDD
    GD --> SDD
    GD -->|save_gamedata / load| SAVEF
    CFC --> SETF
    GD -.-> PROGF
    BUS -.-> PC
    BUS -.-> SE
    GUID -.-> CARD
```

## 5. 의존 관계의 특징

1. **`gameData`가 거의 모든 것과 연결됩니다.**
   - 3798행짜리 파일에 진행 규칙, 저장, 네트워크 점검, 연출 호출이 함께 있습니다.
   - UI 5에서 저장 로직을 넣을 때 가장 먼저 분리 경계를 정해야 하는 곳입니다.
2. **규칙 → UI 방향의 의존이 있습니다.**
   - 선택 창을 기다리는 `yield`
   - 애니메이션 대기
   - `cfc.NMAP.board` 직접 참조
3. **카드 정의(정적 데이터)는 깨끗하게 분리되어 있습니다.**
   - JSON 파일 + 캐시 구조라 Godot가 아닌 환경(예: Python 서버)에서도 그대로 읽을 수 있습니다. 카드 스크립트의 의미를 해석하는 엔진은 GDScript에만 있습니다.
4. **설정/프로필/덱 저장은 게임 상태와 독립적입니다.**
   - 특히 `ProgressionStore`는 안전 저장(.tmp → 검증 → .bak → 교체), 스키마 버전, 손상 파일 격리를 이미 갖추고 있습니다(`ProgressionStore.gd` 1~13행 설명, 212행 `save()`).
   - UI 5 저장 시스템이 재사용할 수 있는 가장 좋은 선례입니다.

## 6. 학습 포인트 (CS 관점)

- **상태와 표현의 분리(Model–View 분리).** 웹 서버에서는 DB 행이 원본이고 HTML은 표현입니다. 이 게임은 표현 객체(노드)가 원본입니다. 그래서 "저장 = 화면을 훑어 사진 찍기", "불러오기 = 화면을 다시 조립하기"가 됩니다.
- **직렬화 가능한 시점(quiescent point).** 코루틴이 멈춰 있는 지점의 상태는 데이터가 아니라 콜 스택이라 파일로 옮길 수 없습니다. 그래서 자동 저장은 "아무것도 처리 중이 아닌 시점"에만 안전합니다(02 문서 7절).
- **결정적 실행(determinism).** 같은 초기 상태, 같은 입력, 같은 RNG면 같은 결과가 나옵니다. 이 성질이 현재 멀티플레이(03 문서)와 저장 복원의 기반입니다.
