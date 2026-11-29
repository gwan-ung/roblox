# Sprint Contract — Sprint 11 출시 준비 — 2026-11-29

> 상태: **sign-off됨 — 2026-11-29 (사용자)**
> 근거: [spec.md](../spec.md)(2026-11-29 sign-off, 결정 L1~L8). 이전 스프린트: [sprint-10-plan.md](sprint-10-plan.md)

## 목표 (1문장)

이동 치트는 서버가 0.5초 안에 되돌리고 기록하며, 사람이 Actions에서 실행을 눌러 검사를 통과한 빌드를 게시할 수 있고, 기술 부채 #16·#17이 없어진다.

## 이번 계약에서 정하는 것 (Planner 권고, sign-off 때 함께 확인)

| # | 결정 | 이유 |
|---|------|------|
| D-S11-1 | 이동 기준 값은 `Balance.Movement`에 둔다: `CheckInterval = 0.5`, `WalkSpeed = 16`, `SpeedFactor = 1.5`, `Slack = 6`, `RiseBase = 10`, `LogInterval = 10` | spec L6·L8 값을 한곳에서 바꾼다 |
| D-S11-2 | 순수 규칙 모듈 `server/Services/MoveRules`: (기준, 직전 정상 위치·시각, 현재 위치·시각, 진행 단계, 해금 순서, 배치 표) → 정상 / Speed / Locked와 이동 거리. 경과 시간이 0 이하·NaN·inf면 CheckInterval로 본다. 위치에 NaN·inf가 있으면 Speed 위반 | Lune으로 정상·치트 경로를 검사한다 |
| D-S11-3 | 잠긴 구역 = 해금 순서에서 진행 단계 다음 구역의 장벽 너머(장벽 상자의 뒤쪽 면보다 z가 작은 곳). 보너스 섬 바닥 위는 항상 정상 | 맵이 z 음의 방향으로 이어지는 한 줄 구조라 장벽 면 하나로 정할 수 있다(WorldLayout 장벽 위치 그대로 사용) |
| D-S11-4 | 서비스 `server/Services/MovementService`: 0.5초마다 살아 있는 캐릭터를 확인한다. 위반이면 `PivotTo(마지막 정상 위치)`와 속도 0으로 되돌린다. 정상이면 그 위치가 새 정상 위치다. 공개 함수 `MovementService.reset(player, 옮긴 위치)`는 그 위치를 정상 위치로 두고 1초 쉰 뒤 그 위치와 비교한다(구현 중 변경, 변경 이력). 캐릭터 생성 때는 시작 지점을 넘긴다 | spec L7. BonusService가 섬 들어가기·돌아오기 직후 부른다 |
| D-S11-5 | 위반 요약은 순수 규칙의 기록기(플레이어마다 LogInterval 동안 횟수·최대 거리·종류를 모았다가 한 번)로 만들고, 서버 `warn`에 LogText로 정리해 남긴다 | spec L8 |
| D-S11-6 | 게시: `ci.yml`에 `workflow_call`을 더해 재사용하고, 새 `publish.yml`(트리거 `workflow_dispatch`만)이 CI 통과 뒤 `rojo build` → Open Cloud `POST /universes/v1/{universe}/places/{place}/versions?versionType=Published`(헤더 `x-api-key`)로 올린다. Secrets 이름: `ROBLOX_API_KEY`, `ROBLOX_UNIVERSE_ID`, `ROBLOX_PLACE_ID`. 첫 단계에서 빠진 이름을 출력하고 실패한다. 키는 출력하지 않는다 | spec L3. 실행·키 등록은 사용자 몫 |
| D-S11-7 | 게시 워크플로 정적 검사는 Python 테스트(`tests/ci/test_publish_workflow.py`)로 한다: 트리거가 workflow_dispatch뿐, CI 재사용, Secrets 이름 3개, 키를 echo하지 않음 | 워크플로는 Actions에서만 실행되므로 저장소 안에서 검사할 수 있는 부분을 고정한다 |
| D-S11-8 | #16: ProfileKeeper(295줄)를 먼저 둘로 나눈다(보류 키 처리와 종료 처리 분리). 종료 중 확인 저장 실패는 `Reason.Closing`으로 보고한다. LogText가 U+061C·U+200B~U+200F·U+FEFF를 이스케이프한다. held.spec K7 설명을 현재 규칙으로 고친다 | tech-debt #16 그대로 |
| D-S11-9 | #17: ProfileSchema spec K2에 유성 키 우회 변형 추가. 유성우 상태·종류 이름을 `shared/Config`(ShowerNames)에 두고 서버·클라이언트가 함께 쓴다(순수 모듈 값은 spec으로 일치 확인). ShowerModel 주석 갱신. 서버→클라이언트 전용 Remote 4개(StateChanged, ActionResult, ShowerState, BonusState)는 `Remotes.ClientBound` 목록으로 정하고, SyncService가 OnServerEvent를 아무것도 하지 않는 연결로 받아 버린다 | tech-debt #17 그대로 |
| D-S11-10 | 좁은 화면 HUD: 순수 모듈 `client/UI/HudLayout`이 화면 폭으로 타이머·알림 위치와 크기를 정한다. 폭 772px 미만이면 타이머와 알림을 Stats 패널 아래로 내리고 폭을 화면 폭 − 32 이하로 줄인다. HudController가 화면 크기가 바뀔 때마다 적용한다 | 타이머(가운데 260px)와 Stats(16~256px)가 772px 미만에서 겹친다 |

