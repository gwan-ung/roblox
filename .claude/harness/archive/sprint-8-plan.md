# Sprint Contract — Sprint 8: 3구역 오로라 고원과 별 조각 외형 — 2026-11-29

> 상태: **sign-off됨 — 2026-11-29 (사용자)**
> 근거: [spec.md](../spec.md)(2026-11-29 sign-off, 결정 Z1~Z8). 이전 스프린트: [archive/sprint-7-plan.md](sprint-7-plan.md)

## 목표 (1문장)

플레이어가 해변 → 구름숲 → 오로라 고원을 순서대로 해금해 오르고, 모든 구역에서 별 모양으로 반짝이는 조각을 모을 수 있다.

## 이번 계약에서 정하는 것 (Planner 권고, sign-off 때 함께 확인)

- **D-S8-1. 구역 순서는 `Balance.Zones[구역].Order`에 둔다.**
  - 순서 관련 판단은 Economy(순수)에 모은다: 순서 목록, 진행 단계(해변부터 연속 해금한 마지막 순서), 다음 해금 구역, 해금 가능 여부.
  - 서버 해금 판정, HUD, MapService가 모두 이 함수를 쓴다.
  - 새 사유 코드는 `Economy.Reason.PreviousZoneLocked`다.
- **D-S8-2. 충돌 그룹 이름 규칙:**
  - 장벽은 `Barrier_<구역>`, 캐릭터는 `Progress_<n>`이다.
  - `Progress_n`은 순서 n 이하 구역의 장벽과 충돌하지 않는다.
  - 그룹 이름과 "단계별 통과 목록"은 MapPlan(순수)이 정하고, MapService는 등록과 적용만 한다.
  - 기존 `ZoneBarrier`, `ZoneUnlocked` 그룹은 쓰지 않는다.
- **D-S8-3. 길은 구역 쌍마다 만든다.** `WorldLayout`의 길 생성 함수가 "이전 구역 바닥 끝 → 다리(장벽 위치) → 계단 20칸 → 착지대"를 구역 순서대로 반복한다. 구름숲 구간의 기존 좌표는 바뀌지 않는다.
- **D-S8-4. 별 외형:**
  - 클라이언트 `ShardVisualController`가 `Workspace.Shards`의 파트마다 별을 그리고, 서버 파트는 그 클라이언트에서만 투명하게 한다(`LocalTransparencyModifier`).
  - 효과가 실패하면 서버 파트(지금의 네온 공)가 그대로 보인다.
  - 별 모양 계산(꼭짓점, 파트 배치)은 순수 모듈 `client/UI/StarShape.luau`에 둔다.
  - 색은 `WorldLayout`의 구역별 `ShardCore`/`ShardGlow`와 유성 색 한곳에 둔다. 기존 `ShardColor`·`MeteorShardColor`를 대체한다.
  - 회전과 떠다님은 클라이언트 프레임 루프 하나에서 모든 별을 한 번에 옮긴다(`Workspace:BulkMoveTo`).
  - 잡힘 반짝임은 서버 파트가 폴더에서 빠질 때 그 자리에서 낸다.
- **D-S8-5. 서버 조각 파트는 지금처럼 만든다.** 판정은 서버 장부만 쓴다. 파트에 `Zone`·`Kind` 속성을 붙여 클라이언트가 색을 고른다.

## In Scope와 완료 조건 (작업 단위)

