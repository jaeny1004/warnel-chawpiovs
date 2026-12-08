# 설정 시스템

설정 화면, 설정 키 분류, 초기화 범위, 데이터 파일, 위험 작업, 진행 데이터 복구 안내를 정리한 문서입니다 (UI 4-2-6).
메뉴 구조는 `docs/MENU_SYSTEM.md`, 진행 데이터는 `docs/PROGRESSION_SYSTEM.md`를 참고하세요.

| 파일 | 역할 |
|---|---|
| `src/wc/settings/SettingsModel.gd` | 데이터와 규칙만: 분류, 플레이어 설정 목록·기본값, 일반 초기화, 고급 설정 검사, 데이터 파일 설명 |
| `src/wc/settings/SettingsPanel.gd` | 설정 화면 (6개 탭). 메인 메뉴와 게임 중이 같은 화면 |
| `src/wc/settings/RecoveryNotice.gd` | 진행 데이터 복구 안내 팝업 |
| `src/wc/menus/OptionsMenu.tscn/.gd` | 설정 화면과 게임 메뉴를 담는 오버레이 (`class_name OptionsMenu` 유지) |
| `src/wc/menus/DeveloperMenu.tscn/.gd` | 개발자 메뉴 (고급 설정, 위험 작업) |

새 스크립트는 `class_name` 없이 `preload`로 씁니다(project.godot 변경 없음).

---

## 1. 원칙

- `settings.json`은 한 파일 그대로입니다(`cfc.game_settings`, `CFControl.save_settings`). 키 이름을 바꾸거나 지우거나 변환하지 않습니다.
- 화면에서 숨긴 설정도 저장된 값은 그대로 둡니다.
- 일반 플레이어 화면에는 효과가 있는 설정만 보입니다. 효과가 없는 키는 숨기고, 위험한 키는 개발자 메뉴에만 둡니다.
- 파일을 지우는 작업은 일반 설정에 두지 않습니다(캐시 비우기와 내 그래픽 삭제만 예외, 둘 다 확인 창).
- 모든 확인 창은 `ConfirmationDialog`입니다. `OptionalConfirmation`(다시 묻지 않기 옵션)은 쓰지 않습니다.

---

## 2. 설정 키 분류 (`SettingsModel.CLASSIFICATION`)

| 분류 | 의미 | 키 |
|---|---|---|
| player | 플레이어 설정 화면에 표시 | `announce_style`, `notifications_level`, `fullscreen`, `animate_menu`, `gui_card_focused_scale`, `glow_enabled`, `gui_bigger_buttons`, `show_hand_cards_preview`, `music_volume`, `sfx_volume`, `lang`, `enable_fanmade_sets`, `enable_beta_sets` |
| developer | 개발자 메뉴 (고급 / 디버그 / 성능) | `glow_intensity`, `focus_style`, `fancy_movement`, `hand_use_oval_shape`, `perf_profiling`, `enable_ingame_debug_textedit`, `disable_card_images`, `hide_folder_label` |
| state | 게임이 스스로 기록하는 값, 설정으로 보이지 않음 | `last_deck`, `dont_show_msg`, `announce_ignore_list`, `image_servers` |
| legacy | 예전 Adventure Mode 해금 사본. progress.json이 대신하지만 progress.json을 읽을 수 없을 때 복구에 씀 | `unlocked_heroes`, `unlocked_villains`, `hero_victories`, `heroes_used_for_unlocks`, `villain_defeats`, `villains_used_for_unlocks` |
| unused | 읽는 코드가 없음. 숨김, 값은 유지 | `adventure_mode`, `toast_duration`, `dl_cards_at_startup` |
| dangerous | 바꾸면 로딩·네트워크가 깨질 수 있음. 개발자 메뉴 Advanced에만 | `load_cards_online`, `can_toggle_fullscreen`, `database`, `lobby_server`, `server`, `proxy_url`, `decks_base_url`, `decks_base_url_backup` |

표에 없는 키는 developer로 봅니다(개발자 고급 설정에 보임).

효과 확인 결과 (코드에서 읽는 곳):
- `notifications_level`, `announce_style`: 전투 알림에 쓰임. `announce_style`은 전투 화면의 AUTO 버튼과 같은 값입니다.
- `animate_menu`: 히어로·악당 선택 애니메이션. `gui_card_focused_scale`: 카드 확대 배율. `glow_enabled`: 카드 강조 효과.
- `music_volume`, `sfx_volume`: 0–100, `AudioManager`.
- `toast_duration`, `adventure_mode`: 읽는 곳이 없어 숨겼습니다.
- 알림 단계 `debug`는 개발자이거나 이미 저장된 값일 때만 목록에 나옵니다.

