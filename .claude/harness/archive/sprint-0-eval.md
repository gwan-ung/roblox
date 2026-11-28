# Eval — Sprint 0: 도구 체인과 검증 인프라 — 2026-11-28

체크리스트 원본은 [sprint-0-plan.md](sprint-0-plan.md)의 완료 조건, C1~C9, 하드 임계값이다. 평가는 매번 독립 컨텍스트 Evaluator가 했다.

| 회차 | 판정 | 결함 | 처리 |
|------|------|------|------|
| 1 | PASS | blocker 0, major 1, minor 6 | 7건 모두 수정 |
| 2 | PASS | blocker 0, major 0, minor 3 | 이전 7건이 고쳐진 것 확인. 새 minor 3건은 tech-debt-tracker 8·9번에 기록 |

실행하지 못한 항목 (2회차 기준):
- GitHub Actions 실제 실행 (tracker 6번, 첫 push로 확인)
- 깨끗한 체크아웃에서 `rokit install`
- `make ci` 자체 (이 PC에 make가 없어서 같은 명령을 순서대로 직접 실행)
- 콘솔 코드페이지가 cp949인 PowerShell에서 출력을 파이프로 받을 때의 화면 표시
