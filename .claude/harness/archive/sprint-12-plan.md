# Sprint Contract — Sprint 12 리더보드와 수익화 기본 — 2026-11-29

> 상태: **sign-off됨 — 2026-11-29 (사용자)**
> 근거: [spec.md](spec.md)(2026-11-29 sign-off, 결정 R1~R8). 이전 스프린트: [archive/sprint-11-plan.md](archive/sprint-11-plan.md)

## 목표 (1문장)

누적 별가루가 플레이어 목록과 전체 순위 게시판에 보이고, 큰 가방·별빛 그물 게임패스를 상점에서 사면 서버가 확인해 바로 적용한다.

## 이번 계약에서 정하는 것 (Planner 권고, sign-off 때 함께 확인)

| # | 결정 | 이유 |
|---|------|------|
| D-S12-1 | 누적 증가는 순수 규칙 하나(`Earnings.credit(data, nextStardust)`: 별가루가 늘어난 만큼만 `TotalStardust`에 더한다)로 한다. `PlayerActions.merge`(환전·보너스 별)와 `BonusRules.enter`(첫 발견)가 이것을 쓴다 | 별가루가 늘어나는 모든 경로가 이 두 곳을 지난다. 쓰기(감소)는 자동으로 무시된다 |
| D-S12-2 | 되살리기는 순수 규칙(`Earnings.restore(balance, economy, data)`: 지금 별가루 + 레벨별 업그레이드 가격 합 + 해금 구역 가격 합)으로, `ProfileSchema.validate`가 `TotalStardust`가 없는 기록을 읽을 때 부른다. 있으면 검증만 한다(0 이상 유한 정수) | spec R2. 로드 때 한 번 채우고 다음 저장부터 그 값이 남는다 |
| D-S12-3 | 패스 설정은 `shared/Config/Passes`(`BigBag = { Id = 0, BagBonus = 20 }`, `StarNet = { Id = 0 }`). 소유 확인·기억은 새 서버 서비스 `PassService`(접속 때 `UserOwnsGamePassAsync`, `PromptGamePassPurchaseFinished`에서 다시 확인, 실패하면 없음으로 보고 30초 뒤 한 번 더) | spec R6·R7 |
| D-S12-4 | 큰 가방은 휘두르기 판정 context에 `BagBonus`(서버가 PassService로 정함)로 넘겨 용량 = 업그레이드 용량 + BagBonus. 화면용 스냅샷(StateChanged)에도 `BagBonus`와 `Passes`(소유 목록)·`TotalStardust`를 더해 HudModel이 같은 용량을 보인다 | 판정과 표시가 같은 값을 쓴다. 새 Remote 없이 기존 스냅샷을 넓힌다 |
| D-S12-5 | 별빛 그물: PassService가 그 플레이어 캐릭터의 랜턴 그물 Tool에 속성 `StarNet = true`를 단다. 모든 클라이언트의 그물·잡기 효과가 이 속성을 보면 무지갯빛 색을 돌린다 | 모두에게 보이고, 능력과 무관하다 |
| D-S12-6 | leaderstats와 전체 순위는 새 서버 서비스 `LeaderboardService`: leaderstats("Stardust Earned") 갱신은 ProfileService 변경 알림에서, OrderedDataStore(`StardustEarned_v1`)는 2분마다 바뀐 플레이어만 `SetAsync`와 퇴장 때 한 번, 게시판은 2분마다 `GetSortedAsync(false, 50)` 후 `GetNameFromUserIdAsync` 대신 Players의 DisplayName 캐시(없으면 `UserService:GetUserInfosByUserIdsAsync`, 실패하면 "Player"). DataStore 접근은 레이어 규칙상 `server/Data`의 새 Store 모듈(`LeaderboardStore`)로만 한다 | DataStore는 server/Data에서만(AGENTS.md) |
| D-S12-7 | 게시판 모양은 MapPlan에 시작 지점 옆 판 하나(관측소·길·조각 영역과 겹치지 않는 해변 가장자리)를 더하고, 순위 행 정리는 순수 규칙(`Earnings.rankRows`)으로 한다. SurfaceGui는 서버가 만들어 모두에게 보인다 | 배치 검사를 기존 MapPlan·DecorPlan spec과 같은 방식으로 |
| D-S12-8 | 상점 UI: ShopView에 Passes 구역. 가격·이름은 `MarketplaceService:GetProductInfo(id, GamePass)`(클라이언트, 실패하면 가격 숨김). Buy는 `PromptGamePassPurchase`. Owned는 스냅샷의 Passes로. "Bigger bag?"은 HudModel이 가득 참 + 큰 가방 없음 + Id ≠ 0일 때 보인다 | spec R4. 클라이언트는 표시만 |

