# 한국어 번역 용어집·번역 기준 (UI 4-3-2 초안 → 2026-12-09 정책 확정)

> **2026-12-09 (UI 4-3-4b) 사용자 확정.** 이 문서의 "결정 필요"·"확정 여부"·"검토 필요" 항목은
> [LOCALIZATION_TERM_REVIEW.md](LOCALIZATION_TERM_REVIEW.md)의 권장안 승인으로 결정되었습니다. 확정 목록은
> [glossary_ko.md 0-7절](localization/glossary_ko.md)이 기준입니다(규칙 용어, 키워드 17개, 카드 유형 4종, 일반 특성, 팀 이름 10개 영어 유지,
> 종족·지명·고유 아이템 영어 유지, 카드 제목 정책, 문장 기준, 문맥 확인이 필요한 항목).
> 아래 본문은 결정 근거로 남겨 둔 기록이며, 다른 곳이 있으면 glossary_ko 0-7절이 우선합니다.
> 실제 데이터 반영: UI 키 7개는 UI 4-3-6, 카드 데이터는 UI 4-3-5. 공식 한국어판과는 여전히 대조하지 않았습니다.


이 문서는 한국어 카드·UI 번역의 **용어 기준과 문장 작성 기준**을 한곳에 모은 검토용 초안입니다.

- 기존 상세 용어집 [docs/localization/glossary_ko.md](localization/glossary_ko.md)(카드 작업별 기록 A~K절)과
  특성 목록 [docs/localization/missing_traits_ko.csv](localization/missing_traits_ko.csv)를 대체하지 않습니다.
  이 문서는 그 위의 **요약·결정 문서**이고, 세부 근거는 기존 문서를 따릅니다.
- 작성: 2026-12-08, 브랜치 `feature/korean-localization`. 기준 데이터: `Lang/card_data_ko.json` 151개 항목,
  `Lang/translation.ko.csv` 720개 키(특성 키 34개).
- **번역 데이터는 이번에 수정하지 않았습니다.** `card_data_ko.json`, `translation.ko.csv`의 일괄 수정은
  이 문서를 사용자가 검토한 뒤에 합니다. 아래 "권장"은 제안이고, 적용된 것이 아닙니다.
- **공식 한국어판 대조:** 프로젝트 안에 공식 한국어판 자료가 없어 **어떤 용어도 공식판과 대조하지 못했습니다**.
  "확정"은 이 프로젝트 안의 결정이라는 뜻이며, 공식 번역이라는 뜻이 아닙니다(모든 표의 "공식 대조" 열 = 미대조).

## 상태 표기

| 상태 | 의미 |
|---|---|
| **사용자 확정** | 사용자가 직접 정한 번역. 다시 검토하지 않으며, 이전 제안으로 되돌리지 않음 |
| **확정** | 이전 작업 지침으로 확정된 번역. 임의로 바꾸지 않음 |
| **검토 필요** | 데이터에서 쓰고 있지만 확정되지 않은 번역 |
| **제안** | 아직 데이터에 없는 용어의 번역 제안 |
| **미정** | 번역안이 없음 |
| **결정 필요** | 이 문서에서 사용자의 선택을 요청하는 항목(§3, §5) |

---

## 1. 기존 확정 정책 (다시 검토하지 않음)

### 1-1. 형태·능력 유형 (추가 지시사항 "기존 확정 번역 정책 유지")

| 영어 | 한국어 | 상태 | 근거 |
|---|---|---|---|
| Alter-Ego | 일상 | 확정 | 추가 지시사항, glossary_ko A-1 |
| Alter-Ego Form | 일상 형태 | 확정 | 〃 |
| Alter-Ego Action | 일상 행동 | 확정 | 〃 |
| Alter-Ego Response | 일상 반응 | 확정 | 〃 |
| Alter-Ego Interrupt | 일상 난입 | 확정 | 〃 |
| Hero | 히어로 | 확정 | 〃 |
| Hero Form | 히어로 형태 | 확정 | 〃 |
| Response | 반응 | 확정 | 〃 |
| Interrupt | 난입 | 확정 | 〃 |
| Forced Response | 강제 반응 | 확정 | 〃 |
| Forced Interrupt | 강제 난입 | 확정 | 〃 |
| Hero Action / Hero Response / Hero Interrupt | 히어로 행동 / 히어로 반응 / 히어로 난입 | 확정 | glossary_ko A-1 |
| When Revealed (Hero) / (Alter-Ego) | 공개 시 / 공개 시 (히어로) / 공개 시 (일상) | 확정 | glossary_ko A-1 |

