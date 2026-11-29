# Sprint Contract — Sprint 10 아트 맵 전환 — 2026-11-29

> 상태: **sign-off됨 — 2026-11-29 (사용자)**
> 근거: [spec.md](../spec.md)(2026-11-29 sign-off, 결정 A1~A9). 이전 스프린트: [sprint-9-plan.md](sprint-9-plan.md)

## 목표 (1문장)

플레이어가 같은 규칙으로 플레이하면서, 구역마다 다른 바닥·장식·하늘색의 밤 풍경과 유성우 하늘 효과, 효과음 3종을 보고 들을 수 있다.

## 이번 계약에서 정하는 것 (Planner 권고, sign-off 때 함께 확인)

| # | 결정 | 이유 |
|---|------|------|
| D-S10-1 | 장식 배치는 새 순수 모듈 `server/Services/DecorPlan`이 WorldLayout에서 계산한다. 위치는 고정 시드의 자체 난수(LCG)로 정해 매번 같다. 장식 종류의 모양(파트 묶음)도 DecorPlan 안의 표로 정한다 | MapPlan(218줄)과 MapService(275줄)가 300줄 한도에 가깝다. 순수 모듈이라 Lune spec으로 배치 규칙을 검사할 수 있다 |
| D-S10-2 | 장식 인스턴스는 새 `server/Services/DecorService`가 `Workspace.World.Decor` 폴더 아래 Model로 만든다(이름 `<곳>_<종류>_<n>`, 속성 `Zone`). 모든 파트 Anchored, CanCollide·CanTouch·CanQuery = false, CastShadow = false | 장식만 따로 켜고 끌 수 있어 FPS 비교(장식 유무)가 쉽다. 그림자를 끄면 휴대폰 부담이 준다 |
| D-S10-3 | 기존 파트의 외형은 MapPlan의 PALETTE와 재질만 바꾼다. 해변 땅 Sand, 구름숲 Grass(이끼색), 오로라 고원 Snow, 길 Slate, 장벽 ForceField(반투명), 관측소 Marble + 돔 장식(장식 쪽), 보너스 섬 Glacier, 시작 지점 Slate. 크기·위치·CanCollide·충돌 그룹은 바꾸지 않는다 | spec A8. 판정 불변 |
| D-S10-4 | 장식이 놓이는 "곳"은 6군데: 해변, 구름숲, 오로라 고원, 보너스 섬, 시작 지점·관측소(해변 바닥 위 관측소 주변), 길(다리·착지대 양옆 바깥). 곳마다 3~4종 | spec A2 |
| D-S10-5 | 클라이언트 분위기는 순수 모듈 `client/UI/Ambience`(구역 판정, 구역별 값, 전환 보간, 유성우 금빛)와 `client/Controllers/AmbienceController`(Lighting 적용, 유성우 빛줄기)로 나눈다. 구역별 값과 소리 표는 `shared/Config/ArtConfig`에 둔다 | 판정·보간을 Lune으로 검사한다. 값은 한곳에서 바꾼다 |
| D-S10-6 | 분위기 적용 대상: `Lighting.Ambient`, `OutdoorAmbient`, `FogColor`, 그리고 클라이언트가 Lighting 아래 만드는 `ArtAtmosphere`(Atmosphere)와 `ArtColor`(ColorCorrectionEffect). 이미 Atmosphere가 있으면 새로 만들지 않고 그 값을 게임 중 이 화면에서만 바꾼다(2026-11-29 변경, 아래 변경 이력). Sky는 만들지도 바꾸지도 않는다 | 사용자가 넣은 하늘 에셋을 건드리지 않는다(spec 가정). Atmosphere가 둘이면 어느 쪽이 쓰일지 불분명하다 |
| D-S10-7 | 구역 판정: 캐릭터 위치가 어느 구역·섬 바닥 상자의 수평 범위 안이고 높이가 바닥 윗면 −5 ~ +40 사이면 그 곳이다. 아니면 직전 값을 유지하고, 처음에는 해변이다. 0.25초마다 확인한다 | 길 위에서 깜빡이지 않는다 |
| D-S10-8 | 유성우 빛줄기: 클라이언트가 캐릭터 위 약 120 studs에 보이지 않는 파트를 두고 ParticleEmitter로 대각선 빛줄기를 낸다(0.25초마다 위치를 맞춘다). `ShowerState`가 Shower일 때만 켠다. 금빛은 `ArtColor` 색조로 더한다 | 새 Remote 없이 기존 상태를 쓴다 |
| D-S10-9 | 효과음은 `client/Controllers/SoundController`가 SoundService 아래 로컬 Sound로 재생한다. 조각 잡기 = 내 휘두르기 ActionResult가 별가루·조각을 얻었을 때, 유성우 예고 = ShowerState가 Warning이 될 때, 포털 입장 = BonusState가 Active로 처음 바뀔 때. 소리 경로는 `rbxasset://sounds/` 내장 파일 중 Studio에서 재생을 확인한 것으로 정하고, 음량 0.5 이하 | spec A4. 서버 변경 없음 |
| D-S10-10 | "전" 화면 5장은 구현 전에 아래 카메라 표로 찍어 `archive/sprint-10-shots/`에 둔다(저장소에 커밋). "후" 화면도 같은 표로 찍는다 | 같은 위치·각도 비교(spec A9) |

