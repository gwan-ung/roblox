--!strict

-- MapPlan 테스트 W10 (Sprint 9): 보너스 섬과 숨은 포털. 실제 WorldLayout으로 검사한다.
local Balance = require("../../shared/Config/Balance")
local Economy = require("../../shared/Util/Economy")
local MapPlan = require("./MapPlan")
local WorldLayout = require("../../shared/Config/WorldLayout")

local EPSILON = 1e-6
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
local function asPart(area: any): any
	return { Position = area.Center, Size = area.Size }
end

local ORDER = Economy.zoneOrder(Balance)
local grounds = {}
for index, zone in ORDER do
	grounds[index] = byName[`{zone}Ground`]
end
local path = {}
for index = 1, #WorldLayout.Path do
	table.insert(path, byName[`Path{index}`])
end

-- W10 (Sprint 9): 보너스 섬과 포털
do
	local island = byName.BonusIslandGround
	assert(island ~= nil, "W10 섬 바닥")
	for _, ground in grounds do
		assert(
			not touchesHorizontally(island, ground) or top(island) - top(ground) > 100,
			"W10 섬은 걸어서 닿지 않는다"
		)
	end
	local area = asPart(WorldLayout.BonusIsland.SpawnArea)
	assert(
		insideHorizontally(area, island) and bottom(area) >= top(island) - EPSILON,
		"W10 섬 별 영역이 섬 위"
	)
	for index, zone in ORDER do
		local portal = byName[`{zone}Portal`]
		assert(
			portal and portal.Kind == MapPlan.PORTAL_KIND and portal.Zone == zone,
			`W10 {zone} 포털`
		)
		assert(
			not portal.CanCollide and portal.Transparency > 0,
			`W10 {zone} 포털은 지나간다`
		)
		assert(
			insideHorizontally(portal, grounds[index]),
			`W10 {zone} 포털이 그 구역 바닥 위`
		)
		assert(
			math.abs(bottom(portal) - top(grounds[index])) <= 1,
			`W10 {zone} 포털이 바닥에 닿는다`
		)
		for _, step in path do
			assert(
				not touchesHorizontally(portal, step),
				`W10 {zone} 포털이 길 위에 있지 않다`
			)
		end
	end
	local back = byName[MapPlan.RETURN_PORTAL]
	assert(
		back and back.Zone == nil and insideHorizontally(back, island),
		"W10 귀환 포털은 섬 위"
	)
end
