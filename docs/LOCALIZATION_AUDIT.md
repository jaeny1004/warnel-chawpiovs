# 한국어화 현황 조사 (UI 4-3-1)

기존 한국어 번역과 카드 한국어 오버레이를 전수 조사한 결과입니다. 자동 카드 이미지 생성 설계는 `docs/CARD_IMAGE_GENERATION_PLAN.md`, 번역 용어 기준은 `docs/localization/glossary_ko.md`를 참고하세요.

- 기준: 커밋 `edc59b4`, 2026-12-08 작업본
- 표기: **[확인]** 코드·데이터에서 직접 확인 · **[측정]** 실제 실행으로 측정 · **[추정]** 근거가 있는 예상 · **[제안]** 앞으로의 설계
- 이번 조사에서 게임 코드, 번역 데이터, 카드 이미지, 사용자 데이터는 바꾸지 않았습니다. 조사 스크립트와 측정 도구는 프로젝트 밖 임시 폴더에서 격리 프로필로 실행했습니다.

---

## 1. 한국어화 관련 파일 [확인]

### 1-1. 번역 데이터

| 파일 | 역할 | 읽는 곳 |
|---|---|---|
| `Lang/card_data_ko.json` | 카드별 한국어 데이터. 카드 코드 → `Name`, `text`, `flavor`, `traits`(인쇄됐지만 데이터에 없는 특성만) | `CFControlExtended.load_card_translations()`(본문을 BBCode로 변환), `KoreanCardOverlay.korean_data()`(원본 그대로 읽고 오버레이 전용 변환) |
| `Lang/card_data_fr.json`, `card_data_es.json` | 프랑스어·스페인어 카드 데이터(이미지는 각 언어 서버의 인쇄본을 받음) | 같은 함수 |
| `Lang/translation.ko.csv` (+ `.ko.translation`) | UI 문구, 카드 유형 이름(`Event` 등 영어 원문이 키), 특성(`TRAIT_<이름>`), 능력 안내 문구. 720키 | Godot `TranslationServer` (`tr()`, Label/Button 자동 번역) |
| `Lang/translation.en/fr/es.csv` (+ `.translation`) | 다른 언어 UI. en 61키(키 → 영어 문장), fr·es 375키 | 같음 |
| `Lang/*.csv.import` | Godot 가져오기 설정(`compress=true`) | 에디터 / 가져오기 |
| `docs/localization/glossary_ko.md` | 번역 용어집(사용자 확정·확정·검토 필요·제안·미정) | 사람 |
| `docs/localization/missing_traits_ko.csv` | 번역이 없는 특성 키 목록(작성 당시 171개) | 사람 |

`user://Lang/card_data_ko.json`이 있으면 프로젝트 파일 대신 읽습니다(`read_json_file_with_user_override`).

### 1-2. 카드 오버레이 코드

| 파일 | 줄 수 | 역할 |
|---|---|---|
| `src/wc/KoreanCardOverlay.gd` | 1061 | 카드 이미지 위에 한국어를 그리는 `Node2D`. 결정(`compute_plan()`)과 그리기(`_draw()`)가 분리됨 |
| `src/wc/KoreanCardLayout.gd` | 1174 | 카드 유형별 템플릿(영역 좌표), 적용 대상 목록(`ENABLED_CARDS`), 이미지 분석(`analyze()`) |
| `src/wc/KoreanCardChecker.gd` | 216 | 같은 `compute_plan()`으로 카드별 판정(PASS/PARTIAL/FAIL/SKIP) CSV 작성 |
| `src/wc/debug/KoreanCardCheck.gd/.tscn` | 138 | 검사기를 여러 세트에 돌리는 디버그 장면(명령줄 인자로 세트·출력 폴더 지정) |
| `src/wc/KoreanFontFallback.gd` | 73 | 게임 폰트(Bangers 등)에 한글 대체 폰트(NanumGothic)를 붙임 |
| `src/wc/debug/KoreanFontPreview.gd/.tscn` | 103 | 대체 폰트 확인용 미리보기 |
| `src/wc/CardFront.gd` | — | 카드 앞면. 이미지가 바뀔 때 `_refresh_korean_overlay()`로 오버레이를 만들거나 지움 |
| `src/wc/CardTemplate.gd` | — | `section_name_tr["ko"]`: 능력 이름(굵은 글씨) 한국어 표. 능력 텍스트 패널이 이 이름으로 한국어 본문을 찾음 |
| `src/wc/WCUtils.gd` | — | `get_translated_property()`: 카드 이름·본문을 현재 언어 데이터에서 가져옴(텍스트 모드, 알림, 배너) |

