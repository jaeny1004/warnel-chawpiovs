# 한국어 용어 검토 요청서 (UI 4-3-4) — 2026-12-09 결정 완료 (UI 4-3-4b)

이 문서는 UI 4-3-4에서 사용자 결정을 받기 위해 만든 검토표입니다. **2026-12-09 사용자가 권장안을 승인했습니다**(아래 "결정 결과").
확정된 기준은 [glossary_ko.md 0-7절](localization/glossary_ko.md)에 있으며, 이 문서의 표는 결정 근거 기록으로 남깁니다.
확정은 이 프로젝트의 번역 기준이라는 뜻이며 공식 한국어판 번역이라는 뜻이 아닙니다.

## 결정 결과 (2026-12-09, 사용자 확정)

| 절 | 결정 | 데이터 반영 |
|---|---|---|
| §0 확정 용어 | 그대로 유지. 빌런·얼터에고·호위·대응·끼어들기는 쓰지 않음. 압도와 초과 피해는 다른 개념 | 기존 데이터의 "호위"(01101 등)는 UI 4-3-5에서 경호로 통일 |
| §1 규칙 용어 | **권장대로 모두 확정**. Uses는 "사용 (해당 카운터 X개)" | 기존 데이터와 같음(변경 없음) |
| §1 미정 키워드 16개 | 승점 X, 영구, 방해 X, 악랄함, 공중, 불굴, 확고함, 팀워크, 제한, 팀업, 순찰, 선동 X, 요구 조건, 위험천만, 연결, 관통, 원거리 | 해당 카드 번역 때 사용 |
| §2 UI 7키 | 권장대로 승인. 검색 문구는 "히어로 검색 (이름, 일상 이름)" | **UI 4-3-6에서 반영**(이번에는 기록만). `Expert (only interruptions)`는 코드 확인 결과 반응·난입 사용 기회를 묻는 창을 뜻하므로, "숙련 (난입만)" 반영 전 재확인 필요(glossary_ko 0-7 H) |
| §3 유형 3종 | 환경 / 리더 / 증거 - 수단·동기·기회, 플레이어 부가 음모 | CSV 반영은 UI 4-3-6. 오버레이 템플릿은 UI 4-3-4b에서 추가 |
| §4 특성 60개 | 일반 특성은 권장대로 번역(glossary_ko 0-7 E). 종족·지명·고유 아이템·조직은 **영어 유지**(Asgard, Badoon, Inhuman, Skrull, Genosha, Limbo, Titan, Celestial, Chitauri, Neyaphem, Leviatron, Sentinel, Adaptoid, Infinity Stone, Phoenix). Milano Mod → Milano 개조 | 해당 카드 번역 때 CSV에 추가 |
| §4 `New` | **보류**: 실제 카드(49033~49036)의 특성은 `New. X-Men.`. 팀 이름 일부인지 사용자 결정 필요 | 번역하지 않음 |
| §5 팀 이름 후보 10개 | **모두 영어 유지** | 해당 카드 번역 때 |
| §6 제목 범위 | 한국어: 이벤트·강화·지원·자원·플레이어 부가 음모. 영어: 히어로·일상·동료·악당·하수인·배신·부착물·주요 음모·부가 음모·의무·환경·리더·증거. 숙적은 조우 정책 | 카드 ID·영어 이름은 바꾸지 않음 |

결정 이전의 내용(아래 표)은 바꾸지 않고 두었습니다. "권장" 열이 결정과 다른 곳은 위 표가 우선합니다
(§4의 종족·지명 "음역/영어 유지 중 결정", §6의 "결정 필요" 항목).

---

결정 전에는 `card_data_ko.json`·`translation.ko.csv`를 일괄 수정하지 않습니다. 기준 문서는 [LOCALIZATION_GLOSSARY.md](LOCALIZATION_GLOSSARY.md),
[glossary_ko.md](localization/glossary_ko.md)입니다.