### 카메라 표 (전후 공통)

| 곳 | 캐릭터 위치 | 카메라 위치 → 바라보는 점 |
|----|-------------|---------------------------|
| 시작 지점·관측소 | (0, 4, 30) | (0, 22, 75) → (0, 4, −40) |
| 해변 | (30, 4, 0) | (58, 25, 52) → (0, 2, −10) |
| 구름숲 | (0, 44, −240) | (42, 66, −185) → (0, 42, −250) |
| 오로라 고원 | (0, 84, −430) | (42, 106, −375) → (0, 82, −440) |
| 보너스 섬 | (0, 203, 280) | (0, 216, 255) → (0, 201, 305) |

## In Scope와 완료 조건 (작업 단위)

| # | 작업 | 검증 |
|---|------|------|
| 1 | "전" 화면 5장 촬영(지금 맵, 카메라 표) | 파일 5개 |
| 2 | `ArtConfig`: 곳별 분위기 값, 유성우 금빛, 소리 3종 경로·음량 | spec(TC6) |
| 3 | MapPlan: PALETTE·재질 변경(D-S10-3) | 기존 MapPlan·WorldLayout spec 통과 + TC1 Neon 없음 |
| 4 | DecorPlan: 곳별 장식 종류 표와 배치, 포털 단서 장식 | spec TC1~TC3 |
| 5 | DecorService: Decor 폴더와 Model 생성, 광원 그림자 끔 | Studio 확인 |
| 6 | Ambience(순수): 구역 판정, 보간, 유성우 금빛 | spec TC4·TC5 |
| 7 | AmbienceController: Lighting 적용, ArtAtmosphere(또는 기존 Atmosphere)·ArtColor, 유성우 빛줄기 | Studio 확인 |
| 8 | SoundController: 효과음 3종 | Studio 확인(출력 오류 없음) |
| 9 | 문서: setup.md "아트 맵 확인" 절차(A-1~A-8), 기획 문서, QUALITY_SCORE, tech-debt #18 삭제 | 문서 |
| 10 | Studio 플레이 테스트(에이전트) + "후" 화면 5장 + FPS 비교 | 절차 기록 |
| 11 | 사용자에게 전후 비교를 보여 주고 승인 받기 | 사용자 승인 |

## 테스트 케이스

1. 장식 속성(DecorPlan spec): 모든 장식 파트가 Anchored, CanCollide·CanTouch·CanQuery false, CastShadow false. Neon 재질 없음(MapPlan 결과 포함).
2. 장식 배치(DecorPlan spec):
   - 조각 스폰 영역(구역 3곳 + 섬), 길, 관측소 판정 영역, 시작 지점과 수평으로 겹치지 않는다.
   - 숨은 포털 중심에서 6 studs 이상. 포털마다 6~12 studs 안에 단서 장식이 정확히 1개.
   - 곳마다 장식 종류 3~4개. 땅에 놓는 장식은 자기 바닥 윗면에 닿고, 떠 있는 종류는 윗면 위 3~25 studs.
   - 길 장식은 길 상자 바깥 3 studs 안쪽 띠에 있고 길 위를 막지 않는다.
