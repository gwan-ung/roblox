--!strict

-- ArtConfig 테스트 (Sprint 10 TC6): 곳마다 분위기 값이 다 있고 범위 안이다. 소리는 내장 소리이고 음량이 작다.
local ArtConfig = require("./ArtConfig")
local WorldLayout = require("./WorldLayout")

local function isColor(c: any): boolean
	if type(c) ~= "table" then
		return false
	end
	for _, key in { "R", "G", "B" } do
		local v = c[key]
		if type(v) ~= "number" or v ~= v or v < 0 or v > 255 then
			return false
		end
	end
	return true
end

local COLOR_KEYS =
	{ "Ambient", "OutdoorAmbient", "FogColor", "AtmosphereColor", "AtmosphereDecay", "Tint" }

-- 곳 목록: 모든 구역과 보너스 섬
do
	local expected = { BonusIsland = true }
	for zone in WorldLayout.Zones :: any do
		expected[zone] = true
	end
	local seen = {}
	for _, place in ArtConfig.Places do
		assert(expected[place], `TC6 모르는 곳 {place}`)
		seen[place] = true
	end
	for place in expected do
		assert(seen[place], `TC6 곳 목록에 {place}가 있다`)
	end
	assert(seen[ArtConfig.DefaultPlace], "TC6 기본 곳이 목록에 있다")
end

do
	for _, place in ArtConfig.Places do
		local mood = (ArtConfig.Moods :: any)[place]
		assert(mood, `TC6 {place} 분위기`)
		for _, key in COLOR_KEYS do
			assert(isColor(mood[key]), `TC6 {place}.{key} 색`)
		end
		assert(mood.Density >= 0 and mood.Density <= 1, `TC6 {place} Density`)
		assert(mood.Haze >= 0 and mood.Haze <= 10, `TC6 {place} Haze`)
		assert(mood.Saturation >= -1 and mood.Saturation <= 1, `TC6 {place} Saturation`)
	end
	assert(
		isColor(ArtConfig.Meteor.Tint) and isColor(ArtConfig.Meteor.AtmosphereColor),
		"TC6 금빛 색"
	)
	assert(ArtConfig.Meteor.Mix > 0 and ArtConfig.Meteor.Mix <= 1, "TC6 금빛 비율")
	assert(ArtConfig.Transition > 0, "TC6 전환 시간")
end

do
	local names = {}
	for name, sound in ArtConfig.Sounds :: any do
		table.insert(names, name)
		assert(
			string.sub(sound.Id, 1, #"rbxasset://sounds/") == "rbxasset://sounds/",
			`TC6 {name}은 내장 소리`
		)
		assert(sound.Volume > 0 and sound.Volume <= 0.5, `TC6 {name} 음량 0~0.5`)
	end
	table.sort(names)
	assert(table.concat(names, ",") == "Catch,PortalEnter,ShowerWarning", "TC6 효과음은 3종")
end