### 1-2. 이름 정책

| 대상 | 정책 | 상태 |
|---|---|---|
| 캐릭터·인물 이름 | **영어 원문 유지**(제목, 본문, 플레이버, 인용 출처, UI). 조사는 영어 발음에 맞춤(Rhino**가**, Black Cat**을**) | 확정(추가 지시사항, glossary_ko B) |
| 팀·조직·단체 이름 | 영어 원문 유지(S.H.I.E.L.D., X-Men, Hydra, Avenger, A.I.M. 등 31개). 예외: Hero for Hire → 용병 히어로 | 사용자 확정(glossary_ko 0-5) |
| 조우 카드 제목(악당, 하수인, 배신, 부착물, 음모, 의무) | 인쇄된 영어 제목 유지, 본문에서 가리킬 때도 영어 | 사용자 확정(glossary_ko 0-4) |
| 일반 플레이어 카드 제목 | 한국어로 번역(예: 강화된 거미 감각, 어벤저스 맨션) | 확정(glossary_ko B) |
| 카드·고유명사 참조(Morlock, Phoenix Force 등) | 영어 유지(UI 포함) | 사용자 확정 |

### 1-3. 규칙 용어 (사용자 확정, glossary_ko 0-1~0-2)

| 영어 | 한국어 | 구분해야 하는 말 |
|---|---|---|
| Aggression / Justice / Leadership / Protection / Basic (성향) | 용맹 / 정의 / 통솔 / 수호 / 기본 | 특성 Defender(수호자), 유형 Leader(리더, 2026-12-09 확정) |
| heal / recover | 치유 / 회복 | |
| Overkill / excess damage | 압도 / 초과 피해 | §3-9 |
| control | 통제 | Mind Control(정신 조종) 같은 이름은 예외 |
| deal(조우 카드) / deal X damage / assign | 배분 / 피해 X를 줍니다 / 배정 | |
| stage / phase | 단계 / 페이즈 | |
| Standard / Basic | 표준 / 기본 | |
| Skill / Technique (특성) | 기술 / 과학 | |
| Guard (키워드) | **경호** (2026-12-08) | 성향 Protection(수호). 01101의 "호위"는 전체 한글화 때 통일 |
| Fetch (UI) | 찾기 | |

### 1-4. 그 밖의 확정 용어 (glossary_ko A-1)

Main Scheme 주요 음모, Side Scheme 부가 음모, Scheme 음모, Treachery 배신, Attachment 부착물, Obligation 의무,
Minion 하수인, Villain 악당, Quickstrike 속공, Surge 쇄도, Overkill 압도.

### 1-5. 서식 (사용자 확정)

- 플레이버 인용 출처는 원문 서식 그대로(`"…" —Name`, 대시 뒤 공백 없음).
- 일반 특성 참조(`[[테크]]`)에 원문에 없는 굵은 글씨를 넣지 않음.
- 플레이버는 번역 필수가 아님(효과 없는 카드는 번역 권장). glossary_ko 0-6.

---

## 2. 용어 기준표 (확정 외 주요 용어)

열: 영어 / 기존 한국어 / 권장 한국어 / 의미 / 적용 범위 / 혼용 사례 / 공식 대조 / 근거 / 사용자 결정.
"카드 N"은 `card_data_ko.json`에서 그 말을 쓰는 항목 수, "UI N"은 `translation.ko.csv` 키 수입니다(2026-12-08 집계).

