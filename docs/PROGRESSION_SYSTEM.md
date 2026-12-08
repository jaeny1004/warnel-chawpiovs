# 진행(해금·성장) 시스템

해금, 컬렉션(카드·카드팩 소유), 플레이 기록, 도전 과제를 다루는 시스템입니다.
게임 규칙과는 분리되어 있습니다. 게임은 몇 개의 확정 지점에서 기록만 넘기며, 진행 시스템은 게임 상태를 바꾸지 않습니다.

> 상태 표기: **[구현]** 동작하고 테스트됨 · **[인터페이스]** 함수/데이터 구조만 있음 · **[미구현]** 아직 없음

---

## 1. 전체 구조

| 파일 | 역할 |
|---|---|
| `src/wc/progression/ProgressionManager.gd` | 시스템 전체의 진입점. `cfc.progression`(cfc의 자식 노드, Autoload 추가 없음). 전투 시작·종료, 기록 수신, 조회 함수, 개발자 도구, 기존 Adventure Mode 해금 규칙(호환 모드) |
| `src/wc/progression/ProgressionStore.gd` | `user://progress.json` 읽기·쓰기. 안전 저장, 손상 파일 처리, settings.json 이관 |
| `src/wc/progression/GameplayStats.gd` | 한 전투의 기록(세션)과 기록 유형(metric) 목록 |
| `src/wc/progression/UnlockDefinitions.gd` | 조건·보상 데이터 파일 로딩과 유효성 검증 |
| `src/wc/progression/ChallengeEvaluator.gd` | 조건 유형별 검증·평가 함수 (등록 방식) |
| `src/wc/progression/RewardResolver.gd` | 보상 지급 (중복 방지) |
| `data/progression/unlock_conditions.json` | **실제 게임용** 조건·초기 콘텐츠 정의 |
| `data/progression/test/unlock_conditions_test.json` | **테스트 전용** 예시 조건 8개 (게임은 읽지 않음) |

분리 원칙:
- 게임 규칙 ↔ 성장 시스템: 게임 코드에는 `cfc.progression.<함수>()` 호출 한 줄씩만 들어갑니다.
- 데이터 정의 ↔ 평가 로직: 조건과 보상은 JSON에만 있습니다. 코드는 조건 *유형*만 압니다.
- UI ↔ 진행 데이터: UI는 조회 함수만 사용합니다. 진행 데이터를 직접 읽거나 쓰지 않습니다.

진행 시스템에 오류가 나도 전투는 계속됩니다. 정의 파일이 깨지면 기존 Adventure Mode로 동작하고, 조건 하나가 깨지면 그 조건만 비활성화됩니다.

---

## 2. 데이터 저장 위치

| 파일 | 내용 |
|---|---|
| `user://settings.json` | 일반 설정만. 해금 기록은 더 이상 읽거나 쓰지 않습니다. 기존 키는 손대지 않고 그대로 남아 있습니다(동결된 원본). |
| `user://progress.json` | **진행 데이터의 단일 참조 경로** |
| `user://progress.json.bak` | 마지막으로 정상 저장된 직전 파일 (저장할 때마다 갱신) |
| `user://progress.json.tmp` | 저장 중 임시 파일 |
| `user://progress.json.corrupt.<시각>.json` | 읽을 수 없었던 progress.json의 보존본 (원본과 같은지 MD5로 확인) |
| `user://progress.json.bak.corrupt.<시각>.json` | 읽을 수 없었던 백업 파일의 보존본 |
| `user://settings.pre_progress_v1.json` | 이관 직전 settings.json 복사본 (한 번만 생성, 덮어쓰지 않음) |

**안전 저장 순서 [구현]**
1. `.tmp`에 쓰기
2. 다시 읽어서 JSON과 내용 검증
3. 기존 파일을 `.bak`으로 복사
4. `.tmp`로 교체

어느 단계든 실패하면 디스크의 기존 파일과 메모리의 데이터가 그대로 남습니다.

**손상 파일 복구 [구현·테스트]**: 읽을 수 없는 파일을 빈 진행도로 조용히 덮어쓰지 않습니다.

| 상황 | 처리 | `recovery.status` |
|---|---|---|
| progress.json 손상, `.bak` 정상 | 손상 파일을 `.corrupt.*`로 보존하고 `.bak`으로 복구. 정상 `.bak`은 덮어쓰지 않음. 마지막 저장 1회분이 빠졌을 수 있음 | `recovered_from_backup` |
| 둘 다 손상(또는 progress.json 손상, `.bak` 없음), settings.json에 기존 해금 기록 있음 | 두 파일을 모두 보존하고 기존 해금 기록으로 다시 이관. **최초 이관 이후의 해금·기록·완료 과제·반영 전투 목록이 사라졌을 수 있음** | `rebuilt_from_settings` |
| 둘 다 손상, 다시 만들 자료 없음 | 두 파일을 보존하고 초기 콘텐츠로 시작 | `started_empty` |
| 손상 파일을 보존용으로 복사하지 못함 | 이번 실행 동안 읽기 전용. 아무것도 쓰지 않음 | `corrupt_unpreserved` |

