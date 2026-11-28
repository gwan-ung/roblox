# Imports

## Rule

require는 파일 맨 위에서, 경계 테스트가 해석할 수 있는 정적 경로로만 한다.

## DO

```lua
-- Good: 서비스는 GetService로 받고, 루트부터 전체 경로를 쓴다
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local PlayerStore = require(ServerScriptService.Server.Data.PlayerStore)

-- Good: 같은 루트 안에서는 script 기준 상대 경로
local Sibling = require(script.Parent.Sibling)
local Store = require(script.Parent.Parent.Data.PlayerStore)

-- Good: 클라이언트에서는 복제를 기다린다 (WaitForChild 체인도 해석된다)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
```

## DON'T

```lua
-- Bad: 동적 require — 무엇을 불러오는지 테스트가 알 수 없다
local module = require(folder:FindFirstChild(name))

-- Bad: require 별칭 — 검사를 우회한다
local load = require
local X = load(somewhere)

-- Bad: 함수 안에서 지연 require — 순환 의존을 숨긴다
local function later()
	return require(script.Parent.Other)
end

-- Bad: 이름에 공백이나 특수문자가 있는 모듈 (경로로 쓸 수 없다)
local X = require(ReplicatedStorage.Shared.Util["My Module"])
```

## Exceptions

- `*.spec.luau` 테스트 파일은 Lune에서 돌아야 하므로 `require("./모듈")` 같은 상대 문자열 require를 쓴다 (`docs/guides/testing.md`).
  경계 테스트는 이 형태도 해석하고 레이어 규칙을 똑같이 적용한다. 게임 코드에는 문자열 require를 쓰지 않는다.
  Lune으로 테스트할 순수 모듈은 require를 아예 하지 않고 필요한 값을 인자로 받는다 (`docs/guides/testing.md`).
- `src/shared/Util/Loader.luau`만 동적 require를 쓴다 (`tests/architecture/layers.json`의 `dynamic_require_allowlist`).
- 외부 패키지는 `ReplicatedStorage.Packages`, `ServerScriptService.ServerPackages` 아래에서 require하며 레이어 검사 대상이 아니다.
