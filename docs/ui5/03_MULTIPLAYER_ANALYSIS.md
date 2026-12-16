# 03. 기존 멀티플레이 구조 분석

> 이 문서는 분석만 합니다. 멀티플레이 코드는 수정하지 않았습니다.
> 실제 네트워크 실험은 **같은 PC의 Godot 프로세스 2개를 localhost ENet으로 연결**해 수행했습니다. 모두 격리 프로필이고, 외부 로비 서버 주소는 비워 외부 통신을 막았습니다. 원격 PC, 다른 네트워크, NAT 환경은 실험하지 않았습니다.

## 1. 결론 요약

| 질문 | 답 |
|---|---|
| 구조 분류 | **호스트가 순서를 정하는 결정적 락스텝(deterministic lockstep)**. 플레이어 한 명의 게임이 서버(호스트) 겸 플레이어가 됩니다. 전용 서버는 없습니다. |
| 누가 규칙을 실행하나 | **모든 클라이언트가 각자 전체 규칙을 실행**합니다. 호스트는 "어떤 행동이 언제 실행될지" 순서를 정해 모두에게 알립니다. |
| 상태 동기화 | 상태를 보내지 않고 **행동(스크립트 요청)과 RNG 상태를 보냅니다**. 같은 입력 + 같은 RNG → 같은 결과라는 전제입니다. 주기적으로 상태 해시를 비교합니다. |
| 비공개 정보 | **모든 클라이언트가 모든 정보를 가집니다**(실험 확인: 서로의 덱 맨 위 카드가 양쪽에서 같음). |
| 연결 방식 | Godot High-level Multiplayer API + **ENet(UDP), 포트 7777**. 방 목록은 원작자 웹 서버(HTTP)를 쓰고, Holepunch는 코드는 있지만 **꺼져 있습니다**. |
| 끊김·재접속 | 재접속은 **없습니다**. 클라이언트가 끊겨도 호스트는 아무 처리도 하지 않습니다(`pass`). 호스트가 끊기면 클라이언트는 메인 메뉴로 돌아갑니다. |

## 2. 연결 방식

### 2-1. 방 생성과 참가

| 단계 | 코드 | 설명 |
|---|---|---|
| 메뉴 | `MultiplayerMenu1.gd` | Host / Join(/ 테스트용 JoinTests) |
| 방 목록·참가 | `MultiplayerJoin.gd` | `lobby_server` 설정 주소(기본 `https://wololo.net/wc/lobby.php?mode=…`, `CFConst.gd` 1303~1308행)에 HTTP 요청합니다. 오류가 나면 **Direct IP** 입력으로 대체합니다(기본 입력값 `192.168.1.3`). |
| 방 생성(호스트) | `MultiplayerLobby.gd` | 로비 서버에 `create_room`을 보내고 `_join_as_server()` → `gameData.init_as_server(port)` |
| 서버 생성 | `GameData.init_as_server()` 916행 | `NetworkedMultiplayerENet.create_server(7777, 4)`(최대 4명), 압축 `COMPRESS_RANGE_CODER`. 실패하면 최대 10번 재시도합니다(로비 쪽 루프). |
| 클라이언트 접속 | `MultiplayerLobby._join_as_client(ip, port, own_port)` | `create_client(ip, 7777)` → 연결되면 `register_self` → 호스트가 `register_player`로 모두에게 목록 전파 |
| 버전 확인 | `MultiplayerLobby.multiplayer_database_comparison` | 접속 시 카드 데이터베이스 비교(서로 다른 카드 데이터로 시작하는 것을 막음) |
| 원격 설정 | `ServerConfig.gd` | 시작 시 `https://wololo.net/wc/resources/remote_settings.json`을 내려받아 `server` 등 설정 |
| 시간 제한 | `GameData.init_network_players()` 860행 | `set_peer_timeout(id, 1000, 5000, 15000)`(최소 1초, 최대 15초 안에 응답 없으면 끊김 판정) |