- 모든 경우 개발자 로그에 `[progression] RECOVERY <status>: ...`가 경고로 남습니다.
- 복구 결과는 progress.json의 `recovery` 섹션에 저장되어 재시작 후에도 조회할 수 있습니다.
- 메뉴 안내 [구현, UI 4-2-6] (`src/wc/settings/RecoveryNotice.gd`, `docs/SETTINGS_SYSTEM.md` 8절). 메인 메뉴는 로딩 뒤 `pending_notice`가 있으면 안내를 한 번 엽니다. 설정 > 데이터 관리와 개발자 메뉴 > Debug에서 다시 볼 수 있습니다. 확인 처리는 "확인했습니다"를 누를 때만 하고, 자동으로 지우지 않으며, 손상 파일 보존본도 지우지 않습니다(경로는 화면에 표시 안 함):
  - `get_recovery_status()`: `status`(`none` 포함), `message`, `possible_data_loss`, `corrupt_files`(보존본 경로), `at`, `pending_notice`, `history`
  - `acknowledge_recovery_notice()`: 안내를 보여준 뒤 `pending_notice`를 false로 저장
- 보존본은 자동으로 지우지 않습니다. 수동 복구에 쓸 수 있습니다.

**더 새 스키마 [구현]**: `schema_version`이 지원 버전보다 크면 읽기 전용으로 사용하며, 절대 덮어쓰지 않습니다.

**초기화 범위**
- 옵션 메뉴의 설정 초기화(Reset Settings)는 settings.json만 지웁니다. progress.json은 그대로 남습니다 [구현·테스트].
- 기존 "Delete everything"(`cfc.delete_all_user`)은 user:// 전체를 지우므로 progress.json도 지워집니다. 이 동작은 바꾸지 않았습니다.

**병렬 테스트 워커**(`cfc.is_test_worker()`)는 progress.json을 쓰지 않고 메모리에서만 동작합니다.

---

## 3. progress.json 구조 (schema_version 1)

```json
{
  "schema_version": 1,
  "created_at": 1765170000, "updated_at": 1765170100,
  "profile": {"id": "local"},
  "unlocked": {
    "heroes":    {"01001a": {"source": "initial", "at": 1765170000}},
    "scenarios": {"01097":  {"source": "legacy_settings", "at": 1765170000}}
  },
  "owned": {
    "cards":      {"01002": {"source": "challenge:test_defeat_rhino", "at": 0, "count": 1}},
    "card_packs": {"core":  {"source": "challenge:test_big_hit_or_thwart", "at": 0}}
  },
  "stats": {
    "cumulative": {"games_completed": 6, "games_won": 6, "games_lost": 0,
                   "event_cards_played": 0, "ally_cards_played": 0, "upgrade_cards_played": 0,
                   "support_cards_played": 0, "damage_dealt": 0, "threat_removed": 0,
                   "max_attack_damage": 0},
    "heroes":       {"01001a": {"games": 6, "wins": 6, "losses": 0, "counters": {"event_cards_played": 0}}},
    "scenarios":    {"01097a": {"games": 5, "wins": 5, "losses": 0}},
    "difficulties": {"standard": {"games": 1, "wins": 1, "losses": 0}}
  },
  "challenges": {"completed": {"test_first_victory": {"at": 0, "battle_id": "b..."}}, "state": {}},
  "rewards_granted": {"test_first_victory": [{"type": "hero", "id": "01010a"}]},
  "battles": {"applied": {"b1765170000_...": {"at": 0, "result": "victory", "context": "normal"}}, "order": ["..."]},
  "legacy_adventure": {"heroes_used_for_unlocks": {"01001a": true}, "villains_used_for_unlocks": {"01097a": true}},
  "initial_content_applied": {"heroes": ["01001a"], "scenarios": ["01097"], "cards": [], "card_packs": []},
  "migration": {"from_settings": {"done": true, "at": 0, "backup": "user://settings.pre_progress_v1.json",
                                  "legacy_adventure_mode": true, "imported": {}, "legacy_values": {}}},
  "recovery": {}
}
```

필드 설명:
- `source`: 획득 경로입니다. 값은 `initial`, `legacy_settings`, `legacy_adventure`, `challenge:<id>` 중 하나입니다.
- `owned.cards`와 `owned.card_packs`는 따로 기록합니다. 카드팩으로 사용할 수 있게 된 카드와 개별로 획득한 카드를 구분할 수 있습니다.
- `count`: 동일 카드 보유 장수는 아직 정하지 않았습니다. 현재는 1로 기록하며, 보유 여부만 판정에 씁니다.
- `battles.applied`: 반영된 전투 ID입니다(`{at, result, context}`, 한 전투당 수십 바이트). **삭제하지 않고 영구 보존**하므로, 아무리 오래된 저장 파일로 다시 이겨도 이중 반영되지 않습니다. 1만 전투에 약 1MB 수준입니다.
- `battles.order`: 반영 순서입니다(조회·진단용).
- `recovery`: 마지막 손상 복구 결과입니다(2절).
- 이전 버전(최근 200개만 보관)으로 저장된 파일도 그대로 읽습니다. 그때 지워진 ID는 복구할 수 없으므로 만들어 넣지 않습니다.

**스키마 버전 관리**
- 구조를 바꾸면 `ProgressionStore.SCHEMA_VERSION`을 올리고, `upgrade()`에 변환 단계를 추가합니다.
- `upgrade()`는 빠진 섹션을 채우기만 하고, 아무것도 지우지 않습니다.

---

## 4. 기존 데이터 이관 (settings.json → progress.json) [구현]

