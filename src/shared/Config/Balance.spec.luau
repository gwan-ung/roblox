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
expectEqual(Balance.Zones.Beach.MaxActive, 60, "Beach.MaxActive")
expectEqual(Balance.Zones.Beach.UnlockCost, 0, "Beach.UnlockCost")
expectEqual(Balance.Zones.CloudForest.Value, 4, "CloudForest.Value")
expectEqual(Balance.Zones.CloudForest.RespawnSeconds, 5, "CloudForest.RespawnSeconds")
expectEqual(Balance.Zones.CloudForest.MaxActive, 60, "CloudForest.MaxActive")
expectEqual(Balance.Zones.CloudForest.UnlockCost, 300, "CloudForest.UnlockCost")
expectEqual(Balance.Zones.AuroraPlateau.Value, 12, "AuroraPlateau.Value")
expectEqual(Balance.Zones.AuroraPlateau.RespawnSeconds, 7, "AuroraPlateau.RespawnSeconds")
expectEqual(Balance.Zones.AuroraPlateau.MaxActive, 60, "AuroraPlateau.MaxActive")
expectEqual(Balance.Zones.AuroraPlateau.UnlockCost, 2500, "AuroraPlateau.UnlockCost")
-- 해금 순서: 해변 1, 구름숲 2, 오로라 고원 3. 1부터 빈틈없이, 시작 구역이 1이다 (Sprint 8)
expectEqual(Balance.Zones.Beach.Order, 1, "Beach.Order")
expectEqual(Balance.Zones.CloudForest.Order, 2, "CloudForest.Order")
expectEqual(Balance.Zones.AuroraPlateau.Order, 3, "AuroraPlateau.Order")
do
	local seen = {}
	local count = 0
	for _, zone in Balance.Zones :: { [string]: any } do
		count += 1
		assert(seen[zone.Order] == nil, `Order {zone.Order} 중복`)
		seen[zone.Order] = true
	end
	for order = 1, count do
		assert(seen[order], `Order {order} 빠짐`)
	end
	assert((Balance.Zones :: any)[Balance.StartZone].Order == 1, "시작 구역이 1번")
end
expectEqual(Balance.StartZone, "Beach", "StartZone")

expectEqual(Balance.RangeTolerance, 2, "RangeTolerance")
expectEqual(Balance.MinCooldown, 0.25, "MinCooldown")
expectEqual(Balance.MaxActiveShards, 240, "MaxActiveShards") -- Sprint 16

-- 유성우 (Sprint 7)
local shower = Balance.Shower
expectEqual(shower.FirstStart, 180, "Shower.FirstStart")
expectEqual(shower.Interval, 480, "Shower.Interval")
expectEqual(shower.Warning, 30, "Shower.Warning")
expectEqual(shower.Duration, 60, "Shower.Duration")
expectEqual(shower.MaxPerZone, 20, "Shower.MaxPerZone") -- Sprint 16
expectEqual(shower.RespawnSeconds, 2, "Shower.RespawnSeconds")
expectEqual(shower.ValueMultiplier, 5, "Shower.ValueMultiplier")
expectEqual(shower.BagSuffix, "Meteor", "Shower.BagSuffix")
assert(shower.Warning < shower.FirstStart, "첫 예고는 서버 시작 뒤다")
assert(
	shower.Warning + shower.Duration < shower.Interval,
	"예고와 유성우가 한 주기 안에 들어간다"
)
-- 숨은 보너스 구역 (Sprint 9)
expectEqual(Balance.Bonus.Cooldown, 1200, "Bonus.Cooldown")
expectEqual(Balance.Bonus.Duration, 45, "Bonus.Duration")
expectEqual(Balance.Bonus.Count, 30, "Bonus.Count")
expectEqual(Balance.Bonus.ValueMultiplier, 3, "Bonus.ValueMultiplier")
expectEqual(Balance.Bonus.DiscoveryMultiplier, 100, "Bonus.DiscoveryMultiplier")
assert(Balance.Bonus.Duration < Balance.Bonus.Cooldown, "체류 시간 < 재사용 간격")
expectEqual(Balance.Movement.CheckInterval, 0.5, "Movement.CheckInterval")
expectEqual(Balance.Movement.WalkSpeed, 16, "Movement.WalkSpeed")
expectEqual(Balance.Movement.SpeedFactor, 1.5, "Movement.SpeedFactor")
expectEqual(Balance.Movement.Slack, 6, "Movement.Slack")
expectEqual(Balance.Movement.RiseBase, 10, "Movement.RiseBase")
expectEqual(Balance.Movement.LogInterval, 10, "Movement.LogInterval")

-- 서버 상한은 평소 조각 상한 합과 유성 조각 상한 합을 모두 담는다
local normal, zoneCount = 0, 0
for _, zone in Balance.Zones :: { [string]: any } do
	normal += zone.MaxActive
	zoneCount += 1
end
assert(
	Balance.MaxActiveShards >= normal + shower.MaxPerZone * zoneCount,
	"MaxActiveShards가 평소 + 유성 조각을 담지 못한다"
)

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
	"Bonus,MaxActiveShards,MinCooldown,Movement,Price,RangeTolerance,Shower,StartZone,Upgrades,Zones",
	"최상위 키"
)
expectEqual(keysOf(Balance.Price), "Base,Growth", "Price 키")
expectEqual(keysOf(Balance.Upgrades), "Capacity,Catch,Cooldown,Radius", "Upgrades 키")
expectEqual(keysOf(Balance.Zones), "AuroraPlateau,Beach,CloudForest", "Zones 키")
expectEqual(
	keysOf(Balance.Shower),
	"BagSuffix,Duration,FirstStart,Interval,MaxPerZone,RespawnSeconds,ValueMultiplier,Warning",
	"Shower 키"
)
for name, rule in Balance.Upgrades :: { [string]: any } do
	expectEqual(keysOf(rule), "Base,MaxLevel,PerLevel", `{name} 키`)
end
for name, zone in Balance.Zones :: { [string]: any } do
	expectEqual(keysOf(zone), "MaxActive,Order,RespawnSeconds,UnlockCost,Value", `{name} 키`)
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
