# Setup

## 필요한 것

- Roblox Studio와 Rojo Studio 플러그인 (플러그인 버전은 `rokit.toml`의 rojo 버전과 맞춘다)
- Rokit — rojo, selene, stylua, luau-lsp, lune을 `rokit.toml`의 버전으로 설치한다
- Python 3.10 이상 — 경계 테스트, GC, 타입 검사·테스트 러너 스크립트용 (추가 패키지 없음)
- Windows: `python3`가 없거나 Microsoft Store로 연결되면 문서의 `python3`를 `python`으로 바꿔 실행한다.
  `make`가 없으면 `Makefile`의 각 명령을 차례로 실행한다.

## 처음 한 번

```sh
rokit install
```

## 개발 흐름

1. `rojo serve` 실행
2. Studio에서 Rojo 플러그인의 Connect를 누른다
3. `src/` 아래 파일을 고치면 Studio에 바로 반영된다
4. 커밋 전에 검사한다

```sh
selene src
stylua --check src
python3 scripts/luau/typecheck.py
python3 -m unittest discover -s tests -t . -p "test_*.py"
python3 scripts/luau/run_tests.py
```

타입 검사는 처음 실행할 때 Roblox 타입 정의 파일을 받아 `build/types`에 캐시한다 (네트워크 필요).

## 빌드

```sh
rojo build -o build/game.rbxl
```

`build/`는 커밋하지 않는다.

## DataStore 확인 (Studio)

플레이어 데이터 저장(`ProfileService`)은 Studio에서만 실제로 확인할 수 있다. 결정 로직은 가짜 DataStore spec이 자동으로 검증한다.

준비: 플레이스를 게시하고 Game Settings > Security에서 **Enable Studio Access to API Services**를 켠다.
명령창은 플레이 중 Server 보기로 바꾼 뒤 쓴다.

명령창에서 `require`로 ProfileService를 부르면 게임 스크립트와 다른 모듈 사본을 받을 수 있다. 그래서 Studio에서만
`ServerStorage.ProfileDebug`(BindableFunction)를 만들어 실제 상태에 접근하게 했다. 게시된 게임에는 만들어지지 않는다.

```lua
local debug = game.ServerStorage.ProfileDebug
local player = game.Players:GetPlayers()[1]
print(debug:Invoke("get", player).Stardust)
print(debug:Invoke("setStardust", player, 123))
```

| # | 절차 | 기대 |
|---|------|------|
| S1 | 처음 플레이 시작 | 출력 창에 오류 없음. `get`이 기본값(별가루 0)을 돌려준다 |
| S2 | 위 명령으로 별가루를 123으로 바꾼 뒤 정지, 다시 플레이 | `get`의 별가루가 123 |
| S3 | 플레이 중 정지(서버 종료) | 출력 창에 `[ProfileService] shutdown save complete`가 30초 안에 나온다 |
| S4 | API 접근을 끄고 플레이 | "We couldn't load your save data. Please rejoin in a moment."로 킥된다. 다시 켜고 접속하면 S2의 값이 그대로다 |
| S5 | 플레이 시작 직후(로드 중) 바로 정지 | 오류 없음. 다시 플레이하면 S2의 값이 그대로다(기본값으로 덮어써지지 않음) |
| S6 | 로컬 서버(Test > Start, 플레이어 1명)에서 Server 보기로 `print(game.Players:GetPlayers()[1].UserId)`를 적어 둔다. 별가루를 바꾸고 플레이어 창을 닫은 뒤 몇 초 안에 Test > Add Player로 다시 접속하고, UserId가 같은지 다시 출력해 확인한 다음 60초 넘게 기다린다 | UserId가 같고, 다시 접속한 플레이어의 `get`이 바꾼 값이다. 출력 창에 `autosave failed`가 없다. UserId가 다르면 이 절차로는 같은 키를 시험할 수 없다 |

## Remote 확인 (Studio)

수집·환전·구매·해금 Remote(`ActionService`)를 확인한다. 판정 로직은 `PlayerActions.spec.luau`가 자동으로 검증한다.
전제는 DataStore 확인과 같다. 서버 쪽 명령은 명령창 Server 보기, `FireServer`는 Client 보기에서 실행한다.
Studio에서만 `ServerStorage.ShardDebug`로 플레이어 근처(반경 3 studs)에 조각을 넣을 수 있다. 장부는 평소 상한까지 차 있으므로,
디버그는 같은 구역의 스폰 조각을 그만큼 비우고 넣는다(한 번에 최대 30개 — 구역 상한 60의 절반, 비울 스폰 조각이 모자라면 그만큼 적게 넣고 경고한다).
넣은 조각은 월드 파트로도 보인다.