### 1-3. 폰트·아이콘

- `fonts/korean/NanumGothic-Regular.ttf` (SIL OFL 1.1, `fonts/korean/OFL.txt`). 한국어 굵은·기울임 글꼴은 없음: 오버레이는 굵게 = 조금 밀어서 두 번 그리기, 기울임 = 기울이기 변환.
- 자원 아이콘: `assets/icons/resource_red/blue/green/yellow.png`(덱 편집기와 같은 그림). `per_hero`, `boost_star`는 도형으로 그림.

### 1-4. 그 밖의 한국어 사용처

`board/AbilityAlert.gd`, `IdentityAbilities.gd`, `RevealSpotlight.gd`, `RuleFrames.gd`, `StackEventDisplay.gd`, `VillainBanner.gd`, `content/ContentUI.gd`, `InfoPopup.gd`, `LockBadge.gd`: 한국어 폰트(NanumGothic)를 직접 쓰거나, 한국어 카드 본문의 능력 이름 형식을 해석합니다. `VillainBanner.gd`는 이름 뒤 조사(을/를 등)를 받침으로 고릅니다.

### 1-5. 테스트·문서

- 자동 테스트: 전용 한국어화 테스트는 없습니다. `Test/content/ContentTests.gd`가 덱 편집기 검색에서 한국어 카드 본문을 쓰고, `MenuTests.gd`가 언어 변경을 확인합니다. 카드 오버레이는 `KoreanCardCheck` 디버그 장면으로 검사합니다.
- 문서: `docs/localization/glossary_ko.md`, `docs/DESIGN_SYSTEM.md`(한국어 폰트 규칙).

### 1-6. 이미지 캐시

| 위치 | 내용 |
|---|---|
| `user://Sets/images/<pack>/<code>.png` | 받은 영어 카드 이미지 |
| `user://Sets/images_<lang>/...` | 그 언어 서버가 있을 때 받은 인쇄본(현재 fr·es만, ko 서버 없음) |
| `user://Sets/tmp_images/` | 받는 중인 임시 파일 |
| 메모리 | `cfc._card_texture_cache`(파일명 → ImageTexture), `_cropped_texture_cache`, `_img_filename_cache`. 언어를 바꾸면 모두 비움 |
| 메모리 | `Engine` 메타 `korean_card_layout_cache`(카드·이미지 크기·템플릿별 분석 결과), `korean_card_data_raw` |

한국어 오버레이 결과(그려진 그림)를 저장하는 캐시는 없습니다.

### 1-7. 의존 관계

```
card_data_ko.json ──► cfc.load_card_translations() ──► WCUtils.get_translated_property() ──► 텍스트 모드 · 알림 · 배너 · 능력 패널
        │
        └──────────► KoreanCardOverlay.korean_data() ─┐
translation.ko.csv (유형·특성) ──► TranslationServer ─┤
KoreanCardLayout (템플릿 · ENABLED_CARDS · analyze) ──┼──► KoreanCardOverlay.compute_plan() ──► _draw()   (CardFront 아래 자식)
카드 이미지 (cfc.get_external_texture) ──────────────┘                     └──► KoreanCardChecker (보고서)
```

---

## 2. 카드 데이터 규모 [확인]

게임의 로딩 규칙(`load_card_definitions`, `dont_load_this_card`)을 그대로 따라 셌습니다. 기본 설정(베타 세트 끔, 팬메이드 끔) 기준입니다.

| 항목 | 수 |
|---|---|
| `Sets/SetDefinition_*.json` 파일(박스) | 65개 (그중 베타 19개) |
| 파일 안 레코드 | 4,420 (연결 카드 `linked_card` 포함 4,789) |
| 로딩 제외 | 베타 박스 973, 양면을 합친 주요 음모 대표 레코드·제외 세트 70 |
| **기본 설정에서 로딩되는 카드 면** | **3,672** (팩 46개) |
| 베타 세트를 켜면 | 4,695 |
| 팬메이드(`Sets_fanmade`, 1박스 red_hulk_by_merlin) | 20 |
| 재수록 카드(`duplicate_of_code`) | 293 |
| 재수록을 뺀 카드 면 | 3,379 |
| 양면·연결 카드 면(`linked_to_code` 또는 `linked_card`) | 593 (그중 부모 레코드에 들어 있던 뒷면 295) |
| 주요 음모 면(1A/1B…) | 224 |
| 로컬 이미지 파일(격리 프로필 `Sets/images`) | 3,674 |

### 카드 유형별 (기본 설정, 괄호는 재수록 제외)

