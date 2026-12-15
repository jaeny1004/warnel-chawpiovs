# Warnel Champions 한국어 번역 용어집

카드 한국어화(카드 오버레이) 작업에서 공통으로 쓰는 번역 기준입니다.
She-Hulk 기본 덱부터 이후의 모든 영웅·시나리오 한국어화에 이 문서를 기준으로 사용합니다.

- 적용 대상: `Lang/card_data_ko.json`(카드 이름·효과·플레이버), `Lang/translation.ko.csv`(유형·특성·UI 문구),
  `src/wc/CardTemplate.gd`의 한국어 능력 이름 표(`section_name_tr["ko"]`)
- 작성 기준: 2026-11-27, 브랜치 `feature/korean-localization`, 커밋 `245e618` 시점의 데이터
  (활성 카드 면 68개, `card_data_ko.json` 68개 항목, `translation.ko.csv` 370개 키)
- 함께 보는 문서: [missing_traits_ko.csv](missing_traits_ko.csv) — UI 번역에 없는 특성 키 171개 전체 목록
- 2026-11-30 갱신: 사용자 확정 번역(0절) 반영. 충돌 목록(D절)을 확정 기준과 실제 수정 위치로 정리
- 2026-11-30 갱신(2): 팀·조직 특성 23개 사용자 확정, 게임 번역 데이터의 불일치 수정 완료(D절), She-Hulk 기본 덱 한국어화(H절).
  현재 활성 카드 면 90개, `card_data_ko.json` 90개 항목
- 2026-11-30 갱신(3): Iron Man 기본 덱 한국어화(I절). 활성 카드 면 105개, `card_data_ko.json` 105개 항목
- 2026-11-30 갱신(4): Black Panther 기본 덱 한국어화(J절). 활성 카드 면 129개, `card_data_ko.json` 129개 항목
- 2026-11-30 갱신(5): Captain Marvel 기본 덱 한국어화(K절). 활성 카드 면 151개, `card_data_ko.json` 151개 항목
- 2026-12-09 갱신(UI 4-3-4b): 대량 한글화 전 번역 정책 최종 확정(0-7절). 이 문서·용어 검토서의 "검토 필요"·"미정" 중 0-7절에 있는 것은
  모두 **사용자 확정(2026-12-09)** 입니다. 실제 데이터(`card_data_ko.json`, `translation.ko.csv`)는 이번에 바꾸지 않았습니다(UI 4-3-6에서 반영).

## 상태 표기

| 상태 | 의미 |
|---|---|
| **사용자 확정** | 사용자가 직접 정한 번역. 최우선 기준이며, 이전 제안으로 되돌리지 않는다 |
| **확정** | 작업 지침으로 확정된 번역. 임의로 바꾸지 않는다 |
| **검토 필요** | 기존 데이터에서 쓰고 있거나 제안한 번역이지만 공식 한국어 번역인지 확인하지 못한 것 |
| **제안** | 아직 쓰이지 않은 용어의 번역 제안 (특성 CSV에서 사용). 실제 파일에 넣기 전 검토한다 |
| **미정** | 아직 번역을 정하지 않은 용어 |

공식 한국어판 용어와 대조한 적은 없습니다. 따라서 "확정"과 "사용자 확정"은 이 프로젝트에서 정한 번역이라는 뜻이고, 공식 번역이라는 뜻은 아닙니다.

---

## 0. 사용자 확정 번역 (2026-11-30, 최우선 기준)

### 0-1. 성향 (Aspect)

| 영어 | 한국어 | 상태 | 비고 |
|---|---|---|---|
| Aggression | **용맹** | 사용자 확정 | 빨간색. 특성 Attack(공격)과 다른 말 |
| Justice | **정의** | 사용자 확정 | 노란색. 01062에서 사용 중 |
| Leadership | **통솔** | 사용자 확정 | 파란색. 카드 유형 Leader(리더, 2026-12-09 사용자 확정)와 구분 |
| Protection | **수호** | 사용자 확정 | 초록색. 특성 Defense(방어), 특성 Defender(수호자), prevent(방지)와 구분 |
| Basic | **기본** | 사용자 확정 | 회색. Standard(표준)와 구분 |

공격성, 공세, 리더십, 보호는 성향 번역으로 쓰지 않습니다.
카드 본문 형식: `용맹 <i>(빨간색)</i> 카드` (01062 `정의 <i>(노란색)</i> 카드`와 같은 형식).

### 0-2. 규칙 용어 — 서로 다른 개념은 구분해서 번역

| 영어 | 한국어 | 상태 | 같은 단어로 묶지 않는 개념 |
|---|---|---|---|
| heal (피해를 없앰) | **치유** — "피해 X를 치유합니다" | 사용자 확정 | recover |
| recover (REC, 일상 형태의 회복 행동) | **회복** | 사용자 확정 | heal |
| Overkill (키워드) | **압도** | 확정 | excess damage |
| excess damage (남는 피해) | **초과 피해** | 사용자 확정 | Overkill |
| control (카드를 통제함) | **통제** — "당신이 통제하는", "통제하에 냅니다" | 사용자 확정 | 카드·능력 이름의 Mind Control(정신 조종), Phase Control(위상 제어)은 이름이므로 따로 둔다 |
| deal (조우 카드를 나눠 줌) | **배분** — "조우 카드를 1장 더 배분합니다" | 사용자 확정 | 피해 deal, assign |
| deal X damage | **피해를 주다** — "피해 X를 줍니다" | 사용자 확정 | 조우 카드 deal, assign |
| assign (피해를 배정함) | **배정** — "피해 X를 나누어 배정합니다" | 사용자 확정 | deal |
| stage (악당 I/II/III, 음모 1A/1B) | **단계** | 사용자 확정 | phase |
| phase (플레이어 / 악당 phase) | **페이즈** — "악당 페이즈", "이번 페이즈에" | 사용자 확정 | stage |
| Standard (조우 세트, 모드) | **표준** — "표준 조우 세트", "표준 모드" | 사용자 확정 | Basic(성향) |
| Fetch (같은 UI 동작) | **찾기** | 사용자 확정 | — |

### 0-3. 특성·고유명사

| 영어 | 한국어 | 상태 | 비고 |
|---|---|---|---|
| Hero for Hire (특성) | **용병 히어로** | 사용자 확정 | 특성 Mercenary(제안: 용병)와 다른 특성 |
| S.H.I.E.L.D. (특성) | **S.H.I.E.L.D.** | 사용자 확정 | 팀·조직 이름 영어 유지(0-5절). 본문도 같은 표기 |
| X-Men (특성) | **X-Men** | 사용자 확정 | 팀·조직 이름 영어 유지(0-5절) |
| X-Force (특성) | **X-Force** | 사용자 확정 | 팀·조직 이름 영어 유지(0-5절) |
| X-Factor (특성) | **X-Factor** | 사용자 확정 | 팀·조직 이름 영어 유지(0-5절) |
| Hydra (특성) | **Hydra** | 사용자 확정 | 팀·조직 이름 영어 유지(0-5절) |
| Avenger (특성) | **Avenger** | 사용자 확정 | 팀·조직 이름 영어 유지(0-5절). 원문 그대로 단수형 "Avenger" |
| A.I.M. (특성) | **A.I.M.** | 사용자 확정 | 팀·조직 이름 영어 유지(0-5절) |
| Skill (특성) | **기술** | 사용자 확정 | Technique와 구분 |
| Technique (특성) | **기교** | 사용자 최종 확정(2026-12-10, 이전 "과학" 대체) | Skill(기술), Scientist(과학자)와 구분. 0-9절 |
| Morlock, Phoenix Force 등 카드·고유명사 참조 | **영어 유지** | 사용자 확정 | UI 문구 포함 |

#### 추가 사용자 확정 (2026-12-08)

| 영어 | 한국어 | 상태 | 비고 |
|---|---|---|---|
| Guard (키워드) | **경호** | 사용자 확정 | 성향 Protection(수호)과 구분. 기존 카드 데이터·UI·전투 문구의 "호위"(01101 등)는 전체 한글화 단계에서 "경호"로 통일(이번에는 데이터 수정 안 함) |

### 0-4. 서식

| 규칙 | 상태 |
|---|---|
| 플레이버 인용 출처는 원문과 같은 서식을 쓴다(원문은 `"…" —Name`, 대시 뒤 공백 없음) | 사용자 확정 |
| 일반 특성 참조(`[[Tech]]` 등)에는 원문에 없는 굵은 글씨를 넣지 않는다 | 사용자 확정 |
| 조우 카드(악당, 하수인, 배신, 부착물, 음모, 의무) 제목은 영어 유지 | 사용자 확정(기존 정책). 2026-12-09 범위 확정: 0-7절 F |

### 0-5. 팀·조직·단체 이름 영어 유지 원칙 (2026-11-30 사용자 확정)

- 캐릭터·인물 이름뿐 아니라 **고유한 팀·조직·단체 이름도 영어 원문 그대로** 씁니다.
  예: S.H.I.E.L.D., X-Men, X-Force, X-Factor, Hydra, Avenger, A.I.M.
- 원본 카드 표기의 대소문자, 하이픈, 구두점을 그대로 지킵니다. 특성이 `Avenger`이면 `Avengers`로 바꾸지 않습니다.
- 적용 범위: 특성, 효과 텍스트, 플레이버, UI 문구.
- 모든 특성을 영어로 두는 것은 아닙니다. 일반 특성과 규칙 용어는 기존 번역을 따릅니다.
  예: Skill → 기술, Technique → 기교(2026-12-10 사용자 최종 확정, 0-9절), Tactic → 전술(제안 상태 유지).
- 개별 예외: `Hero for Hire` → **용병 히어로** (사용자 확정).
- 다음은 이 원칙의 대상이 아니며, 각자의 기존 정책을 따릅니다. 팀·조직 이름이라는 이유로 일괄 변경하지 않습니다.
  - 지명: Asgard, Wakanda, Genosha 등 (Wakanda는 예외로 "와칸다": 0-8절)
  - 종족: Kree, Skrull, Inhuman 등
  - 일반 직업·역할: Mercenary, Assassin, Overseer 등
  - 카드 제목: 예를 들어 01091 "Avengers 맨션"은 카드 제목 정책에 따름 (UI 4-3-5a: 팀 이름 Avengers는 영어, "맨션"만 번역)
- 새로 나오는 팀·조직 이름은 이 원칙에 해당하는지 하나씩 확인한 뒤 CSV에 "사용자 확정" 또는 "검토 필요"로 기록합니다.
- **특성 번역값의 마침표:** 특성 번역값에는 원문 표기를 그대로 넣습니다(`S.H.I.E.L.D.`, `A.I.M.`).
  오버레이는 특성마다 뒤에 "."를 붙이지만, 이미 마침표로 끝나는 값에는 붙이지 않습니다(`KoreanCardOverlay._get_texts()`, 2026-11-30 수정).

#### 사용자 확정 팀·조직 특성 (2026-11-30, 31개)

- 먼저 확정: S.H.I.E.L.D., X-Men, X-Force, X-Factor, Hydra, Avenger, A.I.M., Morlock
- 추가 확정 23개: Brotherhood of Mutants, Black Order, Marauder, Thunderbolt, Mutant Liberation Front, Acolyte, Masters of Evil,
  Maggia, Batroc's Brigade, Dark Riders, Imperial Guard, Nasty Boy, Clan Akkaba, Hellfire, Accuser Corps, Hand, Leviathan, Reaver,
  Excalibur, Midnight Sun, Nova Corps, Tracksuit, Daily Bugle
