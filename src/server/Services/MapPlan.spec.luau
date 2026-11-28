--!strict

-- MapPlan 테스트: 계약 W1~W8 (.claude/harness/plan.md). 실제 WorldLayout으로 맵 모양을 검사한다.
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

local beachGround, cloudGround = byName.BeachGround, byName.CloudForestGround
local barrier = byName.CloudForestBarrier

-- W2, W3: 스폰 영역이 바닥 위에 있다
for zone, ground in { Beach = beachGround, CloudForest = cloudGround } do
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

-- W4: 해변 바닥 → 길 → 구름숲 바닥이 걸어서 이어진다
local path = {}
for index = 1, #WorldLayout.Path do
	table.insert(path, byName[`Path{index}`])
end
assert(walkable(beachGround, path[1]), "W4 해변 바닥 → 길 시작")
for index = 2, #path do
	assert(walkable(path[index - 1], path[index]), `W4 길 {index - 1} → {index}`)
end
assert(walkable(path[#path], cloudGround), "W4 길 끝 → 구름숲 바닥")
assert(
	math.abs(top(cloudGround) - top(beachGround)) > 10,
	"W4 구름숲은 높이 올라가 있다"
)

-- W5: 장벽이 길을 완전히 가로막고, 장벽을 거치지 않고 구름숲에 닿는 길이 없다
do
	local blocked = {}
	for index, step in path do
		if touchesHorizontally(barrier, step) and bottom(barrier) <= top(step) + EPSILON then
			table.insert(blocked, index)
		end
	end
	assert(#blocked == 1, `W5 장벽이 걸치는 길 칸 수 {#blocked}`)
	local gate = path[blocked[1]]
	local gateXMin, gateXMax = range(gate, "X")
	local barrierXMin, barrierXMax = range(barrier, "X")
	-- 양쪽 2 studs 이상 여유 (길 가장자리에서 장벽 옆으로 비집고 들어가지 못하게)
	assert(
		barrierXMin <= gateXMin - 2 + EPSILON and barrierXMax >= gateXMax + 2 - EPSILON,
		"W5 장벽이 길 칸의 X 범위를 모두 덮는다"
	)
	assert(bottom(barrier) <= top(gate) + EPSILON, "W5 장벽 아래에 틈이 없다")
	assert(
		top(barrier) >= top(gate) + JUMP_HEIGHT * 2,
		"W5 장벽이 점프 높이보다 충분히 높다"
	)
	local gateMin, gateMax = range(gate, "Z")
	local barrierMin, barrierMax = range(barrier, "Z")
	assert(
		barrierMin > gateMin and barrierMax < gateMax,
		"W5 장벽이 다리 중간을 가로지른다"
	)
	-- 길은 한 줄이다: 해변 바닥은 첫 칸에만, 구름숲 바닥은 마지막 칸에만 닿는다
	for index, step in path do
		if index ~= 1 then
			assert(
				not walkable(beachGround, step),
				`W5 해변 바닥이 길 {index}에 바로 닿는다`
			)
		end
		if index ~= #path then
			assert(
				not walkable(cloudGround, step),
				`W5 구름숲 바닥이 길 {index}에 바로 닿는다`
			)
		end
	end
	assert(not touchesHorizontally(beachGround, cloudGround), "W5 두 바닥이 맞닿는다")
	assert(blocked[1] < #path, "W5 장벽이 구름숲 바닥보다 앞에 있다")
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
	assert(spec.CanCollide, `W8 {spec.Name}은 충돌한다`)
	if spec.Kind ~= "Barrier" then
		assert(
			spec.CollisionGroup == nil and spec.Transparency == 0,
			`W8 {spec.Name}은 불투명 기본 그룹`
		)
	end
end
assert(barrier.Transparency >= 0.3 and barrier.Transparency <= 0.7, "W8 장벽 반투명")
assert(
	barrier.CollisionGroup == MapPlan.CollisionGroup.Barrier and barrier.CanCollide,
	"W8 장벽 충돌 그룹"
)

-- 결정적: 두 번 만들어도 같고, 결과를 바꿔도 다음 계획에 영향이 없다
local again = MapPlan.build(WorldLayout)
assert(#again == #parts and again[1].Name == parts[1].Name, "결정적 순서")
again[1].Position.X = 999
assert(MapPlan.build(WorldLayout)[1].Position.X ~= 999, "계획 결과는 매번 새 표")