| 영어 | 기존 | 권장 | 의미 | 적용 범위 | 혼용 사례 | 공식 대조 | 근거 | 사용자 결정 |
|---|---|---|---|---|---|---|---|---|
| Villain | 악당 | 악당 | 시나리오의 적 정체성 카드 | 카드 유형, 본문, UI | UI 2키 "빌런"(`Villain Phase`, `Villain: When Revealed`) | 미대조 | A-1 확정, 카드 16 / UI 19 | UI 2키 정정 승인(§3-1) |
| Ally | 동료 | 동료 | 플레이어 카드 유형 | 카드 유형, 본문, UI | UI `Ally cards played` → "사용한 아군 카드" | 미대조 | 카드 6 / UI 3 | 동료 확정 여부, UI 1키 정정(§3-3) |
| friendly (character) | 아군 | 아군 | 같은 편 캐릭터 | 본문, UI | 없음(동료와 다른 개념) | 미대조 | 01080, 01168 | 없음 |
| Player Side Scheme | 플레이어 사이드 음모(UI) | 플레이어 부가 음모 | 플레이어가 통제하는 부가 음모(별도 카드 유형) | 카드 유형, UI | 부가 음모와 표기 불일치 | 미대조 | UI 1키 | §3-4 |
| Action | 행동 | 행동 | 능력 유형 | 본문 | 없음 | 미대조 | A-2 | 확정 여부 |
| Toughness (키워드) | 강인 | 강인 | 강인함 상태 카드를 갖고 등장 | 본문 | 의도된 구분(§3-7) | 미대조 | 01076, 01096, 01102 | §3-7 |
| tough (상태 카드) | 강인함 | 강인함 | 상태 카드 | 본문, UI | 〃 | 미대조 | 카드 5 / UI 12 | §3-7 |
| Guard | 호위 | **경호 (사용자 확정 2026-12-08)** | 하수인 키워드 | 본문, UI, 전투 문구 | 01101 "호위" → 전체 한글화 단계에서 경호로 통일 | 미대조 | 01101 | 결정 완료(§3-8) |
| Retaliate X | 보복 X | 보복 X | 키워드 | 본문 | 없음 | 미대조 | 01040a, 01172 | 확정 여부 |
| Boost | 부스트 | 부스트 | 능력·아이콘 | 본문, UI | 없음 | 미대조 | 01168 | 확정 여부 |
| Setup / When Defeated | 게임 준비 / 격파 시 | 같음 | 능력 유형 | 본문 | 없음 | 미대조 | A-2 | 확정 여부 |
| Event / Support / Upgrade / Resource | 이벤트 / 지원 / 강화 / 자원 | 같음 | 플레이어 카드 유형 | 카드 유형, UI | 없음 | 미대조 | C-1 | 확정 여부 |
| Special | 특수 | 특수 | 능력 유형(Black Panther) | 본문 | 없음 | 미대조 | J절 | 확정 여부 |
| hit points | 체력 | 체력 | 능력치 | 본문 | 없음 | 미대조 | H절 | 확정 여부 |

---

## 3. 혼용 용어 검토 (결정 필요)

### 3-1. 악당 / 빌런
- 현황: 카드 16항목·UI 19키가 "악당". UI 2키만 "빌런"(`Villain Phase` → "빌런 페이즈", `Villain: When Revealed` → "빌런 – 공개 시 효과").
- 판단: Villain = 악당은 이미 확정(A-1). 빌런 2키는 단순 불일치.
- **권장:** "악당 페이즈", "악당 – 공개 시 효과"로 정정.
- **결정 필요:** UI 2키 정정 승인.

### 3-2. 일상 / 얼터에고
- 현황: 카드 14항목·UI 3키가 "일상". UI 2키가 "얼터 에고"(`Alter Ego`, `Search heroes (name, alter ego)` → "히어로 검색 (이름, 얼터 에고)").
- 판단: Alter-Ego = 일상은 확정(추가 지시사항). 검색 문구의 alter ego는 "정체성 카드의 일상 쪽 이름"(예: Peter Parker)을 뜻함.
- **권장:** `Alter Ego` → "일상", 검색 문구 → "히어로 검색 (이름, 일상 이름)".
- **결정 필요:** 검색 문구를 "일상 이름"으로 할지 "일상"으로만 할지.

