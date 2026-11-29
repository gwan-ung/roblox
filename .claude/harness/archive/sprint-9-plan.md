# Sprint Contract — Sprint 9: 숨은 보너스 구역 — 2026-11-29

> 상태: **sign-off됨 — 2026-11-29 (사용자)**
> 근거: [spec.md](../spec.md)(2026-11-29 sign-off, 결정 B1~B9). 이전 스프린트: [sprint-8-plan.md](sprint-8-plan.md)

## 목표 (1문장)

플레이어가 구역마다 숨은 포털을 찾아 들어가면, 자기만의 보너스 섬에서 45초 동안 보너스 별을 모아 즉시 별가루를 얻는다.

## 이번 계약에서 정하는 것 (Planner 권고, sign-off 때 함께 확인)

- **D-S9-1. 위치 (WorldLayout):**
  - 보너스 섬: 바닥 중심 (0, 199.5, 300), 크기 60×1×60(윗면 높이 200), 별 스폰 영역 50×2×50, 도착 지점 (0, 203, 280), 귀환 포털 (0, 201.5, 325)
  - 포털: 해변 (52, 1.5, 48), 구름숲 (−40, 41.5, −280), 오로라 고원 (40, 81.5, −470). 모두 그 구역 바닥 가장자리 구석이고, 길·관측소·시작 위치에서 떨어져 있다.
  - 각 포털이 바닥 위, 걸어서 닿는 곳에 있는지 MapPlan spec이 검사한다.
- **D-S9-2. 규칙은 순수 모듈 `server/Services/BonusRules.luau`에 둔다.**
  - 사용 가능 여부(도달 가능 = Economy.progress 기준, 쿨다운, 이미 섬에 있음)
  - 첫 발견 보상, 별 보상
  - 별 배치
  - 별 선택: 반경 안 가까운 순, Catch 개수까지. 가방 제한은 없다.
- **D-S9-3. 세션은 `BonusService`가 서버 메모리에 플레이어마다 하나씩 둔다.**
  - 세션 내용: 구역, 끝나는 시각, 별 목록, 들어온 포털 위치, 번 별가루
  - 들어가기는 포털 ProximityPrompt의 서버 `Triggered`로 한다. 이때 서버가 캐릭터 위치가 포털 근처인지 다시 확인한다.
  - 끝내기는 기존 조각 틱(ShardService.onTick)에서 시간을 확인한다. 새 루프는 없다.
  - 사망(Humanoid.Died), 퇴장, 귀환 포털에서도 끝난다.
- **D-S9-4. 휘두르기:**
  - ActionService의 Swing 처리에서 섬 세션이 있으면 BonusService가 판정한다. 쿨다운은 같은 값을 쓰고, 일반 조각은 잡지 않는다.
  - 잡은 수 × 보상을 `ProfileService.setData`로 별가루에 더한다. 저장이 성공한 뒤에만 별을 지운다(기존 저장 → 수거 순서와 같다).
- **D-S9-5. 저장:**
  - 프로필에 `Bonus = { [구역] = { Found: boolean, LastUsedAt: number } }`를 더한다(버전 1 유지, 없으면 빈 표).
  - 첫 발견 보상과 LastUsedAt 기록은 들어갈 때 한 번의 setData로 함께 저장한다.
- **D-S9-6. 화면:**
  - 서버→클라이언트 전용 Remote `BonusState(phase, endsAt, shards, earned)`를 둔다. phase는 "Active" 또는 "Ended", shards는 { Id, Position } 목록이다.
  - 클라이언트는 이 목록으로 로컬 폴더 `Workspace.BonusShards`에 파트를 만들고 속성 Zone, Kind="Bonus"를 붙인다. 기존 `ShardVisualController`가 이 폴더도 지켜보며 무지개빛 별로 그린다.
  - 섬에 있는 동안 기존 타이머 패널이 "Bonus Island m:ss"를 우선 보여 준다.
  - 알림 문구는 spec과 같다. 쿨다운 알림은 `ActionResult("EnterPortal", "PortalRecharging", 남은초)` 같은 기존 결과 경로로 보낸다.