이관 대상은 settings.json **파일 자체**에 기록된 다음 키입니다. 기본값이 합쳐진 메모리상의 설정은 쓰지 않습니다.
- `unlocked_heroes`
- `unlocked_villains`
- `hero_victories`
- `heroes_used_for_unlocks`
- `villain_defeats`
- `villains_used_for_unlocks`

이관 순서:
1. progress.json에 `migration.from_settings.done`이 있으면 하지 않습니다. 반복 이관이 없습니다.
2. settings.json을 `settings.pre_progress_v1.json`으로 먼저 복사합니다. 복사에 실패하면 디스크에 쓰지 않고 메모리에서만 사용하며, 다음 실행 때 다시 시도합니다.
3. 메모리에서 새 데이터를 만듭니다.
   - 해금 목록은 그대로 옮깁니다.
   - `hero_victories`는 히어로별 승리(wins, games)로 옮깁니다.
   - `villain_defeats`는 시나리오별 승리로 옮깁니다.
   - 승리 합계는 `games_won`과 `games_completed`에 더합니다. 기존 시스템은 승리 1회를 팀의 첫 히어로에게 1번만 기록했기 때문입니다.
   - 플레이 수, 패배, 카드 사용 같은 기록은 만들지 않습니다. 기존 데이터에 없기 때문입니다.
   - 난이도는 알 수 없으므로 `difficulties`에 넣지 않습니다.
4. 안전 저장 후 파일을 다시 읽어, 기존 해금 목록이 모두 들어 있는지 확인합니다.
5. settings.json의 기존 키는 지우지 않습니다. 더 이상 참조하지 않는 원본으로 남습니다.

Adventure Mode OFF 상태였던 사용자도 기록된 해금 목록만 옮겨집니다. 모든 콘텐츠를 영구 획득한 것으로 처리하지 않습니다. 기존 시스템에는 카드 소유 개념이 없었으므로 카드와 카드팩은 하나도 이관하지 않으며, 기존 덱 사용은 아래 "소유권 강제 off" 정책으로 그대로 유지됩니다.

---

## 5. 실행 모드와 전환

`unlock_conditions.json`의 `unlock_mode` 값으로 실행 모드를 정합니다.

| 값 | 동작 |
|---|---|
| `legacy_adventure` (현재 실제 게임) | 기존 Adventure Mode 규칙 그대로 동작합니다. 승리하면 첫 히어로의 첫 승리 시 무작위 히어로가 해금되고, 그 외에는 빌런의 첫 격파 시 다음 빌런이 해금됩니다. 규칙은 `GameOver.gd`에서 `ProgressionManager`로 옮겼으며 내용은 같습니다. **도전 과제 보상은 지급하지 않습니다.** 플레이 기록은 계속 누적됩니다. |
| `challenges` | 도전 과제 조건으로만 해금합니다. 기존 무작위 해금은 일어나지 않습니다. |

두 모드가 같은 승리에 동시에 보상을 주는 일은 없습니다.

`ownership_enforced`가 `false`(현재)이면 카드 소유와 관계없이 모든 카드를 전투에 쓸 수 있습니다. 기존 덱 동작이 그대로 유지됩니다.

**Adventure Mode 옵션 제거 (UI 4-2-2) [구현]**: 일반 플레이어에게 FREE PLAY는 없습니다. 싱글 플레이에서는 항상 해금 제한이 적용됩니다(`cfc.is_adventure_mode()` = 싱글 플레이 여부).
- 설정의 Adventure Mode 체크박스는 숨겼습니다. `settings.json`의 `adventure_mode` 값은 지우지 않고 남겨 두며, 더 이상 읽지 않습니다.
- 예전에 OFF였던 사용자도 기록된 해금 목록만 사용할 수 있습니다. OFF 상태에서 쓰던 콘텐츠를 영구 획득으로 바꾸지 않습니다.
- 멀티플레이는 당분간 기존처럼 모든 콘텐츠를 선택할 수 있습니다(`docs/MENU_SYSTEM.md`).
- 개발 중 전체 콘텐츠 사용은 개발자 메뉴의 임시 허용으로만 가능합니다(10절).

**완전 전환 절차 (다음 단계)**
1. `initial_content`를 확정합니다.
2. 콘텐츠별 조건을 작성합니다.
3. `"unlock_mode": "challenges"`로 바꿉니다.
4. ~~메뉴에서 FREE PLAY와 Adventure 옵션을 정리합니다.~~ (UI 4-2-2에서 완료)
5. 필요하면 `ownership_enforced`를 켭니다.

---

## 6. 플레이 기록

### 수집 시점 [구현]

| 기록 | 위치 | 기준 |
|---|---|---|
| 전투 시작 | `GameData.start_game()` → `begin_battle()` | 전투 ID, 실행 문맥, 시나리오, 난이도, 히어로·플레이어 |
| 카드 플레이 (이벤트·동료·업그레이드·지원) | `ScriptingEngine.play_card()` | 비용 지불이 끝난 실제 플레이만 기록합니다. 비용 확인용 시험 실행(dry run), 취소된 플레이, 자원으로 낸 카드, 효과로 놓인 카드(`force_play_card` 등)는 제외합니다. |
| 피해 | `ScriptingEngine.receive_damage()` | 피해 토큰의 **실제 증가량**으로 기록합니다. 공격력 수치가 아닙니다. 플레이어 쪽이 빌런·미니언에게 준 피해만 셉니다. `attack` 태그가 있으면 단일 공격 최대치도 갱신합니다. |
| 위협 제거 | `ScriptingEngine.remove_threat()` | 위협 토큰의 **실제 감소량**으로 기록합니다. Crisis나 보호로 막히면 0입니다. 위협 *이동*(`move_token`)은 제외합니다. |
| 승리·패배 | `GameData.end_game()` → `finish_battle()` | 전투당 1회만 반영합니다. |