### 3-3. 동료 / 아군
- 현황: Ally(카드 유형) = 동료(카드 6, UI 3). friendly = 아군(01080, 01168, UI `Damage Friendly Character`). 잘못 섞인 곳은 UI `Ally cards played` → "사용한 아군 카드" 1키.
- 판단: 서로 다른 개념이며 둘 다 유지해야 함.
- **권장:** Ally = 동료, friendly = 아군 유지. `Ally cards played` → "사용한 동료 카드".
- **결정 필요:** Ally = 동료 확정 여부(현재 검토 필요), UI 1키 정정.

### 3-4. 부가 음모 / 사이드 음모 (Player Side Scheme 포함)
- 현황: Side Scheme = 부가 음모(확정, 카드 3, UI 2). UI `Player Side Scheme` → "플레이어 사이드 음모" 1키.
- 판단: Player Side Scheme은 **별도 카드 유형**(플레이어가 통제하는 음모)이며, 부가 음모와 같은 계열로 쓰는 것이 일관됨.
- **권장:** "플레이어 부가 음모".
- **결정 필요:** Player Side Scheme 번역("플레이어 부가 음모" / 다른 안).

### 3-5. 난입 / 끼어들기
- 현황: Interrupt = 난입(확정, 카드 13). UI `Expert (only interruptions)` → "숙련 (끼어들기만)" 1키.
- 판단: 규칙 용어 Interrupt와 같은 말이면 "난입"이 맞음. 이 키는 자동 진행 설정의 선택지(난입 시점에만 멈춤)로 보임 — 코드 의미 확인 필요.
- **권장:** "숙련 (난입만)".
- **결정 필요:** UI 1키 정정 승인.

### 3-6. 대응 / 반응
- 현황: Response = 반응(확정, 카드 18). "대응"은 번역 데이터에 없음. 개발용 글꼴 미리보기 예문(`src/wc/debug/KoreanFontPreview.gd:43`)에만 있음.
- **권장:** 반응 유지. 예문은 기회가 될 때 "반응"으로 맞춤(게임 화면 아님).
- **결정 필요:** 없음(확정 용어). 예문 정정만 승인 대상.

### 3-7. 강인 / 강인함
- 현황: 키워드 Toughness = "강인"(01076, 01096, 01102), 상태 카드 tough = "강인함"(카드 5, UI 12). 01096 본문 "강인. (이 캐릭터는 강인함 상태 카드를 가진 채로 …)".
- 판단: 키워드와 상태 카드를 구분한 **의도된 차이**(Stunned/stun과 같은 관계). 혼용이 아님.
- **권장:** 현재 구분 유지.
- **결정 필요:** 구분 유지 확정.

### 3-8. 경호 / 수호 (Guard)
- 현황: Guard 키워드 = "호위"(01101). "경호"는 어디에도 없음. "수호"는 성향 Protection(사용자 확정), "수호자"는 특성 Defender.
- 판단: Guard를 "수호"로 쓰면 성향과 충돌. "경호"와 "호위"는 같은 뜻이라 하나만 써야 함.
- **사용자 확정(2026-12-08): Guard = 경호.** 성향 Protection(수호)과 구분합니다.
- 기존 데이터의 "호위"(현재 01101 본문 1곳. UI·전투 문구에는 Guard 번역 키 없음)는 **전체 한글화 단계에서 "경호"로 통일**합니다. 이번에는 데이터를 고치지 않았습니다.

### 3-9. 초과 피해 / 압도
- 현황: Overkill = 압도(확정), excess damage = 초과 피해(사용자 확정). 01099, 01053은 "압도 (… 초과 피해 …)"로 둘 다 바르게 씀.
- 판단: 서로 다른 개념이며 혼용 없음.
- **결정 필요:** 없음.

