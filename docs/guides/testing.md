# Testing

## 지금 있는 검증

| 검증 | 명령 | 잡는 것 |
|------|------|---------|
| 경계 테스트 | `python3 -m unittest discover -s tests -t . -p "test_*.py"` | 레이어 위반, 동적 require, 레이어 밖 파일, DataStore 오용 |
| 린트 | `selene src` | 폐기된 API, 전역 변수, 미사용 변수 |
| 포맷 | `stylua --check src` | 스타일 불일치 |
| 빌드 | `rojo build -o build/game.rbxl` | 프로젝트 구성 오류 |
| GC | `python3 scripts/gc/run_all.py` | 문서-코드 어긋남, 큰 파일 |

## 경계 테스트 구성

- `tests/architecture/test_boundary.py` — 실제 `src/`를 검사한다.
- `tests/architecture/test_scanner.py` — 스캐너가 위반을 실제로 잡는지 임시 파일로 확인한다.
  스캐너(`scripts/arch/luau_imports.py`)를 고치면 여기에 케이스를 추가한다.
- `tests/architecture/layers.json` — 레이어 규칙.
- `tests/architecture/known-violations.json` — 알려진 위반. 줄어들기만 한다.

실패 메시지의 `FIX:` 줄을 따른다. 테스트나 규칙을 약화시켜 통과시키지 않는다.

## 게임 로직 테스트

Luau 단위 테스트 러너는 아직 없다 (`docs/exec-plans/tech-debt-tracker.md`).
그때까지 게임 동작은 Studio 플레이 테스트로 확인하고, 확인한 입력과 결과를 작업 보고에 적는다.