---

## 3. 설정 화면 6개 분류

| 탭 | 내용 |
|---|---|
| 게임플레이 | 알림 방식(AUTO), 알림 단계, 게임패드 사용 시 조작 설정 |
| 화면 및 그래픽 | 전체화면, 메뉴 애니메이션, 카드 확대 배율(저장된 값이 목록에 없으면 "사용자 지정 (x)"), 강조 효과, 큰 버튼, 손패 미리보기 |
| 사운드 | 음악·효과음 음량 (음악은 바로 적용) |
| 언어 | 현재 언어, 언어 선택. 바꾸면 `cfc.change_locale()` 뒤 설정 화면을 그 언어로 다시 만듦(같은 탭) |
| 사용자 그래픽 및 모드 | 내 그래픽 상태, 배경·카드 뒷면 가져오기, 내 그래픽 삭제(확인), 팬메이드·베타 카드 세트(다시 시작 후 적용), 모드 안내와 보안 주의 |
| 데이터 관리 | 파일별 설명(4절), 백업 안내, 사용자 폴더 열기, 복구 상태와 복구 안내 보기, 캐시 비우기(확인), 설정 초기화(확인) |

- 메인 메뉴에서는 설정이 바로 열리고 아래 버튼이 닫기입니다. 게임 중에는 게임 메뉴 > 설정, 아래 버튼이 게임 메뉴로 돌아가기입니다.
- 값은 바꾸는 즉시 적용되고 `settings.json`에 저장됩니다. 음량 슬라이더만 움직이는 동안은 메모리에 두고, 화면을 나갈 때(닫기·뒤로) 한 번 저장합니다(`commit()`).
- 화면 글자는 번역 키(`SETTINGS_*`, 영어 문장 키)를 쓰고, 번역이 없으면 영어로 보입니다.

---

## 4. 데이터 파일 (`SettingsModel.DATA_FILES`)

모든 파일은 사용자 폴더(`user://`) 안에 있습니다. 경로와 이름은 바꾸지 않습니다.

| 파일 | 내용 | 설정 초기화 때 |
|---|---|---|
| `settings.json` | 설정, 언어, 마지막 덱, 숨긴 안내, 서버 주소 | 플레이어 설정만 기본값으로 |
| `progress.json` (+ `.bak`) | 진행: 해금, 카드, 도전 과제, 플레이 기록 | 바뀌지 않음 |
| `Decks/` | 덱 (덱마다 한 파일), 기본 덱 | 바뀌지 않음 |
| `Saves/` | 게임 중 저장으로 만든 저장 파일 | 바뀌지 않음 |
| `Gfx/` | 내 배경, 카드 뒷면 | 바뀌지 않음 |
| `cache/` | 빠른 시작용 카드 데이터, 없으면 다시 만듦 | 바뀌지 않음 (캐시 비우기로만 비움) |
| `Sets/` | 카드 데이터, 내려받은 카드 이미지 | 바뀌지 않음 |

**백업:** progress.json은 저장할 때마다 이전 사본(`progress.json.bak`)을 둡니다. 덱과 저장 파일은 자동 백업이 없습니다. 보관하려면 사용자 폴더를 통째로 복사하라고 안내합니다. 화면에는 사용자 폴더의 실제 경로를 보이지 않고 "사용자 폴더 열기" 버튼만 둡니다.

---

## 5. 설정 초기화 범위

`SettingsModel.reset_player_settings(settings, keep)`:
- 플레이어 설정(2절 player)만 기본값으로 돌립니다. 기본값은 `CFConst.OS_DEFAULT_SETTINGS`(기기별)가 우선입니다.
- 설정 화면의 초기화는 언어와 전체화면을 유지합니다(`keep = ["lang", "fullscreen"]`). 화면이 갑자기 바뀌지 않게 하기 위해서입니다.
- 그 밖의 settings.json 키(마지막 덱, 숨긴 안내, 서버, 예전 해금 사본)는 그대로입니다.
- progress.json, Decks, Saves, Gfx는 다른 파일이라 건드리지 않습니다.

settings.json 전체 초기화(파일 삭제)는 개발자 메뉴의 위험 작업입니다.

---

## 6. 위험 작업 (개발자 메뉴 > Advanced)

예전에는 일반 설정(Advanced Settings 탭)에 있던 작업입니다. 개발자 권한(`dev_is_available()`)이 있을 때만 보이고, 실행 직전에도 권한을 다시 확인합니다. 각 작업은 지워지는 내용을 적은 확인 창을 거칩니다.

