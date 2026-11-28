# Eval — Sprint 5: 랜턴 그물, 상태 동기화, HUD와 상점 — 2026-11-28

체크리스트 원본은 [sprint-5-plan.md](sprint-5-plan.md)의 완료 조건, V1~V9, Studio U1~U9, 하드 임계값이다. 평가는 매번 독립 컨텍스트 Evaluator가 했다.

| 회차 | 판정 | 결함 | 처리 |
|------|------|------|------|
| 1 | PASS | blocker 0, major 2, minor 7 | major는 모바일 Shop 버튼과 점프 버튼 겹침, 스트리밍에서 장벽 프롬프트 재등장. 9건 모두 수정 |
| 2 | PASS | blocker 0, major 0, minor 7 | 이전 결함 8건이 고쳐짐. #7은 계약 문구 정정(위임 결정)으로 정리했다. 새 minor 7건은 tech-debt 15번(Sprint 6) |

Evaluator가 확인한 것 (통합 시뮬레이션 25개 항목 PASS):
- 서버 권한 위반 경로가 없다.
- 다른 플레이어 데이터를 보내지 않는다.
- 로드 직후 정확히 1회 보내고, 퇴장 뒤에는 보내지 않는다.
- 같은 프레임의 변경은 1회로 묶는다.
- yield하는 구독자가 있어도 판정→저장→수거의 원자성이 유지된다.
- RequestSync는 초당 2회로 제한된다.
- HudModel 뮤테이션 45개 중 40개를 잡았다.

남은 minor (tech-debt 15번):
1. 대형 터치 화면에서 Shop 버튼이 점프 버튼과 10 px 겹친다.
2. 터치와 키보드를 함께 쓰는 기기에서는 배치가 한 번만 정해진다.
3. "Stardust" 문구가 UiText와 HudModel에 중복되어 있다. 서버가 PromptText 형식을 따로 조립한다. "×" 리터럴이 흩어져 있다.
4. 해금할 수 있을 때 프롬프트에 "unlock"이 다시 두 번 나온다.
5. HudModel spec 공백: NotLoaded 문구, "Ready" 힌트, inf 별가루.
6. 화면이 쓰지 않는 모델 필드가 있다.
7. 서버와 클라이언트 사이에 상수가 중복되어 있다: "LanternNet", "World", 등불 크기와 밝기.

실행하지 못한 항목:
- GitHub Actions (push 뒤 확인)
- Studio U1~U9 (`docs/guides/setup.md`). 태블릿 에뮬레이션과 StreamingEnabled 켬·끔을 포함한다.