| 유형 | 면 | | 유형 | 면 |
|---|---|---|---|---|
| hero | 64 (64) | | minion | 353 (353) |
| alter_ego | 61 (61) | | treachery | 328 (328) |
| villain | 191 (191) | | attachment | 280 (280) |
| ally | 298 (281) | | main_scheme | 224 (224) |
| event | 527 (467) | | side_scheme | 314 (314) |
| upgrade | 445 (414) | | obligation | 81 (81) |
| support | 178 (144) | | environment | 87 |
| resource | 192 (42) | | player_side_scheme | 24 (23) |
| | | | leader 16, evidence_means/motive/opportunity 각 3 | |

- 가로형으로 인쇄된 유형: main_scheme(224), side_scheme, environment, player_side_scheme. 이미지 파일은 모두 세로(300×419)로 돌려 저장됩니다(가로 파일 1장).
- 일반 배치를 따르지 않는 특수 카드: 오버레이 템플릿이 없는 environment·player_side_scheme·leader·evidence 136면, 영어 데이터에 `back_text`/`back_name`이 있는 2면.

### 이미지 생성 대상 수

- 재수록 카드는 텍스트는 원본과 같지만 이미지 파일이 따로 있고(하단 팩 표시가 다름) 원본 이미지도 따로 받습니다. 그래서 생성 대상은 **이미지 파일 단위(카드 면 단위)**이고, 번역은 원본 카드에서 재사용합니다.
- 전체 대상: 기본 3,672면 (베타 포함 4,695, 팬메이드 +20)
- 현재 번역이 있는 대상: 151면
- 다음 단계 후보: 기본 세트 남은 59면(Klaw·Ultron 시나리오, 모듈 세트, Expert 세트)

---

## 3. 카드 한국어 번역 현황 [확인]

`card_data_ko.json`: 151개 항목, 모두 실제 카드와 연결됨(연결 안 되는 ID 0, 빈 값 0, 본문 안에 영어 문장이 남은 항목 0). 151개 모두 `ENABLED_CARDS`(151개)와 정확히 일치합니다.

| 필드 | 번역됨 | 비고 |
|---|---|---|
| `text` (효과) | 147 | 나머지 4면은 영어 데이터에 본문이 없음 |
| `flavor` | 93 | 플레이버는 번역 필수 아님(용어집 0-6) |
| `Name` | 91 | 인물 이름·조우 카드 제목은 정책상 영어 유지(용어집 B) |
| `traits` | 1 | 01172(데이터에 특성 누락)만. 나머지 특성은 CSV의 `TRAIT_` 키 |
| 유형 | CSV 15종 | Environment, Player Side Scheme(번역 있음: "플레이어 사이드 음모"), Leader, Evidence 3종은 없음 |
| 부제목(subname) | 0 | 정책상 영어 유지 |

**완전 번역 판정:** 효과(있으면), 특성(있으면, CSV), 유형(CSV)이 모두 한국어일 때 완전 번역으로 셉니다. 이름은 정책상 영어인 경우가 많아 따로 셉니다. 플레이버는 필수가 아니지만 151면 중 데이터에 플레이버가 있는 면은 모두 번역됐습니다.

| 구분 | 면 |
|---|---|
| 완전 번역 | 151 |
| 일부 번역 | 0 |
| 번역 없음 | 3,521 |
| **전체 번역률** | **4.1 %** (151 / 3,672) |

### 유형별 번역률 (완전 번역 / 전체)

| 유형 | 번역 | 비율 | | 유형 | 번역 | 비율 |
|---|---|---|---|---|---|---|
| hero | 5 / 64 | 7.8 % | | minion | 9 / 353 | 2.5 % |
| alter_ego | 5 / 61 | 8.2 % | | treachery | 19 / 328 | 5.8 % |
| ally | 16 / 298 | 5.4 % | | attachment | 4 / 280 | 1.4 % |
| event | 30 / 527 | 5.7 % | | main_scheme | 2 / 224 | 0.9 % |
| upgrade | 23 / 445 | 5.2 % | | side_scheme | 8 / 314 | 2.5 % |
| support | 13 / 178 | 7.3 % | | obligation | 5 / 81 | 6.2 % |
| resource | 9 / 192 | 4.7 % | | villain | 3 / 191 | 1.6 % |
| environment, player_side_scheme, leader, evidence | 0 | 0 % | | | | |

### 세트별

| 팩 | 번역 / 면 |
|---|---|
| Core Set | 151 / 210 (71.9 %) — 히어로 5명 기본 덱, 각 의무·숙적 세트, Rhino 시나리오, 표준 세트 |
| 나머지 45개 팩 | 0 |

