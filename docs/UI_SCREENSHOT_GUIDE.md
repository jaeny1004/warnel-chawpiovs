# UI 스크린샷 가이드

UI 4-4 디자인 작업 전에 현재 화면을 같은 조건으로 다시 찍기 위한 절차입니다. 결과물은 저장소에 넣지 않는 참고 자료입니다.

## 1. 결과 위치

```
_ui_reference/
├─ .gitignore          (* : 폴더 전체를 git에서 제외, 루트 .gitignore는 그대로)
├─ .gdignore           (Godot가 PNG를 가져오지 않게)
└─ before_ui_44/
   ├─ 01_main_menu/ … 12_dialogs/   (원본 PNG)
   ├─ SCREENSHOT_INDEX.md          (파일별 설명)
   ├─ contact_sheet_NN.png         (16장씩 모아 본 미리보기)
   └─ manifest_<모드>_<가로>.json   (목록 생성용)
```

| 폴더 | 화면 |
|---|---|
| 01_main_menu | 메인 메뉴(일반/개발자), 새 버전 안내, 크레딧 |
| 02_hero_selection | 팀 선택 히어로 목록·검색·필터·상세, 팀 1명, 개발자 전체 허용 4명 |
| 03_deck_selection | 덱 드롭다운, 덱 선택 팝업, 출발 검사 규칙 오류 |
| 04_villain_selection | 악당 목록·상세, 전문가 모드, 모듈 선택 |
| 05_deck_management | 덱 목록, 검색·선택, 성향 필터, 새 덱 |
| 06_deck_editor | 덱 편집기, 검색, 덱 정보, 규칙 문제 |
| 07_collection | 히어로·악당·카드·도전 과제 탭 (도전 과제는 테스트 정의로도) |
| 08_settings | 설정 6개 탭, 복구 안내(복구 없음), 개발자 환경의 게임플레이 탭 |
| 09_developer | 개발자 메뉴 5개 섹션, 고급 설정 값 오류 |
| 10_multiplayer | Host/Join 메뉴, 방 목록(서버 요청 없이) |
| 11_ingame | 전투 화면, 게임 메뉴(개발자/일반), 게임 중 설정, 게임 중 개발자 메뉴 |
| 12_dialogs | 확인 창(덱 삭제, 설정 초기화, 캐시, 전체 삭제), 카드 확대, 덱 규칙 경고, 저장 안 한 변경, 복구 안내 상태별 |

## 2. 준비

- Godot 3.5.3 실행 파일
- **격리 프로필**: 실제 사용자 폴더가 아닌 별도 폴더. 테스트 실행기가 실제 사용자 폴더(APPDATA)를 거부합니다.
- 프로필 안에 카드 데이터와 카드 이미지(`.../app_userdata/WC/Sets/images`)가 있어야 합니다. 없으면 스크립트가 거부합니다(카드가 글자로만 보이기 때문). 이미지를 받은 프로필의 `Sets/`를 복사해 두면 됩니다.
- 실행 중인 다른 게임 창이 없어야 결과가 섞이지 않습니다. 스크립트는 창을 하나씩 순서대로 띄웁니다.

## 3. 실행

```
GODOT=<Godot 3.5.3 실행 파일> WC_TEST_PROFILE=<격리 프로필> bash Test/content/take_ui_screenshots.sh
```

순서 (창 하나씩):
1. `shots_player` 1280x720, 복잡한 화면만
2. `shots_dev` 1280x720, 복잡한 화면만
3. `shots_player` 1920x1080 전체
4. `shots_dev` 1920x1080 전체
5. `shots_ingame` 1920x1080 (전투를 하나 시작)

선택 환경 변수: `WC_SHOTS_LOCALE`(기본 `ko`), `WC_TEST_TIMEOUT`(창 하나당 초, 기본 900). 다른 폴더에 받으려면 첫 인자로 경로를 줍니다.

한 모드만 다시 찍기:
```
GODOT=… WC_TEST_PROFILE=… WC_TEST_LOCALE=ko WC_CONTENT_SHOTS=<결과 폴더> \
  WC_TEST_RESOLUTION=1920x1080 bash Test/content/run_content_tests.sh shots_dev
```
같은 이름의 PNG는 덮어쓰고, 목록과 미리보기는 남아 있는 모든 manifest로 다시 만듭니다.

## 4. 동작 원칙

- 코드: `Test/content/UIShots.gd` (MenuTests.gd를 확장, 화면 이동은 집중 테스트와 같은 함수 사용). 실행기: `Test/content/ContentTestRunner.gd`.
- 실행마다 격리 프로필의 progress / settings / Decks / Saves / Gfx를 초기화한 뒤 찍습니다. 진행 상태는 새 프로필(초기 해금)입니다.
- **개인 정보:** 스크린샷 실행은 settings에 `hide_folder_label`을 넣어 사용자 폴더 경로를 숨깁니다. 개발자 메뉴의 정보에서도 경로를 숨깁니다. 멀티플레이 방 목록은 로비 서버 주소를 메모리에서만 비워 네트워크 요청 없이 찍습니다. 개발자 고급 설정에 보이는 서버 주소는 게임 기본값(공개 서비스 주소)입니다.
- **일반 플레이어와 개발자 분리:** `shots_player`는 `WC_PROGRESSION_DEV=0`(개발자 버튼 없음), `shots_dev`·`shots_ingame`은 개발자 권한. 목록의 "권한" 칸에 적습니다.
- **위험 작업:** 확인 창만 열고 항상 취소합니다. 덱 삭제·저장 확인도 실행하지 않습니다.
- **흉내 낸 화면:** 새 버전 안내(버전 9.9.9), 복구 안내 상태별 화면(실제 손상 파일 없이 상태 값으로 열기), 도전 과제(테스트 정의를 메모리 진행에만 넣음; 실제 게임에 과제를 추가하지 않음). 목록의 "구현 상태" 칸에 적습니다.
- **찍지 않는 화면:** 멀티플레이 로비(열면 네트워크 서버를 열고 로비 서버에 요청함), 덱 테스트(삭제됨).

## 5. 확인

- `SCREENSHOT_INDEX.md`의 장 수와 폴더별 목록, `contact_sheet_*.png`로 빠진 화면이나 검은 화면이 없는지 봅니다.
- 실행 로그: 격리 프로필의 `content_test_results/<모드>.log`, `<모드>.godot.log`. 스크린샷 실행은 검사가 아니라서 흐름 확인은 `note` 줄로만 남습니다.
- 결과 폴더는 `_ui_reference/.gitignore`로 git에서 빠집니다. 커밋 전에 `git status`에 `_ui_reference`가 보이지 않는지 확인하세요.
