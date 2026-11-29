--!strict

-- 업그레이드·환전·구역 해금 계산. 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 밸런스 값은 인자로 받는다 (shared/Config/Balance). 입력 테이블은 바꾸지 않고 새 테이블을 돌려준다.
-- 실패는 (nil, 사유 코드)로 돌려주고 오류를 던지지 않는다. 사유 코드는 Economy.Reason에 있다.

export type UpgradeRule = { Base: number, PerLevel: number, MaxLevel: number }
export type ZoneRule = {
	Value: number,
	RespawnSeconds: number,
	MaxActive: number,
	UnlockCost: number,
	Order: number,
}
export type Balance = {
	Price: { Base: number, Growth: number },
	Upgrades: { [string]: UpgradeRule },
	Zones: { [string]: ZoneRule },
	StartZone: string,
	MinCooldown: number,
	Shower: any, -- Balance.Shower (ValueMultiplier, BagSuffix). 없으면 유성 가방 키를 모른다
}
export type State = {
	Stardust: number,
	Upgrades: { [string]: number },
	UnlockedZones: { [string]: boolean },
}
export type Bag = { [string]: number }
export type Conversion = { Earned: number, Bag: Bag }

local Economy = {}

Economy.Reason = table.freeze({
	InvalidAxis = "InvalidAxis",
	InvalidLevel = "InvalidLevel",
	MaxLevel = "MaxLevel",
	InsufficientFunds = "InsufficientFunds",
	InvalidState = "InvalidState",
	InvalidBag = "InvalidBag",
	InvalidZone = "InvalidZone",
	AlreadyUnlocked = "AlreadyUnlocked",
	PreviousZoneLocked = "PreviousZoneLocked", -- 이전 순서의 구역을 아직 해금하지 않았다 (Sprint 8)
})

local Reason = Economy.Reason

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isCount(value: unknown): boolean
	return isFinite(value) and (value :: number) >= 0 and (value :: number) % 1 == 0
end

-- 축 이름이 유효하면 규칙을 돌려준다.
local function ruleFor(balance: Balance, axis: unknown): UpgradeRule?
	if type(axis) ~= "string" then
		return nil
	end
	return balance.Upgrades[axis]
end

local function isLevel(rule: UpgradeRule, level: unknown): boolean
	return isCount(level) and (level :: number) <= rule.MaxLevel
end

-- 축과 레벨의 효과 값. 잘못된 축이나 레벨이면 nil.
function Economy.upgradeValue(balance: Balance, axis: unknown, level: unknown): number?
	local rule = ruleFor(balance, axis)
	if rule == nil or not isLevel(rule, level) then
		return nil
	end
	local value = rule.Base + rule.PerLevel * (level :: number)
	if axis == "Cooldown" then
		value = math.max(value, balance.MinCooldown)
	end
	return value
end

-- 현재 레벨에서 다음 레벨로 올리는 가격. 최대 레벨이거나 잘못된 입력이면 nil.
function Economy.upgradeCost(balance: Balance, axis: unknown, level: unknown): number?
	local rule = ruleFor(balance, axis)
	if rule == nil or not isLevel(rule, level) or (level :: number) >= rule.MaxLevel then
		return nil
	end
	return math.floor(balance.Price.Base * balance.Price.Growth ^ (level :: number))
end

local function isState(state: unknown): boolean
	if type(state) ~= "table" then
		return false
	end
	local candidate = state :: any
	if not isCount(candidate.Stardust) or type(candidate.Upgrades) ~= "table" then
		return false
	end
	if type(candidate.UnlockedZones) ~= "table" then
		return false
	end
	-- 해금 표시는 true/false만 허용한다. 1 같은 값을 미해금으로 보고 다시 과금하는 일을 막는다.
	for zone, unlocked in candidate.UnlockedZones do
		if type(zone) ~= "string" or type(unlocked) ~= "boolean" then
			return false
		end
	end
	return true
end

local function withChanges(state: State, stardust: number): State
	return {
		Stardust = stardust,
		Upgrades = table.clone(state.Upgrades),
		UnlockedZones = table.clone(state.UnlockedZones),
	}
end

-- 업그레이드 한 단계 구매. 성공하면 (새 상태, nil), 실패하면 (nil, 사유).
function Economy.buyUpgrade(balance: Balance, state: State, axis: unknown): (State?, string?)
	if not isState(state) then
		return nil, Reason.InvalidState
	end
	local rule = ruleFor(balance, axis)
	if rule == nil then
		return nil, Reason.InvalidAxis
	end
	local level = state.Upgrades[axis :: string] or 0
	if not isLevel(rule, level) then
		return nil, Reason.InvalidLevel
	end
	if level >= rule.MaxLevel then
		return nil, Reason.MaxLevel
	end
	local cost = Economy.upgradeCost(balance, axis, level) :: number
	if state.Stardust < cost then
		return nil, Reason.InsufficientFunds
	end
	local nextState = withChanges(state, state.Stardust - cost)
	nextState.Upgrades[axis :: string] = level + 1
	return nextState, nil
