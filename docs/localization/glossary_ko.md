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
| Leadership | **통솔** | 사용자 확정 | 파란색. 카드 유형 Leader(미정)와 구분 |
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
| Technique (특성) | **과학** | 사용자 확정 | Skill(기술), Scientist(제안: 과학자)와 구분 |
| Morlock, Phoenix Force 등 카드·고유명사 참조 | **영어 유지** | 사용자 확정 | UI 문구 포함 |

### 0-4. 서식

| 규칙 | 상태 |
|---|---|
| 플레이버 인용 출처는 원문과 같은 서식을 쓴다(원문은 `"…" —Name`, 대시 뒤 공백 없음) | 사용자 확정 |
| 일반 특성 참조(`[[Tech]]` 등)에는 원문에 없는 굵은 글씨를 넣지 않는다 | 사용자 확정 |
| 조우 카드(악당, 하수인, 배신, 부착물, 음모, 의무) 제목은 영어 유지 | 사용자 확정(기존 정책) |

### 0-5. 팀·조직·단체 이름 영어 유지 원칙 (2026-11-30 사용자 확정)

- 캐릭터·인물 이름뿐 아니라 **고유한 팀·조직·단체 이름도 영어 원문 그대로** 씁니다.
  예: S.H.I.E.L.D., X-Men, X-Force, X-Factor, Hydra, Avenger, A.I.M.
- 원본 카드 표기의 대소문자, 하이픈, 구두점을 그대로 지킵니다. 특성이 `Avenger`이면 `Avengers`로 바꾸지 않습니다.
- 적용 범위: 특성, 효과 텍스트, 플레이버, UI 문구.
- 모든 특성을 영어로 두는 것은 아닙니다. 일반 특성과 규칙 용어는 기존 번역을 따릅니다.
  예: Skill → 기술, Technique → 과학(사용자 확정), Tactic → 전술(제안 상태 유지).
- 개별 예외: `Hero for Hire` → **용병 히어로** (사용자 확정).
- 다음은 이 원칙의 대상이 아니며, 각자의 기존 정책을 따릅니다. 팀·조직 이름이라는 이유로 일괄 변경하지 않습니다.
  - 지명: Asgard, Wakanda, Genosha 등
  - 종족: Kree, Skrull, Inhuman 등
  - 일반 직업·역할: Mercenary, Assassin, Overseer 등
  - 카드 제목: 예를 들어 01091 "어벤저스 맨션"은 카드 제목 정책에 따름
- 새로 나오는 팀·조직 이름은 이 원칙에 해당하는지 하나씩 확인한 뒤 CSV에 "사용자 확정" 또는 "검토 필요"로 기록합니다.
- **특성 번역값의 마침표:** 특성 번역값에는 원문 표기를 그대로 넣습니다(`S.H.I.E.L.D.`, `A.I.M.`).
  오버레이는 특성마다 뒤에 "."를 붙이지만, 이미 마침표로 끝나는 값에는 붙이지 않습니다(`KoreanCardOverlay._get_texts()`, 2026-11-30 수정).

#### 사용자 확정 팀·조직 특성 (2026-11-30, 31개)

- 먼저 확정: S.H.I.E.L.D., X-Men, X-Force, X-Factor, Hydra, Avenger, A.I.M., Morlock
- 추가 확정 23개: Brotherhood of Mutants, Black Order, Marauder, Thunderbolt, Mutant Liberation Front, Acolyte, Masters of Evil,
  Maggia, Batroc's Brigade, Dark Riders, Imperial Guard, Nasty Boy, Clan Akkaba, Hellfire, Accuser Corps, Hand, Leviathan, Reaver,
  Excalibur, Midnight Sun, Nova Corps, Tracksuit, Daily Bugle
- 모두 원문 표시명 그대로(단수·복수, 구두점 포함) 씁니다. CSV 상태: 사용자 확정.

**팀 이름일 수도 있어 추가 검토가 필요한 것** (미확정, 임의로 확정하지 않음):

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

### A-2. 기존 데이터에서 확인한 능력·키워드 (확정 지침에 없는 것)