3. 개수와 결정성: 장식 파트 ≤ 600, 곳마다 ≤ 150, 광원 ≤ 8(곳마다), 광원 Shadows false. `DecorPlan.build(WorldLayout)`를 두 번 부르면 결과가 같다.
4. 구역 판정(Ambience spec): 해변 (0, 1, 0) → Beach, 구름숲 (0, 41, −240) → CloudForest, 오로라 (0, 81, −430) → AuroraPlateau, 섬 (0, 201, 300) → BonusIsland, 길 위 (0, 20, −140)과 바닥 밖 → 직전 값, 직전 없음 → Beach, NaN 좌표 → 직전 값.
5. 보간(Ambience spec): 0초 = 시작값, 1초 = 중간, 2초 이상 = 목표값. 음수·NaN 시간은 0초로 본다. 유성우 중이면 금빛이 섞이고, 끝나면 구역 값이다.
6. 설정(ArtConfig spec): 곳마다 분위기 값이 모두 있고 색은 0~255. 소리 3종 모두 `rbxasset://sounds/`로 시작하고 음량 0~0.5.
7. 회귀: 기존 spec 30개와 경계 테스트가 그대로 통과한다. `WorldLayout.luau`는 이번 스프린트에서 diff가 없다(평가자가 `git diff`로 확인).

### Studio 절차 (setup.md에 추가)

| # | 절차 | 기대 |
|---|------|------|
| A-1 | 카메라 표 5곳 "후" 화면 | 바닥 재질·장식·하늘색이 곳마다 다르다. 조각이 장식에 가려지지 않는다 |
| A-2 | 해변 → 구름숲 → 오로라 → 보너스 섬 이동 | 하늘·빛이 약 2초에 걸쳐 바뀐다. 길 위에서는 깜빡이지 않는다 |
| A-3 | 큰 장식(야자수·바위)으로 걸어 들어가기 | 통과한다 |
| A-4 | 유성우(예고 → 시작 → 끝) | 예고 효과음, 하늘 빛줄기와 금빛, 끝나면 원래 하늘 |
| A-5 | 조각 잡기, 포털 입장 | 효과음. 출력에 소리 로드 오류 없음 |
| A-6 | 로컬 서버 2명, 서로 다른 구역 | 각자 자기 구역 하늘 |
| A-7 | 휴대폰 에뮬레이션 FPS: Decor 폴더 있을 때 / 없을 때(클라이언트에서 Parent 잠시 해제) | 10% 넘게 떨어지지 않는다 |
| A-8 | 회귀: 수집·환전·해금 장벽·보너스 포털 | 이전과 같다 |

## 하드 임계값

- 장식 파트 ≤ 600(전체), ≤ 150(곳마다), 광원 ≤ 8(곳마다), 그림자 없음
- FPS 하락 ≤ 10%(장식 유무 비교, Studio 휴대폰 에뮬레이션)
- 새 Remote 없음, 서버 판정 코드 변경 없음, WorldLayout 좌표 변경 없음
- 품질: selene 에러 0, stylua 통과, typecheck 통과, 경계 테스트·Lune spec 전부 통과, 파일당 300줄 이하, rojo build 성공, gc ERROR 0
- 평가: 격리 Evaluator PASS, major 0. 사용자 전후 화면 승인

## Out of Scope

- Terrain, 업로드 에셋, 배경 음악, 3종 외 효과음, 낮·밤 순환, 날씨
- 구역 크기·모양·위치 변경, 4구역
- Sky 오브젝트 추가·변경(사용자가 넣은 하늘 에셋 포함)

## 비기능 요구

- 장식·하늘·소리는 판정에 쓰지 않는다. 클라이언트는 자기 화면의 Lighting·소리만 바꾼다.
- 레이어 규칙을 지킨다(DecorPlan·Ambience는 require 없는 순수 모듈).
- 깜빡이는 효과를 쓰지 않는다. 효과음 음량 0.5 이하.
- `layers.json`과 `known-violations.json`은 바꾸지 않는다.

## 변경 이력

