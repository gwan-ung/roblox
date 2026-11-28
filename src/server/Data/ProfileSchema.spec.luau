--!strict

-- ProfileSchema 테스트: 기본값, 유효 데이터, 손상 데이터(P3), 새 버전(P4), 모르는 필드 제거(P16).
local Balance = require("../../shared/Config/Balance")
local ProfileSchema = require("./ProfileSchema")

local Reason = ProfileSchema.Reason

local function valid(): { [string]: any }
	return {
		Version = 1,
		Stardust = 120,
		Upgrades = { Radius = 3, Capacity = 20 },
		UnlockedZones = { CloudForest = true },
		Bag = { Beach = 4, CloudForest = 2 },
	}
end

-- 기본값
local defaults = ProfileSchema.defaults()
assert(defaults.Version == 1 and defaults.Stardust == 0, "기본값 별가루 0")
assert(
	next(defaults.Upgrades) == nil
		and next(defaults.UnlockedZones) == nil
		and next(defaults.Bag) == nil,
	"기본값 빈 표"
)
assert(ProfileSchema.defaults() ~= defaults, "기본값은 매번 새 표")
local defaultsCheck = ProfileSchema.validate(Balance, defaults)
assert(defaultsCheck ~= nil, "기본값은 스키마를 통과한다")

-- 유효 데이터
local data = ProfileSchema.validate(Balance, valid())
assert(data ~= nil, "유효 데이터")
assert(
	data.Stardust == 120 and data.Upgrades.Radius == 3 and data.UnlockedZones.CloudForest == true,
	"값 유지"
)
assert(data.Bag.Beach == 4 and data.Bag.CloudForest == 2, "가방 유지")

-- P16: 모르는 최상위 필드는 버린다
local extra = valid()
extra.Legacy = "old"
local cleaned = ProfileSchema.validate(Balance, extra) :: any
assert(cleaned ~= nil and cleaned.Legacy == nil, "P16 모르는 필드 제거")

-- 입력 불변: 결과는 새 표
local input = valid()
local copied = ProfileSchema.validate(Balance, input) :: ProfileSchema.Data
copied.Upgrades.Radius = 9
assert(input.Upgrades.Radius == 3, "검증 결과가 입력과 표를 공유하지 않는다")

-- P3: 손상 데이터
local corruptions: { [string]: (any) -> () } = {
	negativeStardust = function(d)
		d.Stardust = -1
	end,
	stringStardust = function(d)
		d.Stardust = "10"
	end,
	fractionStardust = function(d)
		d.Stardust = 1.5
	end,
	nanStardust = function(d)
		d.Stardust = 0 / 0
	end,
	infStardust = function(d)
		d.Stardust = math.huge
	end,
	unknownAxis = function(d)
		d.Upgrades.Speed = 1
	end,
	levelOverMax = function(d)
		d.Upgrades.Radius = 11
	end,
	unlockNumber = function(d)
		d.UnlockedZones.CloudForest = 1
	end,
	unknownZone = function(d)
		d.UnlockedZones.Nebula = true
	end,
	negativeBag = function(d)
		d.Bag.Beach = -1
	end,
	bagUnknownZone = function(d)
		d.Bag.Nebula = 1
	end,
	missingUpgrades = function(d)
		d.Upgrades = nil
	end,
	upgradesNotTable = function(d)
		d.Upgrades = 5
	end,
	missingVersion = function(d)
		d.Version = nil
	end,
	versionZero = function(d)
		d.Version = 0
	end,
	numericKey = function(d)
		d.Bag[1] = 1
	end,
}
for label, corrupt in corruptions do
	local record = valid()
	corrupt(record)
	local result, why = ProfileSchema.validate(Balance, record)
	assert(result == nil and why == Reason.InvalidData, `P3 {label}: {why}`)
end
for _, raw in { "text", 5, true } :: { any } do
	local result, why = ProfileSchema.validate(Balance, raw)
	assert(result == nil and why == Reason.InvalidData, `P3 표가 아님 {typeof(raw)}`)
end

-- P4: 더 높은 버전
local newer = valid()
newer.Version = 2
local newerResult, newerReason = ProfileSchema.validate(Balance, newer)
assert(newerResult == nil and newerReason == Reason.NewerVersion, "P4 새 버전")
