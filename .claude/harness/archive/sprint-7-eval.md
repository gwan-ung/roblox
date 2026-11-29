# Sprint 7 평가 기록 — 유성우 이벤트 (2026-11-29)

계약: [sprint-7-plan.md](sprint-7-plan.md). spec: [spec.md](../spec.md). 평가는 독립 컨텍스트 Evaluator(서브에이전트)가 했다.

## 판정

| 차수 | 판정 | blocker / major / minor | 조치 |
|------|------|------------------------|------|
| 1차 | **PASS** | 0 / 0 / 7 | 코드 수정 없이 기록. minor는 tech-debt 17번으로 넘겼다. #2(계약 해석)는 사용자 sign-off로 확정 |

## Evaluator가 실행한 검증

- 경계 테스트 21개 OK, typecheck 통과, Luau spec 25개 전부 통과
- selene 에러·경고 0, stylua 통과, rojo build 성공, gc ERROR 0, arch 위반 0
- 저장소 밖 Lune 프로브
  - 일정: 경계, 부동소수, 2^53까지 확인
  - skipTo: 2000회씩 누적해도 어긋나지 않음
  - 조각 틱 1300초 시뮬레이션: 평소 조각 회귀 0, 최대 80
  - 가방 키 15종: Economy, ProfileSchema, HudModel, convert의 판정이 모두 같음
  - 기존 프로필: 깊은 비교로 왕복이 같음
  - 조작된 인자: 영향 없음
- 뮤테이션 8종 중 7종을 테스트가 잡았다. 살아남은 1종은 결함 #1이다.

## Studio 플레이 테스트 (에이전트가 화면 제어로 실행, 2026-11-29)

| # | 결과 | 관찰 |
|---|------|------|
| P1 | 통과 | 플레이 시작 직후 "Next meteor shower 2:52". 7초 뒤 2:45로, 1초마다 줄어든다 |
| P2 | 통과 | `skipTo("warning")`: "Meteor shower in 30s — empty your bag!" 알림이 뜨고, 타이머가 "0:30"부터 센다 |
| P3 | 통과 | 예고 30초가 지나 저절로 시작했다. 금색 조각이 떨어지며 나타나고, 타이머는 금색 "Meteor shower! 0:55"다. `ShardDebug count` = 80, 해변 유성 10 |
| P4 | 통과 | 유성 조각을 잡아 가방이 Beach 3, BeachMeteor 1이 됐다. 유성우가 끝난 뒤 환전해 "+8 Stardust"(3 + 5×1)를 받고 700 → 708 |
| P5 | 통과 | 종료 때 금색 조각이 모두 사라지고 "The meteor shower has ended"가 뜬다. 타이머는 "Next meteor shower 7:00"(그 뒤 6:54)이고, 가방의 유성 조각은 남았다 |
| P6 | 통과 | 로컬 서버에서 유성우를 시작하고 22초 뒤 Player1이 접속했다. 접속하자 금색 조각과 "Meteor shower! 0:31"이 보인다. 10:54:05.34에 클라이언트 "0:16", 서버 기준 남은 15.55초로 1초 안에서 같다 |
| 추가 | 확인 | iPhone XR 에뮬레이션에서 타이머 패널과 Stats 패널이 겹치지 않는다(간격이 좁음). 폭 772 px 미만 화면에서는 겹칠 수 있다(결함 #6, 계산) |

## minor 7건 (tech-debt 17번)

1. ProfileSchema 유성 키 검증의 테스트 공백. `Meteor`, `BeachMeteorMeteor`, `beachmeteor`를 저장 데이터에서 거부하는 케이스가 없다(구현은 맞음)
2. 계약 문구와 다른 구현(클라이언트 타이머 루프, ShowerController를 HudController에 통합). 2026-11-29 사용자 sign-off로 계약 해석 확정
3. 상수 중복: 상태 문자열(MeteorSchedule.Phase, ShowerModel.Phase), "Meteor"(ShardLedger.Kind, Economy.Kind, ShardSpawner 리터럴, Balance.Shower.BagSuffix)
4. tech-debt 갱신 누락 → 이 기록과 함께 갱신했다
5. 화면 문구 규칙 주석(HudModel·UiText의 "화면 전용 문구는 HudModel")이 ShowerModel을 반영하지 않는다. "Meteor shower!"가 두 번 정의되어 있다
6. 폭 772 px 미만 화면에서 타이머 패널과 Stats 패널이 겹칠 수 있다
7. 서버→클라이언트 전용 Remote(ShowerState, StateChanged, ActionResult)에 클라이언트가 FireServer를 스팸하면 미처리 큐 경고가 난다(게임 상태 영향 없음, 기존 패턴)
