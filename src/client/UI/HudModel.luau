--!strict

-- 화면 모델: 서버 스냅샷 → HUD·상점·해금 프롬프트에 보여줄 값 (.claude/harness/plan.md Sprint 5 D-S5-4).
-- 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다. Balance, Economy, UiText는 env로 받는다.
-- 모든 값은 표시용이다. 구매할 수 있는지, 얼마인지는 서버가 정한다.
-- 화면 문구(영어, spec D13): 서버와 함께 쓰는 것(구역 이름, 프롬프트)은 shared/Config/UiText, 나머지는 여기 한곳에 둔다.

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
export type Unlock = {
	Visible: boolean,
	Zone: string?,
	Text: string,
	PromptText: string, -- 장벽 프롬프트 ObjectText (ActionText "Unlock"과 겹치지 않게)
	Affordable: boolean,
	HintText: string,
}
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
	Stardust = "Stardust",
	Bag = "Bag",
	BagFull = "Bag full — return to the Observatory",
	Shop = "Shop",
	Max = "MAX",
	Buy = "Buy",
})

local function isCount(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value ~= math.huge
		and (value :: number) >= 0
		and (value :: number) % 1 == 0
end

-- 정수 천 단위 쉼표: 1234567 → "1,234,567". 음수나 수가 아니면 "0".
function HudModel.formatNumber(value: unknown): string
	if type(value) ~= "number" or value ~= value or value < 0 then
		return "0"
	end
	if value == math.huge then
		return "∞"
	end
	local digits = string.format("%.0f", math.floor(value))
	local result = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if string.sub(result, 1, 1) == "," then
		result = string.sub(result, 2)
	end
	return result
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
		Bag = countMap(raw.Bag, env.Balance.Zones),
	}
end

local function formatEffect(axis: string, value: number): string
	if axis == "Radius" then
		return `{HudModel.formatNumber(value)} studs`
	elseif axis == "Cooldown" then
		return string.format("%.2fs", value)
	end
	return HudModel.formatNumber(value)
end

local function shopRow(env: Env, state: Snapshot, axis: string): ShopRow
	local rule = env.Balance.Upgrades[axis]
	local level = math.min(state.Upgrades[axis] or 0, rule.MaxLevel)
	local current = env.Economy.upgradeValue(env.Balance, axis, level) or 0
	local isMax = level >= rule.MaxLevel
	local cost = if isMax then nil else env.Economy.upgradeCost(env.Balance, axis, level)
	local effect = if isMax
		then `{formatEffect(axis, current)} ({HudModel.Text.Max})`
		else `{formatEffect(axis, current)} → {formatEffect(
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
			then `{HudModel.formatNumber(cost)} {HudModel.Text.Stardust}`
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
			Text = "",
			PromptText = "",
			Affordable = false,
			HintText = "",
		}
	end
	local cost = env.Balance.Zones[zone].UnlockCost
	local name = env.Text.ZoneNames[zone] or zone
	local missing = cost - state.Stardust
	local hint = if missing <= 0
		then "Ready to unlock"
		else `Need {HudModel.formatNumber(missing)} more {HudModel.Text.Stardust}`
	return {
		Visible = true,
		Zone = zone,
		PromptText = `{name} — {HudModel.formatNumber(cost)} {HudModel.Text.Stardust} · {hint}`,
		Text = `Unlock {name} — {HudModel.formatNumber(cost)} {HudModel.Text.Stardust}`,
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
		StardustText = HudModel.formatNumber(state.Stardust),
		BagCount = count,
		BagCapacity = capacity,
		BagText = `{HudModel.formatNumber(count)}/{HudModel.formatNumber(capacity)}`,
		BagFull = count >= capacity,
		Shop = shop,
		Unlock = unlockModel(env, state),
	}
end

local NOTICES: { [string]: Notice } = {
	BagFull = { Text = HudModel.Text.BagFull, Kind = "warn" },
	NotAtObservatory = { Text = "Stand inside the Observatory to convert", Kind = "warn" },
	EmptyBag = { Text = "Your bag is empty", Kind = "info" },
	InsufficientFunds = { Text = "Not enough Stardust", Kind = "warn" },
	MaxLevel = { Text = "Already at max level", Kind = "info" },
	AlreadyUnlocked = { Text = "Already unlocked", Kind = "info" },
	NotLoaded = { Text = "Loading your save…", Kind = "info" },
}
local QUIET = table.freeze({ NothingInRange = true, NoCharacter = true, Cooldown = true })

-- 행동 결과 → 화면 알림. 알릴 것이 없으면 nil.
function HudModel.notice(remote: unknown, code: unknown, gained: unknown): Notice?
	if type(code) ~= "string" or QUIET[code] then
		return nil
	end
	local amount = if isCount(gained) then gained :: number else 0
	if code == "Ok" then
		if remote == "Swing" then
			return if amount > 0
				then { Text = `+{HudModel.formatNumber(amount)}`, Kind = "gain" }
				else nil
		elseif remote == "Convert" then
			return {
				Text = `+{HudModel.formatNumber(amount)} {HudModel.Text.Stardust}`,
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
