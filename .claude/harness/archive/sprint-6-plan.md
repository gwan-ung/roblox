# Sprint Contract — Sprint 6: 안정화 (남은 기술 부채 정리) — 2026-11-28

> 상태: **sign-off됨 — 2026-11-28 (위임: 사용자가 "물어보지 말고 최적으로 진행"하라고 했다)**
> 근거: [tech-debt-tracker.md](../../../docs/exec-plans/tech-debt-tracker.md)의 9, 11, 12, 14, 15번. 각 항목의 원본 결함은 같은 폴더의 sprint-N-eval.md에 있다. 이전 스프린트: [sprint-5-plan.md](sprint-5-plan.md)

## 목표 (1문장)

MVP 기능은 그대로 두고, 평가에서 남은 minor 결함(테스트 공백, 진단 로그, 예외 격리, 저장 장애 시 데이터 보존, 기기별 UI 배치, 문구·상수 중복)을 고친다. tracker 9·11·12·14·15번을 닫는다.

## 이번 계약에서 정하는 것 (위임 결정, 아침 검토 목록에 올린다)

- **D-S6-1. 해제 실패 세션은 버리지 않는다(11번 N2).** 퇴장 해제가 저장소 오류로 끝나면 ProfileKeeper가 그 세션을 "보류" 목록에 둔다. 락은 아직 이 서버 것이다.
  - 자동 저장 때마다 보류 세션의 해제를 다시 시도한다.
  - 같은 키로 같은 서버에 다시 들어오면, 저장소에서 읽지 않고 보류 세션의 최신 데이터를 그대로 이어받는다.
  - 서버 종료 때도 해제한다.
