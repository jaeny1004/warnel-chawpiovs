# 한국어 카드 이미지 생성기 (UI 4-3-3, UI 4-3-4·4-3-4b 갱신)

영어 카드 이미지 위에 기존 한국어 오버레이(`KoreanCardOverlay`)를 그린 결과를 PNG로 미리 만들어 두고,
게임이 한국어 모드에서 그 이미지를 먼저 보여 주게 하는 개발용 도구입니다. 설계와 측정은
[CARD_IMAGE_GENERATION_PLAN.md](CARD_IMAGE_GENERATION_PLAN.md), 번역 기준은 [LOCALIZATION_GLOSSARY.md](LOCALIZATION_GLOSSARY.md).

- 게임 규칙과 무관합니다. 카드 ID, 카드 데이터, 스크립트, 저장 파일, 멀티플레이는 생성 이미지 경로를 모릅니다.
- 생성 이미지는 Git에 넣지 않습니다(`user://` 아래에만 만듦). 영어 원본 이미지는 읽기만 합니다.
- 현재 단계: **실제 화면 검증과 대량 생성 준비까지**(UI 4-3-4). 전체 카드 일괄 생성, 설정 메뉴 연결, 게임 중 자동 생성은 하지 않았습니다.
- UI 4-3-4 변경: 생성 가능 / 표시 승인 분리(§7), 재수록 카드의 번역 재사용(§8), 렌더러 2(텍스트 상자 덮개를 영어 글자 영역으로 좁히고 가장자리를 흐리게 — 01168 밝은 사각형 수정, §9).

## 1. 구성

| 파일 | 역할 |
|---|---|
| `src/wc/localization/LocalizedCardImages.gd` | 경로 규칙, 입력 해시 계산, manifest 읽기, 게임의 표시 경로 결정(`display_filename`). 생성기와 게임이 같은 해시 함수를 씀 |
| `src/wc/localization/CardImageGenerator.gd` | 카드 1장 생성: 오프스크린 Viewport에 영어 이미지 + 오버레이를 그려 PNG 저장, manifest 갱신, 검증 |
| `src/wc/debug/CardImageGenerate.tscn` / `.gd` | 명령줄 도구(아래 옵션) |
| `src/wc/CFControlExtended.gd` | `cfc.localized_images`, `cfc.get_display_img_filename(card_id)`, 언어 변경 시 `reset()` |
| `src/wc/WCUtils.gd`, `CardFront.gd`, `CardTemplate.gd` 외 화면 5곳 | 표시 경로 사용, 손상 시 영어 + 오버레이로 대체, 이중 오버레이 방지 |

오버레이·레이아웃 코드는 복사하지 않았습니다. 생성기는 `KoreanCardOverlay.gd`를 그대로 Viewport 안의 노드로 붙여 그리고,
그릴지 말지 판단(`should_apply`)과 검사(`KoreanCardChecker.check_card`)도 기존 함수를 그대로 씁니다.

## 2. 실행

생성기는 GPU로 그리므로 창이 필요합니다(`--no-window` 사용 불가). 저장소 루트에서:

```sh
C:/Godot/Godot_v3.5.3-stable_win64.exe --path . --resolution 800x600 \
  res://src/wc/debug/CardImageGenerate.tscn --card=01002,01004 --exit-when-done
```

### 옵션