| 영어 | 현재 한국어 | 분류 | 상태 | 사용 예 (카드 ID) |
|---|---|---|---|---|
| Action | 행동 | 능력 유형 | 검토 필요 | 01010a, 01064, 01086, 01091, 01092 |
| Resource (능력) | 자원 | 능력 유형 | 검토 필요 | 01001b |
| Hero Resource | 히어로 자원 | 능력 유형 | 검토 필요 | 01008 |
| When Defeated | 격파 시 | 능력 유형 | 검토 필요 | 01166 |
| Setup | 게임 준비 | 능력 유형 | 검토 필요 | 01040b, 01097a |
| Contents | 구성 | 주요 음모 문구 | 검토 필요 | 01097a |
| Boost | 부스트 | 능력 유형 | 검토 필요 | 01168 |
| Special | 특수 | 능력 유형 | 검토 필요 | `CardTemplate.gd` 능력 이름 표에만 있음 |
| Guard | 호위 | 키워드 | 검토 필요 | 01101 |
| Toughness | 강인 | 키워드 | 검토 필요 | 01096, 01102 |
| tough status card | 강인함 상태 카드 | 상태 카드 | 검토 필요 | 01096, 01105. 키워드 Toughness(강인)와 구분해서 씀 |
| Retaliate X | 보복 X | 키워드 | 검토 필요 | 01040a |
| Uses (X counters) | 사용 (… 카운터 X개) | 키워드 | 검토 필요 | 01008, 01064 |
| Give to the X player. | X 플레이어에게 줍니다. | 의무 카드 문구 | 검토 필요 | 01165 |
| Hazard / Acceleration / Crisis Icon | 위험 아이콘 / 가속 아이콘 / 위기 아이콘 | 음모 아이콘 | 검토 필요 | 01107 / 01109 / 01108 |

`CardTemplate.gd`의 한국어 능력 이름 표는 카드 데이터의 굵은 능력 이름과 정확히 같아야 합니다(능력 텍스트를 따로 보여주는 패널이 이 이름으로 한국어 텍스트를 찾음).
능력 유형 번역을 바꿀 때는 `card_data_ko.json`과 이 표를 함께 바꿉니다.

### A-3. 아직 번역하지 않은 주요 키워드 (기본 게임 원문 등장 면 수)

모두 **미정**입니다. 해당 카드를 처음 번역하는 작업 단위에서 정하고, 이 표에 추가합니다.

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
- 인물 이름이 아닌 일반 카드 제목은 한국어로 번역합니다. 예: 01004 강화된 거미 감각, 01063 심문실, 01091 어벤저스 맨션.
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
| Ally | 동료 | 검토 필요 |
| Event | 이벤트 | 검토 필요 |
| Support | 지원 | 검토 필요 |
| Upgrade | 강화 | 검토 필요 |
| Resource | 자원 | 검토 필요 |
| Hero / Alter-Ego | 히어로 / 일상 | 확정 |
| Villain / Minion | 악당 / 하수인 | 확정 |
| Main Scheme / Side Scheme | 주요 음모 / 부가 음모 | 확정 |
| Treachery / Attachment / Obligation | 배신 / 부착물 / 의무 | 확정 |
| Environment | (없음) | 미정 — 제안: 환경 |
| Player Side Scheme | (없음) | 미정 — 제안: 플레이어 부가 음모 |
| Leader | (없음) | 미정 |
| Evidence - Means / Motive / Opportunity | (없음) | 미정 — 제안: 증거 - 수단 / 동기 / 기회 |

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
| 10 | Skill / Technique | 기술 / 과학 | 해결 | csv `Lose Technique`, `Flip then lose Technique` ("기술 카드" → "과학 카드"). 뒤의 키는 이번에 새로 찾음 |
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
| 22 | 팀 이름이 들어간 카드 제목·장소 이름 | 카드 제목 정책 / 고유명사 참조 정책으로 따로 판단 | **미해결(검토 필요)** | 카드 01091 제목·본문 "어벤저스 맨션" / csv `1 Damage on Avengers Tower` "어벤저스 타워" |

인물 이름을 한글로 번역한 카드 데이터는 없습니다. 능력 유형은 모든 카드가 A-1의 확정 표기를 따릅니다(`card_data_ko.json`과 `CardTemplate.gd`가 일치).

## E. 특성 (Traits)

- 번역 위치: `Lang/translation.ko.csv`의 `TRAIT_<키>` 항목. 키는 게임과 같은 방식으로 만듭니다.
  원문 특성을 `!`→`.`로 바꾸고 `. `로 나눈 뒤, 대문자로 바꾸고, 공백→`_`, `.` 제거, `-`→`_`.
  예: `S.H.I.E.L.D.` → `TRAIT_SHIELD`, `X-Men` → `TRAIT_X_MEN`, `Batroc's Brigade` → `TRAIT_BATROC'S_BRIGADE`.
- 카드의 특성 중 하나라도 키가 없으면, 그 카드의 특성 줄 전체가 영어로 남습니다(`KoreanCardOverlay._get_texts()`).
- 현재 `translation.ko.csv`에 있는 특성 28개:
  - 사용자 확정 5개(파일도 확정 표기): 기술(Skill), 용병 히어로(Hero for Hire), S.H.I.E.L.D.(S.H.I.E.L.D.), Hydra(Hydra), Avenger(Avenger)
  - 검토 필요 23개: 공중(Aerial), 공격(Attack), 초능력(Superpower), 방어(Defense), 저지(Thwart), 스파이(Spy),
    장소(Location), 아이템(Item), 테크(Tech), 천재(Genius), 군인(Soldier), 감마(Gamma), 변호사(Attorney), 와칸다(Wakanda, 지명), 왕(King),
    난폭자(Brute), 범죄자(Criminal), 갑옷(Armor), 무기(Weapon), 정예(Elite), 페르소나(Persona), 상태(Condition), 수호자(Defender)
