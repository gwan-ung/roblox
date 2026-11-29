# Sprint Contract — Sprint 7: 유성우 이벤트 — 2026-11-29

> 상태: **sign-off됨 — 2026-11-29 (사용자)**
> 근거: [spec.md](../spec.md)(2026-11-29 sign-off, 결정 M1~M11). 이전 스프린트: [archive/sprint-6-plan.md](sprint-6-plan.md)

## 목표 (1문장)

플레이어가 서버 일정에 따라 8분마다 오는 60초 유성우를 화면 타이머로 기다리고, 모든 구역에 떨어지는 금색 유성 조각을 모아 5배 가치로 환전할 수 있다.

## 이번 계약에서 정하는 것 (Planner 권고, sign-off 때 함께 확인)

- **D-S7-1. 가방 키:**
  - 유성 조각은 가방에 `<구역>Meteor` 키(예: `BeachMeteor`, `CloudForestMeteor`)로 담는다.
  - 기존 키(`Beach`, `CloudForest`)와 저장 형식은 그대로라서, 기존 프로필은 마이그레이션 없이 로드된다.
  - 장부의 조각에는 `Kind`(`"Normal"` | `"Meteor"`)를 더한다. `Kind`가 없는 조각은 `Normal`로 본다.
- **D-S7-2. 일정 동기화:**
  - 서버→클라이언트 전용 RemoteEvent `ShowerState`를 `shared/Net`에 추가한다. 보내는 값은 `(phase, endsAt)`이고, `endsAt`은 `workspace:GetServerTimeNow()` 기준 시각이다.
  - 서버는 상태 전환 때 모두에게, 접속과 `RequestSync` 때 그 플레이어에게 보낸다.
  - 서버는 `ShowerState.OnServerEvent`에 아무것도 연결하지 않는다. 클라이언트가 보낼 수 있는 의도는 늘지 않는다.
- **D-S7-3. 일정 판정은 순수 모듈이다.**
  - `server/Services/MeteorSchedule.luau`가 경과 초를 받아 `(phase, remaining)`을 돌려준다.
  - 서버 시작 시각은 `ShowerService.Init` 때의 `os.clock()`이다.
- **D-S7-4. 금색 조각과 낙하 연출은 서버가 만든다.**
  - 서버가 부품을 1.5배 크기로 만들고, 8 studs 위에서 0.5초 동안 떨어뜨리는 트윈을 건다.
  - 판정은 트윈과 상관없이 장부 위치(최종 위치)로만 한다.
- **D-S7-5. 화면 문구와 남은 시간 계산은 순수 모듈이다.**
  - 클라이언트 `client/UI/ShowerModel.luau`가 문구와 남은 시간을 계산한다(Lune spec).
  - 타이머 패널은 기존 Theme 스타일을 재사용한다.

## In Scope와 완료 조건 (작업 단위, 각 2~5분 단위로 독립 검증)

| # | 작업 | 완료 조건 (관찰 가능한 동작) |
|---|------|-----------------------------|
| 1 | `Balance`에 Shower 표(첫 유성우 180, 주기 480, 예고 30, 지속 60, 구역 상한 10, 재생성 2, 배율 5)를 넣고, 서버 전체 조각 상한을 80으로 올린다 | `Balance.spec`: 값의 타입과 범위가 맞다. `MaxActiveShards`가 평소 상한 합과 `10 × 구역 수`의 합 이상이다 |
| 2 | `MeteorSchedule` 순수 모듈 + spec | spec 테스트 케이스 1, 2: 경계 9개와 잘못된 시각(음수, NaN, inf) |
| 3 | 장부·스포너가 `Kind`를 지원한다. 유성 조각은 구역별 상한과 재생성을 따로 쓰고, 유성우 종료 때 한 번에 지울 수 있다 | spec TC3. 평소 조각의 수와 재생성이 그대로라는 회귀 테스트 |
| 4 | 휘두르기 판정이 두 종류를 거리순으로 함께 잡고, 유성 조각을 `<구역>Meteor` 키로 담는다 | spec TC4, TC5, TC8 |
| 5 | 환전 가치를 `구역 Value × 배율`로 계산한다 | spec TC6 |
| 6 | `ProfileSchema`가 유성 가방 키를 허용한다 | spec TC7: 기존 프로필이 그대로 로드되고, 다시 저장해도 같다. 알 수 없는 키와 음수는 거부된다 |
| 7 | `ShowerService`(서버): 일정 진행, 유성 조각 스폰·정리(ShardService 경유), `ShowerState` 전송, Studio 전용 `ShowerDebug`(`skipTo("warning" \| "shower" \| "idle")`, `state()`) | 코드 검토와 Studio 확인. 새 Heartbeat 연결 없이 기존 조각 tick에서 돈다 |
| 8 | `Remotes`에 `ShowerState`를 추가한다(서버→클라이언트 전용) | 경계 테스트 통과. `OnServerEvent` 연결이 없다(grep) |
| 9 | ShardService가 유성 조각을 금색 네온, 1.5배 크기로 만들고 낙하 트윈을 건다 | Studio 확인 |
| 10 | `ShowerModel` 순수 모듈 + spec: 상태와 남은 초 → 타이머 문구(`m:ss`), 알림 3종 | 문구, 경계(0초, 59.9초, 음수, NaN), 전환 때만 알림이 나오는지 |
| 11 | HUD 타이머 패널(위쪽 가운데)과 `ShowerController`: `ShowerState` 수신, 로컬 카운트다운, 알림 | Studio 확인 |
| 12 | HudModel의 가방 개수에 유성 키를 포함한다(지금은 구역 키만 센다) | HudModel spec: Beach 3 + BeachMeteor 2면 `Bag 5/20`, 가득 참 판정에도 포함 |
| 13 | 문서: setup.md에 Studio 절차(P1~P6)를 추가하고, 기획 문서 차별점 항목, QUALITY_SCORE, tech-debt를 갱신한다 | 문서 |
| 14 | Studio 플레이 테스트(에이전트가 화면 제어로) | 아래 P1~P6 전부 통과를 기록 |

