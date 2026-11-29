--!strict

-- 장식 배치 계획 (.claude/harness/plan.md Sprint 10 D-S10-1, spec A2·A5·A6). WorldLayout + 장식 도구 → 장식 목록.
-- 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- kit = { Geometry = DecorGeometry, Shapes = DecorShapes, Props = DecorProps } 를 인자로 받는다.
-- 배치 규칙(spec A6):
--   구역·섬: 조각 스폰 영역, 구역을 가로지르는 통로(x −10~10), 관측소·시작 지점(해변) 밖의 가장자리에 둔다.
--            숨은 포털과 섬 귀환 포털에서 6 studs 이상 떨어진다. 숨은 포털마다 6~12 studs 안에 단서 장식 1개.
--   시작 지점·관측소(Hub)와 길(Path)은 DecorProps가 정한 자리에 둔다.
-- 위치는 고정 시드의 자체 난수로 정해서 서버를 켤 때마다 같다.

export type DecorItem = {
	Name: string,
	Place: string, -- Beach | CloudForest | AuroraPlateau | BonusIsland | Hub | Path
	Kind: string,
	Clue: boolean, -- 숨은 포털 단서
	Floating: boolean,
	Parts: { any }, -- DecorGeometry.DecorPart (위치는 월드 좌표)
}
type Rect = { MinX: number, MaxX: number, MinZ: number, MaxZ: number }
type Circle = { X: number, Z: number, R: number }
type Area = { Ground: Rect, Top: number, Blocked: { Rect }, Portals: { Circle }, Taken: { Rect } }

local DecorPlan = {}

DecorPlan.SEED = 20261129
DecorPlan.PORTAL_CLEARANCE = 6 -- 포털 중심에서 장식까지 최소 거리
DecorPlan.CLUE_RADIUS = 8 -- 단서 장식 중심까지 거리 (6~12 안)
DecorPlan.CORRIDOR_HALF = 10 -- 구역을 가로지르는 통로 반폭
DecorPlan.ISLAND = "BonusIsland"
-- 장식 파트 속성 (spec A5, D-S10-2): DecorService가 모든 장식 파트에 그대로 쓴다
DecorPlan.PART_FLAGS = table.freeze({
	Anchored = true,
	CanCollide = false,
	CanTouch = false,
	CanQuery = false,
	CastShadow = false,
})
DecorPlan.LIGHT_SHADOWS = false
local TRIES = 300
local GAP = 1 -- 장식끼리 최소 간격

-- Park–Miller 난수 (정수 연산이 2^53 안에 머문다)
local function random(seed: number): () -> number
	local state = seed % 2147483647
	return function(): number
		state = (state * 16807) % 2147483647
		return state / 2147483647
	end
end

local function fits(g: any, area: Area, rect: Rect, ignorePortals: boolean): boolean
	local ground = area.Ground
	if
		rect.MinX < ground.MinX
		or rect.MaxX > ground.MaxX
		or rect.MinZ < ground.MinZ
		or rect.MaxZ > ground.MaxZ
	then
		return false
	end
	for _, blocked in area.Blocked do
		if g.overlaps(rect, blocked) then
			return false
		end
	end
	for _, taken in area.Taken do
		local grown = {
			MinX = taken.MinX - GAP,
			MaxX = taken.MaxX + GAP,
			MinZ = taken.MinZ - GAP,
			MaxZ = taken.MaxZ + GAP,
		}
		if g.overlaps(rect, grown) then
			return false
		end
	end
	if not ignorePortals then
		for _, circle in area.Portals do
			if g.rectDistance(rect, circle.X, circle.Z) < circle.R then
				return false
			end
		end
	end
	return true
end

local function add(
	items: { DecorItem },
	place: string,
	kind: string,
	parts: { any },
	clue: boolean,
	floating: boolean
)
	local n = 1
	for _, item in items do
		if item.Place == place and item.Kind == kind then
			n += 1
		end
	end
	table.insert(items, {
		Name = `{place}_{kind}_{n}`,
		Place = place,
		Kind = kind,
		Clue = clue,
		Floating = floating,
		Parts = parts,
	})
end