- 미번역 특성: 기본 게임 **171개, 1202면**. 전체 목록과 제안은 [missing_traits_ko.csv](missing_traits_ko.csv)에 있습니다.
  - 상태별 개수: 사용자 확정 29개(팀·조직 28개 + 과학), 제안 80개, 검토 필요 61개, 정책상 영어 유지 1개(Black Panther)
- 베타 팩에만 나오는 미번역 특성 42개 (CSV에는 넣지 않음): ACROBATIC, AGENT_OF_ATLAS, AVATAR_OF_LOKI, BOOING_CROWD, BOUNTY,
  CHEERING_CROWD, CORNERED, CROSSFIRE'S_CREW, DARK_ELF, DEADPOOL_CORPS, DEFIANT, DEMON, DORA_MILAJE, ENCHANTMENT, ENTHRALLED,
  ESCAPED, ETERNAL, GIFT, HERO_POSITION, K'UN_LUN, LABOR, MAXIM, METAGAME, OVERPOWERING, POSSESSED, PROGRAM, SERPENT_SOCIETY,
  SHOW, SPINELESS, SPINNING, STOPPED, SYNERGY, TEMPTATION, THERAPIST, THESPIAN, TRAITOR, TROLL, VILLAIN_POSITION, WEREWOLF,
  WRECKING_CREW, YOUNG_AVENGER, ZOMBIE.

## F. 재판 카드 번역 정책

- 재판 카드는 원본 데이터의 `duplicate_of_code`로 원본 카드를 가리킵니다. 기본 게임에 293장이 있습니다.
- 현재 오버레이와 검사기는 **정확한 카드 ID로만** 번역을 찾습니다. 그래서 재판 카드도 `card_data_ko.json`에 따로 항목이 있어야 하고,
  `ENABLED_CARDS`에도 따로 넣어야 합니다.
- 번역 재사용 조건: 원본과 재판의 영어 `name`, `subname`, `text`, `flavor`, `traits`, `type_code`가 모두 같을 때만 원본 번역을 그대로 복사합니다.
- 예외:
  - 위 항목 중 하나라도 다르면 따로 번역합니다(에라타, 플레이버 차이, 특성 차이 등).
  - 원본 번역이 아직 확정되지 않았으면 재판도 같이 보류합니다.
  - 이미지(프레임, 인쇄 상태)는 카드마다 다를 수 있으므로, 번역을 복사하더라도 재판 카드 자체를 검사기와 비교 이미지로 확인한 뒤에 활성화합니다.
- 자동화는 아직 구현하지 않았습니다. 설계 아이디어:
  1. 조사 스크립트로 재판 쌍의 영어 필드를 비교해 "복사 가능 / 따로 번역" 목록을 만든다(번역 파일은 바꾸지 않음).
  2. 채택한다면 `KoreanCardOverlay.korean_data()`와 검사기가 번역 없는 ID에 대해 `duplicate_of_code`의 원본 번역을 쓰게 하는 방식,
     또는 작업 단위 끝에 복사 항목을 생성하는 방식 중 하나를 고른다. 전자는 데이터 중복이 없고, 후자는 카드별로 예외를 두기 쉽다.
  3. 어느 방식이든 활성화(`ENABLED_CARDS`)는 자동으로 하지 않고, 검사기 PASS 후 카드 ID를 직접 추가한다.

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
- **Wakanda / 와칸다:** 지명이라 기존 표기(특성 "와칸다", 01040a·01156 플레이버)를 따름. "와칸다 포에버!"는 카드 제목이라 한국어 음차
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

특성 (`translation.ko.csv`에 추가한 2개): Kree → 크리(종족, CSV 상태 "검토 필요" 그대로), Android → 안드로이드(CSV 상태 "제안" 그대로).

검토가 필요한 명칭 (임의로 확정하지 않음):
- **Alpha Flight 스테이션:** Alpha Flight는 팀 이름이라 0-5절에 따라 영어, "Station"만 번역("Stark 타워"와 같은 방식)
- **트리스켈리온 (The Triskelion):** S.H.I.E.L.D. 본부 건물의 고유명사. 장소 카드 제목이라 음차(용어집에 선례 없음)
- **Captain Marvel의 헬멧:** 인물 이름 + 일반 명사
- **크리 (Kree):** 종족 이름이라 0-5절 대상이 아님. 특성과 플레이버(01176, 01179) 모두 "크리"로 통일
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
