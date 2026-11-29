# Sprint Contract — Sprint 14 출시 전 정리 — 2026-11-29

> 상태: **sign-off됨 — 2026-11-29 (사용자)**
> 근거: [spec.md](spec.md)(2026-11-29 sign-off, 결정 Q1~Q5, C1~C5). 이전 스프린트: [archive/sprint-13-plan.md](archive/sprint-13-plan.md)

## 목표 (1문장)

게임 동작을 바꾸지 않고 HudController를 250줄 이하로 줄이고, 서버 종료 때 순위를 쓰고, 좁은 화면에서 상점이 잘리지 않게 하고, 스크롤 제외와 기획 문서를 정리한다.

## 이번 계약에서 정하는 것 (Planner 권고, sign-off 때 함께 확인)

| # | 결정 | 이유 |
|---|------|------|
| D-S14-1 | 새 `client/Controllers/TimerController`로 옮기는 것: `renderTimer`, `onShowerState`, `onBonusState`, 0.25초 타이머 루프, 그리고 `onActionResult`의 보너스 포털 분기(`BonusNames.Action`). TimerController는 ShowerState·BonusState·ActionResult를 Start에서 직접 구독하고, HUD는 `HudController.views()`에 `Hud`(HudView.View)를 더해 받는다. HudController의 onActionResult는 보너스 포털 결과를 무시한다(TimerController가 처리) | spec C1·Q2. 같은 Remote를 두 곳이 구독해도 Roblox는 모두에게 전달한다 |
| D-S14-2 | 종료 쓰기 대상 계산은 순수 함수 `Earnings.pendingWrites(latest, written) -> { key }`(값이 숫자이고 written과 다른 키만, 정렬된 순서). LeaderboardService는 UserId를 키로 넘기고, BindToClose에서 대상마다 `task.spawn`으로 `LeaderboardStore.set`을 부른 뒤 모두 끝나거나 10초가 지날 때까지 0.1초 간격으로 기다린다. 끝나면 로그 한 줄 | spec C2·TC2. 순수 부분은 Lune으로 테스트 |
| D-S14-3 | 상점 폭은 순수 함수 `HudLayout.shopWidth(screenWidth) -> number`(spec TC1). HudController의 기존 `fitShop`이 높이와 함께 폭도 맞춘다(같은 AbsoluteSize 신호) | 새 연결 없이 기존 맞춤 경로 재사용 |
| D-S14-4 | 줄 글자 줄이기: `Theme.fitText(label, maxSize)`(TextScaled + UITextSizeConstraint 12~maxSize)를 더해 ShopView 줄의 Title·Effect와 PassShopView 줄의 Title·Effect에 쓴다. 버튼·머리글은 그대로 | 넓은 화면에서는 지금과 같은 크기, 좁을 때만 줄어든다 |
| D-S14-5 | ShopView.View에 `Title` 참조를 더하고 `enableScroll`은 `view.Title`, `view.Close`를 참조로 제외한다 | spec C4 |
| D-S14-6 | 기획 문서 보류 표에서 "텔레포트·속도 치트 탐지"를 지우고, MVP 밖 문단의 "텔레포트 치트 탐지"를 "이동 검사(Sprint 11)"로 맞춘다 | spec C5 |

## 작업 단위와 완료 조건

| # | 작업 | 검증 |
|---|------|------|
| 1 | `HudLayout.shopWidth` + spec | TC1 |
| 2 | `Earnings.pendingWrites` + spec | TC2 |
| 3 | TimerController 분리, HudController 정리(views에 Hud) | typecheck, 250줄, Studio 회귀 |
| 4 | LeaderboardService BindToClose 쓰기 + 로그 | Studio 로그 |
| 5 | Theme.fitText, ShopView·PassShopView 적용, fitShop 폭 맞춤 | Studio(Device Simulator 세로) |
| 6 | ShopView 참조 제외 | 코드·Studio |
| 7 | 문서: 기획 문서, setup.md 확인 절(T-1~T-4), QUALITY_SCORE | 문서 |
| 8 | 격리 평가 → Studio 플레이 테스트(에이전트) | 평가 PASS, 절차 기록 |

## 테스트 케이스

