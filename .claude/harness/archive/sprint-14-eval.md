# Sprint 14 평가 기록 — 출시 전 정리 (2026-11-29)

계약: [sprint-14-plan.md](sprint-14-plan.md). spec: [spec.md](../spec.md). 평가는 독립 컨텍스트 Evaluator(서브에이전트)가 했다.

## 판정 이력

| 차수 | 판정 | blocker / major / minor | 조치 |
|------|------|------------------------|------|
| 1차 | PASS | 0 / 1 / 3 | #1 폭 320 세로 화면 줄 글자(116 px)가 12 px로도 안 들어가 겹칠 수 있음 → 사용자 재-sign-off로 spec C3 변경: 실제 폭을 재서 18→12 px, 그래도 길면 끝 "…" (`HudLayout.fitSize` + `Theme.fitText`). minor: 퇴장·종료 쓰기 중복, 시간 초과 로그, 정렬 테스트 |
| 2차 | **PASS** | 0 / 0 / 5 | 쓰는 중 값 처리(실패 재시도, 양방향 중복, 퇴장 뒤 기록), 테스트 강도, 문서 문구 → 모두 고침(`write`가 진행 중 쓰기를 기다리고 종료 쓰기도 같은 `write` 사용) |

## 자동 검증 (2차 뒤 수정 기준)

- 경계·CI 테스트 33개 OK, typecheck 통과, Luau spec 43개 전부 통과
- selene 에러·경고 0, stylua 통과, rojo build 성공, gc ERROR 0, arch 위반 0
- HudController 226줄(TimerController 112줄), Remote·저장 데이터·규칙·문구 변경 0건

## Studio 플레이 테스트 (에이전트가 화면 제어로 실행, 2026-11-29)

| # | 결과 | 관찰 |
|---|------|------|
| T-1 | 부분 | "Next meteor shower 2:46" → 3초 뒤 2:38로 줄어든다(타이머 이동 후 정상). 유성우 시작·끝 알림은 기다리지 않았다(코드는 그대로 옮김) |
| T-2 | 미실행 | 보너스 포털 — 코드는 그대로 옮겼고 평가에서 동작 보존 확인 |
| T-3 | 통과 | 플레이를 멈추니 "[LeaderboardService] close: wrote 0, failed 0, pending 0"(바뀐 값 없음), 이어서 프로필 저장 완료 |
| T-4 | 부분 | Device Simulator iPhone 17 Pro 가로: 상점 폭 460, 글자 18·14 px 그대로, "…" 없음, 줄 스크롤 정상. 세로 화면은 시뮬레이터에 방향 전환이 없어(게임이 휴대폰에서 가로) 확인하지 못했다 |

## 사용자가 확인할 항목

- T-2: 보너스 포털 들어가기·끝까지·쿨다운 중 다시 → 섬 타이머와 알림이 이전과 같고 "Something went wrong"이 없다.
- T-3: 별가루를 번 뒤 플레이 멈추기 → "close: wrote 1, failed 0, pending 0".
- T-4 세로: 세로 화면을 허용하는 기기에서 상점 줄 글자가 겹치지 않고 길면 "…".