- 모두 원문 표시명 그대로(단수·복수, 구두점 포함) 씁니다. CSV 상태: 사용자 확정.

**팀 이름일 수도 있어 추가 검토가 필요했던 것** — 2026-12-09 사용자 확정: **10개 모두 영어 유지**(0-7절 D):

| 특성 | 판단이 갈리는 이유 |
|---|---|
| Guardian | Guardians of the Galaxy 팀을 가리키지만 일반 단어이기도 함 |
| Champion | Champions 팀을 가리키지만 일반 단어이기도 함 |
| Web-Warrior | Spider-Verse의 팀 이름 |
| Horsemen | Apocalypse의 기사단(집단) |
| Elder | Elders of the Universe(집단) |
| Infinite | Apocalypse 군대(집단) |
| Inheritor | 가문 |
| Space Knight | 기사단 |
| Guild | Thieves Guild를 가리키지만 일반 단어이기도 함 |
| Posse | 패거리. 일반 단어에 가까움 |

**팀·조직이 아닌 것** (이 원칙으로 바꾸지 않음):
- 종족: Kree, Skrull, Badoon, Chitauri, Inhuman, Neyaphem, Symbiote, Mutant, Celestial
- 지명: Asgard, Genosha, Limbo, Atlantis, Olympus, Titan
- 역할·일반어: Mercenary, Assassin, Prelate, Overseer, Team, Board Member 등

### 0-6. 플레이버 텍스트 정책 (2026-11-30 사용자 확정)

1. 카드 효과, 규칙 설명, 능력 유형, 특성, 비용, 제한 조건 등 게임 플레이에 영향을 주는 정보는 반드시 정확히 한국어화합니다.
2. 플레이버 텍스트(분위기·대사·설정 문구)는 번역 필수 대상이 아닙니다.
3. 이미 번역되어 정상 표시되는 플레이버는 그대로 유지합니다(현재 활성 90개 면의 플레이버 모두 유지).
4. 신규 카드는 플레이버를 생략해도 됩니다. 생략하면 `card_data_ko.json`에 `flavor`를 넣지 않습니다.
   - 오버레이는 인쇄된 본문 상자의 모든 문단(영어 플레이버 포함)을 가리고, 한국어 효과만 그립니다.
     영어 플레이버가 남거나 한국어와 겹치지 않습니다(`KoreanCardOverlay.compute_plan()`, 2026-11-30 수정).
   - 카드 효과·규칙 텍스트는 지우거나 가리지 않으며, 카드 프레임·일러스트·아이콘·능력치는 그대로 둡니다. 원본 이미지 파일은 수정하지 않습니다.
5. 검사기: 플레이버 번역 유무는 PASS/FAIL 조건이 아닙니다. 생략한 카드는 사유 열에
   "flavor not translated (allowed; the English flavor is hidden)"로 표시만 됩니다.
   카드 효과·규칙·필수 텍스트의 누락은 계속 오류(PARTIAL)로 판정합니다.
6. 영어 플레이버가 부분적으로 남거나 겹치는 등 화면 문제는 표시 품질 문제로 비교 이미지에서 따로 확인합니다.
7. 예외: 효과 텍스트가 없고 플레이버만 있는 카드(예: 01094 Rhino I)는 플레이버를 생략하면 본문 상자를 처리하지 않아
   영어 플레이버가 그대로 보입니다. 이런 카드는 플레이버를 번역하는 것을 권장합니다.
8. 01027 Focused Rage: 인쇄된 플레이버가 원본 데이터에 없는 경우이며, 필수 수정 대상이 아닙니다. 이미 넣은 번역 플레이버는 3번에 따라 유지합니다.

### 0-8. 기본 세트 최종 보완 결정 (2026-12-09 사용자 확정, UI 4-3-5a 후속)

1. **Wakanda → 와칸다, Wakanda Forever! → 와칸다 포에버!** 고유 지명 영어 유지 원칙의 예외입니다.
   카드 제목, 특성(`TRAIT_WAKANDA`), 효과 본문, 플레이버, UI 목록 등 한국어 표시 전체에 적용합니다.
   영어 원본 데이터와 카드 ID는 바꾸지 않습니다. (Kree, Avengers 맨션 등 다른 고유명사는 L절 그대로)
2. **Black Panther**는 영어 원문 유지. 줄바꿈으로 "Black"과 "Panther"가 갈라지지 않도록, 본문 `[[Black Panther]]`의
   공백은 줄바꿈 없는 공백(U+00A0)으로 씁니다(01043a~d). 오버레이는 이 공백에서 줄을 바꾸지 않고 보통 공백으로 그립니다.
3. **플레이버 생략 허용 (모든 카드, 사용자 추가 승인 불필요):** 플레이버가 규칙 본문 글자 크기 감소, 잘림·겹침,
   불필요하게 넓은 덮개, 일러스트 손상, 가독성 저하를 일으키면 생략할 수 있습니다.
   - 우선순위: **규칙 정확성 > 가독성 > 원본 디자인 보존 > 플레이버**
   - 생략은 카드 이미지에서만: `card_data_ko.json` 항목에 `"card_flavor_omitted": "<사유>"`를 넣고 `flavor`는 남겨 둡니다
     (주요 음모 플레이버는 시나리오 설명 등 다른 화면에서 쓰임). 영어 원본 데이터는 지우지 않습니다.
   - 생략한 카드 ID와 사유는 이 항목과 `docs/localization/pack_status_ko.json`(`flavor_omitted`)에 기록합니다.
   - 실제 규칙·효과를 설명하는 문장(구성, 게임 준비, 공개 시 효과 등)은 플레이버가 아니므로 생략하지 않습니다.
4. **01043a~d 와칸다 포에버! 괄호 설명 생략 (이 카드에 한정한 사용자 지정 예외):**
   "(Resolving each ability is a step in this sequence.)"의 한국어 "(각 능력의 처리는 이 시퀀스의 한 스텝입니다.)"를
   한국어 카드 본문에서 뺍니다. 실제 효과 처리 순서와 엔진 동작은 바꾸지 않습니다. 01046~01049의 "시퀀스의 마지막 스텝" 문구는 그대로입니다.

### 0-7. 대량 한글화 전 최종 확정 (2026-12-09 사용자 확정, UI 4-3-4b)

사용자가 [LOCALIZATION_TERM_REVIEW.md](../LOCALIZATION_TERM_REVIEW.md)의 권장안을 승인한 결과입니다. 공식 한국어판 용어와 대조한 것은 아니며,
이 프로젝트의 번역 기준입니다. 실제 데이터 반영은 UI 4-3-6(UI 키), UI 4-3-5(카드 데이터)에서 합니다.
이 절과 다른 절이 다르면 이 절을 따릅니다.

#### A. 기존 확정 유지 (다시 검토하지 않음)

| 영어 | 한국어 | 쓰지 않는 말 |
|---|---|---|
| Hero / Villain | 히어로 / 악당 | 영웅(카드 유형으로), 빌런 |
| Alter-Ego | 일상 | 얼터에고, 얼터 에고 |
| Hero Form / Alter-Ego Form | 히어로 형태 / 일상 형태 | |
| Hero Action / Alter-Ego Action | 히어로 행동 / 일상 행동 | |
| Hero Response / Alter-Ego Response | 히어로 반응 / 일상 반응 | |
| Hero Interrupt / Alter-Ego Interrupt | 히어로 난입 / 일상 난입 | |
| Response / Interrupt | 반응 / 난입 | 대응, 끼어들기 |
| Forced Response / Forced Interrupt | 강제 반응 / 강제 난입 | |
| Guard | 경호 | 호위 |
| Side Scheme | 부가 음모 | 사이드 음모 |
| Protection (성향) | 수호 | 보호 |
| Overkill / Excess Damage | 압도 / 초과 피해 | 서로 다른 개념: 한 말로 묶지 않음 |
| Quickstrike / Surge | 속공 / 쇄도 | |

그 밖에 0-1~0-6절, A-1절의 확정 용어도 그대로입니다.

#### B. 새로 확정한 규칙 용어

| 영어 | 한국어 | 비고 |
|---|---|---|
| Action | 행동 | 능력 유형 |
| Resource (능력) | 자원 | |
| Hero Resource | 히어로 자원 | |
| When Defeated | 격파 시 | When Revealed(공개 시)와 같은 형식 |
| Setup | 게임 준비 | UI 설정과 혼동 방지 |
| Contents | 구성 | 주요 음모 하단 |
| Boost | 부스트 | |
| Special | 특수 | |
| Toughness (키워드) / tough (상태 카드) | 강인 / 강인함 | 구분 유지 |
| Retaliate X | 보복 X | |
| Uses (X counters) | 사용 (해당 카운터 X개) | 예: 사용 (자원 카운터 3개) |
| Give to the X player. | X 플레이어에게 줍니다. | 의무 카드 |
| Hazard / Acceleration / Crisis | 위험 / 가속 / 위기 | 음모 아이콘 |
| Event / Support / Upgrade | 이벤트 / 지원 / 강화 | 카드 유형 |
| Ally | 동료 | 카드 유형. friendly(아군)와 구분 |
| Hit Points | 체력 | |
| Power (THW·ATK 등을 묶어 부를 때) | 능력치 | |
| Player Side Scheme | 플레이어 부가 음모 | 카드 유형 |
| Environment | 환경 | 카드 유형 |
| Leader | 리더 | 카드 유형. 성향 Leadership(통솔)과 구분 |
| Evidence - Means / Motive / Opportunity | 증거 - 수단 / 증거 - 동기 / 증거 - 기회 | 카드 유형 |

#### C. 새로 확정한 키워드

| 영어 | 한국어 | 영어 | 한국어 |
|---|---|---|---|
| Victory X | 승점 X | Team-Up | 팀업 |
| Permanent | 영구 | Patrol | 순찰 |
| Hinder X | 방해 X | Incite X | 선동 X |
| Villainous | 악랄함 | Requirement | 요구 조건 |
| Aerial | 공중 | Peril | 위험천만 |
| Steady | 불굴 | Linked | 연결 |
| Stalwart | 확고함 | Piercing | 관통 |
| Teamwork | 팀워크 | Ranged | 원거리 |
| Restricted | 제한 | | |

Steady(불굴)와 Stalwart(확고함)는 서로 다른 키워드라 구분합니다. Peril(위험천만)은 음모 아이콘 Hazard(위험)와 다른 말입니다.

#### D. 이름 정책

- **영어 유지:** 캐릭터, 인물, 부제(본명), 종족, 지명, 고유 아이템, 조직 이름.
  예: Asgard, Genosha, Limbo, Titan, Badoon, Inhuman, Skrull, Kree, Chitauri, Celestial, Neyaphem, Leviatron, Sentinel, Adaptoid,
  Infinity Stone, Phoenix.
- **예외:** Hero for Hire → 용병 히어로, Milano Mod → Milano 개조, 그리고 0-3·0-5절의 기존 예외.
- **팀 이름 특성 10개 영어 유지:** Guardian, Champion, Web-Warrior, Horsemen, Elder, Infinite, Inheritor, Space Knight, Guild, Posse.
  0-5절의 31개도 그대로입니다.
