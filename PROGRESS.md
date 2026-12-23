# PROGRESS — RemindCall

> 새 세션에서 "PROGRESS.md 읽고 이어서 해줘"라고 하면 이 파일부터 읽고 이어갑니다. 세션을 마칠 때 '현재 상태 / 다음 할 일 / 최근 변경'을 갱신합니다.
> 앱 규칙 원본(평소 읽지 않음): `/Volumes/Data/Project/_backup/app-claude-md/RemindCall.md` · 원본 전체 이력: `/Volumes/Data/Project/_backup/progress_20261217/RemindCall_PROGRESS.md`

## 프로젝트 개요
- RemindCall(iOS) · `/Volumes/Data/Project/RemindCall` · 먼저 읽을 문서 `README.md`, `PLAN.md`

## 현재 상태 (2026-12-23 기준)
- **1.5(11) 12-20 심사 제출됨**(결과는 ASC 확인 필요). 일본어 이름·부제목(`app-store/metadata-ja.md`)은 미적용.
- 12-23 추가분(아이콘 전화기 90%, 화면 테마 선택+다크 그라데이션, 키패드 글라스, 즐겨찾기·키패드 목록을 연락처 행으로 통일, 연락처 검색창을 제목 줄로) — 빌드·iPhone 설치·실행함, **화면 확인 전**, 다음 버전 대상. 이후 연락처 머리줄 수정(제목이 …로 접힘·검색창 잘림)은 iPhone 설치·실행함(12-23), 화면 확인 전.

## 다음 할 일
- [ ] 기기 확인(12-23 디자인 감수분): 다크 배경 밝기, 밝은 화면 키패드 눌림, 최근 탭 메모 아이콘 색·펼친 행 높이, 즐겨찾기 배지 (`Views/Theme.swift`, `Views/KeypadView.swift`, `Views/RecentsView.swift`, `Views/RootView.swift`)
- [ ] 기기 확인(12-23 설치분): 연락처 제목 줄 검색창 폭·키보드, 다크 테마 그라데이션 가독성, 키패드 글라스, 즐겨찾기 행(편집·순서 이동) (`Views/ContactListView.swift`, `Views/Theme.swift`, `Views/KeypadView.swift`, `Views/FavoritesView.swift`)
- [ ] 기기 확인: 통화 후 최근 목록 즉시 반영(저장+백그라운드 작업 추가, `Services/PendingCall.swift`), 인물별 음력 생일 설정(카드의 '음력 생일' → `Services/LunarBirthday.swift`, `Views/Cards.swift`) — 1.3(9)에는 미포함, 다음 버전 대상
- [ ] 1.5 심사 결과 대응(제출 12-20). 일본어 이름·부제목(metadata-ja.md)은 승인 후 앱 정보에서 적용 검토
- [ ] 생년월일·띠·명리 카드와 최근 목록 정보 줄 기기 확인(연도 있는 생일만 명리 표시) (`Services/BirthInfo.swift`, `Views/Cards.swift`, `Views/RecentsView.swift`)
- [ ] 로밍 후 즐겨찾기 사라짐: 아이폰에서 복구됐는지 확인, 안 되면 설치본 데이터를 복사해 원인 조사 (`Models/Models.swift`, `Views/FavoritesView.swift`)
- [ ] 다음 제출 때 새 광고 문구(`app-store/metadata-1.1.json`) 반영, 스크린샷·인스타 이미지·`app-store/` 아이콘을 새 아이콘으로 교체할지 결정

## 주의사항 / 결정된 사항
- 일본어 읽기는 일본 지역·일본어 언어일 때만 한자 이름에 추정값을 쓴다(필드에 후리가나가 있으면 항상 그것). 일본 후속 기능(할 말 메모·折り返し 알림·위젯·회사/직함·和暦)은 미착수.
- 통화 기록은 발신 버튼 즉시가 아니라 `Services/PendingCall.swift`가 보류했다가 앱이 백그라운드로 갈 때 기록한다(확인창 취소 구분). 확인창이 scenePhase를 inactive로 만든다는 가정이라 기기 확인 필요.
- 앱 아이콘 원본 `IconConcepts/icon-U-green-pinkcard.svg` → Chrome 헤드리스로 1024 PNG 렌더해 AppIcon에 복사.
- 버전·빌드 번호는 pbxproj가 아니라 archive 때 `MARKETING_VERSION=`·`CURRENT_PROJECT_VERSION=` 인자로 준다.

