--!strict

-- 구역별 하늘·빛 분위기 규칙 (.claude/harness/plan.md Sprint 10 D-S10-5, D-S10-7).
-- 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다. 값 표(ArtConfig)와 배치 표(WorldLayout)는 인자로 받는다.
--   place: 캐릭터 위치 → 지금 곳(구역 이름 또는 BonusIsland). 길 위·바닥 밖이면 직전 곳을 유지한다.
--   alpha / blend: 전환 진행률과 두 분위기 사이의 값.
--   withMeteor: 유성우 중이면 금빛을 섞는다.

export type Color = { R: number, G: number, B: number }
export type Mood = {
	Ambient: Color,
	OutdoorAmbient: Color,
	FogColor: Color,
	AtmosphereColor: Color,
	AtmosphereDecay: Color,
	Density: number,
	Haze: number,
	Tint: Color,
	Saturation: number,
}
export type Meteor = { Tint: Color, AtmosphereColor: Color, Mix: number }

local Ambience = {}

Ambience.ISLAND = "BonusIsland"
Ambience.BELOW = 5 -- 바닥 윗면보다 이만큼 아래까지 그 곳으로 본다
Ambience.ABOVE = 40 -- 바닥 윗면보다 이만큼 위까지 그 곳으로 본다

local function finite(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function onGround(ground: any, position: any): boolean
	local c, s = ground.Center, ground.Size
	local top = c.Y + s.Y / 2
	return math.abs(position.X - c.X) <= s.X / 2
		and math.abs(position.Z - c.Z) <= s.Z / 2
		and position.Y >= top - Ambience.BELOW
		and position.Y <= top + Ambience.ABOVE
end

-- 지금 곳. position이 없거나 좌표가 유한하지 않거나 어느 바닥 위도 아니면 previous, previous도 없으면 fallback.
-- 구역은 이름순으로 확인해 결과가 결정적이다.
function Ambience.place(layout: any, position: any, previous: string?, fallback: string): string
	local keep = previous or fallback
	if
		type(position) ~= "table"
		or not finite(position.X)
		or not finite(position.Y)
		or not finite(position.Z)
	then
		return keep
	end
	if layout.BonusIsland and onGround(layout.BonusIsland.Ground, position) then
		return Ambience.ISLAND
	end
	local names = {}
	for name in layout.Zones do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		if onGround(layout.Zones[name].Ground, position) then
			return name
		end
	end
	return keep
end

-- 전환 진행률 0~1. 음수·NaN·−inf 시간은 0, +inf는 1, duration이 0 이하이거나 잘못되면 바로 1.
function Ambience.alpha(elapsed: unknown, duration: unknown): number
	if not finite(duration) or (duration :: number) <= 0 or elapsed == math.huge then
		return 1 -- 길이가 잘못됐거나 +inf만큼 지났다: 목표값 (평가 #4)
	end
	if not finite(elapsed) or (elapsed :: number) <= 0 then
		return 0
	end
	return math.min((elapsed :: number) / (duration :: number), 1)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function mix(a: Color, b: Color, t: number): Color
	return { R = lerp(a.R, b.R, t), G = lerp(a.G, b.G, t), B = lerp(a.B, b.B, t) }
end

-- 두 분위기 사이의 값. t는 0~1로 자른다.
function Ambience.blend(from: Mood, to: Mood, t: number): Mood
	local k = if t == t then math.clamp(t, 0, 1) else 0
	return {
		Ambient = mix(from.Ambient, to.Ambient, k),
		OutdoorAmbient = mix(from.OutdoorAmbient, to.OutdoorAmbient, k),
		FogColor = mix(from.FogColor, to.FogColor, k),
		AtmosphereColor = mix(from.AtmosphereColor, to.AtmosphereColor, k),
		AtmosphereDecay = mix(from.AtmosphereDecay, to.AtmosphereDecay, k),
		Density = lerp(from.Density, to.Density, k),
		Haze = lerp(from.Haze, to.Haze, k),
		Tint = mix(from.Tint, to.Tint, k),
		Saturation = lerp(from.Saturation, to.Saturation, k),
	}
end

-- 유성우 중이면 색조와 대기색에 금빛을 meteor.Mix만큼 섞는다. 아니면 그대로(새 표) 돌려준다.
function Ambience.withMeteor(mood: Mood, meteor: Meteor, active: boolean): Mood
	local result = Ambience.blend(mood, mood, 0)
	if active then
		result.Tint = mix(mood.Tint, meteor.Tint, meteor.Mix)
		result.AtmosphereColor = mix(mood.AtmosphereColor, meteor.AtmosphereColor, meteor.Mix)
	end
	return result
end

return table.freeze(Ambience)
