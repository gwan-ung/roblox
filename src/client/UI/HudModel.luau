--!strict

-- 화면 모델: 서버 스냅샷 → HUD·상점·해금 프롬프트에 보여줄 값 (.claude/harness/plan.md Sprint 5 D-S5-4).
-- 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다. Balance, Economy, UiText는 env로 받는다.
-- 모든 값은 표시용이다. 구매할 수 있는지, 얼마인지는 서버가 정한다.
-- 화면 문구(영어, spec D13): 서버와 함께 쓰는 것(구역 이름, 프롬프트, "Stardust", 숫자 포맷)은 env.Text(UiText),
-- 나머지는 여기 한곳에 둔다.

export type Env = { Balance: any, Economy: any, Text: any }
export type Snapshot = {
	Stardust: number,
	Upgrades: { [string]: number },
	UnlockedZones: { [string]: boolean },
	Bag: { [string]: number },
}
export type ShopRow = {
	Axis: string,
	Label: string,
	Level: number,
	MaxLevel: number,
	IsMax: boolean,
	EffectText: string,
	Cost: number?,
	CostText: string,
	CanBuy: boolean,
}
-- Cost는 CostText의 원값(MAX면 nil)이다. 화면은 CostText를 쓰고, spec이 가격 계산을 Cost로 직접 검증한다.
-- 화면은 Visible, Zone, PromptText를 쓴다. Affordable, HintText는 PromptText의 재료이고 spec이 직접 검증한다.
export type Unlock = {
	Visible: boolean,
	Zone: string?,
	PromptText: string, -- 장벽 프롬프트 ObjectText (ActionText "Unlock"과 겹치지 않게)
	Affordable: boolean,
	HintText: string,
}
-- 화면은 *Text, BagFull, Shop, Unlock을 쓴다. Stardust, BagCount, BagCapacity는 그 문자열의 원값이고 spec이 직접 검증한다.
export type Model = {
	Stardust: number,
	StardustText: string,
	BagCount: number,
	BagCapacity: number,
	BagText: string,
	BagFull: boolean,
	Shop: { ShopRow },
	Unlock: Unlock,
}
export type Notice = { Text: string, Kind: string } -- Kind: gain | info | warn | error

local HudModel = {}

HudModel.AXES = table.freeze({ "Radius", "Cooldown", "Catch", "Capacity" })

local LABELS = table.freeze({
	Radius = "Net Radius",
	Cooldown = "Swing Speed",
	Catch = "Catch per Swing",
	Capacity = "Bag Capacity",
})

HudModel.Text = table.freeze({
	Bag = "Bag",
	BagFull = "Bag full — return to the Observatory",
	Shop = "Shop",
	Max = "MAX",
	Buy = "Buy",
	Close = "×",
	Loading = "Loading your save…",
})

