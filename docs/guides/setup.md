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
| S6 | 로컬 서버(Test > Start, 플레이어 1명)에서 별가루를 바꾸고 플레이어 창을 닫은 뒤 몇 초 안에 Test > Add Player로 다시 접속, 60초 넘게 기다린다 | 다시 접속한 플레이어의 `get`이 바꾼 값이다. 출력 창에 `autosave failed`가 없다 |

## 폴더와 Studio 위치

| 폴더 | Studio |
|------|--------|
| `src/shared` | ReplicatedStorage > Shared |
| `src/server` | ServerScriptService > Server |
| `src/client` | StarterPlayer > StarterPlayerScripts > Client |

Studio에서 직접 만든 스크립트는 저장소에 남지 않는다. 코드는 항상 `src/`의 파일로 만든다.
