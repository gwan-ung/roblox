--!strict

-- MapPlan 테스트: 계약 W1~W8 (Sprint 4), 구역 여러 개와 충돌 그룹 W9 (Sprint 8). 실제 WorldLayout으로 검사한다.
local Balance = require("../../shared/Config/Balance")
local Economy = require("../../shared/Util/Economy")
local MapPlan = require("./MapPlan")
local WorldLayout = require("../../shared/Config/WorldLayout")

local EPSILON = 1e-6
-- 계약 W4: 이웃 칸 높이 차 상한 (설정값이 아니라 계약의 고정값)
local MAX_STEP = 2
-- Roblox 기본 JumpHeight 7.2 studs. 장벽은 이보다 확실히 높아야 한다 (W5)
local JUMP_HEIGHT = 7.2
-- 캐릭터 HumanoidRootPart는 발밑에서 약 3 studs 위 (R15 기본 체형)
local ROOT_HEIGHT = 3
local parts = MapPlan.build(WorldLayout)
local byName: { [string]: MapPlan.PartSpec } = {}
for _, spec in parts do
	byName[spec.Name] = spec
end

local function top(p: any): number
	return p.Position.Y + p.Size.Y / 2
end
local function bottom(p: any): number
	return p.Position.Y - p.Size.Y / 2
end
local function range(p: any, axis: string): (number, number)
	return p.Position[axis] - p.Size[axis] / 2, p.Position[axis] + p.Size[axis] / 2
end
-- 수평(XZ)으로 겹치거나 맞닿는다
local function touchesHorizontally(a: any, b: any): boolean
	for _, axis in { "X", "Z" } do
		local aMin, aMax = range(a, axis)
		local bMin, bMax = range(b, axis)
		if aMax < bMin - EPSILON or bMax < aMin - EPSILON then
			return false
		end
	end
	return true
end
-- 수평으로 a가 b 안에 들어간다
local function insideHorizontally(a: any, b: any): boolean
	for _, axis in { "X", "Z" } do
		local aMin, aMax = range(a, axis)
		local bMin, bMax = range(b, axis)
		if aMin < bMin - EPSILON or aMax > bMax + EPSILON then
			return false
		end
	end
	return true
end
-- 걸어서 건너갈 수 있다: 수평으로 이어지고 윗면 높이 차가 MAX_STEP 이하
local function walkable(a: any, b: any): boolean
	return touchesHorizontally(a, b) and math.abs(top(a) - top(b)) <= MAX_STEP + EPSILON
end
local function asPart(area: any): any
	return { Position = area.Center, Size = area.Size }
end