게임 로그 문구나 UI 애니메이션 횟수는 사용하지 않습니다.

### 기록 유형

**수집하는 유형 [구현]**
- 합산: `games_completed`, `games_won`, `games_lost`, `event_cards_played`, `ally_cards_played`, `upgrade_cards_played`, `support_cards_played`, `damage_dealt`, `threat_removed`
- 최대값: `max_attack_damage`

**키가 있는 유형 [구현]** — 조건에 `"key"`를 함께 씁니다.
- `hero_games`, `hero_wins`, `hero_losses` — key: 히어로 ID
- `scenario_games`, `scenario_wins`, `scenario_losses` — key: 시나리오 ID
- `difficulty_games`, `difficulty_wins`, `difficulty_losses` — key: `standard` / `expert`
- `distinct_scenarios_won` — key 없음

**미수집 유형 [미구현]** — 이 유형을 쓴 조건은 달성 불가로 판단되어 자동 비활성화됩니다.
- 목록: `attacks_made`, `enemies_defeated`, `defenses_made`, `damage_prevented`, `healing_done`, `action_abilities_used`, `attack_events_played`, `thwart_events_played`, `resource_cards_used`, `resources_spent`, `stuns_given`, `confuses_given`, `form_changes`, `cards_put_into_play`
- 수집 후보 위치(아직 연결 안 함):
  - `paid_as_resource`(`CardTemplate`)
  - `identity_changed_form`
  - `card_defeated` / `enemy_died`
  - `defender_chosen`
  - 회복 처리
  - `stunned` / `confused` 토큰 부여 지점

이벤트 카드 사용과 Action 능력 사용은 다른 유형입니다. 이벤트는 `event_cards_played`이고, Action 능력은 `action_abilities_used`(미수집)입니다.

**새 유형 추가 방법**
1. `GameplayStats.COLLECTED_METRICS`에 이름을 넣습니다.
2. 게임의 확정 지점에서 `cfc.progression`의 기록 함수를 호출합니다.
3. 집중 테스트를 추가합니다.

### 전투 기록과 누적 기록
- 전투 중 기록은 세션(`GameplayStats`)에만 쌓입니다.
- 전투가 끝나면 한 번만 누적 데이터에 더합니다.
- 패배해도 누적 기록은 유지됩니다.
- 전투 중에 조건이 달성되어도 연출로 게임을 멈추지 않습니다. 평가는 전투 종료 시 한 번 하며, 결과는 `get_last_battle_result()`와 `get_newly_unlocked_content()`로 조회합니다.

### 로컬 다중 히어로 [구현]
- 한 플레이어가 여러 히어로를 조작하면 플레이어의 `games_won`은 1만 오릅니다.
- 참여한 히어로는 각자 `wins`가 +1 됩니다.
- 카드·피해·위협 기록은 행동한 히어로의 슬롯 기준으로 히어로별(`stats.heroes.<id>.counters`)과 팀 합계로 함께 쌓입니다.

---

## 7. 조건 작성법 (`data/progression/*.json`)

### 파일 형식

```json
{
  "schema_version": 1,
  "unlock_mode": "challenges",
  "ownership_enforced": false,
  "initial_content": {"heroes": ["01001a"], "scenarios": ["01097a"], "cards": [], "card_packs": []},
  "challenges": [
    {
      "id": "win_once",
      "enabled": true,
      "title_key": "CHALLENGE_WIN_ONCE",
      "description_key": "CHALLENGE_WIN_ONCE_DESC",
      "condition": {"type": "counter", "metric": "games_won", "scope": "cumulative", "operator": "gte", "target": 1},
      "rewards": [{"type": "hero", "id": "01010a"}]
    }
  ]
}
```

### 조건 유형

| type | 필드 | 의미 |
|---|---|---|
| `counter` | `metric`, `scope`(`cumulative`/`battle`), `operator`(`gte` `gt` `eq` `lte` `lt`, 생략 시 `gte`), `target`(0 이상 정수), 선택: `key`, `hero` | 기록 수치 비교. `hero`를 쓰면 그 히어로의 기록만 봅니다(합산 유형만). |
| `result` | `result`: `victory` / `defeat` / `completed` | 이번 전투 결과 |
| `hero_used` | `hero_id` | 이번 전투에 내 히어로로 참여 |
| `villain_defeated` | `scenario_id` | 이번 전투에서 그 시나리오를 상대로 승리 |
| `difficulty` | `difficulty`: `standard` / `expert` | 이번 전투 난이도 |
| `all` | `conditions`: [...] | 모두 만족 (AND) |
| `any` | `conditions`: [...] | 하나 이상 만족 (OR) |