### 특성

데이터의 서로 다른 특성 199종 중 CSV에 한국어가 있는 것은 34종입니다. 카드 기준으로는 특성이 있는 2,313면 중 1,213면이 모든 특성을 한국어로 표시할 수 있습니다(특성 하나라도 없으면 오버레이는 특성 줄을 영어로 둠).

---

## 4. 일반 UI 번역 현황

### 4-1. CSV [확인]

| 언어 | 키 | 비고 |
|---|---|---|
| ko | 720 | fr에 없는 키 345개(UI 4-2에서 추가한 한국어 전용 영어 문장 키 포함) |
| fr / es | 375 | 모두 ko에도 있음 |
| en | 61 | `BTN_*`, `SETTINGS_*` 같은 키 → 영어 문장 |

한국어 값에 한글이 없는 항목 5개: `TRAIT_AVENGER`, `TRAIT_HYDRA`, `TRAIT_BLACK_PANTHER`(영어 유지 정책), `VILLAIN ATTACK`, `VILLAIN SCHEME`(배너 영문 제목, 의도된 영어).

### 4-2. 화면별 정적 조사 [추정: 정규식 기반]

코드와 장면 파일에서 `tr("…")` 호출, 장면의 `text = "…"`, 스크립트의 `.text = "…"` 같은 문자열을 모았습니다. 실행하지 않은 정적 조사라 정확한 개수가 아니라 규모와 예시입니다. 노드 이름이 문자열로 걸린 경우처럼 잘못 잡힌 것도 섞여 있습니다.

| 화면 | `tr()` 번역됨 | `tr()` 한국어 없음 | 장면 문자열 번역 없음 | 코드 직접 영어 | 예시 |
|---|---|---|---|---|---|
| 메인 메뉴 | 0 | 0 | 4 | 11 | "LOADING...", "NETWORK ERROR: ", "Clear Cache & Exit", "What's New?" |
| 히어로·빌런 선택 | 32 | 0 | 13 | 3 | "Expert Mode", "Modular encounter", "Next >>", "Your Team" |
| 덱 관리 | 10 | 0 | 16 | 3 | "Delete Deck?", "Download MarvelCDB Deck…", "Reset ALL DEcks" |
| 덱 편집기 | 11 | 0 | 11 | 7 | "Deck might be invalid. Save anyway?", "All Types", "Show Hero cards", "Done" |
| 컬렉션·도전 과제 | 15 | 0 | 0 | 0 | 상세의 유형·특성 값이 영어 데이터 그대로 |
| 설정 | (SettingsPanel은 `tx()`로 번역) | 0 | 6 | 1 | 게임 메뉴 "Load", "Save", "Restart", "Main Menu" |
| 개발자 메뉴 | — | — | — | 5 | 정책상 영어 전용 |
| 멀티플레이 | 0 | 0 | 13 | 5 | "JOIN GAME", "Host IP: ", "Fetching Rooms - Please wait..." |
| 전투 UI | 21 | 3 (`TARGET`, `TURN`, `VIEWING`) | 23 | 18 | "VILLAIN PHASE", "ROUND %d", "Game Over (Victory)", "Yes"/"No", "Interrupt!" |
| 엔진 메시지 | 1 | 1 | 1 | — | 선택 창 안내 `"Choose 1 defender.\n{defender_name} is a…"` |

- **동적 문자열:** `tr("…") % 값` 형식이 20여 곳 있습니다(대부분 번역됨). 카드 이름이 들어가는 알림은 `get_translated_property("shortname")`으로 한국어 이름을 씁니다.
- **카드 데이터에서 오는 문자열:** 컬렉션·덱 정보 상세의 "종류: Ally", "특성: Hero for Hire.", 팩 이름은 영어 데이터 그대로입니다(번역 데이터를 거치지 않음).
- **전투 로그:** 누적 로그 화면은 없습니다. 전투 문구는 Announcer 알림·배너·능력 안내로 나오며, 엔진 스크립트 문구(`get_display_text()`)는 영어가 섞입니다.
- **게임 결과 화면:** `GameOver.gd`가 "Game Over (Victory/Defeat)"를 직접 씁니다(번역 없음).

### 4-3. 용어가 일관되지 않은 UI 번역 [확인]