| 옵션 | 뜻 |
|---|---|
| `--card=01002,01003` | 이 카드들 |
| `--pack=core,...` | 이 팩의 모든 카드 |
| `--type=ally,...` | 이 유형의 모든 카드 |
| `--failed` | 마지막 실행이 FAILED였던 카드(`status` 또는 `last_run`이 FAILED) |
| `--all` | 한국어 데이터가 있는 모든 카드(재수록 포함, 선택 옵션이 하나도 없을 때도 같음) — **실제 생성은 하지 않음, `--dry-run`으로만 확인** |
| `--changed` | (기본) 바뀐 카드만 생성: 이미지 없음, 영어 원본·번역·용어·레이아웃·렌더러·배율 변경, 이미지 파일 손상 |
| `--force` | 최신이어도 다시 생성 |
| `--dry-run` | 무엇을 할지만 출력, 아무것도 쓰지 않음(WOULD_GENERATE) |
| `--verify` | 생성하지 않고 검사: OK / STALE(바뀐 해시 이름) / MISSING / DAMAGED / SOURCE_CHANGED / NOT_GENERATED |
| `--out=<폴더>` | 출력 폴더. 기본 `user://Localized/ko/`(게임이 읽는 곳). 다른 폴더는 게임이 읽지 않음. **거부**(UI 4-3-4): `res://`, `user://Sets*`(영어 원본·카드 데이터), `user://Gfx`, `user://Lang` 안쪽 — 아무것도 쓰지 않고(로그 포함) 종료 코드 1 |
| `--scale=1\|2` | 1: 영어 원본과 같은 크기(기본, 기본 세트 300×419), 2: 두 배(600×838). 크기는 원본 이미지에서 계산 |
| `--timeout=<초>` | 제한 시간(기본 1800) |
| `--approve` | 생성하지 않고 **표시 승인**: 선택한 카드 중 GENERATED이고 `--verify`가 OK인 카드만 승인 목록에 기록(§7) |
| `--unapprove` | 생성하지 않고 선택한 카드의 승인을 승인 목록에서 지움(UI 4-3-4b). `ENABLED_CARDS` 카드는 `ENABLED_CARDS`에서 빠지지 않음(LEGACY로 표시). 단, `--migrate-legacy`로 남긴 해시 기록은 지움(UI 4-3-5a) |
| `--migrate-legacy` | `--approve`와 함께: `ENABLED_CARDS`(LEGACY) 카드도 검수 후 해시 승인을 기록(결과 MIGRATED). `ENABLED_CARDS`에 있는 동안은 그대로 LEGACY로 표시되고, 나중에 목록에서 빼면 기록된 입력에 대해서만 승인 상태 유지(UI 4-3-5a) |
| `--review` | 생성하지 않고 검수 상태 보고(UI 4-3-4b): LEGACY / APPROVED / REVIEW_NEEDED(+ 바뀐 입력) / READY_FOR_REVIEW / NOT_READY(+ 사유), 승인된 `input_hash`와 현재 `input_hash`. LEGACY 카드는 `without_legacy`(목록에서 뺐을 때의 상태: APPROVED / REVIEW_NEEDED / NOT_APPROVED)도 보고(UI 4-3-5a) |
| `--require-test-profile` | `user://wc_content_test_profile.txt` 표시 파일이 없으면 아무것도 생성·검사하지 않고 종료 코드 2(UI 4-3-5a). `KoreanCardCheck.tscn`도 같은 옵션을 받음. **한계:** 자동 로드(설정·진행도)가 장면보다 먼저 `settings.json`, `progress.json`을 쓰므로, 실제 보호는 실행 전에 `APPDATA`가 격리 프로필인지 확인하는 래퍼에서 해야 함 |
| `--approve-to=res\|user` | 승인 목록 위치(`--approve`, `--unapprove`). `res`(기본): 저장소 `Lang/card_review_ko.json`(커밋 대상), `user`: `user://Lang/card_review_ko.json`(이 PC에서만) |
| `--exit-when-done` | 끝나면 종료(오류·시간 초과 포함). Godot 자체의 `--quit`는 쓰지 않음 |

`--pack`과 `--type`을 함께 쓰면 **교집합**(그 팩의 그 유형)이고, 그 결과와 `--card`, `--failed`는 합집합입니다(UI 4-3-4 확인). 게임 언어는 이 실행에서만 한국어로 바꾸며 저장하지 않습니다.
종료 코드: FAILED가 하나라도 있으면 1, 아니면 0.

### 결과 상태

| 상태 | 뜻 | manifest |
|---|---|---|
| GENERATED | 새로 만들어 저장함. 표시 승인 전이면 사유 `for review: not approved for display` | 기록(`display_approved`, `korean_source` 포함) |
| UP_TO_DATE | 입력 해시·파일이 그대로라 건너뜀 | 그대로 |
| SKIPPED | 만들지 않음. 사유 필수: `no Korean data`(번역 없음), `can't be drawn in Korean: …`(템플릿 없는 유형 등), `overlay verdict PARTIAL: …`(검사기 PASS 아님), 영어 원본 없음 | 번역 없는 카드는 기록하지 않음. 나머지는 SKIPPED로 기록하고 **예전 이미지 파일은 지움**(게임은 영어 + 오버레이) |
| FAILED | 그리기·저장 오류. 사유 필수 | **예전 이미지와 항목을 그대로 둠**, `last_run`/`last_failure`만 기록. 다음 실행에서 다시 시도 |
| WOULD_GENERATE | `--dry-run`에서 생성할 카드 | 쓰지 않음 |

