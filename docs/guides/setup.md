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

## 폴더와 Studio 위치

| 폴더 | Studio |
|------|--------|
| `src/shared` | ReplicatedStorage > Shared |
| `src/server` | ServerScriptService > Server |
| `src/client` | StarterPlayer > StarterPlayerScripts > Client |

Studio에서 직접 만든 스크립트는 저장소에 남지 않는다. 코드는 항상 `src/`의 파일로 만든다.