end

Economy.Kind = table.freeze({ Normal = "Normal", Meteor = "Meteor" })

-- 가방 키 (Sprint 7 D-S7-1): 평소 조각은 구역 이름, 유성 조각은 구역 이름 + Shower.BagSuffix.
function Economy.bagKey(balance: Balance, zone: string, kind: string?): string
	if kind == Economy.Kind.Meteor and balance.Shower then
		return zone .. balance.Shower.BagSuffix
	end
	return zone
end

-- 가방 키 하나에 든 조각 1개의 가치. 모르는 키면 nil.
function Economy.bagValue(balance: Balance, key: unknown): number?
	if type(key) ~= "string" then
		return nil
	end
	local rule = balance.Zones[key]
	if rule then
		return rule.Value
	end
	local shower = balance.Shower
	local suffix = if shower then shower.BagSuffix else ""
	if shower == nil or #key <= #suffix or string.sub(key, -#suffix) ~= suffix then
		return nil
	end
	local zoneRule = balance.Zones[string.sub(key, 1, #key - #suffix)]
	return if zoneRule then zoneRule.Value * shower.ValueMultiplier else nil
end

-- 가방 전체를 별가루로 바꾼다. 성공하면 ({ Earned, Bag = 빈 가방 }, nil).
function Economy.convert(balance: Balance, bag: Bag): (Conversion?, string?)
	if type(bag) ~= "table" then
		return nil, Reason.InvalidBag
	end
	local earned = 0
	for key, count in bag :: { [unknown]: unknown } do
		local value = Economy.bagValue(balance, key)
		if value == nil or not isCount(count) then
			return nil, Reason.InvalidBag
		end
		earned += value * (count :: number)
	end
	-- 별가루는 유한한 정수 재화다. 비정상적으로 큰 가방이 inf를 만들면 거부한다.
	if not isCount(earned) then
		return nil, Reason.InvalidBag
	end
	return { Earned = earned, Bag = {} }, nil
end

-- 시작 구역은 항상 해금된 것으로 본다.
function Economy.isUnlocked(
	balance: Balance,
	unlockedZones: { [string]: boolean },
	zone: string
): boolean
	return zone == balance.StartZone or unlockedZones[zone] == true
end

-- 해금 순서(Order)대로 정렬한 구역 이름 목록. Order가 같으면 이름순 (Sprint 8 D-S8-1).
function Economy.zoneOrder(balance: Balance): { string }
	local zones = {}
	for zone in balance.Zones do
		table.insert(zones, zone)
	end
	table.sort(zones, function(a: string, b: string): boolean
		local orderA, orderB = balance.Zones[a].Order, balance.Zones[b].Order
		if orderA ~= orderB then
			return orderA < orderB
		end
		return a < b
	end)
	return zones
end

-- 진행 단계: 시작 구역부터 순서대로 빈틈없이 해금한 구역 수 (최소 1). 순서에 어긋난 해금은 세지 않는다.
function Economy.progress(balance: Balance, unlockedZones: { [string]: boolean }): number
	local level = 1
	for index, zone in Economy.zoneOrder(balance) do
		if not Economy.isUnlocked(balance, unlockedZones, zone) then
			break
		end
		level = index
	end
	return level
end

-- 다음에 해금할 구역 (진행 단계 바로 다음). 모두 해금했으면 nil.
function Economy.nextLockedZone(balance: Balance, unlockedZones: { [string]: boolean }): string?
	local order = Economy.zoneOrder(balance)
	return order[Economy.progress(balance, unlockedZones) + 1]
end

-- 구역 해금 구매. 성공하면 (새 상태, nil), 실패하면 (nil, 사유).
-- 진행 단계 바로 다음 구역만 해금할 수 있다(이전 구역이 잠겨 있으면 PreviousZoneLocked).
function Economy.unlockZone(balance: Balance, state: State, zone: unknown): (State?, string?)
	if not isState(state) then
		return nil, Reason.InvalidState
	end
	local rule = if type(zone) == "string" then balance.Zones[zone] else nil
	if rule == nil then
		return nil, Reason.InvalidZone
	end
	if Economy.isUnlocked(balance, state.UnlockedZones, zone :: string) then
		return nil, Reason.AlreadyUnlocked
	end
	if Economy.nextLockedZone(balance, state.UnlockedZones) ~= zone then
		return nil, Reason.PreviousZoneLocked
	end
	if state.Stardust < rule.UnlockCost then
		return nil, Reason.InsufficientFunds
	end
	local nextState = withChanges(state, state.Stardust - rule.UnlockCost)
	nextState.UnlockedZones[zone :: string] = true
	return nextState, nil
end

return table.freeze(Economy)