**평가 범위**
- `battle` 범위나 전투 조건(`result`, `hero_used` 등)이 들어간 도전 과제는 전투가 끝날 때만 판정됩니다.
- 승리가 필요한 과제는 반드시 `{"type": "result", "result": "victory"}`를 AND로 함께 씁니다.
- 누적 카운터만으로 된 과제는 패배한 전투가 끝날 때도 달성될 수 있습니다.

### 예시

누적 이벤트 10회:
```json
{"type": "counter", "metric": "event_cards_played", "scope": "cumulative", "operator": "gte", "target": 10}
```

한 전투에서 동료 5장:
```json
{"type": "counter", "metric": "ally_cards_played", "scope": "battle", "operator": "gte", "target": 5}
```

한 번의 공격으로 8 이상:
```json
{"type": "counter", "metric": "max_attack_damage", "scope": "battle", "operator": "gte", "target": 8}
```

Rhino(시나리오 01097a) 누적 3회 격파:
```json
{"type": "counter", "metric": "scenario_wins", "key": "01097a", "scope": "cumulative", "operator": "gte", "target": 3}
```

Spider-Man으로 전문가 난이도 승리 (AND):
```json
{"type": "all", "conditions": [
  {"type": "result", "result": "victory"},
  {"type": "difficulty", "difficulty": "expert"},
  {"type": "hero_used", "hero_id": "01001a"}
]}
```

한 전투에서 피해 20 이상 또는 위협 8 이상 제거 (OR):
```json
{"type": "any", "conditions": [
  {"type": "counter", "metric": "damage_dealt", "scope": "battle", "target": 20},
  {"type": "counter", "metric": "threat_removed", "scope": "battle", "target": 8}
]}
```

AND 안에 OR 중첩 (최대 깊이 8):
```json
{"type": "all", "conditions": [
  {"type": "result", "result": "victory"},
  {"type": "any", "conditions": [
    {"type": "hero_used", "hero_id": "01001a"},
    {"type": "hero_used", "hero_id": "01010a"}
  ]}
]}
```

Captain Marvel 본인의 누적 업그레이드 5장:
```json
{"type": "counter", "metric": "upgrade_cards_played", "hero": "01010a", "scope": "cumulative", "target": 5}
```

### 보상

```json
"rewards": [
  {"type": "hero", "id": "01010a"},
  {"type": "scenario", "id": "01116a"},
  {"type": "card", "id": "01002"},
  {"type": "card_pack", "id": "cap"}
]
```

| type | id |
|---|---|
| `hero` | 히어로 카드 코드 (예: `01001a`) |
| `scenario` | 메인 스킴 코드 (예: `01097a`; 기존 기록의 `01097`도 같은 시나리오로 인정) |
| `card` | 카드 `code` |
| `card_pack` | `pack_code` (`Sets/SetDefinition_<pack>.json`의 `pack_code`, 예: `core`, `cap`) |

- 한 과제에 여러 보상을 넣을 수 있습니다.
- 한 전투에서 여러 과제가 동시에 달성될 수 있습니다.

### 유효성 검증 [구현]
아래 항목을 검사하며, 오류가 있는 과제는 비활성화되고 개발자 로그에 `[progression]`으로 출력됩니다.
- 중복 ID (둘 다 비활성)
- 존재하지 않는 히어로·시나리오·카드·카드팩 ID
- 지원하지 않는 조건 유형이나 보상 유형
- 잘못된 scope·operator
- 음수나 소수 target
- 빈 보상
- 빈 AND/OR, 객체가 아닌 하위 조건, 과도한 중첩
- 미수집 metric

정의 파일 자체가 깨지거나 없으면 기존 Adventure Mode로 동작하며, 도전 과제는 없습니다. JSON 안의 코드 실행이나 eval은 없습니다.

- 순환 참조: 현재는 다른 과제를 참조하는 조건 유형이 없어 순환이 생길 수 없습니다. 그런 유형을 추가할 때 `UnlockDefinitions._check_graph()`에 검사를 넣습니다.
- 확인 방법: 게임 실행 로그(stdout)나 `user://log_*.txt`에서 `[progression]`을 검색합니다.

### 새 조건 유형 추가
1. `ChallengeEvaluator.CONDITION_TYPES`에 이름을 넣습니다.
2. `_validate_<type>`과 `_evaluate_<type>` 두 함수를 작성합니다.

### 새 히어로·빌런 해금 조건 추가
1. 카드 코드를 확인합니다. `Sets/SetDefinition_*.json`에서 히어로는 `type_code: hero`인 카드의 `code`, 빌런 시나리오는 메인 스킴 `code`입니다.
2. `unlock_conditions.json`의 `challenges`에 과제를 추가하고 보상에 그 ID를 넣습니다.
3. 실제로 지급되는 것은 `unlock_mode`가 `challenges`일 때뿐입니다.
4. 게임을 실행해 로그에 `[progression] ... disabled`가 없는지 확인합니다.

---

## 8. 보상 지급과 중복 방지 [구현]

- 전투 결과는 **복사본**에 계산합니다: 누적 기록 → 해금 규칙 또는 도전 과제 → 보상 → 완료 표시 → 반영된 전투 ID. 그다음 한 번에 저장합니다.
  - 저장에 실패하면 아무것도 반영되지 않습니다. 보상만 지급되거나 완료 표시만 남는 일이 없습니다.
