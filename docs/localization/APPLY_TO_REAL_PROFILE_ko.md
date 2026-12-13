# 한국어 카드 이미지 실제 프로필 적용 절차 (기본 세트 기준)

UI 4-3-5a 후속(2026-12-09)에서 작성한 절차입니다. **UI 4-3-5(2026-12-09)에서 기본 세트 210면을 실제 프로필에 적용했습니다** (아래 "적용 기록").
실제 프로필 = `%APPDATA%\Godot\app_userdata\WC\` (게임이 쓰는 `user://`).
격리 프로필 = 작업용 `APPDATA`를 바꾼 프로필(`wc_content_test_profile.txt` 표시 파일이 있는 곳).

## 게임이 한국어 생성 이미지를 쓰는 조건

`LocalizedCardImages.display_filename()` 기준. 세 가지가 모두 맞아야 생성 이미지가 보입니다.
1. 표시 승인: `KoreanCardLayout.ENABLED_CARDS`(LEGACY) 또는 승인 목록
   (`res://Lang/card_review_ko.json`, 이 PC에서만 쓰려면 `user://Lang/card_review_ko.json`)의 기록이 현재 입력 해시와 같음
2. `user://Localized/ko/cards/<팩>/<ID>.png`와 `manifest.json`이 있고 현재 입력(번역, 용어, 레이아웃, 렌더러, 영어 원본 이미지, 배율)과 같음
3. 게임 언어가 한국어

하나라도 맞지 않으면 영어 원본 이미지가 쓰이고, 승인된 카드는 실시간 오버레이가 그 위에 그려집니다. 승인되지 않은 카드는 영어 그대로입니다.

## 0. 적용 전 준비

1. Godot 에디터와 게임을 닫습니다(실제 프로필에 쓰는 프로세스가 없어야 함).
2. 실제 프로필 백업: `%APPDATA%\Godot\app_userdata\WC\Localized\` 폴더 전체와 `Lang\` 폴더(있다면)를 복사해 둡니다.
3. 저장소 상태 확인: `Lang/card_data_ko.json`, `Lang/translation.ko.*`, `src/wc/KoreanCardLayout.gd`, `Lang/card_print_differences.json`이
   검수한 버전과 같은지(`git diff`). 입력 해시는 이 파일들로 계산됩니다.

## 1. 이미지 설치 — 두 방법 중 하나

**A. 실제 프로필에서 다시 생성 (권장).** 실제 프로필의 영어 원본 이미지로 해시가 계산되므로 가장 안전합니다.
```
Godot_v3.5.3-stable_win64.exe --path <프로젝트> res://src/wc/debug/CardImageGenerate.tscn --pack=core --scale=1 --exit-when-done
```
- `--require-test-profile`는 **붙이지 않습니다**(실제 프로필에는 표시 파일이 없음).
- 출력: `user://Localized/ko/cards/core/*.png`, `manifest.json`. 영어 원본 이미지(`user://Sets/images/`)는 읽기만 합니다.
- 결과에 FAILED / SKIPPED가 있으면 그 카드는 영어로 남습니다(정상 동작).

**B. 격리 프로필의 결과 복사.** 격리 프로필 `Localized/ko/cards/core/`와 `Localized/ko/manifest.json`을 실제 프로필 같은 위치로 복사.
manifest에는 다른 팩 항목도 있을 수 있으므로, 실제 프로필에 이미 manifest가 있으면 A를 쓰십시오.
- **주의(UI 4-3-5에서 확인):** 게임은 영어 원본의 md5뿐 아니라 **크기와 수정 시각(mtime)**도 manifest와 비교합니다
  (`LocalizedCardImages._validate`). 두 프로필의 영어 원본은 내용(md5)이 같아도 복사 시각이 달라 mtime이 다르므로, 그대로 복사하면
  게임은 생성 이미지를 쓰지 않습니다(영어 + 실시간 오버레이). 복사할 때는 manifest의 그 팩 항목만 남기고
  `source_mtime`을 실제 프로필 영어 원본의 시각으로 바꿉니다(md5·크기가 같은지 먼저 확인).

## 2. 입력 해시 확인