## In Scope와 완료 조건 (작업 단위)

| # | 작업 | 검증 |
|---|------|------|
| 1 | `Balance.Movement`와 Balance.spec | spec |
| 2 | MoveRules(판정·잠긴 구역·기록기) + spec | TC1·TC2 |
| 3 | MovementService + BonusService에서 reset 호출 | Studio M-1~M-6 |
| 4 | ci.yml `workflow_call`, publish.yml, 정적 검사 테스트 | TC7, unittest |
| 5 | #16 ProfileKeeper 나누기·Closing 보고·LogText·K7 | TC3·TC4, 기존 Data spec |
| 6 | #17 Schema 테스트·ShowerNames·주석·ClientBound 버리기 | TC5, spec |
| 7 | HudLayout + HudController 적용 | TC6, Studio M-7 |
| 8 | 문서: SECURITY.md, setup.md(이동 검사 절차, 게시 방법·Secrets), tech-debt(#5·#16·#17 삭제), QUALITY_SCORE | 문서 |
| 9 | 격리 평가 → Studio 플레이 테스트(에이전트) | 평가 PASS, 절차 기록 |

## 테스트 케이스

1. MoveRules 판정(spec 테스트 케이스 1 그대로):
   - 0.5초 수평 8 → 정상, 18 → 정상, 19 → Speed. 위로 9 → 정상, 위로 30 → Speed. 아래로 100 → 정상.
   - 경과 2초면 수평 54까지 정상(16 × 1.5 × 2 + 6). 경과 0·음수·NaN·inf → 0.5초 기준. 위치 NaN·inf → Speed.
   - 진행 1: 구름숲 장벽 뒤쪽 면 너머(z −111.01)·구름숲 바닥 → Locked, 장벽 앞(z −108) → 정상. 진행 2: 구름숲 바닥 정상, 오로라 장벽 너머 Locked. 진행 3: 어디든 Locked 없음. 보너스 섬·해변은 항상 정상.
2. 기록기: 10초 안에 위반 5번 → 요약 1번(횟수 5, 최대 거리, 종류별 수). 10초 뒤 새 위반 → 새 요약. 플레이어끼리 따로 센다.
3. LogText: U+061C, U+200B~U+200F, U+FEFF가 이스케이프된다(기존 LogText spec 유지).
4. ProfileKeeper: 종료 중(closing) 오래된 보류의 확인 저장 실패 → Reason.Closing. 기존 held·adopt·keeper spec 모두 통과.
5. ProfileSchema: `Meteor`, `BeachMeteorMeteor`, `eachmeteor` 등 유성 키 우회 변형이 거부된다.
6. HudLayout: 폭 320·375·414·771에서 타이머·알림 상자가 Stats 상자·서로와 겹치지 않고 화면 안에 있다. 폭 772 이상은 지금 배치(가운데 위) 그대로다.
7. publish.yml: `on`은 workflow_dispatch뿐, CI 재사용, Secrets 3개, 빠진 이름 출력 후 실패 단계, 키를 출력하지 않음.
8. 회귀: 기존 Luau spec과 경계 테스트 전부 통과.

### Studio 절차 (setup.md에 추가)

| # | 절차 | 기대 |
|---|------|------|
| M-1 | 해변·계단·다리를 평범하게 걷고 점프, 섬 가장자리에서 떨어지기 | 되돌려지지 않는다. 서버 출력에 위반 없음 |
| M-2 | 보너스 포털 들어가기·귀환 포털, 리셋(리스폰) | 되돌려지지 않는다 |
| M-3 | 클라이언트 명령으로 50 studs 순간이동 | 0.5초 안에 원래 자리로 돌아온다. 서버 출력에 Speed 요약 |
| M-4 | 클라이언트에서 WalkSpeed 40으로 걷기 | 되돌려진다. 요약 1번/10초 |
| M-5 | 구름숲을 해금하지 않은 플레이어(로컬 서버 새 플레이어)를 장벽 너머로 옮기기 | 장벽 앞으로 되돌려진다. Locked 요약. 해금한 플레이어는 지나간다 |
| M-6 | Studio 네트워크 지연(복제 지연 300ms) 켜고 1분 동안 평범하게 이동 | 되돌림 0번 |
| M-7 | 휴대폰 에뮬레이션(또는 창 폭 줄이기) 320·414px에서 유성우 타이머와 알림 | Stats 패널과 겹치지 않는다 |
| M-8 | 회귀: 수집·환전·해금·유성우·보너스 포털·아트 맵 | 이전과 같다 |

## 하드 임계값

- 위반 → 되돌리기 0.5초 이하. M-6 되돌림 0번.
- 새 클라이언트→서버 Remote 없음, 저장 데이터 형식 변경 없음.
- 품질: selene 에러 0, stylua 통과, typecheck 통과, 경계 테스트·Lune spec 전부 통과, 파일당 300줄 이하, rojo build 성공, gc ERROR 0
- 평가: 격리 Evaluator PASS, major 0

## Out of Scope

- 킥·밴, 장벽 외 지형 치트, 푸시 자동 게시, 테스트·라이브 플레이스 분리, Wally, API 키 발급·Secrets 등록

## 비기능 요구

- 이동 판정은 서버 기준 값만 쓴다(클라이언트 WalkSpeed를 믿지 않는다).
- 비밀 값은 저장소·로그에 남기지 않는다.
- `layers.json`과 `known-violations.json`은 바꾸지 않는다. CI 워크플로 변경(ci.yml `workflow_call` 추가, publish.yml 추가)은 이 계약 sign-off로 승인받는다.

## 변경 이력

- 2026-11-29: 작성. 같은 날 사용자 sign-off(CI 워크플로 변경 승인 포함).
- 2026-11-29: 구현 메모(계약 변경 아님).
  - MovementService: 게임이 캐릭터를 옮긴 뒤와 캐릭터 생성 뒤에는 1초 동안 검사를 쉬고, 그 뒤 처음 읽은 위치를 정상으로 받는다(서버가 옮긴 위치가 복제되기 전의 옛 위치를 위반으로 보지 않기 위해). 정상 위치를 모르는 채로 잠긴 곳에 있으면 시작 지점 위로 옮긴다. 데이터를 읽기 전에는 잠긴 구역 검사를 하지 않는다.
  - ci.yml의 concurrency 그룹에 워크플로 이름을 넣었다. 게시에서 부를 때 푸시 CI와 서로 취소하지 않게 하기 위해서다.
  - #16: 종료 사유(Closing)로 바꾸는 것은 보류 확인 저장 경로만이다. 종료 중 진행 중인 로드는 기존대로 ProfileSession이 Cancelled로 알린다(이미 조용히 처리됨). ProfileKeeper(254줄)와 ProfileShutdown으로 나눴고, 새 테스트 K8은 300줄 한도 때문에 `ProfileKeeper.closing.spec.luau`에 있다.
  - #17: 서버·클라이언트가 함께 쓰는 유성우 값은 `shared/Config/ShowerNames`. 순수 모듈 값은 `ShowerNames.spec`(서버)·`ShowerModel.spec`(클라이언트)이 확인한다. ShardSpawner의 "Meteor" 리터럴은 `ShardSpawner.METEOR_KIND`로 바꿨다.
  - D-S11-9 보충: 유성 키 우회 테스트는 ProfileSchema spec이 아니라 같은 저장 검증을 쓰는 `Meteor.spec`의 TC7·K2 목록에 더했다.
  - D-S11-10 보충: 알림(가운데 폭 420)도 폭 932px 미만에서는 Stats 패널과 겹쳐서, "가운데 자리가 Stats와 겹치면 왼쪽 열로" 규칙을 타이머와 알림에 함께 적용한다. 타이머는 772px 미만, 알림은 932px 미만에서 내려간다. 772px 이상에서 타이머 배치는 계약대로 그대로다.
- 2026-11-29: **계약 변경 (사용자 재-sign-off)** 1차 평가 결함 #2: 완료 조건 문구를 "WalkSpeed 2배 이상"에서 "2.25배(36) 초과"로 바꿨다(기준값 그대로). M-4(WalkSpeed 40)는 그대로 되돌려진다.
- 2026-11-29: 1차 평가(FAIL, blocker 1 / major 1 / minor 10) 후 수정 메모.
  - #1 held.spec이 gc 기준 301줄이라 N3을 `ProfileKeeper.closing.spec.luau`로 옮겼다.
  - #3·#4·#5 MoveRules spec에 위로 한도 경계(0.5초 18/19, 2초 42/43), 장벽 안쪽(z −110.5, −111), 최대 거리 순서 검사를 더했다.
  - #6·#8 추적 상태(쉬기·마지막 정상 위치·되돌릴 위치)를 순수 `MoveRules.newTrack/reset/step`으로 옮기고 `MoveRules.track.spec`으로 검사한다. `MovementService.reset(player, 옮긴 위치)`는 옮긴 위치를 정상 위치로 두므로, 쉰 뒤 첫 위치도 그 위치와 비교한다(보너스 섬 들어가기·돌아오기). 캐릭터 생성 때는 위치를 모르므로 쉰 뒤 첫 위치를 받는다.
  - #7 1초 이상 렉 스파이크 오탐 가능성은 tech-debt #19로 남겼다(출시 후 로그로 조정).
  - #9 publish 작업은 main 브랜치에서만 돈다(`if: github.ref == 'refs/heads/main'`). 정적 검사에 exit 1, HTTP 200 확인, verbose·-x·printenv 금지를 더했다.
  - #10 HudView가 HudLayout 상수를 쓴다. HudLayout spec에 세로(아래 끝 240px 안) 검사를 더했다.
  - #11 Remote가 서버 처리부 또는 ClientBound 정확히 한쪽에 있는지 `tests/ci/test_remote_handlers.py`가 검사한다. setup.md의 Open Cloud IP 안내를 고쳤다.
- 2026-11-29: 2차 평가(PASS, major 0 / minor 7) 후 정리. #1 잠긴 위반인데 되돌릴 위치도 잠긴 곳이면 시작 지점으로 보낸다. #2 캐릭터 생성 때 시작 지점을 정상 위치로 넘긴다. #3 추적 상태 테스트(리스폰 reset, 위반 뒤 시각, 죽은 캐릭터, 잠긴 되돌림)를 더했다. #4 게시 정적 검사에 -v·trace·xtrace·단독 env·|| true 금지와 빠진 값 조건을 더했다. #5 Remote 검사가 SyncService의 버리는 연결과 Names 키·값 일치를 확인한다. #6 setup.md에 main이 아닌 브랜치는 건너뛴다고 적었다. #7 D-S11-4 본문을 지금 규칙으로 고쳤다.
- 2026-11-29: 3차 수정 확인 PASS(major 0 / minor 2) 뒤 워크플로 정적 검사를 보강했다. Studio M-1~M-4는 부분·통과, M-5~M-7은 명령 바 문제로 미실행(사용자 확인 항목) — [sprint-11-eval.md](sprint-11-eval.md).