번역이 없는 카드, 검사기 PASS가 아닌 카드는 GENERATED로 세지 않습니다. 오버레이가 지금 화면에서 한국어로 바꾸지 않는 카드는 이미지도 만들지 않습니다.

### 로그
각 실행마다 `<출력 폴더>/logs/generate_<UTC 시각>.log`(사람용)와 `.json`(카드별 상태·사유·시간)을 남깁니다.

## 3. 저장 위치

```
user://Localized/ko/
  manifest.json
  cards/<pack>/<code>.png      예: cards/core/01001a.png, cards/core/01001b.png
  logs/generate_*.log|json
```

- 이름은 영어 원본과 같은 `<pack>/<code>`입니다. 앞·뒷면(01001a/b), 연결 카드, 재판 카드는 코드가 모두 달라 충돌하지 않습니다.
- `user://Sets/images`(영어 원본), `Sets/images_ko`, 사용자 그림(`user://Gfx`)에는 쓰지 않습니다.
- 지우면 게임은 영어 + 오버레이로 돌아갑니다(폴더 전체 삭제가 초기화).

## 4. manifest

`manifest.json` = `{format: 1, locale, renderer_version, updated_at, cards: {<card id>: 항목}}`.

| 필드 | 뜻 |
|---|---|
| `card_id`, `face`(a/b 등), `linked_to`, `duplicate_of`, `pack`, `type`, `locale`, `scale` | 카드 식별 |
| `source`, `source_size`, `source_mtime`, `source_md5` | 만든 근거가 된 영어 원본 |
| `hashes.translation` | 그 카드의 한국어 항목(`card_data_ko.json` + `user://Lang` 덮어쓰기) |
| `hashes.card_data` | 오버레이가 읽는 영어 카드 데이터 필드 |
| `hashes.terms` | 오버레이가 실제로 그리는 번역 결과(유형 이름, 특성, 변환된 본문). CSV 용어 하나를 바꾸면 **그 용어를 쓰는 카드만** 바뀜 |
| `hashes.layout` | 그 카드의 템플릿(변형, `CARD_OVERRIDES` 포함) + 영어 유지 부분 |
| `hashes.assets` | 렌더러 버전, 폰트, 아이콘 파일 md5 |
| `input_hash` | 위 다섯 개의 md5. 게임과 생성기가 같은 함수로 계산 |
| `renderer_version` | 렌더러 버전(`LocalizedCardImages.RENDERER_VERSION`). 오버레이·레이아웃·생성기의 그리는 방식을 바꾸면 올림 → 전부 다시 생성 대상 |
| `output`, `output_size`, `output_md5`, `output_width`, `output_height` | 결과 파일 |
| `status`, `reason`, `verdict`, `kept_english` | 결과, 사유, 검사기 판정, 정책상 영어로 남긴 부분 |
| `last_run`, `last_failure`, `last_failure_at`, `generated_at` | 실행 기록 |

저장: 이미지와 manifest 모두 임시 파일(`*.tmp.png`, `manifest.json.tmp`)에 쓰고, 다시 읽어 확인한 뒤 교체합니다.
도중에 강제 종료해도 manifest는 읽을 수 있는 상태로 남습니다(20장마다, 그리고 끝날 때 저장).

## 5. 게임에서 쓰는 방식

우선순위(한국어 모드):
1. manifest가 GENERATED이고, 영어 원본의 경로·크기·수정 시각, 결과 파일 크기, 현재 `input_hash`가 모두 같으면 **생성 이미지**
2. 아니면 **영어 원본 + 실시간 오버레이**(기존 방식)
3. 번역·템플릿이 없으면 영어 원본
4. 영어 원본도 없으면 기존 누락 처리

- `cfc.get_img_filename()`은 그대로 영어 원본 경로입니다(다운로드, 이미지 경로 갱신, 검사기, 텍스처 캐시 무효화에서 씀).
  화면 표시만 `cfc.get_display_img_filename()`을 씁니다.