| 영어 | 다른 곳의 기준 | 섞여 쓰인 곳 |
|---|---|---|
| Villain | 악당(카드 17, UI 20) | `Villain Phase` → "빌런 페이즈", `Villain: When Revealed` → "빌런 – 공개 시 효과" |
| Alter-Ego | 일상(카드 14) | `Alter Ego` → "얼터 에고", `Search heroes (name, alter ego)` → "…얼터 에고" |
| Ally | 동료 | `Ally cards played` → "사용한 아군 카드"(아군 = friendly 번역) |
| Side Scheme | 부가 음모 | `Player Side Scheme` → "플레이어 사이드 음모" |
| Interrupt | 난입 | `Expert (only interruptions)` → "숙련 (끼어들기만)" |

---

## 5. 번역 바이너리 변경 원인 [확인]

| 언어 | HEAD 키 | 작업본 키 | 값이 다른 키 | HEAD = CSV | 작업본 = CSV |
|---|---|---|---|---|---|
| en | 61 | 61 | 0 | 예 | 예 |
| es | 375 | 375 | 0 | 예 | 예 |
| fr | 375 | 375 | 0 | 예 | 예 |
| ko | 720 | 720 | 0 | 예 | 예 |

- 비교 방법: HEAD의 `.translation`과 작업본 파일을 Godot 3.5.3에서 `ResourceLoader`로 읽어 CSV의 모든 키 값을 비교(파일 크기·바이트 비교 아님). 둘 다 `PHashTranslation`, 로캘 같음.
- CSV는 HEAD와 같습니다(en/es/fr은 작업본 줄 끝만 CRLF).
- **원인:** HEAD의 파일은 UI 4-2-6 작업 중 따로 가져오기 한 결과(18:37)와 바이트까지 같고, 작업본 파일은 실행 중인 에디터가 19:41에 다시 가져온 결과입니다(`.import/translation.*.md5` 같은 시각). 값은 같고 압축 해시 표의 바이트 배치만 다릅니다. **번역 내용 변경 없음, 키 추가·누락 없음.**
- 이번 조사에서 이 파일을 복구·재생성·덮어쓰지 않았습니다.

---

## 6. 카드 이미지 표시 과정 [확인]

```
카드 코드
→ cfc.get_card_by_id()                         카드 데이터 (_set = pack_code, _code)
→ CardTemplate.get_art_filename()              앞면이면 cfc.get_img_filename(code), 뒷면이면 CardBacks
→ cfc.get_img_filename()                       "Sets/images[_<lang>]/<pack>/<code>.png", user:// → res:// 순, 없으면 user:// 경로(받기 대상)
→ cfc.get_external_texture(filename)           _card_texture_cache[filename] 또는 WCUtils.load_img()(PNG/WebP/JPEG 머리로 판별) → ImageTexture
→ CardFront.set_card_art() → _enable_texture() → set_texture(art, texture)
→ CardFront._refresh_korean_overlay()          KO이고 대상 카드면 KoreanCardOverlay 자식을 만들고 setup()
→ KoreanCardOverlay._draw()                    compute_plan() → 영어 가리기 → 한국어 그리기
```

- **원본 위치:** `user://Sets/images/<pack_code>/<card_code>.png`. 파일명 = 카드 코드(양면은 `01001a`/`01001b`, 팬메이드는 `<box>_<code>`).
- **받기:** `CardImageDownloader`가 서버 목록(Cerebro, MC4DB, marvelsimulator, narwhal, wololo; fr은 별도 서버)에서 JPEG/WebP를 받아 `mask_image()`로 처리합니다: 가로 카드는 세로로 돌리고, 300×419로 Lanczos 축소, 둥근 모서리 마스크, **RGBA PNG로 저장**. 서버 원본 해상도는 남지 않습니다.
- **언어별 이미지:** `get_dl_lang()`이 현재 언어에 서버가 있으면 `Sets/images_<lang>/`을 씁니다. ko 서버는 없어서 한국어에서도 영어 이미지를 씁니다.
- **텍스처 재사용:** 파일명별 `ImageTexture` 하나를 모든 카드 인스턴스가 공유합니다. 언어를 바꾸면 캐시를 비웁니다.
- **오버레이 생성:** `set_texture(art, …)`, `to_color()`, `to_grayscale()`, 텍스처 전환이 끝날 때(`end_texture_transition`). 앞면 이미지가 보이고 `is_enabled_for()`가 참일 때만 만듭니다.
- **오버레이 해제:** 위 조건이 거짓이 되면(뒷면, 텍스트 모드, 다른 언어) 노드를 지웁니다. 카드가 사라지면 함께 사라집니다.
- **확대:** 손패 hover 확대·카드 클로즈업(`ViewportCardFocus`)은 카드를 복제합니다. 복제본은 오버레이 노드의 스크립트를 잃기 때문에 `CardFront`가 그것을 지우고 새 오버레이를 만듭니다. 화면 배율이 12 % 넘게 바뀌면 `_process()`가 다시 그립니다.
- **이동·애니메이션:** 카드 노드가 움직이는 동안은 그려 둔 내용이 그대로 따라갑니다(다시 그리지 않음). 별도의 이동 효과(`CardMoveFx`)는 카드 텍스처만 그려서 영어로 보입니다.