```lua
-- Server 보기
local player = game.Players:GetPlayers()[1]
print(game.ServerStorage.ShardDebug:Invoke("spawnNear", player, 5))
print(game.ServerStorage.ProfileDebug:Invoke("get", player))
-- Client 보기
local remotes = game.ReplicatedStorage:WaitForChild("Remotes")
remotes.Swing:FireServer()
```

| # | 절차 | 기대 |
|---|------|------|
| R1 | 조각 5개를 넣고 `Swing:FireServer()` | `get`의 `Bag.Beach`가 2 |
| R2 | 클라이언트에서 `for i = 1, 50 do remotes.Swing:FireServer() end` | 출력 창에 `rate limit exceeded`가 1번. 가방은 쿨다운(1초)에 맞춰서만 늘어난다 |
| R3 | 관측소 밖에서 `Convert:FireServer()` → Server 보기에서 `player.Character:PivotTo(CFrame.new(0, 4, -150))`로 관측소 안에 옮긴 뒤 다시 | 처음엔 변화 없음, 두 번째에 별가루 증가, 가방 비움 |
| R4 | `BuyUpgrade:FireServer("Radius")`, `("Foo")`, `({})` | 첫 번째만 반영(별가루가 충분하면). 나머지는 `rejected` 경고만, 서버 오류 없음 |
| R5 | 별가루 300 이상에서 `UnlockZone:FireServer("CloudForest")` 두 번 | 처음에 해금, 두 번째는 변화 없음 |
| R6 | 정지 후 다시 플레이 | R1~R5 결과가 그대로 저장되어 있다 |
| R7 | Server 보기에서 `player.Character.Humanoid.Health = 0` 직후(다시 생성되기 전) Client 보기에서 `Swing:FireServer()`, `Convert:FireServer()` | 가방과 별가루에 변화가 없다. 서버 출력 창에 오류가 없다 |

## 맵과 조각 확인 (Studio)

서버가 시작하면 `MapService`가 `Workspace.World`(회색 상자 맵)를 만들고, `ShardService`가 `Workspace.Shards`에 조각을 띄운다.

**전제: 빈 플레이스를 쓴다.** Studio 기본 템플릿의 `Baseplate`, `World` 밖의 `SpawnLocation`, 채워진 Terrain은
장벽을 옆으로 돌아가는 길을 만들거나 시작 위치를 둘로 만든다. `MapService`는 이런 것을 찾으면 출력 창에 경고만 남기고 아무것도 지우지 않는다.
플레이스 파일과 게시할 플레이스에서 직접 지운다(`rojo build`로 만든 플레이스에는 없다). 플레이 시작 때 `[MapService]` 경고가 없어야 한다.
맵 동선(바닥, 길, 장벽, 관측소)은 `MapPlan.spec.luau`가, 조각 스폰은 `ShardSpawner.spec.luau`가 자동으로 검사한다.
캐릭터 이동은 직접 걷거나 Server 보기 명령창에서 `player.Character:PivotTo(CFrame.new(x, y, z))`로 옮긴다.

| # | 절차 | 기대 |
|---|------|------|
| M1 | 플레이 시작 | 해변 바닥(시작 위치 0, 1, 66) 위에서 시작한다. 하늘이 밤이고 출력 창에 오류가 없다. `Workspace.World`에 구조물이 있다 |
| M2 | 해변 둘러보기 | 빛나는 청백색 조각 60개가 넓게 떠 있다. 남쪽(-Z) 다리 쪽에 관측소(0, 0, -150)가 있다 |
| M3 | 조각 옆에서 Client 보기 `remotes.Swing:FireServer()` | 가까운 조각 2개가 바로 사라지고 가방이 +2가 된다. 약 3~3.6초 뒤 해변 어딘가에 2개가 다시 생긴다 |
| M4 | 해변 남쪽 끝 다리를 따라 이동(미해금) | 다리 중간(Z -205)의 반투명 보라색 장벽에 막힌다. 점프하거나 옆으로 돌아도 지나가지 못한다 |
| M5 | 별가루 300 이상에서 `UnlockZone:FireServer("CloudForest")` 뒤 다시 이동 | 장벽을 지나 계단을 올라 구름숲(높이 40)에 도착한다. 보라색 조각 60개가 보인다 |
| M6 | 구름숲에서 `player.Character.Humanoid.Health = 0`, 다시 생성된 뒤 장벽으로 이동 | 해금 상태가 유지되어 통과한다 |
| M7 | 정지 후 다시 플레이 | 해금이 저장되어 있어 장벽을 바로 통과한다. `Workspace.World`는 한 벌만 있다 |

