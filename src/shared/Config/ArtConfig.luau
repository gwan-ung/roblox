--!strict

-- 아트 맵 연출 값 (.claude/harness/plan.md Sprint 10 D-S10-5). 클라이언트 AmbienceController·SoundController가 쓴다.
-- 곳마다 하늘·빛 분위기, 유성우 금빛, 효과음. 모두 차분한 밤하늘 안에서 색만 다르다(spec A3). 색은 0~255 RGB.
-- 판정과는 관계없는 보기 값이다.

local function color(r: number, g: number, b: number)
	return table.freeze({ R = r, G = g, B = b })
end

export type Color = { R: number, G: number, B: number }
export type Mood = {
	Ambient: Color, -- Lighting.Ambient
	OutdoorAmbient: Color, -- Lighting.OutdoorAmbient
	FogColor: Color, -- Lighting.FogColor
	AtmosphereColor: Color, -- Atmosphere.Color
	AtmosphereDecay: Color, -- Atmosphere.Decay
	Density: number, -- Atmosphere.Density (0~1)
	Haze: number, -- Atmosphere.Haze (0~10)
	Tint: Color, -- ColorCorrectionEffect.TintColor
	Saturation: number, -- ColorCorrectionEffect.Saturation (-1~1)
}

local function mood(values: Mood): Mood
	return table.freeze(values)
end

local ArtConfig = table.freeze({
	-- 분위기가 바뀌는 데 걸리는 시간 (초)
	Transition = 2,
	-- 곳 이름은 WorldLayout.Zones의 구역 이름과 보너스 섬
	Places = table.freeze({ "Beach", "CloudForest", "AuroraPlateau", "BonusIsland" }),
	DefaultPlace = "Beach",
	Moods = table.freeze({
		-- 맑은 남색 밤하늘
		Beach = mood({
			Ambient = color(40, 45, 80),
			OutdoorAmbient = color(55, 62, 110),
			FogColor = color(20, 26, 58),
			AtmosphereColor = color(60, 75, 130),
			AtmosphereDecay = color(30, 35, 80),
			Density = 0.25,
			Haze = 0.5,
			Tint = color(235, 240, 255),
			Saturation = 0,
		}),
		-- 연보라 안개
		CloudForest = mood({
			Ambient = color(55, 45, 85),
			OutdoorAmbient = color(80, 65, 120),
			FogColor = color(45, 32, 75),
			AtmosphereColor = color(120, 95, 170),
			AtmosphereDecay = color(70, 50, 110),
			Density = 0.38,
			Haze = 2,
			Tint = color(245, 232, 255),
			Saturation = 0.05,
		}),
		-- 청록 빛이 도는 차가운 하늘
		AuroraPlateau = mood({
			Ambient = color(35, 55, 70),
			OutdoorAmbient = color(50, 85, 100),
			FogColor = color(15, 45, 55),
			AtmosphereColor = color(70, 150, 150),
			AtmosphereDecay = color(30, 90, 110),
			Density = 0.3,
			Haze = 1.2,
			Tint = color(225, 255, 250),
			Saturation = 0.1,
		}),
		-- 무지갯빛 (보너스 섬)
		BonusIsland = mood({
			Ambient = color(60, 45, 90),
			OutdoorAmbient = color(90, 70, 130),
			FogColor = color(50, 30, 80),
			AtmosphereColor = color(170, 110, 200),
			AtmosphereDecay = color(90, 140, 210),
			Density = 0.3,
			Haze = 1.5,
			Tint = color(255, 240, 255),
			Saturation = 0.2,
		}),
	}),
	-- 유성우 중에는 Tint·대기색을 이 금빛 쪽으로 Mix만큼 섞는다 (spec A4)
	Meteor = table.freeze({
		Tint = color(255, 225, 160),
		AtmosphereColor = color(255, 190, 110),
		Mix = 0.35,
	}),
	-- 효과음: Roblox 내장 소리만 쓴다(업로드 없음, spec A4). 음량 0~0.5.
	-- 내장 소리 종류가 적어 가장 가까운 것을 골랐다. 더 좋은 소리가 생기면 여기만 바꾼다.
	Sounds = table.freeze({
		Catch = table.freeze({ Id = "rbxasset://sounds/volume_slider.ogg", Volume = 0.4 }),
		ShowerWarning = table.freeze({
			Id = "rbxasset://sounds/impact_explosion_03.mp3",
			Volume = 0.2,
		}),
		PortalEnter = table.freeze({ Id = "rbxasset://sounds/impact_water.mp3", Volume = 0.35 }),
	}),
})

return ArtConfig
