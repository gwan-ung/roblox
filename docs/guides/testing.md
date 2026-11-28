# Testing

## 지금 있는 검증

| 검증 | 명령 | 잡는 것 |
|------|------|---------|
| 경계 테스트 | `python3 -m unittest discover -s tests -t . -p "test_*.py"` | 레이어 위반, 동적 require, 레이어 밖 파일, DataStore 오용 |
| 린트 | `selene src` | 폐기된 API, 전역 변수, 미사용 변수 |
| 포맷 | `stylua --check src` | 스타일 불일치 |
| 타입 검사 | `python3 scripts/luau/typecheck.py` | `--!strict` 타입 오류 (luau-lsp analyze + Roblox 타입 정의) |
| Luau 로직 테스트 | `python3 scripts/luau/run_tests.py` | 순수 로직 모듈의 동작 오류 |
| 빌드 | `rojo build -o build/game.rbxl` | 프로젝트 구성 오류 |
| GC | `python3 scripts/gc/run_all.py` | 문서-코드 어긋남, 큰 파일 |

## 경계 테스트 구성

- `tests/architecture/test_boundary.py` — 실제 `src/`를 검사한다.
- `tests/architecture/test_scanner.py` — 스캐너가 위반을 실제로 잡는지 임시 파일로 확인한다.
  스캐너(`scripts/arch/luau_imports.py`)를 고치면 여기에 케이스를 추가한다.
- `tests/architecture/layers.json` — 레이어 규칙.
- `tests/architecture/known-violations.json` — 알려진 위반. 줄어들기만 한다.

실패 메시지의 `FIX:` 줄을 따른다. 테스트나 규칙을 약화시켜 통과시키지 않는다.

## 게임 로직 테스트 (Lune)

- 테스트 파일은 대상 모듈 옆에 `<모듈 이름>.spec.luau`로 둔다. 예: `src/shared/Config/GameConfig.spec.luau`.
  레이어 폴더 안에 있어야 경계 테스트를 통과한다.
- spec은 `assert`로 검증하고, 오류 없이 끝나면 통과다. 대상 모듈은 `require("./모듈")` 형태로 불러온다.
- `default.project.json`의 `globIgnorePaths`가 `*.spec.luau`를 빼므로 게임 빌드에는 들어가지 않는다.
- 러너(`scripts/luau/run_tests.py`)는 spec마다 `lune run`을 실행한다. 30초를 넘기면 실패,
  spec이 0개여도 실패다.

**제약:** Lune에는 `game`과 `script`가 없다. 그래서 자동 테스트할 수 있는 모듈은 Roblox API와
`script` 기반 require를 쓰지 않는 순수 모듈뿐이다. 계산과 판정 로직은 순수 모듈로 분리해 테스트하고,
Roblox API가 필요한 동작은 Studio 플레이 테스트로 확인해 입력과 결과를 작업 보고에 적는다.