## UI 확인 (Studio)

명령창 없이 게임을 끝까지 할 수 있는지 확인한다. 화면에 보이는 값의 계산은 `HudModel.spec.luau`가 자동으로 검증한다.
전제는 위 절들과 같다(빈 플레이스, 게시, API 접근 허용).

| # | 절차 | 기대 |
|---|------|------|
| U1 | 처음 플레이 | 백팩 1번에 랜턴 그물. 왼쪽 위 HUD에 "0 / Stardust", "Bag 0/20" |
| U2 | 그물을 들고 조각 옆에서 클릭 | 클릭할 때마다 그물 끝 등불이 잠깐 밝아진다. 조각 2개가 사라지고 "+2"가 떠오르며 가방 2/20 |
| U3 | 가방이 가득 찰 때까지 수집 | "Bag full — return to the Observatory"가 보이고 가방 숫자가 더 늘지 않는다 |
| U4 | 관측소로 가서 프롬프트(E 키 또는 탭) | 가방 0/20, 별가루 증가, "+N Stardust". 관측소 밖에서는 프롬프트가 보이지 않는다 |
| U5 | 오른쪽 아래 Shop → Net Radius의 Buy | 별가루가 줄고 Lv 1/10, 다음 효과와 가격이 바뀐다. 돈이 모자란 줄은 버튼 색이 흐리고, 눌러도 "Not enough Stardust" |
| U6 | 그물 클릭 연타(초당 10회 이상) | 쿨다운에 맞춰서만 수집. 서버 출력 창의 빈도 초과 경고는 없거나 1회뿐(클라이언트도 간격을 둔다) |
| U7 | 별가루 300 이상에서 장벽 프롬프트(0.5초 누르기) | "New zone unlocked!", 프롬프트가 사라지고 장벽을 지나간다 |
| U8 | 정지 후 다시 플레이 (Workspace.StreamingEnabled를 켠 상태와 끈 상태 모두) | HUD가 저장된 값으로 시작한다. 장벽 가까이 가도 해금 프롬프트가 나오지 않는다 |
| U9 | Studio 기기 에뮬레이션(휴대폰)으로 U1~U5 | 탭으로 수집, 프롬프트 탭, 상점 버튼이 손가락으로 누를 수 있는 크기(44 px 이상). Shop 버튼은 오른쪽 아래 점프 버튼 위에 있어 둘 다 눌린다. 알림 글자가 밝은 배경에서도 읽힌다 |

## 유성우 확인 (Studio)

유성우 일정·유성 조각·환전은 `MeteorSchedule.spec.luau`, `Meteor.spec.luau`, `ShowerModel.spec.luau`가 자동으로 검증한다.
전제는 위 절들과 같다. Studio에서만 `ServerStorage.ShowerDebug`(BindableFunction)로 일정을 건너뛸 수 있다.
조각이 생기고 사라지는 것은 다음 조각 틱(0.5초 안)에 반영된다.

```lua
-- Server 보기
print(game.ServerStorage.ShowerDebug:Invoke("state"))            -- { Phase, Remaining }
print(game.ServerStorage.ShowerDebug:Invoke("skipTo", "warning")) -- "idle" | "warning" | "shower"
print(game.ServerStorage.ShardDebug:Invoke("count"))             -- 전체 조각 수, 해변 유성 조각 수
```

| # | 절차 | 기대 |
|---|------|------|
| P1 | 플레이 시작 뒤 타이머 보기 | 위쪽 가운데에 "Next meteor shower 2:5x"가 보이고 1초마다 줄어든다 |
| P2 | `skipTo("warning")` | "Meteor shower in 30s — empty your bag!" 알림, 타이머가 0:30부터 센다 |
| P3 | `skipTo("shower")` | "Meteor shower!" 알림. 해변과 구름숲에 금색 조각이 각각 20개 떨어지며 나타나고, 타이머는 금색 "Meteor shower! 1:00"이다 |
| P4 | 유성 조각을 휘둘러 잡고 관측소에서 환전 | 가방이 칸 수만큼 늘고, 해변 유성 1개당 별가루 5를 받는다 |
| P5 | 유성우 종료(타이머 0 또는 `skipTo("idle")`) | "The meteor shower has ended" 알림, 금색 조각이 모두 사라진다. 가방에 든 유성 조각은 남는다 |
| P6 | 유성우 도중 로컬 서버(Test > Start)에서 Add Player | 새 플레이어의 타이머가 기존 플레이어와 1초 이내로 같고, 금색 조각이 보인다 |

