--!strict

-- 구역 장식 모양 (.claude/harness/plan.md Sprint 10 D-S10-1). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 해변·구름숲·오로라 고원의 무작위 장식 종류와 숨은 포털 단서. 보너스 섬·관측소·길은 DecorProps에 있다.
-- 모양은 (난수, 순번, 기하 도구 g = DecorGeometry)를 받아 원점 기준 파트 목록을 돌려준다. y = 0이 바닥 윗면이다.
-- 장식은 보기 요소다: 충돌·판정 속성은 DecorService가 모두 끈다(spec A5). 구조물처럼 Neon은 쓰지 않는다.

export type Random = () -> number
export type Kind = {
	Kind: string,
	Count: number,
	Floating: boolean, -- 떠 있는 종류(바닥 위 3~25 studs)
	Build: (Random, number, any) -> { any },
}

local DecorShapes = {}

-- 해변 ----------------------------------------------------------------

local function palm(rng: Random, _n: number, g: any): { any }
	local parts = {}
	local lean = rng() * math.pi * 2
	local top = g.v(0, 0, 0)
	for i = 1, 4 do
		top =
			g.v(math.cos(lean) * 0.4 * (i - 1), 1.5 + 2.8 * (i - 1), math.sin(lean) * 0.4 * (i - 1))
		table.insert(parts, g.part(top, g.v(1.1, 3, 1.1), g.c(95, 75, 58), "Wood"))
	end
	local crown = g.v(top.X, top.Y + 1.4, top.Z)
	for k = 0, 4 do
		local yaw = k * 72 + rng() * 20
		local r = math.rad(yaw)
		local center = g.v(crown.X + math.cos(r) * 2.6, crown.Y - 0.6, crown.Z - math.sin(r) * 2.6)
		local leaf = g.part(
			center,
			g.v(5.5, 0.3, 1.5),
			g.c(55, 95, 70),
			"LeafyGrass",
			{ Rot = g.v(0, yaw, -22) }
		)
		table.insert(parts, leaf)
	end
	table.insert(
		parts,
		g.ball(g.v(crown.X + 0.5, crown.Y - 0.9, crown.Z), 0.8, g.c(90, 70, 50), "Wood")
	)
	table.insert(
		parts,
		g.ball(g.v(crown.X - 0.4, crown.Y - 1, crown.Z + 0.4), 0.8, g.c(90, 70, 50), "Wood")
	)
	return parts
end

local function rock(rng: Random, _n: number, g: any): { any }
	local s = 2 + rng() * 2.5
	local color = g.c(70, 72, 80)
	return {
		g.part(g.v(0, s * 0.35 - 0.3, 0), g.v(s, s * 0.7, s * 0.9), color, "Slate", {
			Rot = g.v(0, rng() * 90, rng() * 12 - 6),
		}),
		g.part(
			g.v(s * 0.65, s * 0.15 - 0.2, s * 0.3),
			g.v(s * 0.45, s * 0.3, s * 0.4),
			color,
			"Slate",
			{
				Rot = g.v(0, rng() * 90, 0),
			}
		),
	}
end

local function shells(rng: Random, _n: number, g: any): { any }
	local parts = {}
	for k = 1, 3 do
		local size = 0.6 + rng() * 0.3
		local a = k * 2.1 + rng()
		local at = g.v(math.cos(a) * 0.7, size / 2 - 0.1, math.sin(a) * 0.7)
		table.insert(parts, g.ball(at, size, g.c(200, 170, 160), "Marble"))
	end
	return parts
end

-- 포털 단서: 조개 다섯 개가 고리를 이루고 가운데 작은 유리 구슬
local function beachClue(_rng: Random, _n: number, g: any): { any }
	local parts = {}
	for k = 0, 4 do
		local a = math.rad(k * 72)
		table.insert(
			parts,
			g.ball(g.v(math.cos(a), 0.2, math.sin(a)), 0.55, g.c(225, 205, 195), "Marble")
		)
	end
	table.insert(parts, g.ball(g.v(0, 0.35, 0), 0.8, g.c(170, 210, 235), "Glass", { Trans = 0.2 }))
	return parts
end

-- 구름숲 --------------------------------------------------------------

local function cloudPuff(rng: Random, _n: number, g: any): { any }
	local h = 8 + rng() * 12
	local white = g.c(215, 205, 235)
	return {
		g.ball(g.v(-2, h, 0), 4, white, "SmoothPlastic", { Trans = 0.25 }),
		g.ball(g.v(0, h + 0.5, 0.3), 5, white, "SmoothPlastic", { Trans = 0.25 }),
		g.ball(g.v(2.2, h, -0.2), 3.5, white, "SmoothPlastic", { Trans = 0.25 }),
	}
end

local function tree(rng: Random, _n: number, g: any): { any }
	local leaf = g.c(55, 90 + math.floor(rng() * 15), 75)
	return {
		g.part(g.v(0, 4, 0), g.v(1.4, 8, 1.4), g.c(70, 55, 50), "Wood"),
		g.ball(g.v(0, 9, 0), 6, leaf, "LeafyGrass"),
		g.ball(g.v(1.8, 8, 1), 4.5, leaf, "LeafyGrass"),
		g.ball(g.v(-1.6, 8.5, -1.2), 4.5, leaf, "LeafyGrass"),
	}
end