| 버튼 | 지우는 것 | 남는 것 |
|---|---|---|
| Clear cache | `user://cache`, 실패한 이미지 목록. 다음 시작 때 다시 만듦 | 나머지 전부 |
| Delete all card images | `user://Sets/images` (다시 받으려면 네트워크 필요) | 진행, 덱, 저장 |
| Delete resource packs at the next start | 사용자 폴더와 `Mods/`의 `.pck`/`.zip` (다음 시작 때) | 나머지 전부 |
| Delete settings.json | settings.json 전체 (마지막 덱, 숨긴 안내, 서버 설정, 예전 해금 사본 포함) 후 기본값 작성 | progress.json, 덱, 저장 |
| Delete everything | 사용자 폴더 전체. 되돌릴 수 없고 백업하지 않음 | 없음 |

덱 관리 화면의 "Reset all decks"(기존 기능, 자체 확인 창)는 그대로 덱 관리에 있습니다.

**고급 내부 설정:** 플레이어 설정이 다루지 않는 키(`advanced_keys`: player / state / legacy 제외, 숫자·문자·참거짓 값만). Apply는 모든 칸을 먼저 검사하고(`validate_advanced`: 저장된 값의 타입 유지, `RANGES`의 숫자 범위) 하나라도 틀리면 아무것도 저장하지 않고 오류를 표시합니다. Cancel은 저장된 값으로 되돌립니다.

---

## 7. 사용자 그래픽과 모드

- **내 그래픽:** `user://Gfx/wallpaper.png`(배경), `card_back_hero.png` / `card_back_encounter.png` / `card_back.png`(카드 뒷면). 카드 뒷면은 히어로·조우 전용 > 공통 > 기본 순으로 씁니다.
- **팬메이드·베타 카드 세트:** `enable_fanmade_sets`, `enable_beta_sets`. 바꾸면 캐시를 비우고 다시 시작 후 적용된다고 안내합니다.
- **리소스 팩:** 게임 폴더, 사용자 폴더, `user://Mods/`의 `.pck`/`.zip`을 시작할 때 읽습니다. 팩은 코드를 포함할 수 있으므로 믿을 수 있는 곳에서 받은 것만 넣으라고 화면에 안내합니다.

---

## 8. 진행 데이터 복구 안내

`cfc.progression.get_recovery_status()`의 상태별 표시 (`RecoveryNotice.gd`):

| 상태 | 제목 (영어 원문) | 데이터 손실 가능 |
|---|---|---|
| `none` | No recovery | 없음 |
| `recovered_from_backup` | Restored from backup | 마지막 변경 일부 |
| `rebuilt_from_settings` | Restored from the old settings | 새 진행 파일 이후의 기록 |
| `started_empty` | Progress started again | 있음 |
| `corrupt_unpreserved` | Read only | 이번 실행은 저장하지 않음 (읽기 전용) |

- 메인 메뉴: 확인하지 않은 안내(`pending_notice`)가 있으면 로딩 뒤 한 번 엽니다.
- 설정 > 데이터 관리, 개발자 메뉴 > Debug: 언제든 다시 볼 수 있습니다.
- "확인했습니다"를 누를 때만 `acknowledge_recovery_notice()`를 부릅니다. 닫기만 하면 다음에 또 보입니다. 자동으로 지우지 않습니다.
- 보존한 손상 파일은 개수만 보이고 경로는 보이지 않습니다. 지우지 않습니다.

---

## 9. 테스트

`Test/content/run_content_tests.sh` (격리 프로필 전용, `WC_TEST_PROFILE`):

| 모드 | 내용 |
|---|---|
| `settings` | 분류, 6개 탭, 값 적용·저장, 언어 변경 후 화면 갱신, 초기화 범위, 캐시 비우기, 복구 안내 상태별 표시·확인, 개발자 메뉴 섹션·권한·고급 설정 검사·위험 작업 확인 창(취소) |
| `settings_restart` | `settings` 직후 다시 시작해 저장된 값 확인 (파일 유지) |
| `ingame` | 전투 시작 후 게임 메뉴 항목, 게임 중 설정, 개발자 버튼 권한, 일시 정지 |

실제 사용자 데이터로 초기화·삭제를 시험하지 않습니다. 위험 작업은 테스트 프로필에서도 확인 창을 취소하는 경로와, 테스트용 표식 파일을 쓰는 캐시 비우기만 실행합니다.