---

## 7. 오버레이 렌더링 방식 [확인]

- **구현:** 카드 하나당 `Node2D` 하나(`KoreanCardOverlay`)가 `_draw()`에서 모두 그립니다. Label/RichTextLabel/Control 노드는 쓰지 않습니다. 합성된 텍스처를 만들어 저장하는 구조가 아닙니다.
- **다시 그리는 때:** Godot의 CanvasItem은 그린 명령을 보관하므로 `update()`가 불릴 때만 `_draw()`가 실행됩니다(매 프레임 아님). `update()`는 `setup()`, 이미지 영역 변경, 텍스처 전환 끝, 화면 배율 12 % 이상 변화 때 불립니다. `_process()`는 매 프레임 배율만 비교합니다.
- **결정과 그리기 분리:** `compute_plan()`이 무엇을 어디에 그릴지 모두 정하고 `_draw()`는 그 결과만 그립니다. 검사기도 같은 함수를 씁니다. 단, `compute_plan()`은 `_draw()`마다 다시 계산합니다(이미지 분석만 캐시).
- **영어 가리기:** 같은 카드 이미지의 글자 없는 줄·띠를 늘리거나 반복해서 덮습니다(`_cover_stretch`, `_cover_rows`). 배경의 그라데이션과 종이 질감이 유지됩니다. 단색 사각형으로 덮지 않습니다. 원본 파일은 바꾸지 않습니다.
- **영역 찾기:** 템플릿은 영역(제목 띠, 유형 태그, 본문 상자)만 정하고, 영역 안 영어 글자 위치·빈 줄·그림·테두리는 카드 이미지 픽셀을 분석해서 찾습니다(`KoreanCardLayout.analyze()`). 안전하게 찾지 못한 부분은 영어로 둡니다(부분별 판정).
- **이름:** 제목 띠 가운데 정렬(긴 이름은 왼쪽 시작), `NAME_STYLE` 18.5 단위(최소 12). 고유 카드의 별표를 한국어 이름 옆으로 옮김. 인물 이름·부제목·조우 카드 제목은 영어 유지.
- **본문:** 기준 14 단위, 최소 10. 넘치면 0.5 단위씩 줄임. 줄바꿈은 자체 구현(`_layout()`, 글자 단위 폭 계산, 문단 간격, `keep_out` 영역 옆 줄은 좁게).
- **크기 독립:** 모든 결정은 카드 단위(300×419)와 기준 폰트(카드 단위당 4픽셀)로 하고, 그릴 때 변환으로 축소합니다. 작게 그려질 때는 화면 크기 폰트로 바꿉니다(`DISPLAY_FONT_BELOW` 0.75).
- **굵게·기울임:** 한국어 굵은·기울임 글꼴이 없어 두 번 그리기·기울이기 변환으로 흉내 냅니다.
- **아이콘:** `[mental]` 등 자원 아이콘은 PNG, `[per_hero]`·`[star]`는 도형. 지원하지 않는 태그가 있으면 본문을 영어로 둡니다(`_unsupported_tags`).
- **예외:** 카드별 예외는 `CARD_OVERRIDES` 1개(01176)뿐입니다. 나머지는 템플릿과 이미지 분석으로 처리합니다.
- **진단:** 그리지 못한 부분의 이유를 카드마다 한 번 출력합니다(`[korean overlay] … kept in English`).

---

## 8. 화면별 적용 범위 [확인]