## In Scope와 완료 조건 (작업 단위)

| # | 작업 | 검증 |
|---|------|------|
| 1 | `shared/Config/Passes`, `Earnings`(credit·restore·rankRows, 순수) + spec | TC1·TC2·TC5·TC6 |
| 2 | ProfileSchema `TotalStardust`(검증·되살리기), PlayerActions merge·BonusRules enter에서 credit | TC1·TC3, 기존 spec |
| 3 | 가방 용량 BagBonus: PlayerActions context, 스냅샷, HudModel | TC4 |
| 4 | PassService(소유 확인·기억·재확인·StarNet 속성) | Studio |
| 5 | LeaderboardStore(server/Data) + LeaderboardService(leaderstats·쓰기·읽기·게시판) | Studio, 경계 테스트 |
| 6 | MapPlan 게시판 판 + spec 배치 검사 | MapPlan spec |
| 7 | 클라이언트: ShopView Passes, "Bigger bag?" 안내, 그물·잡기 효과 무지갯빛 | Studio, HudModel spec |
| 8 | 문서: setup.md(패스 만들기·번호, 테스트 구매, 순위), 기획 문서, SECURITY.md, QUALITY_SCORE | 문서 |
| 9 | 격리 평가 → Studio 플레이 테스트(에이전트) | 평가 PASS, 절차 기록 |

## 테스트 케이스

1. Earnings.credit: 별가루 100→220 → 누적 +120. 220→100(쓰기) → 누적 그대로. NaN·음수 다음 값은 무시.
2. Earnings.restore: spec TC2 그대로(Economy 가격 공식으로 계산한 기대값과 비교). 빈 업그레이드·해금 → 지금 별가루.
3. ProfileSchema: `TotalStardust` 없음 → restore 값, 있음 → 그대로, 음수·NaN·inf·소수·문자열 → 거부. 기존 Schema·Meteor·Bonus spec 통과.
4. 가방 용량: 휘두르기 판정에서 BagBonus 20이면 가득 기준이 +20. HudModel BagText·BagFull이 같은 용량. BagBonus가 잘못된 값이면 0.
5. rankRows: 정렬된 입력 → 1..50 순위, 이름 없음 → "Player", 51개 이상 → 50개, 값이 숫자가 아니면 건너뜀.
6. Passes 설정: Id 0 → 상점 항목 없음·효과 없음 판정(순수 함수 `Passes.enabled`).
7. 회귀: 기존 Luau spec과 경계·CI 테스트 전부 통과. 새 Remote 없음(test_remote_handlers 통과).

### Studio 절차 (setup.md에 추가)

| # | 절차 | 기대 |
|---|------|------|
| L-1 | 접속 | 플레이어 목록에 Stardust Earned(기존 계정은 되살린 값) |
| L-2 | 조각 환전, 업그레이드 구매 | 누적이 환전만큼 늘고 구매로는 줄지 않는다 |
| L-3 | 로컬 서버 2명, 2분 대기 | 시작 지점 옆 게시판에 두 명이 순위대로 |
| L-4 | 패스 번호 0 | 상점에 Passes 항목이 없다 |
| L-5 | 패스 번호를 넣고(테스트용) Studio 테스트 구매 | 바로 Owned, 큰 가방은 Bag 상한 +20, 별빛 그물은 무지갯빛(다른 플레이어 화면에서도) |
| L-6 | 가방 가득(큰 가방 없음) | "Bigger bag?" 안내 |
| L-7 | 회귀: 수집·환전·해금·보너스 포털·이동 검사 | 이전과 같다 |

## 하드 임계값

- DataStore: 순위 쓰기 플레이어당 2분에 1번 이하 + 퇴장 1번, 읽기 서버당 2분에 1번
- 새 클라이언트→서버 Remote 없음, 저장 데이터 변경은 `TotalStardust` 하나
- 품질: selene 에러 0, stylua 통과, typecheck 통과, 경계 테스트·Lune spec 전부 통과, 파일당 300줄 이하, rojo build 성공, gc ERROR 0
- 평가: 격리 Evaluator PASS, major 0

## Out of Scope

- 배율·별가루 판매·Developer Product, 주간·친구 순위, 패스 가격 결정·등록, 추가 꾸미기

## 비기능 요구

- 서버 권한: 누적·패스 소유·용량은 서버가 정한다. 실패하면 주지 않는다.
- MarketplaceService·OrderedDataStore·UserService 호출은 pcall, 실패는 경고.
- 강제 구매 팝업 없음. 화면 문구는 영어.
- `layers.json`과 `known-violations.json`은 바꾸지 않는다.

## 변경 이력

