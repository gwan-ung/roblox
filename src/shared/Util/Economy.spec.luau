--!strict

-- Economy 테스트: 계약 E1~E14 (.claude/harness/plan.md).
local Economy = require("./Economy")

-- shared/Util은 shared/Config를 require할 수 없다 (레이어 규칙). 그래서 spec 표와 같은 값을 여기 둔다.
-- 실제 Balance 값이 spec 표와 같은지는 src/shared/Config/Balance.spec.luau가 확인한다.
local Balance: Economy.Balance = {
	Price = { Base = 10, Growth = 1.6 },
	Upgrades = {
		Radius = { Base = 6, PerLevel = 1, MaxLevel = 10 },
		Cooldown = { Base = 1.0, PerLevel = -0.075, MaxLevel = 10 },
		Catch = { Base = 2, PerLevel = 1, MaxLevel = 8 },
		Capacity = { Base = 20, PerLevel = 10, MaxLevel = 20 },
	},
	Zones = {
		Beach = { Value = 1, RespawnSeconds = 3, MaxActive = 30, UnlockCost = 0 },
		CloudForest = { Value = 4, RespawnSeconds = 5, MaxActive = 30, UnlockCost = 300 },
	},
	StartZone = "Beach",
	MinCooldown = 0.25,
}

local Reason = Economy.Reason

local function near(actual: number?, expected: number, label: string)
	assert(
		actual ~= nil and math.abs(actual - expected) < 1e-9,
		`{label}: 기대 {expected}, 실제 {actual}`
	)
end

local function state(
	stardust: number,
	upgrades: { [string]: number }?,
	zones: { [string]: boolean }?
): Economy.State
	return { Stardust = stardust, Upgrades = upgrades or {}, UnlockedZones = zones or {} }
end

local function snapshot(value: any): string
	if typeof(value) ~= "table" then
		return tostring(value)
	end
	local keys = {}
	for key in value do
		table.insert(keys, tostring(key))
	end
	table.sort(keys)
	local parts = {}
	for _, key in keys do
		table.insert(parts, `{key}={snapshot(value[key])}`)
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

-- E1: 효과 값
near(Economy.upgradeValue(Balance, "Radius", 0), 6, "E1 Radius Lv0")
near(Economy.upgradeValue(Balance, "Radius", 1), 7, "E1 Radius Lv1")
near(Economy.upgradeValue(Balance, "Radius", 10), 16, "E1 Radius max")
near(Economy.upgradeValue(Balance, "Cooldown", 0), 1.0, "E1 Cooldown Lv0")
near(Economy.upgradeValue(Balance, "Cooldown", 1), 0.925, "E1 Cooldown Lv1")
near(Economy.upgradeValue(Balance, "Cooldown", 10), 0.25, "E1 Cooldown max")
assert(
	(Economy.upgradeValue(Balance, "Cooldown", 10) :: number) >= Balance.MinCooldown,
	"E1 Cooldown 하한"
)
near(Economy.upgradeValue(Balance, "Catch", 0), 2, "E1 Catch Lv0")
near(Economy.upgradeValue(Balance, "Catch", 1), 3, "E1 Catch Lv1")
near(Economy.upgradeValue(Balance, "Catch", 8), 10, "E1 Catch max")
near(Economy.upgradeValue(Balance, "Capacity", 0), 20, "E1 Capacity Lv0")
near(Economy.upgradeValue(Balance, "Capacity", 1), 30, "E1 Capacity Lv1")
near(Economy.upgradeValue(Balance, "Capacity", 20), 220, "E1 Capacity max")

-- E2: 가격
for level, expected in { [0] = 10, [1] = 16, [2] = 25, [3] = 40 } do
	assert(
		Economy.upgradeCost(Balance, "Radius", level) == expected,
		`E2 Lv{level} 가격 {expected}`
	)
end

-- E3: 최대 레벨의 다음 가격은 없다
for axis, rule in Balance.Upgrades do
	assert(Economy.upgradeCost(Balance, axis, rule.MaxLevel) == nil, `E3 {axis} 최대 레벨`)
end

-- E4: 정확히 살 수 있는 만큼
local bought, reason = Economy.buyUpgrade(Balance, state(10), "Radius")
assert(bought ~= nil and reason == nil, "E4 성공")
assert(bought.Stardust == 0 and bought.Upgrades.Radius == 1, "E4 결과")

