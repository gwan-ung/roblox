# Eval — Sprint 4: 회색 상자 맵과 조각 스폰 — 2026-11-28

체크리스트 원본은 [sprint-4-plan.md](sprint-4-plan.md)의 완료 조건, W1~W8, P1~P9, Studio M1~M7, 하드 임계값이다. 평가는 매번 독립 컨텍스트 Evaluator가 했다.

| 회차 | 판정 | 결함 | 처리 |
|------|------|------|------|
| 1 | PASS | blocker 0, major 3, minor 7 | major 3건: 장벽 검사가 약함, Baseplate 템플릿으로 우회 가능, ShardDebug가 동작하지 않음. 9건 모두 수정 |
| 2 | PASS | blocker 0, major 1, minor 3 | major는 1차 수정 때 sign-off 없이 넣은 "Baseplate·SpawnLocation 삭제" 동작이었다. 사용자가 "경고만, 지우지 않음"을 골랐고 그대로 되돌렸다 |
| 3 (수정분만) | PASS | blocker 0, major 0, minor 2 | 이번 회차의 minor 2건은 tech-debt 14번에 기록했다 |

Evaluator가 확인한 것:
- 맵 동선과 장벽 우회 불가: 점프 거리와 높이를 직접 계산했다.
- 조각 스폰: 2만 틱 시뮬레이션에서 상한 위반 0회, 장부와 파트 불일치 0회였다.
- 폴더 삭제 복구, 루프 오류 격리, 디버그 비우기가 동작한다.
- MapService에 파괴적 동작이 없다.
- 2차 평가의 뮤테이션 56개 중 54개를 spec이 잡았다. 살아남은 2개는 등가다.

남은 minor (tech-debt 14번):
- `Terrain:CountCells` 실패를 기록하지 않는다(MapService).
- `ShardDebug` count가 NaN이면 경고하지 않는다.
- W5의 X 범위 기준은 여유가 0이어도 통과한다. 지금 값은 양쪽 12 studs 여유가 있다.
- 서버 스크립트가 조각 파트를 다른 곳으로 옮기면 옛 파트가 남는다.

실행하지 못한 항목:
- GitHub Actions (push 후 확인)
- Studio 절차 M1~M7 (`docs/guides/setup.md`)
- Sprint 3 R1 재확인
- 기본 템플릿 플레이스에서 `[MapService]` 경고가 나오는지(물체는 그대로 남아야 한다)
- Terrain 경고
