--!strict

-- 보너스 섬·시작 지점·관측소·길 장식 (.claude/harness/plan.md Sprint 10 D-S10-1, D-S10-4).
-- 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다. 기하 도구 g = DecorGeometry를 인자로 받는다.
--   Kinds.BonusIsland: 섬에 무작위로 놓는 종류(DecorShapes.Kinds와 같은 모양)
--   hub: 관측소 지붕 위 돔·망원경, 통로 옆 가로등, 화분 — 정해진 자리
--   path: 다리 양옆 난간 기둥·난간대·등불 — 다리 상자에서 계산

export type Placed = { Kind: string, Parts: { any } }

local DecorProps = {}

local PASTEL = {
	{ 255, 170, 170 },
	{ 255, 215, 150 },
	{ 170, 240, 180 },
	{ 160, 200, 255 },
	{ 215, 170, 255 },
}

local function pastel(g: any, n: number): any
	local rgb = PASTEL[(n - 1) % #PASTEL + 1]
	return g.c(rgb[1], rgb[2], rgb[3])
end

-- 보너스 섬 -----------------------------------------------------------

local function floatingCrystal(rng: () -> number, n: number, g: any): { any }
	local h = 5 + rng() * 5
	local color = pastel(g, n)
	return {
		g.part(
			g.v(0, h, 0),
			g.v(1.6, 1.6, 1.6),
			color,
			"Glass",
			{ Rot = g.v(45, rng() * 90, 45), Trans = 0.2 }
		),
		g.part(
			g.v(0.9, h + 1.2, 0.4),
			g.v(0.9, 0.9, 0.9),
			color,
			"Glass",
			{ Rot = g.v(45, rng() * 90, 45), Trans = 0.2 }
		),
	}
end

local function starPillar(_rng: () -> number, n: number, g: any): { any }
	local color = pastel(g, n)
	return {
		g.part(g.v(0, 2.5, 0), g.v(0.8, 5, 0.8), g.c(200, 195, 225), "Marble"),
		g.ball(g.v(0, 5.7, 0), 1.4, color, "Glass", {
			Trans = 0.1,
			Light = { Color = color, Brightness = 1, Range = 10 },
		}),
	}
end

local function edgeStone(rng: () -> number, _n: number, g: any): { any }
	local h = 1.2 + rng() * 0.6
	local size = g.v(2 + rng(), h, 2)
	return {
		g.part(
			g.v(0, h / 2 - 0.2, 0),
			size,
			g.c(150, 140, 170),
			"Limestone",
			{ Rot = g.v(0, rng() * 90, 0) }
		),
	}
end

DecorProps.Kinds = table.freeze({
	BonusIsland = {
		{ Kind = "FloatingCrystal", Count = 16, Floating = true, Build = floatingCrystal },
		{
			Kind = "StarPillar",
			Count = 8, -- 광원 8개(곳마다 8개 이하, Sprint 16)
			Floating = false,
			Build = starPillar,
		},
		{ Kind = "EdgeStone", Count = 16, Floating = false, Build = edgeStone },
	},
})

-- 시작 지점·관측소 ----------------------------------------------------

-- 관측소 지붕 위 돔과 망원경. y = 0이 지붕 윗면이다.
local function dome(g: any): { any }
	local stone = g.c(120, 125, 160)
	local upright = { Rot = g.UPRIGHT, Shape = "Cylinder" }
	return {
		g.part(g.v(0, 0.6, 0), g.v(1.2, 18, 18), stone, "Marble", upright),
		g.part(g.v(0, 1.8, 0), g.v(1.2, 13, 13), stone, "Marble", upright),
		g.part(g.v(0, 3, 0), g.v(1.2, 7, 7), stone, "Marble", upright),
		g.part(
			g.v(2.5, 5, 0),
			g.v(6, 1.2, 1.2),
			g.c(110, 115, 140),
			"Metal",
			{ Rot = g.v(0, 0, 35), Shape = "Cylinder" }
		),
	}
end

local function lamp(g: any): { any }
	return {
		g.part(
			g.v(0, 3.5, 0),
			g.v(7, 0.4, 0.4),
			g.c(60, 62, 75),
			"Metal",
			{ Rot = g.UPRIGHT, Shape = "Cylinder" }
		),
		g.ball(g.v(0, 7.4, 0), 1.2, g.c(255, 230, 180), "Glass", {
			Trans = 0.1,
			Light = { Color = g.c(255, 210, 150), Brightness = 1, Range = 12 },
		}),
	}
end

local function planter(g: any): { any }
	return {
		g.part(g.v(0, 0.5, 0), g.v(3, 1, 1.5), g.c(90, 70, 55), "Wood"),
		g.ball(g.v(-0.7, 1.2, 0), 0.8, g.c(190, 140, 170), "SmoothPlastic"),
		g.ball(g.v(0.7, 1.2, 0), 0.8, g.c(140, 160, 210), "SmoothPlastic"),
	}
end

-- 관측소 중심 기준(X, Z 차이). Sprint 16: 관측소가 옮겨져도 함께 옮겨진다(이전에는 해변 좌표를 박아 둠)
local LAMPS = { { 12, 16 }, { -12, 16 }, { 12, -22 }, { -12, -22 }, { 12, -32 }, { -12, -32 } }
local PLANTERS = { { 17, 4 }, { -17, 4 }, { 17, -4 }, { -17, -4 } }

-- top: 해변 바닥 윗면. 관측소 지붕 윗면은 MapPlan 관측소 모양에서 정해진다(판정 영역 윗면 − 0.6).
function DecorProps.hub(layout: any, g: any, top: number): { Placed }
	local obs = layout.Observatory
	local roofTop = obs.Center.Y + obs.Size.Y / 2 - 0.6
	local placed: { Placed } = {
		{ Kind = "Dome", Parts = g.moved(dome(g), obs.Center.X, roofTop, obs.Center.Z) },
	}
	for _, spot in LAMPS do
		table.insert(placed, {
			Kind = "Lamp",
			Parts = g.moved(lamp(g), obs.Center.X + spot[1], top, obs.Center.Z + spot[2]),
		})
	end
	for _, spot in PLANTERS do
		table.insert(placed, {
			Kind = "Planter",
			Parts = g.moved(planter(g), obs.Center.X + spot[1], top, obs.Center.Z + spot[2]),
		})
	end
	return placed
end

-- 길 ------------------------------------------------------------------

local BRIDGE_MIN_LENGTH = 20 -- 이보다 긴 길 상자가 다리다
local POST_SPACING = 6
local POSTS_PER_SIDE = 5
local BARRIER_GAP = 3 -- 장벽 중심에서 이만큼 안의 기둥은 뺀다

-- 다리 옆 기둥 사이를 난간대로 잇고, 양 끝 기둥에 등불을 단다. 장벽을 사이에 둔 기둥은 잇지 않는다.
function DecorProps.path(layout: any, g: any): { Placed }
	local barriers = {}
	for _, info in layout.Zones do
		if info.Barrier then
			table.insert(barriers, info.Barrier.Center.Z)
		end
	end
	local wood = g.c(90, 80, 70)
	local placed: { Placed } = {}
	for _, step in layout.Path do
		if step.Size.Z >= BRIDGE_MIN_LENGTH then
			local top = step.Center.Y + step.Size.Y / 2
			local maxZ = step.Center.Z + step.Size.Z / 2
			for _, side in { 1, -1 } do
				local x = side * (step.Size.X / 2 + 0.6)
				local posts = {}
				for k = 0, POSTS_PER_SIDE - 1 do
					local z = maxZ - 3 - POST_SPACING * k
					local clear = true
					for _, bz in barriers do
						clear = clear and math.abs(z - bz) >= BARRIER_GAP
					end
					if clear then
						table.insert(posts, z)
						local post = { g.part(g.v(0, 1, 0), g.v(0.5, 3, 0.5), wood, "Wood") }
						table.insert(
							placed,
							{ Kind = "RailPost", Parts = g.moved(post, x, top, z) }
						)
					end
				end
				for i = 1, #posts - 1 do
					local a, b = posts[i], posts[i + 1]
					if a - b <= POST_SPACING then
						local rail = { g.part(g.v(0, 2.3, 0), g.v(0.3, 0.3, a - b), wood, "Wood") }
						table.insert(
							placed,
							{ Kind = "Rail", Parts = g.moved(rail, x, top, (a + b) / 2) }
						)
					end
				end
				for _, z in { posts[1], posts[#posts] } do
					local lantern = {
						g.ball(g.v(0, 2.9, 0), 0.7, g.c(255, 220, 160), "Glass", {
							Trans = 0.1,
							Light = { Color = g.c(255, 200, 140), Brightness = 0.8, Range = 10 },
						}),
					}
					table.insert(placed, { Kind = "Lantern", Parts = g.moved(lantern, x, top, z) })
				end
			end
		end
	end
	return placed
end

return table.freeze(DecorProps)