### 2-2. NAT와 외부 의존

- **Holepunch:**
  - `MultiplayerLobby.gd` 7행이 `ENABLE_HOLE_PUNCHING = false`입니다.
  - 켜면 `addons/Holepunch/holepunch_node.gd`가 `wololo.net:7778`(UDP 랑데부 서버)을 통해 NAT 통과를 시도합니다.
  - 이 애드온은 `MAX_PLAYER_COUNT = 2`로 되어 있습니다.
- 꺼져 있으므로 **인터넷 너머로 하려면 호스트가 UDP 7777 포트를 직접 열어야 합니다**(포트 포워딩). 같은 LAN이면 Direct IP로 됩니다.
- **릴레이(중계 서버):** 없습니다.
- **외부 서비스 의존:** 방 목록(`lobby.php`), 원격 설정, 카드 이미지 다운로드가 모두 원작자의 `wololo.net`에 있습니다.
  - 이 서버가 멈추면 방 목록은 실패하고 Direct IP로 대체됩니다(코드 기준). 게임 자체는 Direct IP로 가능합니다.

## 3. 호스트와 클라이언트의 역할

### 3-1. 게임 시작

```mermaid
sequenceDiagram
    autonumber
    participant H as 호스트(peer 1, master)
    participant C as 클라이언트
    H->>H: 팀 선택: 영웅 배정 assign_hero (remotesync), 시나리오 선택
    H->>C: 게임 시작(_launch_server_game → 모두 Board 로드)
    H->>H: Board RNG_INIT: CFUtils.generate_random_seed()
    H->>C: set_random_seed(seed) (remotesync, Board.gd 313행)
    Note over H,C: 모두 같은 시드 → 같은 셔플(덱 순서·조우 덱)
    H->>C: ready_for_step(...) 단계별로 모두 준비될 때까지 대기
    Note over H,C: 각자 자기 컴퓨터에서 같은 보드를 독립적으로 조립
```

- 셔플은 각자 합니다. 같은 시드라 결과가 같습니다. **그래서 모든 클라이언트가 모든 덱 순서를 압니다.**
- 시나리오의 무작위 모듈 선택은 시작 전 호스트 쪽 `randomize()`로 정해 결과를 공유합니다(`ScenarioDeckData`).

### 3-2. 게임 중 행동 처리

```mermaid
sequenceDiagram
    autonumber
    participant A as 행동한 클라이언트
    participant M as 호스트(master)
    participant ALL as 모든 클라이언트(호스트 포함)
    A->>A: 카드 사용 가능 판단(비용, 조건, 대상) ← 로컬
    A->>M: master_create_and_add_script(요청, 현재 RNG 상태 포함) (GlobalScriptStack.gd 469행)
    M->>M: 순서 확인: 실행 모드, 난입 창 상태, 다른 요청과 충돌
    M->>ALL: client_create_and_add_stackobject(같은 요청, 같은 순서) (591행)
    ALL->>ALL: RNG 상태 적용(_apply_network_rng_state) → 같은 스크립트 실행
    ALL->>M: (스택 객체마다) 상태 지문(fingerprint) 전송 (MultiplayerStackSync)
    M->>M: 지문 비교 → 다르면 로그 + 재동기화 예약
```

