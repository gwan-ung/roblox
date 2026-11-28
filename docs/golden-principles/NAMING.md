# Naming

## Rule

파일 이름이 곧 Roblox 인스턴스 이름이다. PascalCase 영문/숫자만 쓰고, 역할을 접미사로 드러낸다.

| 위치 | 이름 규칙 |
|------|-----------|
| `server/Services` | `<Name>Service.luau` |
| `server/Data` | `<Name>Store.luau` |
| `client/Controllers` | `<Name>Controller.luau` |
| `server/Runtime`, `client/Runtime` | `<Name>.server.luau`, `<Name>.client.luau` |
| 그 밖의 모듈 | `<Name>.luau` |

## DO

```lua
--!strict
-- src/server/Services/<Name>Service.luau
local Service = {}

function Service.Init()
	-- 자기 상태만 준비한다. 다른 Service를 호출하지 않는다.
end

function Service.Start()
	-- 모든 Init이 끝난 뒤 호출된다. 연결과 루프는 여기서 시작한다.
end

return Service
```

- 지역 변수와 함수 인자는 camelCase, 모듈·타입·공개 함수는 PascalCase, 상수는 UPPER_SNAKE_CASE.
- 모든 파일 첫 줄은 `--!strict`.

## DON'T

```lua
-- Bad: 파일 이름과 다른 테이블 이름, 전역 변수, 모듈 최상위에서 바로 실행되는 부작용
PlayerStuff = {}
game.Players.PlayerAdded:Connect(function() end)
return PlayerStuff
```

- `Runtime` 밖에 Script/LocalScript(`.server.luau`, `.client.luau`)를 두지 않는다.
- `Utils`, `Helpers`, `Manager` 같은 뜻 없는 이름을 쓰지 않는다.

## Exceptions

- Roblox가 요구하는 이름(`init.luau`)은 그대로 쓴다.
- 순수 모듈(require와 Roblox API를 쓰지 않고 Lune spec으로 검증하는 모듈)은 `server/Services`, `server/Data`, `client/UI`에 있어도
  `<Name>.luau`로 둔다. Init/Start가 없으므로 Loader가 require해도 아무것도 실행하지 않는다.
  예: `PlayerActions`, `ShardLedger`, `ShardSpawner`, `MapPlan`, `ProfileSchema`, `ProfileSession`, `ProfileKeeper`, `HudModel` (`docs/guides/testing.md`).