-- 버섯은 홀수 번째만 빛난다(Sprint 16 변경 이력: 12개로 늘리되 광원은 6개, 곳마다 광원 8개 이하 유지)
local function mushroom(_rng: Random, n: number, g: any): { any }
	local stem = { Rot = g.UPRIGHT, Shape = "Cylinder" }
	return {
		g.part(g.v(0, 0.8, 0), g.v(1.6, 0.45, 0.45), g.c(200, 190, 215), "SmoothPlastic", stem),
		g.part(g.v(0, 1.75, 0), g.v(0.5, 2.2, 2.2), g.c(150, 110, 220), "Glass", {
			Rot = g.UPRIGHT,
			Shape = "Cylinder",
			Trans = 0.15,
			Light = if n % 2 == 1
				then { Color = g.c(170, 120, 255), Brightness = 0.8, Range = 10 }
				else nil,
		}),
	}
end

-- 포털 단서: 빛나지 않는 작은 버섯 세 개
local function cloudClue(_rng: Random, _n: number, g: any): { any }
	local parts = {}
	for k = 0, 2 do
		local a = math.rad(k * 120)
		local x, z = math.cos(a) * 0.9, math.sin(a) * 0.9
		local upright = { Rot = g.UPRIGHT, Shape = "Cylinder" }
		table.insert(
			parts,
			g.part(
				g.v(x, 0.4, z),
				g.v(0.8, 0.25, 0.25),
				g.c(200, 190, 215),
				"SmoothPlastic",
				upright
			)
		)
		table.insert(
			parts,
			g.part(g.v(x, 0.85, z), g.v(0.3, 1, 1), g.c(190, 160, 240), "SmoothPlastic", upright)
		)
	end
	return parts
end

-- 오로라 고원 ---------------------------------------------------------

local function crystal(rng: Random, _n: number, g: any): { any }
	local parts = {}
	for k = 1, 3 do
		local h = 4 + rng() * 3
		local a = k * 2.1
		local at = g.v(math.cos(a) * 0.6, h / 2 - 0.4, math.sin(a) * 0.6)
		table.insert(
			parts,
			g.part(at, g.v(1, h, 1), g.c(170, 225, 235), "Ice", {
				Rot = g.v(rng() * 24 - 12, rng() * 90, rng() * 24 - 12),
				Trans = 0.15,
			})
		)
	end
	return parts
end

local function lightPillar(_rng: Random, _n: number, g: any): { any }
	return {
		g.part(g.v(0, 6, 0), g.v(12, 1.2, 1.2), g.c(120, 230, 210), "Glass", {
			Rot = g.UPRIGHT,
			Shape = "Cylinder",
			Trans = 0.45,
			Light = { Color = g.c(90, 230, 200), Brightness = 1.2, Range = 14 },
		}),
	}
end

local function snowRock(rng: Random, _n: number, g: any): { any }
	local s = 2 + rng() * 2
	return {
		g.part(g.v(0, s * 0.35 - 0.3, 0), g.v(s, s * 0.7, s * 0.9), g.c(80, 85, 95), "Slate"),
		g.part(g.v(0, s * 0.7 - 0.15, 0), g.v(s * 0.9, 0.3, s * 0.8), g.c(215, 225, 235), "Snow"),
	}
end

-- 포털 단서: 작은 얼음 결정 세 개
local function auroraClue(_rng: Random, _n: number, g: any): { any }
	local parts = {}
	for k = 0, 2 do
		local a = math.rad(k * 120)
		local at = g.v(math.cos(a) * 0.7, 0.6, math.sin(a) * 0.7)
		local options = { Rot = g.v(10, k * 40, 10), Trans = 0.1 }
		table.insert(parts, g.part(at, g.v(0.45, 1.4, 0.45), g.c(190, 235, 245), "Ice", options))
	end
	return parts
end

-- 곳마다 무작위로 놓는 종류 (spec A2: 곳마다 3~4종)
DecorShapes.Kinds = table.freeze({
	Beach = {
		{ Kind = "PalmTree", Count = 12, Floating = false, Build = palm },
		{ Kind = "Rock", Count = 16, Floating = false, Build = rock },
		{ Kind = "Shells", Count = 12, Floating = false, Build = shells },
	},
	CloudForest = {
		{ Kind = "CloudPuff", Count = 16, Floating = true, Build = cloudPuff },
		{ Kind = "Tree", Count = 14, Floating = false, Build = tree },
		{
			Kind = "Mushroom",
			Count = 12, -- 홀수 번째만 빛난다(광원 6개, Sprint 16 변경 이력)
			Floating = false,
			Build = mushroom,
		},
	},
	AuroraPlateau = {
		{ Kind = "IceCrystal", Count = 16, Floating = false, Build = crystal },
		{
			Kind = "LightPillar",
			Count = 8, -- 광원 8개(곳마다 8개 이하, Sprint 16)
			Floating = false,
			Build = lightPillar,
		},
		{ Kind = "SnowRock", Count = 16, Floating = false, Build = snowRock },
	},
} :: { [string]: { Kind } })

-- 숨은 포털 단서 (spec A6)
DecorShapes.Clues = table.freeze({
	Beach = beachClue,
	CloudForest = cloudClue,
	AuroraPlateau = auroraClue,
} :: { [string]: (Random, number, any) -> { any } })

return table.freeze(DecorShapes)
