# Sprint Contract — Sprint 5: 랜턴 그물, 상태 동기화, HUD와 상점 — 2026-11-28

> 상태: **sign-off됨 — 2026-11-28 (사용자)**
> 근거: [spec.md](spec.md) In Scope 3(Tool 지급)·5(환전 요청)·7(해금 프롬프트)·9(동기화)·10(UI), D13(영어 UI), D15(디자인 지향점), 비기능 접근성, 완료 조건 전체. MVP의 마지막 스프린트다. 이전 스프린트: [archive/sprint-4-plan.md](archive/sprint-4-plan.md)

## 목표 (1문장)

플레이어가 명령창 없이 게임을 끝까지 할 수 있다. 랜턴 그물을 클릭하거나 탭해 조각을 모으고, 관측소 프롬프트로 환전하고, 상점에서 업그레이드를 사고, 장벽 프롬프트로 구름숲을 해금한다. 그동안 HUD가 서버가 정한 별가루와 가방 상태를 그대로 보여준다.

## 이번 계약에서 정하는 것

**D-S5-1. 클라이언트 입력은 Sprint 3의 Remote 4개만 부른다.**
- 랜턴 그물 Tool의 `Activated` → `Swing`
- 관측소 ProximityPrompt → `Convert`
- 상점 구매 버튼 → `BuyUpgrade(axis)`
- 장벽 ProximityPrompt → `UnlockZone("CloudForest")`
- 서버의 판정, 빈도 제한, 저장 경로는 바꾸지 않는다.
- Tool과 ProximityPrompt 인스턴스는 서버가 만든다. Tool은 `StarterPack`에 두고, 프롬프트는 관측소와 장벽 파트에 단다.

**D-S5-2. 서버 → 클라이언트 Remote 2개와 클라이언트 → 서버 동기화 요청 1개를 더한다.** Sprint 3 D-S3-1("Remote 4개만")을 이 계약에서 넓힌다.

| Remote | 방향 | 인자 | 용도 |
|--------|------|------|------|
| `StateChanged` | 서버 → 그 플레이어 | 데이터 스냅샷 (`Stardust`, `Upgrades`, `UnlockedZones`, `Bag`) | 로드 직후와 데이터가 바뀔 때마다 보낸다 |
| `ActionResult` | 서버 → 그 플레이어 | `remote: string`, `code: string`, `gained: number?` | 행동 결과 코드. 가방 가득 안내, 획득 피드백, 구매 실패 표시에 쓴다 |
| `RequestSync` | 클라이언트 → 서버 | 없음 | 클라이언트가 준비되면 현재 스냅샷을 다시 받는다. 빈도 제한은 초당 2회다 |

- 클라이언트는 스냅샷을 **표시용으로만** 쓴다. 가격과 다음 효과는 `shared`의 Balance와 Economy로 계산해 보여주지만, 구매할 수 있는지는 서버가 정한다.
- 정상 플레이에서 늘 나오는 결과(쿨다운 등)도 `ActionResult`로 보낸다. 다만 쿨다운 결과는 보내지 않는다. 클릭이 많아 트래픽만 늘기 때문이다.

**D-S5-3. 데이터 변경 알림은 ProfileService가 낸다.**
- `setData`에 성공하거나 로드가 끝나면 구독자를 부른다.
- 동기화 Service가 구독해 `StateChanged`를 보낸다.
- ActionService가 데이터마다 알림을 직접 보내지 않으므로, 저장된 값과 보내는 값이 어긋나지 않는다.

**D-S5-4. 화면 계산은 순수 모듈로 분리한다.**
- 클라이언트 `client/UI`에 순수 화면 모델 모듈을 둔다. 입력은 스냅샷, Balance, Economy이고, 출력은 표시할 값이다.
- 표시할 값: 별가루 문자열, 가방 `현재/용량`, 가득 참 여부, 상점 4줄(현재 레벨, 다음 효과, 가격, 구매 가능 여부 또는 최대 레벨), 해금 프롬프트 문구.
- D-S1-1처럼 require 없이 인자로 받는다. 그래서 Lune으로 테스트할 수 있다.
- UI 구성 요소(인스턴스 생성)와 Controller(입력, Remote)는 Studio에서 확인한다.