- 생성 이미지에는 오버레이를 붙이지 않습니다(`CardFront._refresh_korean_overlay`, 그리고 오버레이 자체도 `Sets/images/`가 아닌 경로는 거부).
- 생성 이미지가 읽히지 않으면(손상) 그 카드는 영어 + 오버레이로 바꾸고, 언어를 바꿀 때까지 다시 시도하지 않습니다.
- 확인은 카드마다 한 번만 하고 `reset()`(언어 변경) 때까지 기억합니다. 표시할 때마다 파일 해시, manifest 읽기, JSON 파싱을 하지 않습니다.
- en / fr / es에서는 항상 영어 원본 경로입니다.
- 게임 중에 이미지를 만들지 않습니다.
- 사용자가 영어 원본 이미지를 바꾸면 크기·시각이 달라져 생성 이미지를 쓰지 않습니다(사용자 이미지 우선).

생성 이미지를 쓰는 화면: 카드 인스턴스(전투, 덱 편집기 목록, 확대 복제본 `ViewportCardFocus`), 카드 이동 효과·스택·알림(`get_art_filename`),
`ContentCatalog.card_texture`(컬렉션, CardZoom, 덱 선택), 덱 편집기 큰 미리보기, `WCUtils.show_preview`, 팀 선택 미리보기 2곳, 히어로 덱 선택, `SimpleCardDisplay`.
초상화(`get_sub_texture`)는 영어 원본을 그대로 씁니다.

## 6. 주의

- 전체 생성(`--all`, `--pack=core`)은 이번 단계에서 하지 않습니다. 기본 세트 dry-run 결과: 생성 대상 151장(이 중 일부는 샘플로 이미 생성), 제외 59장.
- 시험은 격리 프로필(`APPDATA`를 임시 폴더로 지정)에서 했습니다. 실제 사용자 프로필에는 아무것도 만들지 않았습니다.
- 생성 중 다른 Godot 창(에디터 등)이 떠 있어도 됩니다(별도 프로세스). 생성기 자체의 메모리 사용량은 측정하지 않았습니다.
- 2×는 글자가 선명하지만 그림은 300×419 원본을 늘린 것이며, 텍스처 메모리가 약 4배입니다. 기본값은 1×입니다.

## 7. 생성 가능 / 표시 승인 (UI 4-3-4, 4-3-4b에서 입력 해시 연동)

`ENABLED_CARDS`에 ID를 손으로 더하지 않아도 되도록 두 단계로 나눴습니다.

| 단계 | 판단 | 코드 |
|---|---|---|
| 생성 가능 | 카드 데이터 있음, 한국어 데이터 있음(재수록은 원본 것), 지원하는 템플릿, 영어 원본 이미지 있음, 검사기 PASS | `KoreanCardLayout.generation_check()`, 생성기 `_process_card` |
| 표시 승인 | `ENABLED_CARDS`(기존 151장: **LEGACY**) **또는** `Lang/card_review_ko.json`의 승인 중 **입력이 승인 당시와 같은 것**(APPROVED) | `KoreanCardLayout.is_display_approved()`, `LocalizedCardImages.approval_state()` |

- 자동 검사 PASS는 사람 검수가 아닙니다. 승인은 사람이 생성 이미지를 본 뒤 `--approve`로만 기록합니다.
- 게임은 **표시 승인된 카드만** 한국어로 보여 줍니다(실시간 오버레이와 생성 이미지 모두). 승인 전 카드는 생성기가 검토용으로 만들어 두어도 화면에는 영어 원본입니다.
- **승인 기록(UI 4-3-4b):** `{input_hash, hashes{translation, card_data, terms, layout, assets}, source_md5, scale, renderer_version, at, image}`.
  생성 결과가 GENERATED이고 `--verify`가 OK인 카드만 들어갑니다.
- **승인 유지/재검수:**

  | 바뀐 것 | 결과 |
  |---|---|
  | 아무것도(같은 입력으로 다시 생성) | 승인 유지 |
  | 그 카드의 번역, 카드가 쓰는 용어(특성·유형 번역), 레이아웃 템플릿, 렌더러 버전·글꼴·아이콘, 영어 원본 이미지, 출력 배율 | **REVIEW_NEEDED**: 생성 이미지도 실시간 오버레이도 쓰지 않고 영어 원본 표시. `--review`가 바뀐 항목을 알려 줌 |
  | 다른 카드의 번역, 이 카드가 쓰지 않는 용어, UI 문구 | 영향 없음(승인 유지) — 해시가 카드별 입력만 담기 때문 |

  승인 당시 입력의 각 부분 해시가 없는 예전(UI 4-3-4) 형식 승인은 "input (parts not recorded)"로 재검수 대상입니다.
