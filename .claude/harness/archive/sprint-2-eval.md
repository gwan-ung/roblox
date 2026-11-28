# Eval — Sprint 2: 플레이어 데이터 저장 — 2026-11-28

체크리스트 원본은 [sprint-2-plan.md](sprint-2-plan.md)의 완료 조건, P1~P16, S1~S5, 하드 임계값이다. 평가는 매번 독립 컨텍스트 Evaluator가 했다.

| 회차 | 판정 | 결함 | 처리 |
|------|------|------|------|
| 1 | FAIL | blocker 1, major 3, minor 4 | blocker는 같은 서버 빠른 재접속 시 데이터 유실. ProfileKeeper를 추가하고 협력 스케줄러로 동시성 spec을 만들어 8건 모두 수정 |
| 2 | PASS | blocker 0, major 0, minor 6 | 이전 8건 수정 확인. Evaluator의 독립 시뮬레이션(시나리오 93개)이 모두 통과. 새 minor 6건은 tech-debt-tracker 11번에 기록 |

2회차의 새 minor 결함:

- N1: 종료와 키 대기 시간을 실제 경과 시간이 아니라 대기 횟수로 센다. 부하가 크면 Roblox의 30초 한도를 넘길 수 있다.
- N2: 해제가 저장소 오류로 끝나면 메모리의 최신 데이터를 버린다. 같은 서버로 재접속하면 저장소의 낡은 값을 받는다.
- N3: 쓰기 경로에 테스트 공백이 있다. 해당 경로는 transform 미호출, 오류 상세, 표가 아닌 레코드, 검증 실패 뒤 Writing 해제, 종료 중 로드 성공 뒤 해제, KeyBusy 30초 경계, 종료 시간 초과 보고다.
- N4: 종료 중 취소된 로드를 "load failed"로 기록하고, 로드 실패 문구로 킥한다.
- N5: S6 절차가 같은 UserId 재접속을 보장하지 않는다. UserId가 같은지 확인하는 단계가 필요하다.
- N6: ProfileKeeper의 track이 예외를 만나면 busy와 inFlight를 되돌리지 않는다. 현재 그 경로에 도달할 방법은 없다.

실행하지 못한 항목:

- GitHub Actions (push 후 확인)
- Studio 플레이 테스트 S1~S6 (`docs/guides/setup.md`). 게시된 서버의 ServerStorage에 ProfileDebug가 없는지도 확인해야 한다.