- **D-S9-7. 보너스 별 색:** `WorldLayout.BonusShard`에 중심색(흰색)과 테두리색 몇 개를 두고, 별마다 테두리색을 돌아가며 써서 무지개빛을 낸다.

## In Scope와 완료 조건 (작업 단위)

| # | 작업 | 완료 조건 |
|---|------|-----------|
| 1 | Balance.Bonus 값과 spec | Balance.spec: 값, 키, 범위 |
| 2 | WorldLayout 섬·포털·보너스 색 + WorldLayout/MapPlan spec | 포털이 각 구역 바닥 위 구석에 있다. 섬 스폰 영역이 섬 바닥 위다. 섬과 다른 바닥이 닿지 않는다 |
| 3 | BonusRules 순수 모듈 + spec | spec 테스트 케이스 1~4 |
| 4 | ProfileSchema `Bonus` 필드 | spec TC5 |
| 5 | MapService: 섬, 포털 파트(반투명 고리), 프롬프트("Enter", 최대 거리 6). 포털의 반짝이 입자는 꺼진 채로 만들고, 클라이언트가 캐릭터와 포털 거리가 30 studs 이하일 때만 자기 화면에서 켠다 | Studio 확인 |
| 6 | Remotes `BonusState` 추가 (서버→클라이언트 전용) | 경계 테스트, OnServerEvent 연결 없음 |
| 7 | BonusService: 들어가기(검증·저장·이동·별 생성·전송), 휘두르기 판정, 끝내기(시간·전부·귀환·사망·퇴장) | spec TC6. 코드 검토와 Studio |
| 8 | ActionService Swing 분기와 쿨다운 공유 | 섬 세션 중 일반 조각을 잡지 않는다 |
| 9 | 클라이언트: BonusState 수신 → 로컬 파트, ShardVisualController가 BonusShards 폴더와 무지개빛 지원, 타이머·알림 | Studio 확인. ShowerModel/HudModel 문구 spec |
| 10 | 문서: setup.md Studio 절차(B-1~B-8), 기획 문서, QUALITY_SCORE | 문서 |
| 11 | Studio 플레이 테스트(에이전트) | 절차 전부 통과 기록 |

## 테스트 케이스

spec TC1~TC7을 그대로 쓴다. 추가 케이스:

- **K1 (조작):**
  - 포털 프롬프트를 멀리서 발동하도록 조작하면(클라이언트 위치 조작 없이 서버 거리 확인) 거부되고 세션이 없다.
  - 섬 세션이 없는 플레이어의 휘두르기는 보너스 별을 잡지 못한다.
- **K2 (동시성):**
  - 같은 플레이어가 프롬프트를 빠르게 두 번 발동해도 세션은 하나이고, 첫 발견 보상은 한 번이다.
  - 들어가기 저장이 실패하면 세션을 만들지 않고 이동하지 않는다.
- **K3 (종료 정리):**
  - 세션이 끝난 뒤 보너스 별 목록과 클라이언트 파트가 사라진다.
  - 끝난 뒤 도착한 휘두르기는 보너스 별을 잡지 못한다.
  - 사망으로 끝나면 포털 앞으로 옮기지 않는다(다시 생성 위치).

### Studio 절차 (setup.md에 추가)

| # | 절차 | 기대 |
|---|------|------|
| B-1 | 해변 포털 근처(30 studs 밖 → 안)로 이동 | 밖에서는 보이지 않거나 희미하고, 안에서 반짝인다. 6 studs 안에서 "Enter" 프롬프트가 뜬다 |
| B-2 | 처음 들어가기 | "Secret found! +100 Stardust", 섬 도착, "Bonus Island 0:45" 타이머, 무지개빛 별 30개 |
| B-3 | 보너스 별 잡기 | 가방은 그대로이고 별가루가 개당 +3 오른다 |
| B-4 | 로컬 서버 2명: 한 명만 섬에 들어감 | 다른 플레이어는 그 별을 보지 못한다 |
| B-5 | 45초 대기 또는 귀환 포털 | "Bonus over! +N Stardust", 해변 포털 앞으로 돌아온다 |
| B-6 | 곧바로 다시 들어가기 | "The portal is recharging (m:ss)", 이동하지 않는다 |
| B-7 | 구름숲 미해금 플레이어가 구름숲 포털 프롬프트 사용(서버 명령으로 위치 이동) | 거부된다 |
| B-8 | 재접속 | 발견 기록과 쿨다운이 남아 있다 |