- **ENABLED_CARDS(151장)와의 차이:** 이 카드들은 입력 해시와 관계없이 승인된 것으로 봅니다(LEGACY, 기존 동작 그대로). 단 생성 이미지는
  최신(입력 해시 일치)일 때만 쓰고, 오래되었거나 손상·누락이면 실시간 오버레이로 대체합니다. `ENABLED_CARDS`에는 더 이상 ID를 추가하지 않습니다
  (추가하면 입력 확인을 건너뛰게 됨). 새 카드는 승인 목록으로만 승인합니다. 대량 한글화 후 151장도 승인 목록으로 옮길지는 이후 결정 사항입니다.
- 비용: 카드당 한 번 입력 해시와 영어 원본 md5를 계산하고 캐시합니다(Engine 메타 `korean_approval_states`, 언어 변경·승인 목록 재로드 시 비움).
  이미지 분석은 하지 않습니다. 승인 목록에 없는 카드와 `ENABLED_CARDS`는 이 계산을 하지 않습니다.
- `user://Lang/card_review_ko.json`이 있으면 저장소 파일 대신 그것을 씁니다(키 전체 교체). 시험은 이 방식으로 격리 프로필에서만 했습니다.
- 저장소의 `Lang/card_review_ko.json`: UI 4-3-5(2026-12-09)에서 기본 세트 210면 승인(신규 59 + LEGACY 이전 151). `ENABLED_CARDS`는 비웠습니다
  (`const ENABLED_CARDS := []`, 이전 목록은 `_ui_reference/backups/ui_435_apply/repo/KoreanCardLayout.gd`). 적용 기록은 `docs/localization/APPLY_TO_REAL_PROFILE_ko.md`.

### 7-1. 승인 형식 2: 출력 이미지에 묶인 승인 (UI 4-3-5d)

- **입력 해시에 렌더러 코드 포함:** `hashes.code` = `KoreanCardOverlay.gd` 전체 + `KoreanCardLayout.gd`의 함수부(템플릿은 카드별 `layout`) + `CardImageGenerator.gd`의 `#<render-code>`~`#</render-code>` 구간의 md5. 렌더러 코드를 고치면 `RENDERER_VERSION`을 손으로 올리지 않아도 모든 생성 이미지가 STALE이 되어 다시 생성·비교됩니다.
- **승인 기록 형식 2:** 형식 1 필드 + `output_md5`, `output_size`(검수한 이미지 자체). 파일 `format: 2`.
- **표시 규칙(게임):**

  | 상황 | 결과 |
  |---|---|
  | 의미 입력(translation·card_data·terms)·영어 원본·배율이 승인과 같고, manifest와 실제 파일 md5가 승인 `output_md5`와 같음 | 승인 이미지 표시 |
  | 의미 입력이 바뀜(출력이 같아도) | REVIEW_NEEDED, 영어 원본 |
  | 렌더 입력(layout·assets·code)만 바뀜 | 승인 이미지 계속 표시, **실시간 오버레이는 끔**(`KoreanCardOverlay.is_live_enabled_for`) |
  | 파일 손상(같은 크기 포함)·삭제·교체, manifest md5/영어 md5 불일치, 승인 md5 불일치 | 영어 원본 |
  | 승인 없음 / 보류 | 영어 원본 |

  파일 md5는 카드별로 처음 표시될 때 한 번만 계산하고 캐시합니다(약 3ms/장, 이후 0). 프레임마다 계산하지 않습니다.
  형식 1 승인(출력 md5 없음)은 예전 규칙(전체 입력 해시 일치)을 그대로 따릅니다.
