--!strict

-- 조각 스폰 결정 (.claude/harness/plan.md D-S4-4). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 매 틱 장부의 구역별 개수를 보고, 상한에 모자란 만큼 재생성 예약을 잡고, 예약 시각이 된 것을 만든다.
-- 처음 틱에는 상한까지 바로 채운다. 위치는 스폰 영역 안의 난수 위치(높이는 영역 중심)이다.
-- 장부가 진실의 원천이다: 수거로 줄었든 다른 이유로 줄었든 모자란 만큼만 다시 만든다.
-- 유성 조각(Sprint 7)은 planMeteors가 따로 정한다: 유성우가 시작되면 바로 채우고, 끝나면 예약을 버린다.

export type Vector = { X: number, Y: number, Z: number }
export type Shard = { Id: string, Position: Vector, Zone: string, Kind: string? }
export type Rules = {
	Zones: {
		[string]: {
			Value: number,
			RespawnSeconds: number,
			MaxActive: number,
			UnlockCost: number,
			Order: number,
		},
	},
	MaxActiveShards: number,
}
export type MeteorRules = { MaxPerZone: number, RespawnSeconds: number }
export type Spawner = {
	rules: Rules,
	areas: { [string]: { Center: Vector, Size: Vector } },
	pending: { [string]: { number } }, -- 구역 → 재생성 예정 시각 목록
	started: boolean,
	meteorPending: { [string]: { number } }, -- 유성 조각 예약 (유성우 동안만)
	meteorActive: boolean, -- 지난 틱에 유성우였는지 (시작 틱에 바로 채우려고)
	nextId: number,
}

local ShardSpawner = {}

-- 유성 조각 종류 이름. shared/Config/ShowerNames.MeteorKind와 같아야 한다(ShowerNames.spec이 확인, Sprint 11).
ShardSpawner.METEOR_KIND = "Meteor"

function ShardSpawner.new(
	rules: Rules,
	areas: { [string]: { Center: Vector, Size: Vector } }
): Spawner
	local pending, meteorPending = {}, {}
	for zone in rules.Zones do
		pending[zone] = {}
		meteorPending[zone] = {}
	end
	return {
		rules = rules,
		areas = areas,
		pending = pending,
		started = false,
		meteorPending = meteorPending,
		meteorActive = false,
		nextId = 0,
	}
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

-- 한 구역의 예약을 정리하고 지금 만들 수 있는 개수를 돌려준다. fillNow면 모자란 만큼 바로 만든다.
local function readyCount(
	queue: { number },
	missing: number,
	respawn: number,
	fillNow: boolean,
	now: number
): number
	-- 예약이 모자란 만큼보다 많으면(상한이 줄었거나 다른 경로로 채워졌으면) 늦은 예약부터 버린다
	table.sort(queue)
	while #queue > math.max(missing, 0) do
		table.remove(queue)
	end
	if fillNow then
		table.clear(queue)
		return math.max(missing, 0)
	end
	-- 모자란데 예약이 없는 만큼 재생성 시간 뒤로 예약한다
	for _ = #queue + 1, missing do
		table.insert(queue, now + respawn)
	end
	local ready = 0
	while ready < #queue and queue[ready + 1] <= now do
		ready += 1
	end
	return ready
end

-- 구역마다 만들 조각을 created에 넣는다. 전체 여유(room)를 넘지 않는다.
local function planZones(
	spawner: Spawner,
	created: { Shard },
	room: number,
	each: (zone: string) -> ({ number }, number, number), -- 예약, 모자란 수, 재생성 초
	fillNow: boolean,
	now: number,
	random: () -> number,
	kind: string?
)
	for _, zone in sortedZones(spawner) do
		local queue, missing, respawn = each(zone)
		local count = math.min(readyCount(queue, missing, respawn, fillNow, now), math.max(room, 0))
		for _ = 1, count do
			if not fillNow then
				table.remove(queue, 1)
			end
			spawner.nextId += 1
			table.insert(created, {
				Id = if kind then `meteor-{spawner.nextId}` else `shard-{spawner.nextId}`,
				Position = positionIn(spawner.areas[zone], random),
				Zone = zone,
				Kind = kind,
			})
		end
		room -= count
	end
end

-- 이번 틱에 만들 평소 조각 목록. counts는 장부의 구역별 활성 조각 수, now는 초 단위 시각, random은 [0, 1] 난수.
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
	planZones(spawner, created, spawner.rules.MaxActiveShards - total, function(zone)
		local rule = spawner.rules.Zones[zone]
		return spawner.pending[zone], rule.MaxActive - (counts[zone] or 0), rule.RespawnSeconds
	end, not spawner.started, now, random, nil)
	spawner.started = true
	return created
end

-- 이번 틱에 만들 유성 조각 목록. active가 거짓이면(유성우가 아니면) 예약을 버리고 빈 목록이다.
-- meteorCounts는 구역별 유성 조각 수, totalActive는 장부 전체 조각 수(평소 + 유성).
function ShardSpawner.planMeteors(
	spawner: Spawner,
	rules: MeteorRules,
	active: boolean,
	meteorCounts: { [string]: number },
	totalActive: number,
	now: number,
	random: () -> number
): { Shard }
	if not active or not isFinite(now) then
		for _, queue in spawner.meteorPending do
			table.clear(queue)
		end
		spawner.meteorActive = false
		return {}
	end
	local created: { Shard } = {}
	local fillNow = not spawner.meteorActive
	planZones(spawner, created, spawner.rules.MaxActiveShards - totalActive, function(zone)
		return spawner.meteorPending[zone],
			rules.MaxPerZone - (meteorCounts[zone] or 0),
			rules.RespawnSeconds
	end, fillNow, now, random, ShardSpawner.METEOR_KIND)
	spawner.meteorActive = true
	return created
end

return table.freeze(ShardSpawner)
