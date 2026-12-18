# PROGRESS — RemindCall

> 새 세션에서 "PROGRESS.md 읽고 이어서 해줘"라고 하면 이 파일부터 읽고 이어갑니다. 세션을 마칠 때 '현재 상태 / 다음 할 일 / 최근 변경'을 갱신합니다.
> 앱 규칙 원본(평소 읽지 않음): `/Volumes/Data/Project/_backup/app-claude-md/RemindCall.md` · 원본 전체 이력: `/Volumes/Data/Project/_backup/progress_20261217/RemindCall_PROGRESS.md`

## 프로젝트 개요
- RemindCall(iOS) · `/Volumes/Data/Project/RemindCall` · 먼저 읽을 문서 `README.md`, `PLAN.md`

## 현재 상태 (2026-12-17 기준)
- **1.3(9) 12-17 심사 재제출·대기**(8은 취소, 아이콘 라운드·귀/입 두께 축소 반영)(자동 출시 여부 미확인). 1.2(7)은 배포 완료, 4개 언어 문구·스크린샷 교체, 처리방침(Siri·빠른 메뉴 반영) 게시. 1.1.2는 배포 준비됨. 심사 결과 미확인.
- 12-17 추가(빌드 통과·설치, **기기 확인 전**): 생년월일·요일·띠·명리 카드, 최근 목록 정보 줄, 띠·명리 설정(영어 기본 끔, 끄면 별자리), 최근 행 정리, 스토어 문구. 푸시는 거절됨(원격에 2커밋, 리베이스 필요).
- 12-17 통화 기록 수정(빌드 통과·설치, **기기 확인 전**): 연결 확인창에서 취소하면 기록·후속 알림을 남기지 않음.
- 12-04 HIG 8건 반영(44pt·라이트 모드 카드·글자 크기·동작 줄이기·햅틱·홈 빠른 메뉴·즐겨찾기 편집), 목록 태그를 이름 줄에 배치, 상세 상단 버튼-사진 겹침 수정.

## 다음 할 일
- [ ] 기기 확인: 통화 후 최근 목록 즉시 반영(저장+백그라운드 작업 추가, `Services/PendingCall.swift`), 인물별 음력 생일 설정(카드의 '음력 생일' → `Services/LunarBirthday.swift`, `Views/Cards.swift`) — 1.3(9)에는 미포함, 다음 버전 대상
- [ ] 1.3 심사 결과 대응
- [ ] 푸시 거절 해결(원격 2커밋 리베이스 후 푸시)
- [ ] 생년월일·띠·명리 카드와 최근 목록 정보 줄 기기 확인(연도 있는 생일만 명리 표시) (`Services/BirthInfo.swift`, `Views/Cards.swift`, `Views/RecentsView.swift`)
- [ ] 로밍 후 즐겨찾기 사라짐: 아이폰에서 복구됐는지 확인, 안 되면 설치본 데이터를 복사해 원인 조사 (`Models/Models.swift`, `Views/FavoritesView.swift`)
- [ ] 다음 제출 때 새 광고 문구(`app-store/metadata-1.1.json`) 반영, 스크린샷·인스타 이미지·`app-store/` 아이콘을 새 아이콘으로 교체할지 결정
- [ ] 영어 최근 필터 "Note"→"Notes"(`Localizable.xcstrings`), pbxproj 기본 버전(1.0 (1))을 실제 버전에 맞출 것

## 주의사항 / 결정된 사항
- 통화 기록은 발신 버튼 즉시가 아니라 `Services/PendingCall.swift`가 보류했다가 앱이 백그라운드로 갈 때 기록한다(확인창 취소 구분). 확인창이 scenePhase를 inactive로 만든다는 가정이라 기기 확인 필요.
- 앱 아이콘 원본 `IconConcepts/icon-U-green-pinkcard.svg` → Chrome 헤드리스로 1024 PNG 렌더해 AppIcon에 복사.
- 버전·빌드 번호는 pbxproj가 아니라 archive 때 `MARKETING_VERSION=`·`CURRENT_PROJECT_VERSION=` 인자로 준다.

## 최근 변경
- 2026-12-18 — 통화기록 카드 최근 2개만 표시·나머지 카드 내부 스크롤, 상세화면 세로 끌어내리기 닫기 제거(스크롤 중 닫힘 방지; 닫기는 오른쪽 스와이프·⌄ 버튼) / 빌드 통과·기기 확인 전
- 2026-12-18 — 통화 기록 즉시 저장 보강, 인물별 음력 생일(양력 생일 자동 환산·윤달 자동, ContactProfile.useLunarBirthday 토글, D-day·알림 반영) 추가 / 빌드 통과·미설치
- 2026-12-17 — 아이콘 전화기 모서리 라운드·귀/입 두께 축소(IconConcepts svg→AppIcon.png), 1.3(9) 업로드 후 1.3(8) 취소·재제출 / 결과 대기, 기기 설치는 중단돼 재설치 필요
- 2026-12-17 — 1.3(8) 업로드·4개 언어 문구·스크린샷(screenshots-1.3) 교체·심사 제출 / 결과 대기, 기기에서 통화 취소 시 기록 안 남는지 확인, 푸시 미완(원격 2커밋 리베이스 필요)
- 2026-12-17 — 새 기능 스크린샷 4개 언어×4장 생성(`app-store/make_screenshots_1.3.py` → `app-store/screenshots-1.3/`, 아일랜드 가림) / 설정·상세 카드 화면은 미촬영
- 2026-12-17 — 확인창 취소 시 통화 기록 안 남기게 수정(PendingCall), 설치 / 기기 확인
- 2026-12-17 — 생년월일·띠·명리 카드, 최근 목록 정보 줄·행 정리, 띠·명리 설정, 스토어 문구, 설치 / 기기 확인, 푸시 거절
- 2026-12-04 — 처리방침 게시, 스크린샷 20장, 1.2(7) 제출, HIG 8건·목록 레이아웃 수정, 즐겨찾기 태그·생일 잘림 수정