- 같은 전투 ID는 한 번만 반영합니다(`battles.applied`).
- 완료된 과제는 다시 평가하지 않습니다(`challenges.completed`). 보상은 과제당 한 번입니다.
- 이미 가진 콘텐츠는 다시 지급하지 않고, 결과의 `already`에 표시합니다.
- `finish_battle()`이 여러 번 호출되면 처음 결과를 그대로 돌려줍니다(GameOver 중복 호출 대비).

---

## 9. 카드팩과 개별 카드

- 카드 데이터 기준:
  - 카드 ID는 `code`, 제품(팩)은 `pack_code`입니다(65개 팩).
  - 히어로·모듈러 세트는 `card_set_code`입니다.
- 재수록:
  - 같은 카드의 다른 코드는 `duplicate_of_code`(원본을 가리킴, 356장)와 `duplicated_by`(재수록본 목록, 153장)로 연결됩니다.
  - 카드 데이터의 `quantity`는 팩에 들어 있는 장수입니다.
- 소유 판정 `get_card_ownership(card_id)`:
  1. 카드 자체를 획득했는가 → `via: "card"`
  2. 카드의 팩을 획득했는가 → `via: "pack:<code>"`
  3. 재수록 관계의 다른 코드를 보유했는가 → `via: "reprint:<code>"`
- 보유 장수 정책(`count`)은 미정입니다. 덱의 장수 제한과 연동할 때 정합니다.
- 랜덤 카드팩, 재화, 제작 기능은 없습니다.

---

## 10. 실행 문맥과 개발자 기능

| 문맥 | 판정 | 기록 반영 |
|---|---|---|
| `normal` | 일반 싱글 플레이 | progress.json |
| `autotest` | TestSuite 실행 중, 자동 테스트, 병렬 워커 | 샌드박스(메모리) |
| `developer` | 샌드박스 사용 중 | 샌드박스 |
| `network` | 네트워크 멀티플레이 | **반영 안 함** (검증되지 않은 결과) |
| `deck_test` | 기록하지 않는 문맥(덱 테스트 기능은 삭제되어 현재 쓰는 화면 없음, 보호 구조로 유지) `dev_set_next_context("deck_test")` | 반영 안 함 |
| 오염(`tainted`) | 전투 중 디버그 모드 사용(`debug`), 개발자 전체 허용 사용(`developer_allow_all`: 전투 시작 때 켜져 있었거나 전투 중에 켬) | 반영 안 함 |

**개발자 API [구현]**
- 사용 조건: 디버그 빌드이면서, 에디터 바이너리로 실행했거나 `WC_PROGRESSION_DEV=1`일 때만 동작합니다. 릴리스 빌드에서는 모두 거부됩니다.
- 함수:
  - `dev_set_allow_all("heroes"|"scenarios"|"cards", true/false)`: 메모리에서만 모든 콘텐츠를 허용합니다. progress.json에 기록하지 않으며, 끄면 원래 해금 상태로 돌아갑니다. 켜진 상태로 치른 전투는 기록되지 않습니다.
  - `dev_allow_all_active()`: 하나라도 켜져 있는지 (메뉴 표시용)
  - `dev_use_sandbox(true, copy_real=false)`, `dev_reset_sandbox()`: 테스트 진행 데이터를 메모리에 둡니다. 초기화해도 실제 진행 데이터는 그대로입니다.
  - `dev_load_definitions(path)`: 다른 정의 파일(예: 테스트 파일)을 메모리에 불러옵니다. `""`을 주면 실제 파일로 돌아갑니다.
  - `dev_force_complete(id)`: 샌드박스에서 조건을 강제 달성합니다.
  - `dev_evaluate_sandbox()`: 누적 조건만 즉시 평가합니다.
  - `dev_get_progress("sandbox"|"real")`: 진행 데이터를 조회합니다.
  - `dev_set_next_context(context)`: 다음 전투의 문맥을 지정합니다.
- `WC_PROGRESSION_DEV=0`이면 에디터에서도 개발자 기능을 끕니다(플레이어 화면 확인용).
- **개발자 메뉴 [구현, UI 4-2-2]**: 메인 메뉴 하단의 Developer 버튼(`src/wc/menus/DeveloperMenu.tscn`). 위 사용 조건을 만족할 때만 보입니다. 전체 허용 토글 3개, 테스트 실행, 진행 정보(해금 모드, 소유권 적용 여부, 복구 상태, 사용자 폴더)를 제공합니다. 전체 허용이 켜져 있으면 메인 메뉴 하단에 `DEV: ALL ... (TEMPORARY)`가 표시됩니다. 자세한 내용은 `docs/MENU_SYSTEM.md`.

---

## 11. 조회 함수 (메뉴·덱 편집기용)