```
... CardImageGenerate.tscn --pack=core --verify --exit-when-done
```
- 모두 `OK`여야 합니다. `SOURCE_CHANGED`는 실제 프로필의 영어 원본 이미지가 검수 때와 다르다는 뜻 → 그 카드는 다시 생성하고 다시 검수합니다.
- `--review`로 각 카드의 상태(LEGACY / READY_FOR_REVIEW / APPROVED / REVIEW_NEEDED)와 현재 `input_hash`를 봅니다.
  검수 자료의 `review_status.csv`(`_ui_reference/localization/core/final_fixes/`)의 `input_hash`와 같으면 검수한 이미지와 같은 입력입니다.

## 3. 신규 카드 표시 승인

사용자가 검수를 마친 카드만, ID를 명시해서 승인합니다(자동 일괄 승인 금지).
```
... CardImageGenerate.tscn --card=<검수한 ID 목록> --approve --exit-when-done
```
- 기본 `--approve-to=res`: 저장소 `Lang/card_review_ko.json`에 기록(커밋 대상, 모든 PC에 적용).
  이 PC에서만 시험하려면 `--approve-to=user`.
- 승인은 `GENERATED`이고 `--verify`가 OK인 카드만 기록됩니다.

## 4. 기존 LEGACY 카드의 해시 기반 승인 이전

`ENABLED_CARDS`의 151면은 해시 없이 승인된 상태입니다. 이전 순서:
1. `--review`: LEGACY 카드의 `without_legacy`가 `NOT_APPROVED (no hashes recorded ...)`인지 확인
2. 사용자 육안 검수
3. `--card=<검수한 ID> --approve --migrate-legacy` → 결과 `MIGRATED`
4. `--review`: `without_legacy: APPROVED`
5. (사용자 결정 후) 그 카드들을 `KoreanCardLayout.ENABLED_CARDS`에서 제거 → `--review`에서 `APPROVED`

## 5. 확인

게임을 한국어로 실행해 카드 몇 장(신규 1, LEGACY 1, 승인 안 된 카드 1)을 확대해 봅니다.
승인 카드는 한국어 생성 이미지, 승인 안 된 카드는 영어여야 합니다.

## 6. 문제 발생 시 복구

| 증상 | 복구 |
|---|---|
| 특정 카드 이미지가 이상함 | `--card=<ID> --unapprove` (LEGACY 카드는 `ENABLED_CARDS`에서 빼야 영어로 돌아감) → 영어 원본 표시 |
| 전체를 영어로 되돌리기 | 실제 프로필 `Localized\ko\` 폴더를 백업 위치로 옮김(삭제 대신 이동) → 승인 카드는 실시간 오버레이, 나머지는 영어 |
| 승인 기록 되돌리기 | `Lang/card_review_ko.json`을 이전 버전으로 (`git diff`로 확인 후) |
| 번역·레이아웃을 고친 뒤 | 해시가 바뀐 카드는 자동으로 REVIEW_NEEDED → 영어 원본 표시. 다시 생성·검수·승인 |
| 0단계 상태로 완전 복구 | 백업해 둔 `Localized\`, `Lang\` 폴더를 되돌림 |

영어 원본 이미지(`user://Sets/images/`), 카드 데이터, 게임 규칙, 저장 파일은 이 절차에서 쓰지 않으므로 복구 대상이 아닙니다.

## 적용 기록 (UI 4-3-5, 2026-12-09)

- 사용자 승인: 카드 번역과 현재(렌더러 4) 이미지 품질 승인.
- 승인 근거 대조: 사용자 검수 시점(렌더러 3, `final_fixes/review_status_final.csv`)과 현재 입력의 부분 해시 비교 —
  번역·카드 데이터·용어 해시는 210면 모두 같음. 다른 것은 렌더러(`assets`, 210면)와 의무 카드 템플릿(`layout`, 01155·01160·01165·01170·01175)뿐이며
  둘 다 UI 4-3-5b 수정 내용. 영어 원본 md5 210면 동일.
- 승인: `--card=<210면> --approve --migrate-legacy --approve-to=res` → APPROVED 59, MIGRATED 151 (`Lang/card_review_ko.json` 210건).
  `--review`: LEGACY 151 without_legacy APPROVED → `KoreanCardLayout.ENABLED_CARDS` 비움 → `--review` APPROVED 210, `--verify` OK 210.