- **생성기와 승인 이미지:** 형식 2 승인이 있는 카드를 다시 생성하면
  - 새 렌더가 승인 이미지와 **같음** → `UNCHANGED_OUTPUT`(파일 무변경, manifest 입력만 갱신). `--review`는 `APPROVED_SAME_OUTPUT`. `--carry-approvals`로 승인 기록의 렌더 입력을 갱신(의미가 같고 출력이 같을 때만).
  - **다름** → `CANDIDATE`: `candidates/<팩>/<코드>.png` + manifest 항목의 `candidate`. 승인 이미지·항목은 그대로(게임은 계속 승인 이미지). `--review`는 `CHANGED_NEEDS_REVIEW`. 검수 후 `--approve`가 후보를 승격.
  - 새 렌더가 **거부**(검사 FAIL/PARTIAL) → 승인 이미지 유지(`candidate_refused` 기록).
- **`--review` 상태:** LEGACY / APPROVED / APPROVED_RENDER_OUTDATED / APPROVED_SAME_OUTPUT / CHANGED_NEEDS_REVIEW / REVIEW_NEEDED / IMAGE_INVALID / READY_FOR_REVIEW / HELD / NOT_READY, 그리고 `display`(KOREAN_IMAGE / LIVE_OVERLAY / ENGLISH). `--review-report=<csv>`로 전체 표 저장.
- **보류 목록** `Lang/card_review_hold_ko.json` (`{"format":1,"held":{id: 사유}}`): `--approve`가 거부. 명시적으로 `--allow-held`일 때만 승인.
- **이전(한 번):** `--migrate-approvals`는 승인 `input_hash`가 manifest 항목과 같고(그 입력으로 만든 이미지), 영어 md5·배율이 같고, 파일 md5가 manifest와 같을 때만 `output_md5`를 추가합니다. UI 4-3-5d에서 2,512건 이전(실제 프로필 manifest·파일과 교차 확인).
- GPU·드라이버가 다르면 같은 입력에서도 출력 md5가 달라질 수 있습니다. 그 경우 후보로 저장되고 재검수가 필요합니다(그동안 승인 이미지 표시).

## 8. 재수록(reprint) 카드

- 재수록 카드(`duplicate_of_code`가 있는 카드)는 자기 한국어 항목이 없으면 **원본의 번역을 씁니다**. 단 영어 `shortname, subname, type_code, text, flavor, traits`가 원본과 모두 같을 때만(`KoreanCardOverlay.REPRINT_FIELDS`). 하나라도 다르면 번역 없음으로 처리합니다.
- **인쇄 차이(UI 4-3-4b):** 데이터는 같지만 인쇄가 다른 경우는 `Lang/card_print_differences.json`에 기록합니다. `differs`에 필드가 있으면 원본 번역을 쓰지 않습니다.
  현재 기록: 그림이 다른 재수록 16장(45018 1장은 플레이버가 다름: Wolverine, 나머지 15장 자원 카드는 문구 동일). 45018은 자기 한국어 항목(인쇄된 플레이버 번역 포함)이 생길 때까지 생성·승인 보류.
- 이미지는 **재수록 카드마다 따로** 만듭니다(`cards/<재수록 팩>/<재수록 코드>.png`). 원본 이미지가 다르면(새 판형·다른 그림) 결과도 다르며, 그 판형을 템플릿이 못 맞추면 PARTIAL로 거부됩니다.
  현재 PARTIAL(개별 검수): 제목 띠 질감 32022, 45019, 45047(+본문 테두리), 48019 / 유형 태그 망점 50025, 50026, 56020, 56021, 60059, 32023.
- 재수록의 `translation` 해시에는 원본 ID와 원본 항목이 들어가 있어, **원본 번역을 고치면 원본과 재수록이 함께 STALE**이 됩니다.
- 카드 ID, 규칙 데이터는 그대로입니다. 바뀌는 것은 표시 이미지와 한국어 UI 이름뿐입니다.
- **UI 이름(UI 4-3-4b 해결):** 한국어에서 자기 항목이 없는 재수록은 영어 이름·부제·유형이 원본과 같으면 원본의 한국어 이름을 씁니다
  (`WCUtils.get_translated_property()` → `KoreanCardOverlay.korean_name_source_id()`). 덱 편집기·검색·덱 선택·컬렉션·상세가 모두 이 함수를 씁니다. 영어·프랑스어·스페인어는 바뀌지 않습니다.

## 9. 렌더러 버전 기록

