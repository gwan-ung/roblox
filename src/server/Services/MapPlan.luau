--!strict

-- 맵 계획: WorldLayout → 만들 파트 명세 목록 (.claude/harness/plan.md D-S4-1, D-S4-5).
-- 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다. 인스턴스 생성은 MapService가 한다.
-- 색은 0~255 RGB, 재질은 Enum.Material 이름 문자열이다. 구조물에는 Neon을 쓰지 않는다(조각만 빛난다).

export type Vector = { X: number, Y: number, Z: number }
export type Color = { R: number, G: number, B: number }
export type PartSpec = {
	Name: string,
	Kind: string, -- Ground | Path | Barrier | Observatory | Spawn | Portal | Board
	Position: Vector,
	Size: Vector,
	Color: Color,
	Material: string,
	Transparency: number,
	CanCollide: boolean,
	CollisionGroup: string?,
	Zone: string?, -- Ground·Barrier·Portal의 구역 (섬 귀환 포털은 nil)
	Shape: string?, -- Enum.PartType 이름. 없으면 Block
}

local MapPlan = {}

-- 충돌 그룹 (Sprint 8 D-S8-2): 장벽은 구역마다 Barrier_<구역>, 캐릭터는 진행 단계마다 Progress_<n>.
-- 진행 단계 n인 캐릭터는 해금 순서 2..n 구역의 장벽과 충돌하지 않는다(해변은 장벽이 없다).
function MapPlan.barrierGroup(zone: string): string
	return `Barrier_{zone}`
end

function MapPlan.progressGroup(level: number): string
	return `Progress_{level}`
end

