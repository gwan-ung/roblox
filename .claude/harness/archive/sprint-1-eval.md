# Eval — Sprint 1: 밸런스 값과 경제·수집 순수 로직 — 2026-11-28

체크리스트 원본은 [sprint-1-plan.md](sprint-1-plan.md)의 완료 조건, E1~E14, K1~K11, 하드 임계값이다. 평가는 매번 독립 컨텍스트 Evaluator가 했다.

| 회차 | 판정 | 결함 | 뮤테이션 | 처리 |
|------|------|------|----------|------|
| 1 | PASS | blocker 0, major 1, minor 6 | 28개 중 23개 잡음 (등가 2) | 7건 모두 수정 |
| 2 | PASS | blocker 0, major 0, minor 3 | 72개 중 잡지 못한 비등가 뮤턴트는 테스트 공백으로 보고 | 이전 7건 수정 확인. 새 minor 3건은 tech-debt-tracker 10번에 기록 |

2회차의 새 minor 결함 (코드 동작은 모두 맞고, 회귀 테스트와 문서가 비어 있다):

- 가방 개수 검증 회귀 테스트. 합계가 유효한 정수가 되는 혼합 잘못된 가방이 필요하다.
- 입력 가드 회귀 테스트: isState의 잘못된 Stardust와 Upgrades, canSwing의 inf·NaN 시각, select의 inf 반경·NaN BagFree·Position 없는 조각·문자열이 아닌 id.
- `BalanceRules.spec.luau` 같은 통합 spec의 위치 예외가 testing.md에 없다. QUALITY_SCORE의 `server/Services` 코드 열이 부정확하다.

실행하지 못한 항목 (2회차 기준):

- GitHub Actions 실행 (push 후 확인)
- Studio: `rojo serve`로 동기화했을 때 `ServerScriptService.Server.Services`에 spec이 없는지, 플레이 시작 때 Loader 오류가 없는지