- 2026-11-29: 작성. 같은 날 사용자 sign-off.
- 2026-11-29: 구현 메모(계약 변경 아님).
  - 작업 1: "전" 화면 5장을 카메라 표대로 찍어 `archive/sprint-10-shots/before-*.jpg`에 두었다.
  - D-S10-1을 300줄 한도에 맞춰 순수 모듈 넷으로 나눴다: `DecorGeometry`(파트 생성·회전 경계 상자·사각형 계산), `DecorShapes`(해변·구름숲·오로라 종류와 포털 단서), `DecorProps`(보너스 섬 종류, 관측소·길의 정해진 자리), `DecorPlan`(배치). 순수 모듈은 서로 require하지 않으므로 `DecorPlan.build(layout, kit)`가 세 모듈을 kit으로 받는다. DecorService와 spec이 kit을 넘긴다.
  - TC2 "관측소 판정 영역과 겹치지 않는다"의 예외: 관측소 돔·망원경(Hub의 Dome)은 관측소 지붕 위에 올라가므로, 겹치는 대신 모든 파트가 지붕 윗면(판정 영역 윗면 − 0.6) 위에 있는지 검사한다. 판정 영역 안(바닥~지붕 아래)에는 장식이 없다.
  - 길 장식은 다리(길이 20 이상인 길 상자) 양옆에만 둔다. 장벽 중심 3 studs 안의 기둥과 장벽을 가로지르는 난간대는 만들지 않는다.
  - D-S10-9 소리: 이 PC Studio의 내장 소리(`content/sounds`)는 11개뿐이라 가장 가까운 것을 골랐다 — 조각 잡기 `volume_slider.ogg`, 유성우 예고 `impact_explosion_03.mp3`(음량 0.2), 포털 입장 `impact_water.mp3`. Studio 재생 확인은 작업 10에서 한다.
  - 분위기·소리 컨트롤러는 RequestSync 응답을 놓치지 않도록 Remote 연결을 Init에서 한다.
- 2026-11-29: 1차 평가(PASS, major 1 / minor 5) 후 수정 메모(계약 변경 아님).
  - #1 포털 이격과 통로 검사를 모듈 상수가 아니라 계약 값(6, 10)으로 검사한다. #3 구역 장식이 통로(x −10~10)에 들어오지 않는지 검사를 더했다.
  - #2 Hub 장식은 해변 바닥 안·바닥 윗면(돔은 지붕 윗면)에 닿는지, Path 장식은 다리 z 범위 안·다리 윗면 −1~+3인지 검사한다.
  - #4 `Ambience.alpha`는 +inf 경과를 목표값(1)으로 본다.
  - 300줄 한도 때문에 TC3(개수·결정성)와 경계 상자 검사를 `DecorPlan.count.spec.luau`로 나눴다.
  - #5(소리 선택·휴대폰 재생), #6(ForceField 장벽이 깜빡여 보이는지)은 Studio 작업 10에서 확인한다.
- 2026-11-29: **계약 변경 (사용자 재-sign-off)** D-S10-6. 테스트 플레이스에 사용자가 넣은 Atmosphere가 있어 구역별 안개가 적용되지 않았다. 사용자 선택: "게임 중에만 사용" — 기존 Atmosphere가 있으면 그 값을 클라이언트 실행 중에만 구역 값으로 바꾼다. 플레이스 파일에는 저장되지 않고, 이름도 바꾸지 않는다. 같은 날 전후 화면 승인(작업 11).
- 2026-11-29: 2차 평가 PASS(major 0 / minor 1). Hub 장식에도 통로 검사를 더했다. Studio에서 유성우 빛줄기가 보이지 않아 입자 크기·속도·개수를 맞췄다(계약 변경 아님, 표시 값). Studio 결과 — [sprint-10-eval.md](sprint-10-eval.md).
- 2026-11-29: 계약 변경 검증(PASS, major 0 / minor 3) 후 정리. 기존 Atmosphere가 늦게 복제되면 둘이 생기지 않도록 AmbienceController가 `game.Loaded`를 기다린 뒤 고른다. setup.md·작업 7 문구를 기존 Atmosphere에 맞췄다. 계약을 `archive/sprint-10-plan.md`로 보관하며 링크를 고쳤다.