- 2026-11-29: 작성. 같은 날 사용자 sign-off.
- 2026-11-29: 구현 메모(계약 변경 아님, 같은 목적의 다른 방법).
  - D-S12-1: 순수 모듈은 서로 require하지 않고, PlayerActions env를 넓히면 기존 spec의 env를 모두 바꿔야 해서, "늘어난 만큼만 더한다" 규칙을 `PlayerActions.merge`와 `BonusRules.enter`에 직접 두었다(누적이 없는 옛 데이터는 지금 별가루를 바탕으로). `Earnings`에는 restore·rankRows·enabled·bagBonus만 있다.
  - D-S12-2: `ProfileSchema.validate(names, raw, restore?)`가 누적이 없으면 restore로 채운다(ProfileService가 Earnings.restore를 넘김, 없으면 지금 별가루). 누적은 0 이상 정수만 검사한다("지금 별가루 이상" 검사는 표시용 값 때문에 로드 실패·킥이 날 수 있어 넣지 않았다).
  - D-S12-4: 패스 소유는 스냅샷 대신 서버가 단 **플레이어 속성**(`Passes.Attribute`)으로 클라이언트에 간다. 모두에게 복제되므로 별빛 그물 표시에도 쓰고, SyncService↔PassService 순환 require가 생기지 않는다. 판정용 BagBonus는 ActionService가 `PassService.bagBonus`로 휘두르기 context에 넣는다. 화면은 같은 `Earnings.bagBonus`로 계산한다(HudModel.build의 extras).
  - D-S12-5: 별빛 그물은 각 클라이언트의 `StarNetController`가 소유자의 등불 색을 무지갯빛으로 돌린다. 잡기 반짝임은 근처(14 studs)에 소유자가 있으면 무지갯빛(`StarNetStyle.burstColor`).
  - D-S12-7: 게시판 위치는 `WorldLayout.Leaderboard`(0, 4.5, 50), 14×9. DecorPlan이 해변 장식에서 게시판 주변(3 studs)을 비운다(장식 배치가 일부 바뀐다).
- 2026-11-29: 1차 평가(PASS, major 2 / minor 8) 후 수정 메모.
  - #1 게시판이 50행 한 단이면 글씨가 너무 작아, 판을 24×14로 키우고 25명씩 두 단으로 놓았다(행 높이 약 0.49 stud, 이전의 3배). 50명은 그대로.
  - #2 상점 패널이 화면 높이보다 크면 UIScale로 줄인다(`HudLayout.panelScale`, 최소 0.5, spec 추가).
  - #3 가방 알림을 TextScaled로 상자 안에 맞춘다. #4 상점 Bag Capacity 줄도 큰 가방 칸을 더해 보인다.
  - #5 음수 BagBonus가 용량을 줄이지 않는 테스트와 보너스 별 누적 테스트를 더했다. #9 게시판 둘레 3 studs에 장식이 없는지 검사한다.
  - #6 누적 규칙이 merge·BonusRules.enter 두 곳에 있다는 점은 알려진 한계다. 별가루를 얻는 새 경로를 만들면 TotalStardust도 같이 올려야 한다(이 메모와 Earnings 주석에 적었다).
  - #7 D-S12-3 보충: 구매 완료 이벤트에서 purchased=true면 다시 확인하지 않고 바로 준다. 이 이벤트는 Roblox가 서버에서 보내고, 구매 직후 UserOwnsGamePassAsync는 캐시 때문에 false일 수 있기 때문이다.
  - #8 setup.md에 Studio 테스트 구매는 저장되지 않음, 실서버 재접속 확인, TotalStardust 재계산을 적었다. spec 문구를 "시작 지점 뒤"로 맞췄다.
  - #10 잡기 반짝임은 근처 14 studs에 별빛 그물 소유자가 있으면 무지갯빛이라, 소유자 옆 다른 사람의 잡기도 무지갯빛일 수 있다(꾸미기, 의도한 단순화).
- 2026-11-29: 2차 평가 후 수정 메모.
  - #A 1차 #2의 UIScale은 휴대폰에서 버튼을 44px 아래로 줄였다. 배율을 버리고, 패널 높이를 화면 높이로 자르고(`HudLayout.panelHeight`, 최소 140) 제목 아래 줄을 스크롤한다(`ShopView.enableScroll`). 버튼 크기는 그대로다.
  - #B 가방 알림 상자를 높이 32로 늘리고 두 줄로 감싼다(글자 11~14px).
  - #C 게시판 글자는 휴대폰에서 약 12 studs 안에서 읽힌다. 알려진 한계로 둔다(setup.md 참고 메모).
  - #D 잘못된 BagBonus 설정(음수·소수·NaN·문자열)이 0이 되는 테스트를 더했다.