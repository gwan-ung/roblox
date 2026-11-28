# Tech Debt Tracker

우선순위 순. 해결하면 줄을 지우고 관련 문서를 고친다.

| # | 빚 | 영향 | 해결 방향 |
|---|----|------|-----------|
| 5 | 배포 파이프라인이 없다 | 출시가 수동 | Open Cloud로 플레이스 게시 워크플로 추가 |
| 7 | 패키지 관리자(Wally)를 쓰지 않는다 | 외부 라이브러리 도입 시 구성 필요 | 필요해질 때 Wally 설정 파일과 Packages 경로 추가 |
| 9 | Luau 러너의 "순수 모듈만" HINT가 일반 nil 인덱스 오류에도 붙고, typecheck의 네트워크 실패 메시지에 `FIX:` 줄이 없다 | 원인 안내가 틀리거나 부족할 수 있다 | HINT 조건을 `GetService`, `Parent` 같은 키로 좁히고, 네트워크 실패 시 FIX 안내 추가 |
| 11 | Sprint 2 저장 계층의 남은 minor 6건 (종료 대기를 대기 횟수로 셈, 해제 실패 시 메모리 데이터 버림, 쓰기 경로 테스트 공백, 종료 중 취소된 로드를 실패로 기록, S6 UserId 확인 단계 없음, track 예외 정리) | 부하가 큰 서버 종료나 저장소 장애 때 데이터 유실 위험이 남는다 | `.claude/harness/eval-checklist.md`의 N1~N6대로 수정한다. N2는 해제 실패 세션을 보류 목록에 남기는 방안이 있다 |
| 12 | Sprint 3의 남은 minor 9건 (SwingAccepted 미고정, 장부 수거 뒤 개수·order 정리 테스트, 관측소 Y축 테스트, 환전 합산 테스트, NaN 테스트 가림, list 위치 미동결, 거부 로그 빈도와 개행, 퇴장 뒤 이벤트, NAMING 예외와 Studio 절차 보강) | 1번은 지워지면 쿨다운이 우회된다(서버 권한). 나머지는 회귀 위험과 로그 품질 문제다 | `.claude/harness/eval-checklist.md`의 표대로 고친다. 1번을 가장 먼저 한다 |
| 13 | 장벽 통과 충돌 그룹이 하나(`ZoneUnlocked`)뿐이다. 장벽이 있는 구역을 모두 해금해야 통과한다 | 3·4구역을 추가하면 2구역만 해금한 플레이어도 막힌다 | 구역별 충돌 그룹을 만든다. 캐릭터 파트는 그룹이 하나뿐이므로, 해금한 구역 조합별 그룹을 쓰거나 장벽마다 다른 방식(서버 측 위치 제한 등)을 검토한다 |
| 14 | Sprint 4의 남은 minor (Terrain 검사 실패 미기록, ShardDebug NaN count 무경고, W5 X 범위 여유 0 허용, 옮겨진 조각 파트 잔존) | 진단 로그 누락과 회귀 위험이 작게 남는다 | `.claude/harness/archive/sprint-4-eval.md`의 남은 minor 목록대로 고친다 |
| 15 | Sprint 5의 남은 minor 7건 (대형 터치 화면 Shop 겹침, 겸용 기기 배치, 문구·상수 중복, 해금 가능 시 "unlock" 중복, HudModel spec 공백, 미사용 모델 필드) | 일부 기기에서 버튼이 겹치고, 이름을 바꾸면 입력이나 프롬프트가 조용히 깨질 수 있다 | `.claude/harness/archive/sprint-5-eval.md`의 남은 minor 목록대로 고친다 |
