# Sprint Contract — Sprint 13 첫 접속 안내 — 2026-11-29

> 상태: **sign-off됨 — 2026-11-29 (사용자)**
> 근거: [spec.md](spec.md)(2026-11-29 sign-off, 결정 Q1~Q7, R1~R6). 이전 스프린트: [archive/sprint-12-plan.md](archive/sprint-12-plan.md)

## 목표 (1문장)

새 플레이어가 화면 왼쪽의 "Step k/4" 한 줄 안내와 관측소 선, Shop 반짝임을 따라 그물 들기부터 첫 업그레이드까지 마치고, 이미 진행한 플레이어에게는 아무것도 보이지 않는다.

## 이번 계약에서 정하는 것 (Planner 권고, sign-off 때 함께 확인)

| # | 결정 | 이유 |
|---|------|------|
| D-S13-1 | 단계 계산은 새 순수 모듈 `client/UI/GuideModel`: `build(env, snapshot, session) -> Guide`. env는 `{ Balance, Economy, StartZone, Text }`(HudModel과 같은 주입 방식), session은 `{ Equipped: boolean }`. 결과는 `{ Step: 0..4, Done: boolean, Title: string, Text: string, ShowBeam: boolean, PulseShop: boolean }` | spec R1·R2를 Lune으로 테스트한다(require·Roblox API 없음) |
| D-S13-2 | 가장 싼 업그레이드 가격은 `Economy.upgradeCost(Balance, axis, 0)`을 `HudModel.AXES` 순서로 모두 보고 가장 작은 값을 쓴다. 숫자가 아닌 값은 건너뛴다 | spec R2 "설정에서 읽는다". 지금 값은 10 |
| D-S13-3 | 화면과 연결은 새 Controller `client/Controllers/GuideController`. HudController는 바꾸지 않거나 한 줄(스냅샷을 넘기는 연결)만 더한다. 스냅샷은 GuideController가 `StateChanged`를 직접 구독해 받는다(기존 Remote 재사용, 새 Remote 없음) | HudController 287줄. 300줄 한도 |
| D-S13-4 | 그물 들기 감지: 캐릭터에 `InstanceNames.ToolName` Tool이 들어오면 session.Equipped = true(이번 접속 동안 유지, 캐릭터가 다시 생겨도 유지) | spec R1 "이번 접속에서 한 번이라도" |
| D-S13-5 | 안내 상자는 `HudLayout`에 `GUIDE` 상자를 더해 왼쪽 열에 둔다. 넓은 화면은 가방 알림 아래, 좁은 화면은 왼쪽 열로 내려간 유성우 타이머·알림 아래. `HudLayout.place`의 결과에 `Guide` 상자를 더하고 기존 spec에 겹침·화면 안 검사를 더한다 | spec R3·TC10 |
| D-S13-6 | 관측소 선: 클라이언트가 Attachment 두 개(캐릭터 HumanoidRootPart, 관측소 위치 `WorldLayout.Observatory.Center`의 투명 Anchored 파트)와 Beam 하나를 만든다. ShowBeam이 바뀔 때만 만들고 지운다. 숨김 조건: 캐릭터가 `WorldLayout.Observatory` 상자 안, 또는 `WorldLayout.BonusIsland.Ground` 위(X·Z가 상자 안이고 Y가 Ground 아래 면보다 위). 위치 확인은 0.25초마다 한 번 | spec R4. 매 프레임 생성 없음(비기능) |
| D-S13-7 | Shop 반짝임: `HudView.ShopButton`의 UIStroke 투명도를 TweenService로 반복한다. PulseShop이 false가 되거나 상점이 열리면 멈추고 원래대로 돌린다. GuideController는 HudView의 ShopButton을 Gui 경로(`PlayerGui.Hud.ShopButton` 등 실제 이름)로 찾지 않고, HudController가 넘겨주는 참조로 받는다 | 경로 의존을 만들지 않는다(Sprint 12 평가 #2 교훈) |
| D-S13-8 | 끝 안내: 접속 중에 Done이 false → true로 바뀌는 순간에만 끝 문구를 5초 보인다. 첫 스냅샷부터 Done이면 아무것도 만들지 않는다. 다음 목표 이름은 해금 순서상 첫 미해금 구역(`UiText.ZoneNames`), 없으면 "All set!" | spec R5 |

## 작업 단위와 완료 조건

| # | 작업 | 검증 |
|---|------|------|
| 1 | `GuideModel`(순수) + `GuideModel.spec.luau` | TC1~TC9 |
| 2 | `HudLayout` GUIDE 상자 + `HudLayout.spec` 검사 | TC10 |
| 3 | `GuideView`(client/UI): 상자, 머리말, 문구, × 44px, 감싸기 | Studio |
| 4 | `GuideController`: 스냅샷 구독, 그물 감지, 단계 갱신, 선, 반짝임, 끝 안내, 닫기 | Studio |
| 5 | HudController 연결(ShopButton·상점 열림 참조 전달, 최소 변경) | typecheck, 300줄 |
| 6 | 문서: setup.md "첫 접속 안내 확인" 절(G-1~G-7), 기획 문서, QUALITY_SCORE | 문서 |
| 7 | 격리 평가 → Studio 플레이 테스트(에이전트, 로컬 서버 새 플레이어 + Device Simulator) | 평가 PASS, 절차 기록 |

## 테스트 케이스

spec의 TC1~TC10을 그대로 쓴다. 더해서:

11. 끝 전이: 같은 session에서 4단계 스냅샷 → 업그레이드 1 스냅샷이면 끝 안내 표시 신호(GuideModel이 이전 Done과 비교하는 순수 함수 `finished(prev, next)`) true. 처음부터 끝이면 false.
12. 다음 목표: 구름숲 미해금 → "Next goal: unlock Cloud Forest", 구름숲 해금·오로라 미해금 → "unlock Aurora Plateau"(끝 판정이므로 문구만 확인), 모두 해금 → "All set!".
13. 회귀: 기존 Luau spec, 경계·CI 테스트 전부 통과. Remote 목록 변경 없음.

### Studio 절차 (setup.md에 추가)

| # | 절차 | 기대 |
|---|------|------|
| G-1 | 로컬 서버 1명(Player1, 저장 데이터 없음) | "Step 1/4 Equip your Lantern Net…" |
| G-2 | 그물 들기, 조각 잡기 | 2단계, n/10 증가, 10개에서 3단계 |
| G-3 | 3단계에서 둘러보기, 관측소 들어가기 | 관측소까지 선, 안에서는 사라짐 |
| G-4 | 환전 | 4단계, Shop 반짝임, 모자라면 남은 양 |
| G-5 | 업그레이드 구매 | 끝 안내 5초 후 모두 사라짐 |
| G-6 | 사용자 계정으로 접속 | 안내 없음 |
| G-7 | ×, Device Simulator 휴대폰 가로 | 이번 접속 동안 사라짐, 다른 HUD와 겹치지 않음 |

로컬 서버 Player1에 저장 데이터가 이미 있으면(이전 스프린트에서 쓴 경우) 사용자 계정 데이터에는 손대지 않고, Player2 등 다른 테스트 플레이어로 한다. 모두 데이터가 있으면 그 사실을 기록하고 자동 테스트와 사용자 확인 항목으로 넘긴다.

## 하드 임계값

- 서버 코드, ProfileSchema, Remote 목록 변경 0건
- 품질: selene 에러·경고 0, stylua 통과, typecheck 통과, 경계 테스트·Lune spec 전부 통과, 파일당 300줄 이하, rojo build 성공, gc ERROR 0
- 터치 대상 44 px 이상
- 평가: 격리 Evaluator PASS, major 0

## Out of Scope

- spec Out of Scope 그대로(저장, 서버, 보상, 설명 카드, 번역, 해금·포털·유성우 안내)

## 비기능 요구

- 클라이언트 표시만. 판정·데이터에 영향 없음
- 선·반짝임은 단계가 바뀔 때만 만들고 지운다. 위치 확인은 0.25초 간격
- 화면 문구는 영어
- `layers.json`과 `known-violations.json`은 바꾸지 않는다

## 변경 이력

- 2026-11-29: D-S13-5 변경(사용자 재-sign-off). 사유: 좁은 화면에서 안내 상자를 왼쪽 열 맨 아래에 두면 아래 끝이 300 px로, 기존 규칙(모든 HUD 상자 아래 끝 ≤ 240 px, 휴대폰 썸스틱)을 어긴다. 새 규칙: 왼쪽 열 아래 → Stats 오른쪽(y=16) → Stats 오른쪽(y=60) 순서로, 화면 안·겹침 없음·아래 끝 ≤ 240·폭 ≥ 240인 첫 자리. 모두 안 맞으면(폭 568 미만 세로 화면) 왼쪽 열 아래.
- 2026-11-29: 구현 메모(계약 변경 아님).
  - D-S13-1·TC11: 끝 전이 함수 이름은 `GuideModel.justFinished(previous, current)`, 끝 문구는 `GuideModel.finishText(env, snapshot)`. GuideModel은 HudModel.sanitize를 쓰지 않고 숫자가 아닌 값을 0으로 보는 자체 규칙을 쓴다(순수 모듈이 서로 require하지 않게).
  - D-S13-3·7: HudController에는 `HudController.views()`(Gui, ShopButton, 상점 Panel 참조) 하나만 더했다(292줄). GuideController가 이것을 Start에서 부른다(같은 레이어 require).
  - D-S13-6: 관측소 쪽 끝점은 Camera 아래의 투명 Anchored 파트(이 화면에만 있다). 선 숨김 확인은 0.25초 간격.
  - 첫 스냅샷이 오기 전에는 안내를 보이지 않는다(끝난 플레이어에게 1단계가 잠깐 보이지 않게).
- 2026-11-29: 1차 평가(PASS, major 2 / minor 4) 후 수정 메모.
  - #1 휴대폰 가로에서 안내 상자가 터치 Shop 버튼과 겹침 → `HudLayout.place(width, height)`가 Shop 버튼 두 자리(`HudLayout.shopBoxes`, 마우스·터치)를 겹침 대상에 넣고, 겹치는 후보는 오른쪽 끝을 버튼 앞까지 줄인다(폭 240 이상일 때만 사용). Shop 버튼 크기·위치 상수는 `HudLayout.SHOP` 하나로(HudView가 같은 값을 쓴다). 높이 조합 10개로 spec 검사. 알려진 한계: 폭 568~640의 아주 작은 휴대폰 가로는 맞는 자리가 없어 왼쪽 열(아래 끝 300)로 간다.
  - #2 4단계에서 상점 창을 열면 안내 상자가 상점 ×·Buy를 가림 → 상점 창이 열려 있는 동안 안내 상자(끝 안내 포함)를 숨긴다.
  - #3 테스트 보강: 별가루 1, 섞인 잘못된 값, 소수 문구, 폭 768.
  - #4 StateChanged 연결을 Start로 옮겼다(Loader가 Start를 이름순으로 띄워 RequestSync보다 먼저 연결).
  - #5 재생성 직후 HumanoidRootPart가 늦게 오면 0.25초 확인 때 선을 다시 붙인다.
  - #6 끝 안내는 본문을 위로 올린다.
- 2026-11-29: D-S13-5 두 번째 변경(사용자 재-sign-off, 2차 평가 #1). 사유: Shop 버튼 아래 자리를 후보에 더해 실제 휴대폰 가로 크기는 모두 맞지만, 실제 기기에 없는 일부 가상 크기(폭 568~599에 높이 285 이상, 폭 600~647에 높이 369~375)는 맞는 자리가 없다. 새 기준: "폭 568 이상 가로 화면은 아래 끝 ≤ 240"을 "실제 휴대폰 가로 크기 목록(568×262/284, 640×302/324, 667×317/339, 736×356, 812×317, 844×332, 896×356, 926×370, 상단바를 뺀 높이)에서 아래 끝 ≤ 240, 폭 ≥ 240, Shop 버튼과 겹침 없음"으로 바꾸고 HudLayout.spec에 고정한다. 나머지 가상 크기는 알려진 한계(왼쪽 열 아래).
- 2026-11-29: 2차 평가(PASS, major 2 / minor 3) 후 수정 메모.
  - #1 위 계약 변경. 후보에 "터치 Shop 버튼 바로 아래(4 px)"를 Stats 오른쪽·가방 알림 오른쪽 두 X로 더했다.
  - #2 끝 안내 5초는 화면에 보이는 동안만 센다(상점 창이 열려 숨겨진 동안은 멈춤). 0.25초 확인 루프에서 센다.
  - #3 해금 값 1·"yes"는 해금이 아니다(테스트). #4 shopBoxes nil 높이 테스트를 따로 뒀다. #5 구독 순서 주석을 고쳤다.
- 2026-11-29: 3차 평가(PASS, major 0 / minor 3) 후 수정 메모. #1 대체 자리는 줄이기 전 왼쪽 열(세로 화면 폭 240 이상 유지). #2 줄이기 동작(648×260)과 세로 크기 spec 검사를 더했다. #3 알려진 한계 경계를 285로 고치고 568×284의 여유 0 px를 적었다.