- 공식 한국어판과 대조하지 않았습니다(대조 자료 없음). 모든 권장은 기존 데이터·확정 정책과의 일관성 기준입니다.
- 결정된 용어를 데이터에 반영하면 그 용어를 쓰는 카드만 생성 이미지의 `terms`/`translation` 해시가 바뀌어 다시 생성 대상이 됩니다
  ([CARD_IMAGE_GENERATOR.md](CARD_IMAGE_GENERATOR.md)).

## 0. 확정된 용어 (다시 검토하지 않음)

| 영어 | 한국어 | 근거 |
|---|---|---|
| Alter-Ego | 일상 | 추가 지시사항(확정) |
| Response | 반응 | 사용자 확정 |
| Interrupt | 난입 | 사용자 확정 |
| Guard | **경호** | 사용자 확정(2026-12-08). 현재 데이터 01101의 "호위"는 전체 한글화 단계에서 통일. 성향 Protection = 수호와 구분 |
| Side Scheme | 부가 음모 | 사용자 확정 |
| Villain | 악당 | 사용자 확정(A-1) |
| 캐릭터·인물 이름 | 영어 원문 유지 | 사용자 확정 |
| 팀·조직 이름(31개) | 영어 유지 (예외: Hero for Hire → 용병 히어로) | 사용자 확정(glossary_ko 0-5) |
| Overkill / excess damage | 압도 / 초과 피해 | 사용자 확정 |
| Quickstrike / Surge | 속공 / 쇄도 | 확정 |

## 1. 미확정 규칙 용어

현재 데이터가 쓰고 있지만 "검토 필요"인 용어입니다. 권장은 대부분 **현행 유지**입니다(바꾸면 카드 여러 장과 `CardTemplate.gd` 능력 이름 표를 함께 바꿔야 함).

| 영어 | 기존 | 권장 | 이유 | 예시 카드 |
|---|---|---|---|---|
| Action | 행동 | 행동 | 능력 유형. 카드 5장 이상에서 일관되게 씀 | 01010a, 01064, 01086, 01091 |
| Resource (능력) | 자원 | 자원 | 카드 유형 Resource(자원)와 같은 말이지만 영어도 같은 단어 | 01001b |
| Hero Resource | 히어로 자원 | 히어로 자원 | Hero = 히어로(확정)와 맞음 | 01008 |
| When Defeated | 격파 시 | 격파 시 | "공개 시"(When Revealed)와 형식 통일 | 01166 Highway Robbery |
| Setup | 게임 준비 | 게임 준비 | 규칙상 게임 준비 단계. "설정"은 UI 설정과 혼동 | 01040b, 01097a |
| Contents | 구성 | 구성 | 주요 음모 하단 문구 | 01097a |
| Boost | 부스트 | 부스트 | 아이콘 이름과 같게 음차. UI `+N BOOST` 표시와 일치 | 01168 |
| Special | 특수 | 특수 | Black Panther 계열 능력 유형. `CardTemplate.gd` 표와 같음 | 01043a, 01046 |
| Toughness / tough | 강인 / 강인함 | 구분 유지 | 키워드와 상태 카드를 의도적으로 구분(Stunned/stun 관계와 같음) | 01096, 01102 / 01105 |
| Retaliate X | 보복 X | 보복 X | 의미가 정확하고 혼동 없음 | 01040a, 01172 |
| Uses (X counters) | 사용 (… 카운터 X개) | 사용 (… 카운터 X개) | 카운터 = 음차 유지 | 01008, 01064 |
| Give to the X player. | X 플레이어에게 줍니다. | 같음 | 의무 카드 문구 | 01165 |
| Hazard / Acceleration / Crisis 아이콘 | 위험 / 가속 / 위기 | 같음 | 아이콘 이름. Crisis 연출(사이렌)과도 일치 | 01107 / 01109 / 01108 |
| Event / Support / Upgrade / Resource (유형) | 이벤트 / 지원 / 강화 / 자원 | 같음 | 카드 유형 태그로 이미 그려짐 | C-1 |
| hit points | 체력 | 체력 | 능력치 | H절 |
| Ally (유형) | 동료 | 동료 | friendly(아군)와 다른 개념이라 구분 필요 | 01002, 01084 |
| power (THW/ATK 등을 묶어 부를 때) | 능력치 | 능력치 | 문맥상 THW·ATK·DEF를 가리킴 | 01068 |