-- E5: 잔액 부족
local before = state(9)
local beforeText = snapshot(before)
local failed, failReason = Economy.buyUpgrade(Balance, before, "Radius")
assert(failed == nil and failReason == Reason.InsufficientFunds, "E5 사유")
assert(snapshot(before) == beforeText, "E5 상태 변화 없음")

-- E6: 최대 레벨
local _, maxReason = Economy.buyUpgrade(Balance, state(1e12, { Catch = 8 }), "Catch")
assert(maxReason == Reason.MaxLevel, "E6 사유")

-- E7: 잘못된 축 ID
for _, axis in { "Foo", "", string.rep("a", 10000), 123, {}, true } :: { any } do
	local ok, result, axisReason = pcall(Economy.buyUpgrade, Balance, state(1e12), axis)
	assert(ok, `E7 {typeof(axis)} 입력이 오류를 던졌다`)
	assert(result == nil and axisReason == Reason.InvalidAxis, `E7 {typeof(axis)} 사유`)
end
local _, nilReason = Economy.buyUpgrade(Balance, state(1e12), nil)
assert(nilReason == Reason.InvalidAxis, "E7 nil 사유")

-- E8: 환전
local bag = { Beach = 10, CloudForest = 5 }
local converted = Economy.convert(Balance, bag)
assert(converted ~= nil and converted.Earned == 30 and next(converted.Bag) == nil, "E8 결과")
assert(bag.Beach == 10 and bag.CloudForest == 5, "E8 입력 가방 유지")

-- E9: 빈 가방
local empty, emptyReason = Economy.convert(Balance, {})
assert(empty ~= nil and empty.Earned == 0 and emptyReason == nil, "E9")

-- E10: 잘못된 가방
for label, badBag in
	{ unknown = { Nebula = 1 }, negative = { Beach = -1 }, fraction = { Beach = 1.5 } }
do
	local result, bagReason = Economy.convert(Balance, badBag :: any)
	assert(result == nil and bagReason == Reason.InvalidBag, `E10 {label}`)
end

-- E11: 구름숲 해금
local unlocked = Economy.unlockZone(Balance, state(300), "CloudForest")
assert(
	unlocked ~= nil and unlocked.Stardust == 0 and unlocked.UnlockedZones.CloudForest == true,
	"E11"
)

-- E12: 해금 실패 사유
local cases: { { stardust: number, zones: { [string]: boolean }, zone: any, reason: string } } = {
	{ stardust = 299, zones = {}, zone = "CloudForest", reason = Reason.InsufficientFunds },
	{
		stardust = 1000,
		zones = { CloudForest = true },
		zone = "CloudForest",
		reason = Reason.AlreadyUnlocked,
	},
	{ stardust = 1000, zones = {}, zone = "Beach", reason = Reason.AlreadyUnlocked },
	{ stardust = 1000, zones = {}, zone = "Nebula", reason = Reason.InvalidZone },
	{ stardust = 1000, zones = {}, zone = nil, reason = Reason.InvalidZone },
}
for index, case in cases do
	local result, zoneReason =
		Economy.unlockZone(Balance, state(case.stardust, nil, case.zones), case.zone)
	assert(
		result == nil and zoneReason == case.reason,
		`E12 #{index}: 기대 {case.reason}, 실제 {zoneReason}`
	)
end

-- E13: 입력 불변
local input = state(5000, { Radius = 2 }, { CloudForest = false })
local inputText = snapshot(input)
Economy.buyUpgrade(Balance, input, "Radius")
Economy.unlockZone(Balance, input, "CloudForest")
Economy.upgradeValue(Balance, "Radius", 2)
Economy.upgradeCost(Balance, "Radius", 2)
assert(snapshot(input) == inputText, "E13 상태 불변")
local bagInput = { Beach = 3 }
Economy.convert(Balance, bagInput)
assert(snapshot(bagInput) == "{Beach=3}", "E13 가방 불변")

