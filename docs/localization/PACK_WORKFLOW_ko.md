# 팩별 한국어 카드 작업 절차

UI 4-3-5a(기본 세트)에서 실제로 쓴 절차입니다. 다른 팩도 같은 순서로 진행합니다.
진행 상태는 `docs/localization/pack_status_ko.json`에 팩 단위로 기록합니다.

## 상태 단계 (`pack_status_ko.json`의 `stage`)

| 단계 | 뜻 |
|---|---|
| `not_started` | 번역 없음 |
| `translating` | 초안 작성 중 |
| `translated` | 전체 면 번역이 `Lang/card_data_ko.json`에 들어가고 검토 완료 |
| `generated` | 이미지 생성 완료, 자동 검사 결과 기록 |
| `generated_reviewed_not_approved` | 사용자 검수 자료 작성 완료, 승인 전 |
| `approved_partial` | 사용자가 검수하고 일부 면만 `--approve` 완료(보류·생성 제외 면은 `approval`에 기록) |
| `approved` | 사용자가 검수하고 `--approve` 완료 |

## 1. 준비
- 우선순위: `glossary_ko.md` 0절(사용자 확정) → 각 절 → `translation.ko.csv`
- 팩의 카드 ID·면 목록 확정: 카드 데이터(`Sets/`)의 `pack_code`, 양면 카드(a/b/c), 재수록(`duplicate_of`)은 따로
- 이미 번역된 면 / 없는 면 개수 확인

## 2. 번역 (초안과 검토를 나눔)
- 초안: 영어 데이터 + **인쇄된 카드 이미지**를 같이 봄. 다르면 인쇄 기준으로 번역하고 차이를 용어집에 기록(데이터는 고치지 않음)
- 검토: 확정 용어(악당, 일상, 경호, 반응, 난입, 강제 반응, 강제 난입, 강화, 동료, 부가 음모, 수호, 압도, 초과 피해), 고유명사 영어 유지, 0-5절(팀·조직 이름 영어)
- 새 특성·유형은 `translation.ko.csv`에 추가하고 `missing_traits_ko.csv`에 상태 기록
- CSV를 바꿨으면 Godot 3.5.3로 `translation.ko.ko.translation`을 다시 만들고 CSV와 메시지가 모두 같은지 확인. 다른 언어 파일은 건드리지 않음

### 플레이버 생략 (glossary 0-8절 3번, 사용자 확정)
- 플레이버가 규칙 본문 글자를 줄이거나, 잘림·겹침, 넓은 덮개, 일러스트 손상을 일으키면 승인 없이 생략 가능
- 우선순위: 규칙 정확성 > 가독성 > 원본 디자인 > 플레이버
- `card_data_ko.json`에 `"card_flavor_omitted": "<사유>"` (flavor는 남김), `pack_status_ko.json`의 `flavor_omitted`와 용어집에 ID·사유 기록
- 규칙 문장(구성, 게임 준비, 공개 시 등)은 생략 대상이 아님

## 3. 격리 프로필
- 모든 Godot 실행은 `APPDATA`를 격리 프로필로 바꾸고, 그 안에 `wc_content_test_profile.txt`가 있는지 **실행 전에** 확인
- 생성·검사 장면에는 `--require-test-profile` 추가(표시 파일이 없으면 종료 코드 2)
- 실행 전후로 실제 프로필 폴더 목록을 비교. Godot는 한 번에 하나씩

## 4. 자동 검사와 생성
1. `KoreanCardCheck.tscn --korean-check-sets=<팩> --korean-check-only --require-test-profile` → PASS / PARTIAL / FAIL
   - `--korean-check-only`(UI 4-3-5c): 그 팩의 면만 검사(재수록 면은 원본의 한국어 데이터로 검사). 없으면 한국어 데이터가 있는 **모든** 카드도 함께 검사(기존 동작).
     특정 카드만: `--korean-check-sets=_none_ --korean-check-cards=<ID,...> --korean-check-only` (`--korean-check-sets`를 생략하면 기본 세트(core) 전체가 함께 검사됨 — Batch 2에서 확인). 판정은 전체 검사와 같음(Batch 1 858면 비교, 차이 0).
     시간: 35면 팩 약 6초, 207면 팩 약 41초 (필터 없이 약 160~175초)
   - 전체 검사(`--korean-check-sets=core,<모든 팩>`, 필터 없음)는 **Batch 끝에 한 번**, 그리고 템플릿·렌더러 공통 수정 뒤에 회귀 검사로 실행
2. PARTIAL·FAIL 원인을 보고 템플릿 공통 수정 우선. 카드 한 장만의 문제면 `CARD_OVERRIDES`
3. 템플릿을 바꾸면 **다른 팩 전체로 회귀 검사**(영어 본문을 한국어 데이터 대신 넣어 검사 전후 판정 비교)
4. `CardImageGenerate.tscn --card=<명시 목록> --scale=1 --require-test-profile` → GENERATED / UP_TO_DATE / SKIPPED / FAILED
5. `--verify` → 모두 OK인지

## 5. 육안 검수 (자동 PASS와 따로 기록)
- 자동 검사는 감지한 본문 영역만 봄. **영역 밖에 남은 영어, 연한 잔상(괄호·마침표·글자 꼬리), 덮개 무늬는 못 찾음**(기본 세트 주요 음모 6면, 01039, 01043a, 01046에서 실제로 발생)
- 의심 카드는 영어 원본 | 이전 | 수정을 3~5배로 확대해서 확인
- 모든 이미지를 시트로 보고, 의심되는 곳은 영어 원본과 나란히 확대
- 결과: `_ui_reference/localization/<팩>/review_status.csv`의 `visual_review` 열 (이상 없음 / 결함 / 판단 필요)

## 6. 검수 자료 (`_ui_reference/localization/<팩>/`)
- 전체 접촉 시트, 유형별 시트, 수정 번역 비교(영어|한국어), 신규 번역 비교, 문제 카드 확대, 상태 목록, `INDEX.md`
- 카드 ID를 이미지마다 표시. 가로형 음모 카드는 읽기용으로 회전

## 7. 승인 (사용자 검수 후에만)
- 신규 면: `--approve`
- `ENABLED_CARDS`(LEGACY) 면: `--approve --migrate-legacy` 후 목록 정리 여부 결정 (`CARD_IMAGE_GENERATOR.md` 마지막 절)
- 자동 일괄 승인 금지

## 7-1. 실제 프로필 적용
`docs/localization/APPLY_TO_REAL_PROFILE_ko.md` (백업 → 생성 또는 복사 → `--verify` → 승인 → LEGACY 이전 → 확인 → 복구 방법)

## 8. 기록
- `pack_status_ko.json` 갱신, 용어집에 새 용어·인쇄 차이·미해결 카드 기록
