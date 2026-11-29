--!strict

-- 소리 고르기 규칙 (.claude/harness/plan.md Sprint 15 D-S15-2, spec S1·S4·S5). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 설정 표(Audio)와 Remote 이름 표는 인자로 받는다. 번호는 양의 정수만 쓰고 그 밖은 0(없음)으로 본다.

local AudioModel = {}

AudioModel.BONUS_PLACE = "BonusIsland" -- Ambience.place가 보너스 섬에서 돌려주는 이름

local function id(value: unknown): number
	if
		type(value) ~= "number"
		or value ~= value
		or value == math.huge
		or value < 1
		or value % 1 ~= 0
	then
		return 0
	end
	return value :: number
end

local function music(audio: any, name: unknown): number
	if type(audio) ~= "table" or type(audio.Music) ~= "table" or type(name) ~= "string" then
		return 0
	end
	return id(audio.Music[name])
end

-- 틀 곡 번호(0이면 음악 없음). place: 지금 곳(구역 이름 또는 BONUS_PLACE), zone: 섬에 들어가기 전 마지막 구역.
-- 섬이면 섬 곡 → 그 구역 곡 → 시작 구역 곡. 구역이면 그 구역 곡 → 시작 구역 곡.
function AudioModel.trackFor(audio: any, place: unknown, zone: unknown, startZone: string): number
	local own = music(audio, place)
	if own > 0 then
		return own
	end
	if place == AudioModel.BONUS_PLACE then
		local zoneTrack = music(audio, zone)
		if zoneTrack > 0 then
			return zoneTrack
		end
	end
	return music(audio, startZone)
end

-- 음악 번호가 하나라도 있는가(♪ 버튼을 보일지)
function AudioModel.hasMusic(audio: any): boolean
	if type(audio) ~= "table" or type(audio.Music) ~= "table" then
		return false
	end
	for _, value in audio.Music do
		if id(value) > 0 then
			return true
		end
	end
	return false
end

-- 행동 결과 → 효과음 이름(없으면 nil). 잡기는 얻은 양이 있을 때, 나머지는 성공(Ok)일 때만.
function AudioModel.effectFor(names: any, remote: unknown, code: unknown, gained: unknown): string?
	if remote == names.Swing then
		return if type(gained) == "number" and gained > 0 then "Catch" else nil
	end
	if code ~= "Ok" then
		return nil
	end
	if remote == names.Convert then
		return "Convert"
	elseif remote == names.BuyUpgrade then
		return "Upgrade"
	elseif remote == names.UnlockZone then
		return "Unlock"
	end
	return nil
end

-- 가방이 가득 차는 순간: 직전 스냅샷은 가득이 아니고 지금은 가득. 첫 스냅샷(previous nil)은 아니다.
function AudioModel.bagJustFilled(previous: boolean?, now: boolean): boolean
	return previous == false and now == true
end

-- 소리 주소: 번호가 있으면 그 에셋, 없으면 fallback(내장 소리 또는 nil)
function AudioModel.soundUrl(value: unknown, fallback: string?): string?
	local number = id(value)
	if number > 0 then
		return `rbxassetid://{string.format("%d", number)}`
	end
	return fallback
end

return table.freeze(AudioModel)