-- W1: 필요한 파트가 모두 있고 이름이 겹치지 않는다
do
	local seen = {}
	for _, spec in parts do
		assert(not seen[spec.Name], `W1 이름 중복 {spec.Name}`)
		seen[spec.Name] = true
	end
	for _, name in
		{
			"BeachGround",
			"CloudForestGround",
			"CloudForestBarrier",
			"AuroraPlateauGround",
			"AuroraPlateauBarrier",
			"ObservatoryFloor",
			"ObservatoryRoof",
			"Spawn",
		}
	do
		assert(byName[name] ~= nil, `W1 {name} 없음`)
	end
	assert(#parts <= 200, `W1 파트 수 {#parts}`)
	local pathCount = 0
	for _, spec in parts do
		if spec.Kind == "Path" then
			pathCount += 1
		end
	end
	assert(pathCount == #WorldLayout.Path, "W1 길 파트 수")
end

local ORDER = Economy.zoneOrder(Balance) -- 해변, 구름숲, 오로라 고원
local grounds = {}
for index, zone in ORDER do
	grounds[index] = byName[`{zone}Ground`]
	assert(grounds[index] ~= nil, `W1 {zone}Ground 없음`)
end
local beachGround = grounds[1]

-- W2, W3: 스폰 영역이 바닥 위에 있다
for index, zone in ORDER do
	local ground = grounds[index]
	local area = asPart((WorldLayout.Zones :: any)[zone].SpawnArea)
	assert(
		bottom(area) >= top(ground) - EPSILON,
		`W2/W3 {zone} 스폰 영역이 바닥보다 낮다`
	)
	assert(insideHorizontally(area, ground), `W2/W3 {zone} 스폰 영역이 바닥 밖`)
	-- 조각은 영역 중심 높이에 뜬다 (ShardSpawner). 바닥 위 1~4 studs면 묻히지 않고, 바닥에 선 캐릭터
	-- (HumanoidRootPart 약 3 studs)와 높이 차가 1 studs 남짓이라 판정 반경(최소 6 + 2) 안이다.
	local height = area.Position.Y - top(ground)
	assert(height >= 1 and height <= 4, `W2/W3 {zone} 조각 높이 {height}`)
	assert(math.abs(height - ROOT_HEIGHT) <= 2, `W2/W3 {zone} 캐릭터와 높이 차`)
end
assert(WorldLayout.StepRise <= MAX_STEP, `W4 계단 높이 {WorldLayout.StepRise}`)

-- 길은 구역 쌍마다 같은 길이의 구간으로 나뉜다 (WorldLayout LEGS)
local path = {}
for index = 1, #WorldLayout.Path do
	table.insert(path, byName[`Path{index}`])
end
local legCount = #ORDER - 1
local legLength = #path // legCount
assert(
	legLength * legCount == #path,
	`W4 길 칸 수 {#path}가 구간 {legCount}개로 나뉘지 않는다`
)

for leg = 1, legCount do
	local from, to = grounds[leg], grounds[leg + 1]
	local zone = ORDER[leg + 1]
	local first, last = (leg - 1) * legLength + 1, leg * legLength
	local barrier = byName[`{zone}Barrier`]

	-- W4: 이전 구역 바닥 → 구간 → 다음 구역 바닥이 걸어서 이어지고, 다음 구역이 더 높다
	assert(walkable(from, path[first]), `W4 {zone} 구간 시작`)
	for index = first + 1, last do
		assert(walkable(path[index - 1], path[index]), `W4 길 {index - 1} → {index}`)
	end
	assert(walkable(path[last], to), `W4 {zone} 구간 끝 → 바닥`)
	assert(top(to) - top(from) > 10, `W4 {zone}은 이전 구역보다 높다`)

	-- W5: 장벽이 이 구간의 한 칸만 완전히 가로막는다
	local blocked = {}
	for index, step in path do
		if touchesHorizontally(barrier, step) and bottom(barrier) <= top(step) + EPSILON then
			table.insert(blocked, index)
		end
	end
	assert(#blocked == 1, `W5 {zone} 장벽이 걸치는 길 칸 수 {#blocked}`)
	assert(
		blocked[1] >= first and blocked[1] < last,
		`W5 {zone} 장벽이 자기 구간 안, 바닥보다 앞`
	)
	local gate = path[blocked[1]]
	local gateXMin, gateXMax = range(gate, "X")
	local barrierXMin, barrierXMax = range(barrier, "X")
	-- 양쪽 2 studs 이상 여유 (길 가장자리에서 장벽 옆으로 비집고 들어가지 못하게)
	assert(
		barrierXMin <= gateXMin - 2 + EPSILON and barrierXMax >= gateXMax + 2 - EPSILON,
		`W5 {zone} 장벽이 길 칸의 X 범위를 모두 덮는다`
	)
	assert(bottom(barrier) <= top(gate) + EPSILON, `W5 {zone} 장벽 아래에 틈이 없다`)
	assert(
		top(barrier) >= top(gate) + JUMP_HEIGHT * 2,
		`W5 {zone} 장벽이 점프 높이보다 충분히 높다`
	)
	local gateMin, gateMax = range(gate, "Z")
	local barrierMin, barrierMax = range(barrier, "Z")
	assert(
		barrierMin > gateMin and barrierMax < gateMax,
		`W5 {zone} 장벽이 다리 중간을 가로지른다`
	)
end

-- W5: 길은 한 줄이다. 각 바닥은 자기 구간의 끝 칸과 다음 구간의 첫 칸에만 닿고, 바닥끼리는 닿지 않는다
for index, ground in grounds do
	for stepIndex, step in path do
		local entry = (index - 1) * legLength -- 이 바닥으로 들어오는 칸 (해변은 없음)
		local exit = (index - 1) * legLength + 1 -- 이 바닥에서 나가는 칸 (마지막 구역은 없음)
		local allowed = (index > 1 and stepIndex == entry)
			or (index < #grounds and stepIndex == exit)
		if not allowed then
			assert(
				not walkable(ground, step),
				`W5 {ORDER[index]} 바닥이 길 {stepIndex}에 바로 닿는다`
			)
		end
	end
	for other = index + 1, #grounds do
		assert(
			not touchesHorizontally(ground, grounds[other]),
			`W5 {ORDER[index]}·{ORDER[other]} 바닥이 맞닿는다`
		)
	end
end

-- W6: 관측소는 해변 바닥 위에 있고, 바닥에 서면 판정 영역 안이다
do
	local area = asPart(WorldLayout.Observatory)
	assert(insideHorizontally(area, beachGround), "W6 관측소가 해변 바닥 밖")
	assert(
		math.abs(bottom(area) - top(beachGround)) <= 2,
		"W6 판정 영역 아래 면이 바닥 근처"
	)
	assert(
		insideHorizontally(byName.ObservatoryFloor, area),
		"W6 관측소 바닥판이 판정 영역 안"
	)
	assert(top(byName.ObservatoryRoof) <= top(area) + EPSILON, "W6 지붕이 판정 영역 안")
	local floor = byName.ObservatoryFloor
	assert(
		math.abs(top(floor) - top(beachGround)) <= 1,
		"W6 바닥판은 바닥에서 걸어 오를 높이"
	)
	local standing = top(floor) + ROOT_HEIGHT
	assert(
		standing <= top(area) + 2 and standing >= bottom(area) - 2,
		"W6 서 있는 캐릭터가 영역 안"
	)
	assert(
		bottom(byName.ObservatoryRoof) - top(floor) >= 6,
		"W6 지붕 아래로 캐릭터가 지나간다"
	)
end

-- W7: 시작 위치는 해변 바닥 위, 관측소 밖
do
	local spawn = byName.Spawn
	assert(insideHorizontally(spawn, beachGround), "W7 해변 바닥 위")
	assert(math.abs(bottom(spawn) - top(beachGround)) <= EPSILON, "W7 바닥에 놓임")
	assert(not touchesHorizontally(spawn, asPart(WorldLayout.Observatory)), "W7 관측소 밖")
end

-- W8: 재질, 투명도, 충돌 그룹
for _, spec in parts do
	assert(spec.Material ~= "Neon", `W8 구조물 {spec.Name}은 Neon이 아니다`)
	assert(spec.Size.X > 0 and spec.Size.Y > 0 and spec.Size.Z > 0, `W8 {spec.Name} 크기`)
	if spec.Kind == MapPlan.PORTAL_KIND then
		continue -- 포털은 지나가는 반투명 원판이다 (W10에서 따로 검사)
	end
	assert(spec.CanCollide, `W8 {spec.Name}은 충돌한다`)
	if spec.Kind ~= "Barrier" then
		assert(
			spec.CollisionGroup == nil and spec.Transparency == 0,
			`W8 {spec.Name}은 불투명 기본 그룹`
		)
	end
end
for index = 2, #ORDER do
	local zone = ORDER[index]
	local barrier = byName[`{zone}Barrier`]
	assert(
		barrier.Transparency >= 0.3 and barrier.Transparency <= 0.7,
		`W8 {zone} 장벽 반투명`
	)
	assert(
		barrier.CollisionGroup == MapPlan.barrierGroup(zone) and barrier.CanCollide,
		`W8 {zone} 장벽 충돌 그룹`
	)
	local glow = (WorldLayout.Zones :: any)[zone].ShardGlow
	assert(
		barrier.Color.G == glow.G and barrier.Color.B == glow.B,
		`W8 {zone} 장벽 색은 구역 테두리색`
	)
end
assert(byName.BeachBarrier == nil, "W8 시작 구역은 장벽이 없다")

-- W9 (Sprint 8, spec TC2): 진행 단계별 통과 장벽, 그룹 이름, 그룹 수 상한
do
	local function joined(list: { string }): string
		return table.concat(list, ",")
	end
	assert(joined(MapPlan.passableZones(ORDER, 1)) == "", "W9 단계 1은 통과 없음")
	assert(joined(MapPlan.passableZones(ORDER, 2)) == "CloudForest", "W9 단계 2")
	assert(joined(MapPlan.passableZones(ORDER, 3)) == "CloudForest,AuroraPlateau", "W9 단계 3")
	for _, bad in { 0, -1, 99, 2.7, 0 / 0 } :: { any } do
		local passed = MapPlan.passableZones(ORDER, bad)
		assert(#passed <= #ORDER - 1, `W9 범위 밖 단계 {bad}`)
	end
	assert(#MapPlan.passableZones(ORDER, 0 / 0) == 0, "W9 NaN은 단계 1")
	assert(
		MapPlan.barrierGroup("AuroraPlateau") == "Barrier_AuroraPlateau",
		"W9 장벽 그룹 이름"
	)
	assert(MapPlan.progressGroup(3) == "Progress_3", "W9 진행 단계 그룹 이름")
	-- 그룹 수 = 장벽 구역 수 + 진행 단계 수 ≤ 구역 수 × 2 + 2 (Roblox 한도 32)
	local groups = (#ORDER - 1) + #ORDER
	assert(groups <= #ORDER * 2 + 2 and groups <= 32, `W9 충돌 그룹 수 {groups}`)
end

-- 결정적: 두 번 만들어도 같고, 결과를 바꿔도 다음 계획에 영향이 없다
local again = MapPlan.build(WorldLayout)
assert(#again == #parts and again[1].Name == parts[1].Name, "결정적 순서")
again[1].Position.X = 999
assert(MapPlan.build(WorldLayout)[1].Position.X ~= 999, "계획 결과는 매번 새 표")