아직 번역하지 않은 주요 키워드(Victory X, Permanent, Hinder X, Villainous, Aerial, Steady/Stalwart, Teamwork, Restricted, Team-Up, Patrol, Incite X, Requirement, Peril, Linked, Piercing, Ranged)는
**미정**이며 해당 카드를 처음 번역하는 작업 단위에서 정합니다(glossary_ko A-3). 이 중 Aerial은 이미 특성 "공중"이 있어 맞추는 것을, Patrol은 기존 UI "순찰"에 맞추는 것을 권장합니다.

## 2. 표기가 섞인 UI 키 7개

| UI 키 | 기존 | 권장 | 이유 |
|---|---|---|---|
| `Villain Phase` | 빌런 페이즈 | 악당 페이즈 | Villain = 악당 확정. 다른 19키는 "악당" |
| `Villain: When Revealed` | 빌런 – 공개 시 효과 | 악당 – 공개 시 효과 | 위와 같음 |
| `Alter Ego` | 얼터 에고 | 일상 | Alter-Ego = 일상 확정 |
| `Search heroes (name, alter ego)` | 히어로 검색 (이름, 얼터 에고) | 히어로 검색 (이름, 일상 이름) | 여기서 alter ego는 일상 쪽 이름(예: Peter Parker). "일상"만 쓰면 뜻이 흐려짐 — 표현 선택 필요 |
| `Ally cards played` | 사용한 아군 카드 | 사용한 동료 카드 | Ally(유형) = 동료, 아군은 friendly |
| `Player Side Scheme` | 플레이어 사이드 음모 | 플레이어 부가 음모 | Side Scheme = 부가 음모 확정과 맞춤 |
| `Expert (only interruptions)` | 숙련 (끼어들기만) | 숙련 (난입만) | Interrupt = 난입 확정. 자동 진행 설정 선택지로 보이며 코드 의미 확인 필요 |

## 3. 번역이 없는 카드 유형 3종

세 유형은 오버레이 템플릿도 없어 지금은 번역을 넣어도 카드 그림이 한국어화되지 않습니다(UI 4-3-4 문제 카드 분류의 "카드 유형 미지원").

| 영어 | 기존 | 권장 | 이유 | 예시 카드 |
|---|---|---|---|---|
| Environment | (없음) | 환경 | 일반어, 짧고 오해 없음 | 01140 Ultron Drones, 02006a Criminal Enterprise, 04080 Dense Forest |
| Leader | (없음) | 리더 | 성향 Leadership(통솔)과 겹치는 "통솔자"를 피함 | 56059~56061 Iron Man |
| Evidence - Means / Motive / Opportunity | (없음) | 증거 - 수단 / 동기 / 기회 | 추리 용어의 일반 번역 | 50185 Medical Records / 50188 Money / 50191 Security Clearance |
| (참고) Player Side Scheme | 플레이어 사이드 음모 | 플레이어 부가 음모 | §2 | 40006 Technovirus Purge, 40018 Call for Backup |

## 4. 검토가 필요한 특성 60개

"현재 제안"은 `missing_traits_ko.csv`의 값입니다. "영어 유지 후보"는 종족·지명·이름처럼 이름 정책(영어 유지)에 해당할 수 있는 것입니다.
특성은 그 카드를 번역하는 작업 단위에서 필요한 것만 CSV에 넣습니다(60개를 한꺼번에 넣지 않음).