| # | 작업 | 완료 조건 (관찰 가능한 동작) |
|---|------|-----------------------------|
| 1 | Balance에 `AuroraPlateau`(Z3 값)와 구역별 `Order`를 넣고, `MaxActiveShards`를 120으로 한다 | Balance.spec: 값, Order가 1부터 빈틈없이 이어짐, 상한 식(평소 합 + 유성 × 구역 수) |
| 2 | Economy 순서 함수와 `unlockZone` 순서 검사 | spec 테스트 케이스 1, 2 |
| 3 | ProfileSchema가 새 구역 키(해금, 가방, 유성 가방)를 받는다(Balance 기반이라 코드 변경이 없을 수 있다) | spec TC6 |
| 4 | WorldLayout: 오로라 고원 바닥·스폰 영역·장벽, 구역 쌍 길 생성, 조각 색 표 | WorldLayout.spec와 MapPlan.spec(TC4) |
| 5 | MapPlan: 구역별 장벽 그룹, 진행 단계 그룹 이름, 단계별 통과 목록 | MapPlan.spec: 단계 1·2·3의 통과 목록, 그룹 수 ≤ 구역 수 × 2 + 2 |
| 6 | MapService: 그룹 등록·충돌 설정, 캐릭터에 진행 단계 그룹 적용(해금 직후·재생성) | Studio Q1~Q3 |
| 7 | HudModel 다음 해금 구역을 순서로 고르고, `PreviousZoneLocked` 알림("Unlock the previous zone first")을 추가한다 | HudModel spec(TC3)과 알림 문구 |
| 8 | ShardService가 조각 파트에 `Zone`·`Kind` 속성을 붙인다 | 코드 검토와 Studio |
| 9 | `StarShape` 순수 모듈 + spec | TC7, TC8(상한 상수) |
| 10 | `ShardVisualController`: 별 만들기·지우기, 색, 회전·떠다님, 반짝이 입자, 유성 꼬리, 잡힘 반짝임 | Studio Q4~Q6 |
| 11 | 문서: setup.md에 Studio 절차 Q1~Q7, 기획 문서(3구역), QUALITY_SCORE, tech-debt 13번 삭제 | 문서 |
| 12 | Studio 플레이 테스트(에이전트가 화면 제어로) | Q1~Q7 전부 통과 기록 |

## 테스트 케이스

spec TC1~TC9를 그대로 쓴다. 추가 케이스:

- **K1 (조작된 해금):**
  - `UnlockZone("AuroraPlateau")`를 해변 플레이어가 10번 연속 보내도 별가루가 그대로다. 경고는 빈도 제한(5초 1줄)을 따른다.
  - `PreviousZoneLocked`는 평소에도 나올 수 있는 결과라 ROUTINE 목록에 넣는다.
- **K2 (진행 단계와 저장 데이터):**
  - 저장 데이터가 `{AuroraPlateau = true}`뿐이면 진행 단계 1(해변)이다. 장벽 두 개에 모두 막힌다.
  - HUD는 구름숲을 안내한다.
  - 이 플레이어가 구름숲을 해금하면 진행 단계가 3이 된다(오로라 플래그가 이미 있으므로).
- **K3 (별 효과 정리):**
  - 조각 파트가 사라지면 별과 입자가 1초 안에 사라진다.
  - `Workspace.Shards` 폴더가 다시 만들어져도 별이 새 파트를 따라간다.
  - 별 수가 활성 조각 수를 넘지 않는다.

### Studio 절차 (setup.md에 추가)

| # | 절차 | 기대 |
|---|------|------|
| Q1 | 새 플레이어(로컬 서버)로 장벽 1 쪽으로 이동 | Z −110 앞에서 막힌다 |
| Q2 | 구름숲 해금(별가루 300 이상) 뒤 장벽 2(Z −300) 쪽으로 이동 | 장벽 1은 지나가고 장벽 2 앞에서 막힌다. 장벽 2 프롬프트에 "Aurora Plateau — 2,500 Stardust"가 보인다 |
| Q3 | 오로라 고원 해금 뒤 계단으로 이동, 죽고 다시 생긴 뒤 다시 이동 | 장벽 2를 지나 높이 80 고원에 도착한다. 다시 생긴 뒤에도 통과한다 |
| Q4 | 해변·구름숲·오로라 고원 조각 보기 | 별 모양이 회전하며 떠다니고, 반짝이가 보이며, 구역 색 배합이 맞다 |
| Q5 | `ShowerDebug skipTo("shower")` | 유성 별이 금색·주황으로 떨어지며 꼬리를 남긴다 |
| Q6 | 별을 휘둘러 잡기, 고원 조각 환전 | 잡힌 자리에 반짝임이 난다. 고원 조각 1개당 12를 받는다 |
| Q7 | 휴대폰 에뮬레이션, 유성우 중(조각 120개) | 끊김 없이 움직인다. 해금 순서 위반 시 "Unlock the previous zone first" 알림이 뜬다 |