## 3구역과 별 조각 확인 (Studio)

해금 순서·진행 단계·맵 동선·별 꼭짓점은 `ZoneOrder.spec.luau`, `MapPlan.spec.luau`, `StarShape.spec.luau`가 자동으로 검증한다.
전제는 위 절들과 같다. 새 플레이어로 시작하려면 로컬 서버(Test > Start, 서버 및 클라이언트)를 쓴다(UserId가 음수라 저장 데이터가 따로다).
캐릭터 이동은 Server 보기에서 `player.Character.Humanoid:MoveTo(Vector3.new(x, y, z))` 또는 `PivotTo`를 쓴다.

| # | 절차 | 기대 |
|---|------|------|
| Q1 | 새 플레이어로 장벽 1 쪽(Z −205)으로 이동 | 장벽 1 앞에서 막힌다 |
| Q2 | 구름숲 해금(별가루 300 이상) 뒤 장벽 2(Z −485) 쪽으로 이동 | 장벽 1은 지나가고 장벽 2 앞에서 막힌다. 장벽 2 프롬프트에 "Aurora Plateau — 2,500 Stardust"가 보인다 |
| Q3 | 오로라 고원 해금 뒤 계단으로 이동, 죽고 다시 생긴 뒤 다시 이동 | 장벽 2를 지나 높이 80 고원에 도착한다. 다시 생긴 뒤에도 통과한다 |
| Q4 | 해변·구름숲·오로라 고원 조각 보기 | 별 모양이 회전하며 떠다니고 반짝이가 보인다. 구역 색 배합(흰·하늘 / 연보라·진보라 / 연초록·청록)이 맞다 |
| Q5 | `ShowerDebug skipTo("shower")` | 유성 별이 금색·주황으로 떨어지며 꼬리를 남긴다 |
| Q6 | 별을 휘둘러 잡기, 고원 조각 환전 | 잡힌 자리에 반짝임이 난다. 고원 조각 1개당 12를 받는다 |
| Q7 | 휴대폰 에뮬레이션, 유성우 중(조각 120개). 해변 플레이어가 오로라 고원 해금 요청 | 끊김 없이 움직인다. "Unlock the previous zone first" 알림이 뜨고 별가루가 그대로다 |

## 숨은 보너스 구역 확인 (Studio)

사용 규칙·보상·별 배치는 `Bonus.spec.luau`, 섬과 포털 위치는 `MapPlan.bonus.spec.luau`, 화면 문구는 `BonusModel.spec.luau`가 자동으로 검증한다.
포털 위치: 해변 (100, 1.5, 90), 구름숲 (−80, 41.5, −450), 오로라 고원 (80, 81.5, −730) (Sprint 16). 섬은 (0, 200, 300) 하늘에 있다.

| # | 절차 | 기대 |
|---|------|------|
| B-1 | 해변 포털 근처(30 studs 밖 → 안)로 이동. StreamingEnabled를 켜고 구름숲·오로라 고원 포털도 같은 절차 | 밖에서는 반짝이가 없고 안에서 반짝인다. 6 studs 안에서 "Enter / Secret Portal" 프롬프트가 뜬다 |
| B-2 | 처음 들어가기 | "Secret found! +100 Stardust", 섬 도착, "Bonus Island 0:45" 타이머, 무지개빛 별 30개 |
| B-3 | 보너스 별 잡기 | 가방은 그대로이고 별가루가 개당 +3 오른다 |
| B-4 | 로컬 서버 2명, 한 명만 섬에 들어감 | 다른 플레이어는 그 별을 보지 못한다 |
| B-5 | 45초 대기 또는 귀환 포털("Leave") | "Bonus over! +N Stardust", 해변 포털 앞으로 돌아온다 |
| B-6 | 곧바로 다시 들어가기 | "The portal is recharging (m:ss)", 이동하지 않는다 |
| B-7 | 구름숲을 해금하지 않은 플레이어를 구름숲 포털 앞으로 옮겨 프롬프트 사용 | "You can't reach this portal yet", 이동하지 않는다 |
| B-8 | 재접속 | 발견 기록과 쿨다운이 남아 있다(B-6과 같은 알림) |

