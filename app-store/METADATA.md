# App Store 제출 정보 — RemindCall 1.0

| 항목 | 값 |
|---|---|
| 번들 ID | com.addvalue.remindcall (확장: com.addvalue.remindcall.directory) |
| 앱 이름 | RemindCall |
| 부제목(30자) | 통화 전에 보는 연락처 카드 |
| 기본 언어 | 한국어 |
| 카테고리 | 주: 생산성 / 부: 유틸리티 |
| 연령 등급 | 4+ (모든 질문 "없음") |
| 가격 | 무료 |
| 저작권 | 2026 BS Jeon |
| 개인정보 처리방침 | https://outinletter.github.io/privacy-policy/remindcall.html |
| 지원 URL | https://github.com/outinletter/remindcall |
| 앱 프라이버시 | 데이터 수집 없음 (연락처는 기기 안에서만 사용, 앱 데이터는 사용자의 개인 iCloud) |
| 수출 규정 | 암호화 사용 안 함(표준 면제 포함 아님) → ITSAppUsesNonExemptEncryption = NO |
| 광고 식별자(IDFA) | 사용 안 함 |

## 프로모션 텍스트 (170자)

전화번호가 기억 안 나나요? 생일을 잊었나요? RemindCall이 카드 한 장으로 알려 드려요. 번호 뒷자리만 눌러도 누구인지 바로 확인!

## 설명

전화번호가 기억 안 나나요? 생일을 잊었나요? 상대가 무슨 띠인지 궁금한가요?

스마트폰을 쓰다 보면 상대의 이름만 보이고 번호도, 지난 대화도 기억나지 않습니다. RemindCall은 연락처의 번호·생일과 내가 남긴 메모를 한 장의 카드로 보여 줍니다.

■ 연락처 카드
- 생년월일, 태어난 요일, 띠, 명리(사주 세 기둥·오행) 정보
- 이름, 번호, 회사, 생일 D-day, 메모, 태그, 마지막 연락을 한 화면에
- 카드에서 바로 전화 걸기
- 오른쪽으로 밀거나 아래로 끌어 내려 닫기

■ 키패드 조회
- 번호 뒷자리만 눌러도 일치하는 연락처가 나타납니다
- 연락처에 없는 번호도 바로 전화할 수 있어요

■ 즐겨찾기와 정렬
- 자주 연락하는 사람을 카드로 모아 보기
- 이름순, 최근 연락순, 연락 오래된 순, 생일 임박순

■ 내 방식대로 표시
- 목록과 즐겨찾기 카드에 보여 줄 정보와 순서를 직접 선택
- 미리보기를 보며 바로 확인

■ 필요한 기능만 켜기 (설정에서 선택)
- 통화 후 메모 알림: 알림을 길게 눌러 앱을 열지 않고 메모 남기기
- 생일 알림: 당일 또는 하루 전
- 모르는 번호 이름표: 연락처에 없는 번호에서 전화가 올 때 이름표 표시

■ 개인정보
- 광고·분석·추적이 없고 계정도 필요 없습니다
- 연락처는 기기 밖으로 나가지 않으며, 메모와 설정은 나의 iCloud로만 동기화됩니다
- 통화 내용을 녹음하거나 문자·시스템 통화 기록을 읽지 않습니다

※ iOS 정책상 시스템 전화 앱의 통화 기록과 수신 화면에는 개입할 수 없습니다. 앱의 통화 기록은 RemindCall에서 전화 버튼으로 건 통화만 표시합니다.

## 키워드 (100자 이내)

연락처,전화,메모,생일,키패드,즐겨찾기,통화,전화번호,태그,카드,알림,번호조회,기억

## 심사 노트 (Notes for Review)

No account or sign-in is required. Please allow Contacts access on first launch; the app lists the reviewer's contacts as cards. If the test device has no contacts, add a few (with phone numbers and birthdays) to see the screens.

Data: contacts are read on device only and never sent anywhere. Notes, tags, favorites, and labels are stored with SwiftData in the user's private iCloud (CloudKit private database, container iCloud.com.addvalue.remindcall). There is no developer server, analytics, ads, or tracking.

How to review:
1. Contacts tab: search by name, number suffix, or Korean initials; tap a row to open the card; the green call button opens the iOS Phone app through a tel: URL. Slider/arrow buttons at the top set what is shown and the sort order.
2. Keypad tab: type digits; matching contacts appear above the keypad.
3. Favorites tab: add a favorite with the star on a card; the slider button sets which fields are shown and their order.
4. Recents tab: lists only calls started with RemindCall's call button (iOS does not allow reading the system call history).
5. Settings tab (all features are optional and off by default):
 - Post-call note reminder: after tapping the call button, a local notification arrives after the chosen delay; long-press it to type a note without opening the app.
 - Birthday reminders: local notifications for contacts' birthdays (up to 50 scheduled).
 - Unknown-number labels: the "RemindCallDirectory" Call Directory extension shows labels the user typed for numbers that are not in Contacts. Enable it in Settings > Apps > Phone > Call Blocking & Identification. The app never receives or stores incoming phone numbers.

The app does not record calls and does not read text messages or the system call log. Push notification entitlement (aps-environment) is used only by CloudKit sync; the app sends no remote notifications.

## 심사 노트 추가분 (2.1 Information Needed 응답, 2026-11-26)

Append the following to the Notes field above.

1. Screen recording: a screen recording captured on a physical iPhone (latest iOS), starting from app launch, is attached to App Review Information / linked here: <URL>. It shows Contacts permission, the Contacts tab, opening a card, the Keypad lookup, Favorites, Recents, the display settings sheet and the Settings toggles. The app has no account, login, user-generated content shared with other users, or paid features, so no registration/deletion/reporting/blocking flows exist.

2. Purpose and audience: iOS shows only a contact's name during calls and in the Phone app. RemindCall helps anyone who talks with many people (family, friends, clients, community members) recall who someone is before calling: it shows the number, company, birthday countdown, the user's own notes and tags, favorites, and the last time they called from the app, as one card. Optional reminders: post-call note prompt, birthday alerts, labels for unknown numbers.

3. Setup: no login or sample files needed. Allow Contacts on first launch. If the device has no contacts, add a few with phone numbers and birthdays. All main features are on the 5 tabs (Contacts, Favorites, Keypad, Recents, Settings). Settings features are optional and off by default.

4. External services: Apple frameworks only - Contacts (read only), SwiftData + CloudKit private database (iCloud sync of the user's own notes, tags, favorites), UserNotifications (local), CallKit Call Directory extension (user-typed labels for unknown numbers, stored in an App Group on device). No third-party SDKs, servers, analytics, ads, authentication, payment or AI services.

5. Regional differences: none. The app works identically in all regions. It is localized in Korean; layouts and features do not change by region. Phone-number matching handles Korean +82 numbers and local formats.

6. Regulated industry / protected material: not applicable. The app contains no third-party protected content; it only shows the user's own contacts and notes.