- **D-S6-2. 대기 시간은 실제 시각으로 잰다(11번 N1).** ProfileKeeper의 키 대기와 종료 대기는 대기 횟수가 아니라 `deps.now()` 경과로 판단한다.
- **D-S6-3. 서버와 클라이언트가 함께 쓰는 이름과 값은 `shared/Config`에 둔다(15번 #7).** 대상은 Tool 이름, World·Shards 폴더 이름, 등불 크기와 밝기다. 공용 문구는 Sprint 5의 정정 그대로 `UiText`에 둔다. `UiText`에는 장벽 프롬프트 문구를 만드는 함수도 둔다.
- **D-S6-4. Shop 버튼 위치는 마지막 입력 종류로 정한다(15번 #1, #2).** 마지막 입력이 터치면 점프 버튼 위(바닥에서 240 px 이상), 아니면 오른쪽 아래 모서리에 둔다. 입력 종류가 바뀔 때마다 다시 정한다.
- **D-S6-5. 반복되는 거부 로그는 줄인다(12번 #7).** `rejected` 경고는 플레이어 × Remote마다 5초에 한 번만 남긴다. 클라이언트 문자열은 `%q`로 이스케이프한다.
- 범위 밖: 13번(3구역 이상의 장벽 충돌 그룹)은 3·4구역 설계와 함께 정해야 해서 남긴다. 5번(배포)과 7번(Wally)도 남긴다.

## In Scope와 완료 조건 (항목별)

| # | 출처 | 할 일 | 완료 조건 (관찰 가능한 동작) |
|---|------|-------|-----------------------------|
| 1 | 9 | 러너 HINT를 `game`·`script` 관련 키(GetService, Parent, FindFirstChild, WaitForChild, Players, Workspace)에서만 띄운다. typecheck 네트워크 실패에 `FIX:` 줄을 넣는다 | 일반 nil 인덱스 오류에는 HINT가 없다. 네트워크가 끊긴 상태에서 FIX 줄이 나온다 |
| 2 | 11 N1 | D-S6-2 | 가짜 시계에서 sleep이 요청한 시간보다 길게 걸려도 종료가 timeout 시각에 끝나고, KeyBusy가 30초 시각에 나온다 |
| 3 | 11 N2 | D-S6-1 | 아래 K1~K4 |
| 4 | 11 N3 | 쓰기 경로 테스트 보강 | 해당 경로: transform 미호출 성공, 저장 오류 상세, 표가 아닌 레코드(lost), 검증 실패 뒤 Writing 해제, 종료 중 로드 성공 뒤 해제, KeyBusy 30초 경계, 종료 시간 초과 pending 보고 |
| 5 | 11 N4 | 종료 중 취소된 로드는 조용히 끝낸다 | `load failed` 경고나 킥이 없다 |
| 6 | 11 N5 | setup.md S6에 UserId 확인 단계를 넣는다 | 문서 |
| 7 | 11 N6 | ProfileKeeper `track`이 예외를 만나도 busy와 inFlight를 되돌린다 | 예외를 던지는 가짜 api로 확인: 키가 다시 열린다 |
| 8 | 12 #1~#5 | spec 보강: Ok 휘두르기의 SwingAccepted, 장부 수거 뒤 구역 개수와 order, 관측소 Y축, 환전 합산, 새 owner의 NaN 시각 | 각 assert가 해당 뮤테이션을 잡는다 |
| 9 | 12 #6 | `ShardLedger.list`의 조각 Position도 동결한다 | 바꾸려 하면 오류가 나고 장부는 그대로다 |
| 10 | 12 #7 | D-S6-5 | 1초에 10번 거부돼도 경고는 1줄이다. 개행이 든 인자는 `\n`으로 보인다 |
| 11 | 12 #8 | Remote 처리 시작 때 `player.Parent == nil`이면 바로 끝낸다 | 퇴장한 플레이어의 빈도 제한 상태가 다시 생기지 않는다 |
| 12 | 12 #9 | 문서: NAMING.md에 순수 모듈 예외(`server/Services`의 `<Name>.luau` 순수 모듈)를 적고, setup.md R3에 이동 방법, R7에 사망 상태 절차를 넣는다 | 문서 |
| 13 | 14 | Terrain 검사 실패를 경고한다. ShardDebug count가 NaN이면 기본값을 쓴다. W5 장벽은 길보다 양쪽 2 studs 이상 넓어야 한다. 조각 파트의 Parent가 바뀌었으면 옛 파트를 지우고 다시 만든다 | 각 항목 테스트 또는 코드 검토 |
| 14 | 15 #1, #2 | D-S6-4 | 터치 마지막 입력이면 Shop 아래 면이 바닥에서 240 px 이상이다. 입력 종류가 바뀌면 다시 배치된다 |
| 15 | 15 #3, #4 | 문구 정리 | 서버 기본 문구와 클라이언트 문구가 같은 `UiText` 함수에서 나온다. "Stardust"와 "×"가 한곳에 있다. 해금할 수 있을 때 ObjectText에 "unlock"이 없다(대소문자 무시) |
| 16 | 15 #5 | HudModel spec 보강: NotLoaded 문구, 해금 가능 힌트, inf 별가루 | 해당 뮤테이션을 잡는다 |
| 17 | 15 #6 | 화면이 쓰지 않는 모델 필드를 지운다(Unlock.Text 등). 원값 필드는 spec 검증용임을 주석으로 밝힌다 | grep: 남은 필드는 화면이 쓰거나 주석에 이유가 있다 |
| 18 | 15 #7 | D-S6-3 | "LanternNet", "World", "Shards", 등불 크기와 밝기 리터럴이 shared/Config 한곳에만 있다 |
| 19 | — | tracker 9·11·12·14·15번 삭제, QUALITY_SCORE와 문서 갱신 | 문서 |

## 테스트 케이스 — 해제 보류 (K)

| # | 입력 | 기대 |
|---|------|------|
| K1 | 별가루 10으로 set, 퇴장 해제가 저장소 오류로 3번 실패 | 세션이 보류된다. 레코드 락은 아직 내 것이다 |
| K2 | K1 뒤 자동 저장, 이번엔 저장소 정상 | 보류 세션이 해제된다(데이터 10, 락 제거). 보류 목록이 빈다 |
| K3 | K1 뒤 같은 서버로 재접속(자동 저장 전) | 저장소를 읽지 않고 보류 세션(별가루 10)을 이어받는다. 이후 저장과 해제가 정상이다 |
| K4 | K1 뒤 서버 종료 | 보류 세션도 해제를 시도하고 결과가 pending 수에 반영된다 |

## 하드 임계값

- 기존 임계값은 모두 그대로다(Sprint 1~5).
- 새 파일과 수정한 파일은 300줄 이하, `--!strict`, selene 에러 0, stylua 통과.
- 모든 자동 검증이 통과하고 push 뒤 GitHub CI도 통과한다. `layers.json`과 `known-violations.json`은 바꾸지 않는다.

## 비기능 요구

- 게임 규칙, 밸런스, 화면 구성은 바꾸지 않는다. 바뀌는 것은 위 표에 있는 것뿐이다.
- 서버 권한 규칙(Sprint 3)과 원자성(판정→저장→수거)을 깨지 않는다.

## 변경 이력

- 2026-11-28: 작성과 위임 sign-off (사용자가 잠든 동안 진행하라고 지시함. 아침 검토 목록에 D-S6-1~5를 올린다)
- 2026-11-28: 구현 메모(계약 변경 아님).
  - 새 모듈: `shared/Config/InstanceNames.luau`(Tool·폴더 이름, 등불 값), `src/server/Data/ProfileKeeper.held.spec.luau`
  - `UiText`에 `unlockObject(zoneName, costText)`를 두어 서버 기본 문구와 클라이언트 PromptText가 같은 형식을 쓴다.
  - HudModel의 "Stardust"는 `HudModel.STARDUST` 상수다. notice가 env 없이 불리기 때문이다. 이 값이 `UiText.Stardust`와 같은지 spec이 확인한다.
  - `Unlock.Text`는 지웠다. 원값 필드(Stardust, BagCount, BagCapacity, Affordable, HintText)는 spec 검증용임을 타입 주석에 적었다.
  - Shop 배치 결정은 HudController가 `UserInputService`로 하고, HudView는 `placeShop(view, touch)`만 제공한다. View에 상태를 두지 않는다.
- 2026-11-28: 1차 평가(PASS, major 3 / minor 6) 후 수정 메모(계약 변경 아님. 계약의 "실패를 숨기지 않는다"에 맞춘 보정).
  - #1 종료 중 보류 세션은 진행 중이던 자동 저장 재시도가 끝난 뒤에도 마지막으로 한 번 더 시도한다(K4c).
  - #2 해제에 실패한 보류 세션은 shutdown의 pending에 센다(K4b 기대값 0→1). 자동 저장의 보류 재시도 결과도 onResult로 알린다(K5).
  - #3 로그 인자 요약을 `shared/Util/LogText.luau`로 옮기고 제어 문자·따옴표·역슬래시를 이스케이프한다(LogText.spec).
  - #4 "Stardust" 단어와 숫자 포맷의 원본은 `UiText` 하나다(`UiText.formatNumber`, `unlockObject(zoneName, cost: number)`). `HudModel.STARDUST`, `HudModel.formatNumber`, `Text.Ready`를 지웠고 `HudModel.notice`는 env를 받는다. 서버 기본 프롬프트도 쉼표 포맷이다(HudModel.text.spec).
  - #5 `ShopRow.Cost` 원값 필드의 이유를 타입 주석에 적었다. #6 Shop 위치는 포인터·키·게임패드 입력 종류에만 반응한다.
  - #7 자동 저장 한 번의 보류 재시도는 5개까지. #8 마지막 쓰기에서 270초가 지난 보류는 이어받지 않는다(K7). #9 락을 잃은 보류는 이어받지 않는다(K6).
- 2026-11-28: 2차 평가(PASS, major 1 / minor 5) 후 수정 메모(계약 변경 아님. D-S6-1 "버리지 않는다"를 지키는 보정).
  - N1 HELD_ADOPT_SECONDS가 지난 보류는 버리지 않는다. open이 먼저 `api.save`로 락이 아직 내 것인지 확인한다. 성공하면 이어받고, LockLost면 저장소를 읽고, 저장소 오류면 보류를 그대로 둔 채 실패를 돌려준다(ProfileKeeper.adopt.spec A1~A3).
  - N3 K6가 "락 상실 보류는 목록에서 빠진다"를 따로 확인하고, A4가 Active가 아닌 보류를 이어받지 않는지 확인한다. N5 자동 저장이 건너뛴 보류 재시도는 onResult로 알리지 않는다(A5).
  - N4 LogText는 UTF-8 문자 단위로 자른다. C1, U+2028/2029, 방향 제어 문자를 `\u{..}`로 이스케이프한다. 올바르지 않은 UTF-8은 바이트로 자르고 "(N bytes)"로 표시한다. 잘못된 maxLength에는 기본값을 쓴다.
  - N2 text.spec의 미사용 변수를 지웠다. N6 text.spec이 PromptText가 `env.Text.unlockObject`에서 나왔는지 표식으로 확인한다.