**D-S5-5. 화면은 D15를 따른다.**
- 짙은 남색 반투명 패널에 둥근 모서리(UICorner)를 쓰고, 조각 색과 같은 청백색을 강조색으로 쓴다.
- HUD는 화면 모서리에 둔다. 별가루와 가방은 왼쪽 위, 상점 버튼은 오른쪽 아래다.
- 버튼은 최소 44×44 px로 한다(spec 접근성).
- 모든 문구는 영어다(D13). 서버와 클라이언트가 함께 쓰는 문구(구역 이름, 프롬프트, Tool 설명)는 `shared/Config/UiText`, 화면 전용 문구는 화면 모델 모듈에 둔다. (변경됨, 변경 이력 참고)
- 획득 피드백은 둘이다. 가방 숫자를 짧게 튀기는 트윈, 그리고 "+N" 문구가 위로 떠올랐다가 사라지는 효과다.

## In Scope

1. `shared/Net/Remotes`: D-S5-2의 Remote 3개를 정의한다. 서버 → 클라이언트 Remote도 이 모듈에서 정의한다.
2. 서버
   - ProfileService 변경 알림(D-S5-3)
   - 동기화 Service: `StateChanged`, `RequestSync` 처리, 빈도 제한
   - ActionService가 처리 결과를 `ActionResult`로 보낸다. 휘두르기 성공 시 `gained`는 얻은 조각 수다.
   - 랜턴 그물 Tool 생성(StarterPack)
   - 관측소와 장벽의 ProximityPrompt
   - 해금한 플레이어에게는 장벽 프롬프트를 숨긴다. 클라이언트가 스냅샷을 보고 숨긴다.
3. 클라이언트
   - 화면 모델 순수 모듈 + spec
   - HUD와 상점 UI 구성 요소(`client/UI`)
   - Controller(`client/Controllers`): 상태 보관, 입력·프롬프트·버튼 → Remote, 결과 피드백
   - `client/Runtime`에서 Loader로 시작한다(기존 구조).
4. 문서: [QUALITY_SCORE.md](../../docs/QUALITY_SCORE.md), [NETWORKING.md](../../docs/golden-principles/NETWORKING.md)(서버 → 클라이언트 예시), [setup.md](../../docs/guides/setup.md)에 Studio 절차 U1~U9를 넣는다.

## Out of Scope

- 사운드, 파티클 효과, 조각 애니메이션, 아트 맵
- 현지화(LocalizationTable), 수익화, 리더보드, 설정 메뉴
- 모바일 전용 레이아웃(최소 버튼 크기 외)
- 3·4구역, 차별점 메커닉
- tech-debt 9·11·12·13·14번

## 완료 조건

- [ ] 첫 접속한 플레이어는 랜턴 그물을 갖고 해변에서 시작한다. HUD에 별가루 0, 가방 0/20이 보인다(spec 완료 조건 1).
- [ ] 그물을 클릭하거나 탭하면 반경 안의 조각이 사라지고 HUD 가방 숫자가 오른다. 가득 차면 안내가 보인다(spec 2, 3).
- [ ] 관측소 프롬프트로 환전하면 가방이 0이 되고 별가루가 오른다. 관측소 밖에는 프롬프트가 없다(spec 4).
- [ ] 상점에서 업그레이드를 사면 별가루가 줄고, 레벨과 효과가 즉시 반영된다. 최대 레벨은 비활성이다(spec 5).
- [ ] 장벽 프롬프트로 구름숲을 해금하면 장벽을 지나 구름숲 조각을 모을 수 있다. 해금하면 프롬프트가 사라진다(spec 6).
- [ ] 재접속하면 모든 값이 퇴장 직전과 같고 HUD도 그 값을 보여준다(spec 7).
- [ ] 클라이언트가 보내는 값은 축 이름, 구역 이름뿐이고(Sprint 3 그대로), 새 Remote의 클라이언트 → 서버 인자는 없다.
- [ ] 화면 모델 순수 모듈은 require와 Roblox 전역을 쓰지 않는다(grep). V1~V9가 spec으로 통과한다.
- [ ] typecheck, selene, stylua, 경계 테스트, luau-test, rojo build, GC가 모두 통과하고, push 후 GitHub CI도 통과한다.
- [ ] `layers.json`과 `known-violations.json`이 바뀌지 않는다.
- [ ] Studio 절차 U1~U9가 문서에 있다. 실행 결과는 사용자가 확인한다.