-- E14: 잘못된 레벨
for _, level in { -1, 11, 1.5, 0 / 0, math.huge } do
	assert(Economy.upgradeValue(Balance, "Radius", level) == nil, `E14 효과 {level}`)
	assert(Economy.upgradeCost(Balance, "Radius", level) == nil, `E14 가격 {level}`)
	local ok, result, levelReason =
		pcall(Economy.buyUpgrade, Balance, state(1e12, { Radius = level }), "Radius")
	assert(
		ok and result == nil and levelReason == Reason.InvalidLevel,
		`E14 구매 {level}: {levelReason}`
	)
end

-- 쿨다운 하한: 레벨당 감소가 커서 하한 아래로 내려가는 가짜 밸런스로 확인한다.
local steep: Economy.Balance = table.clone(Balance)
steep.Upgrades = table.clone(Balance.Upgrades)
steep.Upgrades.Cooldown = { Base = 1.0, PerLevel = -0.2, MaxLevel = 10 }
near(Economy.upgradeValue(steep, "Cooldown", 3), 0.4, "하한 위 Lv3")
near(Economy.upgradeValue(steep, "Cooldown", 4), 0.25, "하한 고정 Lv4 (계산값 0.2)")
near(Economy.upgradeValue(steep, "Cooldown", 10), 0.25, "하한 고정 Lv10 (계산값 -1.0)")

-- 넘치는 환전: 결과가 inf가 되면 거부한다.
local _, overflowReason = Economy.convert(Balance, { CloudForest = 1e308 })
assert(overflowReason == Reason.InvalidBag, "환전 결과 inf 거부")

-- 손상된 해금 표시(true/false가 아닌 값)는 상태 오류로 거부하고 다시 과금하지 않는다.
for _, mark in { 1, "yes", {} } :: { any } do
	local corrupted = state(1000, nil, { CloudForest = mark } :: any)
	local unlockedAgain, markReason = Economy.unlockZone(Balance, corrupted, "CloudForest")
	assert(
		unlockedAgain == nil and markReason == Reason.InvalidState,
		`손상된 해금 표시 {typeof(mark)}`
	)
	local _, buyReason = Economy.buyUpgrade(Balance, corrupted, "Radius")
	assert(buyReason == Reason.InvalidState, `손상된 해금 표시로 구매 {typeof(mark)}`)
end

-- 섞인 잘못된 가방: 합계가 유효한 정수여도 원소 하나하나를 검사해 거부한다.
for label, mixedBag in
	{
		negativeHidden = { Beach = -1, CloudForest = 1 },
		fractionsSumToInteger = { Beach = 0.5, CloudForest = 0.125 },
		stringCount = { Beach = "3" },
	} :: { [string]: any }
do
	local ok, result, mixedReason = pcall(Economy.convert, Balance, mixedBag)
	assert(
		ok and result == nil and mixedReason == Reason.InvalidBag,
		`섞인 잘못된 가방 {label}: {mixedReason}`
	)
end

-- 잘못된 상태: Stardust, Upgrades, UnlockedZones 키가 비정상이면 구매·해금 모두 InvalidState.
local badStates: { [string]: any } = {
	stardustNaN = { Stardust = 0 / 0, Upgrades = {}, UnlockedZones = {} },
	stardustInf = { Stardust = math.huge, Upgrades = {}, UnlockedZones = {} },
	stardustNegative = { Stardust = -5, Upgrades = {}, UnlockedZones = {} },
	stardustFraction = { Stardust = 10.5, Upgrades = {}, UnlockedZones = {} },
	stardustString = { Stardust = "100", Upgrades = {}, UnlockedZones = {} },
	upgradesNumber = { Stardust = 1000, Upgrades = 5, UnlockedZones = {} },
	zoneKeyNumber = { Stardust = 1000, Upgrades = {}, UnlockedZones = { [1] = true } },
}
for label, badState in badStates do
	local okBuy, bought2, buyReason = pcall(Economy.buyUpgrade, Balance, badState, "Radius")
	assert(
		okBuy and bought2 == nil and buyReason == Reason.InvalidState,
		`잘못된 상태로 구매 {label}: {buyReason}`
	)
	local okUnlock, unlocked2, unlockReason =
		pcall(Economy.unlockZone, Balance, badState, "CloudForest")
	assert(
		okUnlock and unlocked2 == nil and unlockReason == Reason.InvalidState,
		`잘못된 상태로 해금 {label}: {unlockReason}`
	)
end