- 같은 이름은 카드 제목, 특성, 본문, UI에서 같은 표기를 씁니다.

#### E. 일반 특성 번역

| 영어 | 한국어 | 영어 | 한국어 | 영어 | 한국어 |
|---|---|---|---|---|---|
| Mutant | 뮤턴트 | Enhanced | 증강 | Shapeshifter | 변신 능력자 |
| Vehicle | 탈것 | Prelate | 고위 사제 | Biomorph | 생체 변형 |
| Mystic | 신비술사 | Board Member | 이사회 임원 | Cyberpath | 사이버패스 |
| Preparation | 대비 | Finished | 완료 | Setting | 배경 |
| Underling | 부하 | Mutate | 변이체 | High / Low | 높음 / 낮음 |
| Captive | 포로 | Completed | 달성 | Psi-Energy | 사이 에너지 |
| Cartoon | 카툰 | Overseer | 감독관 | Unmasked | 정체 노출 |
| Creature | 생물 | Influenced | 영향받음 | Confident | 자신만만 |
| Temporal | 시간 | Shapeshift | 변신 | Dance | 춤 |
| Desperate | 필사적 | Quiet | 고요 | Restrained | 억제됨 |
| Ringing | 울림 | Scoundrel | 불한당 | Standard Mode Only | 표준 모드 전용 |
| Unleashed | 해방됨 | | | | |

용어 검토서 §4의 나머지 권장도 이 절의 원칙과 맞는 범위에서 승인입니다(종족·지명·고유 아이템은 D의 영어 유지).

#### F. 카드 제목

| 제목 | 유형 |
|---|---|
| **한국어** | 이벤트, 강화, 지원, 자원, 플레이어 부가 음모 |
| **영어 유지** | 히어로, 일상, 동료, 악당, 하수인, 배신, 부착물, 주요 음모, 부가 음모, 의무, 환경, 리더, 증거 |
| **숙적(Nemesis) 카드** | 위의 조우 카드 정책을 따름(유형 기준) |

- 같은 카드의 이름은 카드 이미지, 다른 카드 본문의 참조, 덱 편집기, 덱 선택, 컬렉션, 전투 기록, 검색에서 같아야 합니다.
- 카드 ID와 규칙 데이터(영어 이름)는 바꾸지 않습니다. 한국어 이름은 `card_data_ko.json`의 `Name`에만 둡니다.
- 재판(재수록) 카드는 원본과 영어 이름·부제·유형이 같으면 UI에서 원본의 한국어 이름을 씁니다(F절, `KoreanCardOverlay.korean_name_source_id()`).

#### G. 문장 기준

- may / must / then / instead / each / up to / choose / reveal / discard의 뜻을 보존합니다.
  (예: may → "~할 수 있습니다", up to X → "최대 X", instead → "대신")
- 비용과 효과(→ 앞뒤), 선택과 강제, 조건과 결과를 구분해서 옮깁니다.
- 원문의 강조(굵게·기울임), 아이콘, 문단 구분, 능력 유형, 숫자를 유지합니다.
- 플레이버는 그 카드에 **실제로 인쇄된** 문구를 따릅니다. 재판이 다른 플레이버를 인쇄했으면 원본 번역을 쓰지 않습니다(45018, F절).

#### H. 문맥 확인이 필요한 것 (확정하지 않음)

| 항목 | 확인한 사실 | 남은 판단 |
|---|---|---|
| 특성 `New` (49033 Surge, 49034 Anole, 49035 Bling!, 49036 Indra) | 네 장 모두 특성이 `New. X-Men.`이고 본문은 `Linked (New Recruits)`. New X-Men 계열 학생들 | 팀 이름(New X-Men)의 일부로 보고 **영어 유지**할지, "신입" 같은 일반어로 옮길지 사용자 결정 필요. 결정 전에는 번역하지 않음 |
| 특성 Enhanced, Finished, Cyberpath, Unmasked, Desperate, Ringing, Unleashed, High | 번역은 확정(E). 이 특성이 붙은 카드는 로컬 카드 데이터(`Sets/`)에 없음 | 해당 팩 카드가 들어오면 실제 문맥에서 번역이 맞는지 확인 |
| UI 키 `Expert (only interruptions)` | 코드 확인(`Announcer.gd`): expert 단계는 스택 알림 창을 모두 끄고, 엔진이 플레이어에게 **반응·난입 사용 기회를 묻는 창**만 남김. 카드 키워드 Interrupt(난입)만 뜻하는 것이 아님 | 승인된 "숙련 (난입만)"은 반응 기회도 포함한다는 점이 드러나지 않음. 대안 예: "숙련 (사용 기회만)", "숙련 (선택 요청만)". UI 4-3-6 반영 전에 사용자 확인 필요 |
| 01091 "어벤저스 맨션", UI `1 Damage on Avengers Tower` "어벤저스 타워" | D절 22번 미해결 항목 | **UI 4-3-5a에서 처리:** "Avengers 맨션", "Avengers 타워에 피해 1" (L절) |
| 21130 Mind Stone 플레이버 | 인쇄된 플레이버가 카드 데이터에 없음 | 번역 시 이미지에서 읽어 한국어 항목에 넣을지 결정(넣지 않으면 영어 플레이버는 가려지고 한국어 플레이버는 그리지 않음) |

#### I. UI 키 정정 (UI 4-3-6에서 반영, 이번에는 기록만)

| UI 키 | 현재 | 확정 |
|---|---|---|
| `Villain Phase` | 빌런 페이즈 | 악당 페이즈 |
| `Villain: When Revealed` | 빌런 – 공개 시 효과 | 악당 – 공개 시 효과 |
| `Alter Ego` | 얼터 에고 | 일상 |
| `Search heroes (name, alter ego)` | 히어로 검색 (이름, 얼터 에고) | 히어로 검색 (이름, 일상 이름) |
| `Ally cards played` | 사용한 아군 카드 | 사용한 동료 카드 |
| `Player Side Scheme` | ~~플레이어 사이드 음모~~ | 플레이어 부가 음모 — **2026-12-13 CSV 반영 완료**(UI 4-3-5c Batch 3) |
| `Expert (only interruptions)` | 숙련 (끼어들기만) | 숙련 (난입만) — H의 확인 결과를 보고 최종 결정 |

### 0-9. Batch 1 확정 용어 (2026-12-10 사용자 확정, UI 4-3-5c)

확장 팩 Batch 1(gob ~ gam, 15개 팩)에서 쓴 용어를 사용자가 확정했습니다. 이 절과 다른 절이 다르면 이 절을 따릅니다.
(자세한 적용 카드: `_ui_reference/localization/batch_01/terms_new.md`)

#### A. 사용자 결정

| 영어 | 한국어 | 비고 |
|---|---|---|
| Peril | 위험천만 | 0-7 C와 같음 |
| Crisis (음모 아이콘) | 위기 | 본문: "위기 아이콘" (04008, 15012) |
| SCH (능력치) | 음모 | **2026-12-13 사용자 재결정**(Batch 2 지시): "음모력"이 아니라 "음모"("음모 +X로 음모를 꾸밉니다", "음모가 가장 높은 적"). 카드 유형·행동과는 문맥으로 구분. Batch 1에서 "음모력"으로 바꾼 10면(승인 6: 02029, 04086, 08026, 16124, 16126, 16148 / 미승인 4: 04116, 16080a, 16081a, 16116)은 승인 이미지를 바꾸지 않으려고 그대로 두고 UI 4-3-5d에서 통일 → **2026-12-14 UI 4-3-5d에서 10면 모두 "음모"로 통일**("음모력이" → "음모가"). 승인 6면은 재검수 대상 |
| Goblin (특성) | Goblin | 영어 유지 |
| Invocation (특성·덱) | 영창 | "영창 덱", UI "영창 버리기" |
| Technique (특성) | 기교 | 최종 확정. 이전 "과학" 대체. UI "기교 카드 2장 버리기" |
| Skill (특성) | 기술 | 기존 유지. Technique(기교)와 구분 |
| Olympus | Olympus | 지명 영어 유지 |
| Element Gun | 원소 총 | 제목·본문 같음 |
| Unit Cost X | 단위 비용 X | 캠페인 The Market |
| Victory Display | 승점 영역 | "승점 영역에 추가합니다" |
| Consequential Damage | 후속 피해 | |

#### B. 그 밖에 Batch 1에서 쓰고 유지한 용어

| 영어 | 한국어 | 영어 | 한국어 |
|---|---|---|---|
| When Completed | 완료 시 | indirect damage | 간접 피해 |
| boost icon | 부스트 아이콘 | facedown boost card | 뒷면 부스트 카드 |
| deal (a facedown encounter card) | 배분 | in player order | 플레이어 순서대로 |
| villain's stage number | 악당의 단계 번호 | First Player Action | 첫 번째 플레이어 행동 |
| Charge Up | 충전 | side-scheme deck | 부가 음모 덱 |
| undefended attack | 방어받지 않은 공격 | hero-specific ally | 히어로 전용 동료 |
| hit point dial | 체력 다이얼 | campaign log | 캠페인 기록 |
| When Revealed (Alter-Ego) / (Hero) | 공개 시 (일상) / 공개 시 (히어로) | Standard / Expert Mode Only | 표준 / 전문가 모드 전용 |

카운터: infamy 악명, madness 광기, ammo 탄약, delay 지연, test 실험, time 시간, mental 정신, reflex 반사, energy 에너지, physical 물리, glory 영광,
mystic 신비, medical 의료, size 크기, barrage 포격, evasion 회피, fury 분노, poison 독, growth 성장, charge 충전.