## 테스트 케이스 — 자동 (화면 모델 V)

| # | 입력 | 기대 |
|---|------|------|
| V1 | 첫 접속 스냅샷 | 별가루 "0", 가방 "0/20", 가득 아님 |
| V2 | 가방 {해변 15, 구름숲 5}, 용량 Lv0 | "20/20", 가득 참 |
| V3 | 용량 Lv1, 가방 25 | "25/30", 가득 아님 |
| V4 | 별가루 0, 9, 1234, 1,234,567, 10^12 | "0", "9", "1,234", "1,234,567", "1,000,000,000,000" (천 단위 쉼표, 정수) |
| V5 | 상점, 첫 접속 | 4줄(Radius, Cooldown, Catch, Capacity 순). 레벨 0, 다음 효과(반경 6 → 7 등), 가격 10, 별가루 0이라 구매 불가 |
| V6 | 별가루 10 | Radius 줄 구매 가능 |
| V7 | Catch 최대 레벨(8) | 그 줄은 "MAX", 가격 없음, 구매 불가 |
| V8 | 해금 프롬프트: 미해금 별가루 100 / 300 / 해금됨 | 문구에 "300 Stardust" 표시, 100은 부족 표시 / 300은 가능 / 해금됨이면 프롬프트 숨김 |
| V9 | 잘못된 스냅샷(nil, 필드 누락, 문자열 별가루) | 오류 없이 기본값(0, 0/20)을 보여준다 |

## 테스트 케이스 — Studio (사용자 확인)

전제: Sprint 2~4 Studio 절차의 전제와 같다(빈 플레이스, 게시, API 접근 허용).

| # | 절차 | 기대 |
|---|------|------|
| U1 | 처음 플레이 | 손에 랜턴 그물(백팩 1번). 왼쪽 위 HUD "0 Stardust", "Bag 0/20" |
| U2 | 조각 옆에서 클릭 | 조각 2개가 사라지고, "+2"가 떠오르고, 가방 2/20 |
| U3 | 가방이 가득 찰 때까지 수집 | "Bag full — return to the Observatory" 같은 안내가 보이고 더 늘지 않는다 |
| U4 | 관측소로 가서 프롬프트(E 또는 탭) | 가방 0/20, 별가루 증가. 관측소 밖에서는 프롬프트가 없다 |
| U5 | 상점 버튼 → Radius 구매 | 별가루 감소, Radius 레벨 1, 다음 효과와 가격 갱신. 돈이 부족한 줄은 비활성 표시 |
| U6 | 클릭 연타(초당 10회 이상) | 쿨다운에 맞춰서만 수집, 서버 출력 창 경고는 빈도 초과 1회뿐 |
| U7 | 별가루 300 이상에서 장벽 프롬프트 | 해금, 프롬프트 사라짐, 장벽 통과 |
| U8 | 정지 후 다시 플레이 | HUD가 저장된 값으로 시작, 장벽 프롬프트 없음 |
| U9 | 모바일 에뮬레이터(Studio 기기 에뮬레이션)로 U1~U5 | 탭으로 수집, 프롬프트 탭, 상점 버튼이 손가락 크기 이상 |

## 하드 임계값

- `StateChanged`는 데이터 변경 한 번에 1회 이하(같은 프레임의 여러 변경은 1회로 묶어도 된다).
- `RequestSync` 빈도 제한 초당 2회. 버튼 최소 44×44 px.
- 새 파일 300줄 이하, `--!strict`, selene 에러 0, stylua 통과.

## 비기능 요구

- 서버 권한: HUD와 상점이 보여주는 값은 표시용이다. 구매 가능 여부, 가격, 결과는 서버가 정한다(위반 시 blocker).
- 클라이언트 오류가 서버에 영향을 주지 않는다. 클라이언트 Controller의 오류는 그 화면 기능만 멈춘다.
- 다른 플레이어의 데이터는 보내지 않는다(`FireClient`만 쓰고 `FireAllClients`는 쓰지 않는다).

## 변경 이력