## 하드 임계값

- 보너스 별은 플레이어당 30개 이하이고, 공유 조각 상한과 따로 센다.
- 새 클라이언트→서버 Remote가 없다. 서버→클라이언트 Remote는 `BonusState` 1개다.
- 새 Heartbeat·while 루프가 없다(서버는 조각 틱을 재사용한다).
- 품질: selene 에러 0, stylua 통과, typecheck 통과, 경계 테스트·Lune spec 전부 통과, 파일당 300줄 이하, rojo build 성공, gc ERROR 0
- 평가: 격리 Evaluator PASS, major 0

## Out of Scope

spec의 Out of Scope와 같다.

## 비기능 요구

- 서버 권한, 데이터 호환, 레이어 규칙은 spec과 같다.
- `layers.json`과 `known-violations.json`은 바꾸지 않는다.

## 변경 이력

- 2026-11-29: 작성. 같은 날 사용자 sign-off.
- 2026-11-29: 구현 메모(계약 변경 아님).
  - 섬 휘두르기는 `PlayerActions.swing`의 `context.Bonus` 분기로 판정한다(쿨다운·반경·Catch 재사용). 결과의 `Earned`가 있으면 ActionService가 공유 장부 대신 `BonusService.claim`을 부른다.
  - `PlayerActions.merge`가 `Bonus` 필드를 그대로 넘긴다. 빠뜨리면 휘두르기 한 번에 발견 기록이 사라진다.
  - D-S9-6의 "로컬 폴더 BonusShards" 대신, 이 화면의 `Workspace.Shards` 폴더에 로컬 파트를 넣는다. 그러면 기존 ShardVisualController가 그대로 별과 잡힘 반짝임을 그린다. 서버 ShardService는 자기 파트 목록만 다루므로 섞이지 않는다. 클라이언트 표시 방식 차이라 판정과 데이터는 같다.
  - 포털 반짝이는 클라이언트 `PortalController`가 0.25초마다 거리로 켠다(클라이언트 루프, 서버 루프 없음).
  - 포털을 쓸 수 없을 때의 알림은 `ActionResult("EnterPortal", 코드, 남은 초)`로 보내고, HudController가 BonusModel 문구로 보인다.
  - 테스트 파일: `Bonus.spec`(TC1~TC5, K1 일부), `MapPlan.bonus.spec`(섬·포털 위치), `BonusModel.spec`(문구).
- 2026-11-29: 1차 평가(PASS, major 1 / minor 7) 후 수정 메모(계약 변경 아님).
  - #1 PortalController가 World의 DescendantAdded·Removing으로 반짝이 목록을 맞춘다(StreamingEnabled에서 늦게 들어온 포털).
  - #2 보너스 약속 값(phase, 귀환 값, 액션 이름, 사유 코드, 거리)을 `shared/Config/BonusNames` 한곳에 두고, 순수 모듈의 값과 같은지 spec이 확인한다.
  - #3 들어가기 저장 실패를 화면에 알린다. #4 캐릭터가 바뀌면(다시 생성 등) 세션을 끝낸다. #7 Shards 폴더가 다시 생기면 보너스 별을 다시 만든다. #8 포털 발동을 플레이어마다 0.5초 간격으로 처리한다.
  - #5 게시 절차 주의(구버전 서버 내리기)를 setup.md에 적었다. #6 Found=false와 구름숲 섬 휘두르기 테스트를 더했다.
- 2026-11-29: 2차 평가 PASS(major 0 / minor 2). 캐릭터 교체 종료 사유를 "Replaced"로 나누고, 발동 간격 범위를 주석에 적었다. Studio 플레이 테스트 B-1~B-8 통과 — [sprint-9-eval.md](sprint-9-eval.md).