| 함수 | 반환 |
|---|---|
| `is_hero_unlocked(id)` / `is_scenario_unlocked(id)` | 실제 해금 여부 |
| `is_hero_usable(id)` / `is_scenario_usable(id)` | 해금됐거나 개발자가 허용함 |
| `get_unlocked_hero_ids()` / `get_unlocked_scenario_ids()` | 목록 |
| `is_card_owned(id)` / `get_card_ownership(id)` / `is_pack_owned(code)` | 소유 여부와 경로 |
| `can_use_card_in_battle(id)` | 전투 사용 가능 여부 (현재 강제하지 않으므로 항상 true) |
| `get_deck_ownership_status(deck_id)` | `missing_cards`, `all_owned`, `battle_usable`, `hero_unlocked`, `rules`(이 함수는 규칙을 검사하지 않아 `checked: false`. 덱 규칙은 UI 4-2-3부터 `src/wc/content/DeckRules.gd`가 따로 검사합니다: `docs/DECK_SYSTEM.md`) |
| `get_challenge_ids()` / `get_challenge_progress(id)` | 정의 여부, 활성 여부, 오류, 완료 여부와 시각, 진행도(현재/목표, 복합 조건은 `parts`), 보상 |
| `get_challenge_rewards(id)` / `get_challenges_for_content(type, id)` | 보상, 콘텐츠를 주는 과제 |
| `get_unlock_info(type, id)` | 해금 여부, 초기 콘텐츠 여부, 조건 존재 여부(`has_condition`), 관련 과제 진행도 |
| `get_newly_unlocked_content()` / `get_last_battle_result()` | 마지막 전투가 준 것 (결과 화면용) |
| `get_stat(metric, key, hero)` | 누적 기록 |
| `get_unlock_mode()` | `legacy_adventure` / `challenges` |
| `get_recovery_status()` / `acknowledge_recovery_notice()` | 손상 복구 결과와 안내 표시 여부 (2절) |

조건이 정의되지 않은 미획득 콘텐츠는 `has_condition: false`입니다. 자동으로 해금하지 않습니다.

기존 함수 `cfc.get_unlocked_heroes()`, `ScenarioDeckData.get_unlocked_scenarios()` 등은 이름과 동작을 유지한 채 진행 데이터를 읽도록 바뀌었습니다.

---

## 12. 덱 편집과 실제 플레이 [인터페이스]

- 덱 편집은 소유와 관계없이 모든 카드를 쓸 수 있습니다(UI 4-2-4). 덱 테스트 기능은 삭제되었습니다. 실제 전투 가능 여부는 `get_deck_ownership_status()`의 `battle_usable`로 판단합니다.
- 덱 규칙 위반(`rules`)과 미획득 카드(`missing_cards`)는 서로 다른 결과로 반환됩니다.

**메뉴에서 읽는 방법 (UI 4-2-3 ~ 4-2-5)**
- 팀 선택·덱 화면·컬렉션은 `src/wc/content/ContentCatalog.gd`의 `content_state(type, id)`로 상태를 읽습니다: `owned`(실제 해금/소유), `usable`(지금 쓸 수 있음), `reason`(`owned` / `ownership_not_enforced` / `developer_temporary` / `not_owned` / `network_game` / `locked`), `developer_temporary`, 해금 조건(`get_unlock_info`).
- 개발자 전체 허용은 `usable`만 바꾸고 `owned`는 절대 바꾸지 않습니다. 컬렉션 요약과 "Heroes unlocked: x / y"는 `owned`만 셉니다.
- `cfc.is_adventure_mode()`는 `!gameData.is_multiplayer_game`이고 이 값의 기본값은 true입니다. 컬렉션은 플레이어 자신의 진행을 보여 주므로 화면에 있는 동안 네트워크 상태를 보지 않습니다(`ContentCatalog.set_progress_view`).
- 메뉴는 `cfc.get_unlocked_heroes()` / `ScenarioDeckData.get_unlocked_scenarios()`(목록이 비면 자동 해금)를 새로 호출하지 않습니다. 팀 선택이 기존대로 한 번 부르는 것만 유지합니다.
- 테스트용 도전 과제 정의(`data/progression/test/unlock_conditions_test.json`)는 실제 게임에 표시하지 않습니다. 컬렉션 테스트는 메모리 전용 `ProgressionManager`(진행 파일 없음)에 이 정의를 읽혀서 확인합니다(`Test/content/ContentTests.gd`의 `_collection`).
- (덱 테스트 화면은 삭제되었습니다. 나중에 기록하지 않는 전투가 필요하면 `deck_test` 문맥을 쓸 수 있습니다.)

---

## 13. 저장·불러오기·롤백 [구현, 제약 있음]

- `save_gamedata_to_file()`이 저장 파일에 `"progression"`(전투 ID와 그 시점의 전투 기록)을 함께 넣습니다.
  - 대상은 수동 저장, 라운드 자동 저장(롤백), `_restart.json`입니다.
  - 멀티플레이 동기화 검사용 `save_gamedata()`에는 넣지 않습니다(클라이언트별 값이라 desync가 생기기 때문).
- 불러오기, 롤백, 옵션의 Restart(`_restart.json` 불러오기) 시 전투 ID와 기록이 그 시점으로 돌아갑니다. 저장 이후 기록은 이중 집계되지 않습니다.
- 진행 시스템 이전의 저장 파일은 파일 내용의 해시로 전투 ID를 정합니다. 같은 파일은 항상 같은 전투로 취급되어 한 번만 반영되고, 기록은 불러온 시점부터 시작합니다.
- 같은 저장 파일로 다시 이겨도 반영되지 않습니다(이미 반영된 전투 ID).
- TRY AGAIN과 새 게임은 새 전투입니다.