### 3-10. 히어로 / 영웅 (참고)
- 카드 2항목(01002 플레이버 "난 영웅이 아니야", 01065 제목 "영웅적 직감")의 "영웅"은 일반어. 규칙 용어 Hero = 히어로와 충돌하지 않음. 결정 불필요.

---

## 4. 번역 문장 기준

### 4-1. 문체
- 효과·규칙 문장은 **합니다체**: "카드 1장을 뽑습니다.", "피해 2를 줍니다."
- 괄호 안 규칙 설명(reminder)도 합니다체, 원문처럼 기울임 `<i>(…)</i>`.
- 플레이버는 원문 어조(반말·대사)를 따름.

### 4-2. 능력 표기
- 능력 이름은 굵게, 쌍점 뒤 한 칸: `<b>행동</b>:`, `<b>난입</b>:`, `<b>강제 반응</b>:`, `<b>히어로 행동</b> <i>(공격)</i>:`.
- 능력 이름은 `CardTemplate.gd`의 한국어 능력 이름 표와 글자 하나까지 같아야 함(패널이 이 이름으로 찾음).
- 인쇄 카드에 데이터와 다른 꼬리표가 있으면 인쇄 기준(glossary_ko G-13).

### 4-3. 비용과 효과
- 원문 `cost → effect`는 화살표를 그대로 두고 비용 부분은 명사형/연결형 없이 동사 원형 계열로: "피해 1을 치유 → 카드 1장을 뽑습니다." (01010a)
- 화살표 앞은 비용(실패하면 효과 없음), 뒤는 효과. 순서를 바꾸지 않음.

### 4-4. 조건·선택 효과
- 시점: "~할 때"(when), "~한 후"(after), "~하는 동안"(while), "~하면"(if).
- 선택 효과 may: "~할 수 있습니다". 의무 효과(원문에 may 없음): 평서문 "~합니다".
- 조건과 효과를 한 문장 안에서 원문 순서대로 둠.

### 4-5. 카드·캐릭터 이름
- 인물·조우 카드 제목은 영어(§1-2). 일반 플레이어 카드 제목은 한국어.
- 다른 카드를 가리킬 때: 그 카드가 실제로 표시되는 제목을 씀(영어 제목 카드는 영어, 번역 제목 카드는 한국어, 큰따옴표). 예: 01046 "와칸다 포에버!" 이벤트, 01099 Charge를.

### 4-6. 특성·키워드
- 특성은 `translation.ko.csv`의 `TRAIT_<키>` 값을 씀. 본문 참조는 `[[테크]]` 형식, 굵게 하지 않음.
- 키워드는 원문 형식 그대로(값·마침표 포함): "보복 1.", "쇄도.", "강인."
- 특성 하나라도 번역이 없으면 그 카드의 특성 줄 전체가 영어로 남음 → 카드 작업 단위에서 필요한 특성만 CSV에 추가.

### 4-7. 자원 아이콘·기호
- 자원·아이콘 토큰(`[energy]`, `[mental]`, `[physical]`, `[wild]`, `[star]`, `[boost]` 등)은 그대로 둠. 오버레이가 아이콘으로 그림.
- `[cost]`, `[per_hero]` 같은 기호 토큰도 그대로.

### 4-8. 숫자
- 숫자는 아라비아 숫자 그대로. 단위: 카드 "N장", 카운터·토큰 "N개", 피해·위협은 단위 없이 "피해 N", "위협 N".
- 능력치 증감: "공격 +1", "저지 +1", "체력 +3"(능력치 이름이 앞).
- "X"는 그대로 X.

### 4-9. 굵은 글씨·문단
- 원문이 굵은 곳만 굵게(능력 이름, "공개 시" 참조 등). 원문에 없는 굵은 글씨를 넣지 않음.
- 문단(줄바꿈)은 원문과 같은 수. 문단을 합치거나 나누지 않음(오버레이 배치가 문단 단위).

