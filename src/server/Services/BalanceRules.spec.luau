--!strict

-- 실제 Balance를 Economy, Collect에 넣어 계산 결과를 확인하는 통합 테스트.
-- shared/Util의 spec은 레이어 규칙상 Balance를 require할 수 없어 사본을 쓴다. 그 사본과 실제 값이 어긋나면
-- 이 테스트가 잡는다. server/Services는 shared/Config와 shared/Util을 모두 require할 수 있다.
local Balance = require("../../shared/Config/Balance")
local Collect = require("../../shared/Util/Collect")
local Economy = require("../../shared/Util/Economy")

local function near(actual: number?, expected: number, label: string)
	assert(
		actual ~= nil and math.abs(actual - expected) < 1e-9,
		`{label}: 기대 {expected}, 실제 {actual}`
	)
end

-- 효과 값 (계약 E1)
local values = {
	{ axis = "Radius", level = 0, expected = 6 },
	{ axis = "Radius", level = 10, expected = 16 },
	{ axis = "Cooldown", level = 1, expected = 0.925 },
	{ axis = "Cooldown", level = 10, expected = 0.25 },
	{ axis = "Catch", level = 8, expected = 10 },
	{ axis = "Capacity", level = 20, expected = 220 },
}
for _, case in values do
	near(
		Economy.upgradeValue(Balance, case.axis, case.level),
		case.expected,
		`{case.axis} Lv{case.level}`
	)
end

-- 가격 (계약 E2, E3)
for level, expected in { [0] = 10, [1] = 16, [2] = 25, [3] = 40 } do
	assert(Economy.upgradeCost(Balance, "Capacity", level) == expected, `가격 Lv{level}`)
end
assert(Economy.upgradeCost(Balance, "Catch", 8) == nil, "최대 레벨 가격 없음")

-- 환전과 해금 (계약 E8, E11)
local converted = Economy.convert(Balance, { Beach = 10, CloudForest = 5 })
assert(converted ~= nil and converted.Earned == 30, "환전 30")
local unlocked = Economy.unlockZone(
	Balance,
	{ Stardust = 300, Upgrades = {}, UnlockedZones = {} },
	"CloudForest"
)
assert(unlocked ~= nil and unlocked.Stardust == 0, "구름숲 해금 300")

-- 판정 반경: Lv0 반경 6 + 허용 오차 2 (계약 K7)
local radius = Economy.upgradeValue(Balance, "Radius", 0) :: number
local function at(id: string, x: number): Collect.Shard
	return { Id = id, Position = { X = x, Y = 0, Z = 0 }, Zone = "Beach" }
end
local picked = Collect.select(Balance, {
	Origin = { X = 0, Y = 0, Z = 0 },
	Radius = radius,
	MaxCount = 10,
	BagFree = 10,
	UnlockedZones = {},
}, { at("in", 7.9), at("edge", 8.0), at("out", 8.1) })
assert(table.concat(picked, ",") == "in,edge", `판정 반경: {table.concat(picked, ",")}`)

-- 쿨다운 하한 (Collect가 Balance.MinCooldown을 쓴다)
assert(not Collect.canSwing(Balance, 0, 0.2, 0), "하한 0.25초")
assert(Collect.canSwing(Balance, 0, 0.25, 0), "하한 0.25초 경과")
