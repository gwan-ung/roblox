# Sprint Contract — Sprint 0: 도구 체인과 검증 인프라 — 2026-11-28

> 상태: **sign-off됨 — 2026-11-28 (사용자)**
> 근거: [spec.md](../spec.md) D16 "선행 작업 — Sprint 0". 이 계약은 의존성(`rokit.toml`)과 CI(`.github/workflows/ci.yml`)를 바꾼다. sign-off하면 그 변경도 승인한 것으로 본다([harness-standard.md §11](../../harness-standard.md)).

## 목표 (1문장)

에이전트와 CI가 로컬 명령 하나(`make ci`)로 린트, 포맷, Luau 타입 검사, Luau 로직 테스트, 경계 테스트, 빌드를 모두 실행하고, 그 결과만으로 통과·실패를 판정할 수 있다.

## In Scope

- `rokit install`로 rojo, selene, stylua를 설치하고, 현재 `src`에서 세 도구가 통과하는지 확인한다(빚 6). 통과하지 않으면 설정 오류를 고친다.
- **luau-lsp 1.70.1**을 `rokit.toml`에 추가한다. `rojo sourcemap`과 Roblox 타입 정의 파일로 `src` 전체를 `analyze`하는 명령을 만든다. 타입 정의 파일은 특정 커밋이나 태그로 고정한다(빚 3).
- **Lune 0.11.1**을 `rokit.toml`에 추가해 Luau 로직 테스트 러너로 쓴다(빚 2).
  - 테스트 파일 규칙: 테스트 대상 모듈 옆에 `*.spec.luau`로 둔다. 그래야 "모든 `.luau`는 `src/<root>/<Layer>/` 아래" 규칙과 경계 테스트를 그대로 지킬 수 있다.
  - `default.project.json`의 `globIgnorePaths`에 `**/*.spec.luau`를 추가해, 테스트 파일이 게임 빌드에 들어가지 않게 한다.
  - 테스트를 찾아 실행하는 스크립트는 Python 표준 라이브러리로 만든다(기존 하네스 스크립트 관례). 파일마다 `lune run`을 실행하고, 종료 코드로 통과·실패를 집계한다.
  - 테스트 대상 모듈 제약: Lune에는 `game`과 `script`가 없다. 그래서 테스트할 수 있는 모듈은 Roblox API와 `script` 기반 require를 쓰지 않는 순수 모듈로 한정한다. 이 제약을 [testing.md](../../../docs/guides/testing.md)에 적는다.
- 파이프라인을 증명하는 예시 spec 1개를 추가한다. 기존 순수 모듈 `shared/Config/GameConfig`를 대상으로 한다.
- `Makefile`에 `typecheck`, `luau-test` 대상을 추가하고 `ci`에 포함한다. `ci.yml`에도 같은 명령으로 job을 추가한다(액션은 기존처럼 커밋 SHA로 고정).
- 문서를 갱신한다.
  - [testing.md](../../../docs/guides/testing.md), [setup.md](../../../docs/guides/setup.md), AGENTS.md 명령 표
  - [QUALITY_SCORE.md](../../../docs/QUALITY_SCORE.md)
  - [tech-debt-tracker.md](../../../docs/exec-plans/tech-debt-tracker.md): 2·3·6번 해결 행 삭제. 6번은 로컬 검증만 끝나므로 "첫 CI 실행 확인"으로 줄여서 남긴다.
- 빚 1(기획 문서 없음) 해결: sign-off된 spec의 제품 내용을 `docs/product-specs/stardust-collector.md`로 옮기고, AGENTS.md 문서 지도에 추가한 뒤 tracker 1번을 삭제한다.

## Out of Scope

- 게임 기능 코드(Sprint 1 이후)
- GitHub 원격 생성과 push, 실제 CI 실행. 외부에 보이는 작업이라 별도 승인이 필요하다.
- 문자열 require(`require("./X")`)를 프로젝트 규약으로 도입할지 결정 → Sprint 1 계약에서 정한다. 순수 모듈끼리 require가 필요해질 때 다룬다.
- Roblox 안에서 도는 테스트(TestEZ, Jest-Lua, Open Cloud Luau 실행)
- Wally, 배포 파이프라인

## 완료 조건