**게시할 때 주의 (Sprint 9 평가 #5):** 저장 형식에 필드(`Bonus`)가 늘어난 버전을 게시하면, 아직 남은 구버전 서버가 그 필드를 모르는 채
저장해 지울 수 있다(첫 발견 보상을 다시 받는 경로). 게시 직후 Creator Hub의 "Migrate to Latest Update"(또는 서버 종료)로
구버전 서버를 모두 내린다.

## 아트 맵 확인 (Studio)

장식 배치 규칙·개수·결정성은 `DecorPlan.spec.luau`, 구역 판정과 분위기 전환은 `Ambience.spec.luau`, 분위기 값과 소리 설정은 `ArtConfig.spec.luau`가 자동으로 검증한다.
장식은 `Workspace.World.Decor` 아래 Model이고 모두 통과된다. 하늘·빛은 클라이언트가 자기 화면에서만 바꾼다(`Lighting.ArtColor`, 그리고 `Lighting.ArtAtmosphere` 또는 플레이스에 이미 있는 Atmosphere).

전후 비교 카메라 표 (Sprint 16에서 맵이 넓어져 좌표를 새 자리로 옮겼다. `.claude/harness/archive/sprint-10-shots/`는 넓히기 전 화면):

| 곳 | 캐릭터 위치 | 카메라 위치 → 바라보는 점 |
|----|-------------|---------------------------|
| 시작 지점 | (0, 4, 66) | (0, 22, 111) → (0, 4, −4) |
| 해변 | (30, 4, 0) | (58, 25, 52) → (0, 2, −10) |
| 구름숲 | (0, 44, −380) | (42, 66, −325) → (0, 42, −390) |
| 오로라 고원 | (0, 84, −660) | (42, 106, −605) → (0, 82, −670) |
| 보너스 섬 | (0, 203, 270) | (0, 216, 245) → (0, 201, 295) |

| # | 절차 | 기대 |
|---|------|------|
| A-1 | 카메라 표 5곳 화면 | 바닥 재질·장식·하늘색이 곳마다 다르다. 조각이 장식에 가려지지 않는다 |
| A-2 | 해변 → 구름숲 → 오로라 → 보너스 섬 이동 | 하늘·빛이 약 2초에 걸쳐 바뀐다. 길 위에서는 깜빡이지 않는다 |
| A-3 | 큰 장식(야자수·바위)으로 걸어 들어가기 | 통과한다 |
| A-4 | 유성우(예고 → 시작 → 끝) | 예고 효과음, 하늘 빛줄기와 금빛, 끝나면 원래 하늘 |
| A-5 | 조각 잡기, 포털 입장 | 효과음. 출력에 소리 로드 오류 없음 |
| A-6 | 로컬 서버 2명, 서로 다른 구역 | 각자 자기 구역 하늘 |
| A-7 | 휴대폰 에뮬레이션 FPS: Decor 폴더 있을 때 / 없을 때(클라이언트에서 Parent 잠시 해제) | 10% 넘게 떨어지지 않는다 |
| A-8 | 회귀: 수집·환전·해금 장벽·보너스 포털 | 이전과 같다 |

Lighting에 Atmosphere가 이미 있으면 AmbienceController는 새로 만들지 않고 그 Atmosphere의 값을 게임 중 자기 화면에서만 구역 값으로 바꾼다(플레이스 파일에는 저장되지 않는다). Sky는 코드가 건드리지 않는다.

## 이동 검사 확인 (Studio)

판정 규칙(속도·잠긴 구역·기록 요약)은 `MoveRules.spec.luau`, 좁은 화면 배치는 `HudLayout.spec.luau`가 자동으로 검증한다.
기준 값은 `Balance.Movement`(0.5초 간격, 걷기 속도 16 × 1.5 + 여유 6 studs, 위로 10 studs + 걷기 속도 × 경과 초, 아래로 제한 없음).
위반은 마지막 정상 위치로 되돌리고, 서버 출력에 `[MovementService] userId=… violations=…` 요약을 플레이어마다 10초에 한 번 남긴다.

| # | 절차 | 기대 |
|---|------|------|
| M-1 | 해변·계단·다리를 평범하게 걷고 점프, 섬 가장자리에서 떨어지기 | 되돌려지지 않는다. 서버 출력에 위반 없음 |
| M-2 | 보너스 포털 들어가기·귀환 포털, 리셋(리스폰) | 되돌려지지 않는다 |
| M-3 | 클라이언트 명령으로 50 studs 순간이동 | 0.5초 안에 원래 자리로 돌아온다. 서버 출력에 Speed 요약 |
| M-4 | 클라이언트에서 WalkSpeed 40으로 걷기 | 되돌려진다. 요약은 10초에 한 번 |
| M-5 | 구름숲을 해금하지 않은 플레이어(로컬 서버 새 플레이어)를 장벽 너머로 옮기기 | 장벽 앞으로 되돌려진다. Locked 요약. 해금한 플레이어는 지나간다 |
| M-6 | Studio 네트워크 지연(복제 지연 300ms) 켜고 1분 동안 평범하게 이동 | 되돌림 0번 |
| M-7 | 창 폭을 줄이거나 휴대폰 에뮬레이션(320·414px)에서 유성우 타이머와 알림 | Stats 패널과 겹치지 않는다 |
| M-8 | 회귀: 수집·환전·해금·유성우·보너스 포털·아트 맵 | 이전과 같다 |

## Roblox 게시 (GitHub Actions)

게시는 `.github/workflows/publish.yml`로 한다. 푸시마다 게시하지 않고, 사람이 실행했을 때만 CI와 같은 검사를 통과한 빌드를 올린다.

1. Creator Hub → Open Cloud API Keys에서 키를 만든다. 권한은 해당 경험의 **Place Publishing: Write**만 준다. 허용 IP 설정은 키 생성 화면의 안내를 따른다(GitHub Actions의 실행 IP는 고정되지 않으므로, 제한 없이 쓰려면 `0.0.0.0/0`처럼 전체 허용이 필요할 수 있다). 게시는 main 브랜치에서 실행할 때만 된다.
2. GitHub 저장소 → Settings → Secrets and variables → Actions에 세 값을 넣는다(저장소 파일에는 절대 넣지 않는다):
   - `ROBLOX_API_KEY`: 1번 키
   - `ROBLOX_UNIVERSE_ID`: 경험(유니버스) ID
   - `ROBLOX_PLACE_ID`: 게시할 플레이스 ID
3. Actions → Publish → Run workflow에서 브랜치를 **main**으로 둔다. 다른 브랜치를 고르면 검사만 돌고 publish 작업은 건너뛰어(회색 skipped) 아무것도 게시되지 않는다. 값이 빠져 있으면 첫 단계가 빠진 이름을 알리고 실패한다. 성공하면 응답의 `versionNumber`가 로그에 남는다.
4. 게시 직후 Creator Hub에서 "Migrate to Latest Update"(또는 서버 종료)로 구버전 서버를 내린다. 구버전 서버가 새 저장 필드를 지울 수 있다(Sprint 9 주의).

## 순위와 게임패스 확인 (Studio)

누적 계산·되살리기·순위 행·가방 칸은 `Earnings.spec.luau`, 화면 가방 상한·안내는 `HudModel.pass.spec.luau`, 게시판 위치는 `MapPlan.board.spec.luau`가 자동으로 검증한다.

**게임패스 만들기:** Creator Hub → 경험 → Monetization → Passes에서 "Big Bag"과 "Star Net"을 만들고 가격을 정한다. 각 패스 번호를 `src/shared/Config/Passes.luau`의 `BigBag.Id`, `StarNet.Id`에 넣는다(0이면 상점에 보이지 않는다). 번호는 비밀이 아니다.

| # | 절차 | 기대 |
|---|------|------|
| L-1 | 접속 | 플레이어 목록에 Stardust Earned(기존 계정은 지금 별가루 + 업그레이드·해금에 쓴 별가루) |
| L-2 | 조각 환전, 업그레이드 구매 | 누적이 환전만큼 늘고 구매로는 줄지 않는다 |
| L-3 | 로컬 서버 2명, 2분 대기 | 시작 지점 뒤 게시판에 두 명이 순위대로 |
| L-4 | 패스 번호 0 | 상점에 Passes 항목이 없다 |
| L-5 | 패스 번호를 넣고 Studio 테스트 구매(Studio에서는 실제 결제 없이 흉내) | 바로 Owned. 큰 가방은 Bag 상한 +20, 별빛 그물은 등불이 무지갯빛(다른 플레이어 화면에서도). 휴대폰 가로 화면에서도 상점 Close·Buy가 화면 안(패널이 화면 높이로 잘리고 줄을 끌어 스크롤한다, 버튼 크기는 그대로) |
| L-6 | 가방 가득(큰 가방 없음, 번호 있음) | "Bag full … · Bigger bag? See the Shop" |
| L-7 | 회귀: 수집·환전·해금·보너스 포털·이동 검사 | 이전과 같다 |

Studio 테스트 구매는 저장되지 않아 재접속하면 사라진다. "재접속해도 유지"는 게시한 뒤 실제 서버에서 확인한다(산 계정으로 다시 들어가 Owned와 효과 확인). 구버전 서버는 `TotalStardust`를 지울 수 있지만 다음 로드 때 업그레이드·해금 기록으로 다시 계산된다(게시 뒤 구버전 서버 내리기는 위 "Roblox 게시" 4단계).

알려진 한계: 순위 게시판(24×14 studs, 두 단 25명씩)의 글자는 휴대폰 화면에서 게시판 앞 약 12 studs 안에서 읽힌다. 멀리서는 제목과 상위 순위만 보인다.

## 첫 접속 안내 확인 (Studio)

새 플레이어에게만 보이는 4단계 안내(Sprint 13). 단계는 저장 데이터에서 계산하므로, 업그레이드나 구역 해금이 있는 계정(개발자 계정 포함)에는 보이지 않는다. 새 플레이어는 Studio 테스트 탭의 로컬 서버(플레이어 1명)로 확인한다. 로컬 서버의 Player1은 개발자 계정과 다른 저장 키를 쓴다. 개발자 계정 데이터를 지우거나 되돌리지 않는다.

| # | 절차 | 기대 |
|---|------|------|
| G-1 | 로컬 서버 1명(저장 데이터 없음) | 왼쪽 위에 "Step 1/4 · Equip your Lantern Net (press 1 or tap it)" |
| G-2 | 그물 들기, 조각 잡기 | "Step 2/4 · Catch stardust shards: n/10", 10개가 되면 3단계 |
| G-3 | 3단계에서 둘러보기, 관측소 들어가기 | 캐릭터에서 관측소까지 빛나는 선(내 화면에만), 관측소 안에서는 사라짐 |
| G-4 | 환전 | 4단계, Shop 버튼 반짝임(상점을 열면 멈춤), 별가루가 10보다 적으면 "Earn N more Stardust…" |
| G-5 | 업그레이드 구매 | "All set! Next goal: unlock Cloud Forest" 5초 뒤 안내·선·반짝임 모두 사라짐 |
| G-6 | 개발자 계정으로 접속(업그레이드 있음) | 안내 없음 |
| G-7 | × 누르기, Device Simulator 휴대폰 가로 | 이번 접속 동안 사라짐(다시 들어오면 그 단계에서 다시 보임). 안내 상자가 Stats·타이머·알림과 겹치지 않음 |

로컬 서버 Player1에 이미 데이터가 있으면(업그레이드를 산 적이 있으면) 플레이어 수를 2로 해서 Player2로 확인한다.

안내 상자 자리는 화면 크기로 정한다(HudLayout). 실제 휴대폰 가로 크기(iPhone SE 1세대부터 Pro Max, 720p 안드로이드)는 썸스틱 위(아래 끝 240 이하)에서 Shop 버튼과 겹치지 않는다. 알려진 한계: 실제 기기에 없는 일부 크기(폭 568~599에 높이 285 이상, 폭 600~647에 높이 369~375)에서는 왼쪽 열 아래로 내려간다. iPhone SE 1세대(568×284)는 여유가 0 px라 상단바 높이가 더 작으면 왼쪽 열로 내려간다. 상점 창을 여는 동안에는 안내 상자가 숨고, 끝 안내 5초는 상점 창을 닫은 뒤부터 센다.

## 정리 스프린트 확인 (Studio)

Sprint 14는 동작을 바꾸지 않는 정리다(타이머 코드를 TimerController로 옮김, 종료 때 순위 쓰기, 좁은 화면 상점 폭).

| # | 절차 | 기대 |
|---|------|------|
| T-1 | 플레이 시작, 유성우 타이머 보기 | "Next meteor shower m:ss"가 줄어든다, 유성우 시작·끝 알림 |
| T-2 | 보너스 포털 들어가기·끝까지 있기 | 섬 타이머, 시작(첫 발견 보상)·끝 알림이 이전과 같다. 쿨다운 중 포털 알림 |
| T-3 | 플레이 멈추기 | 출력에 "[LeaderboardService] close: wrote N, failed M, pending K"(바뀐 값이 없으면 wrote 0) |
| T-4 | Device Simulator 세로(폭 320~375)에서 상점 열기 | 패널이 화면 안, 줄 글자는 한 줄로 12 px까지 줄고 그래도 길면 끝이 "…"(겹침 없음), Buy·Close가 눌린다. 가로·데스크톱은 이전과 같다(18·14 px, "…" 없음) |

## 소리와 음악

배경 음악 4곡(해변, 구름숲, 오로라 고원, 보너스 섬)과 효과음 7개의 번호는 `src/shared/Config/Audio.luau` 한곳에 있다(Sprint 15). 처음에는 모두 0이라 음악과 ♪ 버튼이 없고, 효과음은 잡기·유성우 예고·포털만 내장 소리로 난다.

### 곡·소리 고르고 번호 넣기

1. Studio에서 도구 상자(Toolbox) → 오디오(Audio)를 연다. Creator Store의 **Roblox 라이선스 음악**(제작자가 Roblox인 음악)이나 **누구나 쓸 수 있게 공개된 효과음**만 고른다. 다른 사람이 올린 비공개 오디오는 내 체험에서 재생되지 않는다.
2. 미리 듣고 고른 오디오의 에셋 번호(URL `.../audio/<번호>`의 숫자)를 복사한다.
3. `Audio.luau`의 `Music.Beach` 등 해당 칸에 번호를 넣는다. 한 곡만 넣어도 된다(빈 곡은 해변 곡으로, 해변도 비면 음악 없음).
4. 효과음 `Convert`(환전), `Upgrade`(업그레이드), `Unlock`(해금), `BagFull`(가방 가득)과, 바꾸고 싶으면 `Catch`·`ShowerWarning`·`PortalEnter`에 번호를 넣는다.
5. 아래 확인 절차를 하고 커밋한다. 번호가 잘못되면 출력에 `[Audio] failed to load …` 경고가 한 번 나오고 그 소리는 나지 않는다(게임은 계속).

### 확인 절차

| # | 절차 | 기대 |
|---|------|------|
| S-1 | 번호 모두 0으로 플레이 | 음악 없음, ♪ 없음, 기존 효과음(잡기·예고·포털) 그대로, 경고 없음 |
| S-2 | 공개 오디오 번호를 넣고 해변 → 구름숲 이동(번호 칸은 양의 정수만 받아 내장 rbxasset 소리는 넣을 수 없다) | 해변 곡 → 2초에 걸쳐 구름숲 곡 |
| S-3 | 보너스 포털 들어가기·돌아오기 | 섬 곡 → 구역 곡 |
| S-4 | ♪(Shop 버튼 왼쪽) 두 번 누르기 | 음악이 서서히 꺼짐(효과음은 그대로) → 다시 켜짐 |
| S-5 | 환전, 업그레이드, 해금, 가방 가득 | 각 효과음 한 번(가득인 채 휘두르기에는 없음) |
| S-6 | 잘못된 번호(예: 1) | `[Audio] failed to load …` 경고 한 번, 소리 없이 계속 |

## 넓어진 맵 확인 (Studio)

Sprint 16에서 구역 바닥·조각 영역을 가로·세로 2배로 넓혔다(좌표는 `src/shared/Config/WorldLayout.luau` 한곳). 맵 파트는 MapPlan + DecorPlan 합계 942개 이하(`MapPlan.bigger.spec`).

| # | 절차 | 기대 |
|---|------|------|
| B-1 | 시작 지점에서 해변 끝까지 걷기 | 약 15~20초, 이동 검사 위반 없음 |
| B-2 | 시작 → 관측소 → 다리 → 구름숲 → 오로라 고원 걷기(해금된 계정) | 길이 이어지고 위반 없음, 분위기·음악 전환 |
| B-3 | 관측소에서 환전, 첫 접속 안내 3단계 선 | 새 관측소 자리(해변 다리 쪽)에서 환전, 선이 관측소를 가리킴 |
| B-4 | 게시판·숨은 포털·장벽 보기, 포털로 섬 갔다 오기 | 새 자리에 있고 동작 |
| B-5 | 조각 분포 둘러보기, 휴대폰 시뮬레이터(유성우 때 조각 240개 포함) | 조각이 모두 별 모양(네온 공 없음), 넓게 퍼져 있다. Studio 보기 → 성능 통계(Ctrl+Shift+F5)의 FPS가 유성우 중에도 30 이상 |

## 폴더와 Studio 위치

| 폴더 | Studio |
|------|--------|
| `src/shared` | ReplicatedStorage > Shared |
| `src/server` | ServerScriptService > Server |
| `src/client` | StarterPlayer > StarterPlayerScripts > Client |

Studio에서 직접 만든 스크립트는 저장소에 남지 않는다. 코드는 항상 `src/`의 파일로 만든다.
