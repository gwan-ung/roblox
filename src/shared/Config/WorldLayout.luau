--!strict

-- 월드 배치 표 (.claude/harness/plan.md Sprint 3 D-S3-4, Sprint 4 D-S4-2, Sprint 8 D-S8-3).
-- 영역은 축 정렬 상자 { Center, Size }이고 단위는 studs. 서버 MapService가 이 표로 회색 상자 맵을 만든다.
--
-- 동선: 해변 바닥(높이 0) → 다리(구름숲 장벽) → 계단 20칸 → 착지대 → 구름숲 바닥(높이 40)
--       → 다리(오로라 고원 장벽) → 계단 20칸 → 착지대 → 오로라 고원 바닥(높이 80).
--       구역 사이 길은 LEGS 표로 같은 모양을 반복한다. 장벽을 거치지 않고 다음 구역에 닿는 길은 없다.

local function vector(x: number, y: number, z: number)
	return table.freeze({ X = x, Y = y, Z = z })
end

local function box(center, size)
	return table.freeze({ Center = center, Size = size })
end

local function color(r: number, g: number, b: number)
	return table.freeze({ R = r, G = g, B = b })
end

local PATH_WIDTH = 16
local STEP_RISE = 2
local STEP_DEPTH = 3
local STEP_COUNT = 20
local BRIDGE_LENGTH = 30
local LANDING_DEPTH = 10

-- 구역 사이 길: 이전 구역 바닥 끝(StartZ, 높이 Base)에서 시작한다
local LEGS = {
	{ StartZ = -190, Base = 0 }, -- 해변 → 구름숲 (Sprint 16: 해변 끝)
	{ StartZ = -470, Base = 40 }, -- 구름숲 → 오로라 고원 (Sprint 16: 구름숲 끝)
}

-- 다리 → 계단 → 착지대를 구역 순서대로 잇는다.
local function buildPath()
	local path = {}
	for _, leg in LEGS do
		local bridgeEnd = leg.StartZ - BRIDGE_LENGTH
		-- 다리: 윗면 높이 Base
		table.insert(
			path,
			box(
				vector(0, leg.Base - 0.5, leg.StartZ - BRIDGE_LENGTH / 2),
				vector(PATH_WIDTH, 1, BRIDGE_LENGTH)
			)
		)
		-- 계단: i번째 칸의 윗면 높이 Base + 2i, 다리 높이부터 채운 기둥
		for step = 1, STEP_COUNT do
			local rise = step * STEP_RISE
			local z = bridgeEnd - STEP_DEPTH * (step - 0.5)
			table.insert(
				path,
				box(vector(0, leg.Base + rise / 2, z), vector(PATH_WIDTH, rise, STEP_DEPTH))
			)
		end
		-- 착지대: 계단 끝에서 다음 구역 바닥까지
		local stairsEnd = bridgeEnd - STEP_DEPTH * STEP_COUNT
		local landingTop = leg.Base + STEP_COUNT * STEP_RISE
		table.insert(
			path,
			box(
				vector(0, landingTop - 0.5, stairsEnd - LANDING_DEPTH / 2),
				vector(PATH_WIDTH, 1, LANDING_DEPTH)
			)
		)
	end
	return table.freeze(path)
end

local WorldLayout = table.freeze({
	-- 환전은 캐릭터가 이 상자(+ 판정 허용 오차) 안에 있을 때만 된다. 아래 면이 해변 바닥 윗면(0)이다.
	Observatory = box(vector(0, 6, -150), vector(24, 12, 24)), -- Sprint 16: 해변 안, 다리(−190) 쪽

	-- 플레이어 시작 위치 (해변)
	Spawn = box(vector(0, 0.5, 66), vector(8, 1, 8)), -- 조각 영역(Z ≤ 60) 밖 (Sprint 16 평가 #3)
	-- 전체 순위 게시판 (Sprint 12 D-S12-7): 시작 지점 뒤 해변 앞쪽 가장자리. 앞면(−Z)이 시작 지점을 본다.
	Leaderboard = box(vector(0, 7, 80), vector(24, 14, 0.6)), -- 50명을 두 단(25명씩)으로 읽을 수 있는 크기 (평가 #1)

	Zones = table.freeze({
		Beach = table.freeze({
			Ground = box(vector(0, -0.5, -40), vector(240, 1, 300)), -- Sprint 16: 2배
			SpawnArea = box(vector(0, 2, -20), vector(160, 2, 160)),
			ShardCore = color(255, 255, 255),
			ShardGlow = color(140, 210, 255),
		}),
		CloudForest = table.freeze({
			Ground = box(vector(0, 39.5, -380), vector(180, 1, 180)),
			SpawnArea = box(vector(0, 42, -380), vector(140, 2, 140)),
			ShardCore = color(225, 200, 255),
			ShardGlow = color(150, 90, 255),
			-- 해금 전에는 막혀 있는 입구. 다리 위를 가로막는다.
			Barrier = box(vector(0, 20, -205), vector(40, 40, 2)), -- 첫 다리(−190 ~ −220) 가운데
		}),
		AuroraPlateau = table.freeze({
			Ground = box(vector(0, 79.5, -660), vector(180, 1, 180)),
			SpawnArea = box(vector(0, 82, -660), vector(140, 2, 140)),
			ShardCore = color(200, 255, 225),
			ShardGlow = color(40, 220, 170),
			Barrier = box(vector(0, 60, -485), vector(40, 40, 2)), -- 둘째 다리(−470 ~ −500) 가운데
		}),
	}),

	-- 조각 색 (Sprint 8 Z7): 구역마다 ShardCore(별 중심)·ShardGlow(테두리·빛), 유성 조각은 MeteorShard.
	-- 서버 조각 파트(최소 표시), 클라이언트 별 외형, 유성우 타이머가 함께 쓴다.
	MeteorShard = table.freeze({ Core = color(255, 240, 170), Glow = color(255, 150, 40) }),

	-- 숨은 보너스 구역 (Sprint 9 D-S9-1). 포털은 구역 바닥 가장자리 구석, 보너스 섬은 해변 북쪽 하늘(높이 200).
	Portals = table.freeze({
		Beach = vector(100, 1.5, 90),
		CloudForest = vector(-80, 41.5, -450),
		AuroraPlateau = vector(80, 81.5, -730),
	}),
	PortalSize = 3, -- 포털 고리 지름 (studs)
	BonusIsland = table.freeze({
		Ground = box(vector(0, 199.5, 300), vector(90, 1, 90)), -- Sprint 16: 1.5배
		SpawnArea = box(vector(0, 202, 300), vector(75, 2, 75)),
		Arrival = vector(0, 203, 270),
		ReturnPortal = vector(0, 201.5, 337.5),
	}),
	-- 보너스 별: 흰 중심, 테두리색은 별마다 돌아가며 써서 무지개빛을 낸다 (D-S9-7)
	BonusShard = table.freeze({
		Core = color(255, 255, 255),
		Glows = table.freeze({
			color(255, 90, 90),
			color(255, 190, 60),
			color(120, 255, 120),
			color(80, 180, 255),
			color(200, 110, 255),
		}),
	}),

	Path = buildPath(),
	StepRise = STEP_RISE, -- 캐릭터가 오를 수 있는 이웃 칸 높이 차의 상한으로도 쓴다
})

return WorldLayout