| 항목 | 현재 위치 | 근거 |
|---|---|---|
| 규칙 실행 | **모든 클라이언트** | 같은 스택 객체를 각자 실행 |
| 권한(누가 결정하나) | `UserInteractionAuthority.gd`: 카드 소유 영웅, `for_hero_id` 같은 지정으로 "이 선택은 누구 것인가"를 계산하고, 그 영웅의 컴퓨터만 입력을 받습니다. 결과는 다른 클라이언트에 전달됩니다. | `compute_authority()` 45행 |
| 입력 처리 | 입력한 클라이언트에서 처리 → 호스트로 요청 | 위 그림 |
| 유효성 검사 | **요청한 클라이언트가 판단**합니다. 호스트는 순서와 시점(난입 창, 실행 모드)만 검사합니다. 조작된 클라이언트가 규칙에 안 맞는 요청을 보내도 다른 클라이언트도 같은 스크립트를 "실행"합니다. 다만 비용/조건을 다시 검사하는지는 스크립트마다 다르고, 전부 추적하지는 않았습니다. | 469행 이하 |
| RNG | `cfc.game_rng` 하나. 요청에 `network_rng_state`를 실어 보내 모두가 같은 상태에서 시작합니다(224·623행). 시각 효과용 RNG는 분리되어 있습니다(`_cosmetic_rng`). | `GlobalScriptStack.gd`, `CFUtils.gd` |
| 동기화 방식 | **행동(입력) 동기화 + 주기적 해시 비교**. 전체 상태 전송은 불일치 복구 때만 합니다. | 아래 4절 |
| RPC 구조 | `remotesync`(모두 실행), `mastersync`(호스트에서 실행), `master`, `remote`. `cfc._rpc`, `cfc._rpc_id` 래퍼로 호출합니다. | `CFControl` |
| 단계(페이즈) 진행 | 각 클라이언트가 준비되면 `client_ready_for_next_phase`(mastersync)를 보냅니다. 호스트는 **모두 같은 단계에서 준비**됐을 때 `proceed_to_next_phase`를 전파합니다. 단계가 다르면 "discrepancy" 로그만 남깁니다. | `PhaseContainer.gd` 547행 |
| 턴 종료 | `HeroPhase.switch_status`(remotesync)로 영웅별 ACTIVE/FINISHED를 전파합니다. | `HeroPhase.gd` 323행 |

### 3-3. 아키텍처 분류와 근거

| 후보 | 해당 여부 | 근거 |
|---|---|---|
| P2P(완전 대등) | 아니오 | 순서 결정과 단계 진행 허가는 호스트(peer 1)만 합니다(`mastersync`, `is_game_master()`). 클라이언트끼리 직접 통신하지 않습니다(ENet 서버-클라이언트 별 모양). |
| 호스트 권위형(host-authoritative) | **부분적** | 순서·시점 권한은 호스트에 있습니다. 하지만 **규칙 결과의 권위는 없습니다.** 모두가 계산하고 해시로 맞는지 확인할 뿐입니다. |
| 전용 서버 | 아니오 | 서버 모드 실행, 영웅 없는 호스트 개념이 없습니다. |
| **결론** | **호스트가 순서를 정하는 결정적 락스텝** | 입력과 RNG 상태만 전파하고 상태는 각자 계산합니다. 해시 비교와 라운드 저장 재로딩으로 불일치를 복구합니다. |

## 4. 불일치(desync) 감지와 복구

| 수준 | 감지 | 복구 |
|---|---|---|
| 스택 객체마다 | `MultiplayerStackSync`: 클라이언트들이 상태 지문을 호스트에 보내고 호스트가 비교 | 재동기화 예약 → 스택이 모두 쉬는 시점에 `attempt_resync()` → 각자 `save_gamedata()`를 호스트에 보내 비교(`master_resync`). 차이 일지(journal)를 수집합니다. |
| 라운드마다 | `SYSTEMS_CHECK`: `get_my_system_status()` 해시를 비교(`GameData.gd` 3672~3690행) | 다르면 `init_desync_recover()` → `_multiplayer_desync` 표시 → `attempt_resync("desync")` → **호스트가 직전 라운드 저장(`round_N.json`)을 불러와 모든 클라이언트에 전송**(`reload_round_savegame`, 985행) |

즉 **저장 시스템이 이미 멀티플레이 복구 장치의 일부**입니다. UI 5에서 저장 형식이나 파일 위치를 바꿀 때 이 경로가 깨지지 않게 해야 합니다.

## 5. 연결 끊김과 재접속