| 화면 | 카드 표시 방식 | 한국어 |
|---|---|---|
| 전투 손패·필드·히어로/일상·악당·주요/부가 음모 | 카드 인스턴스(`CardFront`) | 적용 |
| 카드 확대(전투 hover·클로즈업) | 카드 복제(`ViewportCardFocus`) | 적용(복제 시 새 오버레이) |
| 조우·부스트 공개(`RevealSpotlight`) | 카드 복제 | 적용 |
| 버린 카드 더미 조회(`Pile` 팝업) | 실제 카드를 팝업으로 옮김 | 적용 |
| 선택 창(`SelectionWindow`, 카드 뷰어) | `cfc.instance_card` 복제 | 적용 |
| 덱 편집기 카드 목록·덱 목록 | 카드 인스턴스 | 적용 |
| 덱 편집기 큰 미리보기(hover) | `WCUtils.load_img()` 그림 | **영어** |
| 팀 선택 히어로/악당 미리보기, 덱 슬롯 히어로 그림 | 그림·잘린 초상 | **영어**(초상은 글자 없음) |
| 상세 덱 선택 팝업(`DeckPicker`), 히어로·악당 상세 | `ContentCatalog.card_texture()` | **영어** |
| 컬렉션 카드 목록·상세, 카드 확대(`CardZoom`) | `ContentCatalog.card_texture()` | **영어** |
| 스택 표시(`StackEventDisplay`), 가드 연출(`RuleFrames`) | 카드 텍스처 | **영어** |
| 카드 이동 효과(`CardMoveFx`) | 카드 텍스처 | **영어**(이동 중 잠깐) |
| 게임 결과(`GameOver`) | 악당 초상 | 글자 없음 |

**한국어가 안 나오는 이유:** 오버레이가 `CardFront`의 자식으로만 붙고, 위 화면들은 카드 인스턴스 없이 파일 그림을 바로 씁니다. 같은 카드가 덱 편집기 목록에서는 한국어, 큰 미리보기에서는 영어로 보입니다.

**공통 연결 지점 [제안]:** 거의 모든 경로가 `cfc.get_img_filename()` → `cfc.get_external_texture()`를 지납니다(예외: `WCUtils.load_img(cfc.get_img_filename(...))`를 직접 부르는 곳도 파일명은 같은 함수에서 얻음). 생성 이미지를 이 함수에서 고르면 위 표의 모든 화면이 함께 바뀝니다.

---

## 9. 카드 레이아웃 유형 [확인]

| 템플릿 | 쓰는 유형 | 특징 |
|---|---|---|
| event | event | 제목 띠, 유형 태그, 본문 상자 |
| ally | ally | event와 비슷, 체력 배지 피함, 부제목 변형(`title_with_subname`) |
| support | support | event 틀, 제목 오른쪽 그림자 |
| upgrade | upgrade | 세로 제목, 높은 유형 태그 |
| IDENTITY | hero, alter_ego | 이름 영어 유지, 특성 띠 |
| ENCOUNTER | villain, minion | 이름 영어, 유형 태그·본문 |
| TREACHERY | treachery, obligation | 아래로 갈수록 어두운 본문(거울 반복), 부스트 선 보존 |
| ATTACHMENT | attachment | 세로 유형 태그, 배지 피함 |
| MAIN_SCHEME | main_scheme | 돌려진 카드, `setup` 변형(1A 면) |
| SIDE_SCHEME | side_scheme | 돌려진 카드, 음모 아이콘 위·아래 분리 배치 |
| RESOURCE | resource | |

- **공통 템플릿 11개**(카드 유형 15종에 사용), 변형 2(주요 음모 setup, 부제목 제목), **카드별 예외 1개**(01176).
- **템플릿 없음:** environment, player_side_scheme, leader, evidence 3종(기본 136면).
- **기존 규칙으로 처리 가능한지**(검사기, core·cap·msm·trors·nebu 5개 팩 497면 [측정]):
  - 활성 151면: PASS 151, PARTIAL 0, FAIL 0. 본문 글자 크기 14: 127면, 13.5~12.5: 23면, 11: 1면.
  - 비활성 346면의 이미지 분석: 이상 없음 307면(89 %), 문제 39면.

| 문제 | 면 | 유형 |
|---|---|---|
| 템플릿 없음 | 5 | environment |
| 유형 태그 띠를 못 찾음 | 7 | side_scheme |
| 글자가 테두리·그림에 닿음 | 13 | attachment 8, event 4, 기타 |
| 글자 없는 줄이 없어 덮을 수 없음 | 8 | hero 2, alter_ego 2, treachery 2, minion 1, side_scheme 1 |
| 유형 태그 배경 없음·잘림 의심 | 6 | upgrade 3, main_scheme 1, resource 1, side_scheme 1 |

- 이미지 분석이 통과해도 한국어 문장이 영역에 들어가는지는 번역이 생긴 뒤에 판정됩니다(현재 SKIP 카드는 번역 없음).
- **영문 제거·배경 복원이 어려운 카드:** 본문 상자에 글자 없는 줄이 없는 카드(글자가 꽉 찬 카드), 그림이 본문 상자로 들어오는 카드(01126 총, 01166 주먹 등은 처리됨), 가로형 특수 유형.

