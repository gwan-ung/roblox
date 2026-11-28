--!strict

-- Lune으로 실행하는 로직 테스트 (python3 scripts/luau/run_tests.py). 게임 빌드에는 들어가지 않는다.
local GameConfig = require("./GameConfig")

assert(typeof(GameConfig.Version) == "string", "Version은 문자열이어야 한다")
assert(
	string.match(GameConfig.Version, "^%d+%.%d+%.%d+$") ~= nil,
	"Version은 MAJOR.MINOR.PATCH 형식이어야 한다"
)
assert(table.isfrozen(GameConfig), "GameConfig는 변경할 수 없어야 한다")
