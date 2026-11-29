--!strict

-- Ambience 테스트 (Sprint 10 TC4·TC5). 실제 WorldLayout과 ArtConfig로 검사한다.
local Ambience = require("./Ambience")
local ArtConfig = require("../../shared/Config/ArtConfig")
local WorldLayout = require("../../shared/Config/WorldLayout")

local DEFAULT = ArtConfig.DefaultPlace

local function at(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

-- TC4 구역 판정
do
	assert(Ambience.place(WorldLayout, at(0, 1, 0), nil, DEFAULT) == "Beach", "TC4 해변")
	assert(
		Ambience.place(WorldLayout, at(0, 41, -240), "Beach", DEFAULT) == "CloudForest",
		"TC4 구름숲"
	)
	assert(
		Ambience.place(WorldLayout, at(0, 81, -430), "Beach", DEFAULT) == "AuroraPlateau",
		"TC4 오로라 고원"
	)
	assert(
		Ambience.place(WorldLayout, at(0, 201, 300), "Beach", DEFAULT) == "BonusIsland",
		"TC4 보너스 섬"
	)
	-- 길 위(계단 중간)와 바닥 밖은 직전 값
	assert(
		Ambience.place(WorldLayout, at(0, 20, -140), "CloudForest", DEFAULT) == "CloudForest",
		"TC4 길 위는 직전 유지"
	)
	assert(
		Ambience.place(WorldLayout, at(500, 1, 500), "AuroraPlateau", DEFAULT) == "AuroraPlateau",
		"TC4 바닥 밖은 직전 유지"
	)
	assert(
		Ambience.place(WorldLayout, at(0, 20, -140), nil, DEFAULT) == DEFAULT,
		"TC4 직전 없음"
	)
	-- 바닥 위로 너무 높거나 아래로 떨어지면 그 곳이 아니다
	assert(
		Ambience.place(WorldLayout, at(0, 60, 0), "CloudForest", DEFAULT) == "CloudForest",
		"TC4 해변 위 높은 곳"
	)
	assert(
		Ambience.place(WorldLayout, at(0, -20, 0), "CloudForest", DEFAULT) == "CloudForest",
		"TC4 해변 아래로 떨어짐"
	)
	-- 잘못된 좌표
	local nan = 0 / 0
	assert(
		Ambience.place(WorldLayout, at(nan, 1, 0), "AuroraPlateau", DEFAULT) == "AuroraPlateau",
		"TC4 NaN"
	)
	assert(Ambience.place(WorldLayout, at(math.huge, 1, 0), nil, DEFAULT) == DEFAULT, "TC4 inf")
	assert(Ambience.place(WorldLayout, nil, "Beach", DEFAULT) == "Beach", "TC4 위치 없음")
	assert(Ambience.place(WorldLayout, "x", nil, DEFAULT) == DEFAULT, "TC4 잘못된 타입")
end

-- TC5 전환과 유성우 금빛
do
	local d = ArtConfig.Transition
	assert(d == 2, "TC5 전환 2초")
	assert(Ambience.alpha(0, d) == 0, "TC5 0초")
	assert(math.abs(Ambience.alpha(1, d) - 0.5) < 1e-9, "TC5 1초는 중간")
	assert(Ambience.alpha(2, d) == 1 and Ambience.alpha(9, d) == 1, "TC5 2초 이상")
	assert(Ambience.alpha(-1, d) == 0 and Ambience.alpha(0 / 0, d) == 0, "TC5 음수·NaN 시간")
	assert(Ambience.alpha(math.huge, d) == 1, "TC5 +inf 시간은 목표값")
	assert(Ambience.alpha(-math.huge, d) == 0, "TC5 -inf 시간은 시작값")
	assert(Ambience.alpha(1, 0) == 1 and Ambience.alpha(1, 0 / 0) == 1, "TC5 잘못된 길이")

	local beach = ArtConfig.Moods.Beach
	local forest = ArtConfig.Moods.CloudForest
	local start = Ambience.blend(beach, forest, 0)
	local finish = Ambience.blend(beach, forest, 1)
	local half = Ambience.blend(beach, forest, 0.5)
	assert(start.Ambient.R == beach.Ambient.R and start.Density == beach.Density, "TC5 시작값")
	assert(finish.Ambient.R == forest.Ambient.R and finish.Haze == forest.Haze, "TC5 목표값")
	local function between(v: number, a: number, b: number): boolean
		return v >= math.min(a, b) - 1e-9 and v <= math.max(a, b) + 1e-9
	end
	assert(between(half.Ambient.R, beach.Ambient.R, forest.Ambient.R), "TC5 중간 색")
	assert(between(half.Density, beach.Density, forest.Density), "TC5 중간 밀도")
	local clamped = Ambience.blend(beach, forest, 5)
	assert(clamped.Haze == forest.Haze, "TC5 t는 1로 자른다")
	local nanBlend = Ambience.blend(beach, forest, 0 / 0)
	assert(nanBlend.Haze == beach.Haze, "TC5 NaN t는 0")

	local meteor = ArtConfig.Meteor
	local quiet = Ambience.withMeteor(beach, meteor, false)
	assert(
		quiet.Tint.G == beach.Tint.G and quiet ~= beach,
		"TC5 유성우 아님은 그대로(새 표)"
	)
	local gold = Ambience.withMeteor(beach, meteor, true)
	assert(between(gold.Tint.B, beach.Tint.B, meteor.Tint.B), "TC5 금빛이 섞인다")
	assert(gold.Tint.B ~= beach.Tint.B, "TC5 금빛 색조가 바뀐다")
	assert(gold.Density == beach.Density, "TC5 금빛은 색만 바꾼다")
end
