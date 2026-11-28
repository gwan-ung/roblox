# Tech Debt Tracker

우선순위 순. 해결하면 줄을 지우고 관련 문서를 고친다.

| # | 빚 | 영향 | 해결 방향 |
|---|----|------|-----------|
| 5 | 배포 파이프라인이 없다 | 출시가 수동 | Open Cloud로 플레이스 게시 워크플로 추가 |
| 7 | 패키지 관리자(Wally)를 쓰지 않는다 | 외부 라이브러리 도입 시 구성 필요 | 필요해질 때 Wally 설정 파일과 Packages 경로 추가 |
| 13 | 장벽 통과 충돌 그룹이 하나(`ZoneUnlocked`)뿐이다. 장벽이 있는 구역을 모두 해금해야 통과한다 | 3·4구역을 추가하면 2구역만 해금한 플레이어도 막힌다 | 구역별 충돌 그룹을 만든다. 캐릭터 파트는 그룹이 하나뿐이므로, 해금한 구역 조합별 그룹을 쓰거나 장벽마다 다른 방식(서버 측 위치 제한 등)을 검토한다 |
| 16 | Sprint 6 3차 평가 minor 3건 ([sprint-6-eval.md](../../.claude/harness/archive/sprint-6-eval.md)): 종료 중 오래된 보류의 확인 저장 실패가 StoreError로 보고됨, LogText가 U+061C·U+200B~200F·U+FEFF를 통과시킴, held.spec K7 설명이 현재 규칙과 다름 | 종료 중 불필요한 경고·킥(데이터 손실 없음), 로그 가독성, 다음 에이전트의 오해 | open이 실패를 돌려줄 때 closing이면 Reason.Closing. isHidden에 범위 추가와 spec. K7 설명 수정 또는 adopt.spec A3로 합치기. ProfileKeeper.luau가 299줄이라 먼저 모듈 분리를 검토 |