**아직 정하지 않은 정책과 한계**
- 전투 도중 메인 메뉴로 나가거나 강제 종료하면 그 전투의 기록은 반영하지 않습니다(현재 임시 동작, 영구 정책은 미정).
- 반영된 전투 ID는 영구 보존합니다. 다만 200개 제한이 있던 개발 중 버전에서 이미 지워진 ID는 복구할 수 없습니다(실제 배포 전이므로 해당 사용자는 없음).
- 진행 시스템 이전 저장 파일에서는 저장 전까지의 기록을 알 수 없습니다.
- 롤백 후 같은 전투를 이기면 그 전투는 한 번만 반영됩니다. 롤백 이전에 쌓였다가 롤백으로 사라진 기록은 반영되지 않습니다.

---

## 14. 멀티플레이 확장 [인터페이스]

세션의 히어로마다 다음 정보가 들어 있습니다.
- `slot`: 행동한 히어로
- `hero_id`
- `player_id`: 실제 플레이어(`PlayerData.network_id`)
- `local`: 이 컴퓨터의 플레이어인지

여기에 전투 ID, 시나리오 ID, 난이도가 함께 기록됩니다. 다른 플레이어 히어로의 행동은 로컬 기록에 들어가지 않습니다.

목표 정책은 다음과 같습니다.
- 각자 자신이 해금한 히어로와 소유 카드를 사용합니다.
- 빌런은 호스트가 해금한 것 중에서 고릅니다. 같이 싸웠다는 이유로 해금되지 않습니다(빌런 보상은 각자의 조건으로만 지급).
- 기록과 보상은 각자 독립적으로 받습니다.

현재는 네트워크 게임을 `network` 문맥으로 보고 진행 데이터에 **반영하지 않습니다**. 원격 소유권 검증, RPC 연동, 보상 동기화는 멀티플레이 안정화 단계에서 다룹니다.

---

## 15. 테스트 실행 방법

진행 시스템을 수정할 때 다시 돌릴 수 있는 테스트가 `Test/progression/`에 있습니다.

| 경로 | 내용 |
|---|---|
| `Test/progression/run_progression_tests.sh` | 실행 스크립트 (Git Bash / Linux) |
| `Test/progression/ProgressionTestRunner.tscn` / `.gd` | 시작 장면. 격리 프로필 표시 파일이 없으면 실행을 거부하고 종료 |
| `Test/progression/ProgressionTests.gd` | 테스트 본문 |
| `Test/progression/scenarios/test_1p_prog_*.json` | 실제 엔진 기록 검증용 TestSuite 시나리오 9개. 하위 폴더라서 기존 표준 TestSuite에는 포함되지 않음 |
| `Test/progression/fixtures/legacy_settings.json` | 이전 버전 사용자의 settings.json 예시 (이관 검증용) |

**실행**
```bash
# Godot 3.5.x 에디터 실행 파일 경로 지정 (개발자 기능 테스트에 에디터 바이너리 필요)
export GODOT=/c/Godot/Godot_v3.5.3-stable_win64.exe
Test/progression/run_progression_tests.sh            # unit (기본)
Test/progression/run_progression_tests.sh all        # unit, suite, rhino, klaw, menu
Test/progression/run_progression_tests.sh unit suite # 여러 개
```

| 모드 | 내용 | 소요 |
|---|---|---|
| `unit` | 저장·이관·손상 복구·전투 ID 보존·조건 검증·과제·보상·문맥·개발자 기능·소유권 | 약 30초 |
| `suite` | TestSuite로 실제 카드 플레이·피해·위협 제거가 기록되는 값 | 약 2분 |
| `rhino` / `klaw` | 실제 게임: 저장·불러오기·롤백·승리·패배·TRY AGAIN·디버그·메인 메뉴 이탈 | 각 약 2분 |
| `menu` | 팀 선택 목록, 개발자 전체 허용, 기존 덱 | 약 30초 |

**격리**
- 실제 사용자 데이터를 쓰지 않습니다. Godot의 사용자 폴더를 `APPDATA`(Windows) / `XDG_DATA_HOME`(Linux)로 테스트 프로필에 옮겨 실행합니다.
- 테스트 프로필: `WC_TEST_PROFILE` (기본 `$TMPDIR/wc_progression_tests` 또는 `/tmp/wc_progression_tests`). 실제 사용자 폴더를 지정하면 스크립트가 거부합니다.
- 실행마다 테스트 프로필의 settings.json(픽스처로 교체), progress 파일, 테스트 임시 파일을 초기화합니다. 카드 캐시는 재사용합니다.
- 픽스처는 `load_cards_online: false`라서 온라인 카드 다운로드를 하지 않습니다.

**결과**
- 화면: 모드별 `FAIL` 줄과 `finished: passed N failed M`, SCRIPT ERROR 수. 실패가 있으면 종료 코드 1.
- 파일: `<테스트 프로필>/Godot/app_userdata/WC/progression_test_results/<모드>.log`(결과), `<모드>.godot.log`(엔진 로그).

**알려진 테스트 환경 제약**
- `rhino`/`klaw` 종료 시 장면 정리 중 `CardTemplate.set_focus`의 "previously freed instance" SCRIPT ERROR가 1~2건 나올 수 있습니다. 모든 검사가 끝난 뒤의 기존 결함이며 결과에는 영향이 없습니다.
- 1인 TestSuite에서 Web-Shooter 플레이가 실행되지 않아 업그레이드 기록은 Heroic Intuition과 2히어로 시나리오로 확인합니다.
- 결과 판정은 테스트 본문의 기대값 기준입니다. 기록 수집 위치를 바꾸면 `_suite()`의 `expect` 표를 함께 갱신하세요.
