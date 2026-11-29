--!strict

-- 소리 고르기 테스트 (Sprint 15 spec TC1~TC7, 계약 TC8). 실제 Audio, ArtConfig를 쓴다.
local Ambience = require("./Ambience")
local ArtConfig = require("../../shared/Config/ArtConfig")
local Audio = require("../../shared/Config/Audio")
local AudioModel = require("./AudioModel")

-- Remotes는 Roblox가 필요해 Lune에서 부를 수 없다. 같은 이름을 쓴다(src/shared/Net/Remotes.luau Names)
local names =
	{ Swing = "Swing", Convert = "Convert", BuyUpgrade = "BuyUpgrade", UnlockZone = "UnlockZone" }
local ISLAND = AudioModel.BONUS_PLACE

local function audio(music: { [string]: any }): any
	return { Music = music, Effects = {} }
end

-- TC1 구역·섬 곡
local full = audio({ Beach = 1, CloudForest = 2, AuroraPlateau = 3, BonusIsland = 4 })
assert(AudioModel.trackFor(full, "Beach", nil, "Beach") == 1, "TC1 해변")
assert(AudioModel.trackFor(full, "CloudForest", nil, "Beach") == 2, "TC1 구름숲")
assert(AudioModel.trackFor(full, "AuroraPlateau", nil, "Beach") == 3, "TC1 오로라")
assert(AudioModel.trackFor(full, ISLAND, "CloudForest", "Beach") == 4, "TC1 섬")

-- TC2 대체
local partial = audio({ Beach = 1, CloudForest = 0, AuroraPlateau = 3, BonusIsland = 0 })
assert(AudioModel.trackFor(partial, "CloudForest", nil, "Beach") == 1, "TC2 구름숲 0 → 해변")
assert(
	AudioModel.trackFor(partial, ISLAND, "AuroraPlateau", "Beach") == 3,
	"TC2 섬 0 → 그 구역 곡"
)
assert(
	AudioModel.trackFor(partial, ISLAND, "CloudForest", "Beach") == 1,
	"TC2 섬 0, 구역 0 → 해변"
)
assert(
	AudioModel.trackFor(partial, ISLAND, nil, "Beach") == 1,
	"TC2 섬 0, 구역 모름 → 해변"
)
local none = audio({ Beach = 0, CloudForest = 0, AuroraPlateau = 0, BonusIsland = 0 })
assert(AudioModel.trackFor(none, "CloudForest", nil, "Beach") == 0, "TC2 모두 0 → 없음")
assert(AudioModel.trackFor(none, ISLAND, "CloudForest", "Beach") == 0, "TC2 섬도 없음")

-- TC3 잘못된 번호와 모르는 곳
for _, bad in { -5, 1.5, 0 / 0, math.huge, "7", true } :: { any } do
	local weird = audio({ Beach = 9, CloudForest = bad })
	assert(
		AudioModel.trackFor(weird, "CloudForest", nil, "Beach") == 9,
		`TC3 잘못된 번호 {bad} → 해변`
	)
	assert(AudioModel.soundUrl(bad, nil) == nil, `TC3 잘못된 번호 {bad} 주소 없음`)
end
assert(AudioModel.trackFor(full, "Nebula", nil, "Beach") == 1, "TC3 모르는 구역 → 해변")
assert(AudioModel.trackFor(full, nil, nil, "Beach") == 1, "TC3 곳 nil → 해변")
assert(AudioModel.trackFor(nil, "Beach", nil, "Beach") == 0, "TC3 설정 없음")

-- TC4 음악 있음
assert(
	AudioModel.hasMusic(full) and AudioModel.hasMusic(audio({ BonusIsland = 5 })),
	"TC4 하나라도 있으면"
)
assert(not AudioModel.hasMusic(none) and not AudioModel.hasMusic(nil), "TC4 모두 0")
assert(not AudioModel.hasMusic(audio({ Beach = -1, CloudForest = "3" })), "TC4 잘못된 번호만")