## 하드 임계값

- 서버 전체 활성 조각 120개 이하
- 별 하나에 파트 12개 이하. 입자 방출은 평소 조각 초당 4개 이하, 유성 조각 초당 10개 이하. 별 수는 조각 파트 수 이하
- 별 외형은 클라이언트 전용이다. 새 Remote가 없고, 서버→클라이언트 데이터는 파트 속성 두 개(Zone, Kind)만 는다
- 충돌 그룹 수 ≤ 구역 수 × 2 + 2
- 품질: selene 에러 0, stylua 통과, typecheck 통과, 경계 테스트·Lune spec 전부 통과, 파일당 300줄 이하, rojo build 성공, gc ERROR 0
- 평가: 격리 Evaluator PASS, major 0

## Out of Scope

spec의 Out of Scope와 같다. 4구역, 수익화, 에셋 업로드, 하늘 효과·효과음, 위치 제한 치트 탐지, 숨은 보너스 구역은 넣지 않는다.

## 비기능 요구

- 서버 권한: 해금 순서, 진행 단계, 충돌 그룹은 서버가 정한다. 클라이언트 외형은 판정에 쓰지 않는다.
- 데이터: 기존 저장 데이터가 마이그레이션 없이 로드된다. 기존 규칙(로드 실패 후 저장 금지 등)을 유지한다.
- 구조: 레이어 규칙을 지킨다. 순수 로직은 Lune으로 테스트한다. Init/Start 생명주기를 따른다. `layers.json`과 `known-violations.json`은 바꾸지 않는다.

## 변경 이력

- 2026-11-29: 작성. 같은 날 사용자 sign-off.
- 2026-11-29: 구현 메모(계약 변경 아님).
  - 순서 함수는 `Economy.zoneOrder`, `Economy.progress`, `Economy.nextLockedZone`이다. MapPlan은 `barrierGroup`, `progressGroup`, `passableZones`를 둔다.
  - 별은 보이지 않는 루트 1개, 가운데 원판 1개, 팔 5개 × 쐐기 2개로 파트 12개다. 루트는 고정 파트이고 나머지는 WeldConstraint로 붙인다. 매 프레임 루트들을 `Workspace:BulkMoveTo`로 한 번에 옮긴다(D-S8-4 그대로).
  - 장벽 색은 그 구역 조각의 테두리색(ShardGlow)이다. 구름숲 장벽은 보라색이 조금 진해졌다.
  - 테스트 파일: `ZoneOrder.spec`(TC1, TC2, TC5, TC6, K1, K2), `StarShape.spec`(TC7, TC8), `MapPlan.spec`(TC4, W9 진행 단계 그룹), HudModel.spec V8(TC3).
  - 평가 전 Studio에서 별 모양 렌더링(해변 별, 유성 별)을 미리 확인했다.
- 2026-11-29: 1차 평가(PASS, major 1 / minor 6) 후 수정 메모(계약 변경 아님).
  - #1 유성 꼬리: 낙하축(Y)과 같은 축에 있던 Trail 부착점을 X축 ±0.45로 옮기고 FaceCamera를 켰다.
  - #2 루트 이동을 D-S8-4 문구대로 BulkMoveTo로 바꿨다. #3 파트 수 상수에 루트를 포함하고(12), 만든 뒤 상한을 확인한다.
  - #4 수집 허용도 진행 단계(연속 해금) 기준이다. #5 폴더를 다시 묶을 때 옛 별을 지우고, 현재 폴더의 파트만 따라간다.
  - #7 조각 속성 이름을 `InstanceNames.ShardAttribute` 한곳에 두었다. 유성 색 표현을 "금색 중심, 주황 테두리"로 맞췄다.
  - #6(조각이 폴더에서 빠질 때마다 반짝임)은 D-S8-4 문구대로라 그대로 둔다. 유성우 종료 때도 반짝이며 사라진다.
- 2026-11-29: 2차 평가 PASS(major 0). 새 minor #8은 Meteor.spec에 값 일치 검사를 더해 막았다. Studio Q1~Q7 결과는 [sprint-8-eval.md](sprint-8-eval.md)에 있다.