| 영어 | 현재 제안 | 권장 | 이유 | 예시 카드 |
|---|---|---|---|---|
| Asgard | 아스가르드 | 아스가르드 | 지명(고유명사): 영어 유지(이름 정책) 또는 음역 중 결정 (46면) | 06001a Thor / 06002 Lady Sif / 06007 Asgard |
| Mutant | 뮤턴트 | 뮤턴트 | 일반어지만 X-Men 계열 고유 개념. 음역 관례(뮤턴트) (39면) | 40066 Topaz / 40068 Prototype / 40079 Morlock |
| Vehicle | 탈것 | 탈것 | 일반어. 탈것 / 차량 중 선택 (37면) | 02019 Goblin Glider / 02033 Goblin Glider / 03019 Quinjet |
| Guardian **[팀 이름 후보]** | 가디언 | 가디언 | 팀 이름 후보: 영어 유지 / 번역 중 결정 (§5) (36면) | 16001a Groot / 16012 Starhawk / 16019 Rocket Raccoon |
| Mystic | 신비술사 | 신비술사 | Thor·Doctor Strange 계열. 신비술사 / 마법사 중 선택 (31면) | 09001a Doctor Strange / 09002 Wong / 09012 Brother Voodoo |
| Champion **[팀 이름 후보]** | 챔피언 | 챔피언 | 팀 이름 후보: 영어 유지 / 번역 중 결정 (§5) (25면) | 05001a Ms. Marvel / 05002 Red Dagger / 05012 Nova |
| Preparation | 대비 | 대비 | 카드 분류(사건 준비). 대비 / 준비 중 선택 (24면) | 08006 Attacrobatics / 08008 Grappling Hook / 08010 Widow's Bite |
| Sentinel | 센티넬 | 센티넬 / Sentinel(영어 유지) | 로봇 군단 이름(고유명사). 영어 유지 후보 (22면) | 32084 Sentinel / 32085 Sentinel / 32086 Sentinel |
| Underling | 부하 | 부하 | 일반어(부하) (20면) | 60065 Bullseye / 60066 Bullseye / 60067 Bullseye |
| Web-Warrior **[팀 이름 후보]** | 웹 워리어 | 웹 워리어 | 팀 이름 후보: 영어 유지 / 번역 중 결정 (§5) (20면) | 27001a Ghost-Spider / 27010 Silk / 27011 Spider-Man |
| Captive | 포로 | 포로 | 상태형 특성 (14면) | 04097 Moon Knight / 04098 Shang-Chi / 04099 White Tiger |
| Cartoon | 카툰 | 카툰 | 일반어 (14면) | 30001a Spider-Ham / 30002 Captain Americat / 30003 Ham It Up |
| Badoon | 바둔 | 바둔 / Badoon(영어 유지) | 종족 이름(고유명사): 영어 유지 후보 (12면) | 16058 Drang / 16059 Drang / 16060 Drang |
| Creature | 생물 | 생물 | 일반어 (10면) | 11032 Tyrannosaurus Rex / 16137 Starshark / 21143 Garm |
| Temporal | 시간 | 시간 | 형용사형 특성. 시간 / 시간의 중 선택 (10면) | 11001 Kang (The Conqueror) / 11002 Kang (Immortus) / 11003 Kang (Iron Lad) |
| Enhanced | 증강 | 증강 | 일반어(증강 인간) (8면) | (기본 게임 데이터에서 자동으로 못 찾음: 확장·다른 면 확인 필요) |
| Horsemen **[팀 이름 후보]** | 기수 | 기수 | 팀 이름 후보: 영어 유지 / 번역 중 결정 (§5) (8면) | 45081a War / 45082a Famine / 45083a Pestilence |
| Inhuman | 인휴먼 | 인휴먼 / Inhuman(영어 유지) | 종족 이름: 영어 유지 후보 (8면) | 05001a Ms. Marvel / 05018 Lockjaw / 28002 Ms. Marvel |
| Milano Mod | 밀라노 개조 | 밀라노 개조 | 함선 이름 포함: Milano 영어 유지 + 개조 (8면) | 16162 Armor Plating / 16163 Heavy Cannon / 16164 Hyper Thrusters |
| Prelate | 고위 사제 | 고위 사제 | 성직 직위 (8면) | 45059 Unus / 45060 Unus / 45061 Unus |
| Elder **[팀 이름 후보]** | 엘더 | 엘더 | 팀 이름 후보: 영어 유지 / 번역 중 결정 (§5) (7면) | 16070 Collector / 16071 Collector / 16072 Collector |
| Infinity Stone | 인피니티 스톤 | 인피니티 스톤 | 고유 아이템 계열. 영어 유지 / 음역 중 결정 (7면) | 16149 Power Stone / 21130 Mind Stone / 21131 Power Stone |
| Posse **[팀 이름 후보]** | 일당 | 일당 | 팀 이름 후보: 영어 유지 / 번역 중 결정 (§5) (7면) | 40037a Domino / 40038 Diamondback / 40039 Outlaw |
| Board Member | 이사회 임원 | 이사회 임원 | 직위 (6면) | 50181a Chief Medical Officer / 50182a Chief Surveillance Officer / 50183a Chief Tactical Officer |
| Finished | 완료 | 완료 | 상태형 특성(활성 여부) (6면) | (기본 게임 데이터에서 자동으로 못 찾음: 확장·다른 면 확인 필요) |
| Mutate | 변이체 | 변이체 | 일반어 (6면) | 04114 Ultimate Bio-Servant / 04115 Zola's Mutate / 04116 Berserk Mutate |
| Adaptoid | 어댑토이드 | 어댑토이드 / Adaptoid(영어 유지) | 로봇 이름: 영어 유지 후보 (5면) | 50109 Flying Upgrade / 50110 Psionic Upgrade / 50111 Sarah Garza Upgrade |
| Completed | 달성 | 달성 | 상태형 특성 (5면) | 60205a Art Museum Heist / 60206a The Getaway / 60207a Protection Racket |
| Overseer | 감독관 | 감독관 | 직위 (5면) | 45179a Mister Sinister / 45180a The Shadow King / 45181a Abyss |
| Influenced | 영향받음 | 영향받음 | 상태형 특성 (4면) | 60101 Firefighter / 60102 Judge / 60103 Security Guard |
| New | 뉴 | 뉴 | 형용사형(New Mutants 등) — 문맥 확인 필요 (4면) | 49033 Surge / 49034 Anole / 49035 Bling! |
| Shapeshift | 변신 | 변신 | 능력형 (4면) | 56032 Winged Shape / 56033 Hulk Shape / 56034 Armored Shape |
| Skrull | 스크럴 | 스크럴 / Skrull(영어 유지) | 종족 이름: 영어 유지 후보 (4면) | 56029a Hulkling / 56045 Excelsior / 56055 Super Skrull |
| Biomorph | 생체 변형 | 생체 변형 | 능력형 (3면) | 45184a Apocalypse / 45185a Apocalypse / 45186a Apocalypse |
| Cyberpath | 사이버패스 | 사이버패스 | 능력형 (3면) | (기본 게임 데이터에서 자동으로 못 찾음: 확장·다른 면 확인 필요) |
| Genosha | 제노샤 | 제노샤 / Genosha(영어 유지) | 지명: 영어 유지 후보 (3면) | 45134 Magistrate / 45135 Armored Unibike / 45136 Genoshan Mech |
| Limbo | 림보 | 림보 / Limbo(영어 유지) | 지명: 영어 유지 후보 (3면) | 45054 Belasco / 45056 S'ym / 45057 Witchfire |
| Phoenix | (영어) | (영어) | 카드·개념 고유명사(Phoenix Force): 영어 유지 정책과 같음 (3면) | 34004 White Hot Room / 34006 Rise from the Ashes / 34013 Phoenix Firebird |
| Setting | 배경 | 배경 | 카드 분류 (3면) | 24060 Back-Alley Enclave / 24061 Secret Lair / 24062 Sewer Tunnels |
| Titan | 타이탄 | 타이탄 / Titan(영어 유지) | 지명/종족: 영어 유지 후보 (3면) | 21111 Thanos / 21112 Thanos / 21113 Thanos |
| Celestial | 셀레스티얼 | 셀레스티얼 / Celestial(영어 유지) | 종족: 영어 유지 후보 (2면) | 45156 Celestial Armor / 45157 Celestial Weapon |
| High | 높음 | 높음 | 상태형(높음/낮음 쌍) (2면) | (기본 게임 데이터에서 자동으로 못 찾음: 확장·다른 면 확인 필요) |
| Infinite **[팀 이름 후보]** | 인피닛 | 인피닛 | 팀 이름 후보: 영어 유지 / 번역 중 결정 (§5) (2면) | 45065 Infinite Hunter / 45069 Infinite Soldier |
| Low | 낮음 | 낮음 | 상태형(높음/낮음 쌍) (2면) | 50090a Alert Level / 60163a Public Support |
| Psi-Energy | 사이 에너지 | 사이 에너지 | 능력형 (2면) | 41002a Psi-Knife |
| Shapeshifter | 변신 능력자 | 변신 능력자 | 능력형 (2면) | 32082 Infiltration / 32083 Shapeshifter Surprise / 38027 Misled |
| Unmasked | 정체 노출 | 정체 노출 | 상태형 (2면) | (기본 게임 데이터에서 자동으로 못 찾음: 확장·다른 면 확인 필요) |
| Chitauri | 치타우리 | 치타우리 / Chitauri(영어 유지) | 종족: 영어 유지 후보 (1면) | 28023 Warbringer |
| Confident | 자신만만 | 자신만만 | 상태형 (1면) | 40105a Hope's Captor |
| Dance | 춤 | 춤 | 일반어 (1면) | 60031 Dance with the Devil |
| Desperate | 필사적 | 필사적 | 상태형 (1면) | (기본 게임 데이터에서 자동으로 못 찾음: 확장·다른 면 확인 필요) |
| Leviatron | 레비아트론 | 레비아트론 / Leviatron(영어 유지) | 이름: 영어 유지 후보 (1면) | 16027 Furnax |
| Neyaphem | 네야펨 | 네야펨 / Neyaphem(영어 유지) | 종족: 영어 유지 후보 (1면) | 48027 Azazel |
| Quiet | 고요 | 고요 | 상태형 (1면) | 27077a Bell Tower |
| Restrained | 억제됨 | 억제됨 | 상태형 (1면) | 34002a Phoenix Force |
| Ringing | 울림 | 울림 | 상태형 (1면) | (기본 게임 데이터에서 자동으로 못 찾음: 확장·다른 면 확인 필요) |
| Scoundrel | 불한당 | 불한당 | 일반어 (1면) | 18026 Nebula |
| Space Knight **[팀 이름 후보]** | 우주 기사 | 우주 기사 | 팀 이름 후보: 영어 유지 / 번역 중 결정 (§5) (1면) | 20001a Venom |
| Standard Mode Only | 표준 모드 전용 | 표준 모드 전용 | 규칙 표시(표준 모드 전용) (1면) | 27174a Public Outcry |
| Unleashed | 해방됨 | 해방됨 | 상태형 (1면) | (기본 게임 데이터에서 자동으로 못 찾음: 확장·다른 면 확인 필요) |