### 4-10. 재판 카드
- 원문 `name`, `subname`, `text`, `flavor`, `traits`, `type_code`가 모두 같을 때만 원본 번역을 복사(glossary_ko F).
- (UI 4-3-4) 자동 재사용 구현: 재수록에 자기 항목이 없고 영어 `shortname, subname, type_code, text, flavor, traits`가 원본과 같으면 원본 번역을 씀(`KoreanCardOverlay.korean_source_id`). 데이터는 복사하지 않음. 생성 이미지는 카드 코드마다 따로 만들고 따로 검사함.
- 주의(UI 4-3-4 발견): 카드 데이터가 같아도 **인쇄된 문구가 다른 재수록**이 있음(45018: 플레이버 인용이 Wolverine으로 바뀜, 데이터는 원본과 같음). 그림이 원본과 다른 재수록은 표시 승인 전에 인쇄 문구를 눈으로 확인.

### 4-11. 확인할 수 없는 내용
- 인쇄와 데이터가 다르면 인쇄 기준, glossary_ko 해당 절에 기록.
- 공식 번역을 확인할 수 없는 용어는 "검토 필요"로 두고 공식이라고 쓰지 않음.
- 뜻이 불분명한 원문은 직역 + 검토 필요 표시. 추측해서 규칙을 바꾸지 않음.

### 4-12. 규칙 의미 검수 기준 (번역 검수 시 반드시 확인)

| 원문 | 번역 | 검수 포인트 |
|---|---|---|
| may | ~할 수 있습니다 | 선택이 의무로 바뀌지 않았는가 |
| must / (평서 명령) | ~해야 합니다 / ~합니다 | 의무가 선택처럼 읽히지 않는가 |
| then | 그 후, | 앞 효과가 처리된 뒤에만 일어나는 순서가 살아 있는가 |
| instead | 대신 | 원래 효과를 대체한다는 뜻이 남았는가(추가로 오해 안 되게) |
| each | 각 ~ | "하나"로 줄어들지 않았는가 |
| up to N | 최대 N | 0도 가능하다는 뜻이 남았는가("N"으로 고정되지 않게) |
| choose | 선택합니다 | 누가 선택하는지(당신 / 그 플레이어) 주어가 맞는가 |
| reveal | 공개합니다 | 보는 것(look at, 확인)과 구분 |
| discard | 버립니다 | 게임에서 제거(remove from the game)와 구분 |
| a / an (one) | 하나 / 1장 | 대상 수가 바뀌지 않았는가 |
| you / your | 당신 / 당신의 | 소유자(owner)와 통제자(control) 구분 |
| until the end of the phase / round | 페이즈가 끝날 때까지 / 라운드가 끝날 때까지 | phase/round/stage 혼동 없음 |

---

## 5. 미번역 유형·특성

### 5-1. 미번역 카드 유형 (3종, `translation.ko.csv`에 없음)

| 영어 | 권장 | 상태 | 비고 / 결정 필요 |
|---|---|---|---|
| Environment | 환경 | 제안 | 결정 필요 |
| Leader | 리더 | 미정 → 제안 | 성향 Leadership(통솔)과 겹치지 않게 "통솔자"는 피함. 결정 필요 |
| Evidence - Means / Motive / Opportunity | 증거 - 수단 / 동기 / 기회 | 제안 | 결정 필요 |
| (참고) Player Side Scheme | 플레이어 부가 음모 | 번역은 있음("플레이어 사이드 음모") | §3-4 |

이 유형들은 오버레이 템플릿도 없어서, 지금은 번역을 넣어도 카드 이미지가 한국어화되지 않습니다(생성기도 "no template for type environment"로 제외, CARD_IMAGE_GENERATOR.md).

### 5-2. 미번역 특성 (165개, 기본 게임 1258면)

- 원래 171개 중 Tactic, Black Panther, Assassin, Mercenary, Kree, Android 6개가 카드 작업 중 CSV에 들어가 **165개**가 남았습니다.
- 상태(missing_traits_ko.csv 상태 열 기준): 사용자 확정 29개(팀·조직 이름 28개 + Technique 과학. 값은 정해졌으나
  `translation.ko.csv`에 아직 없음 — 카드 작업 때 그대로 추가), 제안 76개, 검토 필요 60개.
