--!strict

-- DecorPlan 테스트 (Sprint 10 TC1~TC3). 실제 WorldLayout과 DecorShapes로 검사한다.
local DecorGeometry = require("./DecorGeometry")
local DecorPlan = require("./DecorPlan")
local DecorProps = require("./DecorProps")
local DecorShapes = require("./DecorShapes")
local MapPlan = require("./MapPlan")
local WorldLayout = require("../../shared/Config/WorldLayout")

local EPS = 1e-6
-- 계약 값(spec A6, plan TC2). 모듈 상수가 아니라 계약 값으로 검사해 회귀를 잡는다 (평가 #1)
local CLEARANCE = 6
local CORRIDOR_HALF = 10
local KIT = { Geometry = DecorGeometry, Shapes = DecorShapes, Props = DecorProps }
local items = DecorPlan.build(WorldLayout, KIT)

type Rect = { MinX: number, MaxX: number, MinZ: number, MaxZ: number }

local function boxRect(box: any): Rect
	local c, s = box.Center, box.Size
	return { MinX = c.X - s.X / 2, MaxX = c.X + s.X / 2, MinZ = c.Z - s.Z / 2, MaxZ = c.Z + s.Z / 2 }
end
local function itemRect(item: any): (Rect, number, number)
	local lo, hi = DecorGeometry.itemBounds(item.Parts)
	return { MinX = lo.X, MaxX = hi.X, MinZ = lo.Z, MaxZ = hi.Z }, lo.Y, hi.Y
end
local function overlaps(a: Rect, b: Rect): boolean
	return a.MinX < b.MaxX - EPS
		and b.MinX < a.MaxX - EPS
		and a.MinZ < b.MaxZ - EPS
		and b.MinZ < a.MaxZ - EPS
end
local function inside(a: Rect, b: Rect): boolean
	return a.MinX >= b.MinX - EPS
		and a.MaxX <= b.MaxX + EPS
		and a.MinZ >= b.MinZ - EPS
		and a.MaxZ <= b.MaxZ + EPS
end
local function rectGap(a: Rect, b: Rect): number
	local dx = math.max(b.MinX - a.MaxX, 0, a.MinX - b.MaxX)
	local dz = math.max(b.MinZ - a.MaxZ, 0, a.MinZ - b.MaxZ)
	return math.sqrt(dx * dx + dz * dz)
end

-- 금지 영역: 조각 스폰 영역(구역 + 섬), 길, 관측소, 시작 지점
local spawnAreas = {}
for _, info in WorldLayout.Zones :: any do
	table.insert(spawnAreas, boxRect(info.SpawnArea))
end
table.insert(spawnAreas, boxRect(WorldLayout.BonusIsland.SpawnArea))
local paths = {}
for _, step in WorldLayout.Path do
	table.insert(paths, boxRect(step))
end
local barriers = {}
for _, info in WorldLayout.Zones :: any do
	if info.Barrier then
		table.insert(barriers, boxRect(info.Barrier))
	end
end
local observatory = boxRect(WorldLayout.Observatory)
local roofTop = WorldLayout.Observatory.Center.Y + WorldLayout.Observatory.Size.Y / 2 - 0.6
local spawnPad = boxRect(WorldLayout.Spawn)
local portals = {}
for zone, at in WorldLayout.Portals :: any do
	table.insert(portals, { Zone = zone, X = at.X, Z = at.Z })
end
table.insert(portals, {
	Zone = "Return",
	X = WorldLayout.BonusIsland.ReturnPortal.X,
	Z = WorldLayout.BonusIsland.ReturnPortal.Z,
})

local function groundOf(place: string): any
	if place == DecorPlan.ISLAND then
		return WorldLayout.BonusIsland.Ground
	end
	local zone = (WorldLayout.Zones :: any)[place]
	return zone and zone.Ground
end

local MATERIALS = {}
for _, name in
	{
		"Wood",
		"LeafyGrass",
		"Slate",
		"Marble",
		"Glass",
		"SmoothPlastic",
		"Ice",
		"Snow",
		"Limestone",
		"Metal",
	}
do
	MATERIALS[name] = true
end

-- TC1 장식 속성과 Neon 없음
do
	local flags = DecorPlan.PART_FLAGS
	assert(
		flags.Anchored == true and flags.CanCollide == false and flags.CanTouch == false,
		"TC1 고정·충돌·터치"
	)
	assert(flags.CanQuery == false and flags.CastShadow == false, "TC1 쿼리·그림자")
	assert(DecorPlan.LIGHT_SHADOWS == false, "TC1 광원 그림자 없음")
	for _, item in items do
		for _, part in item.Parts do
			assert(part.Material ~= "Neon", `TC1 {item.Name} Neon 없음`)
			assert(MATERIALS[part.Material], `TC1 {item.Name} 재질 {part.Material}`)
			assert(part.Transparency >= 0 and part.Transparency < 1, `TC1 {item.Name} 투명도`)
		end
	end
	for _, spec in MapPlan.build(WorldLayout) do
		assert(spec.Material ~= "Neon", `TC1 구조물 {spec.Name} Neon 없음`)
	end
end

-- TC2 배치 규칙
do
	local kinds: { [string]: { [string]: boolean } } = {}
	local clues: { [string]: { any } } = {}
	for _, item in items do
		local rect, bottom = itemRect(item)
		kinds[item.Place] = kinds[item.Place] or {}
		if item.Clue then
			clues[item.Place] = clues[item.Place] or {}
			table.insert(clues[item.Place], item)
		else
			kinds[item.Place][item.Kind] = true
		end
		for _, portal in portals do
			local gap = DecorGeometry.rectDistance(rect, portal.X, portal.Z)
			assert(
				gap >= CLEARANCE - EPS,
				`TC2 {item.Name}은 {portal.Zone} 포털에서 6 studs 이상`
			)
		end
		for _, area in spawnAreas do
			assert(not overlaps(rect, area), `TC2 {item.Name}은 조각 스폰 영역 밖`)
		end
		for _, step in paths do
			assert(not overlaps(rect, step), `TC2 {item.Name}은 길 위에 없다`)
		end
		assert(not overlaps(rect, spawnPad), `TC2 {item.Name}은 시작 지점 밖`)
		if item.Kind == "Dome" then
			assert(
				bottom >= roofTop - EPS and bottom <= roofTop + 0.05,
				"TC2 돔은 관측소 지붕 위에 놓인다"
			)
		else
			assert(not overlaps(rect, observatory), `TC2 {item.Name}은 관측소 밖`)
		end
		local ground = groundOf(item.Place)
		if ground then
			local top = ground.Center.Y + ground.Size.Y / 2
			assert(inside(rect, boxRect(ground)), `TC2 {item.Name}은 자기 바닥 위`)
			if item.Place ~= DecorPlan.ISLAND then
				-- 구역을 가로지르는 통로(x −10~10)는 비워 둔다 (평가 #3)
				assert(
					rect.MinX >= CORRIDOR_HALF - EPS or rect.MaxX <= -CORRIDOR_HALF + EPS,
					`TC2 {item.Name}은 통로 밖`
				)
			end
			if item.Floating then
				assert(
					bottom >= top + 3 - EPS and bottom <= top + 25 + EPS,
					`TC2 {item.Name} 떠 있는 높이`
				)
			else
				assert(
					bottom >= top - 1 - EPS and bottom <= top + 0.05,
					`TC2 {item.Name}은 바닥에 닿는다`
				)
			end
		elseif item.Place == "Path" then
			for _, barrier in barriers do
				assert(
					not overlaps(rect, barrier),
					`TC2 {item.Name}은 장벽과 겹치지 않는다`
				)
			end
			local near = math.huge
			for _, step in paths do
				near = math.min(near, rectGap(rect, step))
			end
			assert(near <= 3, `TC2 {item.Name}은 길 옆 3 studs 안`)
			-- 다리 옆에 붙어 있다: 다리의 z 범위 안이고, 바닥이 다리 윗면 −1 ~ +3 (평가 #2)
			local attached = false
			for _, step in WorldLayout.Path do
				local s = boxRect(step)
				local top = step.Center.Y + step.Size.Y / 2
				local alongside = rect.MinZ >= s.MinZ - EPS and rect.MaxZ <= s.MaxZ + EPS
				attached = attached
					or (alongside and bottom >= top - 1 - EPS and bottom <= top + 3 + EPS)
			end
			assert(attached, `TC2 {item.Name}은 다리 옆에 붙어 있다`)
		else
			assert(item.Place == "Hub", `TC2 모르는 곳 {item.Place}`)
			-- 해변 바닥 안에 있고, 돔이 아니면 바닥 윗면에 닿는다 (평가 #2)
			local beach = WorldLayout.Zones.Beach.Ground
			assert(inside(rect, boxRect(beach)), `TC2 {item.Name}은 해변 바닥 위`)
			if item.Kind ~= "Dome" then
				-- 시작 지점과 관측소 사이 통로도 비워 둔다 (2차 평가 #1)
				assert(
					rect.MinX >= CORRIDOR_HALF - EPS or rect.MaxX <= -CORRIDOR_HALF + EPS,
					`TC2 {item.Name}은 통로 밖`
				)
				local top = beach.Center.Y + beach.Size.Y / 2
				assert(
					bottom >= top - 1 - EPS and bottom <= top + 0.05,
					`TC2 {item.Name}은 바닥에 닿는다`
				)
			end
		end
	end
	for place, set in kinds do
		local count = 0
		for _ in set do
			count += 1
		end
		assert(count >= 3 and count <= 4, `TC2 {place} 장식 종류 3~4 (실제 {count})`)
	end
	for _, place in { "Beach", "CloudForest", "AuroraPlateau", DecorPlan.ISLAND, "Hub", "Path" } do
		assert(kinds[place], `TC2 {place}에 장식이 있다`)
	end
	for zone, at in WorldLayout.Portals :: any do
		local list = clues[zone] or {}
		assert(#list == 1, `TC2 {zone} 포털 단서 정확히 1개`)
		local rect = itemRect(list[1])
		local cx, cz = (rect.MinX + rect.MaxX) / 2, (rect.MinZ + rect.MaxZ) / 2
		local d = math.sqrt((cx - at.X) ^ 2 + (cz - at.Z) ^ 2)
		assert(d >= 6 and d <= 12, `TC2 {zone} 단서는 포털에서 6~12 studs ({d})`)
	end
	assert(clues[DecorPlan.ISLAND] == nil, "TC2 섬 귀환 포털에는 단서가 없다")
end
