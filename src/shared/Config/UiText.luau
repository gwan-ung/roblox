--!strict

-- 서버와 클라이언트가 함께 쓰는 화면 문구 (영어, spec D13). 구역 표시 이름, ProximityPrompt 문구, Tool 설명.
-- 서버가 만드는 프롬프트·Tool의 기본 문구와 클라이언트 화면 모델(client/UI/HudModel)이 여기서 같은 문구를 얻는다.
-- 화면 전용 문구는 HudModel·ShowerModel·BonusModel에 둔다 (Sprint 5 D-S5-5 정정, Sprint 11 갱신). "Stardust" 단어와 숫자 포맷은 여기 한곳뿐이다 (Sprint 6 #4).

local STARDUST = "Stardust"

local UiText = {
	ZoneNames = table.freeze({
		Beach = "Beach",
		CloudForest = "Cloud Forest",
		AuroraPlateau = "Aurora Plateau",
	}),
	Prompt = table.freeze({
		ConvertAction = "Convert Bag",
		ConvertObject = "Observatory",
		UnlockAction = "Unlock",
		PortalEnter = "Enter", -- 숨은 포털 (Sprint 9)
		PortalObject = "Secret Portal",
		PortalLeave = "Leave",
		ReturnObject = "Return Portal",
	}),
	ToolTip = "Lantern Net — click or tap to catch stardust shards",
	Stardust = STARDUST,
}

-- 정수 천 단위 쉼표: 1234567 → "1,234,567". 음수나 수가 아니면 "0", 무한대는 "∞".
function UiText.formatNumber(value: unknown): string
	if type(value) ~= "number" or value ~= value or value < 0 then
		return "0"
	end
	if value == math.huge then
		return "∞"
	end
	local digits = string.format("%.0f", math.floor(value))
	local result = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if string.sub(result, 1, 1) == "," then
		result = string.sub(result, 2)
	end
	return result
end

-- 장벽 프롬프트 ObjectText: "Cloud Forest — 1,500 Stardust". ActionText가 "Unlock"이라 여기에는 동사를 넣지 않는다.
-- 서버 기본 문구와 클라이언트 문구가 같은 포맷을 쓰도록 가격은 수로 받는다.
function UiText.unlockObject(zoneName: string, cost: number): string
	return `{zoneName} — {UiText.formatNumber(cost)} {STARDUST}`
end

return table.freeze(UiText)