| 상황 | 현재 동작 | 근거 |
|---|---|---|
| 클라이언트 끊김(호스트 쪽) | **아무것도 하지 않습니다.** 게임은 그 플레이어의 입력을 계속 기다립니다. | `GameData._player_disconnected` 3623행 `pass`, `MultiplayerLobby._player_disconnected` 317행 "#TODO remove player" |
| 호스트 끊김(클라이언트 쪽) | 게임을 정리하고 메인 메뉴로 갑니다. | `GameData._server_disconnected` 3638행, 로비 `_end_game` |
| 접속 실패 | "Couldn't connect" 후 로비로 | `_connected_fail` 331행 |
| 재접속 | **없습니다.** 같은 플레이어 식별, 진행 중 게임 합류, 상태 재전송 경로가 모두 없습니다. | 코드 검색 결과 관련 함수 없음 |
| 게임 상태 유지 | 남은 쪽의 메모리에만 있습니다. 라운드 저장은 호스트의 `user://Saves/current_game/`에 남습니다. | |
| 멀티 이어하기 | 없습니다. `offer_to_load_last_game`(막혀 있음)에 영웅 수 확인 코드만 있습니다. | `Board.gd` 279행 |

**재접속을 만든다면** 가장 작은 변경은 다음과 같습니다.

1. 라운드 경계(`SYSTEMS_CHECK`)까지 기다립니다.
2. 호스트가 최신 상태를 `load_gamedata()`로 전원에게 다시 보냅니다(이미 desync 복구에 쓰는 경로).
3. 새 연결에 끊긴 플레이어의 영웅 소유권을 다시 연결합니다.

다만 호스트 자신이 끊기면 상태가 사라지므로, 근본 해결은 **호스트를 플레이어 PC 밖(서버)으로 옮기는 것**입니다(04 문서 B-1안).

## 6. 실제 검증 결과

### 6-1. 실험 구성

| 항목 | 내용 |
|---|---|
| 방식 | **실제 네트워크 연결.** 같은 PC에서 Godot 3.5.3 프로세스 2개를 실행하고, 호스트 `create_server(7777)` ↔ 클라이언트 `create_client(127.0.0.1)`로 연결했습니다. 한 프로세스 안의 가짜 연결이 아닙니다. |
| 프로필 | 호스트·클라이언트 각각 별도 격리 APPDATA. 로비 서버 주소를 비우고 원격 설정 주소를 닫힌 로컬 포트로 지정했습니다(외부 통신 없음). |
| 진행 | 로비 → 호스트가 Launch → 팀 선택(호스트 영웅 1 Spider-Man, 클라이언트 영웅 2 She-Hulk, 시나리오 Rhino) → 게임 시작 → 멀리건 창은 "유지"로 닫기 → 각자 자기 영웅의 턴 종료 버튼 동작(`heroPhase_action`) |
| 반복 | 3회 실행(1회차: 턴 종료가 바로 받아들여지지 않아 2·3회차에 재시도 로직 추가) |
| 근거 로그 | `docs/ui5/evidence/r5_net_*_run1.log`, `r5_net_*_run3.log` |

### 6-2. 확인된 사항

