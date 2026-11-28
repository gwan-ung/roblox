--!strict

-- 조각 스폰 결정 (.claude/harness/plan.md D-S4-4). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 매 틱 장부의 구역별 개수를 보고, 상한에 모자란 만큼 재생성 예약을 잡고, 예약 시각이 된 것을 만든다.
-- 처음 틱에는 상한까지 바로 채운다. 위치는 스폰 영역 안의 난수 위치(높이는 영역 중심)이다.
-- 장부가 진실의 원천이다: 수거로 줄었든 다른 이유로 줄었든 모자란 만큼만 다시 만든다.

export type Vector = { X: number, Y: number, Z: number }
export type Shard = { Id: string, Position: Vector, Zone: string }
export type Rules = {
	Zones: {
		[string]: { Value: number, RespawnSeconds: number, MaxActive: number, UnlockCost: number },
	},
	MaxActiveShards: number,
}
export type Spawner = {
	rules: Rules,
	areas: { [string]: { Center: Vector, Size: Vector } },
	pending: { [string]: { number } }, -- 구역 → 재생성 예정 시각 목록
	started: boolean,
	nextId: number,
}

local ShardSpawner = {}

function ShardSpawner.new(
	rules: Rules,
	areas: { [string]: { Center: Vector, Size: Vector } }
): Spawner
	local pending = {}
	for zone in rules.Zones do
		pending[zone] = {}
	end
	return { rules = rules, areas = areas, pending = pending, started = false, nextId = 0 }
end

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function positionIn(area: { Center: Vector, Size: Vector }, random: () -> number): Vector
	local function along(axis: string): number
		local r = math.clamp(random(), 0, 1)
		return (area.Center :: any)[axis] + ((area.Size :: any)[axis] / 2) * (r * 2 - 1)
	end
	return { X = along("X"), Y = area.Center.Y, Z = along("Z") }
end

local function sortedZones(spawner: Spawner): { string }
	local zones = {}
	for zone in spawner.rules.Zones do
		if spawner.areas[zone] ~= nil then
			table.insert(zones, zone)
		end
	end
	table.sort(zones)
	return zones
end

-- 이번 틱에 만들 조각 목록. counts는 장부의 구역별 활성 조각 수, now는 초 단위 시각, random은 [0, 1] 난수.
-- 시각이 유한한 수가 아니면 아무것도 바꾸지 않고 빈 목록을 돌려준다.
function ShardSpawner.plan(
	spawner: Spawner,
	counts: { [string]: number },
	now: number,
	random: () -> number
): { Shard }
	if not isFinite(now) then
		return {}
	end
	local created: { Shard } = {}
	local total = 0
	for _, count in counts do
		total += count
	end
	local totalRoom = spawner.rules.MaxActiveShards - total

	for _, zone in sortedZones(spawner) do
		local rule = spawner.rules.Zones[zone]
		local queue = spawner.pending[zone]
		local active = counts[zone] or 0
		local missing = rule.MaxActive - active

		-- 예약이 모자란 만큼보다 많으면(상한이 줄었거나 다른 경로로 채워졌으면) 늦은 예약부터 버린다
		table.sort(queue)
		while #queue > math.max(missing, 0) do
			table.remove(queue)
		end

		local ready = 0
		if not spawner.started then
			ready = math.max(missing, 0) -- 첫 틱: 바로 채운다
			table.clear(queue)
		else
			-- 모자란데 예약이 없는 만큼 재생성 시간 뒤로 예약한다
			for _ = #queue + 1, missing do
				table.insert(queue, now + rule.RespawnSeconds)
			end
			while ready < #queue and queue[ready + 1] <= now do
				ready += 1
			end
		end

		local count = math.min(ready, math.max(totalRoom, 0))
		for _ = 1, count do
			if spawner.started then
				table.remove(queue, 1)
			end
			spawner.nextId += 1
			table.insert(created, {
				Id = `shard-{spawner.nextId}`,
				Position = positionIn(spawner.areas[zone], random),
				Zone = zone,
			})
		end
		totalRoom -= count
	end
	spawner.started = true
	return created
end

return table.freeze(ShardSpawner)