local function isCount(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value ~= math.huge
		and (value :: number) >= 0
		and (value :: number) % 1 == 0
end

local function countMap(source: unknown, allowed: { [string]: any }): { [string]: number }
	local result = {}
	if type(source) == "table" then
		for key, value in source :: { [unknown]: unknown } do
			if type(key) == "string" and allowed[key] ~= nil and isCount(value) then
				result[key] = value :: number
			end
		end
	end
	return result
end

-- 가방은 구역 키와 유성 키(<구역>Meteor, Sprint 7)를 함께 센다. 모르는 키는 무시한다.
local function bagMap(env: Env, source: unknown): { [string]: number }
	local result = {}
	if type(source) == "table" then
		for key, value in source :: { [unknown]: unknown } do
			if env.Economy.bagValue(env.Balance, key) ~= nil and isCount(value) then
				result[key :: string] = value :: number
			end
		end
	end
	return result
end

-- 잘못된 스냅샷(nil, 필드 누락, 잘못된 타입)은 그 필드를 기본값으로 둔다.
function HudModel.sanitize(env: Env, snapshot: unknown): Snapshot
	local raw = if type(snapshot) == "table" then snapshot :: any else {}
	local unlocked = {}
	if type(raw.UnlockedZones) == "table" then
		for zone, value in raw.UnlockedZones do
			if type(zone) == "string" and value == true then
				unlocked[zone] = true
			end
		end
	end
	return {
		Stardust = if isCount(raw.Stardust) then raw.Stardust else 0,
		Upgrades = countMap(raw.Upgrades, env.Balance.Upgrades),
		UnlockedZones = unlocked,
		Bag = bagMap(env, raw.Bag),
	}
end

local function formatEffect(env: Env, axis: string, value: number): string
	if axis == "Radius" then
		return `{env.Text.formatNumber(value)} studs`
	elseif axis == "Cooldown" then
		return string.format("%.2fs", value)
	end
	return env.Text.formatNumber(value)
end

local function shopRow(env: Env, state: Snapshot, axis: string): ShopRow
	local rule = env.Balance.Upgrades[axis]
	local level = math.min(state.Upgrades[axis] or 0, rule.MaxLevel)
	local current = env.Economy.upgradeValue(env.Balance, axis, level) or 0
	local isMax = level >= rule.MaxLevel
	local cost = if isMax then nil else env.Economy.upgradeCost(env.Balance, axis, level)
	local effect = if isMax
		then `{formatEffect(env, axis, current)} ({HudModel.Text.Max})`
		else `{formatEffect(env, axis, current)} → {formatEffect(
			env,
			axis,
			env.Economy.upgradeValue(env.Balance, axis, level + 1) or current
		)}`
	return {
		Axis = axis,
		Label = LABELS[axis] or axis,
		Level = level,
		MaxLevel = rule.MaxLevel,
		IsMax = isMax,
		EffectText = effect,
		Cost = cost,
		CostText = if cost
			then `{env.Text.formatNumber(cost)} {env.Text.Stardust}`
			else HudModel.Text.Max,
		CanBuy = cost ~= nil and state.Stardust >= cost,
	}
end

-- 해금이 필요한 첫 구역 (시작 구역이 아닌 구역, 이름순)
local function lockedZone(env: Env, state: Snapshot): string?
	local zones = {}
	for zone in env.Balance.Zones do
		if zone ~= env.Balance.StartZone then
			table.insert(zones, zone)
		end
	end
	table.sort(zones)
	for _, zone in zones do
		if not state.UnlockedZones[zone] then
			return zone
		end
	end
	return nil
end

local function unlockModel(env: Env, state: Snapshot): Unlock
	local zone = lockedZone(env, state)
	if zone == nil then
		return {
			Visible = false,
			Zone = nil,
			PromptText = "",
			Affordable = false,
			HintText = "",
		}
	end
	local cost = env.Balance.Zones[zone].UnlockCost
	local name = env.Text.ZoneNames[zone] or zone
	local missing = cost - state.Stardust
	local hint = if missing <= 0
		then `Enough {env.Text.Stardust}`
		else `Need {env.Text.formatNumber(missing)} more {env.Text.Stardust}`
	return {
		Visible = true,
		Zone = zone,
		PromptText = `{env.Text.unlockObject(name, cost)} · {hint}`,
		Affordable = missing <= 0,
		HintText = hint,
	}
end

function HudModel.build(env: Env, snapshot: unknown): Model
	local state = HudModel.sanitize(env, snapshot)
	local capacityLevel =
		math.min(state.Upgrades.Capacity or 0, env.Balance.Upgrades.Capacity.MaxLevel)
	local capacity = env.Economy.upgradeValue(env.Balance, "Capacity", capacityLevel)
		or env.Balance.Upgrades.Capacity.Base
	local count = 0
	for _, amount in state.Bag do
		count += amount
	end
	local shop = {}
	for _, axis in HudModel.AXES do
		table.insert(shop, shopRow(env, state, axis))
	end
	return {
		Stardust = state.Stardust,
		StardustText = env.Text.formatNumber(state.Stardust),
		BagCount = count,
		BagCapacity = capacity,
		BagText = `{env.Text.formatNumber(count)}/{env.Text.formatNumber(capacity)}`,
		BagFull = count >= capacity,
		Shop = shop,
		Unlock = unlockModel(env, state),
	}
end

local NOTICES: { [string]: Notice } = {
	BagFull = { Text = HudModel.Text.BagFull, Kind = "warn" },
	NotAtObservatory = { Text = "Stand inside the Observatory to convert", Kind = "warn" },
	EmptyBag = { Text = "Your bag is empty", Kind = "info" },
	MaxLevel = { Text = "Already at max level", Kind = "info" },
	AlreadyUnlocked = { Text = "Already unlocked", Kind = "info" },
	NotLoaded = { Text = HudModel.Text.Loading, Kind = "info" },
}
local QUIET = table.freeze({ NothingInRange = true, NoCharacter = true, Cooldown = true })

-- 행동 결과 → 화면 알림. 알릴 것이 없으면 nil.
function HudModel.notice(env: Env, remote: unknown, code: unknown, gained: unknown): Notice?
	if type(code) ~= "string" or QUIET[code] then
		return nil
	end
	if code == "InsufficientFunds" then
		return { Text = `Not enough {env.Text.Stardust}`, Kind = "warn" }
	end
	local amount = if isCount(gained) then gained :: number else 0
	if code == "Ok" then
		if remote == "Swing" then
			return if amount > 0
				then { Text = `+{env.Text.formatNumber(amount)}`, Kind = "gain" }
				else nil
		elseif remote == "Convert" then
			return {
				Text = `+{env.Text.formatNumber(amount)} {env.Text.Stardust}`,
				Kind = "gain",
			}
		elseif remote == "BuyUpgrade" then
			return { Text = "Upgrade purchased!", Kind = "info" }
		elseif remote == "UnlockZone" then
			return { Text = "New zone unlocked!", Kind = "info" }
		end
		return nil
	end
	return NOTICES[code] or { Text = "Something went wrong. Try again.", Kind = "error" }
end

return table.freeze(HudModel)
