# Quality Score

레이어별 품질 등급. 등급이 바뀌는 작업을 하면 같은 커밋에서 고친다.

등급: A 자동 검증 충분 / B 일부 자동 검증 / C 수동 확인만 / - 아직 코드 없음

코드 열은 레이어 폴더에 `.luau` 파일(spec 포함)이 하나라도 있으면 "있음"이다. GC(`scripts/gc/run_all.py`)가 이 기준으로 대조한다.

| 레이어 | 코드 | 경계 검사 | 로직 테스트 | 등급 | 메모 |
|--------|------|-----------|-------------|------|------|
| `shared/Types` | 있음 | 적용 | 해당 없음 | A | |
| `shared/Config` | 있음 | 적용 | 있음 | A | `GameConfig.spec.luau`, `Balance.spec.luau`, `WorldLayout.spec.luau` (맵 동선은 `MapPlan.spec.luau`가 검사). UiText, InstanceNames는 값 표 |
| `shared/Util` | 있음 | 적용 | 있음 | B | Economy, Collect, RateLimit은 spec으로 검증. Loader는 Studio에서만 확인 가능 |
| `shared/Net` | 있음 | 적용 | 해당 없음 | C | Remotes는 인스턴스 생성만 한다. Studio에서 확인 (`docs/guides/setup.md` Remote 확인) |
| `server/Data` | 있음 | 적용 | 있음 | B | ProfileSchema, ProfileSession, ProfileKeeper, ProfileShutdown은 가짜 DataStore와 협력 스케줄러 spec으로 검증(해제 보류 포함). PlayerDataStore 어댑터는 Studio에서만 확인 가능 |
| `server/Services` | 있음 | 적용 | 있음 | B | PlayerActions, ShardLedger, ShardSpawner, MapPlan, MeteorSchedule, BonusRules, DecorPlan(DecorGeometry·DecorShapes·DecorProps 포함), MoveRules, Earnings(누적·순위·패스)는 spec으로 검증(`Meteor.spec.luau`가 유성 조각 통합 검증, `MapPlan.bigger.spec.luau`가 넓어진 맵의 크기·관측소·길·조각·파트 상한 검증). ProfileService, ShardService, ActionService, MapService, ShowerService, BonusService, DecorService, MovementService, PassService, LeaderboardService는 Studio에서만 확인 가능 (`docs/guides/setup.md`). `BalanceRules.spec.luau`는 실제 Balance로 순수 로직을 검증하는 통합 spec |
| `server/Runtime` | 있음 | 적용 | 없음 | C | |
| `client/UI` | 있음 | 적용 | 있음 | B | HudModel, ShowerModel, StarShape, BonusModel, Ambience, HudLayout, GuideModel, AudioModel은 spec으로 검증(HudModel 큰 가방, HudLayout 안내 상자 포함). HudView, ShopView, GuideView, Theme, SwingEffect는 Studio에서만 확인 가능 (`docs/guides/setup.md` UI 확인) |
| `client/Controllers` | 있음 | 적용 | 없음 | C | HudController, InputController, ShardVisualController, BonusShardsController, PortalController, AmbienceController, SoundController, StarNetController, GuideController, TimerController, MusicController는 Studio에서만 확인 가능 |
| `client/Runtime` | 있음 | 적용 | 없음 | C | |

하네스 자체: 경계 스캐너는 `tests/architecture/test_scanner.py`로 검증한다.
모든 레이어에 `--!strict` 타입 검사(`scripts/luau/typecheck.py`)가 적용된다. 로직 테스트는 순수 모듈만 가능하다 (`docs/guides/testing.md`).