## 테스트 케이스

spec의 TC1~TC10을 그대로 쓴다. 추가로:

- **K1 (HUD):** 가방에 `BeachMeteor`만 20개면 "Bag 20/20"과 Bag full이 보인다.
- **K2 (조작된 데이터):**
  - 저장 데이터에 `BeachMeteor = -1`이면 기존 검증 규칙대로 거부된다.
  - `NebulaMeteor`(없는 구역)는 저장 데이터에서는 거부되고, HUD에서는 무시된다.
- **K3 (종료 경합):** 유성우 종료 tick과 같은 프레임에 판정된 휘두르기는 장부에 남은 조각만 잡는다. 판정→저장→수거 사이에 양보가 없는 기존 규칙을 유지한다.

Studio 절차 (setup.md에 추가)

| # | 절차 | 기대 |
|---|------|------|
| P1 | 플레이 시작 뒤 타이머 보기 | 위쪽 가운데에 "Next meteor shower 2:5x"가 보이고 1초마다 줄어든다 |
| P2 | `ShowerDebug:Invoke("skipTo", "warning")` | "Meteor shower in 30s — empty your bag!" 알림이 뜨고 타이머가 0:30부터 센다 |
| P3 | `skipTo("shower")` | "Meteor shower!" 알림이 뜬다. 해변과 구름숲에 금색 조각이 각각 10개씩 떨어지며 나타나고, 타이머는 "Meteor shower! 1:00"이다 |
| P4 | 유성 조각을 휘둘러 잡고 관측소에서 환전 | 가방이 칸 수만큼 늘고, 해변 유성 1개당 별가루 5를 받는다 |
| P5 | 유성우 종료(타이머 0 또는 `skipTo("idle")`) | "The meteor shower has ended" 알림이 뜨고 금색 조각이 모두 사라진다. 가방에 든 유성 조각은 남는다 |
| P6 | 유성우 도중 로컬 서버에 Add Player | 새 플레이어의 타이머가 기존 플레이어와 1초 이내로 같고, 금색 조각이 보인다 |

## 하드 임계값

- 서버 전체 활성 조각 80개 이하
- `ShowerState` 전송: 상태 전환마다 1회 + 접속·RequestSync 때 그 플레이어에게만
- 새 Heartbeat·while 루프 없음 (기존 조각 tick 재사용)
- 품질:
  - selene 에러 0, stylua 통과, typecheck 통과
  - 경계 테스트와 Lune spec 전부 통과
  - 파일당 300줄 이하, rojo build 성공, gc ERROR 0
- 평가: 격리 Evaluator PASS, major 0

## Out of Scope

spec의 Out of Scope와 같다. 하늘 효과, 효과음, 유성우 호출·수익화, 전용 주머니, 서버 간 일정 동기화, 3·4구역은 넣지 않는다.

## 비기능 요구

- 서버 권한: 일정, 유성 조각, 가치는 서버만 정한다. 새 클라이언트→서버 의도는 없다
- 데이터: 기존 저장 데이터가 마이그레이션 없이 로드된다. 로드 실패 후 저장 금지 등 기존 규칙을 유지한다
- 구조: 레이어 규칙을 지킨다. 순수 판정은 Lune으로 테스트한다. Init/Start 생명주기를 따른다. `layers.json`과 `known-violations.json`은 바꾸지 않는다

## 변경 이력

- 2026-11-29: 작성. 같은 날 사용자 sign-off.
- 2026-11-29: 구현 메모(계약 변경 아님).
  - 하드 임계값 "새 Heartbeat·while 루프 없음"은 spec "서버 비용" 항목대로 서버에 적용한다. ShowerService는 `ShardService.onTick`으로 기존 0.5초 조각 틱에서 돈다. 클라이언트 타이머 표시는 HudController의 0.25초 갱신 루프 하나로 센다(전송 없음).
  - ShowerState 처리는 별도 ShowerController 대신 HudController에 두었다. 같은 HUD 알림과 패널을 쓰고, RequestSync를 보내기 전에 연결해 첫 상태를 놓치지 않는다.
  - 유성 조각 색은 `WorldLayout.MeteorShardColor` 한곳에 두고 서버 파트와 타이머가 함께 쓴다. 가방 키 접미사는 `Balance.Shower.BagSuffix`다.
  - 테스트 파일: `MeteorSchedule.spec`, `Meteor.spec`(TC3~TC8, K2, K3), `ShowerModel.spec`, `HudModel.meteor.spec`(K1, K2).
- 2026-11-29: 평가 결함 #2에 대한 사용자 sign-off. 다음 두 해석을 계약으로 확정한다.
  - 하드 임계값 "새 Heartbeat·while 루프 없음"은 서버에 적용한다. 클라이언트 타이머 표시용 0.25초 갱신 루프 하나는 허용한다(통신 없음).
  - 작업 11의 ShowerController는 HudController에 통합한다.