| 버전 | 변경 |
|---|---|
| 1 | UI 4-3-3 최초 |
| 3 | UI 4-3-4b: 배경 행을 글자에서 떼어 고르고(희미한 흔적이 있는 행 피함, keep_out은 행을 자르기만), 행마다 밝기를 맞춤(±0.12), 특성 줄의 가짜 굵기를 줄임(0.6), 덮개를 희미한 글자 가장자리까지 넓힘. 새 템플릿: 환경, 플레이어 부가 음모, 리더, 증거(수단·동기·기회). trors 부착물 판형 변형("cracked") |
| 2 | 텍스트 상자 덮개를 영어 글자 영역 ± 3단위로 좁히고 가장자리 4단위를 흐리게(`KoreanCardOverlay._tighten_covers`). 01168 등에서 테두리 무늬가 밝은 사각형으로 복사되던 문제 수정. 버전이 올라 기존 이미지는 모두 STALE [assets] |
| 4 | UI 4-3-5b: 텍스트 상자 덮개를 상자 종이 위에만 그림(`KoreanCardLayout._paper_spans`, `KoreanCardOverlay._paper_columns`). 아래 참고 |

## LEGACY(`ENABLED_CARDS`) 승인 이전 절차 (UI 4-3-5a)

`ENABLED_CARDS`의 카드는 입력 해시 없이 승인된 상태라, 번역·레이아웃이 바뀌어도 다시 검수하라는 신호가 없습니다.
목록을 없애기 전에 각 카드에 해시 승인을 남기는 절차입니다. **사용자 검수 후에만** 진행합니다.

1. `--card=<목록> --review`: LEGACY 카드의 `without_legacy`가 `NOT_APPROVED (no hashes recorded ...)`인지 확인
2. 생성 이미지를 육안 검수(`_ui_reference/localization/<팩>/`)
3. `--card=<검수한 카드> --approve --migrate-legacy` (저장소 기록은 `--approve-to=res`, 기본값) → MIGRATED
4. `--review`: `without_legacy: APPROVED` 확인
5. 그 카드들을 `KoreanCardLayout.ENABLED_CARDS`에서 제거 → `--review`에서 APPROVED

격리 프로필(`--approve-to=user`)에서 확인한 동작 (2026-12-09):
- 같은 입력으로 다시 생성(`--force`)해도 APPROVED / without_legacy APPROVED 유지
- 번역을 바꾸면 승인 카드는 REVIEW_NEEDED [translation, terms], LEGACY 카드는 without_legacy REVIEW_NEEDED [translation, terms]
- 번역을 되돌리면 다시 APPROVED
- 게임 표시: LEGACY·APPROVED는 한국어 이미지, 승인 없는 카드는 영어 원본
- `--unapprove`로 이전 기록 삭제 → without_legacy NOT_APPROVED

## 카드별 예외와 데이터 표시 (UI 4-3-5a 후속)

`KoreanCardLayout.CARD_OVERRIDES`의 `text_box`는 템플릿의 `text_box`를 **통째로 바꿉니다**(템플릿 값을 복사한 뒤 한 항목을 더함).
이번에 추가한 항목(지정한 카드에만 적용, 기본값은 이전 동작과 같음 — 다른 팩 조우 카드 2188면 회귀 검사에서 판정·측정 변화 0):

| 항목 | 뜻 | 사용 카드 |
|---|---|---|
| `faint_reach` | 글자 옆 연한 표시(마침표, 괄호)를 같은 줄로 보는 거리(기본 `FAINT_REACH` 6) | 01043a (")" 9칸 떨어짐) |
| `cover_extra_bottom_rows` | 마지막 줄 아래로 더 가리는 행 수 | 01039 (p의 꼬리), 01043a (내림 글자 끝) |
| `source_rows` | 덮개로 반복할 배경 행(카드 좌표)을 직접 지정 | 01046 (자동 선택 행에 윗줄 꼬리가 섞여 세로 점선) |

한국어 데이터·표시 관련:
- `card_data_ko.json`의 `"card_flavor_omitted": "<사유>"`: 카드 이미지에서만 플레이버를 그리지 않음(영어 플레이버는 가림). `flavor`는 다른 화면용으로 남김.
- 본문의 줄바꿈 없는 공백(U+00A0): 그 자리에서 줄을 바꾸지 않고 보통 공백으로 그림(`KoreanCardOverlay._parse_runs`).
  **주의:** 렌더러 버전(`RENDERER_VERSION`)은 올리지 않았으므로, 이 처리 전에 만든 이미지는 자동으로 다시 만들어지지 않습니다.
  U+00A0을 쓰는 카드는 01043a~d뿐이며 격리 프로필에서는 `--force`로 다시 만들었습니다. 실제 프로필에는 이 이미지가 아직 없으므로 처음 생성 시 반영됩니다.
