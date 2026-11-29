--!strict

-- 플레이어 저장 데이터 스키마 (버전 1). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 축과 구역 이름은 인자로 받은 밸런스(shared/Config/Balance)에 있는 것만 허용한다.
-- 가방 키는 구역 이름과, 유성 조각 키(구역 이름 + Shower.BagSuffix, Sprint 7 D-S7-1)다. 저장 형식은 그대로다.
-- 손상된 데이터는 고치지 않고 실패로 돌려준다 (.claude/harness/plan.md D-S2-3).

export type Data = {
	Version: number,
	Stardust: number,
	Upgrades: { [string]: number },
	UnlockedZones: { [string]: boolean },
	Bag: { [string]: number },
	Bonus: { [string]: { Found: boolean, LastUsedAt: number } }, -- 숨은 보너스 구역 기록 (Sprint 9)
	TotalStardust: number, -- 누적 별가루: 지금까지 번 총량, 줄지 않는다 (Sprint 12)
}
-- shared/Config/Balance와 같은 모양 (Luau 표 타입은 필드가 정확히 맞아야 넘길 수 있다).
export type Names = {
	Upgrades: { [string]: { Base: number, PerLevel: number, MaxLevel: number } },
	Zones: {
		[string]: {
			Value: number,
			RespawnSeconds: number,
			MaxActive: number,
			UnlockCost: number,
			Order: number,
		},
	},
	Shower: any, -- Balance.Shower (BagSuffix). 없으면 유성 가방 키를 허용하지 않는다
}

local ProfileSchema = {}

ProfileSchema.VERSION = 1

ProfileSchema.Reason = table.freeze({
	InvalidData = "InvalidData",
	NewerVersion = "NewerVersion",
})

local Reason = ProfileSchema.Reason

local function isCount(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value ~= math.huge
		and (value :: number) >= 0
		and (value :: number) % 1 == 0
end

-- 첫 접속 기본값: 별가루 0, 업그레이드 전부 Lv0(빈 표), 해금 없음, 빈 가방.
function ProfileSchema.defaults(): Data
	return {
		Version = ProfileSchema.VERSION,
		Stardust = 0,
		Upgrades = {},
		UnlockedZones = {},
		Bag = {},
		Bonus = {},
		TotalStardust = 0,
	}
end

-- 키와 값을 검사하며 새 표로 복사한다. 하나라도 틀리면 nil.
local function copyMap(
	source: unknown,
	allowed: { [string]: any },
	check: (unknown, any) -> boolean
): { [string]: any }?
	if type(source) ~= "table" then
		return nil
	end
	local result = {}
	for key, value in source :: { [unknown]: unknown } do
		if type(key) ~= "string" or allowed[key] == nil or not check(value, allowed[key]) then
			return nil
		end
		result[key] = value
	end
	return result
end

local function isLevel(value: unknown, rule: any): boolean
	return isCount(value) and (value :: number) <= rule.MaxLevel
end

local function isBoolean(value: unknown): boolean
	return type(value) == "boolean"
end

local function isBagCount(value: unknown): boolean
	return isCount(value)
end

local function bagKeys(names: Names): { [string]: boolean }
	local keys = {}
	for zone in names.Zones do
		keys[zone] = true
		if names.Shower then
			keys[zone .. names.Shower.BagSuffix] = true
		end
	end
	return keys
end

-- 보너스 기록 하나: { Found = boolean, LastUsedAt = 0 이상 유한한 수 }. 다른 키는 버린다.
local function isBonusEntry(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	local entry = value :: any
	local at = entry.LastUsedAt
	return type(entry.Found) == "boolean"
		and type(at) == "number"
		and at == at
		and at >= 0
		and at ~= math.huge
end

-- Bonus 필드가 없는 기존 프로필은 빈 표로 본다 (Sprint 9, 마이그레이션 없음)
local function copyBonus(names: Names, source: unknown): { [string]: any }?
	if source == nil then
		return {}
	end
	local copied = copyMap(source, names.Zones, isBonusEntry)
	if copied == nil then
		return nil
	end
	local result = {}
	for zone, entry in copied do
		result[zone] = { Found = entry.Found, LastUsedAt = entry.LastUsedAt }
	end
	return result
end

-- 저장된 값을 검사해 스키마에 있는 필드만 담은 새 표를 돌려준다. 실패하면 (nil, 사유).
-- restore: TotalStardust가 없는 기존 프로필의 누적 값을 검증된 데이터로 계산한다(Sprint 12 R2, Earnings.restore).
-- 주지 않으면 지금 별가루로 채운다.
function ProfileSchema.validate(
	names: Names,
	raw: unknown,
	restore: ((any) -> number)?
): (Data?, string?)
	if type(raw) ~= "table" then
		return nil, Reason.InvalidData
	end
	local record = raw :: any
	local version = record.Version
	if not isCount(version) or version < 1 then
		return nil, Reason.InvalidData
	end
	if version > ProfileSchema.VERSION then
		return nil, Reason.NewerVersion
	end
	if not isCount(record.Stardust) then
		return nil, Reason.InvalidData
	end
	local upgrades = copyMap(record.Upgrades, names.Upgrades, isLevel)
	local unlocked = copyMap(record.UnlockedZones, names.Zones, isBoolean)
	local bag = copyMap(record.Bag, bagKeys(names), isBagCount)
	local bonus = copyBonus(names, record.Bonus)
	if upgrades == nil or unlocked == nil or bag == nil or bonus == nil then
		return nil, Reason.InvalidData
	end
	local data: Data = {
		Version = ProfileSchema.VERSION,
		Stardust = record.Stardust,
		Upgrades = upgrades,
		UnlockedZones = unlocked,
		Bag = bag,
		Bonus = bonus :: any,
		TotalStardust = 0,
	}
	local total = record.TotalStardust
	if total == nil then
		-- 기존 프로필: 한 번 되살린다. 다음 저장부터 이 값이 남는다 (마이그레이션 함수 없음)
		total = if restore then restore(data) else record.Stardust
	end
	if not isCount(total) then
		return nil, Reason.InvalidData
	end
	data.TotalStardust = total :: number
	return data, nil
end

return table.freeze(ProfileSchema)
