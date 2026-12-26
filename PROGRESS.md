# PROGRESS — RemindCall

> 새 세션에서 "PROGRESS.md 읽고 이어서 해줘"라고 하면 이 파일부터 읽고 이어갑니다. 세션을 마칠 때 '현재 상태 / 다음 할 일 / 최근 변경'을 갱신합니다.
> 앱 규칙 원본(평소 읽지 않음): `/Volumes/Data/Project/_backup/app-claude-md/RemindCall.md` · 원본 전체 이력: `/Volumes/Data/Project/_backup/progress_20261217/RemindCall_PROGRESS.md`

## 프로젝트 개요
- RemindCall(iOS) · `/Volumes/Data/Project/RemindCall` · 먼저 읽을 문서 `README.md`, `PLAN.md`

## 현재 상태 (2026-12-23 기준)
- **1.6(12) 12-24 심사 제출, 심사 대기 중**(자동 출시). 1.5는 출시됨. 일본어 이름·부제목(`app-store/metadata-ja.md`)은 미적용.
- 12-23 추가분(아이콘 전화기 90%, 화면 테마 선택+다크 그라데이션, 키패드 글라스, 즐겨찾기·키패드 목록을 연락처 행으로 통일, 연락처 검색창을 제목 줄로) — 빌드·iPhone 설치·실행함, **화면 확인 전**, 다음 버전 대상. 이후 연락처 머리줄 수정(제목이 …로 접힘·검색창 잘림)은 iPhone 설치·실행함(12-23), 화면 확인 전.

## 다음 할 일
- [ ] 1.6 심사 결과 확인. 다음 제출 때 상세 화면 스크린샷 추가, 최근·즐겨찾기 스크린샷 갱신(펼치기 화살표·ⓘ), 심사용 화면 녹화 새로 첨부 (`app-store/`)
- [ ] 기기 확인: 상세 화면 배치·버튼, 닫은 뒤 밝은 테마 복귀, 메모 입력 (`Views/CallCardView.swift`)
- [ ] 기기 확인: 즐겨찾기·연락처 표시 설정 시트(미리보기 잘림 없음, 행 높이, 순서 이동) (`Views/InfoField.swift`)
- [ ] 기기 확인(12-23 디자인 감수분): 다크 배경 밝기, 밝은 화면 키패드 눌림, 최근 탭 메모 아이콘 색·ⓘ 버튼, 즐겨찾기 배지 (`Views/Theme.swift`, `Views/KeypadView.swift`, `Views/RecentsView.swift`, `Views/RootView.swift`)
- [ ] 기기 확인(12-23 설치분): 연락처 검색창(제목 아래)·머리줄 여백·키보드, 다크 테마 그라데이션 가독성, 키패드 글라스, 즐겨찾기 행(편집·순서 이동) (`Views/ContactListView.swift`, `Views/Theme.swift`, `Views/KeypadView.swift`, `Views/FavoritesView.swift`)
- [ ] 기기 확인: 통화 후 최근 목록 즉시 반영(저장+백그라운드 작업 추가, `Services/PendingCall.swift`), 인물별 음력 생일 설정(카드의 '음력 생일' → `Services/LunarBirthday.swift`, `Views/Cards.swift`) — 1.3(9)에는 미포함, 다음 버전 대상
- [ ] 일본어 이름·부제목(metadata-ja.md) 적용 검토
- [ ] 생년월일·띠·명리 카드와 최근 목록 정보 줄 기기 확인(연도 있는 생일만 명리 표시) (`Services/BirthInfo.swift`, `Views/Cards.swift`, `Views/RecentsView.swift`)
- [ ] 로밍 후 즐겨찾기 사라짐: 아이폰에서 복구됐는지 확인, 안 되면 설치본 데이터를 복사해 원인 조사 (`Models/Models.swift`, `Views/FavoritesView.swift`)
- [ ] 스크린샷·인스타 이미지·`app-store/` 아이콘을 새 아이콘으로 교체할지 결정

## 주의사항 / 결정된 사항
- 일본어 읽기는 일본 지역·일본어 언어일 때만 한자 이름에 추정값을 쓴다(필드에 후리가나가 있으면 항상 그것). 일본 후속 기능(할 말 메모·折り返し 알림·위젯·회사/직함·和暦)은 미착수.
- 통화 기록은 발신 버튼 즉시가 아니라 `Services/PendingCall.swift`가 보류했다가 앱이 백그라운드로 갈 때 기록한다(확인창 취소 구분). 확인창이 scenePhase를 inactive로 만든다는 가정이라 기기 확인 필요.
- 앱 아이콘 원본 `IconConcepts/icon-U-green-pinkcard.svg` → Chrome 헤드리스로 1024 PNG 렌더해 AppIcon에 복사.
- 버전·빌드 번호는 pbxproj가 아니라 archive 때 `MARKETING_VERSION=`·`CURRENT_PROJECT_VERSION=` 인자로 준다.

## 최근 변경
- 2026-12-26 — 30일 안 생일 표기를 `D-5 · 10월 2일`로(모든 화면 공통) / 설치, 화면 확인 전 (`Services/ContactsStore.swift`)
- 2026-12-26 — 즐겨찾기 사진 카드: 글자 대비 높임(옅은 배경+테두리), 사진에 전화 배지, 격자 안내 문장 삭제 / 설치, 화면 확인 전 (`Views/FavoritesView.swift`)
- 2026-12-26 — 즐겨찾기 큰 사진 카드에도 연락처 표시 설정 항목(생일·회사·번호·메모·태그 등)을 표시 / 설치, 화면 확인 전 (`Views/FavoritesView.swift`)
- 2026-12-24 — 최근의 전체·통화·메모 탭과 즐겨찾기 표시 설정 버튼 삭제, 두 화면 목록이 연락처 표시 설정을 따름 / 빌드만, 미설치
- 2026-12-24 — 즐겨찾기 사진 카드: 표시 설정 버튼은 목록 보기에만, 카드는 이름·메모(없으면 번호)·임박 생일만 (미리보기가 화면을 덮던 것 해결), 편집 화면은 간결한 행·완료 버튼만(밀기 동작 충돌 제거) / 설치, 화면 확인 전
- 2026-12-24 — 즐겨찾기 원형 사진 96pt로 축소, +82 번호를 010-으로 표시, 즐겨찾기 카드가 표시 설정 순서·항목 반영, 머리줄 순서 통일, 설정 섹션 정리, 최근 전체 지우기는 선택한 종류만 / 설치, 화면 확인 전
- 2026-12-24 — 즐겨찾기 균형: 머리줄 버튼 오른쪽 정렬, 목록을 둥근 카드 행으로, 마지막 연락을 정보 줄로, 카드 높이 맞춤 / 설치, 화면 확인 전
- 2026-12-24 — 즐겨찾기 큰 사진 카드의 사진을 원형·가운데 정렬로 / 설치, 화면 확인 전
- 2026-12-24 — 다크 테마에서 목록 행이 검게 보이던 것 수정(행 배경 투명, `Views/Theme.swift` themedRow) / 빌드만, 화면 확인 전
- 2026-12-24 — 즐겨찾기 기본을 큰 사진 2열 카드로, 머리줄 버튼으로 목록 전환(편집 중엔 목록) / 빌드만, 미설치. 1.6 심사분에는 미포함 (`Views/FavoritesView.swift`)