| 항목 | 결과 |
|---|---|
| 접속 | 양쪽 로비에서 두 플레이어가 서로 보임(호스트 id 1, 클라이언트 임의 id) |
| 게임 시작 | 오류 0, 경고 0. 양쪽 모두 `PLAYER_TURN`, `multiplayer=True`, master는 호스트만 true |
| **시작 상태 일치** | 3회 모두 양쪽 상태 해시 동일(예: 3회차 `2314371680` = `2314371680`) |
| 조작 권한 | 호스트는 영웅 1만, 클라이언트는 영웅 2만 조작 가능(`can_i_play`) |
| **비공개 정보 공유** | 양쪽에서 **두 영웅의 덱 맨 위 카드가 같음**(3회차 `deck1_top=01008 deck2_top=01028`). 각 클라이언트가 상대 덱 순서를 압니다. |
| 턴 종료 동기 | 양쪽 영웅 FINISHED → 버리기 확인 창(각자 자기 영웅에게만 표시) → 단계가 PLAYER_DISCARD(6) → PLAYER_DRAW(7) → VILLAIN_THREAT(10)으로 **양쪽에서 같은 시각에 같은 순서**로 진행 |
| **진행 후 상태 일치** | 악당 단계 진입 후 양쪽 해시 동일(`2660166433`), `desync` 없음, 동기 문제 0건 |
| 클라이언트 종료 후 호스트 | 3초, 8초 후에도 호스트는 같은 게임 화면, 같은 단계, 일시정지 아님, 피어 객체 유지 → **끊김에 대한 처리 없음**(코드의 `pass`와 일치). 15초 시간 제한 이후는 관찰하지 않았습니다. |

### 6-3. 확인하지 못한 사항

| 항목 | 이유 |
|---|---|
| 2라운드 진입, 라운드 해시 비교(`SYSTEMS_CHECK`) | 악당 단계에서 **플레이어 응답 대기 상태**(`run_mode = PENDING_USER_INTERACTION`, 영웅 2가 응답 차례)로 멈췄습니다. 자동화 스크립트가 이 응답(아마 난입/반응 창)을 처리하지 않았기 때문입니다. 실제 사람이 하면 응답 창이 뜨는 상황으로 보이지만, 어떤 창인지는 확인하지 않았습니다. **게임 버그로 판단하지 않습니다.** |
| 실제 다른 PC, 인터넷, NAT 환경 | localhost만 실험 |
| 3·4인 | 2인만 |
| 호스트 강제 종료 시 클라이언트 | 실험하지 않음(코드 기준: 메인 메뉴 복귀) |
| Holepunch, 로비 서버 | 외부 서비스라 사용하지 않음 |
| 지연, 패킷 손실 상황 | 실험하지 않음 |
| 불일치 발생 시 라운드 저장 재로딩 | 불일치를 일부러 만들지 않음(코드 기준 설명만) |

### 6-4. 프로세스 내 테스트와의 구분

- 저장소에는 멀티플레이 시나리오 테스트가 73개 있습니다(`Test/test_2p*`, `3p`, `4p`).
  - 이 테스트는 **한 프로세스에서 여러 영웅을 조작**하는 방식이라 네트워크를 거치지 않습니다.
  - 따라서 "다인 규칙"은 검증하지만 "네트워크 동기화"는 검증하지 않습니다.
- `MultiplayerMenu1`의 JoinTests(`run_auto_tests = ["sanity"]`)는 실제 접속 후 테스트를 돌리는 경로입니다. 이번에는 실행하지 않았습니다.
- 위 6-2의 결과는 **실제 ENet 연결**(별도 프로세스 2개) 결과입니다.

## 7. UI 6을 위한 시사점

1. **규칙이 모든 클라이언트에서 돌아가므로** 서버로 옮길 때 가장 작은 변경은 "호스트를 서버로"입니다(B-1). 상태 전송 방식(B-2/C)은 클라이언트 구조를 바꿔야 합니다.
2. **비공개 정보 보호는 지금 구조로 불가능**합니다. 협동 게임 특성상 우선순위를 정해야 합니다(05 문서 결정 사항).
3. **끊김 처리부터 만들어야 합니다.** 현재 호스트는 끊긴 플레이어를 무한정 기다립니다.
   - 최소: 안내 표시 + 라운드 저장 보존
   - 다음: 재접속
4. **방 목록 API 계약**(`create_room`, `list_rooms`, `join_room`, 응답 JSON)이 이미 클라이언트에 있습니다. 자체 FastAPI로 바꾸기 쉽습니다.
5. **불일치 복구가 라운드 저장 파일에 의존**합니다. UI 5 저장 변경 시 회귀 확인 대상입니다.