## 5. 팀 이름일 수 있는 특성 10개

팀 이름이면 이름 정책상 영어 유지, 일반어면 번역입니다. 하나씩 결정이 필요합니다.

| 영어 | 기존(제안) | 권장 | 이유 | 예시 카드 |
|---|---|---|---|---|
| Guardian | 가디언 | Guardian(영어 유지) | Guardians of the Galaxy 팀 소속 표시 | 16001a Groot, 16012 Starhawk, 16019 Rocket Raccoon |
| Champion | 챔피언 | Champion(영어 유지) | Champions 팀(Ms. Marvel, Nova 등) | 05001a Ms. Marvel, 05002 Red Dagger, 05012 Nova |
| Web-Warrior | 웹 워리어 | Web-Warrior(영어 유지) | 스파이더 계열 팀 이름 | 27001a Ghost-Spider, 27010 Silk, 27011 Spider-Man |
| Horsemen | 기수 | Horsemen(영어 유지) | Apocalypse의 Four Horsemen. "기수"는 뜻이 달라짐 | 45081a War, 45082a Famine, 45083a Pestilence |
| Elder | 엘더 | Elder(영어 유지) 또는 엘더 | Elders of the Universe(Collector 등) | 16070~16072 Collector |
| Infinite | 인피닛 | Infinite(영어 유지) | Kang의 군단 이름 | 45065 Infinite Hunter, 45069 Infinite Soldier |
| Inheritor | 계승자 | Inheritor(영어 유지) | Spider-Verse의 Inheritors 가문 | 30031 Bora, 30036 Morlun |
| Space Knight | 우주 기사 | Space Knight(영어 유지) | Rom 계열 조직 이름 | 20001a Venom |
| Guild | 길드 | Guild(영어 유지) 또는 길드 | Thieves Guild 소속 | 37003 The Thieves Guild |
| Posse | 일당 | 일당 또는 Posse | Domino 계열 무리. 고정 팀 이름인지 불분명 | 40037a Domino, 40038 Diamondback |