spec TC1~TC3. 더해서:

4. pendingWrites: 숫자가 아닌 값(NaN, 문자열, nil)은 대상에서 뺀다. 빈 표 → 빈 목록.
5. shopWidth 결과는 언제나 288 이상 460 이하.

### Studio 절차 (setup.md에 추가)

| # | 절차 | 기대 |
|---|------|------|
| T-1 | 플레이 시작, 유성우 타이머 보기 | "Next meteor shower m:ss"가 줄어든다, 유성우 시작·끝 알림 |
| T-2 | 보너스 포털 들어가기·끝까지 있기 | 섬 타이머, 시작(첫 발견 보상)·끝 알림이 이전과 같다. 쿨다운 중 포털 알림 |
| T-3 | 플레이 멈추기 | 출력에 "[LeaderboardService] close: wrote N, failed M, pending K" |
| T-4 | Device Simulator 세로(폭 320~375)에서 상점 열기 | 패널이 화면 안, 줄 글자는 12 px까지 줄고 그래도 길면 끝이 "…"(겹침 없음), Buy·Close가 눌린다. 가로·데스크톱은 이전과 같다 |

## 하드 임계값

- HudController 250줄 이하, 모든 파일 300줄 이하
- 종료 쓰기 대기 최대 10초
- 게임 규칙·문구·저장 데이터·Remote 목록 변경 0건
- 품질: selene 에러·경고 0, stylua 통과, typecheck 통과, 경계 테스트·Lune spec 전부 통과, rojo build 성공, gc ERROR 0
- 터치 대상 44 px 이상
- 평가: 격리 Evaluator PASS, major 0

## Out of Scope

- spec Out of Scope 그대로

## 비기능 요구

- DataStore 접근은 LeaderboardStore로만, pcall, 실패는 경고
- `layers.json`과 `known-violations.json`은 바꾸지 않는다

## 변경 이력

- 2026-11-29: 구현 메모(계약 변경 아님).
  - D-S14-1: HudController.onActionResult는 보너스 포털 결과를 일찍 돌려보낸다(HudModel.notice가 모르는 실패 코드를 "Something went wrong"으로 바꾸지 않게). HudController 225줄.
  - D-S14-2: BindToClose 대상은 UserId로 바꿔 `Earnings.pendingWrites`에 넘긴다. 결과 로그는 print 한 줄, 실패는 개별 warn.
  - D-S14-4: `Theme.fitText`(TextScaled + 12~maxSize 제한). 줄 높이가 그대로라 넓은 화면에서는 이전과 같은 글자 크기.
- 2026-11-29: spec C3·D-S14-4 변경(사용자 재-sign-off, 1차 평가 #1). 사유: 폭 320 세로 화면의 줄 글자 자리(116 px)에는 12 px로도 들어가지 않는 문구가 있다(Star Net 설명 약 230 px). 새 규칙: `Theme.fitText`가 TextService로 실제 폭을 재서 원래 크기→12 px로 줄이고, 12 px에서도 길면 한 줄 끝을 "…"(TextTruncate.AtEnd)로 자른다. 크기 고르기는 순수 함수 `HudLayout.fitSize(measure, maxSize, minSize, width)`로 테스트한다.
- 2026-11-29: 1차 평가(PASS, major 1 / minor 3) 후 수정 메모. #1 위 변경. #2 진행 중인 쓰기 값(`writing`)을 기록해 퇴장 쓰기와 종료 쓰기가 같은 값을 두 번 쓰지 않는다. #3 종료 로그에 끝나지 않은 수(`pending K`)를 더했다. #4 pendingWrites 순서 테스트.
- 2026-11-29: 2차 평가(PASS, major 0 / minor 5) 후 수정 메모. #1·#2 `write`는 쓰는 중인 값이 있으면 끝나길 기다린 뒤(최대 10초) 아직 필요할 때만 쓴다. 종료 쓰기도 같은 `write`를 써서 양방향 중복이 없고, 앞선 쓰기가 실패하면 다시 쓴다. #3 퇴장 뒤 끝난 쓰기는 written에 다시 기록하지 않는다. #4 정렬·경계 테스트 보강. #5 T-3·T-4 문구를 spec에 맞췄다.