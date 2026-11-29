# Tech Debt Tracker

우선순위 순. 해결하면 줄을 지우고 관련 문서를 고친다.

| # | 빚 | 영향 | 해결 방향 |
|---|----|------|-----------|
| 5 | 배포 파이프라인이 없다 | 출시가 수동 | Open Cloud로 플레이스 게시 워크플로 추가 |
| 7 | 패키지 관리자(Wally)를 쓰지 않는다 | 외부 라이브러리 도입 시 구성 필요 | 필요해질 때 Wally 설정 파일과 Packages 경로 추가 |
| 13 | 장벽 통과 충돌 그룹이 하나(`ZoneUnlocked`)뿐이다. 장벽이 있는 구역을 모두 해금해야 통과한다 | 3·4구역을 추가하면 2구역만 해금한 플레이어도 막힌다 | 구역별 충돌 그룹을 만든다. 캐릭터 파트는 그룹이 하나뿐이므로, 해금한 구역 조합별 그룹을 쓰거나 장벽마다 다른 방식(서버 측 위치 제한 등)을 검토한다 |
| 16 | Sprint 6 3차 평가 minor 3건 ([sprint-6-eval.md](../../.claude/harness/archive/sprint-6-eval.md)): 종료 중 오래된 보류의 확인 저장 실패가 StoreError로 보고됨, LogText가 U+061C·U+200B~200F·U+FEFF를 통과시킴, held.spec K7 설명이 현재 규칙과 다름 | 종료 중 불필요한 경고·킥(데이터 손실 없음), 로그 가독성, 다음 에이전트의 오해 | open이 실패를 돌려줄 때 closing이면 Reason.Closing. isHidden에 범위 추가와 spec. K7 설명 수정 또는 adopt.spec A3로 합치기. ProfileKeeper.luau가 299줄이라 먼저 모듈 분리를 검토 |
| 17 | Sprint 7 평가 minor ([sprint-7-eval.md](../../.claude/harness/archive/sprint-7-eval.md)): ProfileSchema 유성 키 우회 케이스 테스트 공백, 상태·Meteor 문자열 중복, 화면 문구 규칙 주석이 ShowerModel 미반영, 좁은 화면(폭 772 px 미만)에서 타이머와 Stats 패널 겹침 가능, 서버→클라이언트 전용 Remote에 FireServer 스팸 시 미처리 큐 경고 | 테스트 신뢰도, 유지보수(한쪽만 바꾸면 조용히 어긋남), 작은 휴대폰 UI | K2 목록에 Meteor·BeachMeteorMeteor·eachmeteor 추가. 상태·종류 이름을 shared/Config 한곳에 두고 순수 모듈에 인자로 넘기기. 주석 갱신. 좁은 화면 배치 규칙. 전용 Remote 정책(버리는 연결 등) |
| 18 | 유성우 하늘 효과·효과음이 없다 (spec 보류 사항) | 연출이 약하다 | 아트 맵 전환 때 함께 만든다 |