- 2026-11-28: 초안 작성
- 2026-11-28: 사용자 sign-off
- 2026-11-28: 구현 메모(계약 변경 아님).
  - 모듈 배치:
    - 서버: `SyncService`(StateChanged, RequestSync), `ToolService`(StarterPack의 LanternNet)
    - 프롬프트: `MapService`가 관측소 바닥판과 장벽에 단다
    - 결과 알림: `ActionService`가 ActionResult를 보낸다
    - 클라이언트: `client/UI`의 HudModel(순수), Theme, HudView, ShopView. `client/Controllers`의 HudController, InputController
  - 프롬프트는 이름이 아니라 속성 `Remote`(Convert / UnlockZone)와 `Zone`으로 식별한다. 그래서 클라이언트가 서버 코드를 몰라도 된다.
  - 스냅샷에는 Stardust, Upgrades, UnlockedZones, Bag만 담는다(Version은 보내지 않는다). 같은 프레임의 변경은 task.defer로 1회로 묶는다.
  - 저장이 거부되면 ActionResult 코드 `SaveRejected`를 보내고, 클라이언트는 일반 오류 문구를 보여준다.
  - InputController는 클릭 간격을 0.12초 이상 둔다(서버 한도 초당 10회보다 느리게). 그래서 U6의 기대를 "빈도 초과 경고는 없거나 1회뿐"으로 적었다.
  - 해금 프롬프트의 문구(가격, 부족한 양)는 클라이언트가 HudModel 결과로 바꾼다. 해금했으면 클라이언트에서 숨긴다.
- 2026-11-28: 1차 평가(PASS, major 2, minor 7) 후 수정. 계약 내용은 바뀌지 않았다.
  - #1 터치 전용 기기에서는 Shop 버튼을 위로 올린다(오른쪽 아래에서 200 px). Roblox 기본 점프 버튼과 겹치지 않게 하려는 것이다.
  - #2 장벽 프롬프트 규칙을 World의 DescendantAdded와 ProximityPromptService.PromptShown에서도 적용한다. StreamingEnabled에서 늦게 들어온 프롬프트도 숨겨진다.
  - #3 휘두를 때마다 그물 끝 등불이 잠깐 밝아진다(`client/UI/SwingEffect.luau`). spec In Scope 10의 "휘두르기 피드백"이다.
  - #4 HudModel spec을 보강했다.
    - 알림 코드별 문구
    - 최대 레벨을 넘은 저장 값
    - 소수·음수·NaN 가방 값
    - 프롬프트 문구
  - #5 로드 전·캐릭터 없음 결과는 플레이어마다 2초에 한 번만 보낸다.
  - #6 ProfileService 변경 구독자는 task.defer로 부른다. 이제 setData는 구독자가 무엇을 하든 양보하지 않는다.
  - #7 서버와 클라이언트가 함께 쓰는 문구(구역 표시 이름, 프롬프트, Tool 설명)를 `shared/Config/UiText.luau`로 모았다.
    - D-S5-5의 "문구는 화면 모델 한곳"을 이 방식으로 지킨다. 그래서 HudModel env에 Text가 추가됐다.
    - 장벽 프롬프트 ObjectText에서 "Unlock"이 겹치지 않고, 내부 ID도 보이지 않는다.
  - #8 가방 용량 계산에 레벨 상한을 적용한다.
  - #9 비활성 버튼 바탕을 밝혀 대비를 약 5.6:1로 올렸다. 알림 글자에는 외곽선을 넣었다.
- 2026-11-28: 2차 평가(PASS, blocker 0, major 0, minor 7) 뒤 D-S5-5를 정정했다(위임 결정).
  - 사용자는 "물어보지 말고 최적으로 진행하라"고 sign-off를 위임했다. 그래서 Generator가 정했다.
  - 1차 수정에서 공용 문구를 `UiText`로 옮긴 것은 D-S5-5의 문면("문구는 화면 모델 모듈 한곳")을 바꾼 것이다. 그런데 "계약 변경 아님"으로 잘못 기록했다.
  - 서버도 같은 문구를 써야 하므로, 계약을 "공유 문구는 UiText, 화면 전용 문구는 화면 모델"로 고쳤다.
  - 사용자가 아침에 검토할 결정 목록에 넣는다(`.claude/harness/handoff-*.md`).
  - 남은 minor 7건은 Sprint 6(안정화)에서 고친다. tech-debt 15번에 기록했다.