- 전체 목록과 각 제안은 부록 A와 [missing_traits_ko.csv](localization/missing_traits_ko.csv).
- **팀 이름일 수도 있어 결정이 필요한 특성** (glossary_ko 0-5): Guardian, Champion, Web-Warrior, Horsemen, Elder, Infinite,
  Inheritor, Space Knight, Guild, Posse — 영어 유지(팀 이름) / 번역(일반어) 중 선택.
- 원칙: 특성은 그 카드를 번역하는 작업 단위에서 필요한 것만 CSV에 넣습니다. 165개를 한꺼번에 넣지 않습니다.

---

## 6. 사용자 결정 요청 목록 (요약)

| # | 항목 | 권장 | 영향 범위 |
|---|---|---|---|
| 1 | UI "빌런" 2키 → 악당 | 정정 | UI 2키 |
| 2 | UI "얼터 에고" 2키 → 일상 / 일상 이름 | 정정, 검색 문구 표현 선택 | UI 2키 |
| 3 | Ally = 동료 확정, `Ally cards played` → 사용한 동료 카드 | 확정·정정 | UI 1키 |
| 4 | Player Side Scheme → 플레이어 부가 음모 | 정정 | UI 1키(+ 이후 카드) |
| 5 | UI "끼어들기" → 난입 | 정정 | UI 1키 |
| 6 | 강인(키워드) / 강인함(상태) 구분 유지 | 유지 확정 | 없음 |
| 7 | ~~Guard~~ | **결정 완료: 경호(사용자 확정 2026-12-08)** | 01101 "호위" → 전체 한글화 때 통일 |
| 8 | 검토 필요 용어(행동, 보복, 부스트, 게임 준비, 격파 시, 이벤트/지원/강화/자원, 특수, 체력) 확정 여부 | 현행 유지·확정 | 없음 |
| 9 | 미번역 유형 3종(환경, 리더, 증거 - 수단/동기/기회) | 제안대로 | 해당 카드 작업 때 |
| 10 | 팀 이름 후보 특성 10개 | 하나씩 결정 | 해당 카드 작업 때 |

정정을 승인해도 데이터 수정은 별도 작업에서 하며, 수정 뒤 그 용어를 쓰는 카드의 생성 이미지는 `terms` 해시가 바뀌어
자동으로 다시 만들 대상이 됩니다(CARD_IMAGE_GENERATOR.md).

---

## 부록 A. 미번역 특성 165개 (missing_traits_ko.csv에서 CSV에 아직 없는 것, 면 수 순)

형식: 영어 → 제안 (면 수). 상태별로 나눔.

### 사용자 확정 (29개)

X-Men (88), X-Force (34), Marauder (28), Brotherhood of Mutants (23), Black Order (22), Thunderbolt (16), Mutant Liberation Front (13), A.I.M → A.I.M. (10), Technique → 과학 (10), Acolyte (9), Maggia (7), Masters of Evil (7), Batroc's Brigade (5), Dark Riders (5), Imperial Guard (5), Nasty Boy (5), Clan Akkaba (4), Daily Bugle (4), Hellfire (4), Tracksuit (4), Accuser Corps (3), X-Factor (3), Hand (2), Leviathan (2), Morlock (2), Reaver (2), Excalibur (1), Midnight Sun (1), Nova Corps (1)

### 검토 필요 (60개)

