--!strict

-- 플레이어 행동 판정: 휘두르기, 환전, 업그레이드 구매, 구역 해금 (.claude/harness/plan.md D-S3-5).
-- 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다. 규칙 모듈과 표는 env로 받는다.
-- "현재 데이터 + 입력 → 결과 코드 + 새 데이터 + 수거할 조각". 입력 데이터는 바꾸지 않는다.
-- 반영(저장, 조각 수거)은 호출자(ActionService)가 한다. 저장이 성공한 뒤에만 조각을 수거한다.

export type Position = { X: number, Y: number, Z: number }
export type Shard = { Id: string, Position: Position, Zone: string, Kind: string? }
export type Data = {
	Version: number,
	Stardust: number,
	Upgrades: { [string]: number },
	UnlockedZones: { [string]: boolean },
	Bag: { [string]: number },
	-- 보너스 구역 기록 (Sprint 9). 행동 판정은 바꾸지 않고 그대로 넘긴다.
	Bonus: { [string]: { Found: boolean, LastUsedAt: number } },
	-- 누적 별가루 (Sprint 12). 별가루가 늘어난 만큼만 더한다. 없으면(오래된 테스트 데이터) 지금 별가루로 본다.
	TotalStardust: number,
}
export type Env = {
	Balance: any, -- shared/Config/Balance
	Layout: any, -- shared/Config/WorldLayout
	Economy: any, -- shared/Util/Economy
	Collect: any, -- shared/Util/Collect
}
export type Result = {
	Code: string,
	Data: Data?, -- 바뀐 데이터. 바뀌지 않으면 nil
	Claim: { string }?, -- 수거할 조각 Id (휘두르기 성공 때만)
	SwingAccepted: boolean?, -- 쿨다운을 소모한 휘두르기면 true
	Earned: number?, -- 보너스 섬에서 즉시 얻은 별가루 (Sprint 9)
}

local PlayerActions = {}

-- Economy 사유 코드(InsufficientFunds, MaxLevel, InvalidAxis, InvalidZone, AlreadyUnlocked, InvalidBag 등)도 Code로 그대로 나온다.
PlayerActions.Code = table.freeze({
	Ok = "Ok",
	Cooldown = "Cooldown",
	BagFull = "BagFull",
	NothingInRange = "NothingInRange",
	EmptyBag = "EmptyBag",
	NotAtObservatory = "NotAtObservatory",
	NotLoaded = "NotLoaded",
	NoCharacter = "NoCharacter",
	InvalidArgument = "InvalidArgument",
	InvalidState = "InvalidState",
})

PlayerActions.MAX_NAME_LENGTH = 64

local Code = PlayerActions.Code

local function result(code: string, extra: { [string]: any }?): Result
	local value: Result = { Code = code }
	if extra then
		for key, item in extra do
			(value :: any)[key] = item
		end
	end
	return value
end

local function isName(value: unknown): boolean
	return type(value) == "string" and #value > 0 and #value <= PlayerActions.MAX_NAME_LENGTH
end

local function stat(env: Env, data: Data, axis: string): number?
	return env.Economy.upgradeValue(env.Balance, axis, data.Upgrades[axis] or 0)
end

local function bagTotal(bag: { [string]: number }): number
	local total = 0
	for _, count in bag do
		total += count
	end
	return total
end

local function economyState(data: Data)
	return { Stardust = data.Stardust, Upgrades = data.Upgrades, UnlockedZones = data.UnlockedZones }
end

local function merge(data: Data, state: any, bag: { [string]: number }?): Data
	return {
		Version = data.Version,
		Stardust = state.Stardust,
		Upgrades = table.clone(state.Upgrades),
		UnlockedZones = table.clone(state.UnlockedZones),
		Bag = if bag then bag else table.clone(data.Bag),
		Bonus = data.Bonus, -- 빠뜨리면 다음 저장에서 발견 기록이 사라진다
		-- 누적: 늘어난 별가루만 더한다(환전·보너스 별). 업그레이드·해금으로 줄어든 것은 무시 (Sprint 12 D-S12-1)
		TotalStardust = (data.TotalStardust or data.Stardust)
			+ math.max(state.Stardust - data.Stardust, 0),
	}
end

-- 축 정렬 상자 안(+ 허용 오차)인지
local function isInside(box: any, position: Position, tolerance: number): boolean
	for _, axis in { "X", "Y", "Z" } do
		local half = box.Size[axis] / 2 + tolerance
		if math.abs((position :: any)[axis] - box.Center[axis]) > half then
			return false
		end
	end
	return true
end

