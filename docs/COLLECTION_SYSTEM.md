# 컬렉션 (UI 4-2-5)

메인 메뉴 COLLECTION 화면입니다. 모든 플레이어가 열 수 있고, 읽기 전용입니다.
해금·소유·도전 과제 데이터는 `docs/PROGRESSION_SYSTEM.md`, 덱 규칙은 `docs/DECK_SYSTEM.md`를 보세요.

## 1. 파일

| 파일 | 역할 |
|---|---|
| `src/wc/menus/CollectionMenu.gd`, `.tscn` | 화면 (코드로 구성) |
| `src/wc/content/ContentCatalog.gd` | 히어로·악당·플레이어 카드 목록, 상태(`content_state`), 기록, 검색 |
| `src/wc/content/ContentDetails.gd` | 상세 표시 (팀 선택 팝업과 같은 것) |
| `src/wc/content/LockBadge.gd` | 잠금 자물쇠 / DEV 표시 |
| `src/wc/MainMenu.gd` | `_button_allowed("Collection")` = true |

## 2. 화면

- 위쪽 요약: "Heroes: x / 59   Villains: x / 55   Cards owned: x / 1231   Challenges: x / y".
  실제 해금·소유만 셉니다. 개발자 도구의 임시 전체 허용은 목록에 "DEV"로 보이지만 세지 않습니다.
- 탭 4개 + 왼쪽 목록 + 오른쪽 상세 + "Back to main menu"(Esc도 같음, 카드 확대가 열려 있으면 확대만 닫음).

| 탭 | 목록 | 필터 | 상세 |
|---|---|---|---|
| 히어로 | 59명, 카드 그림 + 이름, 잠금 자물쇠 / DEV | 검색(이름·얼터 에고), 전체/해금/잠금 | 히어로·얼터 에고 카드, 능력치, 기록(이전 버전에서 옮긴 승리 구분), 해금 방법, 히어로 카드 |
| 악당 | 55개 | 검색, 전체/해금/잠금 | 악당 단계, 주요 음모, 조우 세트, 권장 모듈러, 난이도, 옵션, 기록, "난이도별 승리는 기록되지 않음", 해금 방법 |
| 카드 | 플레이어 카드 1231장(재수록은 하나로), 40장씩 페이지 | 이름+문구 검색, 히어로 카드/성향·기본 카드, 소유/미소유, 팩 | 카드, 종류·비용·성향·히어로·특성·팩·재수록, 해금 방법 |
| 도전 과제 | 정의된 과제 | 전체/진행 중/완료 | 설명, 조건(AND/OR 부분, 누적 진행 막대), 보상, 완료 날짜 |

- 카드 탭 안내: "현재 카드 획득 및 소유권 제한 시스템은 적용되지 않았습니다." (`ownership_enforced`가 false일 때)
- 도전 과제:
  - 누적 조건은 "1 / 3"처럼 진행을 보여 줍니다.
  - 한 전투 조건은 전투가 끝날 때만 알 수 있으므로 "전투가 끝날 때 확인합니다."로 표시합니다(가짜 진행 없음).
  - 받기 버튼은 없습니다. 보상은 완료할 때 자동으로 지급됩니다.
  - 실제 게임 정의(`data/progression/unlock_conditions.json`, `legacy_adventure`)에는 과제가 없으므로 "아직 등록된 도전 과제가 없습니다."를 표시합니다. 테스트용 과제 8개는 실제 게임에 표시하지 않습니다.

## 3. 데이터 규칙

- 들어올 때마다 `cfc.progression`과 카드 데이터에서 새로 읽습니다(목록 캐시는 언어별 카드 목록만).
- 화면에서 진행 데이터·설정·덱을 쓰지 않습니다. `cfc.get_unlocked_heroes()` 같은 자동 해금 함수도 부르지 않습니다.
- 상태는 `ContentCatalog.content_state`: 히어로·악당은 해금(`owned`)이면 정상, 아니면 잠김, 개발자 임시 허용이면 DEV. 카드는 소유 / 미등록(소유권 미적용: 사용 가능) / 미소유.
- `gameData.is_multiplayer_game`의 기본값이 true라서 그대로 두면 모든 콘텐츠가 "네트워크 게임에서 사용 가능"으로 보입니다. 컬렉션에 있는 동안은 네트워크 상태를 보지 않습니다(`ContentCatalog.set_progress_view(true)`, 화면을 나가면 false).
- 악당별 난이도 기록은 진행 데이터에 없습니다(`by_difficulty_collected: false`).

## 4. 테스트

```
GODOT=/c/Godot/Godot_v3.5.3-stable_win64.exe WC_TEST_PROFILE=<격리 폴더> bash Test/content/run_content_tests.sh collection
```

- 실제 정의로 요약·목록·필터·상세·빈 도전 과제 문구를 확인합니다. 네트워크 게임 직후 상태(`is_multiplayer_game = true`)에서도 잠김으로 보이는지 확인합니다.
- 도전 과제는 메모리 전용 `ProgressionManager`(진행 파일 없음)에 테스트 정의(`data/progression/test/unlock_conditions_test.json`)를 읽혀서 확인한 뒤 원래 `cfc.progression`으로 돌려놓습니다.
- 끝에 진행 데이터와 사용자 파일(진행·설정·덱·저장)이 바뀌지 않았는지 확인합니다.
