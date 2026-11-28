--!strict

-- Balance 값이 spec "초기 밸런스 값" 표와 같은지, 모든 테이블이 동결되어 있는지 확인한다.
local Balance = require("./Balance")

local function expectEqual(actual: any, expected: any, label: string)
	assert(actual == expected, `{label}: 기대 {expected}, 실제 {actual}`)
end

local upgrades = {
	{ name = "Radius", base = 6, perLevel = 1, maxLevel = 10 },
	{ name = "Cooldown", base = 1.0, perLevel = -0.075, maxLevel = 10 },
	{ name = "Catch", base = 2, perLevel = 1, maxLevel = 8 },
	{ name = "Capacity", base = 20, perLevel = 10, maxLevel = 20 },
}
for _, row in upgrades do
	local rule = (Balance.Upgrades :: any)[row.name]
	assert(rule ~= nil, `업그레이드 {row.name}이 없다`)
	expectEqual(rule.Base, row.base, `{row.name}.Base`)
	expectEqual(rule.PerLevel, row.perLevel, `{row.name}.PerLevel`)
	expectEqual(rule.MaxLevel, row.maxLevel, `{row.name}.MaxLevel`)
end

local upgradeCount = 0
for _ in Balance.Upgrades do
	upgradeCount += 1
end
expectEqual(upgradeCount, 4, "업그레이드 축 개수")

expectEqual(Balance.Price.Base, 10, "Price.Base")
expectEqual(Balance.Price.Growth, 1.6, "Price.Growth")

expectEqual(Balance.Zones.Beach.Value, 1, "Beach.Value")
expectEqual(Balance.Zones.Beach.RespawnSeconds, 3, "Beach.RespawnSeconds")
expectEqual(Balance.Zones.Beach.MaxActive, 30, "Beach.MaxActive")
expectEqual(Balance.Zones.Beach.UnlockCost, 0, "Beach.UnlockCost")
expectEqual(Balance.Zones.CloudForest.Value, 4, "CloudForest.Value")
expectEqual(Balance.Zones.CloudForest.RespawnSeconds, 5, "CloudForest.RespawnSeconds")
expectEqual(Balance.Zones.CloudForest.MaxActive, 30, "CloudForest.MaxActive")
expectEqual(Balance.Zones.CloudForest.UnlockCost, 300, "CloudForest.UnlockCost")
expectEqual(Balance.StartZone, "Beach", "StartZone")

expectEqual(Balance.RangeTolerance, 2, "RangeTolerance")
expectEqual(Balance.MinCooldown, 0.25, "MinCooldown")
expectEqual(Balance.MaxActiveShards, 60, "MaxActiveShards")

-- 표의 모양: 키가 하나라도 늘거나 줄면 실패한다 (구역이 추가되면 해금 가능한 구역이 바뀐다).
local function keysOf(value: any): string
	local keys = {}
	for key in value do
		table.insert(keys, tostring(key))
	end
	table.sort(keys)
	return table.concat(keys, ",")
end
expectEqual(
	keysOf(Balance),
	"MaxActiveShards,MinCooldown,Price,RangeTolerance,StartZone,Upgrades,Zones",
	"최상위 키"
)
expectEqual(keysOf(Balance.Price), "Base,Growth", "Price 키")
expectEqual(keysOf(Balance.Upgrades), "Capacity,Catch,Cooldown,Radius", "Upgrades 키")
expectEqual(keysOf(Balance.Zones), "Beach,CloudForest", "Zones 키")
for name, rule in Balance.Upgrades :: { [string]: any } do
	expectEqual(keysOf(rule), "Base,MaxLevel,PerLevel", `{name} 키`)
end
for name, zone in Balance.Zones :: { [string]: any } do
	expectEqual(keysOf(zone), "MaxActive,RespawnSeconds,UnlockCost,Value", `{name} 키`)
end

-- 모든 하위 테이블까지 동결되어 있어야 한다.
local function assertFrozen(value: any, path: string)
	if typeof(value) ~= "table" then
		return
	end
	assert(table.isfrozen(value), `{path}가 동결되지 않았다`)
	local ok = pcall(function()
		value.__probe = true
	end)
	assert(not ok, `{path}에 새 값을 쓸 수 있다`)
	for key, child in value do
		assertFrozen(child, `{path}.{key}`)
	end
end
assertFrozen(Balance, "Balance")
