# Security

## Authentication

| 흐름 | 방식 | 위치 |
|------|------|------|
| 플레이어 식별 | Roblox 플랫폼이 인증한 Player 객체 (서버가 받은 `player` 인자) | Remote 처리부 (`server/Services`) |
| 배포 자동화 | Roblox Open Cloud API 키 | CI 비밀 저장소 (배포 파이프라인은 아직 없음) |

클라이언트가 보낸 UserId나 Player 참조로 신원을 판단하지 않는다. 서버가 받은 첫 번째 인자 `player`만 믿는다.

## Authorization

- 서버 권한 모델: 게임 상태(재화, 인벤토리, 체력, 위치 판정)를 바꾸는 결정은 서버만 한다.
- 강제 레이어: `server/Services`가 Remote 입력을 검증한다 (`docs/architecture/LAYERS.md`).
- 클라이언트로 복제되는 `shared`에는 서버만 알아야 하는 값이나 로직을 두지 않는다.

## Secrets Management

- **보관:** 비밀 값은 저장소에 두지 않는다. 게임 런타임에서 필요한 외부 서비스 키는 Roblox의 비밀 저장 기능에,
  CI에서 필요한 키는 CI 플랫폼의 비밀 저장소에 둔다.
- **교체:** 수동. 유출이 의심되면 즉시 폐기하고 재발급한다.
- **접근:** 서버 런타임과 CI만 읽는다. 클라이언트 코드와 `shared`에서는 접근하지 않는다.

## Threat Model

| 위협 | 대응 | 상태 |
|------|------|------|
| 조작된 Remote 인자 (임의 재화·아이템 지급) | 서버에서 타입·범위·소유 검증, 결과는 서버가 계산 | 규약 수립 (`docs/golden-principles/NETWORKING.md`) |
| Remote 남용 (스팸) | 플레이어 × Remote별 1초 창 빈도 제한(Swing 10회, 그 밖 5회), 휘두르기 쿨다운은 서버 시각으로 판정 | 적용 (`src/shared/Util/RateLimit.luau`, `src/server/Services/ActionService.luau`) |
| 서버 코드 유출 | 서버 코드는 `src/server`에만 두고 client/shared에서 require 금지 | 적용 (경계 테스트) |
| 데이터 유실·덮어쓰기 | 로드 실패 시 저장 금지, `UpdateAsync` 세션 락(다른 서버의 유효한 락이면 쓰지 않음, 300초 지나면 만료), 저장 데이터 버전이 더 높거나 손상되면 로드 실패로 처리, DataStore 접근을 `server/Data`로 한정 | 적용 (`src/server/Data/ProfileSession.luau`, 가짜 DataStore spec, 경계 테스트) |
| 이동·전투 치팅 | 수집·환전 판정은 서버가 읽은 캐릭터 위치로 한다. 미해금 구역의 조각은 위치와 상관없이 수거되지 않는다. 서버가 0.5초마다 이동을 확인해 순간이동·속도(걷기 속도 × 1.5 + 여유 초과)·미해금 장벽 너머 이동을 마지막 정상 위치로 되돌리고, 플레이어마다 10초에 한 번 요약을 남긴다. 킥·밴은 하지 않는다 | 적용 (`src/server/Services/MoveRules.luau`, `MovementService.luau`, Sprint 11). 반복 위반 킥은 출시 후 로그를 보고 정한다 |
| 서버 → 클라이언트 전용 Remote 스팸 | `Remotes.ClientBound` 4개는 서버가 받아서 버린다(처리·큐 경고 없음) | 적용 (`src/server/Services/SyncService.luau`) |
| 게임패스 효과 위조 | 패스 소유는 서버가 `UserOwnsGamePassAsync`와 서버의 `PromptGamePassPurchaseFinished`로만 정하고 플레이어 속성으로 단다. 클라이언트 값은 쓰지 않는다. 확인이 실패하면 주지 않는다 | 적용 (`src/server/Services/PassService.luau`, Sprint 12) |
| 순위 조작 | 누적 별가루는 서버 판정(환전·보너스)으로만 늘고, 전체 순위는 서버가 OrderedDataStore에 쓴다 | 적용 (`src/server/Services/LeaderboardService.luau`) |
| 비밀 값 커밋 | 저장소에 비밀 금지, 리뷰에서 확인. Roblox 게시 키는 GitHub Secrets(`ROBLOX_API_KEY` 등)에만 두고 워크플로가 출력하지 않는다 | 규약 수립, 게시 워크플로 정적 검사(`tests/ci/test_publish_workflow.py`) |
| 악성 외부 모델·패키지 | 출처를 확인한 패키지만 사용, 버전 고정 | 규약 수립 |

## Dependencies

- 보안에 영향을 주는 도구: Rojo(빌드 산출물 생성), CI 액션(커밋 SHA로 고정).
- 갱신 정책: 수동. `rokit.toml`과 워크플로의 버전을 올릴 때 CI 통과를 확인한다.

## Incident Response

- 익스플로잇이나 데이터 문제를 발견하면 저장소 이슈로 기록하고 프로젝트 담당자에게 알린다.
- 진행 중인 악용은 해당 Remote 처리를 서버에서 먼저 막고, 원인 수정은 그다음에 한다.