-- TC5 효과음 고르기
assert(AudioModel.effectFor(names, names.Convert, "Ok", 12) == "Convert", "TC5 환전")
assert(AudioModel.effectFor(names, names.BuyUpgrade, "Ok", nil) == "Upgrade", "TC5 업그레이드")
assert(AudioModel.effectFor(names, names.UnlockZone, "Ok", nil) == "Unlock", "TC5 해금")
assert(AudioModel.effectFor(names, names.Convert, "EmptyBag", nil) == nil, "TC5 실패 환전")
assert(
	AudioModel.effectFor(names, names.BuyUpgrade, "InsufficientFunds", nil) == nil,
	"TC5 실패 구매"
)
assert(
	AudioModel.effectFor(names, names.UnlockZone, "PreviousZoneLocked", nil) == nil,
	"TC5 실패 해금"
)
assert(AudioModel.effectFor(names, names.Swing, "Ok", 3) == "Catch", "TC5 잡기")
assert(AudioModel.effectFor(names, names.Swing, "Ok", 0) == nil, "TC5 빈 휘두르기")
assert(
	AudioModel.effectFor(names, names.Swing, "BagFull", 0) == nil,
	"TC5 가득인 채 휘두르기"
)
assert(AudioModel.effectFor(names, "Unknown", "Ok", 1) == nil, "TC5 모르는 행동")

-- TC6 가방 가득 순간
assert(AudioModel.bagJustFilled(false, true), "TC6 가득이 되는 순간")
assert(not AudioModel.bagJustFilled(true, true), "TC6 가득 → 가득")
assert(not AudioModel.bagJustFilled(nil, true), "TC6 첫 스냅샷이 가득")
assert(
	not AudioModel.bagJustFilled(true, false) and not AudioModel.bagJustFilled(false, false),
	"TC6 가득 아님"
)

-- TC7 소리 주소
assert(AudioModel.soundUrl(123456, "rbxasset://x") == "rbxassetid://123456", "TC7 번호")
assert(AudioModel.soundUrl(0, "rbxasset://x") == "rbxasset://x", "TC7 0 → 기본값")
assert(AudioModel.soundUrl(0, nil) == nil, "TC7 0, 기본값 없음")
assert(AudioModel.soundUrl(12345678901, nil) == "rbxassetid://12345678901", "TC7 큰 번호")

-- TC8 회귀: 설정이 모두 0이면 Sprint 15 이전과 같다. 실제 설정은 번호를 골랐으므로(2026-11-29) 같은 칸을 0으로 채운 사본으로 본다
local zero: any = { Music = {}, Effects = {} }
for name in Audio.Music :: any do
	zero.Music[name] = 0
end
for name in Audio.Effects :: any do
	zero.Effects[name] = 0
end
assert(not AudioModel.hasMusic(zero), "TC8 음악 없음")
for name, info in ArtConfig.Sounds :: any do
	assert(
		AudioModel.soundUrl(zero.Effects[name], info.Id) == info.Id,
		`TC8 {name} 내장 소리 그대로`
	)
end
for _, name in { "Convert", "Upgrade", "Unlock", "BagFull" } do
	assert(zero.Effects[name] ~= nil, `TC8 {name} 설정 있음`)
	assert(AudioModel.soundUrl(zero.Effects[name], nil) == nil, `TC8 {name} 소리 없음`)
end

-- 실제 설정: 고른 번호는 모두 양의 정수(rbxassetid 주소가 된다)
assert(AudioModel.hasMusic(Audio), "실제 설정에 음악이 있다")
for kind, map in { Music = Audio.Music, Effects = Audio.Effects } :: { [string]: any } do
	for name, value in map do
		local url = AudioModel.soundUrl(value, nil)
		assert(
			value == 0 or (url ~= nil and string.match(url, "^rbxassetid://%d+$")),
			`{kind}.{name} 번호 {value}`
		)
	end
end

-- 평가 #3: 이름을 실제 곳 이름과 묶는다(오타·이름 변경을 잡는다)
assert(AudioModel.BONUS_PLACE == Ambience.ISLAND, "섬 이름 = Ambience.ISLAND")
local places = {}
for _, name in ArtConfig.Places do
	places[name] = true
	assert((Audio.Music :: any)[name] ~= nil, `Audio.Music에 {name}`)
end
for name in Audio.Music :: any do
	assert(places[name], `Audio.Music의 {name}은 ArtConfig.Places에 있다`)
end