- `Lang/card_print_differences.json`의 `printed_text_of`: 카드 이미지가 다른 카드의 인쇄본일 때(01144 → 01144a) 부스트·구분선 검사를 그 카드의 영어 본문과 비교.

## 덮개가 틀을 덮지 않게 (UI 4-3-5b)

증상: 크게 보는 화면(전투 오른쪽 확대, 카드 확대)에서 본문 상자 가장자리가 계단·줄무늬·흰 사각형으로 깨져 보임. 카드 크기(손패)에서는 거의 안 보임. 생성 이미지와 실시간 오버레이 모두 같은 원인.

원인: 덮개(영어 글자를 가리는 배경 행 반복)가 템플릿 상자 범위까지 그려져, 기울거나 둥근 틀·상단 테두리·아이콘 옆 모서리 위에도 배경 행이 복사됨(01006, 01164, 01177 등). 의무 카드는 배신 템플릿을 써서 상자 위 테두리부터 글자를 배치하고 그 테두리를 덮음.

수정:
- 행마다 "종이" 구간을 구함: 상자 양쪽 끝에서 안쪽으로, 상자 배경색(덮개 원본 행의 평균 색 × 행 밝기)과 채널마다 0.25 이내인 픽셀이 3개 이어지는 곳. 7행 중앙값으로 매끄럽게.
- 영어 글자는 항상 가림: 덮개 묶음 안의 종이가 아닌 회색 픽셀(글자와 가장자리)과, 묶음 옆 7단위 안의 글자만큼 어두운 픽셀은 구간에 넣고 ±2 여유. 덮개 묶음도 그 글자까지 넓힘(ink_columns 왼쪽에서 시작하는 글자: 01006, 01026, 01050 아이콘).
- 덮개는 그리는 행과 원본 행이 모두 종이인 칸에만 그림. 그리는 행은 종이(또는 가릴 글자)인데 원본 행이 틀인 칸은 원본 행의 마지막 종이 칸을 늘려 채움.
- 밝은 글자(어두운 상자) 템플릿은 적용 안 함. 카드별로 끄려면 `no_paper_spans`.
- 의무 카드 템플릿 `OBLIGATION_TEMPLATE` 추가(상자 x 19~276, y 248~391).

검증: 덮개가 바꾼 원본 틀 색 픽셀 8161 → 2826(77장 → 63장, 남은 것은 대부분 영어 글자가 틀에 붙은 곳), 이전 이미지가 가리던 글자색 픽셀이 다시 드러난 곳은 의무 카드(바뀐 상자 위치)와 01157 왼쪽 틀선뿐. 검사기 기본 세트 PASS 210, 다른 팩 2398면 중 바뀐 것은 의무 카드 72면(PARTIAL→PASS 17, PASS→PARTIAL 1: 50059 "가릴 배경 행 없음", 영어 유지).

주의: 레이아웃 코드만 바뀌면 입력 해시가 바뀌지 않음(템플릿 데이터만 해시). 렌더러 버전을 4로 올렸으므로 기존 이미지는 모두 다시 생성 대상.

### 7-2. 육안 검수 표시와 잔존 검사 (UI 4-3-5d)
- `visual_review`: 분석으로 영어 잔존을 배제할 수 없는 면. manifest 항목과 `KoreanCardCheck` CSV의 `visual_review` 열에 이유가 기록되며, PASS라도 "정상"으로 취급하지 않는다. 현재: 부가 음모 사선 테두리 잉크(덮개를 테두리까지 확장한 경우 포함), 모든 주요 음모 생성면.
- 주요 음모 `outside_text_check`: 마지막 검사 열 뒤에 이어지는 영어 줄, 영역 아래 글자 줄이 있으면 생성하지 않는다(승인 이미지는 유지).
- 부가 음모 유형 띠 `adaptive_rows`: 고정 위치가 맞지 않을 때만 띠·글자 행을 측정. "SIDE SCHEME" 전체를 덮지 못하면 거부.