-- 휘두르기. context: Now(초), LastSwingAt(없으면 첫 휘두르기), Origin(캐릭터 위치, 없으면 nil), Shards(장부 목록).
-- Bonus가 있으면(보너스 섬 세션, Sprint 9 D-S9-4) 그 별만 잡고, 가방을 거치지 않고 별 하나당 Reward를 별가루에 더한다.
function PlayerActions.swing(
	env: Env,
	data: Data?,
	context: {
		Now: number,
		LastSwingAt: number?,
		Origin: Position?,
		Shards: { Shard },
		Bonus: { Zone: string, Reward: number, Shards: { Shard } }?,
		BagBonus: number?, -- 큰 가방 패스로 더하는 가방 칸 (Sprint 12, 서버 PassService가 정한다)
	}
): Result
	if data == nil then
		return result(Code.NotLoaded)
	elseif type(context.Origin) ~= "table" then
		return result(Code.NoCharacter)
	end
	local cooldown = stat(env, data, "Cooldown")
	local capacity = stat(env, data, "Capacity")
	local extra = context.BagBonus
	if
		capacity
		and type(extra) == "number"
		and extra == extra
		and extra > 0
		and extra ~= math.huge
	then
		capacity += math.floor(extra)
	end
	local radius = stat(env, data, "Radius")
	local catch = stat(env, data, "Catch")
	if cooldown == nil or capacity == nil or radius == nil or catch == nil then
		return result(Code.InvalidState)
	end
	if not env.Collect.canSwing(env.Balance, context.LastSwingAt, context.Now, cooldown) then
		return result(Code.Cooldown)
	end

	local bonus = context.Bonus
	if bonus then
		local picked: { string } = env.Collect.select(env.Balance, {
			Origin = context.Origin,
			Radius = radius,
			MaxCount = catch,
			BagFree = catch,
			UnlockedZones = { [bonus.Zone] = true },
		}, bonus.Shards)
		if #picked == 0 then
			return result(Code.NothingInRange, { SwingAccepted = true })
		end
		local earned = #picked * bonus.Reward
		local state = economyState(data)
		state.Stardust += earned
		return result(Code.Ok, {
			Data = merge(data, state, nil),
			Claim = picked,
			SwingAccepted = true,
			Earned = earned,
		})
	end

	local free = capacity - bagTotal(data.Bag)
	if free <= 0 then
		return result(Code.BagFull, { SwingAccepted = true })
	end
	-- 수집 허용도 장벽·HUD와 같이 진행 단계(순서대로 연속 해금한 구역)까지만 본다 (Sprint 8 평가 #4)
	local reachable: { [string]: boolean } = {}
	local order = env.Economy.zoneOrder(env.Balance)
	for index = 1, env.Economy.progress(env.Balance, data.UnlockedZones) do
		reachable[order[index]] = true
	end
	local picked: { string } = env.Collect.select(env.Balance, {
		Origin = context.Origin,
		Radius = radius,
		MaxCount = catch,
		BagFree = free,
		UnlockedZones = reachable,
	}, context.Shards)
	if #picked == 0 then
		return result(Code.NothingInRange, { SwingAccepted = true })
	end

	-- 유성 조각은 <구역>Meteor 키로 담는다 (Sprint 7 D-S7-1). 가방 용량은 두 종류를 함께 센다.
	local keyOf: { [string]: string } = {}
	for _, shard in context.Shards do
		keyOf[shard.Id] = env.Economy.bagKey(env.Balance, shard.Zone, shard.Kind)
	end
	local bag = table.clone(data.Bag)
	for _, id in picked do
		local key = keyOf[id]
		bag[key] = (bag[key] or 0) + 1
	end
	return result(Code.Ok, {
		Data = merge(data, economyState(data), bag),
		Claim = picked,
		SwingAccepted = true,
	})
end

-- 환전: 캐릭터가 관측소 영역(+ 허용 오차) 안이면 가방 전체를 별가루로 바꾼다.
function PlayerActions.convert(env: Env, data: Data?, origin: Position?): Result
	if data == nil then
		return result(Code.NotLoaded)
	elseif type(origin) ~= "table" then
		return result(Code.NoCharacter)
	elseif not isInside(env.Layout.Observatory, origin, env.Balance.RangeTolerance) then
		return result(Code.NotAtObservatory)
	end
	local conversion, reason = env.Economy.convert(env.Balance, data.Bag)
	if conversion == nil then
		return result(reason or Code.InvalidState)
	elseif conversion.Earned == 0 then
		return result(Code.EmptyBag)
	end
	local state = economyState(data)
	state.Stardust = data.Stardust + conversion.Earned
	return result(Code.Ok, { Data = merge(data, state, {}) })
end

-- 업그레이드 구매. axis는 클라이언트가 보낸 값이라 무엇이든 올 수 있다.
function PlayerActions.buyUpgrade(env: Env, data: Data?, axis: unknown): Result
	if data == nil then
		return result(Code.NotLoaded)
	elseif not isName(axis) then
		return result(Code.InvalidArgument)
	end
	local state, reason = env.Economy.buyUpgrade(env.Balance, economyState(data), axis)
	if state == nil then
		return result(reason or Code.InvalidState)
	end
	return result(Code.Ok, { Data = merge(data, state) })
end

-- 구역 해금. zone은 클라이언트가 보낸 값이라 무엇이든 올 수 있다.
function PlayerActions.unlockZone(env: Env, data: Data?, zone: unknown): Result
	if data == nil then
		return result(Code.NotLoaded)
	elseif not isName(zone) then
		return result(Code.InvalidArgument)
	end
	local state, reason = env.Economy.unlockZone(env.Balance, economyState(data), zone)
	if state == nil then
		return result(reason or Code.InvalidState)
	end
	return result(Code.Ok, { Data = merge(data, state) })
end

return table.freeze(PlayerActions)
