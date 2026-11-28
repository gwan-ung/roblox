# Tech Debt Tracker

우선순위 순. 해결하면 줄을 지우고 관련 문서를 고친다.

| # | 빚 | 영향 | 해결 방향 |
|---|----|------|-----------|
| 4 | Remote 호출 빈도 제한 모듈이 없다 | Remote 스팸에 취약 | 첫 Remote를 추가할 때 함께 구현 |
| 5 | 배포 파이프라인이 없다 | 출시가 수동 | Open Cloud로 플레이스 게시 워크플로 추가 |
| 7 | 패키지 관리자(Wally)를 쓰지 않는다 | 외부 라이브러리 도입 시 구성 필요 | 필요해질 때 Wally 설정 파일과 Packages 경로 추가 |
| 8 | 하네스 Python 스크립트 출력 인코딩이 제각각이다. `scripts/arch/check.py`와 `scripts/gc/run_all.py`는 Windows에서 출력을 리디렉션하면 cp949로 쓰다가 크래시하거나 글자가 깨진다 | 에이전트 도구(파이프)에서 위반 보고를 못 읽을 수 있다 | `scripts/luau`처럼 시작할 때 stdout을 UTF-8로 재설정하는 공통 처리를 모든 스크립트에 적용 |
| 9 | Luau 러너의 "순수 모듈만" HINT가 일반 nil 인덱스 오류에도 붙고, typecheck의 네트워크 실패 메시지에 `FIX:` 줄이 없다 | 원인 안내가 틀리거나 부족할 수 있다 | HINT 조건을 `GetService`, `Parent` 같은 키로 좁히고, 네트워크 실패 시 FIX 안내 추가 |
| 10 | Sprint 1 순수 모듈의 입력 가드에 회귀 테스트가 부족하다. 통합 spec(`src/server/Services/BalanceRules.spec.luau`)의 위치 예외가 문서에 없다 | 가드를 실수로 지워도 spec이 통과할 수 있다. NaN·inf 별가루 구매 성공이 그 예다 | `.claude/harness/eval-checklist.md`의 2회차 minor 3건대로 테스트와 testing.md, QUALITY_SCORE를 보강 |
| 11 | Sprint 2 저장 계층의 남은 minor 6건 (종료 대기를 대기 횟수로 셈, 해제 실패 시 메모리 데이터 버림, 쓰기 경로 테스트 공백, 종료 중 취소된 로드를 실패로 기록, S6 UserId 확인 단계 없음, track 예외 정리) | 부하가 큰 서버 종료나 저장소 장애 때 데이터 유실 위험이 남는다 | `.claude/harness/eval-checklist.md`의 N1~N6대로 수정한다. N2는 해제 실패 세션을 보류 목록에 남기는 방안이 있다 |
