# Eval — Sprint 3: Remote와 게임 행동 Service — 2026-11-28

체크리스트 원본은 [sprint-3-plan.md](sprint-3-plan.md)의 완료 조건, A1~A14, R1~R5, G1~G5, Studio R1~R6, 하드 임계값이다. 평가는 독립 컨텍스트 Evaluator가 했다.

| 회차 | 판정 | 결함 | 처리 |
|------|------|------|------|
| 1 | PASS | blocker 0, major 0, minor 9 | 뮤테이션 37개 중 비등가 생존 7개가 테스트 공백이다. Evaluator의 ActionService 시뮬레이션 22개 항목은 모두 통과했다. minor 9건은 tech-debt-tracker 12번에 기록했다 |

Evaluator가 확인한 것:
- 서버 권한 위반 경로가 없다.
- 조작된 인자(여분 인자, 표, 메타테이블, NaN, 1만 자 문자열)로 서버 오류가 나지 않는다.
- 스팸이 와도 경고는 1번만 남는다.
- 저장이 거부되면 조각과 쿨다운이 모두 보존된다.
- 두 플레이어가 같은 조각을 노리면 한 명만 얻는다(T13).

minor 9건:

| # | 내용 |
|---|------|
| 1 | Ok 휘두르기의 `SwingAccepted`를 확인하는 assert가 없다. 지워지면 쿨다운이 우회된다(서버 권한 관련이라 우선 수정) |
| 2 | ShardLedger의 수거 뒤 구역 개수 감소와 order 정리를 테스트하지 않는다(T19 장시간 실행) |
| 3 | 관측소 판정의 Y축을 테스트하지 않는다 |
| 4 | 환전 시 기존 별가루에 더하는지 테스트하지 않는다 |
| 5 | RateLimit NaN 테스트가 이미 있는 카운터에 가려진다 |
| 6 | `ShardLedger.list`가 돌려주는 조각의 Position이 동결되지 않았다 |
| 7 | 잘못된 인자 로그가 플레이어당 초당 최대 약 10줄 나온다. 개행을 이스케이프하지 않는다 |
| 8 | 퇴장 뒤 처리되는 Remote 이벤트가 RateLimit 상태를 다시 만들 수 있다(미검증) |
| 9 | 순수 모듈(PlayerActions, ShardLedger)이 NAMING 규칙의 `<Name>Service` 예외임을 문서에 적지 않았다. setup.md R3에 이동 방법이 없고, 사망 상태 Studio 절차도 없다 |

실행하지 못한 항목:
- GitHub Actions (push 후 확인)
- Studio 절차 R1~R6 (`docs/guides/setup.md`). 캐릭터 사망 직후 Swing과 Convert를 보내 변화가 없는지도 확인한다.