## 6. 조우 카드 제목 영어 유지 범위

현재 정책(사용자 확정, glossary_ko 0-4): 악당, 하수인, 배신, 부착물, 음모, 의무 카드의 **인쇄된 영어 제목 유지**, 본문에서 가리킬 때도 영어.
오버레이·생성 이미지도 이 정책대로 제목을 덮지 않습니다(예: 01097b The Break-In!, 01101 Hydra Mercenary, 01168 Sweeping Swoop — UI 4-3-4 전투 화면).

범위가 정해지지 않은 유형:

| 대상 | 현재 | 권장 | 이유 | 예시 카드 |
|---|---|---|---|---|
| 주요 음모 / 부가 음모 제목 | 영어 유지(음모에 포함) | 영어 유지 | 이미 정책 범위 안. 확인만 | 01097b The Break-In!, 01107 Breakin' & Takin' |
| 환경(Environment) 제목 | 미정(번역·템플릿 없음) | 영어 유지 | 조우 덱 카드라 같은 계열 | 04080 Dense Forest, 01140 Ultron Drones |
| 숙적(Nemesis) 조우 카드 제목 | 영어 유지(배신·하수인 등에 포함) | 영어 유지 | 유형 기준이라 자동 포함 | 01168 Sweeping Swoop, 01167 Vulture |
| 플레이어 부가 음모 제목 | 미정 | 결정 필요: 플레이어 카드라 번역 / 음모라 영어 | 플레이어 덱 카드지만 유형은 음모 | 40018 Call for Backup |
| 리더(Leader) 제목 | 미정 | 영어 유지 | 제목이 인물 이름(이름 정책) | 56059 Iron Man |
| 증거(Evidence) 제목 | 미정 | 결정 필요 | 조우 카드지만 일반어 제목(Money, Travel) | 50188 Money, 50192 Travel |
| UI 목록(덱 편집기·컬렉션)의 조우 카드 이름 | 영어 | 영어 유지 | 카드 그림의 제목과 같게 | — |
| 하위 이름(subname) | 영어 유지(`KEEP_ENGLISH`) | 유지 | 인물 이름이 대부분 | 01002 Black Cat / Felicia Hardy |

## 7. 결정 요청 요약

| # | 항목 | 권장 |
|---|---|---|
| 1 | §1 미확정 규칙 용어 | 현행 유지로 확정(바꿀 용어만 지정) |
| 2 | §2 UI 7키 | 권장대로 정정. 검색 문구 표현 선택 |
| 3 | §3 유형 3종 | 환경 / 리더 / 증거 - 수단·동기·기회 |
| 4 | §4 특성 60개 | 영어 유지 후보(종족·지명) 일괄 방침 결정 후 나머지 개별 |
| 5 | §5 팀 이름 후보 10개 | 하나씩 결정 |
| 6 | §6 조우 제목 범위 | 플레이어 부가 음모·증거 제목 결정 |