## 최근 변경
- 2026-12-23 — apple-design-guide 감수: 다크 배경 대비(대비 증가 시 빛 번짐 끔), 키 눌림 표시, 44pt 터치 영역, 키패드 글꼴(light 제거·11pt), 통화·메모 아이콘 색(callGreen/indigo)+VoiceOver, 비활성 버튼 흐리게, 즐겨찾기 배지는 즐겨찾기 생일만 / iPhone 설치함, 화면 확인 전
- 2026-12-23 — HIG 점검: 표시 설정 미리보기 상단 고정·카드 모양, 상세 화면 상단 버튼 고정 줄+다크 배경, 검색창 44pt, 태그 시트 medium, 키패드 결과 구분선, 이름표 관리 테마 / iPhone 설치함, 화면 확인 전
- 2026-12-23 — 화면 캡처 5장 기준 일관성 수정: 모든 탭 공통 머리줄(`pageHeader`, Theme.swift), 최근 행 높이·글자 통일, 안내 문구 `ListHint`, 설정 '화면 테마' 소제목, +8210 번호 하이픈 / iPhone 설치함, 화면 확인 전
- 2026-12-23 — 연락처 윗줄에서 제목이 …로 접히고 검색창이 잘려, 내비게이션 바를 숨기고 직접 만든 머리줄로 교체(안내문 '검색') / iPhone 설치함, 화면 확인 전
- 2026-12-23 — 아이콘 전화기 90%, 화면 테마(시스템/밝게/어둡게, `appTheme`)+전화 앱풍 다크 그라데이션, 키패드 리퀴드 글라스, 즐겨찾기 카드→연락처 행(ContactRow)·키패드 검색 결과 동일 행, 연락처 검색창 제목 줄 배치 / iPhone 설치함, 화면 확인 전
- 2026-12-20 — 1.5(11) 업로드·일본어 스크린샷 5장 제작·교체(실기기 캡처 IMG_0352~0356)·What's New 4개 언어·일본어 설명/프로모션/키워드·심사 메모 갱신 후 심사 제출 / 결과 대기
- 2026-12-19 — 일본어 스토어 문구 초안 작성(app-store/metadata-ja.md: 이름·부제목·프로모션·키워드·What's New·설명). 미적용(1.4 심사 중), 다음 버전 때 ASC 입력, 키워드 글자 수는 ASC 표시로 확인
- 2026-12-19 — 일본어 스크린샷용 데모: ja 샘플 번호 090, 읽기(후리가나) 부여. 실행: devicectl process launch ... -- -demoMode YES -AppleLanguages "(ja)" -AppleLocale ja_JP / 설치·실행함, 캡처는 사용자 기기에서
- 2026-12-19 — 일본 현지화 1~3: 검색 안내·번호 입력 예시 일본식, 미리보기 샘플 090, 키패드 이름 찾기에 가나 행(あ1~わ0) 추가, 일본어 UI 사주 기본 끔(별자리)·용어 命式→四柱推命 / 빌드 통과·미설치. 남은 일: 일본어 스토어 문구·스크린샷(010 번호 노출)
- 2026-12-19 — 일본 대응 1단계: +81=0xx 키 통일(PhoneKey), 일본식 번호 서식(기기 지역 JP), 이름표 e164 81 지원, 후리가나(phonetic 필드·CFStringTokenizer 추정)로 정렬·あ행 구역·かな/로마자 검색(Services/JapaneseReading.swift, ContactInfo.reading) / 빌드 통과·미설치, 기기 확인 필요(일본어 연락처)