이름: 조우 세트·장소·고유 물건 이름은 영어 유지(Experimental Weapons 덱, The Collection, Badoon Ship, Power Stone, Nebula's Ship, Milano, Quinjet, Godslayer, Bad Boy, Knowhere, C.I.T.T.).

#### C. Batch 1에서 translation.ko.csv에 넣은 특성 (46개)

- 영어 유지: Asgard, Guardian, Badoon, Goblin, Elder, Champion, Inhuman, X-Factor, Accuser Corps, Olympus, Brotherhood of Mutants, Leviatron, Infinity Stone, Nova Corps
- 번역: Vehicle 탈것, Spell 주문, Preparation 대비, Mystic 신비술사, Milano Mod Milano 개조, Giant 거인, Artifact 유물, Arrow 화살, Captive 포로,
  Invocation 영창, Technique 기교, Title 칭호, Experimental 실험용, Tiny 소형, Outlaw 무법자, Businessman 사업가, Mutate 변이체, Robot 로봇,
  Civilian 민간인, Wounded 부상, Wood 나무, Ice 얼음, Stone 돌, Metal 금속, Bird 새, Scientist 과학자, Ants 개미, Illusion 환영,
  Bounty Hunter 현상금 사냥꾼, Ghost 유령, Creature 생물, Scoundrel 불한당
- 상태는 `missing_traits_ko.csv`에 "사용자 확정"으로 기록.

참고: "기교"는 카드 제목 04033 Finesse(기교)와 18001a Gamora 능력 이름 *Finesse*(기교)에도 쓰입니다. 특성 줄·`[[기교]]`(기울임)와 제목·능력 이름은 표기 위치가 달라 이번에는 바꾸지 않았습니다.

## A. 능력 유형·규칙 키워드

### A-1. 확정 번역

| 영어 | 한국어 | 분류 | 상태 | 사용 예 (카드 ID) |
|---|---|---|---|---|
| Response | 반응 | 능력 유형 | 확정 | 01019a, 01058, 01063, 01083 |
| Interrupt | 난입 | 능력 유형 | 확정 | 01001a, 01003, 01019b, 01085 |
| Forced Response | 강제 반응 | 능력 유형 | 확정 | 01002, 01084 |
| Forced Interrupt | 강제 난입 | 능력 유형 | 확정 | 01007, 01009, 01098, 01099 |
| Hero Action | 히어로 행동 | 능력 유형 | 확정 | 01005, 01060, 01087, 01093, 01100 |
| Hero Response | 히어로 반응 | 능력 유형 | 확정 | (아직 사용 카드 없음) |
| Hero Interrupt | 히어로 난입 | 능력 유형 | 확정 | 01004, 01061 |
| Alter-Ego Action | 일상 행동 | 능력 유형 | 확정 | 01006 |
| Alter-Ego Response | 일상 반응 | 능력 유형 | 확정 | (아직 사용 카드 없음) |
| Alter-Ego Interrupt | 일상 난입 | 능력 유형 | 확정 | (아직 사용 카드 없음) |
| When Revealed | 공개 시 | 능력 유형 | 확정 | 01104, 01166, 01169 외 14장 |
| When Revealed (Hero) / (Alter-Ego) | 공개 시 (히어로) / 공개 시 (일상) | 능력 유형 | 확정 | 01106, 01187, 01189 |
| Hero | 히어로 | 형태·카드 유형 | 확정 | 01001a 유형 태그, 01096 "각 히어로를" |
| Alter-Ego | 일상 | 형태·카드 유형 | 확정 | 01001b 유형 태그 |
| Hero Form | 히어로 형태 | 형태 | 확정 | 01009 "히어로 형태 전용" |
| Alter-Ego Form | 일상 형태 | 형태 | 확정 | 01165 "일상 형태로 뒤집을 수" |
| Main Scheme | 주요 음모 | 카드 유형 | 확정 | 01097a/b, 01110 |
| Side Scheme | 부가 음모 | 카드 유형 | 확정 | 01107, 01166 |
| Scheme | 음모 | 일반 규칙 | 확정 | 01063, 01064 "음모 하나에서" |
| Treachery | 배신 | 카드 유형 | 확정 | 01104 외 |
| Attachment | 부착물 | 카드 유형 | 확정 | 01098, 01099, 01100 |
| Obligation | 의무 | 카드 유형 | 확정 | 01165 |
| Minion | 하수인 | 카드 유형 | 확정 | 01101, 01167 |
| Villain | 악당 | 카드 유형 | 확정 | 01094~01096 |
| Quickstrike | 속공 | 키워드 | 확정 | 01167 |
| Surge | 쇄도 | 키워드 | 확정 | 01104, 01165, 01168 |
| Overkill | 압도 | 키워드 | 확정 | 01099 |

### A-2. 기존 데이터에서 확인한 능력·키워드 (2026-12-09 모두 사용자 확정, 0-7절 B)

| 영어 | 현재 한국어 | 분류 | 상태 | 사용 예 (카드 ID) |
|---|---|---|---|---|
| Action | 행동 | 능력 유형 | 사용자 확정(2026-12-09) | 01010a, 01064, 01086, 01091, 01092 |
| Resource (능력) | 자원 | 능력 유형 | 사용자 확정(2026-12-09) | 01001b |
| Hero Resource | 히어로 자원 | 능력 유형 | 사용자 확정(2026-12-09) | 01008 |
| When Defeated | 격파 시 | 능력 유형 | 사용자 확정(2026-12-09) | 01166 |
| Setup | 게임 준비 | 능력 유형 | 사용자 확정(2026-12-09) | 01040b, 01097a |
| Contents | 구성 | 주요 음모 문구 | 사용자 확정(2026-12-09) | 01097a |
| Boost | 부스트 | 능력 유형 | 사용자 확정(2026-12-09) | 01168 |
| Special | 특수 | 능력 유형 | 사용자 확정(2026-12-09) | `CardTemplate.gd` 능력 이름 표에만 있음 |
| Guard | **경호** (현재 데이터 01101은 "호위" — 전체 한글화 단계에서 경호로 통일 예정) | 키워드 | 사용자 확정(2026-12-08) | 01101 |
| Toughness | 강인 | 키워드 | 사용자 확정(2026-12-09) | 01096, 01102 |
| tough status card | 강인함 상태 카드 | 상태 카드 | 사용자 확정(2026-12-09) | 01096, 01105. 키워드 Toughness(강인)와 구분해서 씀 |
| Retaliate X | 보복 X | 키워드 | 사용자 확정(2026-12-09) | 01040a |
| Uses (X counters) | 사용 (해당 카운터 X개) | 키워드 | 사용자 확정(2026-12-09) | 01008, 01064 |
| Give to the X player. | X 플레이어에게 줍니다. | 의무 카드 문구 | 사용자 확정(2026-12-09) | 01165 |
| Hazard / Acceleration / Crisis Icon | 위험 아이콘 / 가속 아이콘 / 위기 아이콘 | 음모 아이콘 | 사용자 확정(2026-12-09) | 01107 / 01109 / 01108 |

`CardTemplate.gd`의 한국어 능력 이름 표는 카드 데이터의 굵은 능력 이름과 정확히 같아야 합니다(능력 텍스트를 따로 보여주는 패널이 이 이름으로 한국어 텍스트를 찾음).
능력 유형 번역을 바꿀 때는 `card_data_ko.json`과 이 표를 함께 바꿉니다.

### A-3. 아직 번역하지 않은 주요 키워드 (기본 게임 원문 등장 면 수)

2026-12-09 모두 **사용자 확정**(0-7절 C): Victory X 승점 X, Permanent 영구, Hinder X 방해 X, Villainous 악랄함, Aerial 공중,
Steady 불굴, Stalwart 확고함, Teamwork 팀워크, Restricted 제한, Team-Up 팀업, Patrol 순찰, Incite X 선동 X, Requirement 요구 조건,
Peril 위험천만, Linked 연결, Piercing 관통, Ranged 원거리. 아래 표의 등장 면 수는 참고용입니다.

| 영어 | 등장 면 | 비고 |
|---|---|---|
| Victory X | 102 | |
| Permanent | 83 | |
| Hinder X | 81 | |
| Villainous | 49 | |
| Aerial | 37 | 같은 이름의 특성 TRAIT_AERIAL이 이미 "공중"이므로 맞출 것 |
| Steady / Stalwart | 30 / 23 | 상태 카드 면역 계열. 둘을 구분할 것 |
| Teamwork (X) | 30 | |
| Restricted | 29 | |
| Team-Up | 25 | |
| Patrol | 24 | 기존 UI "Patrol" → "순찰" |
| Incite X | 17 | |
| Requirement | 10 | |
| Peril | 9 | |
| Linked | 8 | |
| Piercing / Ranged | 0 / 2 | |

## B. 인물 이름 표기 정책 (확정)

- 모든 캐릭터·인물 이름은 영어 원문 그대로 씁니다.
  예: Spider-Man, Peter Parker, She-Hulk, Jennifer Walters, Nick Fury, Mockingbird, Rhino, Vulture, Aunt May.
- 적용 범위: 카드 제목, `Name` 필드, 효과 텍스트, 플레이버, 인용 출처, 다른 카드를 가리키는 문장, UI 문구.
- 인물 이름 뒤의 조사는 영어 이름의 발음에 맞춥니다: Black Cat**을**, Daredevil**이**, Aunt May**를**, Spider-Man**이**, Rhino**가**.
- 카드의 한국어 `Name`이 영어 이름(또는 부제를 뺀 이름)과 같으면, 오버레이는 인쇄된 원래 제목을 그대로 둡니다(`KoreanCardOverlay.compute_plan()`).
  인물 카드는 `Name`에 영어 이름을 그대로 넣습니다.
- 인물 이름이 아닌 일반 카드 제목은 한국어로 번역합니다. 예: 01004 강화된 거미 감각, 01063 심문실, 01091 Avengers 맨션.
- 조우 카드(악당, 하수인, 배신, 부착물, 음모, 의무)의 제목은 템플릿 정책상 인쇄된 영어를 그대로 둡니다.
  본문에서 다른 카드를 가리킬 때도 영어 카드 이름을 씁니다. 예: 01099 "Charge를 버립니다", 01165 "Eviction Notice를".
- 인물 이름 특성(예: Black Panther)도 영어로 둡니다. 01040b 본문 `[[Black Panther]]`가 기준입니다.
- 카드 이름·고유명사를 가리킬 때(Morlock, Phoenix Force 등)는 UI 문구에서도 영어로 둡니다(사용자 확정).
- 팀·조직·단체 이름도 영어 원문 그대로 씁니다(0-5절, 사용자 확정). 예: S.H.I.E.L.D., X-Men, X-Force, X-Factor, Hydra, Avenger, A.I.M.
  예외는 Hero for Hire(용병 히어로)입니다. 지명(와칸다 등), 종족, 일반 직업·역할, 카드 제목은 각자의 기존 정책을 따릅니다.

## C. 카드 유형·일반 규칙 용어

### C-1. 카드 유형 (`translation.ko.csv`)

| 영어 | 한국어 | 상태 |
|---|---|---|
| Ally | 동료 | 사용자 확정(2026-12-09) |
| Event | 이벤트 | 사용자 확정(2026-12-09) |
| Support | 지원 | 사용자 확정(2026-12-09) |
| Upgrade | 강화 | 사용자 확정(2026-12-09) |
| Resource | 자원 | 사용자 확정(2026-12-09) |
| Hero / Alter-Ego | 히어로 / 일상 | 확정 |
| Villain / Minion | 악당 / 하수인 | 확정 |
| Main Scheme / Side Scheme | 주요 음모 / 부가 음모 | 확정 |
| Treachery / Attachment / Obligation | 배신 / 부착물 / 의무 | 확정 |
| Environment | 환경 (CSV에 아직 없음) | 사용자 확정(2026-12-09) |
| Player Side Scheme | 플레이어 부가 음모 (CSV 반영 완료: UI 4-3-5c Batch 3, 2026-12-13 — 이전 값 "플레이어 사이드 음모". UI 4-3-6 예정 작업에서 제외) | 사용자 확정(2026-12-09) |
| Leader | 리더 (CSV에 아직 없음) | 사용자 확정(2026-12-09) |
| Evidence - Means / Motive / Opportunity | 증거 - 수단 / 증거 - 동기 / 증거 - 기회 (CSV에 아직 없음) | 사용자 확정(2026-12-09) |

### C-2. 일반 규칙 용어 (카드 데이터에서 사용 중)

0절에서 사용자 확정한 용어는 그 표기를 따릅니다(2026-11-30 기준 카드 데이터도 모두 확정 표기로 수정됨, D절).
나머지는 **검토 필요**입니다(공식 번역 대조 전).

| 영어 | 한국어 | 사용 예 (카드 ID) |
|---|---|---|
| damage / deal X damage / take damage | 피해 / 피해 X를 줍니다(사용자 확정) / 피해를 받습니다 | 01005, 01003, 01061 |
| heal | **치유**(사용자 확정) | 01006, 01010a, 01086, 01104, 01051, 01164 |
| recover (REC) | **회복**(사용자 확정) | UI `recover` |
| deal (조우 카드) / assign | **배분** / **배정**(사용자 확정) | 01107 / 01111 |
| threat / place / remove | 위협 / 놓습니다 / 제거합니다 | 01063, 01107, 01186 |
| exhaust / ready | 소진 / 준비 | 01006, 01093 |
| discard / discard pile | 버립니다 / 버림 더미 | 01002, 01190 |
| draw | 뽑습니다 | 01001a |
| hand / hand size | 손패 / 손패 크기 | 01029a, 01165 |
| deck / encounter deck | 덱 / 조우 덱 | 01004, 01095 |
| encounter set / modular / standard | 조우 세트 / 모듈 조우 세트 / **표준 조우 세트**(사용자 확정) | 01097a, 01190 |
| set aside | 따로 빼 둔 | 01190 |
| nemesis | 숙적 | 01190 |
| engaged | 교전 | 01101, 01167, 01189 |
| defeat | 격파 | 01007, 01063 |
| thwart / attack / defense | 저지 / 공격 / 방어 | 01060, 01005, 01003 |
| scheme (악당이 음모를 꾸밈) | 음모를 꾸밉니다 | 01085, 01186 |
| resource / generate / spend / pay | 자원 / 생성 / 소비 / 지불 | 01001b, 01093, 01062 |
| activation | 활성화 | 01168 |
| friendly character / enemy / character | 아군 캐릭터 / 적 / 캐릭터 | 01168, 01058, 01086 |
| stun / confused | 기절 / 혼란 | 01096, 01112 |
| attach | 부착합니다 | 01007, 01098 |
| control / under any player's control | **통제**(사용자 확정) / 원하는 플레이어의 통제하에 냅니다 | 01029a, 01065, 01099, 01188 |
| flip / change form | 뒤집습니다 / (이 형태로) 전환 | 01165 / 01019a |
| counter | 카운터 | 01008, 01064 |
| at random / facedown / owner | 무작위로 / 뒷면으로 / 소유자 | 01165, 01166 |
| cancel / prevent / remove from the game | 취소 / 방지 / 게임에서 제거 | 01004, 01003, 01165 |
| reveal / shuffle | 공개 / 섞습니다 | 01095, 01190 |
| lose the game | 게임에서 패배합니다 | 01097b |
| stage / phase | **단계** / **페이즈**(사용자 확정) | stage: 01097a "1B 단계", 01097b / phase: 01092, 01107, 01109 |
| expert mode | 전문가 모드 | 01097a |
| Max N per deck / per player / per enemy | 덱당 최대 N장 / 플레이어당 최대 1장 / 적당 최대 1장 | 01088, 01063, 01009 |
| Limit once per round. | 라운드당 1회 제한. | 01001b, 01010a |
| aspect | 용맹 / 정의 / 통솔 / 수호 / 기본 (사용자 확정, 0-1) | 01062 "정의 <i>(노란색)</i>", 01055 "용맹 <i>(빨간색)</i>" |

## D. 기존 번역과의 충돌 목록 — 처리 결과 (2026-11-30)

1~17번은 2026-11-30 사용자 확정(0-1~0-4절), 18~22번은 같은 날 확정된 팀·조직 이름 원칙(0-5절)에서 나온 항목입니다.
1~21번은 같은 날 실제 게임 번역 파일(`Lang/card_data_ko.json`, `Lang/translation.ko.csv`)에서 수정했습니다.

| # | 영어 | 확정 기준 | 처리 | 수정 위치 |
|---|---|---|---|---|
| 1 | heal | 치유 | 해결 | 카드 01006, 01010a, 01086, 01104 ("회복" → "치유"). UI `Heal*`는 원래 맞음 |
| 2 | Overkill / excess damage | 압도 / 초과 피해 | 해결 | csv `+1 Boost Card & overkill`, `+2 ATK & Overkill` ("초과 피해" → "압도") |
| 3 | control | 통제 | 해결 | csv `Discard a card you control` ("조종하는" → "통제하는"). `Mind Control`, `Phase Control`은 이름이라 그대로 |
| 4 | deal(조우 카드) / deal(피해) / assign | 배분 / 피해를 주다 / 배정 | 해결 | 카드 01107 ("분배" → "배분") |
| 5 | recover | 회복 | 해당 없음 | 1번 수정으로 heal과 구분됨 |
| 6 | stage / phase | 단계 / 페이즈 | 해결 | 카드 01107, 01109 ("악당 단계" → "악당 페이즈"), 01092 ("이번 단계에" → "이번 페이즈에") |
| 7 | Hero for Hire | 용병 히어로 | 해결 | csv `TRAIT_HERO_FOR_HIRE` ("고용 영웅" → "용병 히어로") |
| 8 | S.H.I.E.L.D. | S.H.I.E.L.D. | 해결 | csv `TRAIT_SHIELD` ("쉴드" → "S.H.I.E.L.D."). 마침표 중복은 오버레이 코드에서 해결 |
| 9 | X-Men | X-Men | 해당 없음 | UI는 원래 영어. `TRAIT_X_MEN`은 해당 카드 작업 때 "X-Men"으로 추가 |
| 10 | Skill / Technique | 기술 / 기교 (2026-12-10 "과학"에서 변경, 0-9절) | 해결 | csv `Lose Technique`, `Flip then lose Technique` ("기술 카드" → "과학 카드"). 뒤의 키는 이번에 새로 찾음 |
| 11 | Fetch | 찾기 | 해결 | csv `Fetch Ally`, `Fetch Support` ("가져오기" → "찾기"). Fetch Ally/Support/Marauder/Weapon이 같은 동작(`move_card_to_board`)임을 효과 스크립트로 확인 |
| 12 | 인용 출처 서식 | 원문과 같은 `—Name` | 해결 | 카드 01003, 01004, 01005, 01060, 01063, 01086, 01091, 01092 |
| 13 | 특성 참조 서식 | 굵은 글씨 추가 금지 | 해결 | 카드 01029a (`<b>[[테크]]</b>` → `[[테크]]`) |
| 14 | 카드·고유명사 참조 | 영어 유지 | 해결 | csv `Deal 1 Damage to Morlock`, `2 Power counters on Phoenix Force` |
| 15 | Standard / Basic | 표준 / 기본 | 해결 | 카드 01097a ("기본 조우 세트" → "표준 조우 세트") |
| 16 | 조우 카드 제목 | 영어 유지 | 해결 | 카드 01097a, 01097b, 01098의 한국어 `Name` 삭제(인쇄된 영어 제목, 게임 데이터의 영어 이름 사용) |
| 17 | 성향 이름 | 용맹 / 정의 / 통솔 / 수호 / 기본 | 해결 | 01062 "정의" 유지, 01055 "용맹" 적용 |
| 18 | Hydra (특성·본문) | Hydra | 해결 | csv `TRAIT_HYDRA`, 카드 01101·01109 플레이버 ("히드라" → "Hydra") |
| 19 | Hydra (UI) | Hydra | 해결 | csv `Hydra Attack` ("Hydra의 공격") |
| 20 | Avenger (특성) | Avenger | 해결 | csv `TRAIT_AVENGER` ("어벤저" → "Avenger") |
| 21 | 팀 이름 UI 문구 | Black Order, Marauder (23개 확정에 포함) | 해결 | csv `Black Order Attack`, `Each Marauder Minion Activates`, `Fetch Marauder`, `Put Marauder in play` |
| 22 | 팀 이름이 들어간 카드 제목·장소 이름 | 카드 제목 정책 / 고유명사 참조 정책으로 따로 판단 | **처리(UI 4-3-5a, L절)** | 카드 01091 제목·본문 "Avengers 맨션" / csv `1 Damage on Avengers Tower` "Avengers 타워에 피해 1" |

인물 이름을 한글로 번역한 카드 데이터는 없습니다. 능력 유형은 모든 카드가 A-1의 확정 표기를 따릅니다(`card_data_ko.json`과 `CardTemplate.gd`가 일치).

## E. 특성 (Traits)

- 번역 위치: `Lang/translation.ko.csv`의 `TRAIT_<키>` 항목. 키는 게임과 같은 방식으로 만듭니다.
  원문 특성을 `!`→`.`로 바꾸고 `. `로 나눈 뒤, 대문자로 바꾸고, 공백→`_`, `.` 제거, `-`→`_`.
  예: `S.H.I.E.L.D.` → `TRAIT_SHIELD`, `X-Men` → `TRAIT_X_MEN`, `Batroc's Brigade` → `TRAIT_BATROC'S_BRIGADE`.
- 카드의 특성 중 하나라도 키가 없으면, 그 카드의 특성 줄 전체가 영어로 남습니다(`KoreanCardOverlay._get_texts()`).
- 현재 `translation.ko.csv`에 있는 특성 28개:
  - 사용자 확정 5개(파일도 확정 표기): 기술(Skill), 용병 히어로(Hero for Hire), S.H.I.E.L.D.(S.H.I.E.L.D.), Hydra(Hydra), Avenger(Avenger)
  - 검토 필요 23개: 공중(Aerial), 공격(Attack), 초능력(Superpower), 방어(Defense), 저지(Thwart), 스파이(Spy),
    장소(Location), 아이템(Item), 테크(Tech), 천재(Genius), 군인(Soldier), 감마(Gamma), 변호사(Attorney), 와칸다(Wakanda, 지명 — 0-8절 예외), 왕(King),
    난폭자(Brute), 범죄자(Criminal), 갑옷(Armor), 무기(Weapon), 정예(Elite), 페르소나(Persona), 상태(Condition), 수호자(Defender)
- 미번역 특성: 기본 게임 **171개, 1202면**. 전체 목록과 제안은 [missing_traits_ko.csv](missing_traits_ko.csv)에 있습니다.
  - 상태별 개수: 사용자 확정 29개(팀·조직 28개 + 과학), 제안 80개, 검토 필요 61개, 정책상 영어 유지 1개(Black Panther)
- 베타 팩에만 나오는 미번역 특성 42개 (CSV에는 넣지 않음): ACROBATIC, AGENT_OF_ATLAS, AVATAR_OF_LOKI, BOOING_CROWD, BOUNTY,
  CHEERING_CROWD, CORNERED, CROSSFIRE'S_CREW, DARK_ELF, DEADPOOL_CORPS, DEFIANT, DEMON, DORA_MILAJE, ENCHANTMENT, ENTHRALLED,
  ESCAPED, ETERNAL, GIFT, HERO_POSITION, K'UN_LUN, LABOR, MAXIM, METAGAME, OVERPOWERING, POSSESSED, PROGRAM, SERPENT_SOCIETY,
  SHOW, SPINELESS, SPINNING, STOPPED, SYNERGY, TEMPTATION, THERAPIST, THESPIAN, TRAITOR, TROLL, VILLAIN_POSITION, WEREWOLF,
  WRECKING_CREW, YOUNG_AVENGER, ZOMBIE.

## F. 재판 카드 번역 정책

- 재판 카드는 원본 데이터의 `duplicate_of_code`로 원본 카드를 가리킵니다.
- **구현됨(UI 4-3-4, 4-3-4b):** 한국어 항목이 없는 재판 카드는 원본과 영어 `shortname`, `subname`, `type_code`, `text`, `flavor`, `traits`가
  모두 같을 때 원본의 한국어 항목을 씁니다(`KoreanCardOverlay.korean_source_id()`, 복사본을 만들지 않음).
- **인쇄 차이(UI 4-3-4b):** 카드 데이터에는 같게 들어 있지만 실제 인쇄가 다른 경우가 있습니다(45018은 Wolverine 플레이버를 인쇄했지만
  데이터는 원본 01070의 Carol Danvers 플레이버). 이런 차이는 [`Lang/card_print_differences.json`](../../Lang/card_print_differences.json)에
  기록합니다. `differs`에 필드가 있는 카드는 원본 번역을 쓰지 않으며, 자기 한국어 항목(그 인쇄의 플레이버 포함)이 생길 때까지
  생성·승인 대상이 아닙니다. 확인하지 않은 사실은 이 파일에 "unverified"로 적고, 문구를 추측해서 넣지 않습니다.
- 이름·본문·특성은 내용이 같을 때만 재사용합니다. 플레이버는 인쇄마다 다를 수 있으므로 인쇄 기준입니다.
  그림, 레이아웃, 카드 ID, 생성 이미지, 표시 승인은 카드마다 따로입니다(재판도 자기 이미지를 검수해 승인).
- **UI 이름:** 한국어 UI(덱 편집기, 검색, 덱 선택, 컬렉션, 카드 상세)는 `WCUtils.get_translated_property()`를 거칩니다.
  한국어 항목이 없는 재판은 영어 이름·부제·유형이 원본과 같으면 원본의 한국어 이름을 씁니다(`korean_name_source_id()`:
  플레이버 차이는 이름에 영향 없음). 이름 외의 속성은 위의 전체 비교(`korean_source_id()`)를 따릅니다. 다른 언어는 바뀌지 않습니다.
- 원본 번역이 아직 확정되지 않았으면 재판도 같이 보류합니다.

## G. 작업 운영 원칙

She-Hulk 기본 덱부터 모든 영웅·시나리오 한국어화에 적용합니다.

1. **사용자 확정 번역(0절)을 최우선으로 씁니다.** 그다음은 지침 확정(A-1)입니다. 확정된 번역은 이전 제안으로 되돌리지 않습니다.
2. 새 번역을 제안하기 전에 이 용어집과 `missing_traits_ko.csv`를 먼저 확인합니다.
3. 캐릭터·인물 이름은 영어로 유지합니다(B절). 카드·고유명사 참조(Morlock, Phoenix Force 등)도 영어로 둡니다.
4. 팀·조직·단체 이름은 영어 원문 그대로 씁니다(0-5절. 예외: Hero for Hire → 용병 히어로).
   원문의 대소문자, 하이픈, 구두점을 지키고, 지명·종족·일반 직업·카드 제목은 일괄 변경하지 않습니다.
   특성 번역값에는 원문 표기를 그대로 넣습니다(`S.H.I.E.L.D.`, `A.I.M.`: 오버레이가 마침표를 두 번 찍지 않음).
5. 원문이 같은 규칙 개념에는 같은 번역을 씁니다.
6. 서로 다른 규칙 개념은 같은 한국어로 묶지 않습니다(0-2: heal/recover, Overkill/excess damage, deal/assign, stage/phase, Standard/Basic, Skill/Technique).
   문장 속 일반 단어와 게임 규칙 키워드는 문맥으로 구분합니다(예: 플레이버의 "통제권"은 규칙 용어가 아님).
7. 아직 확정하지 않은 용어는 "제안" 또는 "검토 필요"로 표시합니다. 공식 번역이라고 단정하지 않습니다.
8. 새 번역 용어를 도입하면 이 문서(또는 CSV)를 같은 작업에서 갱신합니다.
9. `translation.ko.csv`에는 그 작업 단위에서 실제로 쓰는 카드의 특성만 추가합니다. 171개를 한꺼번에 넣지 않습니다.
10. 기존 번역과 충돌하면 먼저 보고하고, 지시에 따라 수정합니다(D절에 기록).
11. 능력 유형을 바꿀 때는 `card_data_ko.json`과 `CardTemplate.gd` 한국어 능력 이름 표를 함께 맞춥니다.
12. 게임 UI의 모든 영어를 번역하는 것이 목표가 아닙니다. 카드 효과와 규칙 설명을 먼저 합니다.
13. 카드 데이터에 없는 인쇄 문구(능력 꼬리표 등 게임에 영향을 주는 것)가 있으면 인쇄된 카드 기준으로 번역하고 H절에 기록합니다.
    오버레이가 인쇄된 영어를 지우므로, 데이터만 따르면 인쇄 문구가 사라집니다. 플레이버는 0-6절에 따라 생략할 수 있습니다.
14. 플레이버 텍스트는 번역 필수 대상이 아닙니다(0-6절). 효과·규칙 번역을 먼저 정확히 합니다.

## H. She-Hulk 작업에서 새로 쓴 용어 (2026-11-30)

모두 **검토 필요**입니다(공식 번역 대조 전). 기존 용례가 있으면 그것을 따랐습니다.

| 영어 | 한국어 | 사용 카드 | 근거·비고 |
|---|---|---|---|
| hit points | 체력 | 01162 "남은 체력", 01163 "인쇄된 체력이 가장 높은", "체력 +3" | |
| basic attack | 기본 공격 | 01024 | Basic 성향(기본)과는 다른 개념이지만 둘 다 "기본". 문맥으로 구분 |
| (using your ATK) | (당신의 공격 수치 사용) | 01024 | |
| +N ATK / +N THW | 공격 +N / 저지 +N | 01028, 01057 / 01065 | 01065 "저지 +1"과 같은 형식 |
| acceleration token | 가속 토큰 | 01160 | 기존 UI "Accelerate" → "가속 토큰 1개 놓기" |
| printed hand size | 인쇄된 손패 크기 | 01025 | |
| change your form (flip your identity card) | 형태를 전환합니다 (정체성 카드를 뒤집습니다) | 01025 | |
| damage you have sustained | 당신이 받은 피해 | 01021 | |
| attack counter | 공격 카운터 | 01056 | "사용 (… 카운터 N개)" 형식은 01008, 01064와 같음 |
| Give to the Jennifer Walters player. | Jennifer Walters 플레이어에게 줍니다. | 01160 | 01165와 같은 형식 |
| 카드 제목 | 감마 슬램, 그라운드 스톰프, 법률 실무, 원투 펀치, 이중 인격, 초인 법률 부서, 집중된 분노, 초인적인 힘, 끝까지 추격, 끈질긴 맹공, 어퍼컷, 용맹의 힘, 전술 팀, 전투 훈련 | 01021~01028, 01052~01057 | 인물 카드(Hellcat, Hulk, Tigra)는 영어. 조우 카드(01160~01164)는 영어 |

인쇄된 카드와 원본 데이터가 다른 곳 (인쇄 기준으로 번역):
- 01026 Superhuman Law Division: 인쇄 "Alter-Ego Action (thwart)", 데이터에는 "(thwart)" 없음 → "일상 행동 (저지)"
- 01027 Focused Rage: 인쇄된 플레이버가 데이터에 없음 → 플레이버 추가 ("Like Bruce, I thought I could control my power. My rage." —Jennifer Walters).
  0-6절 정책상 필수 수정은 아니며, 이미 넣은 번역은 유지
- 01167 Vulture(이전 작업): 데이터 "strong", 인쇄 "stronger"

## I. Iron Man 작업에서 새로 쓴 용어 (2026-11-30)

모두 **검토 필요**입니다(공식 번역 대조 전).

| 영어 | 한국어 | 사용 카드 | 근거·비고 |
|---|---|---|---|
| Aerial (특성 참조 `[[Aerial]]`) | [[공중]] 특성 | 01032, 01037, 01038, 01039 | 기존 `TRAIT_AERIAL` "공중"과 같게 |
| Tech (특성 참조 `[[Tech]]`) | [[테크]] 강화 카드 | 01034 | 01029a와 같게, 굵은 글씨 없음 |
| hit points (You get +N hit points) | 당신은 체력 +N을 얻습니다 | 01036, 01039 | H절 "체력"과 같게 |
| until the end of the phase | 페이즈가 끝날 때까지 | 01039 | phase = 페이즈(0-2절) |
| undefended attack | 방어받지 않은 공격 | 01173 | |
| topmost (card in discard pile) | 가장 위에 있는 | 01034 | |
| Retaliate N. | 보복 N. | 01172 | 인쇄 표기("Retaliate 1.")와 01040a에 맞춰 마침표 포함 |
| Give to the Tony Stark player. | Tony Stark 플레이어에게 줍니다. | 01170 | 01165, 01160과 같은 형식 |
| 카드 제목 | 리펄서 블라스트, 초음속 펀치, Stark 타워, 아크 원자로, 마크 V 아머, 마크 V 헬멧, 파워 건틀릿, 로켓 부츠 | 01031~01039 | 인물 카드(War Machine, Pepper Potts)는 영어. Stark 타워의 "Stark"은 인물 이름이라 영어 유지 |

인쇄된 카드와 원본 데이터가 다른 곳 (인쇄 기준):
- 01172 Whiplash: 인쇄된 특성 "CRIMINAL."이 데이터에 없음 → `card_data_ko.json`의 `traits` 항목에 "범죄자."를 넣음.
  오버레이는 원본 데이터에 특성이 없을 때만 이 항목을 씁니다(`KoreanCardOverlay._get_texts()`, 2026-11-30 추가).
- 01172 Whiplash: 데이터 "Retaliate 1", 인쇄 "Retaliate 1." → "보복 1."
- 01038 Powered Gauntlets: 플레이버가 데이터("Please, …")와 인쇄("Here, …")에서 다름. 플레이버라 0-6절에 따라 데이터 기준 번역 유지

카드 표시 방식 보완 (2026-11-30):
- 고유 카드(unique)의 제목 앞 별(✦)은 규칙 정보입니다. 제목을 한국어로 번역한 고유 카드도 별이 남아야 합니다.
  - 지원 카드: 인쇄된 별을 한국어 제목 앞으로 옮겨 그립니다(동료 카드와 같은 방식).
  - 세로 제목(강화 카드): 인쇄된 별을 가리지 않고 그대로 두며, 한국어 제목은 그 위에서 시작합니다.
  - 데이터에서 고유 카드(`is_unique`)인 경우에만 적용합니다.

## J. Black Panther 작업에서 새로 쓴 용어 (2026-11-30)

모두 **검토 필요**입니다(공식 번역 대조 전).

| 영어 | 한국어 | 사용 카드 | 근거·비고 |
|---|---|---|---|
| Special (능력 유형) | 특수 | 01043a~d, 01046~01049 | `CardTemplate.gd` 능력 이름 표의 "special": "특수"와 같음 |
| sequence / step | 시퀀스 / 스텝 | 01043a~d, 01046~01049 | "이것이 이 시퀀스의 마지막 스텝이라면". 규칙 용어라 음차 |
| Resolve ... in any order | 원하는 순서로 처리합니다 | 01043a~d | |
| (Play the "Wakanda Forever!" event to use this ability.) | (이 능력을 사용하려면 "와칸다 포에버!" 이벤트를 내야 합니다.) | 01046~01049 | 카드 제목 참조는 한국어 제목 그대로 |
| Move N damage from your hero to an enemy | 당신의 히어로의 피해 N을 적 하나에게 옮깁니다 | 01049 | |
| defends / defends against an enemy attack | 방어한 후 / 적의 공격을 방어한 후 | 01077, 01082 | |
| equal to your hero's ATK | 당신의 히어로의 공격 수치만큼 | 01077 | 01024 "공격 수치"와 같게 |
| +1 DEF | 방어 +1 | 01081 | |
| medical counter | 의료 카운터 | 01080 | 기존 UI 카운터 "medical" → "의료"와 같음 |
| friendly character | 아군 캐릭터 | 01080 | |
| cannot take damage from | ~로부터 피해를 받을 수 없습니다 | 01157 | |
| Surge. (reminder) | 쇄도. (이 카드가 처리된 후, 조우 카드 1장을 추가로 공개합니다.) | 01158 | 인쇄 표기(마침표 포함) 기준 |
| boost icons | 부스트 아이콘 | 01159 | |
| Give to the T'Challa player. | T'Challa 플레이어에게 줍니다. | 01155 | 01165, 01160, 01170과 같은 형식 |
| 카드 제목 | 선조의 지혜, 와칸다 포에버!, 비브라늄, 황금 도시, 에너지 단검, 팬서 클로, 전술 천재, 비브라늄 슈트, 카운터 펀치, 내 뒤로 물러서!, 수호의 힘, 의료 팀, 방탄 조끼, 불굴 | | 인물 카드(Shuri, Black Widow, Luke Cage)는 영어. 조우 카드는 영어 |

특성 (`translation.ko.csv`에 추가한 4개): Tactic → 전술, Black Panther → Black Panther(인물명 특성, 영어 유지), Assassin → 암살자, Mercenary → 용병.
CSV의 상태 열(제안 / 정책상 영어 유지)은 바꾸지 않았고 "현재 한국어 번역" 열과 비고만 갱신했습니다.

검토가 필요한 명칭 (임의로 확정하지 않음):
- **Wakanda / 와칸다:** "와칸다"(0-8절 사용자 확정 예외). UI 4-3-5a에서 한때 "Wakanda"로 바꿨다가 사용자 결정으로 되돌림
- **The Golden City / 황금 도시:** Wakanda의 수도를 가리키는 고유명사이지만 장소 카드 제목이라 한국어로 번역. 영어 유지 여부 검토 필요
- **Vibranium / 비브라늄:** 물질 이름. 일반 카드 제목 정책으로 음차
- **Bashenga, Power Man:** 플레이버 속 인물 이름이라 영어 유지
- **Black Panther (특성·카드 참조 `[[Black Panther]]`):** 인물명 특성이라 영어 유지(기존 01040b 기준)

인쇄된 카드와 원본 데이터가 다른 곳:
- 01158 Heart-Shaped Herb: 데이터 "Surge <i>(...)</i>", 인쇄 "Surge. (... card.)" → 인쇄 기준(마침표 포함)
- 01043a~d: 데이터 "a step in a sequence", 인쇄 "a step in this sequence" → 인쇄 기준("이 시퀀스")
- 01077: 데이터·인쇄 모두 문제 없음. 제목 인쇄는 "Counter-punch"(소문자 p)지만 번역 제목이라 영향 없음

카드 표시 방식 보완 (2026-11-30):
- 강화 카드 본문 영역을 y 385까지 넓힘(01046처럼 긴 본문의 마지막 줄 영어가 남던 문제). 하단 둥근 테두리는 프레임으로, 오른쪽 아래 히어로 아이콘은 `keep_out`으로 처리
- 지원 카드 고유 별: 별과 제목 사이 간격이 2인 카드(01045 The Golden City)도 감지하도록 `marker_min_gap` 옵션 추가(지원 카드만 2, 다른 유형은 기존 4)
- 자원 카드: 마지막 줄의 아래로 내려가는 글자(g, y)가 영역 아래로 나와 지워지지 않던 문제(01079 "(green)") → `frame_scan_bottom` 374

## K. Captain Marvel 작업에서 새로 쓴 용어 (2026-11-30)

모두 **검토 필요**입니다(공식 번역 대조 전). 기존 확정 번역(반응, 난입, 히어로 행동, 쇄도, 부스트 등)은 그대로 재사용했습니다.

| 영어 | 한국어 | 사용 카드 | 근거·비고 |
|---|---|---|---|
| confuse the villain | 악당을 혼란 상태로 만듭니다 | 01011 | 01112 "혼란 상태가 됩니다"와 같은 계열 |
| You are stunned. | 당신은 기절 상태가 됩니다. | 01175 | |
| prevent N of that damage | 그 피해 중 N을 방지합니다 | 01017 | 01019b "위협 중 1을 방지"와 같은 형식 |
| energy counter | 에너지 카운터 | 01018 | |
| arrow counter | 화살 카운터 | 01066 | 기존 UI 카운터 "arrow" → "화살" |
| choose THW or ATK ... gets +2 to the chosen power | 저지 또는 공격 중 하나를 선택 ... 선택한 능력치에 +2 | 01068 | power = 능력치 (검토 필요) |
| ally limit | 동료 한도 | 01073 | |
| Pay the printed cost of an ally | 동료 1장의 인쇄된 비용을 지불 | 01071 | |
| put ... into play under your control | 당신의 통제하에 게임에 냅니다 | 01071 | control = 통제 (사용자 확정) |
| Discard each [energy] resource from your hand | 당신의 손패에 있는 각 [energy] 자원을 버립니다 | 01179 | 인쇄된 [energy] 자원을 가진 카드를 버린다는 뜻. 직역 유지(검토 필요) |
| Give to the Carol Danvers player. | Carol Danvers 플레이어에게 줍니다. | 01175 | 기존 의무 카드와 같은 형식 |
| 카드 제목 | 위기 차단, 광자 폭발, 에너지 흡수, Alpha Flight 스테이션, Captain Marvel의 헬멧, 우주 비행, 에너지 채널, 준비 태세, 선두 지휘, 지원 요청, 통솔의 힘, 트리스켈리온, 사기 고양 | | 인물 카드(Spider-Woman, Hawkeye, Maria Hill, Vision)는 영어. 조우 카드는 영어 |

특성 (`translation.ko.csv`에 추가한 2개): Kree → 크리(종족, CSV 상태 "검토 필요" 그대로; UI 4-3-5a에서 "Kree"로 변경, L절), Android → 안드로이드(CSV 상태 "제안" 그대로).

검토가 필요한 명칭 (임의로 확정하지 않음):
- **Alpha Flight 스테이션:** Alpha Flight는 팀 이름이라 0-5절에 따라 영어, "Station"만 번역("Stark 타워"와 같은 방식)
- **트리스켈리온 (The Triskelion):** S.H.I.E.L.D. 본부 건물의 고유명사. 장소 카드 제목이라 음차(용어집에 선례 없음)
- **Captain Marvel의 헬멧:** 인물 이름 + 일반 명사
- **Kree:** ~~크리~~ → UI 4-3-5a에서 영어 "Kree"로 변경(L절). 특성과 플레이버(01176, 01179) 모두
- **사기 고양 (Inspired), 선두 지휘 (Lead from the Front), 준비 태세 (Get Ready), 지원 요청 (Make the Call):** 의역한 카드 제목

인쇄된 카드와 원본 데이터가 다른 곳 (인쇄 기준):
- 01014 Energy Absorption 플레이버 출처: 데이터 "—Carol Danvers", 인쇄 "—Captain Marvel"
- 01073 The Triskelion 플레이버: 데이터 "This they made it tall enough?", 인쇄 "Think they made it tall enough?"
- 01017 Cosmic Flight: 데이터 "(<i>defense</i>)", 인쇄는 일반 형식 → "<i>(방어)</i>"

카드별 예외 (`KoreanCardLayout.CARD_OVERRIDES`):
- **01176 The Psyche-Magnitron (숙적 부가 음모):** 인쇄된 플레이버와 효과 문단 사이 간격(5행)이 줄 간격(6~8행)보다 좁아
  두 문단이 하나로 감지됩니다. `printed_flavor_merged` 예외로 아이콘 위의 한 문단을 플레이버+효과로 보고 함께 가린 뒤
  한국어 플레이버와 효과를 다시 그립니다(2026-11-30 활성화). 좌표는 바꾸지 않았고, 다른 부가 음모의 감지 기준도 그대로입니다.

카드 표시 방식 보완 (2026-11-30):
- 이벤트 카드: 오른쪽 아래 히어로 아이콘(Captain Marvel의 가는 별 무늬, x 256+, y 363+)이 본문으로 잡혀 PARTIAL이 되던 문제 → `keep_out` 추가.
  그 결과 기존 01023, 01025는 아이콘 옆 줄이 좁아져 14pt 6줄로 다시 배치됨(잘림 없음, 비교 이미지로 확인)

## L. 기본 세트 전체 번역 (UI 4-3-5a, 2026-12-09)

기본 세트(core) 210면 전체가 `card_data_ko.json`에 들어 있습니다 (기존 151면 + 신규 59면).

### 변경한 기존 용어 (작업 지시서 §4 권장값 반영)

| 원문 | 이전 | 현재 | 위치 |
|---|---|---|---|
| Wakanda (지명·특성) | 와칸다 | ~~Wakanda~~ → **와칸다** (UI 4-3-5a 후속, 0-8절 사용자 확정) | 특성 `TRAIT_WAKANDA`, 01040a·01156·01042·01045 플레이버, 01043a~d 제목 "와칸다 포에버!", 01046~01049 본문 |
| Kree (종족·특성) | 크리 | Kree | 특성 `TRAIT_KREE`, 01176·01179 플레이버 |
| Avengers Mansion | 어벤저스 맨션 | Avengers 맨션 | 01091 제목·본문 |
| Avengers Tower (UI) | 어벤저스 타워 | Avengers 타워 | UI `1 Damage on Avengers Tower` → "Avengers 타워에 피해 1" |
| Guard | 호위 (01101 한 곳) | 경호 | 01101 (확정 용어로 통일) |

### 새로 쓴 용어 (신규 59면)

| 원문 | 번역 | 상태 | 비고 |
|---|---|---|---|
| first player | 첫 번째 플레이어 | 제안 | |
| base scheme / attack / hit points | 기본 음모 수치 / 기본 공격 수치 / 기본 체력 | 제안 | Ultron Drones 환경 카드 |
| Drone (특성) | 드론 | 제안 | CSV `TRAIT_DRONE` |
| Cyborg (특성) | 사이보그 | 제안 | CSV `TRAIT_CYBORG` |
| Masters of Evil (특성) | Masters of Evil | 팀 이름(0-5절) | CSV `TRAIT_MASTERS_OF_EVIL` |
| Environment (카드 유형) | 환경 | 제안 | CSV `Environment` |
| first step of the villain phase | 악당 페이즈 첫 번째 스텝 | 제안 | sequence/step 기존 음차 따름 |
| facedown ... as a [[Drone]] minion | 뒷면으로, ... 교전 중인 [[드론]] 하수인으로 게임에 들입니다 | 제안 | |

### 기록만 (이번에 바꾸지 않음)
- 특성 `New` (New X-Men): 팀 이름의 일부로 보고 **영어 "New" 유지** 권장. 해당 팩 작업 때 CSV에 반영.
- UI `Expert (only interruptions)`: UI 4-3-6에서 "숙련 (반응·난입 확인만)" 검토. 현재 CSV 값 "숙련 (끼어들기만)"은 그대로.

### 인쇄된 카드와 데이터가 다른 곳 (번역은 인쇄 기준, 데이터는 수정하지 않음)
- 01137a 데이터 "Advanced" 오타 / 01117a·01139b 마침표 누락 / 01140 "it's owners" / 01152 "take" — 뜻에 영향 없음
- 01136 (Ultron III): 인쇄 "Shuffle the encounter deck.", 데이터 "Then shuffle the encounter deck." — 뜻은 같음(번역 "조우 덱을 섞습니다."). **단, 게임 효과 스크립트(`Sets/SetScripts_core.json` "Ultron - 3" reveal, `deal_encounter` tutor)는 조우 덱을 섞지 않음** → 엔진 구현 누락, 수정하지 않고 보고(M절)
- 01144a~c: 데이터 "the deck", 인쇄 "your deck" → 인쇄 기준 "당신의 덱"
- 01193: 인쇄 플레이버 끝에 "!"
- **01144:** 원인과 처리는 M절 (UI 4-3-5a 후속에서 해결: 이미지 인쇄본 기준으로 표시)
- 02007·02008 (Risky Business, 다른 팩): 인쇄에 부스트 구분선이 있으나 데이터에 없음 (레이아웃 회귀 검사 중 발견)

## M. 기본 세트 최종 보완 (UI 4-3-5a 후속, 2026-12-09)

### 플레이버를 카드 이미지에서 생략한 카드 (0-8절 3번)

| 카드 | 이름 | 사유 |
|---|---|---|
| 01116a | Underground Distribution (1A) | 주요 음모 본문 덮개가 원본 그림을 가리고 규칙 본문 글자가 작아짐(12.5 → 13pt, 11 → 10줄) |
| 01117a | Secret Rendezvous (2A) | 같은 사유(10 → 6줄) |
| 01137a | The Crimson Cowl (1A) | 같은 사유(12.5 → 14pt) |
| 01138a | Assault on NORAD (2A) | 같은 사유(10 → 5줄) |
| 01139a | Countdown to Oblivion (3A) | 같은 사유(8 → 5줄) |

한국어 `flavor`는 데이터에 남아 있어 시나리오 설명(`ScenarioDeckData.get_description()`)에는 계속 한국어로 나옵니다.

### 01144 Android Efficiency — 원인과 처리

- **원인: 중복 카드 데이터(통합 항목) + 그 항목에 연결된 다른 인쇄본 이미지.** 01144는 MarvelCDB의 "Android Efficiency 전체" 항목
  (`quantity` 3, 부스트 문구 없음, `boost_star` false, 스크립트 없음)이고, 실제 인쇄본 세 장은 01144a(에너지)·01144b(정신)·01144c(물리)로
  따로 있습니다(각 `quantity` 1, 부스트 있음, 스크립트 있음). 01144의 이미지(`Sets/_cdb_patches.json` → wololo 01144.png)는 01144a 인쇄본이라
  부스트 구분선이 있고, 생성기는 "데이터 0줄 / 이미지 1줄"로 맞지 않아 거부했습니다(생성기 판정은 정상).
- **게임 영향 없음:** 조우 덱을 만들 때 `ScenarioDeckData.get_encounter_deck()`가 같은 `set_position`(14)의 01144를 01144a로 대체하고
  (주석 "conflict e.g. android efficiency"), 01144b·01144c(15, 16)는 따로 들어갑니다 → 게임에는 01144a~c 한 장씩 3장. 01144는 덱에 들어가지 않습니다
  (격리 프로필 확인: Ultron 세트 목록에는 01144 ×3과 01144a~c가 모두 있으나 덱 구성 단계에서 정리됨). 엔진·데이터는 바꾸지 않았습니다.
- **표시만 수정:** `Lang/card_print_differences.json`에 01144 `printed_text_of: "01144a"`를 기록하고, 오버레이의 부스트·구분선 검사가 이 경우
  01144a의 영어 본문과 비교하게 했습니다. 01144 한국어 본문은 01144a와 같게(에너지 부스트 포함) 넣었습니다 → 생성 성공, 이미지가 01144a와 같음.

### 인쇄본과 게임 데이터·동작 비교

| 카드 | 인쇄 / 데이터 | 게임 동작 (스크립트) | 처리 |
|---|---|---|---|
| 01136 Ultron (III) | 둘 다 조우 덱 섞기 있음 ("Then" 유무만 다름) | 공개 시 Ultron's Imperative를 찾아 공개만 하고 **섞지 않음** | 번역은 인쇄 기준. 엔진 수정 없음, 보고 |
| 01144a~c | 데이터 "the deck", 인쇄 "your deck" | `deck_current_hero_target`(그 플레이어의 덱) → 인쇄와 같음 | 번역 "당신의 덱" 유지 |
| 01137a / 01117a / 01139b / 01140 / 01152 | 오타·문장부호만 다름 | 영향 없음 | 없음 |
| 01193 | 인쇄 플레이버 "!" | 영향 없음 | 없음 |

## N. Batch 2 확정 용어 (UI 4-3-5c Batch 2, 2026-12-13 사용자 확정)

| 영어 | 한국어 | 비고 |
|---|---|---|
| Teamwork (X) | 팀워크 (X) | 키워드. 초안 "협동"에서 변경(32159~32163) |
| Team-Up | 팀업 | 키워드 (33023, 34023 등) |
| Temporary | 임시 | 키워드 |
| Alliance | 동맹 | 키워드 |
| Symbiote | 심비오트 | **사용자 확정 예외**: 종족·고유명사 영어 유지 정책의 명시적 예외. 특성(TRAIT_SYMBIOTE), 규칙 본문, CSV, 바이너리 모두 "심비오트". 기존 UI "분노한 심비오트"(Enraged Symbiote) 등도 유지 |
| Controlled | 조종됨 | 마인드 컨트롤 상태. 일반적인 카드 통제(control, "통제")와 구분 |
| Cosmic Entity | 우주적 존재 | 일반어로 쓰일 때. 카드 제목이 인물 이름이면 영어 유지(아래) |
| Campaign Pool | 캠페인 풀 | |
| Mass Form | 질량 형태 | Vision·Shadowcat |
| Dense / Intangible / Solid / Phased | 고밀도 / 무형 / 고체 / 위상 | 질량 형태 이름 |
| Reset (one's deck) | 덱을 초기화 | 덱이 떨어져 버림 더미를 섞어 새 덱을 만드는 규칙 처리(덱 섞기와 다름). 21068 적용 |
| Champions Mobile Bunker | Champions 이동 벙커 | 팀명 Champions 영어 유지(28020) |

- 영어 유지 카드 제목: In-Betweener(21042), Living Tribunal(21048), Eternity(21054), The Gardener(21060) — 이벤트 카드라도 제목이 등장인물 이름이면 고유명사 유지.
- Valkyrior: 고유명사 영어 유지 → 25008 "Valkyrior의 비행"(제목·본문 자기 참조 일치). 다른 카드 참조 없음.
- 기존 확정 용어 유지: Skill 기술, Technique 기교, Invocation 영창, SCH 음모, Peril 위험천만, Crisis 위기, Villain 악당, Alter-Ego 일상.
- Batch 1의 "음모력" 10면은 이번에도 바꾸지 않음(UI 4-3-5d에서 일괄 정리, 327행 참조).
- 미지원 아이콘의 한국어 표기: [boost] "부스트 아이콘", [crisis] "위기 아이콘", [acceleration] "가속 아이콘", [hazard] "위험 아이콘", [amplify] "증폭 아이콘", [cost] "후속 피해"(Cyclops 33012·33016). 규칙 정보는 모두 문장으로 보존.
- 확정하지 못한 용어: 없음. Batch 2 신규 특성 51개는 모두 사용자 승인(`missing_traits_ko.csv` "사용자 확정").
- 기록만: Symbiote 관련 기존 UI 문구 전체 점검은 하지 않음(이번 범위 밖).

## O. Batch 3 확정 용어 (UI 4-3-5c Batch 3, 2026-12-13 사용자 확정)

근거·카드 목록: `_ui_reference/localization/batch_03/terms_new.md`. 특성 값은 `translation.ko.csv`, 상태는 `missing_traits_ko.csv`.

### O-1. 특성 (65개 모두 확정)
| 영어 | 한국어 | 비고 |
|---|---|---|
| Art / Clone / Dimension / Disaster / Failed | 예술품 / 클론 / 차원 / 재앙 / 실패 | 신규 |
| Martial Artist / Ninja / Police / Prisoner / Queen | 무술가 / 닌자 / 경찰 / 수감자 / 여왕 | 신규. Prisoner는 Captive(포로)와 구분 |
| Rescued / Sense / Specialization / Thief / Tracker / Weather | 구출됨 / 감각 / 전문 분야 / 도둑 / 추적자 / 날씨 | 신규 |
| New | New (영어 유지) | 인쇄 "NEW. X-MEN." — X-Men과 별개의 독립 특성 |
| Batroc's Brigade | Batroc's Brigade (영어 유지) | 조직 이름 |
| 나머지 47개 | 기존 정책(0-7절 D·E, 조직·팀·종족·지명 영어 유지) | |
| Unregistered / Deceived | 미등록 / 기만당함 | 본문 전용(특성 줄 없음). CSV 키 미추가 |
| Possessed | 빙의됨 (특성) | 40199 인쇄본에 특성 표기. Controlled(조종됨)와 다른 특성. UI 4-3-5d(2026-12-14): 문맥(빙의)상 빙의됨, 40199 본문 [[빙의됨]]. 같은 이름의 부착물 카드(36038 Possessed)는 카드 이름이라 영어 유지 |

### O-2. 키워드·규칙 용어
| 영어 | 한국어 | 비고 |
|---|---|---|
| Assault | 강습 | "기본 저지가 저지 대신 공격을 사용" — 원문 괄호 설명 그대로 번역 |
| Vulnerable | 취약 | |
| Discount X (Y) | 할인 X (Y) | |
| Starting | 시작 | |
| Forced Action | 강제 행동 | |
| Sidekick | 사이드킥 | |
| Mulligan | 손패 다시 뽑기 | |
| Leader (카드 유형) | 리더 | CSV 유형 키 없음(이미지 생성 불가, UI 4-3-6) |
| Evidence - Means / Motive / Opportunity | 증거 - 수단 / 동기 / 기회 | CSV 유형 키 없음 |
| competitive / cooperative mode, enemy team, your team | 경쟁 모드 / 협력 모드, 상대 팀, 당신의 팀 | |

### O-3. 카운터
| 영어 | 한국어 | 비고 |
|---|---|---|
| leadership counter | **통솔 카운터** | 성향 Leadership 통솔과 통일(36019, 이름 "통솔의 기술") |
| command counter | **지휘 카운터** | Batch 2 23016 "지휘 팀"과 통일(60105~60107) |
| stamina counter | 활력 카운터 | 체력(HP)과 구분 |
| all-purpose counter | 만능 카운터 | |
| 그 밖의 카운터 | terms_new.md 표 그대로 | |

### O-4. 기록만 (이번에 바꾸지 않음)
- UI 라벨 `Leadership`의 CSV 값 "리더십" → 최종 번역 **"통솔"**. UI 4-3-6에서 반영(카드 데이터는 이미 "통솔").
- `Player Side Scheme` CSV 값은 Batch 3에서 "플레이어 부가 음모"로 반영 완료(C-1, I절 갱신).
