# Setup

## 필요한 것

- Roblox Studio와 Rojo Studio 플러그인 (플러그인 버전은 `rokit.toml`의 rojo 버전과 맞춘다)
- Rokit — rojo, selene, stylua를 `rokit.toml`의 버전으로 설치한다
- Python 3.10 이상 — 경계 테스트와 GC 스크립트용 (추가 패키지 없음)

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
python3 -m unittest discover -s tests -t . -p "test_*.py"
```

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
