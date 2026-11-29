--!strict

-- 숨은 보너스 구역 규칙 (.claude/harness/plan.md Sprint 9 D-S9-2). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 포털을 쓸 수 있는가(도달 가능, 재사용 간격, 이미 섬 안), 들어갈 때의 새 데이터(첫 발견 보상, 마지막 사용 시각),
-- 보너스 별 보상과 배치를 정한다. 밸런스와 Economy는 인자로 받는다. 입력 데이터는 바꾸지 않는다.

export type Point = { X: number, Y: number, Z: number }
export type BonusShard = { Id: string, Position: Point, Zone: string }
export type Check = {
	Ok: boolean,
	Reason: string?,
	Remaining: number?, -- 재사용까지 남은 초 (Recharging일 때)
	FirstFind: boolean,
}

local BonusRules = {}

BonusRules.Reason = table.freeze({
	InvalidZone = "InvalidZone",
	Unreachable = "PortalUnreachable", -- 아직 그 구역에 갈 수 없다 (진행 단계)
	Recharging = "PortalRecharging",
	AlreadyInside = "AlreadyInBonus",
})

local Reason = BonusRules.Reason

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- zone 포털을 now(서버 os.time 초)에 쓸 수 있는가. inside는 이미 섬에 있는지.
-- 시각이 이상하면(유한하지 않거나 마지막 사용보다 이전) 재사용 간격 전체가 남은 것으로 본다(악용 방지).
function BonusRules.check(
	balance: any,
	economy: any,
	data: any,
	zone: unknown,
	now: unknown,
	inside: boolean
): Check
	if type(zone) ~= "string" or balance.Zones[zone] == nil then
		return { Ok = false, Reason = Reason.InvalidZone, FirstFind = false }
	end
	if inside then
		return { Ok = false, Reason = Reason.AlreadyInside, FirstFind = false }
	end
	local order = economy.zoneOrder(balance)
	local reachable = economy.progress(balance, data.UnlockedZones)
	if table.find(order, zone) > reachable then
		return { Ok = false, Reason = Reason.Unreachable, FirstFind = false }
	end
	local entry = data.Bonus and data.Bonus[zone]
	if entry == nil or not entry.Found then
		return { Ok = true, FirstFind = true }
	end
	local cooldown = balance.Bonus.Cooldown
	if not isFinite(now) or (now :: number) < entry.LastUsedAt then
		return { Ok = false, Reason = Reason.Recharging, Remaining = cooldown, FirstFind = false }
	end
	local elapsed = (now :: number) - entry.LastUsedAt
	if elapsed < cooldown then
		return {
			Ok = false,
			Reason = Reason.Recharging,
			Remaining = cooldown - elapsed,
			FirstFind = false,
		}
	end
	return { Ok = true, FirstFind = false }
end

function BonusRules.discoveryReward(balance: any, zone: string): number
	return balance.Zones[zone].Value * balance.Bonus.DiscoveryMultiplier
end

function BonusRules.starReward(balance: any, zone: string): number
	return balance.Zones[zone].Value * balance.Bonus.ValueMultiplier
end

-- 들어갈 때 저장할 새 데이터와 첫 발견 보상. check가 Ok일 때만 부른다.
function BonusRules.enter(
	balance: any,
	data: any,
	zone: string,
	now: number,
	firstFind: boolean
): (any, number)
	local reward = if firstFind then BonusRules.discoveryReward(balance, zone) else 0
	local bonus = {}
	for key, entry in data.Bonus or {} do
		bonus[key] = { Found = entry.Found, LastUsedAt = entry.LastUsedAt }
	end
	bonus[zone] = { Found = true, LastUsedAt = now }
	local nextData = table.clone(data)
	nextData.Stardust = data.Stardust + reward
	-- 첫 발견 보상도 번 별가루다: 누적에 더한다 (Sprint 12 D-S12-1, PlayerActions.merge와 같은 규칙)
	nextData.TotalStardust = (data.TotalStardust or data.Stardust) + reward
	nextData.Bonus = bonus
	return nextData, reward
end

-- 섬 스폰 영역 안에 보너스 별 count개. random은 [0, 1] 난수. 잘못된 count는 balance.Bonus.Count를 쓴다.
function BonusRules.layout(
	balance: any,
	area: { Center: Point, Size: Point },
	zone: string,
	count: unknown,
	prefix: string,
	random: () -> number
): { BonusShard }
	local amount = if isFinite(count) and (count :: number) >= 1
		then math.floor(count :: number)
		else balance.Bonus.Count
	local result = {}
	for index = 1, amount do
		local function along(axis: string): number
			local r = math.clamp(random(), 0, 1)
			return (area.Center :: any)[axis] + ((area.Size :: any)[axis] / 2) * (r * 2 - 1)
		end
		table.insert(result, {
			Id = `{prefix}-{index}`,
			Position = { X = along("X"), Y = area.Center.Y, Z = along("Z") },
			Zone = zone,
		})
	end
	return result
end

return table.freeze(BonusRules)