-- order: 해금 순서대로 구역 이름(Economy.zoneOrder). 진행 단계 level이 통과하는 장벽 구역 목록.
-- 범위 밖 level은 1(아무것도 통과하지 않음)과 #order(전부 통과) 사이로 자른다.
function MapPlan.passableZones(order: { string }, level: number): { string }
	local result = {}
	local last = if level == level then math.clamp(math.floor(level), 1, #order) else 1
	for index = 2, last do
		table.insert(result, order[index])
	end
	return result
end

-- 아트 맵 (Sprint 10 D-S10-3): 크기·위치·충돌은 그대로 두고 색과 재질만 곳에 맞춘다. 밤 조명 아래에서 조각보다 눈에 띄지 않게 채도를 낮춘다.
local PALETTE = table.freeze({
	Beach = { R = 120, G = 108, B = 88 }, -- 모래
	CloudForest = { R = 62, G = 86, B = 72 }, -- 이끼 낀 풀
	AuroraPlateau = { R = 150, G = 165, B = 185 }, -- 눈
	Path = { R = 85, G = 88, B = 105 }, -- 돌다리
	Observatory = { R = 150, G = 155, B = 175 },
	Roof = { R = 95, G = 100, B = 130 },
	Spawn = { R = 100, G = 105, B = 135 },
	Island = { R = 120, G = 110, B = 170 }, -- 보너스 섬 바닥 (Sprint 9)
	Portal = { R = 190, G = 225, B = 255 },
	Board = { R = 70, G = 55, B = 45 }, -- 순위 게시판 (Sprint 12)
})

local MATERIAL = table.freeze({
	Beach = "Sand",
	CloudForest = "Grass",
	AuroraPlateau = "Snow",
	Path = "Slate",
	Barrier = "ForceField",
	Observatory = "Marble",
	Spawn = "Slate",
	Island = "Glacier",
})

MapPlan.PORTAL_KIND = "Portal"
MapPlan.RETURN_PORTAL = "BonusReturnPortal"
MapPlan.LEADERBOARD = "LeaderboardBoard"
local DEFAULT_GROUND = { R = 50, G = 52, B = 80 }
local DEFAULT_MATERIAL = "SmoothPlastic"

local function withMaterial(spec: PartSpec, key: string): PartSpec
	spec.Material = (MATERIAL :: any)[key] or DEFAULT_MATERIAL
	return spec
end

local function vector(x: number, y: number, z: number): Vector
	return { X = x, Y = y, Z = z }
end

local function part(
	name: string,
	kind: string,
	center: Vector,
	size: Vector,
	color: Color
): PartSpec
	return {
		Name = name,
		Kind = kind,
		Position = vector(center.X, center.Y, center.Z),
		Size = vector(size.X, size.Y, size.Z),
		Color = { R = color.R, G = color.G, B = color.B },
		Material = DEFAULT_MATERIAL,
		Transparency = 0,
		CanCollide = true,
		CollisionGroup = nil,
		Zone = nil,
		Shape = nil,
	}
end

-- 관측소: 바닥판 + 기둥 4개 + 지붕. 판정 영역(layout.Observatory) 안에 들어간다.
local function observatory(parts: { PartSpec }, area: any)
	local c, s = area.Center, area.Size
	local floorY = c.Y - s.Y / 2
	table.insert(
		parts,
		withMaterial(
			part(
				"ObservatoryFloor",
				"Observatory",
				vector(c.X, floorY + 0.2, c.Z),
				vector(s.X, 0.4, s.Z),
				PALETTE.Observatory
			),
			"Observatory"
		)
	)
	local pillarHeight = s.Y - 2
	local inset = 1.5
	local index = 0
	for _, dx in { -1, 1 } do
		for _, dz in { -1, 1 } do
			index += 1
			local x = c.X + dx * (s.X / 2 - inset)
			local z = c.Z + dz * (s.Z / 2 - inset)
			table.insert(
				parts,
				withMaterial(
					part(
						`ObservatoryPillar{index}`,
						"Observatory",
						vector(x, floorY + 0.4 + pillarHeight / 2, z),
						vector(1.5, pillarHeight, 1.5),
						PALETTE.Observatory
					),
					"Observatory"
				)
			)
		end
	end
	table.insert(
		parts,
		withMaterial(
			part(
				"ObservatoryRoof",
				"Observatory",
				vector(c.X, floorY + 0.4 + pillarHeight + 0.5, c.Z),
				vector(s.X, 1, s.Z),
				PALETTE.Roof
			),
			"Observatory"
		)
	)
end

-- WorldLayout으로 만들 파트 명세 목록을 돌려준다. 순서는 결정적이다(구역 이름순).
function MapPlan.build(layout: any): { PartSpec }
	local parts: { PartSpec } = {}
	local zoneNames = {}
	for name in layout.Zones do
		table.insert(zoneNames, name)
	end
	table.sort(zoneNames)

	for _, zone in zoneNames do
		local info = layout.Zones[zone]
		local ground = part(
			`{zone}Ground`,
			"Ground",
			info.Ground.Center,
			info.Ground.Size,
			(PALETTE :: any)[zone] or DEFAULT_GROUND
		)
		ground.Zone = zone
		table.insert(parts, withMaterial(ground, zone))
		if info.Barrier then
			-- 장벽 색은 그 구역 조각의 테두리색이라 어느 구역으로 가는 장벽인지 보인다 (Sprint 8 Z7)
			local barrier = part(
				`{zone}Barrier`,
				"Barrier",
				info.Barrier.Center,
				info.Barrier.Size,
				info.ShardGlow
			)
			withMaterial(barrier, "Barrier")
			barrier.Transparency = 0.5
			barrier.CollisionGroup = MapPlan.barrierGroup(zone)
			barrier.Zone = zone
			table.insert(parts, barrier)
		end
	end

	for index, step in layout.Path do
		table.insert(
			parts,
			withMaterial(part(`Path{index}`, "Path", step.Center, step.Size, PALETTE.Path), "Path")
		)
	end

	observatory(parts, layout.Observatory)

	-- 숨은 보너스 구역 (Sprint 9 D-S9-1): 섬 바닥, 구역 포털(세운 원판), 섬 귀환 포털. 포털은 지나갈 수 있다.
	local island = layout.BonusIsland
	if island then
		table.insert(
			parts,
			withMaterial(
				part(
					"BonusIslandGround",
					"Ground",
					island.Ground.Center,
					island.Ground.Size,
					PALETTE.Island
				),
				"Island"
			)
		)
		local function portal(name: string, center: Vector, zone: string?)
			local size = layout.PortalSize
			local spec =
				part(name, MapPlan.PORTAL_KIND, center, vector(0.4, size, size), PALETTE.Portal)
			spec.Shape = "Cylinder"
			spec.Material = "Glass"
			spec.Transparency = 0.35
			spec.CanCollide = false
			spec.Zone = zone
			table.insert(parts, spec)
		end
		local portalZones = {}
		for zone in layout.Portals do
			table.insert(portalZones, zone)
		end
		table.sort(portalZones)
		for _, zone in portalZones do
			portal(`{zone}Portal`, layout.Portals[zone], zone)
		end
		portal(MapPlan.RETURN_PORTAL, island.ReturnPortal, nil)
	end

	table.insert(
		parts,
		withMaterial(
			part("Spawn", "Spawn", layout.Spawn.Center, layout.Spawn.Size, PALETTE.Spawn),
			"Spawn"
		)
	)
	-- 전체 순위 게시판 판 (Sprint 12): LeaderboardService가 앞면에 SurfaceGui를 단다
	if layout.Leaderboard then
		local board = part(
			MapPlan.LEADERBOARD,
			"Board",
			layout.Leaderboard.Center,
			layout.Leaderboard.Size,
			PALETTE.Board
		)
		board.Material = "WoodPlanks"
		table.insert(parts, board)
	end
	return parts
end

return table.freeze(MapPlan)
