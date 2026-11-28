# Architecture

Rojo가 `src/`의 세 루트를 Roblox 데이터 모델에 올린다 (`default.project.json`).

| 루트 | Roblox 위치 | 실행 환경 |
|------|-------------|-----------|
| `src/shared` | ReplicatedStorage.Shared | 서버와 클라이언트 양쪽 |
| `src/server` | ServerScriptService.Server | 서버 전용 (클라이언트에 복제되지 않음) |
| `src/client` | StarterPlayer.StarterPlayerScripts.Client | 각 플레이어의 클라이언트 |

## 흐름

```mermaid
flowchart LR
    CR["client/Runtime"] --> CC["client/Controllers"] --> CU["client/UI"]
    SR["server/Runtime"] --> SS["server/Services"] --> SD["server/Data"]
    CC -. "Remote" .-> SS
    CC --> SH["shared"]
    SS --> SH
```

- 진입점은 각 루트의 `Runtime`뿐이다. `shared/Util/Loader`가 Services(서버)와 Controllers(클라이언트)의
  모듈을 불러 Init -> Start 순서로 실행한다.
- 서버와 클라이언트는 `shared/Net`에 정의한 Remote로만 통신한다. 서버가 권한을 가진다.
- 영속 데이터는 `server/Data`만 다룬다.

## 강제 수단

| 규칙 | 강제 위치 |
|------|-----------|
| 레이어 의존 방향, 정적 require | `tests/architecture/test_boundary.py` (규칙: `tests/architecture/layers.json`) |
| DataStore 사용 위치 | 같은 테스트의 `restricted_apis` |
| 코드 스타일, 폐기된 API | `selene.toml`, `stylua.toml` |
| 문서-코드 어긋남 | `scripts/gc/run_all.py` (주 1회 CI) |

레이어별 허용 목록과 위반 해결법: `docs/architecture/LAYERS.md`
