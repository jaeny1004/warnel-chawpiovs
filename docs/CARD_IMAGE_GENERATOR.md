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
| `--unapprove` | 생성하지 않고 선택한 카드의 승인을 승인 목록에서 지움(UI 4-3-4b). `ENABLED_CARDS` 카드는 지울 수 없음(LEGACY로 표시) |
| `--review` | 생성하지 않고 검수 상태 보고(UI 4-3-4b): LEGACY / APPROVED / REVIEW_NEEDED(+ 바뀐 입력) / READY_FOR_REVIEW / NOT_READY(+ 사유), 승인된 `input_hash`와 현재 `input_hash` |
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
- 저장소의 `Lang/card_review_ko.json`은 비어 있습니다(`{"format": 1, "approved": {}}`). 이번 단계에서도 승인한 카드는 없습니다.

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