Asgard → 아스가르드 (46), Mutant → 뮤턴트 (39), Vehicle → 탈것 (37), Guardian → 가디언 (36), Mystic → 신비술사 (31), Champion → 챔피언 (25), Preparation → 대비 (24), Sentinel → 센티넬 (22), Underling → 부하 (20), Web-Warrior → 웹 워리어 (20), Captive → 포로 (14), Cartoon → 카툰 (14), Badoon → 바둔 (12), Creature → 생물 (10), Temporal → 시간 (10), Enhanced → 증강 (8), Horsemen → 기수 (8), Inhuman → 인휴먼 (8), Milano Mod → 밀라노 개조 (8), Prelate → 고위 사제 (8), Elder → 엘더 (7), Infinity Stone → 인피니티 스톤 (7), Posse → 일당 (7), Board Member → 이사회 임원 (6), Finished → 완료 (6), Mutate → 변이체 (6), Adaptoid → 어댑토이드 (5), Completed → 달성 (5), Overseer → 감독관 (5), Influenced → 영향받음 (4), New → 뉴 (4), Shapeshift → 변신 (4), Skrull → 스크럴 (4), Biomorph → 생체 변형 (3), Cyberpath → 사이버패스 (3), Genosha → 제노샤 (3), Limbo → 림보 (3), Phoenix (3), Setting → 배경 (3), Titan → 타이탄 (3), Celestial → 셀레스티얼 (2), High → 높음 (2), Infinite → 인피닛 (2), Low → 낮음 (2), Psi-Energy → 사이 에너지 (2), Shapeshifter → 변신 능력자 (2), Unmasked → 정체 노출 (2), Chitauri → 치타우리 (1), Confident → 자신만만 (1), Dance → 춤 (1), Desperate → 필사적 (1), Leviatron → 레비아트론 (1), Neyaphem → 네야펨 (1), Quiet → 고요 (1), Restrained → 억제됨 (1), Ringing → 울림 (1), Scoundrel → 불한당 (1), Space Knight → 우주 기사 (1), Standard Mode Only → 표준 모드 전용 (1), Unleashed → 해방됨 (1)

### 제안 (76개)

Psionic → 사이오닉 (86), Spell → 주문 (28), Magnetic → 자성 (21), Title → 칭호 (21), Civilian → 민간인 (16), Symbiote → 심비오트 (16), Giant → 거인 (13), Goblin → 고블린 (13), Artifact → 유물 (12), Ice → 얼음 (11), Illusion → 환영 (9), Inheritor → 계승자 (8), Martial Artist → 무술가 (8), Mission → 임무 (8), Outlaw → 무법자 (8), Cyborg → 사이보그 (7), Prisoner → 수감자 (6), Arrow → 화살 (5), Cosmic Entity → 우주적 존재 (5), Failed → 실패 (5), Interface → 인터페이스 (5), Invocation → 기원 (5), Sense → 감각 (5), Team → 팀 (5), Thief → 도둑 (5), Training → 훈련 (5), Art → 예술품 (4), Experimental → 실험용 (4), Rescued → 구출됨 (4), Specialization → 전문 분야 (4), Tiny → 소형 (4), Weather → 날씨 (4), Wounded → 부상 (4), Businessman → 사업가 (3), Disaster → 재앙 (3), Police → 경찰 (3), Robot → 로봇 (3), Atlantis → 아틀란티스 (2), Damaged → 손상됨 (2), Dragon → 용 (2), Tracker → 추적자 (2), Wood → 나무 (2), Activation Order 1 → 활성화 순서 1 (1), Activation Order 2 → 활성화 순서 2 (1), Activation Order 3 → 활성화 순서 3 (1), Activation Order 4 → 활성화 순서 4 (1), Activation Order 5 → 활성화 순서 5 (1), Activation Order 6 → 활성화 순서 6 (1), Active → 활성 (1), Ants → 개미 (1), Bird → 새 (1), Bounty Hunter → 현상금 사냥꾼 (1), Chase → 추격 (1), Clone → 클론 (1), Dimension → 차원 (1), Drone → 드론 (1), Expert Mode Only → 전문가 모드 전용 (1), Ghost → 유령 (1), Guild → 길드 (1), Inactive → 비활성 (1), Metal → 금속 (1), Ninja → 닌자 (1), Olympus → 올림푸스 (1), Pilot → 조종사 (1), Queen → 여왕 (1), Scientist → 과학자 (1), Senator → 상원의원 (1), Spider → 거미 (1), Stone → 돌 (1), Stronghold → 요새 (1), Trap → 함정 (1), Undead → 언데드 (1), Vampire → 뱀파이어 (1), Version 1 → 버전 1 (1), Version 2 → 버전 2 (1), Version 3 → 버전 3 (1)