---

## 10. 현재 시각적 문제 [확인: 스크린샷·검사기, 전수 검수 아님]

**잘 되는 예:** 01001b Peter Parker(일상 형태), 01010a Captain Marvel, 이벤트 "긴급 상황", "어벤저스 맨션"(`_ui_reference/before_ui_44/11_ingame/battle.png`). 배경 질감이 유지되고 한국어 본문이 카드 안에 들어가며, 확대해도 글자가 선명합니다(화면 해상도로 그림).

**문제 사례와 원인:**

| 문제 | 예 | 원인 |
|---|---|---|
| 같은 카드가 화면마다 다른 언어 | Black Cat: 덱 편집기 목록은 한국어, 큰 미리보기·컬렉션·`CardZoom`은 영어 | 오버레이가 카드 인스턴스에만 붙음(8절) |
| 작은 카드에서 본문이 안 읽힘 | 손패·멀리건 창의 작은 카드 | 원본 영어도 같은 크기. 기준 폰트를 화면 크기로 바꿔 그리지만 글자 자체가 작음 |
| 카드별 본문 글자 크기 차이 | 긴 본문 23면이 12.5~13.5, 1면 11 | 넘치면 줄이는 규칙 |
| 영어가 남는 부분 | 인물 이름, 부제목, 조우 카드 제목, 하단 성향 표시("BASIC"), 일러스트레이터·저작권 줄 | 정책(용어집 B) 또는 템플릿 영역 밖 |
| 특성 줄 영어 | 특성 하나라도 CSV에 없으면 특성 줄 전체 영어 | 특성 199종 중 34종만 번역 |
| 가짜 굵게·기울임 | 능력 이름 굵게, 특성 기울임 | 한국어 굵은·기울임 글꼴 없음 |
| 이동 중 영어 | 카드가 날아가는 짧은 순간 | `CardMoveFx`가 텍스처만 그림 |

영문 잔상·글자 잘림·일러스트 겹침은 활성 151면 검사기에서 발견되지 않았습니다(PARTIAL/FAIL 0). 사람 눈으로 전수 검수한 것은 아닙니다.

---

## 11. 한국어 용어 사용 현황 [확인]

공식 한국어판 용어 자료는 프로젝트에 없습니다. 용어집의 "확정"은 프로젝트 안의 결정이며 공식 번역이라는 뜻이 아닙니다(용어집 머리말).

| 영어 | 카드 번역 | UI | 비고 |
|---|---|---|---|
| Hero | 히어로 | 히어로 | 플레이버의 "영웅"은 일반어 |
| Villain | 악당 | 악당 / **빌런**(2) | 섞임 |
| Alter-Ego | 일상 | 일상 / **얼터 에고**(2) | 섞임 |
| Ally | 동료 | 동료 / **아군 카드**(1) | 아군 = friendly(정상) |
| Minion | 하수인 | 하수인 | |
| Threat / Scheme | 위협 / 음모 | 같음 | |
| Main / Side Scheme | 주요 음모 / 부가 음모 | 같음 / **플레이어 사이드 음모** | 섞임 |
| Thwart / Attack / Defense | 저지 / 공격 / 방어 | 같음 | |
| Recover / Heal | 회복 / 치유 | 같음 | 사용자 확정 구분 |
| Exhaust / Ready | 소진 / 준비 | 같음 | |
| Action | 행동 | 행동 | 검토 필요 |
| Interrupt / Response | 난입 / 반응 | 난입 / **끼어들기**(1) | 섞임 |
| Forced Interrupt / Response | 강제 난입 / 강제 반응 | — | |
| Encounter / Boost | 조우 / 부스트 | 같음 | 부스트 검토 필요 |
| Stunned / Confused | 기절 / 혼란 | 같음 | |
| Tough | 강인(키워드) / 강인함(상태 카드) | 같음 | 의도된 구분 |
| Guard / Crisis / Retaliate | 호위 / 위기 / 보복 | 없음 | 검토 필요 |
| Piercing | 없음 | 없음 | 미정 |
| Overkill | 압도 | 압도 | excess damage = 초과 피해 |
| Treachery / Attachment | 배신 / 부착물 | 같음 | (요청서의 "배반"은 쓰지 않음) |
| Upgrade / Support | 강화 / 지원 | 같음 | 검토 필요 |
| Obligation / Nemesis | 의무 / 숙적 | | |
| Surge / Quickstrike | 쇄도 / 속공 | | |

용어 통일은 이번 단계에서 하지 않았습니다. 섞인 5곳은 다음 단계의 결정 대상입니다.
