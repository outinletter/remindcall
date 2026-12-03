# PROGRESS — RemindCall

> 새 세션에서 "PROGRESS.md 읽고 이어서 해줘" 라고 하면 이 파일부터 읽고 작업을 이어갑니다.
> **세션을 마칠 때마다 아래 '현재 상태 / 다음 할 일 / 최근 세션 로그'를 갱신하세요.**

_최초 생성: 2026-11-26 (자동 수집 정보 기반)_

## 프로젝트 개요
- **설명:** RemindCall  _(출처: README.md)_
- **유형:** iOS
- **경로:** `/Volumes/Data/Project/RemindCall`
- **먼저 읽을 문서:** `CLAUDE.md`, `README.md`, `PLAN.md`

## 현재 상태
- 1.1.1 (4) 승인(배포 준비됨, 수동 출시 대기). 1.1.2 (6) 새 아이콘 2026-11-29 심사 제출(자동 출시).

## 다음 할 일
- [ ] 로밍 후 즐겨찾기 사라짐: 아이폰에서 복구됐는지 확인. 안 되면 설치본의 데이터를 복사해 원인 조사 (`RemindCall/Models/Models.swift`, `Views/FavoritesView.swift`)
- [ ] 1.1.2 심사 결과 대응
- [ ] 스토어 스크린샷·`app-store/` 자료의 아이콘을 새 아이콘으로 교체할지 결정
- [ ] pbxproj 기본 버전(1.0 (1))을 실제 버전에 맞출 것 (`RemindCall.xcodeproj`)

## 주의사항 / 결정된 사항
- 앱 아이콘 원본은 `IconConcepts/icon-U-green-pinkcard.svg`. Chrome 헤드리스로 1024 PNG 렌더해 AppIcon에 복사.
- 버전·빌드 번호는 pbxproj가 아니라 archive 때 `MARKETING_VERSION=`·`CURRENT_PROJECT_VERSION=` 인자로 준다.

## 최근 세션 로그
<!-- 최신이 위로. 형식: YYYY-MM-DD — 한 일 / 남은 일 -->
- 2026-12-04 — 번호 키 정규화 보강·저장 키 보정·찾지 못한 즐겨찾기 표시, 푸시·설치 / 다음 심사 제출 미정
- 2026-11-29 — 1.1.2 (6) 심사 제출(4개 언어 업데이트 문구, 심사 메모에 아이콘만 변경 명시) / 결과 대기
- 2026-11-29 — 아이콘 SVG 재제작(대칭 전화기, 분홍 카드), 1.1.2 (6) 업로드·아이폰 설치 / 홈 화면 아이콘 확인
- 2026-11-29 — 새 앱 아이콘 적용, 1.1.2 (5) TestFlight 업로드 / 기기 확인
- 2026-11-26 — PROGRESS.md 생성
