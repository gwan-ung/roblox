--!strict

-- 월드 배치 표 (.claude/harness/plan.md Sprint 3 D-S3-4, Sprint 4 D-S4-2).
-- 영역은 축 정렬 상자 { Center, Size }이고 단위는 studs. 서버 MapService가 이 표로 회색 상자 맵을 만든다.
--
-- 동선: 해변 바닥(높이 0) → 다리(높이 0, 구름숲 장벽을 지난다) → 계단 20칸(2 studs씩 올라 높이 40)
--       → 착지대 → 구름숲 바닥(높이 40). 장벽을 거치지 않고 구름숲에 닿는 길은 없다.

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
local BRIDGE_START_Z = -95 -- 해변 바닥의 끝
local BRIDGE_END_Z = -125

-- 해변 → 구름숲 길. 순서대로 이어진다.
local function buildPath()
	local path = {}
	-- 다리: 윗면 높이 0
	table.insert(
		path,
		box(
			vector(0, -0.5, (BRIDGE_START_Z + BRIDGE_END_Z) / 2),
			vector(PATH_WIDTH, 1, BRIDGE_START_Z - BRIDGE_END_Z)
		)
	)
	-- 계단: i번째 칸의 윗면 높이 2i, 바닥부터 채운 기둥
	for step = 1, STEP_COUNT do
		local top = step * STEP_RISE
		local z = BRIDGE_END_Z - STEP_DEPTH * (step - 0.5)
		table.insert(path, box(vector(0, top / 2, z), vector(PATH_WIDTH, top, STEP_DEPTH)))
	end
	-- 착지대: 계단 끝에서 구름숲 바닥까지
	local stairsEnd = BRIDGE_END_Z - STEP_DEPTH * STEP_COUNT
	local landingTop = STEP_COUNT * STEP_RISE
	table.insert(path, box(vector(0, landingTop - 0.5, stairsEnd - 5), vector(PATH_WIDTH, 1, 10)))
	return table.freeze(path)
end

local WorldLayout = table.freeze({
	-- 환전은 캐릭터가 이 상자(+ 판정 허용 오차) 안에 있을 때만 된다. 아래 면이 해변 바닥 윗면(0)이다.
	Observatory = box(vector(0, 6, -60), vector(24, 12, 24)),

	-- 플레이어 시작 위치 (해변)
	Spawn = box(vector(0, 0.5, 30), vector(8, 1, 8)),

	Zones = table.freeze({
		Beach = table.freeze({
			Ground = box(vector(0, -0.5, -20), vector(120, 1, 150)),
			SpawnArea = box(vector(0, 2, 0), vector(80, 2, 80)),
			ShardColor = color(200, 235, 255),
		}),
		CloudForest = table.freeze({
			Ground = box(vector(0, 39.5, -240), vector(90, 1, 90)),
			SpawnArea = box(vector(0, 42, -240), vector(70, 2, 70)),
			ShardColor = color(190, 140, 255),
			-- 해금 전에는 막혀 있는 입구. 다리 위를 가로막는다.
			Barrier = box(vector(0, 20, -110), vector(40, 40, 2)),
		}),
	}),

	-- 유성 조각 색 (Sprint 7). 서버 조각 파트와 클라이언트 유성우 타이머가 함께 쓴다.
	MeteorShardColor = color(255, 196, 64),

	Path = buildPath(),
	StepRise = STEP_RISE, -- 캐릭터가 오를 수 있는 이웃 칸 높이 차의 상한으로도 쓴다
})

return WorldLayout
