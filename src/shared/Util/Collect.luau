--!strict

-- 휘두르기 쿨다운 판정과 수집 대상 선택. 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 위치는 { X, Y, Z } 테이블로 받는다. Roblox Vector3는 호출하는 Service가 테이블로 바꿔 넘긴다
-- (Luau 타입상 Vector3는 이 테이블 타입으로 인정되지 않는다). 잘못된 입력은 오류 대신 "수집 없음"으로 처리한다.
-- 이 모듈은 고르기만 한다. 조각을 실제로 없애고 두 플레이어의 중복 획득을 막는 일은 서버 Service가 한다.

export type Position = { X: number, Y: number, Z: number }
export type Shard = { Id: string, Position: Position, Zone: string }
export type Rules = { RangeTolerance: number, StartZone: string, MinCooldown: number }
export type Query = {
	Origin: Position,
	Radius: number,
	MaxCount: number,
	BagFree: number,
	UnlockedZones: { [string]: boolean },
}

local Collect = {}

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isPosition(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	local position = value :: any
	return isFinite(position.X) and isFinite(position.Y) and isFinite(position.Z)
end

-- 마지막으로 휘두른 시각(없으면 첫 휘두르기)과 현재 시각으로 쿨다운이 지났는지 판정한다.
-- 넘겨받은 쿨다운이 rules.MinCooldown보다 짧으면(0, 음수 포함) 하한을 적용한다.
function Collect.canSwing(
	rules: Rules,
	lastSwingAt: number?,
	now: number,
	cooldown: number
): boolean
	if not isFinite(now) or not isFinite(cooldown) then
		return false
	end
	if lastSwingAt == nil then
		return true
	end
	if not isFinite(lastSwingAt) then
		return false
	end
	return now - lastSwingAt >= math.max(cooldown, rules.MinCooldown)
end

-- 반경(+허용 오차) 안에 있고 해금된 구역의 조각 중 가까운 순으로 min(MaxCount, BagFree)개의 Id를 고른다.
-- 거리가 같으면 Id 순. 같은 Id는 한 번만 고른다.
function Collect.select(rules: Rules, query: Query, shards: { Shard }): { string }
	if
		type(query) ~= "table"
		or type(shards) ~= "table"
		or type(query.UnlockedZones) ~= "table"
	then
		return {}
	end
	if not isPosition(query.Origin) or not isFinite(query.Radius) or query.Radius < 0 then
		return {}
	end
	if not isFinite(query.MaxCount) or not isFinite(query.BagFree) then
		return {}
	end
	local limit = math.floor(math.min(query.MaxCount, query.BagFree))
	if limit <= 0 then
		return {}
	end

	local reach = query.Radius + rules.RangeTolerance
	local reachSquared = reach * reach
	local origin = query.Origin
	local candidates: { { id: string, distanceSquared: number } } = {}
	local seen: { [string]: boolean } = {}

	for _, entry in shards :: { unknown } do
		if type(entry) ~= "table" then
			continue
		end
		local shard = entry :: Shard
		local id = shard.Id
		local zone = shard.Zone
		local unlocked = zone == rules.StartZone or query.UnlockedZones[zone] == true
		if type(id) == "string" and not seen[id] and unlocked and isPosition(shard.Position) then
			local dx = shard.Position.X - origin.X
			local dy = shard.Position.Y - origin.Y
			local dz = shard.Position.Z - origin.Z
			local distanceSquared = dx * dx + dy * dy + dz * dz
			if distanceSquared <= reachSquared then
				seen[id] = true
				table.insert(candidates, { id = id, distanceSquared = distanceSquared })
			end
		end
	end

	table.sort(candidates, function(a, b)
		if a.distanceSquared ~= b.distanceSquared then
			return a.distanceSquared < b.distanceSquared
		end
		return a.id < b.id
	end)

	local selected = {}
	for index = 1, math.min(limit, #candidates) do
		selected[index] = candidates[index].id
	end
	return selected
end

return table.freeze(Collect)