-- 숨은 포털 단서: 포털 둘레 반지름 CLUE_RADIUS의 12방향 중 처음 맞는 자리
local function placeClue(
	items: { DecorItem },
	kit: any,
	place: string,
	area: Area,
	portal: any,
	rng: () -> number
)
	local g = kit.Geometry
	local build = kit.Shapes.Clues[place]
	if build == nil then
		return
	end
	local parts = build(rng, 1, g)
	local shape = g.footprint(parts)
	for k = 0, 11 do
		local a = math.rad(k * 30)
		local x = portal.X + math.cos(a) * DecorPlan.CLUE_RADIUS
		local z = portal.Z + math.sin(a) * DecorPlan.CLUE_RADIUS
		local rect = g.offsetRect(shape, x, z)
		local clear = g.rectDistance(rect, portal.X, portal.Z) >= DecorPlan.PORTAL_CLEARANCE
		if clear and fits(g, area, rect, true) then
			table.insert(area.Taken, rect)
			add(items, place, "PortalClue", g.moved(parts, x, area.Top, z), true, false)
			return
		end
	end
end

local function scatter(
	items: { DecorItem },
	g: any,
	place: string,
	area: Area,
	kind: any,
	rng: () -> number
)
	local ground = area.Ground
	for n = 1, kind.Count do
		local parts = kind.Build(rng, n, g)
		local shape = g.footprint(parts)
		for _ = 1, TRIES do
			local x = ground.MinX + rng() * (ground.MaxX - ground.MinX)
			local z = ground.MinZ + rng() * (ground.MaxZ - ground.MinZ)
			local rect = g.offsetRect(shape, x, z)
			if fits(g, area, rect, false) then
				table.insert(area.Taken, rect)
				add(items, place, kind.Kind, g.moved(parts, x, area.Top, z), false, kind.Floating)
				break
			end
		end
	end
end

local function areaFor(g: any, ground: any, blocked: { Rect }, portals: { Circle }): Area
	return {
		Ground = g.boxRect(ground, -0.5),
		Top = ground.Center.Y + ground.Size.Y / 2,
		Blocked = blocked,
		Portals = portals,
		Taken = {},
	}
end

local function zoneArea(g: any, layout: any, zone: string): Area
	local info = layout.Zones[zone]
	local whole = g.boxRect(info.Ground, 0)
	local half = DecorPlan.CORRIDOR_HALF
	local blocked = {
		g.boxRect(info.SpawnArea, 0),
		{ MinX = -half, MaxX = half, MinZ = whole.MinZ, MaxZ = whole.MaxZ },
	}
	if zone == "Beach" then
		table.insert(blocked, g.boxRect(layout.Observatory, 2))
		table.insert(blocked, g.boxRect(layout.Spawn, 2))
		if layout.Leaderboard then
			table.insert(blocked, g.boxRect(layout.Leaderboard, 3)) -- 순위 게시판 앞을 가리지 않는다 (Sprint 12)
		end
	end
	local portals = {}
	local portal = layout.Portals and layout.Portals[zone]
	if portal then
		table.insert(portals, { X = portal.X, Z = portal.Z, R = DecorPlan.PORTAL_CLEARANCE })
	end
	return areaFor(g, info.Ground, blocked, portals)
end

-- 장식 목록. 순서는 결정적이다(Hub, Path, 구역 이름순, 섬).
function DecorPlan.build(layout: any, kit: any): { DecorItem }
	local g = kit.Geometry
	local items: { DecorItem } = {}
	local rng = random(DecorPlan.SEED)
	local zones = {}
	for name in layout.Zones do
		table.insert(zones, name)
	end
	table.sort(zones)
	local areas: { [string]: Area } = {}
	for _, zone in zones do
		areas[zone] = zoneArea(g, layout, zone)
	end
	if areas.Beach then
		for _, placed in kit.Props.hub(layout, g, areas.Beach.Top) do
			if placed.Kind ~= "Dome" then
				table.insert(areas.Beach.Taken, g.footprint(placed.Parts))
			end
			add(items, "Hub", placed.Kind, placed.Parts, false, false)
		end
	end
	for _, placed in kit.Props.path(layout, g) do
		add(items, "Path", placed.Kind, placed.Parts, false, false)
	end
	for _, zone in zones do
		local portal = layout.Portals and layout.Portals[zone]
		if portal then
			placeClue(items, kit, zone, areas[zone], portal, rng)
		end
		for _, kind in kit.Shapes.Kinds[zone] or {} do
			scatter(items, g, zone, areas[zone], kind, rng)
		end
	end
	local island = layout.BonusIsland
	if island then
		local back = island.ReturnPortal
		local area = areaFor(g, island.Ground, { g.boxRect(island.SpawnArea, 0) }, {
			{ X = back.X, Z = back.Z, R = DecorPlan.PORTAL_CLEARANCE },
		})
		for _, kind in kit.Props.Kinds[DecorPlan.ISLAND] or {} do
			scatter(items, g, DecorPlan.ISLAND, area, kind, rng)
		end
	end
	return items
end

return table.freeze(DecorPlan)