- [ ] 깨끗한 체크아웃에서 `rokit install`이 성공하고, rojo, selene, stylua, luau-lsp, lune 다섯 도구의 버전이 `rokit.toml`과 일치한다.
- [ ] `make ci`가 lint → typecheck → test(경계) → luau-test → build를 실행하고, 모두 통과하면 종료 코드 0을 돌려준다.
- [ ] `GameConfig.spec.luau`가 실행되어 통과로 집계된다.
- [ ] 일부러 실패하게 만든 spec은 러너가 실패로 보고하고, 파일 이름과 Lune 오류 메시지를 보여주며, 종료 코드가 0이 아니다.
- [ ] 일부러 넣은 `--!strict` 타입 오류는 typecheck가 잡고 0이 아닌 종료 코드를 돌려준다.
- [ ] `rojo build` 결과물에 `*.spec.luau`가 들어 있지 않다.
- [ ] `ci.yml`의 job 명령이 Makefile 대상과 같고, 새 액션은 커밋 SHA로 고정되어 있다.
- [ ] 문서 갱신이 끝났고, `python3 scripts/gc/run_all.py`가 문서-코드 어긋남을 보고하지 않는다.
- [ ] `layers.json`과 `known-violations.json`은 바뀌지 않았다.

## 테스트 케이스

| # | 입력 / 상황 | 기대 결과 |
|---|-------------|-----------|
| C1 | 현재 저장소에서 `make ci` | 모든 단계 통과, 종료 코드 0 |
| C2 | spec 파일 0개인 상태로 러너 실행 | "테스트 0개"를 출력하고 실패로 처리한다(조용한 통과 방지) |
| C3 | `assert(false, "boom")`인 임시 spec | 실패 1건, 파일 경로와 `boom` 출력, 종료 코드 ≠ 0 |
| C4 | 문법 오류가 있는 임시 spec | 실패로 집계되고 다른 spec은 계속 실행된다 |
| C5 | `game:GetService`를 쓰는 모듈을 require하는 임시 spec | 실패로 보고되고, 출력이나 문서에서 "순수 모듈만 테스트 가능" 제약을 확인할 수 있다 |
| C6 | `local x: number = "a"`를 넣은 임시 모듈 | typecheck 실패, 파일과 행이 출력된다 |
| C7 | `rojo build` 후 결과물 검사 | `.spec` 이름의 ModuleScript가 0개 |
| C8 | 임시 spec을 레이어 밖 경로(예: `src/shared/Foo.spec.luau`)에 둠 | 경계 테스트가 unlayered-file로 잡는다 |
| C9 | 임시 파일을 모두 제거한 뒤 `make ci` | C1과 같다(검증 흔적이 남지 않음) |

## 하드 임계값

- `make ci` 전체가 로컬에서 3분 안에 끝난다(도구 설치 시간 제외).
- 러너는 spec 하나가 30초를 넘으면 시간 초과 실패로 처리한다.
- selene 에러 0, `stylua --check` 통과, 경계 테스트 통과, 새 파일은 300줄 이하.
- 새 Python 코드는 표준 라이브러리만 쓴다.

## 비기능 요구

- 도구와 타입 정의 파일은 버전과 커밋으로 고정해 재현할 수 있게 한다.
- Windows(Git Bash)와 Ubuntu CI 양쪽에서 같은 명령이 동작한다. `python3`가 없는 Windows에서는 `python`으로 대체할 수 있음을 setup.md에 적는다.
- 비밀 값이 필요하지 않다.

## 이후 스프린트 로드맵 (참고용, 각각 별도 계약과 sign-off)

| Sprint | 범위 (spec In Scope 번호) |
|--------|---------------------------|
| 1 | Config 밸런스 값과 가격·판정 순수 로직 + Lune 테스트, 문자열 require 결정 (2, 3, 6의 계산부) |
| 2 | `server/Data` Store: 로드·저장·세션 락·자동 저장·BindToClose (8) |
| 3 | Net Remote 정의 + 빈도 제한 + 수집·환전·구매·해금 Service (3~7, 11) |
| 4 | 회색 상자 맵 생성 + 조각 스폰 (1, 2) |
| 5 | 클라이언트 동기화 + HUD·상점·해금 UI + 피드백 (9, 10) |

## 변경 이력

- 2026-11-28: 초안 작성
- 2026-11-28: 사용자 sign-off (rokit.toml·CI 변경 승인 포함)