- 설치: B 방식. 사용자가 에디터에서 실행한 게임이 실제 프로필을 쓰고 있어 실제 프로필에서 Godot를 실행하지 않음.
  실제 프로필에 `Localized/ko/cards/core/*.png` 210장과 기본 세트 항목만 담은 `manifest.json` 설치(위 mtime 주의대로 `source_mtime` 조정).
  격리 프로필을 같은 mtime·manifest로 맞춰 `--verify` OK 210, 게임 표시 경로 210면 모두 생성 이미지·오버레이 없음 확인.
- 백업: `_ui_reference/backups/ui_435_apply/` (실제 프로필 설정·진행·덱·저장, 승인 파일, `KoreanCardLayout.gd` 이전 본).
- 되돌리기: 실제 프로필 `Localized\ko\`를 다른 곳으로 옮기면 실시간 오버레이(승인 카드)로 돌아감. 승인까지 되돌리려면 백업의
  `card_review_ko.json`과 `KoreanCardLayout.gd`의 `ENABLED_CARDS`를 되돌림.
- 적용 중 실행 중이던 게임은 적용 전 코드·승인 목록을 메모리에 가지고 있으므로, **게임을 다시 시작해야** 생성 이미지가 쓰입니다.

## 적용 기록 (UI 4-3-5c Batch 1, 2026-12-10)

- 사용자 결정: Batch 1 번역·이미지 품질 승인. 제목 띠 영어 잔상 등 미관 문제는 허용(4-3-5d에서 일괄 수정), 영어 규칙 본문이 한국어와 겹치는 카드는 불허.
- 용어 정리 후 입력이 바뀐 28면은 다시 검사·생성하고 육안 확인(`_ui_reference/localization/batch_01/terms_regen_sheet.png`).
- 승인: 생성 661면 중 645면 `--card=<645면> --approve --approve-to=res` → APPROVED 645 (`Lang/card_review_ko.json` 210 → 855건, 기본 세트 210건 그대로).
  보류 16면: 사용자 지정 8면(02004a, 02004b, 02017a, 02018b, 04079b, 04112b, 15004, 16061b) + 추가 보류 8면(04061b, 04062b, 04063b, 04112a, 04122, 04128a, 04129b, 16091a:
  한국어 규칙 줄 옆·사이에 영어 글자 조각). 생성 제외 196면과 16054(본문 없음)는 승인하지 않음.
- 확인: 승인 전 `--review` READY_FOR_REVIEW 645, `--verify` OK 645. 승인 후 16개 팩 `--review`: APPROVED 855, READY_FOR_REVIEW 16, NOT_READY 197.
- 설치: B 방식(에디터 PID 25316이 열려 있어 실제 프로필에서 Godot를 실행하지 않음). 645면의 실제 프로필 영어 원본 md5·크기를 manifest와 대조(모두 같음),
  PNG를 `Localized/ko/cards/<팩>/`에 복사, 실제 manifest에 645개 항목만 추가(`source_mtime` = 실제 프로필 영어 원본 시각). 기존 기본 세트 210개 항목은 그대로.
  설치 후 855개 항목 모두 영어 원본(크기·시각·md5), 출력(크기·md5), 승인 해시(입력·원본 md5·배율)가 맞음.
- 백업: `_ui_reference/backups/ui_435c_apply/` (적용 전 실제 프로필 `Localized/`, 설정·진행·덱·저장, `card_review_ko.json` 이전 본). 설정·진행·덱·저장 66개 파일은 적용 전후 같음.
- 되돌리기: 백업의 `real_profile/Localized/`를 실제 프로필로 되돌리고, 승인까지 되돌리려면 백업의 `card_review_ko.json`으로 교체.
- **게임을 다시 시작해야** 새 승인 목록과 이미지가 쓰입니다.

## 적용 기록 (UI 4-3-5c Batch 2, 2026-12-13)

- 사용자 결정: Batch 2 번역·이미지 품질 승인, 용어 확정(용어집 N절). 제목 띠 영어 잔상 등 미관 문제는 허용, 영어 규칙 문장 중복·규칙 줄 옆 영어 조각·판독성 낮은 반투명 상자·제목 잘림은 불허.
- 용어 변경으로 번역이 바뀐 면 9(32159~32163, 25008, 28020, 21068, 21100) → 대상만 `--korean-check-sets=_none_ --korean-check-cards=… --korean-check-only` 재검사, 팩 단위 생성(입력 해시가 같은 카드는 UP_TO_DATE) → 다시 생성된 면 5(32159~32163, 확대 검수 이상 없음). 나머지 4면은 판형 문제로 계속 생성 제외.
- 승인: 생성 716면 중 679면 `--card=<679면> --approve --approve-to=res` → APPROVED 679 (`Lang/card_review_ko.json` 855 → 1,534건, 기존 855건 그대로).
  보류 37면(결함 12, 주요 음모 A면 반투명 상자 21, 영어 글자 조각 2, 확인 불가 1, 세로 제목 잘림 의심 1) — 목록·이유는 `batch_02/unresolved.md`. 생성 제외 373면은 승인하지 않음.
- 확인: 승인 전 `--verify` OK 679, `--review` READY_FOR_REVIEW 679. 승인 후 15개 팩 `--review`: APPROVED 679, READY_FOR_REVIEW 37, NOT_READY 374(생성 제외 373 + 26002b). 전체 승인 1,534면 `--verify` OK.
- 실제 프로필 설치(Godot 실행 없이 파일 복사): 백업 `_ui_reference/backups/batch_02_apply/` 후 679장 복사, 기존 manifest에 679개 항목만 병합(영어 원본 md5·크기 일치 확인 후 실제 원본의 `source_mtime` 사용).
  설치 후 manifest 1,534, 오류 0, PNG 1,534. 기존 855개 항목·PNG는 백업과 완전히 같음. 보류·미승인 카드는 manifest에 없음 → 영어 원본 표시.
- 사용자 설정·진행·덱·저장 파일 해시: 설치 전후 같음(73개 파일).
- 되돌리기: 백업의 `real_profile/Localized/`를 실제 프로필로 되돌리고, 승인까지 되돌리려면 `_ui_reference/backups/batch_02_final/card_review_ko.json`으로 교체.
- **게임을 다시 시작해야** 새 승인 목록과 이미지가 쓰입니다.

## 적용 기록 (UI 4-3-5c Batch 3, 2026-12-13) — UI 4-3-5c 마무리

- 사용자 결정: Batch 3 용어 확정(용어집 O절), 이상 없음 면 승인, 단순 미관 문제만 조건부 승인. 영어 규칙 문장 중복, 규칙 본문 옆·사이 영어 조각, 특성 줄을 혼동시키는 영어 잔상, 이름·규칙 잘림, 심각하게 작은 글꼴, 판독성 낮은 반투명 상자, 잘못된 원본 이미지·언어, 양면 표시 오류는 보류.
- 용어 변경으로 입력이 바뀐 면 4(36019 지도력→통솔 카운터·이름 "통솔의 기술", 60105~60107 명령→지휘 카운터) → `--korean-check-sets=_none_ --korean-check-cards=… --korean-check-only` 재검사 PASS, 팩 단위 생성(다른 면은 UP_TO_DATE) → 4면 재생성, 확대 확인. CSV는 바뀌지 않음(특성 18개 값이 이미 확정값과 같음) → 바이너리 재생성 없음, 886키 불일치 0 재확인.
- 승인: 생성 1,019면 중 978면 `--card=<978면> --approve --approve-to=res` → APPROVED 978 (`Lang/card_review_ko.json` 1,534 → 2,512건, 기존 1,534건 그대로). 보류 41면 — 목록·이유는 `_ui_reference/localization/batch_03/approval_review/hold.json`, `batch_03/unresolved.md`.
- 확인: 승인 전 `--verify` OK 978, `--review` READY_FOR_REVIEW 978. 승인 후 전체 2,512면 `--review` APPROVED 2,512, `--verify` OK 2,512.
- 실제 프로필 설치(Godot 실행 없이 파일 복사, 에디터 PID 25316 열려 있음): 백업 `_ui_reference/backups/batch_03_apply/` 후 978장 복사, 기존 manifest에 978개 항목만 병합(영어 원본 md5·크기 일치 확인 후 실제 원본의 `source_mtime`). 설치 후 manifest 2,512, 오류 0, PNG 2,512, 승인 해시·입력 해시 차이 0. 기존 1,534개 항목·PNG는 백업과 완전히 같음.
- 사용자 설정·진행·덱·저장 파일 해시: 설치 전후 같음(73개 파일).
- 되돌리기: 백업의 `real_profile/Localized/`를 실제 프로필로 되돌리고, 승인까지 되돌리려면 `_ui_reference/backups/batch_03_final/card_review_ko.before.json`으로 교체.
- **게임을 다시 시작해야** 새 승인 목록과 이미지가 쓰입니다.
