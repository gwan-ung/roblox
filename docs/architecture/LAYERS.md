# Layers

레이어 = `src/<root>/<Layer>/` 폴더. 규칙의 원본은 `tests/architecture/layers.json`이고 이 문서는 그 설명이다.
둘이 어긋나면 GC가 보고한다.

## 계층

| 레이어 | 역할 | require 가능 |
|--------|------|--------------|
| `shared/Types` | 타입 정의 | (없음) |
| `shared/Config` | 상수, 밸런스 수치 | `shared/Types` |
| `shared/Util` | 순수 함수, 로더 | `shared/Types` |
| `shared/Net` | Remote 정의와 페이로드 타입 | `shared/Types`, `shared/Config` |
| `server/Data` | DataStore 접근, 저장 스키마 | shared 전체 |
| `server/Services` | 서버 게임 로직, Remote 처리 | `server/Data`, shared 전체 |
| `server/Runtime` | 서버 진입점 (`*.server.luau`) | `server/Services`, shared 전체 |
| `client/UI` | 화면 구성 요소 (상태·통신 없음) | `shared/Types`, `shared/Config`, `shared/Util` |
| `client/Controllers` | 클라이언트 로직, 입력, Remote 호출 | `client/UI`, shared 전체 |
| `client/Runtime` | 클라이언트 진입점 (`*.client.luau`) | `client/Controllers`, shared 전체 |

같은 레이어 안의 모듈끼리는 자유롭게 require할 수 있다.

## 절대 규칙

1. `client`와 `server`는 서로 require하지 않는다. 서버 코드는 클라이언트에 존재하지 않고, 그 반대도 같다.
2. `shared`는 `client`/`server`를 require하지 않는다.
3. 모든 소스 파일은 레이어 폴더 안에 있다.
4. require는 정적으로 해석 가능해야 한다 (`docs/golden-principles/IMPORTS.md`).
   동적 require는 `tests/architecture/layers.json`의 `dynamic_require_allowlist`에 있는 파일만 쓴다.
5. `DataStoreService`는 `server/Data`에서만 쓴다.

## 위반 메시지 읽는 법

```
VIOLATION: {file}:{line} imports {target} — {layer} cannot import {target_layer}. See docs/architecture/LAYERS.md
  FIX: {해결 방법}
```

## 해결 가이드

| 상황 | 해결 |
|------|------|
| client가 server 코드를 쓰고 싶다 (또는 반대) | `shared/Net`에 Remote를 정의하고 메시지로 요청한다 |
| 양쪽에서 같은 로직이 필요하다 | 순수 함수로 만들어 `shared/Util`로 내린다 |
| shared가 서버 전용 값을 필요로 한다 | 호출하는 쪽에서 인자로 넘긴다 |
| UI가 Controller를 불러야 한다 | Controller가 UI를 만들 때 콜백을 넘긴다 |
| Runtime이 Data를 직접 쓰고 싶다 | Service를 거친다 |
| Service가 DataStore를 직접 쓰고 싶다 | `server/Data`에 저장소 모듈을 만들고 그 함수를 호출한다 |
| "require 대상을 정적으로 해석할 수 없다" | `require(ReplicatedStorage.Shared.<Layer>.<Module>)` 같은 정적 경로로 바꾼다 |
| "파일이 어떤 레이어에도 속하지 않는다" | 파일을 레이어 폴더로 옮긴다 |

## 래칫

`tests/architecture/known-violations.json`은 알려진 위반 목록이다. 지금은 비어 있다.
항목은 삭제만 할 수 있다 — 위반을 고친 뒤 `python3 scripts/arch/check.py --prune`.

## 레이어 변경

레이어를 추가하거나 허용 목록을 바꾸려면 사람의 승인을 받고 다음을 한 커밋에서 함께 고친다:
`tests/architecture/layers.json`, 이 문서, `AGENTS.md`의 레이어 그림, `docs/design-docs/`의 결정 기록.
