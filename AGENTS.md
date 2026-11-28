# roblox-game — 에이전트 길잡이

> 여러 에이전트가 함께 만들어 Roblox에 출시하는 게임. 이 문서는 지도다. 상세는 docs/에 있다.

## 스택

| 영역 | 기술 |
|------|------|
| 언어 | Luau (`--!strict`) |
| 동기화/빌드 | Rojo 7.7.1 (`default.project.json`) |
| 린트/포맷 | selene 0.32.0, StyLua 2.6.0 |
| 타입 검사 | luau-lsp 1.70.1 (`analyze`) |
| Luau 로직 테스트 | Lune 0.11.1 (`*.spec.luau`) |
| 도구 버전 관리 | Rokit (`rokit.toml`) |
| 하네스 스크립트 | Python 3 표준 라이브러리 (경계 테스트, GC, 테스트 러너) |

## 아키텍처 레이어

의존성은 **아래 방향으로만** 흐른다. 서버와 클라이언트는 서로 require하지 않는다.

```
server/Runtime -> server/Services -> server/Data ─┐
                                                  ├─> shared/Net -> shared/Config -> shared/Types
client/Runtime -> client/Controllers -> client/UI ┘    shared/Util ───────────────-> shared/Types
```

정확한 허용 목록은 `tests/architecture/layers.json`이 원본이고, 설명은 `docs/architecture/LAYERS.md`.

## 핵심 규약

- require는 정적 경로로만 쓴다. 동적 require와 require 별칭은 금지 — `docs/golden-principles/IMPORTS.md`
- 클라이언트는 신뢰하지 않는다. 모든 Remote 입력은 서버에서 검증한다 — `docs/golden-principles/NETWORKING.md`
- Remote는 `src/shared/Net`에만 정의하고, DataStore는 `src/server/Data`에서만 쓴다
- Services/Controllers 모듈은 Init/Start 생명주기를 따른다 — `docs/golden-principles/NAMING.md`
- 실패할 수 있는 Roblox API 호출은 pcall로 감싸고 실패를 숨기지 않는다 — `docs/golden-principles/ERROR_HANDLING.md`

## 명령

```sh
rokit install                                              # 도구 설치 (rojo, selene, stylua, luau-lsp, lune)
rojo serve                                                 # Studio와 실시간 동기화
rojo build -o build/game.rbxl                              # 플레이스 파일 빌드
selene src                                                 # 린트
stylua --check src                                         # 포맷 검사 (고치려면 stylua src)
python3 scripts/luau/typecheck.py                          # Luau 타입 검사 (--!strict)
python3 scripts/luau/run_tests.py                          # Luau 로직 테스트 (*.spec.luau)
python3 -m unittest discover -s tests -t . -p "test_*.py"  # 경계 테스트 + 스캐너 테스트
python3 scripts/arch/check.py                              # 레이어 위반만 빠르게 확인
python3 scripts/gc/run_all.py                              # 엔트로피 점검 (보고 전용)
```

`make lint | typecheck | test | luau-test | build | gc | ci`로도 같은 명령을 실행할 수 있다.

## 문서 지도

```
ARCHITECTURE.md                       최상위 구조 지도
docs/
├── product-specs/                    게임 기획 (무엇을 만드는가)
├── architecture/LAYERS.md            레이어 규칙과 위반 시 해결법
├── golden-principles/                DO/DON'T 표준 패턴
├── SECURITY.md                       서버 권한, Remote 검증, 비밀 관리
├── guides/                           setup, testing
├── exec-plans/                       큰 작업의 실행 계획 (active -> completed)
├── design-docs/                      결정 기록(ADR)과 핵심 원칙
├── PLANS.md                          실행 계획 작성 표준
└── QUALITY_SCORE.md                  레이어별 품질 등급
```

## 어디부터 볼까

| 작업 | 시작 위치 |
|------|-----------|
| 게임 기획 파악 | `docs/product-specs/stardust-collector.md` |
| 구조 파악 | `ARCHITECTURE.md` |
| 레이어 위반 해결 | `docs/architecture/LAYERS.md` |
| 서버 게임 로직 추가 | `src/server/Services` |
| 플레이어 데이터 저장 | `src/server/Data` |
| 서버-클라이언트 통신 추가 | `src/shared/Net` + `docs/golden-principles/NETWORKING.md` |
| 클라이언트 로직 / 화면 추가 | `src/client/Controllers` / `src/client/UI` |
| 환경 구성 | `docs/guides/setup.md` |
| 알려진 빚 | `docs/exec-plans/tech-debt-tracker.md` |

## 세션 시작 시 확인 (동적 컨텍스트)

```sh
git status && git log --oneline -10       # 진행 중인 작업
python3 scripts/arch/check.py             # 레이어 준수 상태
ls docs/exec-plans/active                 # 진행 중인 실행 계획
```

## 제약 (기계 판독용)

- MUST: 모든 `.luau` 파일은 `src/<root>/<Layer>/` 아래에 둔다 (경계 테스트가 강제)
- MUST: 커밋 전 경계 테스트 통과
- MUST NOT: `client` <-> `server` 간 require — `docs/architecture/LAYERS.md`
- MUST NOT: `tests/architecture/known-violations.json`에 항목 추가 (줄어들기만 한다)
- MUST NOT: 사람 승인 없이 `tests/architecture/layers.json` 변경
- MUST NOT: 비밀 값(API 키, 토큰)을 저장소에 커밋
- PREFER: 새 추상화보다 기존 모듈 재사용, 파일당 300줄 이하
- VERIFY: `make ci` (도구가 없으면 위 명령을 각각 실행)
