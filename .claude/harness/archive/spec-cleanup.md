# Spec — 출시 전 정리 (Cleanup) — 2026-11-29

> 상태: **sign-off됨 — 2026-11-29 (사용자)**
> 근거: 2026-11-29 /grill(Q1~Q5 모두 사용자가 추천안 선택).
> 게임 기획 원본: [stardust-collector.md](../../docs/product-specs/stardust-collector.md). 이전 spec: [MVP](archive/spec-mvp.md), [유성우](archive/spec-meteor.md), [오로라 고원](archive/spec-aurora.md), [보너스 구역](archive/spec-bonus.md), [아트 맵](archive/spec-artmap.md), [출시 준비](archive/spec-launch.md), [리더보드·패스](archive/spec-leaderboard.md), [첫 접속 안내](archive/spec-onboarding.md)

## 목표 (1문장)

게임 동작은 그대로 두고, 평가에서 남은 빚 다섯 가지(HudController 크기, 종료 때 순위 쓰기, 좁은 화면 상점 폭, 스크롤 제외 방식, 낡은 기획 항목)를 정리해 출시 뒤 다음 기능을 바로 넣을 수 있게 한다.

## 결정 사항

| # | 결정 | 이유 |
|---|------|------|
| Q1 | 다섯 가지 모두 이번 스프린트에 넣는다 | 모두 작고 게임 동작을 바꾸지 않는다 |
| Q2 | HudController에서 유성우·보너스 섬 타이머 부분만 새 `TimerController`로 옮긴다(HUD 참조는 `HudController.views()`). 패스 상점은 그대로 둔다 | 타이머는 상태를 공유하지 않아 깨끗하게 떨어진다. 패스 상점은 스크롤 설정과 순서가 묶여 있다 |
| Q3 | 서버가 닫힐 때 바뀐 플레이어의 누적 별가루를 동시에 순위표에 쓰고 최대 10초 기다린다 | 30초 종료 한도를 프로필 저장(최대 25초)과 함께 쓴다. 프로필이 우선 |
| Q4 | 상점 패널 폭 = min(460, 화면 폭 − 32), 최소 288. 버튼 크기는 그대로, 줄 글자만 모자랄 때 줄인다(최소 12 px) | 버튼을 줄이면 터치 44 px 규칙에 걸린다. 세로 화면은 "잘리지 않고 눌린다"에 맞춘다 |
| Q5 | 자동 검사 + 종료 로그 한 줄 + Studio 회귀 | 동작을 바꾸지 않는 정리라 회귀 확인이 중심 |

## In Scope

- C1 TimerController: ShowerState·BonusState 수신, 0.25초 타이머 갱신, 유성우·보너스 섬 시작·끝 알림, 보너스 포털 알림(ActionResult의 보너스 부분)을 HudController에서 새 Controller로 옮긴다. 화면 문구·시점·동작은 바뀌지 않는다.
- C2 종료 때 순위 쓰기: LeaderboardService에 BindToClose. 마지막으로 쓴 값과 다른 플레이어만 동시에 쓰고, 모두 끝나거나 10초가 지나면 돌아간다. 퇴장 때 쓴 값과 같으면 다시 쓰지 않는다. 결과를 "[LeaderboardService] close: wrote N, failed M" 한 줄로 남긴다(실패는 개별 경고도).
- C3 상점 폭: 화면 폭에 맞춘 상점 패널 폭(위 규칙)을 순수 함수로 계산하고, 화면 크기가 바뀌면 다시 맞춘다. 업그레이드 줄과 Passes 줄의 제목·효과 글자는 실제 글자 폭을 재서 한 줄 안에 들어가게 줄어든다(12~원래 크기). 12 px에서도 길면 한 줄 끝을 "…"로 자른다(2026-11-29 사용자 재-sign-off, 1차 평가 #1). 글자끼리 겹치거나 줄 밖으로 넘치지 않는다. Buy·Close 버튼은 44 px 이상 그대로.
- C4 ShopView 스크롤 제외: 제목과 닫기 버튼을 이름이 아니라 View가 들고 있는 참조로 제외한다.
- C5 기획 문서: 보류된 결정 표의 "텔레포트·속도 치트 탐지"를 지운다(Sprint 11에서 이동 검사로 끝남). 다른 낡은 문구가 있으면 함께 맞춘다.

## Out of Scope

- 게임 규칙, 밸런스, 화면 문구, 저장 데이터, Remote 변경
- 패스 상점 부분 분리, 다른 파일 리팩터링
- 세로 화면 전용 디자인(줄 배치 변경 등)
- 순위표 쓰기 주기 변경

## 완료 조건

- [ ] HudController가 250줄 이하이고, 타이머 코드는 TimerController에 있다
- [ ] 유성우 타이머·알림, 보너스 섬 타이머·시작·끝 알림, 보너스 포털 알림이 이전과 같이 보인다
- [ ] Studio에서 플레이를 멈추면 "[LeaderboardService] close: wrote N, failed M" 로그가 보인다
- [ ] 폭 320 세로 화면(Device Simulator)에서 상점 패널 전체가 화면 안에 있고 Buy·Close가 눌린다. 줄 글자는 겹치지 않고, 너무 길면 끝이 "…"
- [ ] 넓은 화면(폭 ≥ 492)에서 상점 패널은 지금과 같은 460 폭이다
- [ ] ShopView.enableScroll에 이름 비교가 없다
- [ ] 기획 문서 보류 표에 끝난 항목이 없다

## 테스트 케이스 (입력 → 출력)

1. 상점 폭: 화면 폭 1920, 1024, 492 → 460. 480 → 448. 375 → 343. 320 → 288. 200 → 288(최소). 잘못된 폭(0, 음수, NaN, inf, 문자열) → 460
2. 종료 쓰기 선택(순수 함수로 둘 수 있으면): 마지막 값 {A=10, B=20}, 쓴 값 {A=10} → 쓸 대상 B만. 둘 다 같으면 대상 없음
3. 회귀: 기존 Luau spec, 경계·CI 테스트 전부 통과. Remote 목록 변경 없음

## 하드 임계값

- HudController 250줄 이하, 모든 파일 300줄 이하
- 종료 때 순위 쓰기 대기 최대 10초
- selene 에러·경고 0, stylua 통과, typecheck 통과, Luau spec·경계 테스트 전부 통과, rojo build 성공, gc ERROR 0
- 터치 대상 44 px 이상
- 격리 Evaluator PASS, major 0

## 비기능 요구

- 게임 동작·문구·저장 데이터 변경 없음(리팩터링 뒤 같은 입력 → 같은 화면)
- DataStore 접근은 server/Data/LeaderboardStore로만, 호출은 pcall
- `layers.json`과 `known-violations.json`은 바꾸지 않는다
